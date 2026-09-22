import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// Attendance means two different things depending on who is looking, exactly
/// as the prototype's `isStaff` / `isFamily` split has it:
///   • staff  — a register to mark, one row per student
///   • family — a personal record: rate, totals and a day-by-day log
class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AppState>().role;
    return isStaff(role) ? const _StaffRegister() : const _FamilyRecord();
  }
}

// ------------------------------------------------------------------- staff

class _StaffRegister extends StatefulWidget {
  const _StaffRegister();

  @override
  State<_StaffRegister> createState() => _StaffRegisterState();
}

class _StaffRegisterState extends State<_StaffRegister> {
  late Future<List<GroupRef>> _groups;
  GroupRef? _group;
  Future<AttendanceSheet>? _sheet;

  /// Local marks, applied over whatever the backend already has.
  final Map<String, String> _marks = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _groups = context.read<Api>().myGroups();
  }

  void _selectGroup(GroupRef group) {
    setState(() {
      _group = group;
      _marks.clear();
      _sheet = context.read<Api>().groupSheet(group.name);
    });
  }

  String get _today {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _save(AttendanceSheet sheet) async {
    final s = Strings.of(context);
    if (_group == null || _saving) return;
    setState(() => _saving = true);
    try {
      final api = context.read<Api>();
      final date = sheet.date.isNotEmpty ? sheet.date : _today;

      // سجل الحضور معتمد، وإعادة إرسال الشعبة كاملة تُلغي كل سجلاتها وتعيد
      // إنشاءها. فالرصد الأول وحده يُرسل الصف كاملاً؛ وبعده لا نمسّ إلا
      // الطالب الذي تغيّرت حالته فعلاً.
      final alreadyMarked = sheet.students.any(
        (x) => (x.status ?? '').isNotEmpty,
      );

      if (!alreadyMarked) {
        // الرصد الأول: السجل لا يكون ذا معنى إلا كاملاً.
        await api.markAttendance(
          studentGroup: _group!.name,
          date: date,
          entries: [
            for (final student in sheet.students)
              {'student': student.student, 'status': _statusOf(student)},
          ],
        );
      } else {
        final changed = sheet.students.where(
          (x) => _marks.containsKey(x.student) && _marks[x.student] != x.status,
        );
        for (final student in changed) {
          await api.markOne(
            student: student.student,
            studentGroup: _group!.name,
            date: date,
            status: _marks[student.student]!,
          );
        }
      }
      if (!mounted) return;
      showAppToast(context, s.attendanceSavedFor(_group!.label));
      setState(() {
        _marks.clear();
        _sheet = context.read<Api>().groupSheet(_group!.name);
      });
    } on ApiError catch (error) {
      if (mounted) showAppToast(context, error.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _statusOf(AttendanceStudent student) =>
      _marks[student.student] ?? student.status ?? 'Present';

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<GroupRef>>(
      future: _groups,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final groups = snapshot.data ?? const <GroupRef>[];
        if (groups.isEmpty) {
          return EmptyState(
            icon: Icons.groups_rounded,
            title: s.noSectionsAssigned,
            subtitle: s.sectionsAppearHere,
          );
        }
        // Land on the first group so the register is one tap away.
        if (_group == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _group == null) _selectGroup(groups.first);
          });
        }

        return Column(
          children: [
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: groups.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final group = groups[i];
                  final active = group.name == _group?.name;
                  final c = context.c;
                  return GestureDetector(
                    onTap: () => _selectGroup(group),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? c.primary : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: active ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        group.label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : c.fg,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 13),
            Expanded(child: _sheetView()),
          ],
        );
      },
    );
  }

  Widget _sheetView() {
    final s = Strings.of(context);
    if (_sheet == null) return const SizedBox.shrink();
    return FutureBuilder<AttendanceSheet>(
      future: _sheet,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => const Skeleton(height: 60, radius: 16),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return EmptyState(
            icon: Icons.cloud_off_rounded,
            title: s.cannotLoadRegister,
            subtitle: error is ApiError
                ? error.displayIn(context.isArabic)
                : null,
            onRetry: () => setState(
              () => _sheet = context.read<Api>().groupSheet(_group!.name),
            ),
          );
        }

        final sheet = snapshot.data!;
        final students = sheet.students;
        if (students.isEmpty) {
          return EmptyState(
            icon: Icons.person_off_rounded,
            title: s.noStudentsInSection,
          );
        }

        final present = students.where((s) => _statusOf(s) == 'Present').length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _RegisterSummary(
                title: _group?.label ?? '',
                subtitle: s.studentsCount(students.length),
                present: present,
                total: students.length,
                onMarkAllPresent: () {
                  setState(() {
                    for (final s in students) {
                      _marks[s.student] = 'Present';
                    }
                  });
                  showAppToast(context, s.allMarkedPresent);
                },
              ),
            ),
            const SizedBox(height: 13),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                itemCount: students.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final student = students[i];
                  return _RosterRow(
                    student: student,
                    status: _statusOf(student),
                    onSet: (status) =>
                        setState(() => _marks[student.student] = status),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: PrimaryButton(
                label: s.saveAttendance,
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: () => _save(sheet),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RegisterSummary extends StatelessWidget {
  const _RegisterSummary({
    required this.title,
    required this.subtitle,
    required this.present,
    required this.total,
    required this.onMarkAllPresent,
  });

  final String title;
  final String subtitle;
  final int present;
  final int total;
  final VoidCallback onMarkAllPresent;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Row(
      children: [
        Expanded(
          child: AppCard(
            radius: 17,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Num(
                      '$present/$total',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: c.success,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.present,
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: c.card,
          borderRadius: BorderRadius.circular(17),
          child: InkWell(
            onTap: onMarkAllPresent,
            borderRadius: BorderRadius.circular(17),
            child: Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: c.border),
              ),
              child: Icon(Icons.done_all_rounded, size: 22, color: c.success),
            ),
          ),
        ),
      ],
    );
  }
}

class _RosterRow extends StatelessWidget {
  const _RosterRow({
    required this.student,
    required this.status,
    required this.onSet,
  });

  final AttendanceStudent student;
  final String status;
  final ValueChanged<String> onSet;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Monogram(student.initials, size: 38, fontSize: 12),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  student.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Num(
                  student.student,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
          // Present / late / absent, as the prototype's three-button group.
          _MarkButton(
            icon: Icons.check_rounded,
            tone: Tone.success,
            active: status == 'Present',
            onTap: () => onSet('Present'),
          ),
          const SizedBox(width: 5),
          _MarkButton(
            icon: Icons.schedule_rounded,
            tone: Tone.warm,
            active: status == 'Late',
            onTap: () => onSet('Late'),
          ),
          const SizedBox(width: 5),
          _MarkButton(
            icon: Icons.close_rounded,
            tone: Tone.danger,
            active: status == 'Absent',
            onTap: () => onSet('Absent'),
          ),
        ],
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.icon,
    required this.tone,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final Tone tone;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? bg : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: active ? fg : c.border),
        ),
        child: Icon(icon, size: 18, color: active ? fg : c.muted),
      ),
    );
  }
}

// ------------------------------------------------------------------ family

class _FamilyRecord extends StatefulWidget {
  const _FamilyRecord();

  @override
  State<_FamilyRecord> createState() => _FamilyRecordState();
}

class _FamilyRecordState extends State<_FamilyRecord> {
  late Future<Map<String, dynamic>> _future;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<Map<String, dynamic>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().attendanceReport(student: app.viewedStudent);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 200, radius: 20),
              SizedBox(height: 13),
              Skeleton(height: 64, radius: 16),
              SizedBox(height: 10),
              Skeleton(height: 64, radius: 16),
            ],
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadAttendance,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data ?? const <String, dynamic>{};
        final summary = data['summary'] as Map<String, dynamic>? ?? const {};
        final rows = (data['rows'] as List?) ?? const [];

        num value(String key) => (summary[key] as num?) ?? 0;
        final rate = value('rate').toDouble();

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.termAttendanceRate,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                  const SizedBox(height: 8),
                  Num(
                    '${rate.round()}%',
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Meter(
                    value: rate / 100,
                    color: rate >= 90
                        ? c.success
                        : (rate >= 75 ? c.warm : c.danger),
                    height: 9,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          value: '${value('present').round()}',
                          label: s.daysPresent,
                          tone: Tone.success,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _Stat(
                          value: '${value('leave').round()}',
                          label: s.excused,
                          tone: Tone.warm,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: _Stat(
                          value: '${value('absent').round()}',
                          label: s.absence,
                          tone: Tone.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            if (rows.isEmpty)
              EmptyState(
                icon: Icons.event_note_rounded,
                title: s.noAttendanceYet,
              )
            else
              for (final row in rows.cast<Map<String, dynamic>>()) ...[
                _LogRow(row: row),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.tone});

  final String value;
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Num(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.5, color: c.muted),
          ),
        ],
      ),
    );
  }
}

/// One day of the attendance log.
class _LogRow extends StatelessWidget {
  const _LogRow({required this.row});

  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final present = (row['present'] as num?)?.toInt() ?? 0;
    final total = (row['total'] as num?)?.toInt() ?? 0;
    final rate = (row['rate'] as num?)?.toDouble() ?? 0;
    final absent = total - present;

    final (label, tone, icon) = absent <= 0
        ? (s.present, Tone.success, Icons.check_circle_rounded)
        : (rate >= 50
              ? (s.partial, Tone.warm, Icons.schedule_rounded)
              : (s.absence, Tone.danger, Icons.cancel_rounded));
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: fg),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  total > 0 ? s.presentOf(present, total) : s.todayRecord,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Num(
                  '${row['date'] ?? ''}',
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          Pill(label, tone: tone),
        ],
      ),
    );
  }
}
