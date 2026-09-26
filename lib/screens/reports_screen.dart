import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/class_picker.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import '../widgets/bidi_text.dart';

extension ReportsApi on Api {
  /// التقارير في نداء واحد: `{academic, attendance, financial, academic_year}`.
  /// المعلّم يرى شعبه فقط، والمالية للإدارة (`financial` تصل null لغيرها).
  Future<Map<String, dynamic>> reportsOverview() async =>
      asMap(await client.get<dynamic>('reports.overview'));
}

/// الأشهر كما يكتبها الخادم (بالأسماء الشامية) ← الإنجليزية.
const _months = {
  'كانون الثاني': 'Jan',
  'شباط': 'Feb',
  'آذار': 'Mar',
  'نيسان': 'Apr',
  'أيار': 'May',
  'حزيران': 'Jun',
  'تموز': 'Jul',
  'آب': 'Aug',
  'أيلول': 'Sep',
  'تشرين الأول': 'Oct',
  'تشرين الثاني': 'Nov',
  'كانون الأول': 'Dec',
};

String _month(BuildContext context, String m) =>
    Strings.of(context).isArabic ? m : (_months[m] ?? m);

/// لون الشريط حسب النسبة: أخضر ثم برتقالي ثم أحمر.
Color _rateColor(BuildContext context, double rate) {
  final c = context.c;
  return rate >= 85
      ? c.success
      : rate >= 70
      ? c.warm
      : c.danger;
}

/// التقارير: الأداء الأكاديمي والحضور، والتحصيل المالي للإدارة.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .reportsOverview();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final focus = ClassFocus.of(context);
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: const [
              Skeleton(height: 92, radius: 19),
              SizedBox(height: 13),
              Skeleton(height: 200, radius: 20),
            ],
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: s.cannotLoadReports,
            onRetry: () => setState(() {
              _future = context.read<Api>().reportsOverview();
            }),
          );
        }
        final d = snap.data!;
        final academic = d.obj('academic');
        final attendance = d.obj('attendance');
        final financial = d['financial'] is Map ? d.obj('financial') : null;
        final subjects = academic.objs('by_subject');
        final average = subjects.isEmpty
            ? 0
            : subjects.fold<double>(0, (a, r) => a + r.dbl('average')) /
                  subjects.length;
        return RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _future = context.read<Api>().reportsOverview();
            });
            await _future;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              if (d.str('academic_year').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    L(
                      'العام الدراسي ${ltr(d.str('academic_year'))}',
                      'Academic year ${d.str('academic_year')}',
                    ).of(context),
                    style: TextStyle(fontSize: 12, color: context.c.muted),
                  ),
                ),
              StatRow(
                tiles: [
                  StatTile(
                    value: '${average.round()}%',
                    label: L('المعدل العام', 'Average').of(context),
                  ),
                  StatTile(
                    value: '${fmtNum(attendance.dbl('overall'))}%',
                    label: L('نسبة الحضور', 'Attendance').of(context),
                    tone: Tone.success,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              StatRow(
                tiles: [
                  StatTile(
                    value: '${subjects.length}',
                    label: L('مواد مقيّمة', 'Subjects marked').of(context),
                    tone: Tone.info,
                  ),
                  if (financial != null)
                    StatTile(
                      value:
                          '${fmtNum(financial.obj('totals').dbl('collection_rate'))}%',
                      label: L('نسبة التحصيل', 'Collected').of(context),
                      tone: Tone.warm,
                    )
                  else
                    StatTile(
                      value: '${academic.objs('top_students').length}',
                      label: L('في قائمة الأوائل', 'Top pupils').of(context),
                      tone: Tone.warm,
                    ),
                ],
              ),
              SectionLabel(L('الأداء حسب المادة', 'By subject').of(context)),
              _BarsCard(
                empty: L('لا توجد نتائج مسجّلة', 'No results yet').of(context),
                rows: [
                  for (final r in subjects)
                    (
                      r.str('subject'),
                      r.dbl('average'),
                      '${r.integer('results')}',
                    ),
                ],
              ),
              if (academic.objs('by_grade').isNotEmpty) ...[
                SectionLabel(L('الأداء حسب الصف', 'By grade').of(context)),
                _BarsCard(
                  empty: '',
                  rows: [
                    for (final r in academic.objs('by_grade'))
                      (r.str('grade'), r.dbl('average'), ''),
                  ],
                ),
              ],
              SectionLabel(
                L('نسبة الحضور الشهرية', 'Attendance by month').of(context),
              ),
              _MonthlyCard(
                months: [
                  for (final m in attendance.objs('monthly'))
                    (_month(context, m.str('month')), m.dbl('rate')),
                ],
              ),
              SectionLabel(L('الأوائل', 'Top pupils').of(context)),
              _BarsCard(
                empty: L(
                  'لا توجد نتائج كافية',
                  'Not enough results',
                ).of(context),
                numbered: true,
                rows: [
                  for (final r in academic.objs('top_students'))
                    (r.str('student_name'), r.dbl('average'), ''),
                ],
              ),
              SectionLabel(
                L('الحضور حسب الشعبة', 'Attendance by section').of(context),
              ),
              _BarsCard(
                empty: L('لا توجد بيانات', 'No data').of(context),
                highlight: focus,
                rows: [
                  for (final g in attendance.objs('by_group'))
                    (
                      g.str('student_group'),
                      g.dbl('rate'),
                      L(
                        '${g.integer('total')} سجل',
                        '${g.integer('total')} records',
                      ).of(context),
                    ),
                ],
              ),
              if (financial != null) ..._finance(financial),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _finance(Map<String, dynamic> f) {
    final c = context.c;
    final totals = f.obj('totals');
    return [
      SectionLabel(L('التحصيل المالي', 'Collection').of(context)),
      StatRow(
        tiles: [
          StatTile(
            value: money(totals.dbl('total')),
            label: L('المطلوب', 'Billed').of(context),
          ),
          StatTile(
            value: money(totals.dbl('collected')),
            label: L('المُحصّل', 'Collected').of(context),
            tone: Tone.success,
          ),
          StatTile(
            value: money(totals.dbl('outstanding')),
            label: L('المتبقي', 'Outstanding').of(context),
            tone: Tone.danger,
          ),
        ],
      ),
      const SizedBox(height: 10),
      AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final m in f.objs('monthly')) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _month(context, m.str('month')),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ),
                  Num(
                    '${money(m.dbl('collected'))} / ${money(m.dbl('expected'))}',
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Meter(
                value: m.dbl('expected') == 0
                    ? 0
                    : (m.dbl('collected') / m.dbl('expected'))
                          .clamp(0, 1)
                          .toDouble(),
                color: c.success,
              ),
              const SizedBox(height: 10),
            ],
            if (f.objs('monthly').isEmpty)
              Text(
                L('لا توجد بيانات مالية', 'No billing data').of(context),
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted),
              ),
          ],
        ),
      ),
      SectionLabel(L('التحصيل حسب الصف', 'By grade').of(context)),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, p) in f.objs('by_program').indexed) ...[
              if (i > 0) Divider(height: 1, color: c.border),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.str('program'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            L(
                              '${p.integer('invoices')} فاتورة',
                              '${p.integer('invoices')} invoices',
                            ).of(context),
                            style: TextStyle(fontSize: 11, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Num(
                          money(p.dbl('collected')),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                        Num(
                          money(p.dbl('outstanding')),
                          style: TextStyle(fontSize: 11.5, color: c.danger),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

/// صفوف أفقية: اسم ونسبة وشريط، مع شرح صغير اختياري.
class _BarsCard extends StatelessWidget {
  const _BarsCard({
    required this.rows,
    required this.empty,
    this.numbered = false,
    this.highlight,
  });

  final List<(String, double, String)> rows;
  final String empty;
  final bool numbered;
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: rows.isEmpty
          ? Text(
              empty,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.muted),
            )
          : Column(
              children: [
                for (final (i, (name, value, note)) in rows.indexed)
                  Container(
                    margin: EdgeInsets.only(top: i == 0 ? 0 : 10),
                    padding: name == highlight
                        ? const EdgeInsets.all(8)
                        : EdgeInsets.zero,
                    decoration: name == highlight
                        ? BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          )
                        : null,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            if (numbered) ...[
                              Num(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: c.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            if (note.isNotEmpty) ...[
                              Text(
                                note,
                                style: TextStyle(fontSize: 11, color: c.muted),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Num(
                              '${fmtNum(value)}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Meter(
                          value: (value / 100).clamp(0, 1).toDouble(),
                          color: _rateColor(context, value),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// أعمدة الحضور الشهري.
class _MonthlyCard extends StatelessWidget {
  const _MonthlyCard({required this.months});

  final List<(String, double)> months;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (months.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(14),
        child: Text(
          L('لا توجد بيانات حضور', 'No attendance data').of(context),
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted),
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
      child: SizedBox(
        height: 170,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (label, rate) in months)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Num(
                      '${rate.round()}%',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 110 * (rate / 100).clamp(0.02, 1),
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: _rateColor(context, rate),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, color: c.muted),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
