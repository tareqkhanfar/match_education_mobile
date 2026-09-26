import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// موقع الطالب من شعبته، مادةً مادة.
///
/// قاعدتان يفرضهما الخادم ونلتزم بهما:
///  • المواد تصل **مرتّبة من الأضعف** — ترتيبها هو الرسالة، فلا نُعيد
///    ترتيبها أبجدياً ولا بالنسبة.
///  • `class_average = null` يعني عيّنة أصغر من الحد الأدنى: نعرض
///    `band_label` ولا نرسم شيئاً، فرسمٌ على طالبين يُعرّف صاحبَيه.
class ComparisonScreen extends StatefulWidget {
  const ComparisonScreen({super.key});

  @override
  State<ComparisonScreen> createState() => _ComparisonScreenState();
}

typedef _Data = ({
  List<SubjectComparison> subjects,
  Map<String, dynamic> overall,
  String? academicYear,
  String? academicTerm,
  int minSample,
});

class _ComparisonScreenState extends State<ComparisonScreen> {
  late Future<_Data> _future = _load();
  String? _loadedFor;

  Future<_Data> _load() => context.read<Api>().overallComparison(
    student: context.read<AppState>().viewedStudent,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final student = context.watch<AppState>().viewedStudent;
    if (_loadedFor != student) {
      _loadedFor = student;
      _future = _load();
    }
  }

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, _) => const Skeleton(height: 108, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.errGeneric,
            onRetry: _reload,
          );
        }
        final d = snapshot.data!;
        if (d.subjects.isEmpty) {
          return ListView(
            children: [
              const SizedBox(height: 60),
              EmptyState(
                icon: Icons.insights_outlined,
                title: s.noGradesYet,
                subtitle: s.gradesAppearWhenPublished,
              ),
            ],
          );
        }

        final o = d.overall;
        final period = [
          ?d.academicYear,
          ?d.academicTerm,
        ].where((v) => v.isNotEmpty).join(' · ').bidi;

        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              AppCard(
                radius: 18,
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // السنة والفصل: المقارنة مرتبطة بفترة بعينها.
                    if (period.isNotEmpty) ...[
                      Text(
                        period,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                      const SizedBox(height: 9),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: _Big(
                            label: s.myPercent,
                            value:
                                '${(o['student_percent'] as num? ?? 0).round()}%',
                            strong: true,
                          ),
                        ),
                        Container(width: 1, height: 34, color: c.border),
                        Expanded(
                          child: _Big(
                            label: s.classAverage,
                            // عيّنة الشعبة أصغر من أن تُقارن: «—» لا «0%».
                            value: o['class_average'] is num
                                ? '${(o['class_average'] as num).round()}%'
                                : '—',
                          ),
                        ),
                      ],
                    ),
                    if ((o['strongest'] ?? o['weakest']) != null) ...[
                      const SizedBox(height: 13),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          if ((o['strongest'] as String?)?.isNotEmpty ?? false)
                            Pill(
                              '${s.strongest}: ${o['strongest']}',
                              tone: Tone.success,
                            ),
                          if ((o['weakest'] as String?)?.isNotEmpty ?? false)
                            Pill(
                              '${s.weakest}: ${o['weakest']}',
                              tone: Tone.warm,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 13),
              // الترتيب كما وصل: الأضعف أولاً.
              for (final subject in d.subjects) ...[
                _SubjectCompareCard(subject: subject),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: c.muted)),
        const SizedBox(height: 4),
        Num(
          value,
          style: TextStyle(
            fontSize: strong ? 21 : 18,
            fontWeight: FontWeight.w800,
            color: strong ? c.primary : c.fg,
          ),
        ),
      ],
    );
  }
}

class _SubjectCompareCard extends StatelessWidget {
  const _SubjectCompareCard({required this.subject});

  final SubjectComparison subject;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final tone = toneFromName(subject.tone);

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  subject.courseName,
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
              Num(
                '${subject.studentPercent.round()}%',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.fg,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // العيّنة أصغر من أن تُقارَن: التسمية وحدها، بلا رسم.
          if (!subject.comparable) ...[
            Pill(
              subject.bandLabel.isEmpty ? s.notEnoughSample : subject.bandLabel,
              tone: Tone.muted,
            ),
          ] else ...[
            Pill(subject.bandLabel, tone: tone),
            const SizedBox(height: 11),
            _Bars(subject: subject),
            const SizedBox(height: 10),
            Row(
              children: [
                if (subject.rank != null && subject.of != null)
                  Text(
                    s.rankOf(subject.rank!, subject.of!),
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                const Spacer(),
                if (subject.gap != null)
                  Num(
                    '${subject.gap! > 0 ? '+' : ''}${subject.gap!.toStringAsFixed(1)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: subject.gap! >= 0 ? c.success : c.danger,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// ثلاثة أشرطة على مقياس واحد: الطالب، معدّل الشعبة، وأعلى علامة.
class _Bars extends StatelessWidget {
  const _Bars({required this.subject});

  final SubjectComparison subject;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Column(
      children: [
        _Bar(
          label: s.myPercent,
          value: subject.studentPercent,
          color: c.primary,
        ),
        const SizedBox(height: 7),
        if (subject.classAverage != null)
          _Bar(
            label: s.classAverage,
            value: subject.classAverage!,
            color: c.muted,
          ),
        if (subject.classHigh != null) ...[
          const SizedBox(height: 7),
          _Bar(label: s.classHigh, value: subject.classHigh!, color: c.success),
        ],
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: c.muted),
          ),
        ),
        Expanded(
          child: Meter(value: value / 100, color: color, height: 7),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Num(
            '${value.round()}%',
            style: TextStyle(fontSize: 10.5, color: c.muted),
          ),
        ),
      ],
    );
  }
}
