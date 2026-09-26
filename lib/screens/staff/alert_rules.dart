import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// «>=» read as words, as the web's rule builder shows it.
L _opWords(String op) => switch (op) {
  '>=' => L('أكبر من أو يساوي', 'at least'),
  '>' => L('أكبر من', 'more than'),
  '<=' => L('أقل من أو يساوي', 'at most'),
  '<' => L('أقل من', 'less than'),
  '=' => L('يساوي', 'equal to'),
  _ => L(op, op),
};

Tone _severityTone(String s) => switch (s) {
  'Critical' => Tone.danger,
  'Serious' => Tone.warm,
  'Warning' => Tone.warm,
  _ => Tone.info,
};

/// Close an alert: resolved (the matter was dealt with) or dismissed (it did
/// not apply), with a note either way. Closing lifts any block it imposed.
Future<bool> resolveAlertSheet(BuildContext context, String alert) async {
  final res = await showAppSheet<(bool, String)>(
    context,
    child: const _ResolveSheet(),
  );
  if (res == null || !context.mounted) return false;
  final done = await runAction(
    context,
    () => context.read<Api>().resolveAlert(
      alert,
      notes: res.$2.isEmpty ? null : res.$2,
      dismiss: res.$1,
    ),
  );
  return done != null;
}

class _ResolveSheet extends StatefulWidget {
  const _ResolveSheet();

  @override
  State<_ResolveSheet> createState() => _ResolveSheetState();
}

class _ResolveSheetState extends State<_ResolveSheet> {
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: L('معالجة التنبيه', 'Handle the alert').of(context)),
        AppTextField(
          controller: _notes,
          lines: 3,
          hint: L(
            'ما الذي تمّ؟ (اختياري)',
            'What was done? (optional)',
          ).of(context),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () =>
              Navigator.of(context).pop((false, _notes.text.trim())),
          icon: const Icon(Icons.task_alt_rounded),
          label: Text(L('تمت المعالجة', 'Resolved').of(context)),
        ),
        const SizedBox(height: 6),
        OutlinedButton(
          onPressed: () =>
              Navigator.of(context).pop((true, _notes.text.trim())),
          child: Text(
            L(
              'إلغاء التنبيه — لا ينطبق',
              'Dismiss — does not apply',
            ).of(context),
          ),
        ),
      ],
    );
  }
}

/// The rules that raise alerts: what each watches, how severe, how many
/// alerts it has open; run, edit, switch off or delete.
class AlertRulesView extends StatefulWidget {
  const AlertRulesView({super.key});

  @override
  State<AlertRulesView> createState() => _AlertRulesViewState();
}

class _AlertRulesViewState extends State<AlertRulesView> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<Api>().alertRules();

  void _reload() => setState(() {
    _future = _load();
  });

  Future<void> _edit([String? id]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AlertRuleFormScreen(id: id)),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _actions(Map<String, dynamic> r) async {
    final action = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: r.str('name')),
          ListTile(
            leading: const Icon(Icons.play_arrow_rounded),
            title: Text(L('تشغيل الآن', 'Run now').of(context)),
            onTap: () => Navigator.of(context).pop('run'),
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(L('تعديل', 'Edit').of(context)),
            onTap: () => Navigator.of(context).pop('edit'),
          ),
          ListTile(
            leading: Icon(
              r.flag('enabled')
                  ? Icons.pause_circle_outline
                  : Icons.play_circle_outline,
            ),
            title: Text(
              r.flag('enabled')
                  ? L('إيقاف القاعدة', 'Switch off').of(context)
                  : L('تفعيل القاعدة', 'Switch on').of(context),
            ),
            onTap: () => Navigator.of(context).pop('toggle'),
          ),
          ListTile(
            leading: Icon(
              Icons.delete_outline_rounded,
              color: context.c.danger,
            ),
            title: Text(
              L('حذف', 'Delete').of(context),
              style: TextStyle(color: context.c.danger),
            ),
            onTap: () => Navigator.of(context).pop('delete'),
          ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    final api = context.read<Api>();
    switch (action) {
      case 'edit':
        await _edit(r.str('id'));
        return;
      case 'run':
        final res = await runAction(
          context,
          () => api.runAlertRules(rule: r.str('id')),
        );
        if (res != null && mounted) _reload();
      case 'toggle':
        final full = await api.alertRule(r.str('id'));
        if (!mounted) return;
        final res = await runAction(
          context,
          () => api.saveAlertRule({
            ...full,
            'rule_name': full.str('name'),
            'enabled': r.flag('enabled') ? 0 : 1,
          }),
        );
        if (res != null && mounted) _reload();
      case 'delete':
        final ok = await confirmAction(
          context,
          title: L('حذف القاعدة؟', 'Delete the rule?').of(context),
          confirm: L('حذف', 'Delete').of(context),
          danger: true,
        );
        if (!ok || !mounted) return;
        final res = await runAction(
          context,
          () => api.deleteAlertRule(r.str('id')),
        );
        if (res != null && mounted) _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: Strings.of(context).errGeneric,
            onRetry: _reload,
          );
        }
        final rules = snap.data!;
        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 92),
                children: [
                  if (rules.isEmpty)
                    EmptyState(
                      icon: Icons.rule_rounded,
                      title: L('لا قواعد بعد', 'No rules yet').of(context),
                    ),
                  for (final r in rules)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        radius: 16,
                        padding: const EdgeInsets.all(13),
                        onTap: () => _actions(r),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    r.str('name'),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.fg,
                                    ),
                                  ),
                                ),
                                Pill(
                                  r.str('severity_label', r.str('severity')),
                                  tone: _severityTone(r.str('severity')),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${r.str('trigger_label')} ${_opWords(r.str('operator')).of(context)} ${fmtNum(r.dblOr('threshold'))} ${r.str('unit')}'
                                  .bidi,
                              style: TextStyle(fontSize: 12, color: c.fg),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (!r.flag('enabled')) ...[
                                  Pill(
                                    L('متوقفة', 'Off').of(context),
                                    tone: Tone.muted,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Text(
                                  '${L('تنبيهات مفتوحة', 'Open alerts').of(context)}: ${r.integer('open_alerts')}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Positioned(
              bottom: 18,
              left: 18,
              right: 18,
              child: Row(
                children: [
                  FilledButton.icon(
                    onPressed: () => _edit(),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(L('قاعدة جديدة', 'New rule').of(context)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res = await runAction(
                        context,
                        () => context.read<Api>().runAlertRules(),
                      );
                      if (res != null && mounted) _reload();
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(L('تشغيل الكل', 'Run all').of(context)),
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

/// A rule built or edited: what to watch (trigger, comparison, threshold,
/// period), for whom (all / a grade / a section), how severe, what the
/// family reads, and what happens (notify, warnings, blocking pages).
class AlertRuleFormScreen extends StatefulWidget {
  const AlertRuleFormScreen({super.key, this.id});

  final String? id;

  @override
  State<AlertRuleFormScreen> createState() => _AlertRuleFormScreenState();
}

class _AlertRuleFormScreenState extends State<AlertRuleFormScreen> {
  late Future<void> _ready = _load();
  Map<String, dynamic> _opts = const {};
  final _name = TextEditingController();
  final _threshold = TextEditingController();
  final _days = TextEditingController();
  final _title = TextEditingController();
  final _message = TextEditingController();
  String _trigger = '';
  String _operator = '>=';
  String _severity = 'Warning';
  String _appliesTo = 'All';
  String? _program;
  String? _group;
  bool _enabled = true;
  String _level = 'Notify';
  final Set<String> _notify = {'student', 'parent'};
  final Set<String> _block = {};
  String? _preview;
  bool _saving = false;

  Future<void> _load() async {
    final api = context.read<Api>();
    _opts = await api.alertRuleOptions();
    final triggers = _opts.objs('triggers');
    if (triggers.isNotEmpty) _trigger = triggers.first.str('code');
    if (widget.id == null) return;
    final r = await api.alertRule(widget.id!);
    _name.text = r.str('name');
    _threshold.text = fmtNum(r.dblOr('threshold')).replaceAll('—', '');
    _days.text = r.integer('within_days') == 0
        ? ''
        : '${r.integer('within_days')}';
    _title.text = r.str('title');
    _message.text = r.str('message');
    _trigger = r.str('trigger', _trigger);
    _operator = r.str('operator', '>=');
    _severity = r.str('severity', 'Warning');
    _appliesTo = r.str('applies_to', 'All');
    _program = r['program'] as String?;
    _group = r['student_group'] as String?;
    _enabled = r.flag('enabled');
    final actions = r.objs('actions');
    if (actions.isNotEmpty) {
      final a = actions.first;
      _level = a.str('action_type', 'Notify');
      _notify
        ..clear()
        ..addAll(
          a
              .str('notify_roles')
              .split(',')
              .map((x) => x.trim())
              .where((x) => x.isNotEmpty),
        );
      _block
        ..clear()
        ..addAll(
          a
              .str('block_pages')
              .split(',')
              .map((x) => x.trim())
              .where((x) => x.isNotEmpty),
        );
    }
  }

  @override
  void dispose() {
    for (final x in [_name, _threshold, _days, _title, _message]) {
      x.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _payload() => {
    if (widget.id != null) 'id': widget.id,
    'rule_name': _name.text.trim(),
    'trigger': _trigger,
    'operator': _operator,
    'threshold': double.tryParse(_threshold.text.trim()) ?? 0,
    'within_days': int.tryParse(_days.text.trim()) ?? 0,
    'severity': _severity,
    'applies_to': _appliesTo,
    'program': _appliesTo == 'Program' ? _program : null,
    'student_group': _appliesTo == 'Student Group' ? _group : null,
    'title': _title.text.trim(),
    'message': _message.text.trim(),
    'enabled': _enabled ? 1 : 0,
    'actions': [
      {
        'action_type': _level,
        'notify_roles': _notify.join(','),
        if (_level == 'Block Access') 'block_pages': _block.toList(),
      },
    ],
  };

  Future<void> _runPreview() async {
    try {
      final r = await context.read<Api>().previewAlertRule(_payload());
      if (!mounted) return;
      setState(
        () => _preview = L(
          'تنطبق الآن على ${r.integer('matched')} من ${r.integer('scope')} طالباً',
          'Would match ${r.integer('matched')} of ${r.integer('scope')} pupils now',
        ).of(context),
      );
    } catch (_) {}
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty ||
        _title.text.trim().isEmpty ||
        _message.text.trim().isEmpty) {
      showAppToast(
        context,
        L(
          'اسم القاعدة وعنوان الرسالة ونصها مطلوبة',
          'Name, title and message are required',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveAlertRule(_payload()),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  Widget _chips(
    List<(String, String)> options,
    String? value,
    void Function(String) on,
  ) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (code, label) in options)
        ChoiceChip(
          label: Text(label),
          selected: value == code,
          onSelected: (_) => setState(() {
            on(code);
            _preview = null;
          }),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.id == null
          ? L('قاعدة تنبيه جديدة', 'New alert rule').of(context)
          : L('تعديل القاعدة', 'Edit rule').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: FutureBuilder<void>(
        future: _ready,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: Strings.of(context).errGeneric,
              onRetry: () => setState(() {
                _ready = _load();
              }),
            );
          }
          final triggers = _opts.objs('triggers');
          final unit =
              triggers
                  .where((t) => t.str('code') == _trigger)
                  .firstOrNull
                  ?.str('unit') ??
              '';
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
            children: [
              FieldLabel(L('اسم القاعدة', 'Rule name').of(context)),
              AppTextField(controller: _name),
              FieldLabel(L('ما الذي تراقبه', 'What it watches').of(context)),
              _chips(
                [for (final t in triggers) (t.str('code'), t.str('label'))],
                _trigger,
                (v) => _trigger = v,
              ),
              FieldLabel(L('المقارنة', 'Comparison').of(context)),
              _chips(
                [
                  for (final o in _opts.objs('operators'))
                    (o.str('code'), o.str('label')),
                ],
                _operator,
                (v) => _operator = v,
              ),
              FieldLabel(
                '${L('الحد', 'Threshold').of(context)}${unit.isEmpty ? '' : ' ($unit)'}',
              ),
              AppTextField(
                controller: _threshold,
                number: true,
                onChanged: (_) => _preview = null,
              ),
              FieldLabel(
                L(
                  'خلال آخر (أيام) — اختياري',
                  'Within the last (days) — optional',
                ).of(context),
              ),
              AppTextField(controller: _days, number: true),
              FieldLabel(L('تنطبق على', 'Applies to').of(context)),
              _chips(
                [
                  ('All', L('كل الطلاب', 'All pupils').of(context)),
                  ('Program', L('صف', 'A grade').of(context)),
                  ('Student Group', L('شعبة', 'A section').of(context)),
                ],
                _appliesTo,
                (v) => _appliesTo = v,
              ),
              if (_appliesTo == 'Program')
                _chips(
                  [for (final p in _opts.strs('programs')) (p, p)],
                  _program,
                  (v) => _program = v,
                ),
              if (_appliesTo == 'Student Group')
                _chips(
                  [
                    for (final g in _opts.objs('groups'))
                      (g.str('id'), g.str('name')),
                  ],
                  _group,
                  (v) => _group = v,
                ),
              FieldLabel(L('الشدة', 'Severity').of(context)),
              _chips(
                [
                  for (final sv in _opts.objs('severities'))
                    (sv.str('code'), sv.str('label')),
                ],
                _severity,
                (v) => _severity = v,
              ),
              FieldLabel(L('عنوان الرسالة', 'Message title').of(context)),
              AppTextField(controller: _title),
              FieldLabel(L('نص الرسالة', 'Message').of(context)),
              AppTextField(controller: _message, lines: 3),
              FieldLabel(L('الإجراء', 'Action').of(context)),
              _chips(
                [
                  for (final l in _opts.objs('levels'))
                    (l.str('code'), l.str('label')),
                ],
                _level,
                (v) => _level = v,
              ),
              FieldLabel(L('من يُبلَّغ', 'Who is told').of(context)),
              Wrap(
                spacing: 6,
                children: [
                  for (final (code, label) in [
                    ('student', L('الطالب', 'Pupil')),
                    ('parent', L('ولي الأمر', 'Parent')),
                    ('teacher', L('المعلمون', 'Teachers')),
                  ])
                    FilterChip(
                      label: Text(label.of(context)),
                      selected: _notify.contains(code),
                      onSelected: (v) => setState(
                        () => v ? _notify.add(code) : _notify.remove(code),
                      ),
                    ),
                ],
              ),
              if (_level == 'Block Access') ...[
                FieldLabel(L('الصفحات المحجوبة', 'Pages blocked').of(context)),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final pg in _opts.objs('pages'))
                      FilterChip(
                        label: Text(pg.str('label')),
                        selected: _block.contains(pg.str('path')),
                        onSelected: (v) => setState(
                          () => v
                              ? _block.add(pg.str('path'))
                              : _block.remove(pg.str('path')),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              SwitchRow(
                title: L('القاعدة مفعّلة', 'Rule on').of(context),
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _runPreview,
                icon: const Icon(Icons.visibility_rounded),
                label: Text(
                  L(
                    'كم طالباً تنطبق عليهم الآن؟',
                    'How many pupils now?',
                  ).of(context),
                ),
              ),
              if (_preview != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _preview!,
                    style: TextStyle(fontSize: 12.5, color: c.primary),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
