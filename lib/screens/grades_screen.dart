import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../state/app_state.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';

/// Grades: a ring showing the overall average and the standing in the section,
/// then one card per subject with a tinted bar — the prototype's `isGrades`.
class GradesScreen extends StatefulWidget {
  const GradesScreen({super.key});

  @override
  State<GradesScreen> createState() => _GradesScreenState();
}

class _GradesScreenState extends State<GradesScreen> {
  late Future<_GradesData> _future;
  String? _loadedFor;

  /// هل جرى التحميل الأول؟ عَلَمٌ صريح لا مقارنةُ قيم: المعلّم لا طالب
  /// مختاراً له، فـ `_loadedFor != student` تبقى `null != null` أي false،
  /// ولا يُهيَّأ `_future` أبداً فينهار البناء على `late`.
  bool _loaded = false;

  // لا `initState` هنا. التحميل يقرأ نصوص الواجهة عبر `Strings.of(context)`،
  // وهي تسجّل اعتماداً على `Localizations` — وذلك ممنوع قبل اكتمال
  // `initState`، فكان يرفع استثناءً عند كل فتح للشاشة. و
  // `didChangeDependencies` تعمل دائماً بعد `initState` وقبل أول `build`،
  // فهي المكان الصحيح للتحميل الأول والتحميل عند تبديل الابن معاً.

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final student = context.watch<AppState>().viewedStudent;
    if (!_loaded || _loadedFor != student) {
      _loaded = true;
      _loadedFor = student;
      _future = _load();
    }
  }

  Future<_GradesData> _load() async {
    final api = context.read<Api>();
    final student = context.read<AppState>().viewedStudent;
    // نلتقط النصوص قبل الانتظار: استخدام context بعد await غير آمن
    // لأن الودجة قد تكون أُزيلت.
    final strings = Strings.of(context);

    final grades = await api.termGrades(student: student);
    // Standing is a separate query and is nice-to-have: a failure there must
    // not cost the user their grades.
    Map<String, dynamic>? standing;
    try {
      standing = await api.classStanding(student: student);
    } catch (_) {
      standing = null;
    }
    return _GradesData(grades: grades, standing: standing, s: strings);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<_GradesData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 110, radius: 20),
              SizedBox(height: 13),
              Skeleton(height: 92, radius: 17),
              SizedBox(height: 13),
              Skeleton(height: 92, radius: 17),
            ],
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorView(
            error: error,
            title: s.cannotLoadGrades,
            onRetry: () => setState(() {
              _future = _load();
            }),
          );
        }

        final data = snapshot.data!;
        final subjects = data.subjects;
        final overall = data.overallPercentage;

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // قبل اعتماد النتائج لا معدّل فصل: حلقةٌ فارغة تُقرأ صفراً،
                  // وهي ليست صفراً — فنعرض رمزاً محايداً بدلها.
                  if (data.showsOverall)
                    _AverageRing(percentage: overall)
                  else
                    _PendingRing(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          data.termLabel,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                        // السنة والفصل: علامات فصل مضى يجب ألّا تُقرأ
                        // على أنها علامات هذا الفصل.
                        if (data.periodLabel.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            data.periodLabel,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                        if (data.showsOverall &&
                            data.overallTotalLabel != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(
                                L('المجموع: ', 'Total: ').of(context),
                                style: TextStyle(fontSize: 12, color: c.muted),
                              ),
                              Num(
                                data.overallTotalLabel!,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (data.standingLabel != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            data.standingLabel!,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                        ],
                        if (data.gradeLabel != null) ...[
                          const SizedBox(height: 8),
                          Pill(data.gradeLabel!, tone: toneForScore(overall)),
                        ] else if (!data.showsOverall) ...[
                          const SizedBox(height: 8),
                          Text(
                            s.overallHidden,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.5,
                              color: c.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 13),
            if (subjects.isEmpty)
              EmptyState(
                icon: Icons.grade_rounded,
                title: s.noGradesYet,
                subtitle: s.gradesAppearWhenPublished,
              )
            else ...[
              // العلامات موجودة لكنها مطويّة — نقول ذلك مرة واحدة.
              if (subjects.any((x) => x.components.isNotEmpty)) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 11, right: 2, left: 2),
                  child: Row(
                    children: [
                      Icon(Icons.touch_app_rounded, size: 15, color: c.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          s.tapForDetails,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              for (final subject in subjects) ...[
                _SubjectCard(subject: subject),
                const SizedBox(height: 13),
              ],
              // The full transcript — every term on record, not just this one.
              OutlinedButton(
                onPressed: () => showAppSheet<void>(
                  context,
                  child: const _AcademicRecordSheet(),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.primary,
                  side: BorderSide(color: c.border),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.history_edu_rounded, size: 19),
                    const SizedBox(width: 8),
                    Text(
                      s.fullRecord,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The academic record: results across every term the school holds, from
/// `gradebook.academic_record`.
class _AcademicRecordSheet extends StatefulWidget {
  const _AcademicRecordSheet();

  @override
  State<_AcademicRecordSheet> createState() => _AcademicRecordSheetState();
}

class _AcademicRecordSheetState extends State<_AcademicRecordSheet> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .academicRecord(student: context.read<AppState>().viewedStudent);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: s.academicRecord),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  return ErrorView(error: error, title: s.cannotLoadRecord);
                }

                final data = snapshot.data ?? const <String, dynamic>{};
                // `academic_record` answers {periods: [...]}, one entry per term.
                final terms =
                    (data['periods'] ??
                            data['terms'] ??
                            data['records'] ??
                            data['items'])
                        as List?;
                if (terms == null || terms.isEmpty) {
                  return EmptyState(
                    icon: Icons.history_edu_rounded,
                    title: s.noRecordYet,
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: terms.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 11),
                  itemBuilder: (context, i) {
                    final term = terms[i] as Map<String, dynamic>;
                    final pct =
                        (term['percentage'] ?? term['average']) as num? ?? 0;
                    return AppCard(
                      radius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  (term['academic_term'] ??
                                          term['term'] ??
                                          term['label'] ??
                                          '')
                                      as String,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.fg,
                                  ),
                                ),
                                if (term['academic_year'] != null) ...[
                                  const SizedBox(height: 3),
                                  Num(
                                    '${term['academic_year']}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Num(
                            '${pct.round()}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Pill(
                            bandLabel(pct.toDouble(), s),
                            tone: toneForScore(pct.toDouble()),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// حلقة «بانتظار الاعتماد» — بديل الحلقة الرقمية قبل نشر النتائج.
class _PendingRing extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: 74,
      height: 74,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.secondary,
        border: Border.all(color: c.border, width: 2),
      ),
      child: Icon(Icons.hourglass_top_rounded, size: 26, color: c.muted),
    );
  }
}

/// The prototype's conic-gradient ring around the overall average.
class _AverageRing extends StatelessWidget {
  const _AverageRing({required this.percentage});

  final double percentage;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: 74,
      height: 74,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 74,
            height: 74,
            child: CircularProgressIndicator(
              value: (percentage / 100).clamp(0, 1),
              strokeWidth: 8,
              backgroundColor: c.secondary,
              valueColor: AlwaysStoppedAnimation(c.primary),
              strokeCap: StrokeCap.round,
            ),
          ),
          Num(
            '${percentage.round()}%',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة مادة تُفتح على علامات الفصل.
///
/// المعدّل وحده لا يكفي العائلة: ما ينتظرونه هو العلامة نفسها ساعةَ
/// رصدها. لذلك يفتح الضغط تفصيلاً بكل مكوّن ودرجته ووزنه ومتوسط الشعبة.
class _SubjectCard extends StatefulWidget {
  const _SubjectCard({required this.subject});

  final _SubjectRow subject;

  @override
  State<_SubjectCard> createState() => _SubjectCardState();
}

class _SubjectCardState extends State<_SubjectCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final subject = widget.subject;
    final tone = toneForScore(subject.percentage);

    final marks = subject.components;

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      onTap: marks.isEmpty ? null : () => setState(() => _open = !_open),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  subject.name,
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
              if (subject.scoreLabel.isNotEmpty)
                Num(
                  subject.scoreLabel,
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              const SizedBox(width: 8),
              Pill(subject.gradeLabel, tone: tone),
            ],
          ),
          const SizedBox(height: 10),
          Meter(value: subject.percentage / 100, color: c.solid(tone)),
          const SizedBox(height: 9),
          Row(
            children: [
              if (subject.teacher != null && subject.teacher!.isNotEmpty)
                Expanded(
                  child: Text(
                    subject.teacher!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                )
              else
                const Spacer(),
              if (marks.isEmpty)
                Text(
                  s.noTermMarks,
                  style: TextStyle(fontSize: 11, color: c.muted),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.marksCount(marks.length),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.primary,
                      ),
                    ),
                    const SizedBox(width: 3),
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
          ),
          if (_open && marks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: c.border),
            const SizedBox(height: 12),
            for (final m in marks) ...[
              _MarkRow(mark: m),
              const SizedBox(height: 11),
            ],
            // كيف كانت المادة عند بقية الشعبة والصف — سياقٌ للعلامة.
            if (subject.sectionAverage != null || subject.gradeAverage != null)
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
                child: Row(
                  children: [
                    if (subject.sectionAverage != null)
                      Expanded(
                        child: _Stat(
                          label: subject.sectionName ?? s.sectionAverage,
                          value: '${subject.sectionAverage!.round()}%',
                        ),
                      ),
                    if (subject.gradeAverage != null)
                      Expanded(
                        child: _Stat(
                          label: s.gradeAverage,
                          value: '${subject.gradeAverage!.round()}%',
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

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 10.5, color: c.muted),
        ),
        const SizedBox(height: 3),
        Num(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
      ],
    );
  }
}

/// صفّ علامة واحدة: اسمها ونوعها ودرجتها ووزنها وموقعها من الشعبة.
class _MarkRow extends StatelessWidget {
  const _MarkRow({required this.mark});

  final _Component mark;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final tone = toneForScore(mark.percentage);
    final (_, fg) = c.tone(tone);
    final diff = mark.vsClass;

    return Column(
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
                    mark.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        serverLabel(
                          context,
                          componentTypeLabels,
                          mark.typeCode,
                          mark.typeLabel,
                        ),
                        style: TextStyle(fontSize: 10.5, color: c.muted),
                      ),
                      if (mark.weight > 0)
                        Text(
                          '· ${s.weightLabel} ${trimNum(mark.weight)}%',
                          style: TextStyle(fontSize: 10.5, color: c.muted),
                        ),
                      if (mark.isBonus) Pill(s.bonusMark, tone: Tone.info),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Num(
                  mark.scoreLabel,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Num(
                  '${mark.percentage.round()}%',
                  style: TextStyle(fontSize: 10.5, color: c.muted),
                ),
              ],
            ),
          ],
        ),
        if (diff != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                diff > 0.5
                    ? Icons.trending_up_rounded
                    : diff < -0.5
                    ? Icons.trending_down_rounded
                    : Icons.trending_flat_rounded,
                size: 14,
                color: diff > 0.5
                    ? c.success
                    : diff < -0.5
                    ? c.danger
                    : c.muted,
              ),
              const SizedBox(width: 5),
              Text(
                diff > 0.5
                    ? s.aboveClass
                    : diff < -0.5
                    ? s.belowClass
                    : s.sameAsClass,
                style: TextStyle(fontSize: 10.5, color: c.muted),
              ),
              const SizedBox(width: 5),
              Num(
                '(${s.classAverage} ${mark.classAverage!.round()}%)',
                style: TextStyle(fontSize: 10.5, color: c.muted),
              ),
            ],
          ),
        ],
        if ((mark.remarks ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: c.secondary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${s.teacherRemark}: ${mark.remarks}',
              style: TextStyle(fontSize: 11, height: 1.6, color: c.muted),
            ),
          ),
        ],
      ],
    );
  }
}

/// The prototype colours grades by band: excellent through weak.
Tone toneForScore(double percentage) {
  if (percentage >= 90) return Tone.success;
  if (percentage >= 80) return Tone.primary;
  if (percentage >= 70) return Tone.warm;
  return Tone.danger;
}

/// تسمية التقدير مقابل رمزه الثابت (A+، B…)، بلغة الشاشة.
///
/// نُفضّل الرمز لأنه لا يتغيّر، ونرجع لنصّ الخادم إن جاء رمز لا نعرفه،
/// ثم للحساب المحلي إن لم يأتِ شيء — فلا يبقى الحقل فارغاً أبداً.
String bandFor(Strings s, String? code, String? serverText, double percentage) {
  final known = gradeBandLabels[code];
  if (known != null) return known.call(s.language);
  if (serverText != null && serverText.isNotEmpty) return serverText;
  return bandLabel(percentage, s);
}

/// تسمية التقدير، بلغة الشاشة الحالية.
String bandLabel(double percentage, Strings s) {
  if (percentage >= 90) return s.excellent;
  if (percentage >= 80) return s.veryGood;
  if (percentage >= 70) return s.good;
  if (percentage >= 60) return s.acceptable;
  return s.weak;
}

/// علامة واحدة رُصدت خلال الفصل: امتحان، واجب، مشاركة…
///
/// هذه هي ما ينتظره الطالب وولي الأمر لحظةَ رصد المعلّم للعلامة، لا معدّل
/// المادة وحده. الخادم لا يرسل للعائلة إلا المكوّنات المنشورة التي حلّ
/// تاريخ إظهارها.
class _Component {
  _Component({
    required this.name,
    required this.typeCode,
    required this.typeLabel,
    required this.score,
    required this.maxScore,
    required this.percentage,
    required this.weight,
    required this.isBonus,
    required this.gradeCode,
    required this.gradeLabel,
    this.emoji,
    this.remarks,
    this.classAverage,
  });

  factory _Component.fromJson(Map<String, dynamic> row) {
    final pct = (row['percentage'] as num?)?.toDouble() ?? 0;
    return _Component(
      name: (row['component_name'] ?? '') as String,
      typeCode: (row['component_type'] ?? '') as String,
      typeLabel: (row['type_label'] ?? '') as String,
      score: (row['score'] as num?)?.toDouble() ?? 0,
      maxScore: (row['max_score'] as num?)?.toDouble() ?? 0,
      percentage: pct,
      weight: (row['weight'] as num?)?.toDouble() ?? 0,
      isBonus: row['is_bonus'] == true,
      gradeCode: (row['grade'] ?? '') as String,
      gradeLabel: (row['label'] ?? '') as String,
      emoji: row['emoji'] as String?,
      remarks: row['remarks'] as String?,
      classAverage: (row['class_average'] as num?)?.toDouble(),
    );
  }

  final String name;
  final String typeCode;
  final String typeLabel;
  final double score;
  final double maxScore;
  final double percentage;
  final double weight;
  final bool isBonus;
  final String gradeCode;
  final String gradeLabel;
  final String? emoji;
  final String? remarks;
  final double? classAverage;

  /// «18/20» — الرقم الذي رصده المعلّم، لا نسبة محسوبة عنه.
  String get scoreLabel => maxScore > 0
      ? '${trimNum(score)}/${trimNum(maxScore)}'
      : '${percentage.round()}%';

  /// الفارق عن الشعبة، حين يرسله الخادم.
  double? get vsClass =>
      classAverage == null ? null : percentage - classAverage!;
}

/// أرقام العلامات بلا كسور زائدة: «18» لا «18.0»، و«17.5» تبقى كما هي.
String trimNum(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

class _SubjectRow {
  _SubjectRow({
    required this.name,
    required this.percentage,
    required this.scoreLabel,
    required this.gradeLabel,
    required this.components,
    this.teacher,
    this.sectionAverage,
    this.gradeAverage,
    this.sectionName,
  });

  final String name;
  final double percentage;
  final String scoreLabel;
  final String gradeLabel;

  /// تفصيل علامات الفصل لهذه المادة.
  final List<_Component> components;
  final String? teacher;
  final double? sectionAverage;
  final double? gradeAverage;
  final String? sectionName;
}

class _GradesData {
  _GradesData({required this.grades, required this.s, this.standing});

  final Map<String, dynamic> grades;
  final Map<String, dynamic>? standing;

  /// نصوص الواجهة: التسميات المحسوبة هنا تحتاج لغة الشاشة.
  final Strings s;

  /// `gradebook.term_grades` answers {student, subjects[], overall, …}. Each
  /// subject carries `course`, a weighted `final`/`percentage`, and a `label`
  /// already translated to Arabic — verified against the live site.
  List<_SubjectRow> get subjects {
    final raw =
        (grades['subjects'] ?? grades['courses'] ?? grades['items']) as List?;
    if (raw == null) return const [];
    return raw.cast<Map<String, dynamic>>().map((row) {
      final percentage =
          (row['percentage'] as num?)?.toDouble() ??
          (row['final'] as num?)?.toDouble() ??
          0;
      // The certificate scale first: a subject printed out of 200 reads
      // «170/200», and weighs double in the overall.
      final score =
          (row['certificate_mark'] as num?)?.toDouble() ??
          (row['score'] as num?)?.toDouble();
      final max =
          (row['certificate_max'] as num?)?.toDouble() ??
          (row['max'] as num?)?.toDouble();
      return _SubjectRow(
        name: (row['course'] ?? row['subject'] ?? row['name']) as String? ?? '',
        percentage: percentage,
        // «مرض / غير مرض» subjects print the verdict, not a mark.
        scoreLabel: row['pass_fail'] == true && row['verdict'] != null
            ? row['verdict'] as String
            : score != null && max != null
            ? '${score.round()}/${max.round()}'
            : '${percentage.round()}%',
        // التقدير بلغة الشاشة: الخادم يرسل العربية وحدها، والرمز ثابت.
        gradeLabel: bandFor(
          s,
          row['grade'] as String?,
          row['label'] as String?,
          percentage,
        ),
        components: ((row['components'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(_Component.fromJson)
            .toList(),
        teacher: row['teacher'] as String?,
        sectionAverage: (row['section_average'] as num?)?.toDouble(),
        gradeAverage: (row['grade_average'] as num?)?.toDouble(),
        sectionName: row['section_name'] as String?,
      );
    }).toList();
  }

  /// هل اعتُمد الفصل؟ الخادم يخفي معدّل الفصل عن العائلة قبل الاعتماد،
  /// ويشرح السبب في `overall_hidden_reason`.
  bool get showsOverall => grades['shows_overall'] != false;

  String? get academicYear => grades['academic_year'] as String?;
  String? get academicTerm => grades['academic_term'] as String?;

  /// «612 / 700» — the sum of certificate marks over their maxima.
  String? get overallTotalLabel {
    final total = grades['overall_total'] as num?;
    final outOf = grades['overall_out_of'] as num?;
    if (total == null || outOf == null || outOf == 0) return null;
    return '${fmtNum(total)} / ${fmtNum(outOf)}';
  }

  double get overallPercentage {
    // The live payload calls it `overall` (with `overall_precise` alongside).
    final direct =
        (grades['overall'] ??
                grades['overall_precise'] ??
                grades['percentage'] ??
                grades['average'])
            as num?;
    if (direct != null) return direct.toDouble();
    final rows = subjects;
    if (rows.isEmpty) return 0;
    return rows.map((r) => r.percentage).reduce((a, b) => a + b) / rows.length;
  }

  /// «2025-2026 · الفصل الأول» — السياق الزمني للعلامات المعروضة.
  String get periodLabel => [
    ?academicYear,
    ?academicTerm,
  ].where((v) => v.isNotEmpty).join(' · ').bidi;

  String get termLabel {
    final term = grades['academic_term'] as String?;
    return term != null && term.isNotEmpty
        ? s.termAverage(term)
        : s.overallAverage;
  }

  /// `overall_grade` غلافٌ فيه {grade,label,emoji,percentage} — لا نصّ.
  /// قراءته كنصّ كانت تُسقط الشاشة عند كل فصل معتمَد.
  String? get gradeLabel {
    if (!showsOverall) return null;
    final wrapped = grades['overall_grade'];
    if (wrapped is Map) {
      return bandFor(
        s,
        wrapped['grade'] as String?,
        wrapped['label'] as String?,
        overallPercentage,
      );
    }
    if (wrapped is String && wrapped.isNotEmpty) return wrapped;
    final rows = subjects;
    return rows.isEmpty ? null : bandLabel(overallPercentage, s);
  }

  /// "الترتيب 4 من 28 في الشعبة", when the backend can work it out.
  ///
  /// `class_standing` answers {available, rank, classSize, …} in camelCase,
  /// and sets `available:false` when there is nothing to compare against.
  String? get standingLabel {
    final data = standing;
    if (data == null || data['available'] == false) return null;
    final rank = (data['rank'] as num?)?.toInt();
    final outOf =
        (data['classSize'] ?? data['out_of'] ?? data['total']) as num?;
    if (rank == null || outOf == null) return null;
    return s.rankInClass(rank, outOf.toInt());
  }
}
