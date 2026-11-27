import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/absence_api.dart';
import '../api/api.dart';
import '../api/school_sheets_api.dart' show isoDate;
import '../l10n/strings.dart';
import '../models/json.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';
import '../widgets/kit.dart';

/// «تقرير الغياب» on the phone — the web's `app.absence-report.tsx`.
///
/// For the office (and a teacher, over their sections): who was away in the
/// period, with the guardians to call one tap away, and the pupils whose
/// absences add up. For a family: their child's days, month by month. The
/// server decides the scope and whether numbers may be shown at all.
class AbsenceReportScreen extends StatefulWidget {
  const AbsenceReportScreen({super.key});

  @override
  State<AbsenceReportScreen> createState() => _AbsenceReportScreenState();
}

enum _Span { today, week, month, term }

class _AbsenceReportScreenState extends State<AbsenceReportScreen> {
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .absenceOptions();
  _Span _span = _Span.today;
  String? _program;
  String? _section;
  Future<Map<String, dynamic>>? _report;
  String? _loadedFor;

  String _t(String ar, String en) => context.isArabic ? ar : en;

  (String, String) _range(Map<String, dynamic> o) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return switch (_span) {
      _Span.today => (isoDate(today), isoDate(today)),
      _Span.week => (
        isoDate(today.subtract(Duration(days: today.weekday % 7))),
        isoDate(today),
      ),
      _Span.month => (
        isoDate(DateTime(today.year, today.month, 1)),
        isoDate(today),
      ),
      _Span.term => (
        o.obj('defaultRange').str('dateFrom', isoDate(today)),
        o.obj('defaultRange').str('dateTo', isoDate(today)),
      ),
    };
  }

  void _load(Map<String, dynamic> o) {
    final (from, to) = _range(o);
    final app = context.read<AppState>();
    final family = o.flag('family');
    setState(() {
      _report = family && app.viewedStudent != null
          ? context.read<Api>().absenceStudentFile(
              student: app.viewedStudent!,
              dateFrom: from,
              dateTo: to,
            )
          : context.read<Api>().absenceReport(
              dateFrom: from,
              dateTo: to,
              program: _program,
              section: _section,
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final app = context.watch<AppState>();
    return FutureBuilder<Map<String, dynamic>>(
      future: _options,
      builder: (context, os) {
        if (os.hasError) return ErrorView(error: os.error, title: s.errGeneric);
        final o = os.data;
        if (o == null) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Skeleton(height: 240, radius: 20),
          );
        }
        final family = o.flag('family');
        if (family && _span == _Span.today && _report == null) {
          _span = _Span.term;
        }
        final key = '${app.viewedStudent}';
        if (_report == null || _loadedFor != key) {
          _loadedFor = key;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _load(o);
          });
        }
        final sections = [
          for (final x in o.objs('sections'))
            if (_program == null || x.str('program') == _program) x,
        ];
        return RefreshIndicator(
          onRefresh: () async => _load(o),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
            children: [
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final sp in _Span.values)
                      if (!family || sp != _Span.today)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            selected: _span == sp,
                            onSelected: (_) {
                              _span = sp;
                              _load(o);
                            },
                            label: Text(switch (sp) {
                              _Span.today => _t('اليوم', 'Today'),
                              _Span.week => _t('هذا الأسبوع', 'This week'),
                              _Span.month => _t('هذا الشهر', 'This month'),
                              _Span.term => _t('الفصل', 'Term'),
                            }),
                          ),
                        ),
                  ],
                ),
              ),
              if (!family && o.objs('programs').isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _Dropdown(
                        hint: _t('كل الصفوف', 'All grades'),
                        value: _program,
                        items: [
                          for (final p in o.objs('programs'))
                            (p.str('id'), p.str('label', p.str('id'))),
                        ],
                        onChanged: (v) {
                          _program = v;
                          _section = null;
                          _load(o);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Dropdown(
                        hint: _t('كل الشعب', 'All sections'),
                        value: _section,
                        items: [
                          for (final x in sections)
                            (x.str('id'), x.str('label', x.str('id'))),
                        ],
                        onChanged: (v) {
                          _section = v;
                          _load(o);
                        },
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              FutureBuilder<Map<String, dynamic>>(
                future: _report,
                builder: (context, rs) {
                  if (_report == null ||
                      rs.connectionState == ConnectionState.waiting) {
                    return const Skeleton(height: 280, radius: 20);
                  }
                  if (rs.hasError) {
                    return ErrorView(
                      error: rs.error,
                      title: s.errGeneric,
                      onRetry: () => _load(o),
                    );
                  }
                  final d = rs.data ?? const <String, dynamic>{};
                  return family
                      ? _StudentFile(d: d, showsContacts: false)
                      : _Report(d: d, range: _range(o));
                },
              ),
              const SizedBox(height: 8),
              Text(
                _t(
                  'الغياب بعذر لا يُحسب غياباً في النسب.',
                  'Excused absences do not count against the rate.',
                ),
                style: TextStyle(fontSize: 11, color: c.muted),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String hint;
  final String? value;
  final List<(String, String)> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          isExpanded: true,
          value: items.any((i) => i.$1 == value) ? value : null,
          hint: Text(hint, style: TextStyle(fontSize: 12.5, color: c.muted)),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text(hint)),
            for (final i in items)
              DropdownMenuItem<String?>(
                value: i.$1,
                child: Text(i.$2, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

String _rate(Object? v) => v is num ? '${fmtNum(v, digits: 1)}%' : '—';

class _Report extends StatelessWidget {
  const _Report({required this.d, required this.range});

  final Map<String, dynamic> d;
  final (String, String) range;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    String t(String a, String e) => ar ? a : e;
    if (d.flag('empty') || d.obj('summary').isEmpty) {
      return EmptyState(
        icon: Icons.event_available_outlined,
        title: t(
          'لا يوجد حضور مسجّل في هذه الفترة',
          'No attendance recorded in this period',
        ),
      );
    }
    final sm = d.obj('summary');
    final contacts = d.flag('showsContacts');
    final absentees = d.objs('absentees');
    final students = [
      for (final st in d.objs('students'))
        if (st.integer('absent') + st.integer('excused') > 0) st,
    ]..sort((a, b) => b.integer('absent').compareTo(a.integer('absent')));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
          children: [
            KpiCard(
              label: t('نسبة الحضور', 'Attendance rate'),
              value: _rate(sm['rate']),
              note: t(
                '${sm.integer('schoolDays')} يوم دراسي',
                '${sm.integer('schoolDays')} school days',
              ),
              icon: Icons.how_to_reg_rounded,
              tone: Tone.success,
            ),
            KpiCard(
              label: t('غياب', 'Absences'),
              value: '${sm.integer('absent')}',
              note: t(
                'بعذر: ${sm.integer('excused')}',
                'Excused: ${sm.integer('excused')}',
              ),
              icon: Icons.person_off_rounded,
              tone: Tone.danger,
            ),
            KpiCard(
              label: t('طلاب غابوا', 'Pupils away'),
              value: '${sm.integer('absentStudents')}',
              note: t(
                'من ${sm.integer('students')}',
                'of ${sm.integer('students')}',
              ),
              icon: Icons.groups_rounded,
              tone: Tone.warm,
            ),
            KpiCard(
              label: t('غياب متكرر', 'Chronic'),
              value: '${sm.integer('chronic')}',
              note: t(
                'غياب متواصل الآن: ${sm.integer('currentStreaks')}',
                'In a run now: ${sm.integer('currentStreaks')}',
              ),
              icon: Icons.warning_amber_rounded,
              tone: sm.integer('chronic') > 0 ? Tone.danger : Tone.success,
            ),
          ],
        ),
        if (absentees.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            t('الغائبون', 'Away'),
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 8),
          for (final a in absentees.take(150))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                onTap: () =>
                    _openFile(context, a.str('student'), range, contacts),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            a.str('name'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                        Pill(
                          a.str('statusLabel', a.str('status')),
                          tone: a.str('status') == 'Absent'
                              ? Tone.danger
                              : Tone.warm,
                        ),
                      ],
                    ),
                    Text(
                      [
                        a.str('sectionLabel'),
                        if (!(d.obj('period').flag('singleDay')))
                          '${a.str('weekday')} ${a.str('date').replaceAll('-', '/')}',
                        if (a.str('reason').isNotEmpty) a.str('reason'),
                      ].join(' · '),
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                    if (contacts)
                      for (final g in a.objs('guardians'))
                        if (g.str('mobile').isNotEmpty) _GuardianLine(g: g),
                  ],
                ),
              ),
            ),
          if (d.flag('truncated'))
            Text(
              t(
                'القائمة مختصرة — ضيّق الفترة أو الشعبة.',
                'List shortened — narrow the period or section.',
              ),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
        ],
        if (students.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            t('الأكثر غياباً', 'Most absent'),
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 8),
          for (final st in students.take(30))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                padding: const EdgeInsets.all(12),
                onTap: () =>
                    _openFile(context, st.str('student'), range, contacts),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            st.str('name'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            [
                              st.str('sectionLabel'),
                              if (st.integer('currentStreak') > 1)
                                t(
                                  'غائب منذ ${st.integer('currentStreak')} أيام متتالية',
                                  'Away ${st.integer('currentStreak')} days in a row',
                                ),
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: st.integer('currentStreak') > 1
                                  ? c.danger
                                  : c.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Num(
                          '${st.integer('absent')}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: c.danger,
                          ),
                        ),
                        Text(
                          t('غياب', 'absent'),
                          style: TextStyle(fontSize: 10, color: c.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  static void _openFile(
    BuildContext context,
    String student,
    (String, String) range,
    bool contacts,
  ) {
    showAppSheet<void>(
      context,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: FutureBuilder<Map<String, dynamic>>(
          future: context.read<Api>().absenceStudentFile(
            student: student,
            dateFrom: range.$1,
            dateTo: range.$2,
          ),
          builder: (context, fs) {
            if (fs.hasError) {
              return ErrorView(
                error: fs.error,
                title: Strings.of(context).errGeneric,
              );
            }
            if (!fs.hasData) return const Skeleton(height: 260, radius: 20);
            return SingleChildScrollView(
              child: _StudentFile(
                d: fs.data!,
                showsContacts: contacts,
                withHeader: true,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GuardianLine extends StatelessWidget {
  const _GuardianLine({required this.g});

  final Map<String, dynamic> g;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final mobile = g.str('mobile');
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(Icons.person_rounded, size: 15, color: c.muted),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              [
                g.str('name'),
                g.str('relation'),
              ].where((x) => x.isNotEmpty).join(' · '),
              style: TextStyle(fontSize: 12, color: c.fg),
            ),
          ),
          TextButton.icon(
            onPressed: () => launchUrl(Uri(scheme: 'tel', path: mobile)),
            icon: const Icon(Icons.call_rounded, size: 16),
            label: Num(
              mobile,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// One pupil's absences in the range: the figures, month by month, the days.
class _StudentFile extends StatelessWidget {
  const _StudentFile({
    required this.d,
    required this.showsContacts,
    this.withHeader = false,
  });

  final Map<String, dynamic> d;
  final bool showsContacts;
  final bool withHeader;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    String t(String a, String e) => ar ? a : e;
    final sm = d.obj('summary');
    final days = [
      for (final x in d.objs('days'))
        if (x.str('status') != 'Present') x,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (withHeader) ...[
          SheetHeader(title: d.str('name')),
          Text(
            d.str('sectionLabel'),
            style: TextStyle(fontSize: 12, color: c.muted),
          ),
          const SizedBox(height: 10),
        ],
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _Fig(t('نسبة الحضور', 'Rate'), _rate(sm['rate']), c.success),
              _Fig(t('غياب', 'Absent'), '${sm.integer('absent')}', c.danger),
              _Fig(t('بعذر', 'Excused'), '${sm.integer('excused')}', c.warmFg),
              _Fig(
                t('أطول تتابع', 'Longest run'),
                '${sm.integer('longestStreak')}',
                c.fg,
              ),
            ],
          ),
        ),
        if (showsContacts && d.objs('guardians').isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final g in d.objs('guardians'))
            if (g.str('mobile').isNotEmpty) _GuardianLine(g: g),
        ],
        if (d.objs('months').length > 1) ...[
          const SizedBox(height: 12),
          for (final m in d.objs('months'))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 74,
                    child: Num(
                      m.str('month'),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ),
                  Expanded(
                    child: Meter(
                      value: (asDouble(m['rate']) ?? 0) / 100,
                      color: c.success,
                      height: 7,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Num(
                    _rate(m['rate']),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 12),
        Text(
          days.isEmpty
              ? t('لا غياب في هذه الفترة 👏', 'No absences in this period 👏')
              : t('أيام الغياب', 'Days away'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        for (final x in days)
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Row(
              children: [
                Num(
                  x.str('date').replaceAll('-', '/'),
                  style: TextStyle(fontSize: 12, color: c.fg),
                ),
                const SizedBox(width: 8),
                Text(
                  x.str('weekday'),
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
                const Spacer(),
                if (x.str('reason').isNotEmpty)
                  Flexible(
                    child: Text(
                      x.str('reason'),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ),
                const SizedBox(width: 6),
                Pill(
                  x.str('statusLabel', x.str('status')),
                  tone: x.str('status') == 'Absent' ? Tone.danger : Tone.warm,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Fig extends StatelessWidget {
  const _Fig(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Num(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: context.c.muted),
        ),
      ],
    ),
  );
}
