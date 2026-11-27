import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/reports_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import '../../widgets/report_charts.dart';
import '../../widgets/teacher_kit.dart';

/// تقارير القيادة — ما يتابعه نائب المدير والإدارة عن الطاقم كله: من لم
/// يُدخل علاماته، ومن لم يفتح النظام، وأي شعبة مرّ عليها يوم بلا حضور، وأي
/// حصة بلا سجل، ومن يحمل الإشغالات والمناوبات.
///
/// نسخة الهاتف من `src/routes/app.leadership-reports.tsx`: لكل تقرير أرقام
/// رئيسية، ورسم يبدّل القارئ نوعه، ثم بطاقة لكل صف بدل الجدول. الخادم:
/// `match_schools/api/leadership_reports.py` — قراءة فقط.
class LeadershipReportsScreen extends StatefulWidget {
  const LeadershipReportsScreen({
    super.key,
    this.initial = LeadershipReport.marks,
    this.today,
  });

  /// التقرير الذي تُفتح عليه الشاشة.
  final LeadershipReport initial;

  /// «اليوم» لحساب الفترات الجاهزة؛ للاختبارات — الافتراضي ساعة الجهاز.
  final DateTime? today;

  @override
  State<LeadershipReportsScreen> createState() =>
      _LeadershipReportsScreenState();
}

enum _Preset { term, last30, month, custom }

const _presetLabels = {
  _Preset.term: L('هذا الفصل', 'This term'),
  _Preset.last30: L('آخر 30 يوماً', 'Last 30 days'),
  _Preset.month: L('هذا الشهر', 'This month'),
  _Preset.custom: L('مخصّص', 'Custom'),
};

const _reportLabels = {
  LeadershipReport.followUp: L('متابعة المعلمين', 'Teacher follow-up'),
  LeadershipReport.prep: L('التحضير الأسبوعي', 'Weekly preparation'),
  LeadershipReport.performance: L('أداء المواد', 'Subject performance'),
  LeadershipReport.atRisk: L('طلاب يحتاجون دعماً', 'Pupils at risk'),
  LeadershipReport.marks: L('إدخال العلامات', 'Marks entry'),
  LeadershipReport.activity: L('نشاط المعلمين', 'Teacher activity'),
  LeadershipReport.duty: L('المناوبات والإشغالات', 'Duty & cover'),
  LeadershipReport.attendance: L('أخذ الحضور', 'Attendance taking'),
  LeadershipReport.logs: L('سجل الحصص والتحضير', 'Class log'),
  LeadershipReport.sections: L('نظرة على الشعب', 'Sections'),
};

const _reportIcons = {
  LeadershipReport.followUp: Icons.manage_search_rounded,
  LeadershipReport.prep: Icons.edit_calendar_rounded,
  LeadershipReport.performance: Icons.leaderboard_rounded,
  LeadershipReport.atRisk: Icons.health_and_safety_rounded,
  LeadershipReport.marks: Icons.fact_check_rounded,
  LeadershipReport.activity: Icons.insights_rounded,
  LeadershipReport.duty: Icons.shield_rounded,
  LeadershipReport.attendance: Icons.how_to_reg_rounded,
  LeadershipReport.logs: Icons.edit_note_rounded,
  LeadershipReport.sections: Icons.grid_view_rounded,
};

class _LeadershipReportsScreenState extends State<LeadershipReportsScreen> {
  late Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .leadershipOptions();
  late LeadershipReport _report = widget.initial;
  _Preset _preset = _Preset.term;
  String? _from;
  String? _to;
  String? _program;
  String? _section;
  String? _teacher;
  final _cache = <String, Future<Map<String, dynamic>>>{};

  DateTime get _today {
    final t = widget.today ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }

  LeadershipFilters get _filters {
    String? from;
    String? to;
    switch (_preset) {
      case _Preset.term:
        break; // الخادم: الفصل الحالي حتى اليوم.
      case _Preset.last30:
        from = isoDate(_today.subtract(const Duration(days: 30)));
        to = isoDate(_today);
      case _Preset.month:
        from = isoDate(DateTime(_today.year, _today.month, 1));
        to = isoDate(_today);
      case _Preset.custom:
        from = _from;
        to = _to;
    }
    return LeadershipFilters(
      dateFrom: from,
      dateTo: to,
      program: _program,
      studentGroup: _section,
      teacher: _teacher,
    );
  }

  Future<Map<String, dynamic>> _load() {
    final f = _filters.forReport(_report);
    final key = '${_report.method}?${f.key}';
    return _cache[key] ??= context.read<Api>().leadershipReport(_report, f);
  }

  Future<void> _refresh() async {
    final api = context.read<Api>();
    setState(() {
      _cache.clear();
      _options = api.leadershipOptions();
    });
    try {
      await Future.wait([_options, _load()]);
    } catch (_) {
      // الخطأ معروض في الشاشة نفسها.
    }
  }

  Future<void> _pickDate(bool from, Map<String, dynamic> o) async {
    final current = DateTime.tryParse(
      (from ? _from : _to) ?? o.str(from ? 'dateFrom' : 'dateTo'),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? _today,
      firstDate: DateTime(_today.year - 2),
      lastDate: _today,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (from) {
        _from = isoDate(picked);
        _to ??= o.strOr('dateTo') ?? isoDate(_today);
      } else {
        _to = isoDate(picked);
        _from ??= o.strOr('dateFrom') ?? isoDate(_today);
      }
    });
  }

  Future<void> _pickSection(Map<String, dynamic> o) async {
    final sections = o.objs('sections');
    final programs = [...o.objs('programs')]
      ..sort((a, b) {
        final r = gradeRank(
          a.str('label'),
        ).compareTo(gradeRank(b.str('label')));
        return r != 0 ? r : a.str('label').compareTo(b.str('label'));
      });
    final choices = <_Choice>[
      _Choice('', L('كل الشعب', 'All sections').of(context)),
      for (final p in programs) ...[
        _Choice(
          'p:${p.str('id')}',
          '${L('كل', 'All of').of(context)} ${p.str('label')}',
          header: true,
        ),
        for (final s in sections)
          if (s.str('program') == p.str('id'))
            _Choice('s:${s.str('id')}', s.str('label'), indent: true),
      ],
      // شعب بلا صف معروف.
      for (final s in sections)
        if (!programs.any((p) => p.str('id') == s.str('program')))
          _Choice('s:${s.str('id')}', s.str('label')),
    ];
    final current = _section != null
        ? 's:$_section'
        : _program != null
        ? 'p:$_program'
        : '';
    final v = await _chooseFrom(
      context,
      title: L('الشعبة أو الصف', 'Section or grade').of(context),
      choices: choices,
      current: current,
    );
    if (v == null || !mounted) return;
    setState(() {
      _program = v.startsWith('p:') ? v.substring(2) : null;
      _section = v.startsWith('s:') ? v.substring(2) : null;
    });
  }

  Future<void> _pickTeacher(Map<String, dynamic> o) async {
    final v = await _chooseFrom(
      context,
      title: L('المعلم', 'Teacher').of(context),
      choices: [
        _Choice('', L('كل المعلمين', 'All teachers').of(context)),
        for (final t in o.objs('teachers'))
          _Choice(t.str('id'), t.str('name', t.str('id'))),
      ],
      current: _teacher ?? '',
    );
    if (v == null || !mounted) return;
    setState(() => _teacher = v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _options,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: const [
              Skeleton(height: 44, radius: 14),
              SizedBox(height: 10),
              Skeleton(height: 110, radius: 18),
              SizedBox(height: 12),
              _LoadingBody(),
            ],
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L(
              'تعذّر تحميل تقارير القيادة',
              'Could not load the leadership reports',
            ).of(context),
            onRetry: _refresh,
          );
        }
        final o = snap.data ?? const <String, dynamic>{};
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
            children: [
              _ReportPicker(
                value: _report,
                onChanged: (r) => setState(() => _report = r),
              ),
              const SizedBox(height: 10),
              _filterCard(o),
              const SizedBox(height: 12),
              FutureBuilder<Map<String, dynamic>>(
                key: ValueKey(
                  '${_report.method}?${_filters.forReport(_report).key}',
                ),
                future: _load(),
                builder: (context, rs) {
                  if (rs.connectionState == ConnectionState.waiting) {
                    return const _LoadingBody();
                  }
                  if (rs.hasError) {
                    return ErrorView(
                      error: rs.error,
                      title: L(
                        'تعذّر تحميل التقرير',
                        'Could not load the report',
                      ).of(context),
                      onRetry: _refresh,
                    );
                  }
                  final d = rs.data ?? const <String, dynamic>{};
                  return switch (_report) {
                    LeadershipReport.marks => _MarksView(d),
                    LeadershipReport.activity => _ActivityView(d),
                    LeadershipReport.duty => _DutyView(d),
                    LeadershipReport.attendance => _AttendanceView(d),
                    LeadershipReport.logs => _LogsView(d),
                    LeadershipReport.sections => _SectionsView(d),
                    LeadershipReport.followUp => _FollowUpView(d),
                    LeadershipReport.prep => _PrepView(d),
                    LeadershipReport.performance => _PerformanceView(d),
                    LeadershipReport.atRisk => _AtRiskView(d),
                  };
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterCard(Map<String, dynamic> o) {
    final c = context.c;
    final r = _report;
    final f = _filters;
    final term = o.strOr('academicTerm') ?? o.str('academicYear');
    final from = f.dateFrom ?? o.str('dateFrom');
    final to = f.dateTo ?? o.str('dateTo');
    final period =
        '${term.isEmpty ? '' : '$term — '}${L('من', 'from').of(context)} $from ${L('إلى', 'to').of(context)} $to';

    String sectionText() {
      if (_section != null) {
        return o
                .objs('sections')
                .where((s) => s.str('id') == _section)
                .firstOrNull
                ?.str('label') ??
            _section!;
      }
      if (_program != null) {
        final p =
            o
                .objs('programs')
                .where((p) => p.str('id') == _program)
                .firstOrNull
                ?.str('label') ??
            _program!;
        return '${L('كل', 'All of').of(context)} $p';
      }
      return L('كل الشعب', 'All sections').of(context);
    }

    String teacherText() {
      if (_teacher == null) return L('كل المعلمين', 'All teachers').of(context);
      return o
              .objs('teachers')
              .where((t) => t.str('id') == _teacher)
              .firstOrNull
              ?.str('name') ??
          _teacher!;
    }

    final hasPicks =
        (r.usesSection && (_section != null || _program != null)) ||
        (r.usesTeacher && _teacher != null);

    return AppCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r.usesDates) ...[
            Text(period.bidi, style: TextStyle(fontSize: 11.5, color: c.muted)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in _Preset.values)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        key: ValueKey('preset-${p.name}'),
                        label: Text(_presetLabels[p]!.of(context)),
                        selected: _preset == p,
                        onSelected: (_) => setState(() {
                          _preset = p;
                          if (p == _Preset.custom) {
                            _from ??= o.strOr('dateFrom');
                            _to ??= o.strOr('dateTo');
                          }
                        }),
                      ),
                    ),
                ],
              ),
            ),
            if (_preset == _Preset.custom) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: PickerBox(
                      key: const ValueKey('date-from'),
                      icon: Icons.event_rounded,
                      text: '${L('من', 'From').of(context)} ${_from ?? from}'
                          .bidi,
                      onTap: () => _pickDate(true, o),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PickerBox(
                      key: const ValueKey('date-to'),
                      icon: Icons.event_rounded,
                      text: '${L('إلى', 'To').of(context)} ${_to ?? to}'.bidi,
                      onTap: () => _pickDate(false, o),
                    ),
                  ),
                ],
              ),
            ],
          ] else
            Text(
              '${term.isEmpty ? '' : '$term — '}${L('العلامات تتبع الفصل كله؛ البنود المستحقة حتى اليوم.', 'Marks follow the whole term; items due so far.').of(context)}'
                  .bidi,
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          if (r.usesSection || r.usesTeacher) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (r.usesSection)
                  Expanded(
                    child: PickerBox(
                      key: const ValueKey('pick-section'),
                      icon: Icons.groups_rounded,
                      text: sectionText(),
                      placeholder: _section == null && _program == null,
                      onTap: () => _pickSection(o),
                    ),
                  ),
                if (r.usesSection && r.usesTeacher) const SizedBox(width: 8),
                if (r.usesTeacher)
                  Expanded(
                    child: PickerBox(
                      key: const ValueKey('pick-teacher'),
                      icon: Icons.person_rounded,
                      text: teacherText(),
                      placeholder: _teacher == null,
                      onTap: () => _pickTeacher(o),
                    ),
                  ),
              ],
            ),
          ],
          if (hasPicks)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _program = null;
                  _section = null;
                  _teacher = null;
                }),
                icon: const Icon(Icons.filter_alt_off_rounded, size: 16),
                label: Text(
                  L('مسح المرشّحات', 'Clear filters').of(context),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ اختيار التقرير

class _ReportPicker extends StatelessWidget {
  const _ReportPicker({required this.value, required this.onChanged});

  final LeadershipReport value;
  final ValueChanged<LeadershipReport> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.secondary,
        borderRadius: BorderRadius.circular(15),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final r in LeadershipReport.values)
              Semantics(
                button: true,
                selected: r == value,
                child: InkWell(
                  key: ValueKey('report-${r.name}'),
                  onTap: () => onChanged(r),
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: r == value ? c.card : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _reportIcons[r],
                          size: 16,
                          color: r == value ? c.primary : c.muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _reportLabels[r]!.of(context),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: r == value ? c.fg : c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ ورقة الاختيار

class _Choice {
  const _Choice(
    this.value,
    this.label, {
    this.header = false,
    this.indent = false,
  });
  final String value;
  final String label;
  final bool header;
  final bool indent;
}

/// يعيد القيمة المختارة (`''` = الكل)، أو `null` إن أُغلقت الورقة.
Future<String?> _chooseFrom(
  BuildContext context, {
  required String title,
  required List<_Choice> choices,
  required String current,
}) {
  var query = '';
  return showAppSheet<String>(
    context,
    child: StatefulBuilder(
      builder: (context, setSheet) {
        final c = context.c;
        final q = query.trim();
        final shown = q.isEmpty
            ? choices
            : choices
                  .where((x) => x.value.isEmpty || x.label.contains(q))
                  .toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: title),
            if (choices.length > 8) ...[
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setSheet(() => query = v),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: L('بحث', 'Search').of(context),
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: c.border),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              ),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final x in shown)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsetsDirectional.only(
                        start: x.indent ? 22 : 4,
                        end: 4,
                      ),
                      title: Text(
                        x.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: x.header || x.value.isEmpty
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: c.fg,
                        ),
                      ),
                      trailing: x.value == current
                          ? Icon(
                              Icons.check_rounded,
                              color: c.primary,
                              size: 19,
                            )
                          : null,
                      onTap: () => Navigator.of(context).pop(x.value),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

// ------------------------------------------------------------ أدوات مشتركة

String _pct(double? v) => v == null ? '—' : '${fmtNum(v, digits: 1)}%';

/// نبرة النسبة: ما تضع القيادة حوله دائرة حمراء.
Tone _rate(double? v, [double good = 90, double fair = 60]) {
  if (v == null) return Tone.primary;
  return v >= good
      ? Tone.success
      : v >= fair
      ? Tone.warm
      : Tone.danger;
}

String _n(Object? v) => v is num ? fmtNum(v, digits: 1) : '$v';

typedef _Kpi = (
  String label,
  String value,
  String note,
  IconData icon,
  Tone tone,
);

/// الأرقام الرئيسية: شبكة من عمودين، كل صف بارتفاع واحد.
class _Kpis extends StatelessWidget {
  const _Kpis(this.items);

  final List<_Kpi> items;

  @override
  Widget build(BuildContext context) {
    Widget tile(_Kpi k) =>
        KpiCard(label: k.$1, value: k.$2, note: k.$3, icon: k.$4, tone: k.$5);
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tile(items[i])),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < items.length
                      ? tile(items[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.title,
    this.description,
    required this.chart,
  });

  final String title;
  final String? description;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
            if (description != null) ...[
              const SizedBox(height: 3),
              Text(
                description!,
                style: TextStyle(fontSize: 11.5, height: 1.6, color: c.muted),
              ),
            ],
            const SizedBox(height: 10),
            chart,
          ],
        ),
      ),
    );
  }
}

/// عنوان قائمة البطاقات مع وصفها.
class _ListHead extends StatelessWidget {
  const _ListHead(this.title, {this.description, this.trailing});

  final String title;
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(title, trailing: trailing),
        if (description != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
            child: Text(
              description!,
              style: TextStyle(fontSize: 11.5, height: 1.6, color: c.muted),
            ),
          ),
      ],
    );
  }
}

/// رقم صغير بعنوانه داخل البطاقة.
class _Fig extends StatelessWidget {
  const _Fig(this.label, this.value, {this.tone});

  final String label;
  final String value;
  final Tone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = tone == null ? (c.secondary, c.fg) : c.tone(tone!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: tone == null ? c.muted : fg,
            ),
          ),
          const SizedBox(width: 5),
          Num(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة صف — بديل سطر الجدول على الهاتف.
class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.title,
    this.subtitle,
    this.pill,
    this.progress,
    this.progressTone = Tone.primary,
    this.progressLabel,
    this.figs = const [],
    this.footer = const [],
  });

  final String title;
  final String? subtitle;
  final Widget? pill;

  /// 0..100
  final double? progress;
  final Tone progressTone;
  final String? progressLabel;
  final List<Widget> figs;
  final List<String> footer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        radius: 15,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                    ],
                  ),
                ),
                if (pill != null) ...[const SizedBox(width: 8), pill!],
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (progressLabel != null) ...[
                    Text(
                      progressLabel!,
                      style: TextStyle(fontSize: 11, color: c.muted),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Meter(
                      value: progress! / 100,
                      color: c.solid(progressTone),
                      height: 6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Num(
                    _pct(progress),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                ],
              ),
            ],
            if (figs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: figs),
            ],
            for (final line in footer)
              if (line.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    line.bidi,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: c.muted,
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// البطاقات مع «عرض الكل» بعد عدد معقول.
class _Cards extends StatefulWidget {
  const _Cards(this.children, {this.initial = 15});

  final List<Widget> children;
  final int initial;

  @override
  State<_Cards> createState() => _CardsState();
}

class _CardsState extends State<_Cards> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.children.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...widget.children.take(_all ? n : widget.initial),
        if (n > widget.initial)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(
                _all
                    ? L('عرض أقل', 'Show less').of(context)
                    : '${L('عرض الكل', 'Show all').of(context)} (${ltr('$n')})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// مبدّل صغير بين خيارات قليلة (المقياس، العرض).
class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: c.secondary,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (v, label) in options)
              InkWell(
                key: ValueKey('seg-$v'),
                onTap: () => onChanged(v),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: v == value ? c.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: v == value ? c.primary : c.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      Row(
        children: [
          Expanded(child: Skeleton(height: 96)),
          SizedBox(width: 10),
          Expanded(child: Skeleton(height: 96)),
        ],
      ),
      SizedBox(height: 10),
      Row(
        children: [
          Expanded(child: Skeleton(height: 96)),
          SizedBox(width: 10),
          Expanded(child: Skeleton(height: 96)),
        ],
      ),
      SizedBox(height: 14),
      Skeleton(height: 240),
    ],
  );
}

// ------------------------------------------------------------ 1. العلامات

const _marksStatus = {
  'none': (L('لم يُدخل', 'None entered'), Tone.danger),
  'partial': (L('جزئي', 'Partial'), Tone.warm),
  'complete': (L('مكتمل', 'Complete'), Tone.success),
  'noPlan': (L('بلا خطة تقييم', 'No plan'), Tone.muted),
};

Widget _statusPill(BuildContext context, String status) {
  final (label, tone) = _marksStatus[status] ?? _marksStatus['noPlan']!;
  return Pill(label.of(context), tone: tone);
}

class _MarksView extends StatefulWidget {
  const _MarksView(this.d);

  final Map<String, dynamic> d;

  @override
  State<_MarksView> createState() => _MarksViewState();
}

class _MarksViewState extends State<_MarksView> {
  bool _onlyMissing = true;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final d = widget.d;
    final s = d.obj('summary');
    final teachers = d.objs('teachers');
    final rows = d.objs('rows');
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.menu_book_rounded,
        title: L(
          'لا توجد شعب ومواد مسندة لمعلمين في هذه الفترة',
          'No sections or subjects are assigned to teachers in this period',
        ).of(context),
        subtitle: L(
          'يُقرأ إسناد المواد من الجدول الأسبوعي وحصص الفصل.',
          'Assignments are read from the weekly timetable and the class lessons.',
        ).of(context),
      );
    }
    final none = teachers.where((t) => t.str('state') == 'none').toList();
    final detail = _onlyMissing
        ? rows.where((r) => r.str('status') != 'complete').toList()
        : rows;
    final pct = s.dblOr('pct');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('نسبة إدخال العلامات', 'Marks entered').of(context),
            _pct(pct),
            '${L('حتى', 'As of').of(context)} ${d.str('asOf')}'.bidi,
            Icons.fact_check_rounded,
            _rate(pct),
          ),
          (
            L(
              'معلمون لم يُدخلوا أي علامة',
              'Teachers with no marks',
            ).of(context),
            '${s.integer('teachersNoMarks')}',
            '${L('من', 'of').of(context)} ${s.integer('teachers')} ${L('معلماً', 'teachers').of(context)}',
            Icons.person_off_rounded,
            s.integer('teachersNoMarks') > 0 ? Tone.danger : Tone.success,
          ),
          (
            L('معلمون لديهم نواقص', 'Teachers with gaps').of(context),
            '${s.integer('teachersWithMissing')}',
            '${L('مكتمل', 'Complete').of(context)}: ${s.integer('teachersComplete')}',
            Icons.pending_actions_rounded,
            s.integer('teachersWithMissing') > 0 ? Tone.warm : Tone.success,
          ),
          (
            L('علامات ناقصة', 'Missing marks').of(context),
            '${s.integer('missing')}',
            '${L('من', 'of').of(context)} ${s.integer('expected')} ${L('مطلوبة', 'due').of(context)}',
            Icons.playlist_remove_rounded,
            s.integer('missing') > 0 ? Tone.warm : Tone.success,
          ),
          (
            L('مواد بلا أي علامة', 'Subjects with no marks').of(context),
            '${s.integer('pairsNone')} / ${s.integer('pairs')}',
            L('شعبة × مادة', 'section × subject').of(context),
            Icons.block_rounded,
            s.integer('pairsNone') > 0 ? Tone.danger : Tone.success,
          ),
        ]),
        if (none.isNotEmpty) ...[
          const SizedBox(height: 6),
          _ListHead(
            '${L('لم يُدخلوا علاماتهم بعد', 'No marks entered yet').of(context)} (${none.length})',
            description: L(
              'معلمون لا توجد لهم أي علامة في أي من الشعب والمواد التي يدرّسونها هذا الفصل.',
              'Teachers with no mark at all in any section or subject they teach this term.',
            ).of(context),
          ),
          _Cards(initial: 4, [
            for (final t in none)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  key: ValueKey('no-marks-${t.str('teacher')}'),
                  radius: 15,
                  color: c.dangerSoft.withValues(alpha: 0.45),
                  borderColor: c.danger.withValues(alpha: 0.25),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.person_off_rounded,
                            size: 17,
                            color: c.danger,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              t.str('teacherName'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ),
                          Text(
                            '${t.integer('pairs')} ${L('مادة', 'subjects').of(context)}',
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                      if (t.strs('notEntered').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [
                            for (final p in t.strs('notEntered'))
                              Pill(p, tone: Tone.danger),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ]),
        ],
        _ChartCard(
          title: L('الإدخال حسب المعلم', 'Entry by teacher').of(context),
          description: L(
            'العلامات المطلوبة = عدد الطلاب × بنود خطة التقييم المستحقة.',
            'Marks due = pupils × assessment items due so far.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-marks',
            labels: [for (final t in teachers) t.str('teacherName')],
            series: [
              ChartSeries(
                L('مُدخلة', 'Entered').of(context),
                ReportChart.column(teachers, 'entered'),
              ),
              ChartSeries(
                L('ناقصة', 'Missing').of(context),
                ReportChart.column(teachers, 'missing'),
              ),
            ],
            initial: ChartKind.stacked,
            kinds: const [
              ChartKind.stacked,
              ChartKind.hbar,
              ChartKind.bar,
              ChartKind.line,
            ],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('المعلمون', 'Teachers').of(context)),
        _Cards([
          for (final t in teachers)
            _RowCard(
              title: t.str('teacherName'),
              pill: _statusPill(context, t.str('state')),
              progress: t.dbl('pct'),
              progressTone: _rate(t.dbl('pct')),
              figs: [
                _Fig(
                  L('شعبة × مادة', 'Subjects').of(context),
                  '${t.integer('pairs')}',
                ),
                _Fig(
                  L('بلا علامات', 'Empty').of(context),
                  '${t.integer('pairsNone')}',
                  tone: t.integer('pairsNone') > 0 ? Tone.danger : null,
                ),
                _Fig(
                  L('مكتملة', 'Complete').of(context),
                  '${t.integer('pairsComplete')}',
                ),
                _Fig(
                  L('الناقص', 'Missing').of(context),
                  '${t.integer('missing')}',
                ),
              ],
              footer: [
                '${L('آخر إدخال', 'Last entry').of(context)}: ${t.str('lastEntry', '—')}',
                if (t.str('state') != 'none' && t.strs('notEntered').isNotEmpty)
                  '${L('بلا علامات', 'No marks').of(context)}: ${t.strs('notEntered').join('، ')}',
              ],
            ),
        ]),
        _ListHead(
          L('التفصيل حسب الشعبة والمادة', 'By section and subject').of(context),
          description: L(
            'الأعمدة الناقصة: بنود الخطة التي لم تكتمل علاماتها لكل طلاب الشعبة.',
            'Missing columns: plan items not yet complete for every pupil.',
          ).of(context),
          trailing: _Segments<bool>(
            options: [
              (true, L('غير المكتمل', 'Incomplete').of(context)),
              (false, L('الكل', 'All').of(context)),
            ],
            value: _onlyMissing,
            onChanged: (v) => setState(() => _onlyMissing = v),
          ),
        ),
        if (detail.isEmpty)
          EmptyState(
            icon: Icons.task_alt_rounded,
            title: L(
              'كل العلامات المطلوبة مُدخلة',
              'Every mark due is in',
            ).of(context),
          )
        else
          _Cards([
            for (final r in detail)
              _RowCard(
                title: r.str('teacherName'),
                subtitle: '${r.str('sectionLabel')} · ${r.str('course')}',
                pill: _statusPill(context, r.str('status')),
                progress: r.strOr('plan') == null ? null : r.dbl('pct'),
                progressTone: _rate(r.dbl('pct')),
                figs: [
                  _Fig(
                    L('الطلاب', 'Pupils').of(context),
                    '${r.integer('students')}',
                  ),
                  _Fig(
                    L('بنود مكتملة', 'Items done').of(context),
                    '${r.integer('columnsDone')} / ${r.integer('components')}',
                  ),
                  _Fig(
                    L('الناقص', 'Missing').of(context),
                    '${r.integer('missing')}',
                    tone: r.integer('missing') > 0 ? Tone.warm : null,
                  ),
                ],
                footer: [
                  '${L('خطة التقييم', 'Plan').of(context)}: ${r.str('plan', '—')}',
                  if (r.strs('missingColumns').isNotEmpty)
                    '${L('الأعمدة الناقصة', 'Missing columns').of(context)}: ${r.strs('missingColumns').join('، ')}',
                  '${L('آخر إدخال', 'Last entry').of(context)}: ${r.str('lastEntry', '—')}',
                ],
              ),
          ]),
      ],
    );
  }
}

// ------------------------------------------------------------ 2. النشاط

const _activityMetrics = [
  ('total', L('المجموع', 'Total')),
  ('activeDays', L('أيام النشاط', 'Active days')),
  ('attendanceSessions', L('الحضور', 'Attendance')),
  ('classLogs', L('سجل الحصص', 'Class logs')),
  ('lessonPlans', L('التحضير', 'Lesson plans')),
  ('marks', L('العلامات', 'Marks')),
  ('assignments', L('الواجبات', 'Assignments')),
  ('behaviour', L('السلوك', 'Behaviour')),
  ('messages', L('الرسائل', 'Messages')),
];

const _activityState = {
  'active': (L('نشط', 'Active'), Tone.success),
  'inactive': (L('بلا نشاط', 'Inactive'), Tone.danger),
  'noAccount': (L('بلا حساب', 'No account'), Tone.muted),
};

class _ActivityView extends StatefulWidget {
  const _ActivityView(this.d);

  final Map<String, dynamic> d;

  @override
  State<_ActivityView> createState() => _ActivityViewState();
}

class _ActivityViewState extends State<_ActivityView> {
  String _metric = 'total';

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final s = d.obj('summary');
    final rows = d.objs('rows');
    final daily = d.objs('daily');
    final metricLabel = _activityMetrics
        .firstWhere((m) => m.$1 == _metric)
        .$2
        .of(context);
    final sorted = [...rows]
      ..sort((a, b) => b.dbl(_metric).compareTo(a.dbl(_metric)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('معلمون نشطون', 'Active teachers').of(context),
            '${s.integer('active')} / ${s.integer('teachers')}',
            L('لهم عمل مسجّل في الفترة', 'Have work recorded').of(context),
            Icons.bolt_rounded,
            Tone.success,
          ),
          (
            L('بلا أي نشاط', 'No activity').of(context),
            '${s.integer('inactive')}',
            L(
              'لهم حساب ولا عمل مسجّل',
              'Account but nothing recorded',
            ).of(context),
            Icons.hourglass_empty_rounded,
            s.integer('inactive') > 0 ? Tone.danger : Tone.success,
          ),
          (
            L('بلا حساب دخول', 'No login account').of(context),
            '${s.integer('noAccount')}',
            L('لا مستخدم مربوط', 'No user linked').of(context),
            Icons.no_accounts_rounded,
            s.integer('noAccount') > 0 ? Tone.warm : Tone.muted,
          ),
          (
            L('لم يسجّلوا الدخول قط', 'Never logged in').of(context),
            '${s.integer('neverLoggedIn')}',
            L('حسابات لم تُستعمل', 'Unused accounts').of(context),
            Icons.login_rounded,
            s.integer('neverLoggedIn') > 0 ? Tone.warm : Tone.muted,
          ),
          (
            L('أيام دراسية في الفترة', 'School days').of(context),
            '${s.integer('schoolDays')}',
            L('دون العطل', 'Excluding holidays').of(context),
            Icons.calendar_month_rounded,
            Tone.primary,
          ),
        ]),
        _ChartCard(
          title: L('النشاط حسب المعلم', 'Activity by teacher').of(context),
          description: L(
            'يُحسب من الأعمال المسجّلة: كشف حضور، سجل حصة، تحضير درس، علامة، واجب، ملاحظة سلوك، رسالة.',
            'Counted from recorded work: registers, class logs, lesson plans, marks, assignments, behaviour notes, messages.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-activity',
            caption: _Segments<String>(
              options: [
                for (final (k, l) in _activityMetrics) (k, l.of(context)),
              ],
              value: _metric,
              onChanged: (v) => setState(() => _metric = v),
            ),
            labels: [for (final r in sorted) r.str('teacherName')],
            series: [
              ChartSeries(metricLabel, ReportChart.column(sorted, _metric)),
            ],
            initial: ChartKind.hbar,
            kinds: const [
              ChartKind.hbar,
              ChartKind.bar,
              ChartKind.donut,
              ChartKind.pie,
            ],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('المعلمون', 'Teachers').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('teacherName'),
              subtitle: r.str('teacher') == r.str('teacherName')
                  ? r.strOr('user')
                  : '${r.str('teacher')}${r.strOr('user') == null ? '' : ' · ${r.str('user')}'}',
              pill: () {
                final (l, t) =
                    _activityState[r.str('state')] ??
                    _activityState['noAccount']!;
                return Pill(l.of(context), tone: t);
              }(),
              figs: [
                _Fig(
                  L('المجموع', 'Total').of(context),
                  '${r.integer('total')}',
                  tone: r.integer('total') == 0 ? Tone.danger : Tone.primary,
                ),
                _Fig(
                  L('أيام النشاط', 'Active days').of(context),
                  '${r.integer('activeDays')}',
                ),
                for (final (k, l) in _activityMetrics.skip(2))
                  if (r.integer(k) > 0) _Fig(l.of(context), '${r.integer(k)}'),
                if (r.integer('evaluations') > 0)
                  _Fig(
                    L('التقييمات الدورية', 'Evaluations').of(context),
                    '${r.integer('evaluations')}',
                  ),
              ],
              footer: [
                if (r.strOr('user') != null)
                  '${L('آخر دخول', 'Last login').of(context)}: ${r.strOr('lastLogin') ?? L('لم يدخل قط', 'never').of(context)} · ${L('آخر نشاط', 'Last active').of(context)}: ${r.str('lastActive', '—')}',
              ],
            ),
        ]),
        _ChartCard(
          title: L('النشاط اليومي', 'Daily activity').of(context),
          description: L(
            'مجموع أعمال المعلمين في كل يوم دراسي.',
            'All teachers\' recorded work on each school day.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-activity-daily',
            labels: [for (final x in daily) x.str('label')],
            series: [
              ChartSeries(
                L('الأعمال', 'Actions').of(context),
                ReportChart.column(daily, 'actions'),
              ),
            ],
            initial: ChartKind.area,
            kinds: const [ChartKind.area, ChartKind.line, ChartKind.bar],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- 3. المناوبات والإشغال

class _DutyView extends StatelessWidget {
  const _DutyView(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = d.obj('summary');
    final rows = d.objs('rows');
    final byReason = d.objs('byReason');
    final daily = d.objs('daily');
    final unmatched = d.objs('unmatchedDuties');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('حصص إشغال (نيابة)', 'Cover lessons').of(context),
            '${s.integer('covers')}',
            L('في الفترة المحددة', 'In the period').of(context),
            Icons.swap_horiz_rounded,
            Tone.info,
          ),
          (
            L('تبديل حصص', 'Swaps').of(context),
            '${s.integer('swaps')}',
            L('في الفترة المحددة', 'In the period').of(context),
            Icons.sync_alt_rounded,
            Tone.primary,
          ),
          (
            L('مناوبات أسبوعية', 'Weekly duties').of(context),
            '${s.integer('weeklyDuties')}',
            L('من برامج المناوبة الفعّالة', 'From active rotas').of(context),
            Icons.shield_rounded,
            Tone.primary,
          ),
          (
            L('متوسط الحصص الأسبوعية', 'Avg weekly lessons').of(context),
            _n(s.dbl('avgWeeklyLessons')),
            L('لمن له حصص', 'Of those who teach').of(context),
            Icons.schedule_rounded,
            Tone.primary,
          ),
          (
            L('معلمون بلا مناوبة', 'Teachers without duty').of(context),
            '${s.integer('teachersWithoutDuty')}',
            '${L('من', 'of').of(context)} ${s.integer('teachers')}',
            Icons.person_outline_rounded,
            s.integer('teachersWithoutDuty') > 0 ? Tone.warm : Tone.success,
          ),
        ]),
        _ChartCard(
          title: L('العبء حسب المعلم', 'Load by teacher').of(context),
          description: L(
            'الحصص والمناوبات من الجدول الأسبوعي وبرامج المناوبة؛ الإشغالات من الحصص المسجّلة بمعلم بديل خلال الفترة.',
            'Lessons and duties from the weekly timetable and rotas; covers from lessons taught by a substitute in the period.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-duty',
            labels: [for (final r in rows) r.str('teacherName')],
            series: [
              ChartSeries(
                L('حصص أسبوعية', 'Weekly lessons').of(context),
                ReportChart.column(rows, 'weeklyLessons'),
              ),
              ChartSeries(
                L('مناوبات أسبوعية', 'Weekly duties').of(context),
                ReportChart.column(rows, 'weeklyDuties'),
              ),
              ChartSeries(
                L('إشغالات في الفترة', 'Covers in period').of(context),
                ReportChart.column(rows, 'covers'),
              ),
            ],
            initial: ChartKind.stacked,
            kinds: const [ChartKind.stacked, ChartKind.hbar, ChartKind.bar],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('المعلمون', 'Teachers').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('teacherName'),
              figs: [
                _Fig(
                  L('حصص أسبوعية', 'Weekly lessons').of(context),
                  '${r.integer('weeklyLessons')}',
                ),
                _Fig(
                  L('الشعب', 'Sections').of(context),
                  '${r.integer('sections')}',
                ),
                _Fig(
                  L('المواد', 'Subjects').of(context),
                  '${r.integer('subjects')}',
                ),
                _Fig(
                  L('مناوبات', 'Duties').of(context),
                  '${r.integer('weeklyDuties')}',
                  tone: r.integer('weeklyDuties') == 0 ? Tone.warm : null,
                ),
                _Fig(
                  L('العبء الأسبوعي', 'Weekly load').of(context),
                  '${r.integer('weeklyTotal')}',
                  tone: Tone.primary,
                ),
                _Fig(
                  L('إشغالات (غطّى)', 'Covered').of(context),
                  '${r.integer('covers')}',
                ),
                _Fig(
                  L('غُطّي عنه', 'Was covered').of(context),
                  '${r.integer('coveredFor')}',
                ),
                _Fig(L('تبديل', 'Swaps').of(context), '${r.integer('swaps')}'),
                _Fig(
                  L('حصص الفترة', 'Period lessons').of(context),
                  '${r.integer('scheduledLessons')}',
                ),
              ],
              footer: [
                if (r.strs('dutyPlaces').isNotEmpty)
                  '${L('أماكن المناوبة', 'Duty places').of(context)}: ${r.strs('dutyPlaces').join('، ')}',
              ],
            ),
        ]),
        if (unmatched.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '${L('أسماء في برامج المناوبة لا تطابق معلماً مسجّلاً', 'Names in the rotas that match no teacher').of(context)}: ${unmatched.map((u) => '${u.str('name')} (${u.integer('count')})').join('، ')}',
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ),
        _ChartCard(
          title: L('أسباب الإشغال', 'Cover reasons').of(context),
          description: L(
            'سبب غياب المعلم الأصلي في الحصص المغطّاة.',
            'Why the original teacher was away.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-duty-reasons',
            labels: [for (final x in byReason) x.str('label')],
            series: [
              ChartSeries(
                L('الحصص', 'Lessons').of(context),
                ReportChart.column(byReason, 'count'),
              ),
            ],
            initial: ChartKind.donut,
            kinds: const [ChartKind.donut, ChartKind.pie, ChartKind.hbar],
            emptyText: L(
              'لا إشغالات في هذه الفترة',
              'No covers in this period',
            ).of(context),
          ),
        ),
        _ChartCard(
          title: L('الإشغالات يوماً بيوم', 'Covers day by day').of(context),
          chart: ReportChart(
            memoryKey: 'lead-duty-daily',
            labels: [for (final x in daily) x.str('label')],
            series: [
              ChartSeries(
                L('الإشغالات', 'Covers').of(context),
                ReportChart.column(daily, 'covers'),
              ),
            ],
            initial: ChartKind.bar,
            kinds: const [ChartKind.bar, ChartKind.line, ChartKind.area],
            emptyText: L(
              'لا إشغالات في هذه الفترة',
              'No covers in this period',
            ).of(context),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 4. أخذ الحضور

class _AttendanceView extends StatefulWidget {
  const _AttendanceView(this.d);

  final Map<String, dynamic> d;

  @override
  State<_AttendanceView> createState() => _AttendanceViewState();
}

class _AttendanceViewState extends State<_AttendanceView> {
  bool _pctView = true;

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final s = d.obj('summary');
    final rows = d.objs('rows');
    final daily = d.objs('daily');
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.how_to_reg_rounded,
        title: L(
          'لا توجد شعب فيها طلاب ضمن هذا الاختيار',
          'No sections with pupils match this choice',
        ).of(context),
      );
    }
    final pct = s.dblOr('pct');
    final labels = [for (final r in rows) r.str('sectionLabel')];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('نسبة الالتزام بأخذ الحضور', 'Registers taken').of(context),
            _pct(pct),
            '${s.integer('taken')} / ${s.integer('expected')}',
            Icons.how_to_reg_rounded,
            _rate(pct, 95, 75),
          ),
          (
            L('أيام دراسية', 'School days').of(context),
            '${s.integer('schoolDays')}',
            L(
              'دون العطل والإجازات الأسبوعية',
              'Excluding holidays and weekends',
            ).of(context),
            Icons.calendar_month_rounded,
            Tone.primary,
          ),
          (
            L('كشوف لم تُؤخذ', 'Registers missing').of(context),
            '${s.integer('missing')}',
            L('شعبة × يوم', 'section × day').of(context),
            Icons.event_busy_rounded,
            s.integer('missing') > 0 ? Tone.danger : Tone.success,
          ),
          (
            L('شعب بلا أي كشف', 'Sections never taken').of(context),
            '${s.integer('sectionsNever')}',
            '${L('أيام فيها نقص', 'Days with gaps').of(context)}: ${s.integer('daysWithGaps')}',
            Icons.block_rounded,
            s.integer('sectionsNever') > 0 ? Tone.danger : Tone.success,
          ),
          (
            L('شعب ملتزمة كلياً', 'Fully compliant').of(context),
            '${s.integer('sectionsComplete')} / ${s.integer('sections')}',
            L('كل الأيام', 'Every day').of(context),
            Icons.verified_rounded,
            Tone.success,
          ),
        ]),
        _ChartCard(
          title: L('الالتزام حسب الشعبة', 'Compliance by section').of(context),
          description: L(
            'يُعدّ الحضور مأخوذاً في يوم إذا سُجّل فيه حضور أو غياب لأي طالب في الشعبة.',
            'A day counts as taken when any pupil in the section was marked.',
          ).of(context),
          chart: ReportChart(
            key: ValueKey('att-$_pctView'),
            memoryKey: 'lead-att-$_pctView',
            caption: _Segments<bool>(
              options: [
                (true, L('النسبة', 'Rate').of(context)),
                (false, L('الأيام', 'Days').of(context)),
              ],
              value: _pctView,
              onChanged: (v) => setState(() => _pctView = v),
            ),
            labels: labels,
            series: _pctView
                ? [
                    ChartSeries(
                      L('نسبة الالتزام', 'Compliance').of(context),
                      ReportChart.column(rows, 'pct'),
                    ),
                  ]
                : [
                    ChartSeries(
                      L('أيام أُخذ فيها', 'Days taken').of(context),
                      ReportChart.column(rows, 'taken'),
                    ),
                    ChartSeries(
                      L('أيام لم يؤخذ', 'Days missing').of(context),
                      ReportChart.column(rows, 'missing'),
                    ),
                  ],
            suffix: _pctView ? '%' : '',
            domainMax: _pctView ? 100 : null,
            initial: _pctView ? ChartKind.hbar : ChartKind.stacked,
            kinds: _pctView
                ? const [ChartKind.hbar, ChartKind.bar, ChartKind.line]
                : const [ChartKind.stacked, ChartKind.hbar, ChartKind.bar],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('الشعب', 'Sections').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('sectionLabel'),
              subtitle: [
                r.str('program'),
                if (r.str('homeroom').isNotEmpty)
                  '${L('المربي', 'Homeroom').of(context)}: ${r.str('homeroom')}',
              ].where((x) => x.isNotEmpty).join(' · '),
              progress: r.dblOr('pct'),
              progressTone: _rate(r.dblOr('pct'), 95, 75),
              figs: [
                _Fig(
                  L('الطلاب', 'Pupils').of(context),
                  '${r.integer('students')}',
                ),
                _Fig(
                  L('أيام دراسية', 'School days').of(context),
                  '${r.integer('schoolDays')}',
                ),
                _Fig(L('أُخذ', 'Taken').of(context), '${r.integer('taken')}'),
                _Fig(
                  L('لم يؤخذ', 'Missing').of(context),
                  '${r.integer('missing')}',
                  tone: r.integer('missing') > 0 ? Tone.danger : null,
                ),
              ],
              footer: [
                '${L('آخر كشف', 'Last taken').of(context)}: ${r.str('lastTaken', '—')}',
                if (r.strs('missingDates').isNotEmpty)
                  '${L('آخر الأيام الناقصة', 'Latest missing days').of(context)}: ${r.strs('missingDates').reversed.take(4).join('، ')}${r.strs('missingDates').length > 4 ? ' …' : ''}',
              ],
            ),
        ]),
        _ChartCard(
          title: L('الالتزام يوماً بيوم', 'Day by day').of(context),
          description: L(
            'عدد الشعب التي أُخذ لها الحضور في كل يوم دراسي.',
            'Sections whose register was taken on each school day.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-att-daily',
            labels: [for (final x in daily) x.str('label')],
            series: [
              ChartSeries(
                L('شعب أُخذ حضورها', 'Taken').of(context),
                ReportChart.column(daily, 'taken'),
              ),
              ChartSeries(
                L('شعب لم يؤخذ حضورها', 'Missing').of(context),
                ReportChart.column(daily, 'missing'),
              ),
            ],
            initial: ChartKind.area,
            kinds: const [ChartKind.area, ChartKind.line, ChartKind.bar],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- 5. سجل الحصص والتحضير

class _LogsView extends StatelessWidget {
  const _LogsView(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final s = d.obj('summary');
    final rows = d.objs('rows');
    final daily = d.objs('daily');
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.edit_note_rounded,
        title: L(
          'لا توجد حصص في هذه الفترة',
          'No lessons in this period',
        ).of(context),
        subtitle: L(
          'تُقرأ الحصص من حصص الفصل المولّدة، أو من الجدول الأسبوعي إن لم تُولَّد.',
          'Lessons are read from the generated class lessons, or the weekly timetable.',
        ).of(context),
      );
    }
    final logPct = s.dblOr('logPct');
    final planPct = s.dblOr('planPct');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('حصص في الفترة', 'Lessons in period').of(context),
            '${s.integer('lessons')}',
            d.str('source') == 'timetable'
                ? L(
                    'محسوبة من الجدول الأسبوعي',
                    'From the weekly timetable',
                  ).of(context)
                : L('من حصص الفصل', 'From class lessons').of(context),
            Icons.event_note_rounded,
            Tone.primary,
          ),
          (
            L('نسبة توثيق الحصص', 'Lessons logged').of(context),
            _pct(logPct),
            '${s.integer('missingLogs')} ${L('حصة بلا سجل', 'without a log').of(context)}',
            Icons.edit_note_rounded,
            _rate(logPct, 85, 50),
          ),
          (
            L('نسبة تحضير الدروس', 'Lessons planned').of(context),
            _pct(planPct),
            '${s.integer('missingPlans')} ${L('حصة بلا تحضير', 'without a plan').of(context)}',
            Icons.menu_book_rounded,
            _rate(planPct, 85, 50),
          ),
          (
            L('معلمون بلا أي سجل', 'Teachers with no log').of(context),
            '${s.integer('teachersNoLogs')}',
            '${L('من', 'of').of(context)} ${s.integer('teachers')}',
            Icons.person_off_rounded,
            s.integer('teachersNoLogs') > 0 ? Tone.danger : Tone.success,
          ),
        ]),
        _ChartCard(
          title: L(
            'التوثيق والتحضير حسب المعلم',
            'Logs and plans by teacher',
          ).of(context),
          description: L(
            'تُطابق الحصة بسجل أو تحضير لنفس الشعبة والمادة في اليوم نفسه؛ الحصة الملغاة لا تُحتسب، وحصة البديل تُحتسب على من غطّاها.',
            'A lesson matches a log or plan for the same section, subject and day; cancelled lessons are skipped and covers count for the substitute.',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-logs',
            labels: [for (final r in rows) r.str('teacherName')],
            series: [
              ChartSeries(
                L('توثيق الحصص', 'Logged').of(context),
                ReportChart.column(rows, 'logPct'),
              ),
              ChartSeries(
                L('تحضير الدروس', 'Planned').of(context),
                ReportChart.column(rows, 'planPct'),
              ),
            ],
            suffix: '%',
            domainMax: 100,
            initial: ChartKind.hbar,
            kinds: const [ChartKind.hbar, ChartKind.bar, ChartKind.line],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('المعلمون', 'Teachers').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('teacherName'),
              progress: r.dblOr('logPct'),
              progressLabel: L('التوثيق', 'Logged').of(context),
              progressTone: _rate(r.dblOr('logPct'), 85, 50),
              figs: [
                _Fig(
                  L('الحصص', 'Lessons').of(context),
                  '${r.integer('lessons')}',
                ),
                _Fig(
                  L('موثّقة', 'Logged').of(context),
                  '${r.integer('logged')}',
                ),
                _Fig(
                  L('بلا سجل', 'No log').of(context),
                  '${r.integer('missingLogs')}',
                  tone: r.integer('missingLogs') > 0 ? Tone.danger : null,
                ),
                _Fig(
                  L('محضّرة', 'Planned').of(context),
                  '${r.integer('planned')}',
                ),
                _Fig(
                  L('بلا تحضير', 'No plan').of(context),
                  '${r.integer('missingPlans')}',
                  tone: r.integer('missingPlans') > 0 ? Tone.warm : null,
                ),
                _Fig(
                  L('نسبة التحضير', 'Plan rate').of(context),
                  _pct(r.dblOr('planPct')),
                ),
              ],
              footer: [
                '${L('آخر سجل', 'Last log').of(context)}: ${r.str('lastLog', '—')}',
              ],
            ),
        ]),
        _ChartCard(
          title: L('يوماً بيوم', 'Day by day').of(context),
          chart: ReportChart(
            memoryKey: 'lead-logs-daily',
            labels: [for (final x in daily) x.str('label')],
            series: [
              ChartSeries(
                L('الحصص', 'Lessons').of(context),
                ReportChart.column(daily, 'lessons'),
              ),
              ChartSeries(
                L('الموثّقة', 'Logged').of(context),
                ReportChart.column(daily, 'logged'),
              ),
              ChartSeries(
                L('المحضّرة', 'Planned').of(context),
                ReportChart.column(daily, 'planned'),
              ),
            ],
            initial: ChartKind.line,
            kinds: const [ChartKind.line, ChartKind.area, ChartKind.bar],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ 6. الشعب

const _sectionMetrics = [
  ('absenceRate', L('نسبة الغياب', 'Absence rate'), '%', 100.0),
  ('negative', L('سلوك سلبي', 'Negative notes'), '', null),
  ('positive', L('سلوك إيجابي', 'Positive notes'), '', null),
  ('marksAverage', L('معدل العلامات', 'Marks average'), '%', 100.0),
  ('visits', L('زيارات العيادة', 'Clinic visits'), '', null),
  ('exams', L('الامتحانات', 'Exams'), '', null),
  ('students', L('الطلاب', 'Pupils'), '', null),
];

class _SectionsView extends StatefulWidget {
  const _SectionsView(this.d);

  final Map<String, dynamic> d;

  @override
  State<_SectionsView> createState() => _SectionsViewState();
}

class _SectionsViewState extends State<_SectionsView> {
  String _metric = 'absenceRate';
  bool _bySection = true;

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final s = d.obj('summary');
    final rows = d.objs('rows');
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.grid_view_rounded,
        title: L(
          'لا توجد شعب ضمن هذا الاختيار',
          'No sections match this choice',
        ).of(context),
      );
    }
    final meta = _sectionMetrics.firstWhere((m) => m.$1 == _metric);
    final source = _bySection
        ? [for (final r in rows) (r.str('sectionLabel'), r.dbl(_metric))]
        : [
            for (final g in d.objs('byProgram'))
              (g.str('program'), g.dbl(_metric)),
          ];
    source.sort((a, b) => b.$2.compareTo(a.$2));
    final rate = meta.$3 == '%';
    final absence = s.dblOr('absenceRate');
    final avg = s.dblOr('marksAverage');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('الطلاب', 'Pupils').of(context),
            '${s.integer('students')}',
            '${s.integer('sections')} ${L('شعبة', 'sections').of(context)}',
            Icons.groups_rounded,
            Tone.primary,
          ),
          (
            L('نسبة الغياب', 'Absence rate').of(context),
            _pct(absence),
            L('ضمن الفترة', 'In the period').of(context),
            Icons.event_busy_rounded,
            (absence ?? 0) > 10 ? Tone.danger : Tone.success,
          ),
          (
            L('ملاحظات سلوك سلبية', 'Negative notes').of(context),
            '${s.integer('negative')}',
            '${L('إيجابية', 'Positive').of(context)}: ${s.integer('positive')}',
            Icons.report_rounded,
            s.integer('negative') > 0 ? Tone.warm : Tone.muted,
          ),
          (
            L('معدل العلامات', 'Marks average').of(context),
            _pct(avg),
            L('علامات الفصل حتى الآن', 'Term marks so far').of(context),
            Icons.grade_rounded,
            _rate(avg, 75, 60),
          ),
          (
            L('زيارات العيادة', 'Clinic visits').of(context),
            '${s.integer('visits')}',
            '${L('امتحانات', 'Exams').of(context)}: ${s.integer('exams')}',
            Icons.local_hospital_rounded,
            Tone.info,
          ),
        ]),
        _ChartCard(
          title: L('مقارنة الشعب', 'Compare sections').of(context),
          description: L(
            'الغياب والسلوك والعيادة ضمن الفترة؛ معدل العلامات للفصل كله.',
            'Absence, behaviour and clinic within the period; marks average for the whole term.',
          ).of(context),
          chart: ReportChart(
            key: ValueKey('sections-$_metric-$_bySection'),
            memoryKey: 'lead-sections-${rate ? 'rate' : 'count'}',
            caption: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Segments<String>(
                  options: [
                    for (final m in _sectionMetrics) (m.$1, m.$2.of(context)),
                  ],
                  value: _metric,
                  onChanged: (v) => setState(() => _metric = v),
                ),
                const SizedBox(height: 6),
                _Segments<bool>(
                  options: [
                    (true, L('حسب الشعبة', 'By section').of(context)),
                    (false, L('حسب الصف', 'By grade').of(context)),
                  ],
                  value: _bySection,
                  onChanged: (v) => setState(() => _bySection = v),
                ),
              ],
            ),
            labels: [for (final x in source) x.$1],
            series: [
              ChartSeries(meta.$2.of(context), [for (final x in source) x.$2]),
            ],
            suffix: meta.$3,
            domainMax: meta.$4,
            initial: ChartKind.hbar,
            // حصة كل شعبة من نسبة الغياب لا معنى لها: الحلقة للأعداد فقط.
            kinds: rate
                ? const [ChartKind.hbar, ChartKind.bar]
                : const [
                    ChartKind.hbar,
                    ChartKind.bar,
                    ChartKind.donut,
                    ChartKind.pie,
                  ],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('الشعب', 'Sections').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('sectionLabel'),
              subtitle: [
                r.str('program'),
                if (r.str('homeroom').isNotEmpty)
                  '${L('المربي', 'Homeroom').of(context)}: ${r.str('homeroom')}',
              ].where((x) => x.isNotEmpty).join(' · '),
              figs: [
                _Fig(
                  L('الطلاب', 'Pupils').of(context),
                  '${r.integer('students')}',
                ),
                _Fig(
                  L('أيام الحضور', 'Days').of(context),
                  '${r.integer('attendanceDays')}',
                ),
                _Fig(L('غياب', 'Absent').of(context), '${r.integer('absent')}'),
                _Fig(
                  L('بعذر', 'Excused').of(context),
                  '${r.integer('excused')}',
                ),
                _Fig(
                  L('نسبة الغياب', 'Absence').of(context),
                  r.integer('attendanceDays') == 0
                      ? '—'
                      : _pct(r.dbl('absenceRate')),
                  tone: r.dbl('absenceRate') > 10 ? Tone.danger : null,
                ),
                _Fig(
                  L('سلبي', 'Negative').of(context),
                  '${r.integer('negative')}',
                ),
                _Fig(
                  L('إيجابي', 'Positive').of(context),
                  '${r.integer('positive')}',
                ),
                _Fig(
                  L('معدل العلامات', 'Average').of(context),
                  _pct(r.dblOr('marksAverage')),
                ),
                _Fig(
                  L('امتحانات', 'Exams').of(context),
                  '${r.integer('exams')}',
                ),
                _Fig(
                  L('زيارات العيادة', 'Clinic').of(context),
                  '${r.integer('visits')}',
                ),
              ],
            ),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------- ملخص لوحة القيادة

/// ملخص القيادة لشاشة نائب المدير الرئيسية: إلى أين وصل إدخال العلامات،
/// وكم يُلتزم بأخذ الحضور، والأسماء الثلاثة في أسفل كلٍّ منهما — من يكلّمهم
/// نائب المدير أولاً. الضغط يفتح التقارير كاملة عبر [onOpen].
///
/// نسخة `src/components/reports/leadership-summary.tsx`.
class LeadershipSummaryCard extends StatefulWidget {
  const LeadershipSummaryCard({super.key, this.onOpen});

  /// يفتح [LeadershipReportsScreen]؛ بدونه تُعرض البطاقة بلا رابط.
  final VoidCallback? onOpen;

  @override
  State<LeadershipSummaryCard> createState() => _LeadershipSummaryCardState();
}

class _LeadershipSummaryCardState extends State<LeadershipSummaryCard> {
  late Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .leadershipSummary();

  void _reload() =>
      setState(() => _future = context.read<Api>().leadershipSummary());

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 260, radius: 20);
        }
        if (snap.hasError) {
          return AppCard(
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            child: Row(
              children: [
                Icon(Icons.cloud_off_rounded, size: 19, color: c.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    L(
                      'تعذّر تحميل متابعة القيادة',
                      'Could not load the leadership summary',
                    ).of(context),
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ),
                TextButton(
                  onPressed: _reload,
                  child: Text(Strings.of(context).retry),
                ),
              ],
            ),
          );
        }
        final d = snap.data ?? const <String, dynamic>{};
        final marks = d.obj('marks');
        final att = d.obj('attendance');
        final mPct = marks.dblOr('pct');
        final aPct = att.dblOr('pct');
        final teachers = marks.integer('teachers');
        return AppCard(
          key: const ValueKey('leadership-summary'),
          onTap: widget.onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardHeader(
                title: L('متابعة القيادة', 'Leadership follow-up').of(context),
                actionLabel: widget.onOpen == null
                    ? null
                    : L('كل التقارير', 'All reports').of(context),
                onAction: widget.onOpen,
              ),
              const SizedBox(height: 12),
              _SummaryMetric(
                icon: Icons.fact_check_rounded,
                label: L('إدخال العلامات', 'Marks entry').of(context),
                value: _pct(mPct),
                hint:
                    '${marks.integer('entered')} ${L('من', 'of').of(context)} ${marks.integer('expected')} ${L('علامة مطلوبة', 'marks due').of(context)}',
                progress: mPct ?? 0,
                tone: _rate(mPct, 90, 60),
              ),
              _SummaryMetric(
                icon: Icons.person_off_rounded,
                label: L(
                  'معلمون لم يُدخلوا علاماتهم',
                  'Teachers with no marks',
                ).of(context),
                value: '${marks.integer('teachersNoMarks')}',
                hint:
                    '${L('ولدى', 'and').of(context)} ${marks.integer('teachersWithMissing')} ${L('من', 'of').of(context)} $teachers ${L('معلماً نواقص', 'teachers have gaps').of(context)}',
                progress: teachers == 0
                    ? 0
                    : marks.integer('teachersComplete') * 100 / teachers,
                tone: marks.integer('teachersNoMarks') > 0
                    ? Tone.danger
                    : Tone.success,
              ),
              _SummaryMetric(
                icon: Icons.how_to_reg_rounded,
                label: L('الالتزام بأخذ الحضور', 'Registers taken').of(context),
                value: _pct(aPct),
                hint:
                    '${att.integer('missing')} ${L('كشفاً لم يؤخذ في', 'missing over').of(context)} ${att.integer('schoolDays')} ${L('يوماً دراسياً', 'school days').of(context)}',
                progress: aPct ?? 0,
                tone: _rate(aPct, 95, 75),
              ),
              const SizedBox(height: 4),
              _TopList(
                title: L(
                  'الأبعد عن إكمال العلامات',
                  'Furthest from complete marks',
                ).of(context),
                empty: L(
                  'كل المعلمين أكملوا علاماتهم',
                  'Every teacher is complete',
                ).of(context),
                rows: [
                  for (final t in d.objs('topMissingMarks'))
                    (
                      t.str('name'),
                      t.str('state') == 'none'
                          ? L('لم يُدخل', 'None').of(context)
                          : _pct(t.dblOr('pct')),
                      t.integer('missing') > 0
                          ? '${t.integer('missing')} ${L('ناقصة', 'missing').of(context)}'
                          : '',
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _TopList(
                title: L(
                  'شعب لم يؤخذ حضورها',
                  'Sections without registers',
                ).of(context),
                empty: L(
                  'أُخذ الحضور لكل الشعب',
                  'Every section is taken',
                ).of(context),
                rows: [
                  for (final x in d.objs('topMissingAttendance'))
                    (
                      x.str('name'),
                      _pct(x.dblOr('pct')),
                      '${x.integer('missing')} ${L('يوماً', 'days').of(context)}',
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
    required this.progress,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final double progress;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Num(
                      value,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Meter(value: progress / 100, color: c.solid(tone), height: 6),
                const SizedBox(height: 4),
                Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopList extends StatelessWidget {
  const _TopList({
    required this.title,
    required this.empty,
    required this.rows,
  });

  final String title;
  final String empty;

  /// (الاسم، القيمة، تلميح)
  final List<(String, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Text(empty, style: TextStyle(fontSize: 11.5, color: c.muted))
          else
            for (final (i, (name, value, hint)) in rows.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.dangerSoft,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Num(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: c.danger,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: c.fg),
                      ),
                    ),
                    if (hint.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        hint,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

// ------------------------------------------------ متابعة المعلمين

/// One line per teacher: marks, weekly preparation, class log and activity,
/// with the gaps said in words — the supervisor's first read.
class _FollowUpView extends StatelessWidget {
  const _FollowUpView(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final s = d.obj('summary');
    final rows = d.objs('rows');
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.manage_search_rounded,
        title: L(
          'لا يوجد معلمون ضمن هذا الاختيار',
          'No teachers match this choice',
        ).of(context),
      );
    }
    Tone tone(String state) => switch (state) {
      'good' => Tone.success,
      'bad' => Tone.danger,
      _ => Tone.warm,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('معلمون بلا ملاحظات', 'All in order').of(context),
            '${s.integer('good')}',
            '${L('من', 'of').of(context)} ${s.integer('teachers')}',
            Icons.verified_rounded,
            Tone.success,
          ),
          (
            L('بحاجة متابعة', 'Need a word').of(context),
            '${s.integer('warn')}',
            L('ملاحظة أو اثنتان', 'One or two gaps').of(context),
            Icons.info_rounded,
            s.integer('warn') > 0 ? Tone.warm : Tone.success,
          ),
          (
            L('بحاجة تدخّل', 'Need action').of(context),
            '${s.integer('bad')}',
            L('ثلاث ملاحظات فأكثر', 'Three gaps or more').of(context),
            Icons.report_rounded,
            s.integer('bad') > 0 ? Tone.danger : Tone.success,
          ),
          (
            L('إدخال العلامات', 'Marks entered').of(context),
            _pct(s.dblOr('marksPct')),
            '${L('التحضير', 'Preparation').of(context)}: ${_pct(s.dblOr('prepPct'))}',
            Icons.fact_check_rounded,
            _rate(s.dblOr('marksPct')),
          ),
        ]),
        const SizedBox(height: 6),
        _ListHead(L('المعلمون', 'Teachers').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('teacherName'),
              pill: Pill(switch (r.str('state')) {
                'good' => L('منتظم', 'On track').of(context),
                'bad' => L('بحاجة تدخّل', 'Action').of(context),
                _ => L('متابعة', 'Follow up').of(context),
              }, tone: tone(r.str('state'))),
              figs: [
                _Fig(
                  L('العلامات', 'Marks').of(context),
                  _pct(r.dblOr('marksPct')),
                  tone: _rate(r.dblOr('marksPct')),
                ),
                _Fig(
                  L('التحضير', 'Prepared').of(context),
                  _pct(r.dblOr('prepPct')),
                  tone: _rate(r.dblOr('prepPct'), 85, 50),
                ),
                _Fig(
                  L('عمق التحضير', 'Depth').of(context),
                  _pct(r.dblOr('depthPct')),
                ),
                _Fig(
                  L('سجل الحصص', 'Logged').of(context),
                  _pct(r.dblOr('logPct')),
                ),
                _Fig(
                  L('أيام نشاط', 'Active days').of(context),
                  '${r.integer('activeDays')}',
                ),
              ],
              footer: [for (final g in r.strs('gaps')) '• $g'],
            ),
        ]),
      ],
    );
  }
}

// ------------------------------------------------ التحضير الأسبوعي

/// How many of each teacher's lessons were prepared, how early and how fully,
/// and week by week.
class _PrepView extends StatelessWidget {
  const _PrepView(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final s = d.obj('summary');
    final rows = d.objs('rows');
    final weeks = d.objs('weeks');
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.edit_calendar_rounded,
        title: L(
          'لا توجد حصص في هذه الفترة',
          'No lessons in this period',
        ).of(context),
      );
    }
    final prep = s.dblOr('prepPct');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('حصص محضّرة', 'Lessons prepared').of(context),
            _pct(prep),
            '${s.integer('prepared')} / ${s.integer('lessons')}',
            Icons.menu_book_rounded,
            _rate(prep, 85, 50),
          ),
          (
            L('حُضّرت مسبقاً', 'Prepared ahead').of(context),
            _pct(s.dblOr('earlyPct')),
            L('قبل يوم الحصة', 'Before the lesson day').of(context),
            Icons.schedule_rounded,
            _rate(s.dblOr('earlyPct'), 70, 40),
          ),
          (
            L('عمق التحضير', 'Depth').of(context),
            _pct(s.dblOr('depthPct')),
            L(
              'حقول خطة الدرس المعبّأة',
              'Lesson-plan fields filled',
            ).of(context),
            Icons.layers_rounded,
            _rate(s.dblOr('depthPct'), 70, 40),
          ),
          (
            L('معلمون بلا تحضير', 'Teachers with none').of(context),
            '${s.integer('teachersNone')}',
            '${L('من', 'of').of(context)} ${s.integer('teachers')}',
            Icons.person_off_rounded,
            s.integer('teachersNone') > 0 ? Tone.danger : Tone.success,
          ),
        ]),
        _ChartCard(
          title: L(
            'نسبة التحضير حسب المعلم',
            'Preparation by teacher',
          ).of(context),
          chart: ReportChart(
            memoryKey: 'lead-prep',
            labels: [for (final r in rows) r.str('teacherName')],
            series: [
              ChartSeries(
                L('محضّرة', 'Prepared').of(context),
                ReportChart.column(rows, 'prepPct'),
              ),
              ChartSeries(
                L('مسبقاً', 'Ahead').of(context),
                ReportChart.column(rows, 'earlyPct'),
              ),
            ],
            suffix: '%',
            domainMax: 100,
            initial: ChartKind.hbar,
            kinds: const [ChartKind.hbar, ChartKind.bar],
          ),
        ),
        const SizedBox(height: 6),
        _ListHead(L('المعلمون', 'Teachers').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('teacherName'),
              progress: r.dblOr('prepPct'),
              progressLabel: L('محضّرة', 'Prepared').of(context),
              progressTone: _rate(r.dblOr('prepPct'), 85, 50),
              figs: [
                _Fig(
                  L('الحصص', 'Lessons').of(context),
                  '${r.integer('lessons')}',
                ),
                _Fig(
                  L('بلا تحضير', 'Missing').of(context),
                  '${r.integer('missing')}',
                  tone: r.integer('missing') > 0 ? Tone.danger : null,
                ),
                _Fig(
                  L('مسبقاً', 'Ahead').of(context),
                  _pct(r.dblOr('earlyPct')),
                ),
                _Fig(
                  L('العمق', 'Depth').of(context),
                  _pct(r.dblOr('depthPct')),
                ),
                _Fig(
                  L('أسابيع كاملة', 'Full weeks').of(context),
                  '${r.integer('weeksComplete')} / ${weeks.length}',
                ),
              ],
              footer: [
                for (final w in weeks)
                  if (r.obj('weeks').obj(w.str('week')).isNotEmpty)
                    '${w.str('label')}: ${r.obj('weeks').obj(w.str('week')).integer('prepared')}/${r.obj('weeks').obj(w.str('week')).integer('lessons')}',
              ],
            ),
        ]),
      ],
    );
  }
}

// ------------------------------------------------ أداء المواد

/// Each subject across a grade's sections: where one section lags its
/// sisters in the same subject.
class _PerformanceView extends StatelessWidget {
  const _PerformanceView(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = d.obj('summary');
    final programs = d.objs('programs');
    final threshold = d.dbl('threshold', 50);
    if (programs.isEmpty) {
      return EmptyState(
        icon: Icons.leaderboard_rounded,
        title: L(
          'لا توجد علامات منشورة في هذه الفترة',
          'No published marks in this period',
        ).of(context),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('المعدل العام', 'Overall average').of(context),
            _pct(s.dblOr('average')),
            '${s.integer('subjects')} ${L('مادة', 'subjects').of(context)} · ${s.integer('sections')} ${L('شعبة', 'sections').of(context)}',
            Icons.leaderboard_rounded,
            _rate(s.dblOr('average'), 75, threshold),
          ),
          (
            L('علامات دون الحد', 'Below the line').of(context),
            '${s.integer('below')}',
            '${L('الحد', 'Line').of(context)} ${_n(threshold)}%',
            Icons.trending_down_rounded,
            s.integer('below') > 0 ? Tone.warm : Tone.success,
          ),
        ]),
        for (final g in programs) ...[
          const SizedBox(height: 6),
          _ListHead(g.str('program')),
          for (final row in g.objs('rows'))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                radius: 15,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            row.str('name'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                        Num(
                          _pct(row.dblOr('average')),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: c.fg,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final sec in g.objs('sections'))
                          if (row.obj('cells').obj(sec.str('id')).isNotEmpty)
                            Builder(
                              builder: (context) {
                                final cell = row
                                    .obj('cells')
                                    .obj(sec.str('id'));
                                final avg = cell.dblOr('average');
                                final behind =
                                    avg != null &&
                                    row.dblOr('average') != null &&
                                    avg < row.dblOr('average')! - 10;
                                final (bg, fg) = c.tone(
                                  behind
                                      ? Tone.danger
                                      : (avg != null && avg < threshold
                                            ? Tone.warm
                                            : Tone.muted),
                                );
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '${sec.str('label')}: ${_pct(avg)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: fg,
                                    ),
                                  ),
                                );
                              },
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
}

// ------------------------------------------------ طلاب يحتاجون دعماً

/// Pupils below the line in one subject or more, with their absences and
/// behaviour notes beside — who needs a word, and in what.
class _AtRiskView extends StatelessWidget {
  const _AtRiskView(this.d);

  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final s = d.obj('summary');
    final rows = d.objs('rows');
    final threshold = d.dbl('threshold', 50);
    if (rows.isEmpty) {
      return EmptyState(
        icon: Icons.health_and_safety_rounded,
        title: L(
          'لا يوجد طلاب دون الحد في هذه الفترة',
          'No pupils below the line in this period',
        ).of(context),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Kpis([
          (
            L('طلاب دون الحد', 'Below the line').of(context),
            '${s.integer('atRisk')}',
            '${L('من', 'of').of(context)} ${s.integer('students')} · ${L('الحد', 'line').of(context)} ${_n(threshold)}%',
            Icons.health_and_safety_rounded,
            s.integer('atRisk') > 0 ? Tone.warm : Tone.success,
          ),
          (
            L('في مادتين فأكثر', 'In two subjects or more').of(context),
            '${s.integer('twoOrMore')}',
            '${L('ثلاث فأكثر', 'Three or more').of(context)}: ${s.integer('threeOrMore')}',
            Icons.report_rounded,
            s.integer('twoOrMore') > 0 ? Tone.danger : Tone.success,
          ),
        ]),
        const SizedBox(height: 6),
        _ListHead(L('الطلاب', 'Pupils').of(context)),
        _Cards([
          for (final r in rows)
            _RowCard(
              title: r.str('name'),
              subtitle: r.str('sectionLabel'),
              pill: Pill(
                '${r.integer('weakCount')} ${L('مادة', 'subjects').of(context)}',
                tone: r.integer('weakCount') >= 2 ? Tone.danger : Tone.warm,
              ),
              figs: [
                _Fig(
                  L('المعدل', 'Average').of(context),
                  _pct(r.dblOr('average')),
                ),
                _Fig(
                  L('غياب', 'Absences').of(context),
                  '${r.integer('absences')}',
                  tone: r.integer('absences') > 5 ? Tone.danger : null,
                ),
                _Fig(
                  L('سلوك سلبي', 'Negative notes').of(context),
                  '${r.integer('negative')}',
                  tone: r.integer('negative') > 0 ? Tone.warm : null,
                ),
              ],
              footer: [
                for (final w in r.objs('weak'))
                  '${w.str('name')}: ${_pct(w.dblOr('percent'))}',
              ],
            ),
        ]),
      ],
    );
  }
}
