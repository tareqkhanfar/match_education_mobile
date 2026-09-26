import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'staff/behaviour_screen.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';
import '../widgets/student_picker.dart';
import 'staff/health_office.dart';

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
              ? (staff
                    ? const StaffBehaviourList()
                    : const BehaviourList(staff: false))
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
                      '\u200E${row.points > 0 ? '+' : ''}${row.points}',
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

  /// The office edits a pupil's health file on its own page.
  Future<void> _openFile(String student, String name) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HealthFileScreen(student: student, name: name),
      ),
    );
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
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
            final office = isBackOffice(context.read<AppState>().role);
            final list = ListView.separated(
              padding: EdgeInsets.fromLTRB(18, 0, 18, office ? 92 : 22),
              itemCount: data.length,
              separatorBuilder: (_, _) => const SizedBox(height: 11),
              itemBuilder: (context, i) => _HealthCard(
                record: data[i],
                onTap: office
                    ? () => _openFile(data[i].student, data[i].studentName)
                    : null,
              ),
            );
            if (!office) return list;
            return Stack(
              children: [
                Positioned.fill(child: list),
                Positioned(
                  bottom: 18,
                  left: 18,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final p = await pickStudent(
                        context,
                        title: L(
                          'الملف الصحي لأي طالب؟',
                          'Whose health file?',
                        ).of(context),
                      );
                      if (p != null) await _openFile(p.id, p.name);
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      L('ملف صحي لطالب', "A pupil's health file").of(context),
                    ),
                  ),
                ),
              ],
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
  const _HealthCard({required this.record, this.expanded = false, this.onTap});

  final HealthRecord record;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      onTap: onTap,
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
                ].where(_has).join(' · ').bidi,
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
