import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'staff/behaviour_screen.dart';
import '../widgets/bidi_text.dart';

/// السلوك والصحة.
///
/// كالحضور، تختلف الشاشة حسب الدور: الكادر يرى سجل المدرسة ويستطيع تسجيل
/// ملاحظة، والعائلة ترى ملف ابنها فقط — والباك اند هو من يحصر النطاق.
class WellbeingScreen extends StatefulWidget {
  const WellbeingScreen({super.key});

  @override
  State<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends State<WellbeingScreen> {
  @override
  Widget build(BuildContext context) {
    final role = context.watch<AppState>().role;
    final staff = isStaff(role);
    return staff
        ? const StaffBehaviourList()
        : const BehaviourList(staff: false);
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
