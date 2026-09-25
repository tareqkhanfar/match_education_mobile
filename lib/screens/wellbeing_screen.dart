import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// السلوك والصحة.
///
/// كالحضور، تختلف الشاشة حسب الدور: الكادر يرى سجل المدرسة ويستطيع تسجيل
/// ملاحظة، والعائلة ترى ملف ابنها فقط — والباك اند هو من يحصر النطاق.
class WellbeingScreen extends StatefulWidget {
  const WellbeingScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends State<WellbeingScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final role = context.watch<AppState>().role;
    final staff = isStaff(role);

    // الملف الصحي الكامل للكادر فقط؛ العائلة ترى ملف ابنها ضمن التبويب.
    final tabs = [s.behaviour, s.healthFile];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primarySoft : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: i == _tab ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == _tab ? c.primary : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          child: _tab == 0
              ? BehaviourList(staff: staff)
              : HealthView(staff: staff),
        ),
      ],
    );
  }
}

/// سجل الملاحظات السلوكية.
class BehaviourList extends StatefulWidget {
  const BehaviourList({super.key, required this.staff});

  final bool staff;

  @override
  State<BehaviourList> createState() => _BehaviourListState();
}

class _BehaviourListState extends State<BehaviourList> {
  late Future<BehaviourPage> _future;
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

  Future<void> _record() async {
    final saved = await showAppSheet<bool>(
      context,
      child: const RecordBehaviourSheet(),
    );
    if (saved == true && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  /// نداء واحد يكفي: `list_behaviour` يحمل الصفوف والملخّص معاً.
  Future<BehaviourPage> _load() {
    final student = context.read<AppState>().viewedStudent;
    return context.read<Api>().listBehaviour(student: student);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<BehaviourPage>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 5,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, _) => const Skeleton(height: 84, radius: 17),
            );
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              error: error,
              title: s.cannotLoadBehaviour,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final data = snapshot.data!;
          if (data.rows.isEmpty && !data.hasSummary) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                if (widget.staff) ...[
                  PrimaryButton(
                    label: s.recordNote,
                    icon: Icons.add_rounded,
                    onPressed: _record,
                  ),
                  const SizedBox(height: 20),
                ],
                EmptyState(
                  icon: Icons.emoji_emotions_rounded,
                  title: s.noBehaviourNotes,
                  subtitle: s.noNotesYet,
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              if (widget.staff) ...[
                PrimaryButton(
                  label: s.recordNote,
                  icon: Icons.add_rounded,
                  onPressed: _record,
                ),
                const SizedBox(height: 13),
              ],
              // الملخّص ذو معنى فقط حين تكون الشاشة مقصورة على طالب.
              if (data.hasSummary) ...[
                _BehaviourSummaryCard(page: data),
                const SizedBox(height: 13),
              ],
              for (final row in data.rows) ...[
                _BehaviourCard(row: row, showStudent: widget.staff),
                const SizedBox(height: 11),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _BehaviourSummaryCard extends StatelessWidget {
  const _BehaviourSummaryCard({required this.page});

  final BehaviourPage page;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final positive = page.positive;
    final negative = page.negative;
    final net = page.netPoints;

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.behaviourBalance,
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
          const SizedBox(height: 8),
          Num(
            '$net',
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w800,
              color: net >= 0 ? c.success : c.danger,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  value: '$positive',
                  label: s.positiveNote,
                  tone: Tone.success,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _MiniStat(
                  value: '$negative',
                  label: s.negativeNote,
                  tone: Tone.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.value,
    required this.label,
    required this.tone,
  });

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

class _BehaviourCard extends StatelessWidget {
  const _BehaviourCard({required this.row, required this.showStudent});

  final BehaviourRow row;
  final bool showStudent;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tone = row.isPositive ? Tone.success : Tone.danger;
    final (bg, fg) = c.tone(tone);

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              row.isPositive
                  ? Icons.thumb_up_rounded
                  : Icons.thumb_down_rounded,
              size: 19,
              color: fg,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        showStudent
                            ? row.studentName
                            : codeLabel(context, row.category ?? row.type),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Pill(
                      '${row.points > 0 ? '+' : ''}${row.points}',
                      tone: tone,
                    ),
                  ],
                ),
                if (row.description != null && row.description!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    row.description!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: c.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Num(
                      row.date,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    if (row.parentNotified) ...[
                      const SizedBox(width: 10),
                      Icon(
                        Icons.mark_email_read_rounded,
                        size: 13,
                        color: c.muted,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        s.guardianNotified,
                        style: TextStyle(fontSize: 10.5, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الملف الصحي: سجل المدرسة للكادر، وملف الابن للعائلة.
class HealthView extends StatefulWidget {
  const HealthView({super.key, required this.staff});

  final bool staff;

  @override
  State<HealthView> createState() => _HealthViewState();
}

class _HealthViewState extends State<HealthView> {
  late Future<dynamic> _future;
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

  Future<dynamic> _load() {
    final api = context.read<Api>();
    final student = context.read<AppState>().viewedStudent;
    // عائلة: ملف الابن. كادر بلا طالب محدّد: السجل كاملاً.
    if (student != null) return api.healthRecord(student);
    return api.listHealthRecords();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<dynamic>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (_, _) => const Skeleton(height: 92, radius: 17),
            );
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              error: error,
              title: s.cannotLoadHealth,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final data = snapshot.data;
          if (data is List<HealthRecord>) {
            if (data.isEmpty) {
              return EmptyState(
                icon: Icons.medical_information_rounded,
                title: s.noHealthFiles,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              itemCount: data.length,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (context, i) => _HealthCard(record: data[i]),
            );
          }

          final map = data as Map<String, dynamic>? ?? const {};
          final record = HealthRecord.fromJson(map);
          final visits = (map['visits'] as List?) ?? const [];
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              _HealthCard(record: record, expanded: true),
              if (visits.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  s.clinicVisitsTitle,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: context.c.fg,
                  ),
                ),
                const SizedBox(height: 11),
                for (final v in visits.cast<Map<String, dynamic>>()) ...[
                  _VisitCard(visit: v),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.record, this.expanded = false});

  final HealthRecord record;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      // ملف فيه حساسية أو مرض مزمن يُبرَز، فهو ما يحتاجه المعلم قبل رحلة.
      borderColor: record.hasFlags ? c.warm : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  record.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              if (record.bloodGroup != null && record.bloodGroup!.isNotEmpty)
                Pill(record.bloodGroup!, tone: Tone.danger),
            ],
          ),
          if (record.hasFlags || expanded) ...[
            const SizedBox(height: 11),
            if (_has(record.allergies))
              _Line(
                icon: Icons.warning_rounded,
                label: s.allergy,
                value: record.allergies!,
              ),
            if (_has(record.chronicConditions))
              _Line(
                icon: Icons.monitor_heart_rounded,
                label: s.chronicConditions,
                value: record.chronicConditions!,
              ),
            if (_has(record.medications))
              _Line(
                icon: Icons.medication_rounded,
                label: s.medications,
                value: record.medications!,
              ),
            if (expanded && _has(record.emergencyPhone))
              _Line(
                icon: Icons.call_rounded,
                label: s.emergency,
                value: [
                  record.emergencyContact,
                  record.emergencyPhone,
                ].where(_has).join(' · '),
              ),
          ],
          if (record.visits > 0) ...[
            const SizedBox(height: 8),
            Text(
              s.clinicVisits(record.visits),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }

  static bool _has(String? v) => v != null && v.trim().isNotEmpty;
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: c.muted),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.muted,
            ),
          ),
          Expanded(
            child: Text(value, style: TextStyle(fontSize: 12, color: c.fg)),
          ),
        ],
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit});

  final Map<String, dynamic> visit;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.local_hospital_rounded, size: 18, color: c.info),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (visit['reason'] ?? visit['complaint'] ?? s.visit) as String,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                if (visit['treatment'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${visit['treatment']}',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: c.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Num(
                  '${visit['date'] ?? ''}',
                  style: TextStyle(fontSize: 10.5, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// تسجيل ملاحظة سلوكية — للكادر.
///
/// الحقول مطابقة لما يقبله `wellbeing.save_behaviour`: الطالب، النوع،
/// النقاط، الفئة والوصف.
class RecordBehaviourSheet extends StatefulWidget {
  const RecordBehaviourSheet({super.key});

  @override
  State<RecordBehaviourSheet> createState() => _RecordBehaviourSheetState();
}

class _RecordBehaviourSheetState extends State<RecordBehaviourSheet> {
  late final Future<List<GroupRef>> _groups = context.read<Api>().myGroups();

  GroupRef? _group;
  AttendanceStudent? _student;
  Future<AttendanceSheet>? _roster;

  bool _positive = true;
  int _points = 1;
  final _description = TextEditingController();
  bool _notifyParent = false;
  bool _saving = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _pickGroup(GroupRef g) {
    setState(() {
      _group = g;
      _student = null;
      _roster = context.read<Api>().groupSheet(g.name);
    });
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    final student = _student;
    if (student == null) {
      showAppToast(context, s.pickStudentFirst);
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<Api>().saveBehaviour({
        'student': student.student,
        'record_type': _positive ? 'Positive' : 'Negative',
        // النقاط السالبة تُرسل سالبة كما يتوقّع الباك اند.
        'points': _positive ? _points : -_points,
        if (_group != null) 'student_group': _group!.name,
        if (_description.text.trim().isNotEmpty)
          'description': _description.text.trim(),
        'parent_notified': _notifyParent ? 1 : 0,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(context, s.noteSaved);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, e.displayIn(context.isArabic));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SheetHeader(title: s.recordBehaviourNote),
          const SizedBox(height: 13),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  s.section,
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
                const SizedBox(height: 8),
                FutureBuilder<List<GroupRef>>(
                  future: _groups,
                  builder: (context, snapshot) {
                    final gs = snapshot.data ?? const <GroupRef>[];
                    if (gs.isEmpty) {
                      return Text(
                        snapshot.connectionState == ConnectionState.waiting
                            ? s.loading
                            : s.noSectionsAssigned,
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      );
                    }
                    return SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: gs.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final active = gs[i].name == _group?.name;
                          return GestureDetector(
                            onTap: () => _pickGroup(gs[i]),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active ? c.primary : c.card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: active ? c.primary : c.border,
                                ),
                              ),
                              child: Text(
                                gs[i].label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: active ? Colors.white : c.fg,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
                if (_roster != null) ...[
                  const SizedBox(height: 15),
                  Text(
                    s.student,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                  const SizedBox(height: 8),
                  FutureBuilder<AttendanceSheet>(
                    future: _roster,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Skeleton(height: 46, radius: 13);
                      }
                      final students =
                          snapshot.data?.students ??
                          const <AttendanceStudent>[];
                      if (students.isEmpty) {
                        return Text(
                          s.noStudentsInSection,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        );
                      }
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final st in students)
                            GestureDetector(
                              onTap: () => setState(() => _student = st),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: st.student == _student?.student
                                      ? c.primarySoft
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: st.student == _student?.student
                                        ? c.primary
                                        : c.border,
                                  ),
                                ),
                                child: Text(
                                  st.studentName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: st.student == _student?.student
                                        ? c.primary
                                        : c.fg,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 15),
                Text(
                  s.noteType,
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _TypeChip(
                        label: s.positive,
                        icon: Icons.thumb_up_rounded,
                        tone: Tone.success,
                        active: _positive,
                        onTap: () => setState(() => _positive = true),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: _TypeChip(
                        label: s.negative,
                        icon: Icons.thumb_down_rounded,
                        tone: Tone.danger,
                        active: !_positive,
                        onTap: () => setState(() => _positive = false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Text(
                      s.points,
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                    const Spacer(),
                    for (final p in [1, 2, 3, 5]) ...[
                      GestureDetector(
                        onTap: () => setState(() => _points = p),
                        child: Container(
                          width: 38,
                          height: 38,
                          margin: const EdgeInsets.only(right: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _points == p ? c.primary : c.card,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: _points == p ? c.primary : c.border,
                            ),
                          ),
                          child: Num(
                            '$p',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: _points == p ? Colors.white : c.fg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: c.border),
                  ),
                  child: TextField(
                    controller: _description,
                    minLines: 2,
                    maxLines: 4,
                    style: TextStyle(fontSize: 13, height: 1.6, color: c.fg),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: s.noteDescription,
                      hintStyle: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.notifyGuardian,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                    Switch(
                      value: _notifyParent,
                      onChanged: (v) => setState(() => _notifyParent = v),
                      activeTrackColor: c.success,
                      inactiveTrackColor: c.secondary,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: s.saveNote,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.tone,
    required this.active,
    required this.onTap,
  });

  final String label;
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
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? bg : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? fg : c.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? fg : c.muted),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: active ? fg : c.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
