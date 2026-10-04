import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/office_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import '../../widgets/student_picker.dart';
import '../../widgets/teacher_kit.dart';
import 'specialist_forms_screen.dart' show printFormHtml;

Tone _tone(String name) => name == 'warning' ? Tone.warm : toneFromName(name);

/// الطلاب المنقولون إلى مدرسة أخرى: الطلب، وشهادة الانتقال معبّأة من سجل
/// الطالب، والتنفيذ بآثاره المختارة (إنهاء القيد، تعطيل الحسابات…) والتراجع
/// عنها. للإدارة والسكرتارية.
class TransfersScreen extends StatefulWidget {
  const TransfersScreen({super.key});

  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  String? _status;
  String _search = '';
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() => context.read<Api>().transfers(
    status: _status,
    search: _search.trim().isEmpty ? null : _search.trim(),
  );

  void _reload() => setState(() => _future = _load());

  Future<void> _open({String? id, PickedStudent? student}) async {
    final saved = await pushPage<bool>(
      context,
      TransferFormScreen(id: id, student: student),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _new() async {
    final picked = await pickStudent(
      context,
      title: L('الطالب المنقول', 'The pupil leaving').of(context),
    );
    if (picked == null || !mounted) return;
    await _open(student: picked);
  }

  Future<void> _actions(Map<String, dynamic> t) async {
    final api = context.read<Api>();
    final status = t.str('status');
    final action = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: t.str('studentName')),
          _Act(
            Icons.print_rounded,
            L(
              'معاينة وطباعة شهادة الانتقال',
              'Preview & print the certificate',
            ),
            'print',
          ),
          if (status == 'Draft')
            _Act(Icons.edit_rounded, L('تعديل', 'Edit'), 'edit'),
          if (status == 'Draft')
            _Act(
              Icons.task_alt_rounded,
              L('تنفيذ النقل', 'Carry it out'),
              'complete_transfer',
            ),
          if (status == 'Completed')
            _Act(
              Icons.undo_rounded,
              L('إلغاء النقل والتراجع عن آثاره', 'Cancel and undo'),
              'cancel_transfer',
              danger: true,
            ),
          if (status == 'Draft' || status == 'Cancelled')
            _Act(
              Icons.delete_rounded,
              L('حذف', 'Delete'),
              'delete_transfer',
              danger: true,
            ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'print') {
      await printFormHtml(context, () => api.transferCertificate(t.str('id')));
      return;
    }
    if (action == 'edit') {
      await _open(id: t.str('id'));
      return;
    }
    final ok = await confirmAction(
      context,
      title: switch (action) {
        'complete_transfer' => L(
          'تنفيذ نقل الطالب؟',
          'Carry out the transfer?',
        ),
        'cancel_transfer' => L('إلغاء النقل والتراجع؟', 'Cancel and undo?'),
        _ => L('حذف الطلب؟', 'Delete the request?'),
      }.of(context),
      body: switch (action) {
        'complete_transfer' => L(
          'تُطبَّق الآثار المختارة في الطلب (إنهاء القيد، تعطيل الحسابات…)، ويُسجَّل كل تغيير ليمكن التراجع عنه.',
          'The chosen effects are applied and logged so they can be undone.',
        ),
        'cancel_transfer' => L(
          'يُعاد كل ما غيّره التنفيذ كما كان.',
          'Everything the transfer changed is put back.',
        ),
        _ => L('لا يمكن التراجع عن الحذف.', 'This cannot be undone.'),
      }.of(context),
      confirm: L('تأكيد', 'Confirm').of(context),
      danger: action != 'complete_transfer',
    );
    if (!ok || !mounted) return;
    final res = await runAction(
      context,
      () => api.transferAction(action, t.str('id')),
      success: L('تم', 'Done').of(context),
    );
    if (res != null && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        final counts = snap.data?.obj('counts') ?? const <String, dynamic>{};
        final rows = snap.data?.objs('transfers') ?? const [];
        final tabs = <(String?, L)>[
          (null, L('الكل', 'All')),
          ('Draft', L('مسودات', 'Drafts')),
          ('Completed', L('منفَّذة', 'Done')),
          ('Cancelled', L('ملغاة', 'Cancelled')),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      hintText: L(
                        'ابحث بالاسم أو المدرسة…',
                        'Search…',
                      ).of(context),
                    ),
                    onSubmitted: (v) {
                      _search = v;
                      _reload();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _new,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(L('طلب نقل', 'New').of(context)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (key, label) in tabs)
                  ChoiceChip(
                    label: Text(
                      key == null
                          ? label.of(context)
                          : '${label.of(context)} (${counts.integer(key)})',
                    ),
                    selected: _status == key,
                    onSelected: (_) {
                      _status = key;
                      _reload();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (snap.connectionState == ConnectionState.waiting)
              const Skeleton(height: 200, radius: 18)
            else if (snap.hasError)
              ErrorView(
                error: snap.error,
                title: L('تعذّر التحميل', 'Could not load').of(context),
                onRetry: _reload,
              )
            else if (rows.isEmpty)
              EmptyState(
                icon: Icons.logout_rounded,
                title: L('لا توجد طلبات نقل', 'No transfers').of(context),
              )
            else
              for (final t in rows)
                AppCard(
                  radius: 15,
                  padding: const EdgeInsets.all(13),
                  onTap: () => _actions(t),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t.str('studentName'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ),
                          Pill(
                            t.str('statusLabel'),
                            tone: _tone(t.str('statusTone')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          '${L('إلى', 'To').of(context)}: ${t.str('toSchool')}',
                          t.str('transferDate'),
                        ].where((x) => x.isNotEmpty).join(' · ').bidi,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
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

class _Act extends StatelessWidget {
  const _Act(this.icon, this.label, this.value, {this.danger = false});

  final IconData icon;
  final L label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: danger ? c.danger : c.primary),
      title: Text(
        label.of(context),
        style: TextStyle(
          color: danger ? c.danger : c.fg,
          fontWeight: FontWeight.w700,
        ),
      ),
      onTap: () => Navigator.of(context).pop(value),
    );
  }
}

/// طلب نقل جديد (للطالب المختار) أو تعديل مسودة: المدرسة الجديدة والتاريخ
/// والسبب، والآثار عند التنفيذ، وحقول شهادة الانتقال معبّأة من سجل الطالب.
class TransferFormScreen extends StatefulWidget {
  const TransferFormScreen({super.key, this.id, this.student});

  final String? id;
  final PickedStudent? student;

  @override
  State<TransferFormScreen> createState() => _TransferFormScreenState();
}

class _TransferFormScreenState extends State<TransferFormScreen> {
  late final Future<(Map<String, dynamic>, Map<String, dynamic>)> _future =
      _load();
  final _toSchool = TextEditingController();
  final _reason = TextEditingController();
  final Map<String, TextEditingController> _cert = {};
  final Map<String, bool> _effects = {};
  String? _date;
  String? _studentId;
  String _studentName = '';
  bool _saving = false;

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final api = context.read<Api>();
    final options = await api.transferOptions();
    final detail = widget.id != null
        ? await api.transfer(widget.id!)
        : await api.transferPrefill(widget.student!.id);
    _studentId = detail.strOr('student') ?? widget.student?.id;
    _studentName = detail.str('studentName', widget.student?.name ?? '');
    _toSchool.text = detail.str('toSchool');
    _reason.text = detail.str('reason');
    _date = detail.strOr('transferDate');
    final cert = detail.obj('certificate');
    for (final f in options.objs('fields')) {
      _cert[f.str('fieldname')] = TextEditingController(
        text: cert.str(f.str('fieldname'), f.str('default')),
      );
    }
    final saved = detail.obj('effects');
    for (final e in options.objs('effects')) {
      _effects[e.str('key')] = saved.containsKey(e.str('key'))
          ? saved.flag(e.str('key'))
          : e.flag('default');
    }
    return (options, detail);
  }

  @override
  void dispose() {
    _toSchool.dispose();
    _reason.dispose();
    for (final c in _cert.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_toSchool.text.trim().isEmpty) {
      showAppToast(
        context,
        L(
          'اسم المدرسة المنقول إليها مطلوب',
          'The new school is required',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveTransfer({
        if (widget.id != null) 'id': widget.id,
        if (widget.id == null) 'student': _studentId,
        'toSchool': _toSchool.text.trim(),
        'transferDate': _date ?? '',
        'reason': _reason.text.trim(),
        'certificate': {for (final e in _cert.entries) e.key: e.value.text},
        'effects': {for (final e in _effects.entries) e.key: e.value ? 1 : 0},
      }),
      success: L('تم حفظ الطلب', 'Saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<(Map<String, dynamic>, Map<String, dynamic>)>(
      future: _future,
      builder: (context, snap) {
        final options = snap.data?.$1 ?? const <String, dynamic>{};
        final detail = snap.data?.$2 ?? const <String, dynamic>{};
        return TeacherPage(
          title: widget.id == null
              ? L('طلب نقل جديد', 'New transfer').of(context)
              : L('تعديل طلب النقل', 'Edit transfer').of(context),
          bottom: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: PrimaryButton(
              label: L('حفظ كمسودة', 'Save as draft').of(context),
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: snap.hasData && !_saving ? _save : null,
            ),
          ),
          body: snap.hasError
              ? ErrorView(
                  error: snap.error,
                  title: L('تعذّر فتح الطلب', 'Could not open').of(context),
                )
              : !snap.hasData
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: Skeleton(height: 300, radius: 18),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    Text(
                      _studentName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    for (final w in detail.objs('warnings'))
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Pill(
                          w.str('text', w.str('message')),
                          tone: Tone.warm,
                        ),
                      ),
                    FieldLabel(
                      L('المدرسة المنقول إليها', 'New school').of(context),
                      required: true,
                    ),
                    AppTextField(controller: _toSchool),
                    FieldLabel(L('تاريخ النقل', 'Transfer date').of(context)),
                    PickerBox(
                      icon: Icons.event_rounded,
                      text: _date ?? L('اليوم', 'Today').of(context),
                      placeholder: _date == null,
                      onTap: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                          context: context,
                          initialDate: DateTime.tryParse(_date ?? '') ?? now,
                          firstDate: DateTime(now.year - 2),
                          lastDate: DateTime(now.year + 1),
                        );
                        if (d != null) setState(() => _date = isoDate(d));
                      },
                    ),
                    FieldLabel(L('السبب', 'Reason').of(context)),
                    AppTextField(controller: _reason, lines: 2),
                    SectionLabel(
                      L('عند التنفيذ', 'When carried out').of(context),
                    ),
                    for (final e in options.objs('effects'))
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _effects[e.str('key')] ?? false,
                        onChanged: (v) =>
                            setState(() => _effects[e.str('key')] = v),
                        title: Text(
                          e.str('label'),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                        subtitle: Text(
                          e.str('hint'),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ),
                    SectionLabel(
                      L('شهادة الانتقال', 'Transfer certificate').of(context),
                    ),
                    for (final f in options.objs('fields'))
                      if (f.str('fieldname') != 'to_school') ...[
                        FieldLabel(f.str('label')),
                        if (f.strs('options').isNotEmpty)
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final o in f.strs('options'))
                                ChoiceChip(
                                  label: Text(o),
                                  selected:
                                      _cert[f.str('fieldname')]!.text == o,
                                  onSelected: (_) => setState(
                                    () => _cert[f.str('fieldname')]!.text = o,
                                  ),
                                ),
                            ],
                          )
                        else
                          AppTextField(
                            controller: _cert[f.str('fieldname')],
                            lines:
                                f.str('fieldtype') == 'Small Text' ||
                                    f.str('fieldtype') == 'Long Text'
                                ? 3
                                : 1,
                            hint: f.str('description').isEmpty
                                ? null
                                : f.str('description'),
                          ),
                      ],
                  ],
                ),
        );
      },
    );
  }
}
