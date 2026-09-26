import 'dart:async';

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

const _numeric = {'Int', 'Float', 'Currency', 'Percent'};
const _long = {'Small Text', 'Text', 'Long Text', 'Text Editor'};

/// The office edits a pupil's, parent's or teacher's record: every field the
/// web's record editor shows, grouped as the web groups them. The server says
/// which fields may change; only changed values are sent.
class RecordEditorScreen extends StatefulWidget {
  const RecordEditorScreen({
    super.key,
    required this.doctype,
    required this.name,
    required this.title,
  });

  /// Student / Guardian / Instructor.
  final String doctype;
  final String name;
  final String title;

  @override
  State<RecordEditorScreen> createState() => _RecordEditorScreenState();
}

class _RecordEditorScreenState extends State<RecordEditorScreen> {
  late Future<Map<String, dynamic>> _future = _load();
  final Map<String, dynamic> _changed = {};
  final Map<String, String> _display = {};
  final Map<String, TextEditingController> _text = {};
  bool _saving = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().recordFields(widget.doctype, widget.name);

  @override
  void dispose() {
    for (final x in _text.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_changed.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveRecordFields(
        widget.doctype,
        widget.name,
        _changed,
      ),
      success: L('تم الحفظ', 'Saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  dynamic _value(Map<String, dynamic> f) =>
      _changed.containsKey(f.str('fieldname'))
      ? _changed[f.str('fieldname')]
      : f['value'];

  Future<void> _pickLink(Map<String, dynamic> f) async {
    final picked = await showAppSheet<Map<String, dynamic>>(
      context,
      child: _LinkSheet(
        doctype: widget.doctype,
        fieldname: f.str('fieldname'),
        label: f.str('label'),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _changed[f.str('fieldname')] = picked['value'];
      _display[f.str('fieldname')] = picked.str('label', picked.str('value'));
    });
  }

  Widget _field(Map<String, dynamic> f) {
    final c = context.c;
    final name = f.str('fieldname');
    final type = f.str('fieldtype');
    final editable = f.flag('editable');
    final value = _value(f);
    final label = '${f.str('label')}${f.integer('reqd') == 1 ? ' *' : ''}';
    Widget input;
    if (!editable) {
      input = AppCard(
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Num(
            (f.str('display').isNotEmpty ? f.str('display') : '${value ?? ''}')
                    .isEmpty
                ? '—'
                : (f.str('display').isNotEmpty ? f.str('display') : '$value'),
            style: TextStyle(fontSize: 13, color: c.muted),
          ),
        ),
      );
    } else if (type == 'Check') {
      return SwitchRow(
        title: f.str('label'),
        value: value == 1 || value == true,
        onChanged: (v) => setState(() => _changed[name] = v ? 1 : 0),
      );
    } else if (type == 'Select') {
      final opts = f.objs('options');
      input = DropdownButtonFormField<String>(
        initialValue: opts.any((o) => o.str('value') == '${value ?? ''}')
            ? '$value'
            : null,
        isExpanded: true,
        decoration: InputDecoration(
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: [
          for (final o in opts)
            DropdownMenuItem(
              value: o.str('value'),
              child: Text(o.str('label', o.str('value'))),
            ),
        ],
        onChanged: (v) => setState(() => _changed[name] = v),
      );
    } else if (type == 'Link') {
      final shown =
          _display[name] ??
          (f.str('display').isNotEmpty ? f.str('display') : '${value ?? ''}');
      input = AppCard(
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        onTap: () => _pickLink(f),
        child: Row(
          children: [
            Expanded(
              child: Text(
                shown.isEmpty ? '—' : shown,
                style: TextStyle(fontSize: 13, color: c.fg),
              ),
            ),
            Icon(Icons.search_rounded, size: 18, color: c.muted),
          ],
        ),
      );
    } else if (type == 'Date') {
      input = AppCard(
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        onTap: () async {
          final now = DateTime.now();
          final p = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse('${value ?? ''}') ?? now,
            firstDate: DateTime(1940),
            lastDate: DateTime(now.year + 5),
          );
          if (p != null) {
            setState(
              () => _changed[name] =
                  '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}',
            );
          }
        },
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Num(
                  '${value ?? ''}'.isEmpty ? '—' : '$value',
                  style: TextStyle(fontSize: 13, color: c.fg),
                ),
              ),
            ),
            Icon(Icons.event_rounded, size: 18, color: c.muted),
          ],
        ),
      );
    } else {
      final ctrl = _text.putIfAbsent(
        name,
        () => TextEditingController(
          text: value == null
              ? ''
              : (value is num
                    ? fmtNum(value).replaceAll('—', '')
                    : stripTags('$value')),
        ),
      );
      input = AppTextField(
        controller: ctrl,
        number: _numeric.contains(type),
        lines: _long.contains(type) ? 3 : 1,
        keyboard: type == 'Phone' ? TextInputType.phone : null,
        onChanged: (v) => _changed[name] = _numeric.contains(type)
            ? (num.tryParse(v.trim()) ?? 0)
            : v,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [FieldLabel(label), input],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.title,
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: Strings.of(context).errGeneric,
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final d = snap.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
            children: [
              for (final sec in d.objs('sections')) ...[
                if (sec.str('label').isNotEmpty) SectionLabel(sec.str('label')),
                for (final f in sec.objs('fields')) _field(f),
              ],
              for (final t in d.objs('tables'))
                if (t.objs('rows').isNotEmpty) ...[
                  SectionLabel(t.str('label')),
                  for (final r in t.objs('rows'))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: AppCard(
                        radius: 12,
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          [
                            for (final col in t.objs('columns'))
                              if ('${r[col.str('fieldname')] ?? ''}'.isNotEmpty)
                                '${col.str('label')}: ${r[col.str('fieldname')]}',
                          ].join(' · ').bidi,
                          style: TextStyle(fontSize: 12, color: c.fg),
                        ),
                      ),
                    ),
                ],
            ],
          );
        },
      ),
    );
  }
}

/// Plain text for a field the web edits as rich text.
String stripTags(String v) => v.replaceAll(RegExp(r'<[^>]+>'), '').trim();

class _LinkSheet extends StatefulWidget {
  const _LinkSheet({
    required this.doctype,
    required this.fieldname,
    required this.label,
  });

  final String doctype;
  final String fieldname;
  final String label;

  @override
  State<_LinkSheet> createState() => _LinkSheetState();
}

class _LinkSheetState extends State<_LinkSheet> {
  String _q = '';
  Timer? _debounce;
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() =>
      context.read<Api>().linkOptions(widget.doctype, widget.fieldname, _q);

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: widget.label),
          TextField(
            autofocus: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              hintText: L('ابحث…', 'Search…').of(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) {
                  setState(() {
                    _q = v.trim();
                    _future = _load();
                  });
                }
              });
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = snap.data ?? const [];
                return ListView(
                  children: [
                    ListTile(
                      title: Text(L('— بلا قيمة —', '— none —').of(context)),
                      onTap: () => Navigator.of(
                        context,
                      ).pop(<String, dynamic>{'value': null, 'label': ''}),
                    ),
                    for (final r in rows)
                      ListTile(
                        title: Text(r.str('label', r.str('value'))),
                        subtitle: r.str('label') != r.str('value')
                            ? Text(r.str('value'))
                            : null,
                        onTap: () => Navigator.of(context).pop(r),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
