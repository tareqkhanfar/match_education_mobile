import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../state/app_state.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../models/json.dart';
import 'grades_screen.dart' show bandFor, bandLabel, toneForScore;
import '../widgets/bidi_text.dart';

/// العلامات النهائية: نتيجة كل فصل والمعدل التراكمي، من
/// `gradebook.academic_record` — نفس ما تعرضه شاشة الويب.
class FinalsScreen extends StatefulWidget {
  const FinalsScreen({super.key, this.student});

  /// للطاقم: الطالب المختار. للأسرة يُؤخذ من رأس الشاشة.
  final String? student;

  @override
  State<FinalsScreen> createState() => _FinalsScreenState();
}

class _FinalsScreenState extends State<FinalsScreen> {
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
    final student = widget.student ?? context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<Map<String, dynamic>> _load() {
    final app = context.read<AppState>();
    return context.read<Api>().academicRecord(
      student: widget.student ?? app.viewedStudent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return RefreshIndicator(
      onRefresh: () async => setState(() {
        _future = _load();
      }),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: const [
                Skeleton(height: 110, radius: 20),
                SizedBox(height: 13),
                Skeleton(height: 150, radius: 18),
              ],
            );
          }
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              title: s.cannotLoadFinals,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }

          final d = snapshot.data ?? const <String, dynamic>{};
          final periods = ((d['periods'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
          final cumulative = (d['cumulative'] as num?)?.toDouble();

          if (periods.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
              children: [
                SizedBox(height: 40),
                EmptyState(
                  icon: Icons.workspace_premium_rounded,
                  title: s.noFinalsYet,
                  subtitle: s.finalsAppearWhenApproved,
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              // المعدل التراكمي يُعرض فقط حين يسمح الباك اند بذلك.
              if (cumulative != null && d['shows_cumulative'] != false) ...[
                AppCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.cumulativeAverage,
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Num(
                            '${cumulative.round()}%',
                            style: TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Pill(
                              _gradeLabel(d['cumulative_grade'], cumulative, s),
                              tone: toneForScore(cumulative),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Meter(
                        value: cumulative / 100,
                        color: c.tone(toneForScore(cumulative)).$2,
                        height: 9,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              for (final p in periods) ...[
                _PeriodCard(period: p),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.period});

  final Map<String, dynamic> period;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final subjects = ((period['subjects'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    final overall = (period['overall'] as num?)?.toDouble();

    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      (period['academic_term'] ?? period['academic_year'] ?? '')
                          as String,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    if (period['academic_year'] != null) ...[
                      const SizedBox(height: 3),
                      Num(
                        '${period['academic_year']}',
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              if (overall != null)
                Pill('${overall.round()}%', tone: toneForScore(overall)),
            ],
          ),
          if (subjects.isNotEmpty) ...[
            const SizedBox(height: 13),
            for (final s in subjects) ...[
              _SubjectRow(subject: s),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.subject});

  final Map<String, dynamic> subject;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final pct =
        ((subject['final'] ?? subject['percentage']) as num?)?.toDouble() ?? 0;
    final tone = toneForScore(pct);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                (subject['course'] ?? '') as String,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.fg,
                ),
              ),
            ),
            // On the certificate's own scale («170/200»); a percentage only
            // for rows from before the scale existed.
            Num(
              subject['pass_fail'] == true && subject['verdict'] != null
                  ? subject['verdict'] as String
                  : subject['certificate_mark'] != null &&
                        subject['certificate_max'] != null
                  ? '${fmtNum(subject['certificate_mark'] as num)}/${fmtNum(subject['certificate_max'] as num)}'
                  : '${pct.round()}%',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(width: 8),
            Pill(
              (subject['label'] as String?) ?? bandLabel(pct, s),
              tone: tone,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Meter(value: pct / 100, color: c.tone(tone).$2, height: 6),
      ],
    );
  }
}

/// تسمية التقدير التراكمي.
///
/// `cumulative_grade` يصل غلافاً {grade,label,emoji,percentage} لا نصّاً —
/// وقراءته كنصّ كانت تُسقط الشاشة كلها بـ `_TypeError` لكل طالب له معدّل
/// تراكمي، أي لكل من فُتحت له هذه الشاشة أصلاً. الخطأ نفسه كان في شاشة
/// العلامات وعولج فيها، وبقي هنا.
String _gradeLabel(Object? wrapped, double percentage, Strings s) {
  if (wrapped is Map) {
    return bandFor(
      s,
      wrapped['grade'] as String?,
      wrapped['label'] as String?,
      percentage,
    );
  }
  if (wrapped is String && wrapped.isNotEmpty) return wrapped;
  return bandLabel(percentage, s);
}
