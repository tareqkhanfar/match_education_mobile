import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../staff/specialist_forms_screen.dart' show printFormHtml;

const _homeroom = 'homeroom';

Tone _scaleTone(String name) =>
    name == 'warning' ? Tone.warm : toneFromName(name);

/// نماذج التقييم الدورية — التقييم الشهري (أو النصفي أو السنوي) للطالب.
///
/// المعلم يقيّم موادّه في شعبه، ومربي الصف حقوله في شعبته؛ والإدارة تتابع ما
/// أُدخل ومن أدخله وما ينقص، وتفتح الفترة للمعلمين، وتطبع تقرير كل طالب كما
/// صُمّم على الورق. بناء النماذج نفسها من الويب.
class PeriodicEvaluationsScreen extends StatefulWidget {
  const PeriodicEvaluationsScreen({super.key, required this.office});

  final bool office;

  @override
  State<PeriodicEvaluationsScreen> createState() =>
      _PeriodicEvaluationsScreenState();
}

class _PeriodicEvaluationsScreenState extends State<PeriodicEvaluationsScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  late int _tab = widget.office ? 0 : 1;
  String? _form;
  String? _period;
  String? _group;
  String? _choice;

  Future<Map<String, dynamic>> _load() => context.read<Api>().periodicOptions();

  void _reload() => setState(() => _future = _load());

  Future<String?> _pick(
    String title,
    List<(String, String)> items,
    String? current,
  ) => showAppSheet<String>(
    context,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .7,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: title),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final (id, label) in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(label),
                    selected: id == current,
                    trailing: id == current
                        ? Icon(Icons.check_rounded, color: context.c.primary)
                        : null,
                    onTap: () => Navigator.of(context).pop(id),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(18),
            child: Skeleton(height: 220, radius: 18),
          );
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
            onRetry: _reload,
          );
        }
        return _body(snap.data!);
      },
    );
  }

  Widget _body(Map<String, dynamic> o) {
    final c = context.c;
    final forms = [
      for (final f in o.objs('forms'))
        if (f.flag('isActive')) f,
    ];
    if (forms.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          EmptyState(
            icon: Icons.fact_check_rounded,
            title: L(
              'لا توجد نماذج تقييم فعّالة',
              'No active forms',
            ).of(context),
            subtitle: widget.office
                ? L(
                    'أنشئ نموذج التقييم من الويب (نماذج التقييم › النماذج).',
                    'Create a form on the web.',
                  ).of(context)
                : L(
                    'لم تُنشئ الإدارة نموذج تقييم لهذا العام بعد.',
                    'The school has not set one up yet.',
                  ).of(context),
          ),
        ],
      );
    }
    final form = forms.firstWhere(
      (f) => f.str('id') == _form,
      orElse: () => forms.first,
    );
    final periods = form.strs('periods');
    final period = periods.contains(_period)
        ? _period!
        : (form.str('openPeriod').isNotEmpty
              ? form.str('openPeriod')
              : (periods.isEmpty ? '' : periods.first));
    final programs = form.strs('programs');
    final sections = [
      for (final s in o.objs('sections'))
        if (programs.isEmpty || programs.contains(s.str('program'))) s,
    ];
    final section = sections.firstWhere(
      (s) => s.str('id') == _group,
      orElse: () => sections.isEmpty ? const {} : sections.first,
    );
    final choices = <(String, String)>[
      for (final crs in section.objs('courses'))
        (crs.str('id'), crs.str('name')),
      if (section.flag('isHomeroom'))
        (_homeroom, L('حقول مربي الصف', 'Homeroom lines').of(context)),
    ];
    final choice = choices.any((x) => x.$1 == _choice)
        ? _choice!
        : (choices.isEmpty ? null : choices.first.$1);

    final pickers = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (forms.length > 1) ...[
          FieldLabel(L('النموذج', 'Form').of(context)),
          PickerBox(
            icon: Icons.description_rounded,
            text: form.str('title'),
            onTap: () async {
              final v = await _pick(L('النموذج', 'Form').of(context), [
                for (final f in forms) (f.str('id'), f.str('title')),
              ], form.str('id'));
              if (v != null) setState(() => _form = v);
            },
          ),
        ],
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(L('الفترة', 'Period').of(context)),
                  PickerBox(
                    icon: Icons.date_range_rounded,
                    text: period,
                    onTap: () async {
                      final v = await _pick(L('الفترة', 'Period').of(context), [
                        for (final p in periods)
                          (
                            p,
                            p == form.str('openPeriod')
                                ? '$p — ${L('مفتوحة للإدخال', 'open').of(context)}'
                                : p,
                          ),
                      ], period);
                      if (v != null) setState(() => _period = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(L('الشعبة', 'Section').of(context)),
                  PickerBox(
                    icon: Icons.groups_rounded,
                    text: section.str('name', '—'),
                    onTap: sections.isEmpty
                        ? null
                        : () async {
                            final v = await _pick(
                              L('الشعبة', 'Section').of(context),
                              [
                                for (final s in sections)
                                  (s.str('id'), s.str('name')),
                              ],
                              section.str('id'),
                            );
                            if (v != null) setState(() => _group = v);
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_tab == 1 && choices.isNotEmpty) ...[
          FieldLabel(L('المادة', 'Subject').of(context)),
          PickerBox(
            icon: Icons.menu_book_rounded,
            text: choices.firstWhere((x) => x.$1 == choice).$2,
            onTap: () async {
              final v = await _pick(
                L('المادة', 'Subject').of(context),
                choices,
                choice,
              );
              if (v != null) setState(() => _choice = v);
            },
          ),
        ],
      ],
    );

    Widget content;
    if (sections.isEmpty) {
      content = EmptyState(
        icon: Icons.groups_rounded,
        title: L(
          'لا توجد شُعب لهذا النموذج',
          'No sections for this form',
        ).of(context),
      );
    } else if (_tab == 1) {
      content = choice == null
          ? EmptyState(
              icon: Icons.menu_book_rounded,
              title: L(
                'لا مواد لك في هذه الشعبة',
                'No subjects of yours here',
              ).of(context),
            )
          : _FillSheet(
              key: ValueKey(
                '${form.str('id')}|$period|${section.str('id')}|$choice',
              ),
              form: form.str('id'),
              period: period,
              group: section.str('id'),
              scope: choice == _homeroom ? 'homeroom' : 'subject',
              course: choice == _homeroom ? null : choice,
            );
    } else {
      content = _FollowUp(
        key: ValueKey('${form.str('id')}|$period|${section.str('id')}'),
        form: form,
        period: period,
        group: section.str('id'),
        canManage: o.flag('canManage'),
        onFormChanged: _reload,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        if (widget.office)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(L('المتابعة', 'Follow-up').of(context)),
                  icon: const Icon(Icons.insights_rounded),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text(L('الإدخال', 'Entry').of(context)),
                  icon: const Icon(Icons.edit_note_rounded),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
        pickers,
        const SizedBox(height: 12),
        DefaultTextStyle.merge(
          style: TextStyle(color: c.fg),
          child: content,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- الإدخال

class _FillSheet extends StatefulWidget {
  const _FillSheet({
    super.key,
    required this.form,
    required this.period,
    required this.group,
    required this.scope,
    this.course,
  });

  final String form;
  final String period;
  final String group;
  final String scope;
  final String? course;

  @override
  State<_FillSheet> createState() => _FillSheetState();
}

class _FillSheetState extends State<_FillSheet> {
  late Future<Map<String, dynamic>> _future = _load();
  final Map<String, Map<String, String>> _draft = {};
  final Map<String, TextEditingController> _ctrls = {};
  bool _dirty = false;
  bool _saving = false;

  Future<Map<String, dynamic>> _load() async {
    final data = await context.read<Api>().periodicSheet(
      form: widget.form,
      period: widget.period,
      studentGroup: widget.group,
      scope: widget.scope,
      course: widget.course,
    );
    _draft.clear();
    final values = data.obj('values');
    for (final s in data.objs('students')) {
      final mine = asMap(values[s.str('id')]);
      _draft[s.str('id')] = {
        for (final cr in data.objs('criteria'))
          cr.str('key'): mine.str(cr.str('key')),
      };
    }
    for (final ctrl in _ctrls.values) {
      ctrl.dispose();
    }
    _ctrls.clear();
    _dirty = false;
    return data;
  }

  @override
  void dispose() {
    for (final ctrl in _ctrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(String student, String key) => _ctrls.putIfAbsent(
    '$student|$key',
    () => TextEditingController(text: _draft[student]?[key] ?? ''),
  );

  void _set(String student, String key, String value) => setState(() {
    (_draft[student] ??= {})[key] = value;
    _dirty = true;
  });

  Future<void> _save() async {
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.savePeriodicSheet(
        form: widget.form,
        period: widget.period,
        studentGroup: widget.group,
        scope: widget.scope,
        course: widget.course,
        rows: {
          for (final e in _draft.entries)
            e.key: {for (final v in e.value.entries) v.key: v.value},
        },
      ),
      success: L('تم حفظ التقييم', 'Saved').of(context),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res != null) _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 260, radius: 18);
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر تحميل التقييم', 'Could not load').of(context),
            onRetry: () => setState(() => _future = _load()),
          );
        }
        final data = snap.data!;
        final criteria = data.objs('criteria');
        final scale = data.obj('form').objs('scale');
        final editable = data.flag('editable');
        final by = data.obj('by');
        if (criteria.isEmpty) {
          return EmptyState(
            icon: Icons.rule_rounded,
            title: L(
              'لا معايير هنا في هذا النموذج',
              'Nothing to fill here',
            ).of(context),
          );
        }
        final students = data.objs('students');
        final filled = students
            .where(
              (s) =>
                  (_draft[s.str('id')] ?? {}).values.any((v) => v.isNotEmpty),
            )
            .length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                Pill(
                  widget.scope == 'homeroom'
                      ? L('حقول مربي الصف', 'Homeroom lines').of(context)
                      : data.str('courseName'),
                  tone: widget.scope == 'homeroom' ? Tone.warm : Tone.primary,
                ),
                Pill(
                  '${L('مُعبّأ', 'Filled').of(context)} $filled/${students.length}',
                  tone: Tone.muted,
                ),
                if (!editable)
                  Pill(
                    data.str('reason', L('للعرض فقط', 'Read only').of(context)),
                    tone: Tone.danger,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            for (final (i, s) in students.indexed)
              AppCard(
                radius: 16,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Num(
                          '${s.intOr('roll') ?? i + 1}',
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.str('name'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                        ),
                        if (asMap(by[s.str('id')]).isNotEmpty)
                          Text(
                            asMap(by[s.str('id')]).str('name'),
                            style: TextStyle(fontSize: 10.5, color: c.muted),
                          ),
                      ],
                    ),
                    for (final cr in criteria) ...[
                      const SizedBox(height: 8),
                      Text(
                        cr.str('label'),
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                      const SizedBox(height: 5),
                      if (cr.str('type') == 'scale')
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final o in scale)
                              ChoiceChip(
                                label: Text(o.str('label')),
                                selected:
                                    _draft[s.str('id')]?[cr.str('key')] ==
                                    o.str('label'),
                                selectedColor: c
                                    .tone(_scaleTone(o.str('tone')))
                                    .$1,
                                showCheckmark: false,
                                onSelected: editable
                                    ? (on) => _set(
                                        s.str('id'),
                                        cr.str('key'),
                                        on ? o.str('label') : '',
                                      )
                                    : null,
                              ),
                          ],
                        )
                      else
                        TextField(
                          controller: _ctrl(s.str('id'), cr.str('key')),
                          enabled: editable,
                          keyboardType: cr.str('type') == 'number'
                              ? const TextInputType.numberWithOptions(
                                  decimal: true,
                                )
                              : TextInputType.text,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText:
                                cr.str('type') == 'number' && cr.dbl('max') > 0
                                ? '${L('من', 'Out of').of(context)} ${fmtNum(cr.dbl('max'))}'
                                : null,
                          ),
                          onChanged: (v) => _set(s.str('id'), cr.str('key'), v),
                        ),
                    ],
                  ],
                ),
              ),
            if (editable) ...[
              const SizedBox(height: 10),
              PrimaryButton(
                label: _dirty
                    ? L('حفظ التقييم', 'Save').of(context)
                    : L('محفوظ', 'Saved').of(context),
                icon: Icons.save_rounded,
                loading: _saving,
                onPressed: _dirty ? _save : null,
              ),
            ],
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------- المتابعة

class _FollowUp extends StatefulWidget {
  const _FollowUp({
    super.key,
    required this.form,
    required this.period,
    required this.group,
    required this.canManage,
    required this.onFormChanged,
  });

  final Map<String, dynamic> form;
  final String period;
  final String group;
  final bool canManage;
  final VoidCallback onFormChanged;

  @override
  State<_FollowUp> createState() => _FollowUpState();
}

class _FollowUpState extends State<_FollowUp> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .periodicOverview(
        form: widget.form.str('id'),
        period: widget.period,
        studentGroup: widget.group,
      );
  String? _view;

  Future<void> _openPeriod() async {
    final periods = widget.form.strs('periods');
    final open = widget.form.str('openPeriod');
    final picked = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: L('الإدخال للمعلمين', 'Entry for teachers').of(context),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_rounded),
            title: Text(L('مغلق', 'Closed').of(context)),
            selected: open.isEmpty,
            onTap: () => Navigator.of(context).pop(''),
          ),
          for (final p in periods)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_open_rounded),
              title: Text('${L('مفتوح', 'Open').of(context)}: $p'),
              selected: open == p,
              onTap: () => Navigator.of(context).pop(p),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.setPeriodicOpenPeriod(
        form: widget.form.str('id'),
        period: picked,
      ),
    );
    if (res != null) widget.onFormChanged();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 260, radius: 18);
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L('تعذّر التحميل', 'Could not load').of(context),
          );
        }
        final d = snap.data!;
        final students = d.objs('students');
        final courses = d.objs('courses');
        final entries = d.obj('entries');
        final subject = [
          for (final cr in d.obj('form').objs('criteria'))
            if (cr.str('scope') == 'subject') cr,
        ];
        final homeroomCriteria = [
          for (final cr in d.obj('form').objs('criteria'))
            if (cr.str('scope') == 'homeroom') cr,
        ];
        Map<String, dynamic> entry(String student, String key) =>
            asMap(asMap(entries[student])[key]);
        int done(String key) =>
            students.where((s) => entry(s.str('id'), key).isNotEmpty).length;
        Tone toneOf(int n) => n == 0
            ? Tone.danger
            : n < students.length
            ? Tone.warm
            : Tone.success;
        final open = widget.form.str('openPeriod');

        Widget chip(String key, String label, String sub) {
          final n = done(key);
          final (bg, fg) = c.tone(toneOf(n));
          final selected = _view == key;
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _view = selected ? null : key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? c.primary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Num(
                    '$label ($n/${students.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  Text(sub, style: TextStyle(fontSize: 10.5, color: fg)),
                ],
              ),
            ),
          );
        }

        final viewCriteria = _view == _homeroom ? homeroomCriteria : subject;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                if (widget.canManage)
                  ToolButton(
                    icon: open.isEmpty
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    label: open.isEmpty
                        ? L('الإدخال مغلق', 'Entry closed').of(context)
                        : '${L('مفتوح', 'Open').of(context)}: $open',
                    tone: open.isEmpty ? Tone.muted : Tone.success,
                    onTap: _openPeriod,
                  ),
                ToolButton(
                  icon: Icons.print_rounded,
                  label: L('طباعة الشعبة', 'Print section').of(context),
                  tone: Tone.primary,
                  onTap: () => printFormHtml(
                    context,
                    () => api.periodicCards(
                      form: widget.form.str('id'),
                      period: widget.period,
                      studentGroup: widget.group,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final crs in courses)
                  chip(
                    crs.str('id'),
                    crs.str('name'),
                    crs
                            .objs('teachers')
                            .map((t) => t.str('name'))
                            .join('، ')
                            .isEmpty
                        ? L('بلا معلم في الجدول', 'No teacher').of(context)
                        : crs
                              .objs('teachers')
                              .map((t) => t.str('name'))
                              .join('، '),
                  ),
                if (homeroomCriteria.isNotEmpty)
                  chip(
                    _homeroom,
                    L('مربي الصف', 'Homeroom').of(context),
                    d
                        .obj('section')
                        .obj('homeroom')
                        .str('name', L('غير محدد', 'Not set').of(context)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            for (final s in students)
              AppCard(
                radius: 14,
                padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.str('name'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (_view == null)
                            Num(
                              '${L('مُقيَّم في', 'Rated in').of(context)} '
                              '${courses.where((crs) => entry(s.str('id'), crs.str('id')).isNotEmpty).length}/${courses.length}'
                              '${homeroomCriteria.isEmpty ? '' : ' · ${L('مربي الصف', 'Homeroom').of(context)}: ${entry(s.str('id'), _homeroom).isNotEmpty ? '✓' : '—'}'}',
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            )
                          else if (entry(s.str('id'), _view!).isEmpty)
                            Pill(
                              L('لم يُقيَّم', 'Not rated').of(context),
                              tone: Tone.danger,
                            )
                          else
                            Text(
                              '${[for (final cr in viewCriteria) asMap(entry(s.str('id'), _view!)['values']).str(cr.str('key'))].where((v) => v.isNotEmpty).join(' · ')}'
                              '  — ${entry(s.str('id'), _view!).str('by')}',
                              style: TextStyle(fontSize: 12, color: c.success),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: L('طباعة التقرير', 'Print report').of(context),
                      icon: Icon(Icons.print_rounded, color: c.muted, size: 20),
                      onPressed: () => printFormHtml(
                        context,
                        () => api.periodicCards(
                          form: widget.form.str('id'),
                          period: widget.period,
                          studentGroup: widget.group,
                          students: [s.str('id')],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
