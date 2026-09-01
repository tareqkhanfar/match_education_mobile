import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';

/// تقييمات الطالب بالنماذج التي تعرّفها المدرسة.
///
/// النسبة وحدها لا تكفي — «٦٦٪» تقول أقل بكثير من «دائماً يرتّب أدواته،
/// أحياناً يشارك». لذلك تُعرض البنود مجمّعة حسب مجالها كما صُمّم النموذج،
/// والنسبة سطرٌ ثانوي إلى جانبها.
///
/// الخادم لا يسلّم الأسرة إلا المنشور، فلا شارة «مخفي» هنا ولا محاولة جلب.
class EvaluationsScreen extends StatefulWidget {
  const EvaluationsScreen({super.key, this.formType});

  /// حصر النوع — شاشة السلوك تمرّر «سلوك»، وهذه الشاشة تعرض الباقي.
  final String? formType;

  @override
  State<EvaluationsScreen> createState() => _EvaluationsScreenState();
}

class _EvaluationsScreenState extends State<EvaluationsScreen> {
  late Future<List<StudentEvaluation>> _future = _load();
  String? _loadedFor;

  Future<List<StudentEvaluation>> _load() => context
      .read<Api>()
      .studentEvaluations(
        student: context.read<AppState>().viewedStudent,
        formType: widget.formType,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تبديل ولي الأمر لابنه يعيد التحميل.
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<StudentEvaluation>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(height: 13),
            itemBuilder: (_, _) => const Skeleton(height: 130, radius: 18),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final items = snapshot.data ?? const <StudentEvaluation>[];
        if (items.isEmpty) {
          return ListView(
            children: [
              const SizedBox(height: 60),
              EmptyState(
                icon: Icons.fact_check_outlined,
                title: s.noEvaluations,
                subtitle: s.noEvaluationsHint,
              ),
            ],
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 13),
            itemBuilder: (context, i) => EvaluationCard(entry: items[i]),
          ),
        );
      },
    );
  }
}

/// بطاقة تقييم واحد. تُستعمل هنا وفي شاشة السلوك.
class EvaluationCard extends StatefulWidget {
  const EvaluationCard({super.key, required this.entry});

  final StudentEvaluation entry;

  @override
  State<EvaluationCard> createState() => _EvaluationCardState();
}

class _EvaluationCardState extends State<EvaluationCard> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final e = widget.entry;
    final groups = e.byCategory;

    return AppCard(
      radius: 18,
      padding: const EdgeInsets.all(15),
      onTap: () => setState(() => _open = !_open),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      e.formTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Pill(
                          serverLabel(
                            context,
                            evaluationFormTypes,
                            e.formType,
                            e.formType,
                          ),
                          tone: Tone.info,
                        ),
                        if ((e.course ?? '').isNotEmpty)
                          Pill(e.course!, tone: Tone.muted),
                        if ((e.studentGroup ?? '').isNotEmpty)
                          Pill(e.studentGroup!, tone: Tone.muted),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 9),
              // النسبة حاضرة، لكنها ليست الرسالة — البنود هي.
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Num(
                    '${e.total.round()}/${e.max.round()}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Num(
                    '${e.percent.round()}%',
                    style: TextStyle(fontSize: 11, color: c.muted),
                  ),
                ],
              ),
            ],
          ),
          if (e.evaluatedOn.isNotEmpty) ...[
            const SizedBox(height: 9),
            Row(
              children: [
                Icon(Icons.event_rounded, size: 14, color: c.muted),
                const SizedBox(width: 6),
                Text(
                  '${s.evaluatedOn} ',
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                Num(
                  e.evaluatedOn.length >= 10
                      ? e.evaluatedOn.substring(0, 10)
                      : e.evaluatedOn,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
                const Spacer(),
                Icon(
                  _open
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: c.primary,
                ),
              ],
            ),
          ],
          if (_open && groups.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 12),
            for (final g in groups.entries) ...[
              Text(
                g.key,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: c.primary,
                ),
              ),
              const SizedBox(height: 8),
              for (final a in g.value) _AnswerRow(answer: a),
              const SizedBox(height: 12),
            ],
          ],
          if ((e.notes ?? '').isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.teacherNotes,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    e.notes!,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      color: c.fg,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// بند واحد: نصّه وتقدير المعلّم عليه. التقدير نصّ لا رقم — «دائماً» تقول
/// ما لا يقوله «٣».
class _AnswerRow extends StatelessWidget {
  const _AnswerRow({required this.answer});

  final EvaluationAnswer answer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  answer.item,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.6,
                    color: c.fg,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: c.secondary,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  answer.value,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
            ],
          ),
          if ((answer.note ?? '').isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              '${s.teacherRemark}: ${answer.note}',
              style: TextStyle(fontSize: 11, height: 1.6, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }
}
