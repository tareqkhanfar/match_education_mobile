import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/office_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import 'specialist_forms_screen.dart' show printFormHtml;

Tone _tone(String name) => name == 'warning' ? Tone.warm : toneFromName(name);

/// طلبات المتسع — الخطوة قبل طلب الالتحاق: يُكتب الطلب مسودة، ويُؤكَّد،
/// ويُطبع خطاب القبول، ثم يُرحَّل طلبَ التحاقٍ «مقدَّماً» (لا مقبولاً ولا
/// مرفوضاً). للإدارة والسكرتارية.
class AdmissionRequestsScreen extends StatefulWidget {
  const AdmissionRequestsScreen({super.key});

  @override
  State<AdmissionRequestsScreen> createState() =>
      _AdmissionRequestsScreenState();
}

class _AdmissionRequestsScreenState extends State<AdmissionRequestsScreen> {
  String? _status;
  String _search = '';
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() => context.read<Api>().admissionRequests(
    status: _status,
    search: _search.trim().isEmpty ? null : _search.trim(),
  );

  void _reload() => setState(() => _future = _load());

  Future<void> _edit([String? id]) async {
    final saved = await pushPage<bool>(
      context,
      AdmissionRequestFormScreen(id: id),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _actions(Map<String, dynamic> r) async {
    final api = context.read<Api>();
    final status = r.str('status');
    final action = await showAppSheet<String>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: r.str('name')),
          _Act(
            Icons.print_rounded,
            L('معاينة وطباعة الخطاب', 'Preview & print the letter'),
            'print',
          ),
          if (status == 'Draft')
            _Act(Icons.edit_rounded, L('تعديل', 'Edit'), 'edit'),
          if (status == 'Draft')
            _Act(
              Icons.verified_rounded,
              L('تأكيد الطلب', 'Confirm'),
              'confirm_request',
            ),
          if (status == 'Confirmed')
            _Act(
              Icons.forward_rounded,
              L('ترحيل إلى طلب التحاق', 'Move on to an application'),
              'to_application',
            ),
          if (status == 'Confirmed')
            _Act(
              Icons.undo_rounded,
              L('إعادة فتح', 'Reopen'),
              'reopen_request',
            ),
          if (status == 'Draft' || status == 'Confirmed')
            _Act(
              Icons.block_rounded,
              L('إلغاء الطلب', 'Cancel the request'),
              'cancel_request',
              danger: true,
            ),
          if (status == 'Draft' || status == 'Cancelled')
            _Act(
              Icons.delete_rounded,
              L('حذف', 'Delete'),
              'delete_request',
              danger: true,
            ),
        ],
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'print') {
      await printFormHtml(context, () => api.admissionLetter(r.str('id')));
      return;
    }
    if (action == 'edit') {
      await _edit(r.str('id'));
      return;
    }
    if (action == 'to_application' ||
        action.startsWith('cancel') ||
        action.startsWith('delete')) {
      final ok = await confirmAction(
        context,
        title: switch (action) {
          'to_application' => L(
            'ترحيل إلى طلب التحاق؟',
            'Move on to an application?',
          ),
          'cancel_request' => L('إلغاء الطلب؟', 'Cancel the request?'),
          _ => L('حذف الطلب نهائياً؟', 'Delete the request?'),
        }.of(context),
        body: action == 'to_application'
            ? L(
                'يُنشأ طلب التحاق «مقدَّم» — لا مقبول ولا مرفوض — بالبيانات المشتركة.',
                'An application is created, pending a decision, with the shared details.',
              ).of(context)
            : null,
        confirm: L('تأكيد', 'Confirm').of(context),
        danger: action != 'to_application',
      );
      if (!ok || !mounted) return;
    }
    final res = await runAction(
      context,
      () => api.admissionRequestAction(action, r.str('id')),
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
        final rows = snap.data?.objs('requests') ?? const [];
        final tabs = <(String?, L)>[
          (null, L('الكل', 'All')),
          ('Draft', L('مسودات', 'Drafts')),
          ('Confirmed', L('مؤكَّدة', 'Confirmed')),
          ('Transferred', L('مرحّلة', 'Moved on')),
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
                        'ابحث بالاسم أو الهوية أو ولي الأمر…',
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
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(L('طلب جديد', 'New').of(context)),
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
                icon: Icons.assignment_turned_in_rounded,
                title: L(
                  'لا توجد طلبات متسع',
                  'No admission requests',
                ).of(context),
                subtitle: L(
                  'اكتب طلب العائلة، أكّده واطبع خطاب القبول، ثم رحّله إلى طلب التحاق.',
                  'Write the request, confirm and print, then move it on.',
                ).of(context),
              )
            else
              for (final r in rows)
                AppCard(
                  radius: 15,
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
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: c.fg,
                              ),
                            ),
                          ),
                          Pill(
                            r.str('statusLabel'),
                            tone: _tone(r.str('statusTone')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          r.str('program'),
                          r.str('academicYear'),
                          if (r.str('idNumber').isNotEmpty)
                            '${L('هوية', 'ID').of(context)}: ${r.str('idNumber')}',
                          r.str('guardianName'),
                        ].where((x) => x.isNotEmpty).join(' · ').bidi,
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                      if (r.str('application').isNotEmpty)
                        Text(
                          '${L('طلب الالتحاق', 'Application').of(context)}: ${r.str('application')}'
                              .bidi,
                          style: TextStyle(fontSize: 11.5, color: c.primary),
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

/// طلب متسع جديد أو تعديل مسودة.
class AdmissionRequestFormScreen extends StatefulWidget {
  const AdmissionRequestFormScreen({super.key, this.id});

  final String? id;

  @override
  State<AdmissionRequestFormScreen> createState() =>
      _AdmissionRequestFormScreenState();
}

class _AdmissionRequestFormScreenState
    extends State<AdmissionRequestFormScreen> {
  static const _text = [
    ('firstName', 'الاسم الأول', 'First name'),
    ('middleName', 'اسم الأب', "Father's name"),
    ('grandfatherName', 'اسم الجد', "Grandfather's name"),
    ('lastName', 'اسم العائلة', 'Family name'),
    ('idNumber', 'رقم الهوية', 'ID number'),
    ('guardianName', 'ولي الأمر', 'Guardian'),
    ('guardianMobile', 'هاتف ولي الأمر', "Guardian's phone"),
    ('mobile', 'هاتف الطالب', "Pupil's phone"),
    ('email', 'البريد الإلكتروني', 'Email'),
    ('city', 'العنوان / المدينة', 'City'),
    ('previousSchool', 'المدرسة السابقة', 'Previous school'),
    ('principal', 'اسم مدير المدرسة (للخطاب)', 'Principal (for the letter)'),
    ('notes', 'ملاحظات', 'Notes'),
  ];

  late final Future<(Map<String, dynamic>, Map<String, dynamic>)> _future =
      _load();
  final Map<String, TextEditingController> _ctrl = {
    for (final f in _text) f.$1: TextEditingController(),
  };
  String? _program;
  String? _year;
  String? _gender;
  String? _birth;
  String? _letter;
  Set<String> _documents = {};
  bool _saving = false;

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final api = context.read<Api>();
    final options = await api.admissionRequestOptions();
    final detail = widget.id == null
        ? const <String, dynamic>{}
        : await api.admissionRequest(widget.id!);
    for (final f in _text) {
      _ctrl[f.$1]!.text = detail.str(f.$1);
    }
    _program = detail.strOr('program');
    _year =
        detail.strOr('academicYear') ?? options.strOr('defaultAcademicYear');
    _gender = detail.strOr('gender');
    _birth = detail.strOr('birthDate');
    _letter = detail.strOr('letterDate');
    _documents = widget.id == null
        ? options.strs('documents').toSet()
        : detail.strs('documents').toSet();
    return (options, detail);
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _date(String? current) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(current ?? '') ?? now,
      firstDate: DateTime(now.year - 25),
      lastDate: DateTime(now.year + 2),
    );
    return d == null ? null : isoDate(d);
  }

  Future<void> _save(List<String> allDocuments) async {
    if (_ctrl['firstName']!.text.trim().isEmpty) {
      showAppToast(
        context,
        L('الاسم الأول مطلوب', 'The first name is required').of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveAdmissionRequest({
        if (widget.id != null) 'id': widget.id,
        for (final f in _text) f.$1: _ctrl[f.$1]!.text.trim(),
        'program': _program ?? '',
        'academicYear': _year ?? '',
        'gender': _gender ?? '',
        'birthDate': _birth ?? '',
        'letterDate': _letter ?? '',
        'documents': [
          for (final d in allDocuments)
            if (_documents.contains(d)) d,
        ],
      }),
      success: L('تم حفظ الطلب', 'Saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Map<String, dynamic>, Map<String, dynamic>)>(
      future: _future,
      builder: (context, snap) {
        final options = snap.data?.$1 ?? const <String, dynamic>{};
        final docs = options.strs('documents');
        Widget chips(
          List<String> values,
          String? current,
          ValueChanged<String> pick,
        ) => Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final v in values)
              ChoiceChip(
                label: Text(v),
                selected: current == v,
                onSelected: (_) => setState(() => pick(v)),
              ),
          ],
        );
        return TeacherPage(
          title: widget.id == null
              ? L('طلب متسع جديد', 'New admission request').of(context)
              : L('تعديل طلب المتسع', 'Edit the request').of(context),
          bottom: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
            child: PrimaryButton(
              label: L('حفظ كمسودة', 'Save as draft').of(context),
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: snap.hasData && !_saving ? () => _save(docs) : null,
            ),
          ),
          body: !snap.hasData
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: Skeleton(height: 300, radius: 18),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    for (final f in _text.take(5)) ...[
                      FieldLabel(
                        L(f.$2, f.$3).of(context),
                        required: f.$1 == 'firstName',
                      ),
                      AppTextField(controller: _ctrl[f.$1]),
                    ],
                    FieldLabel(L('الجنس', 'Gender').of(context)),
                    chips(options.strs('genders'), _gender, (v) => _gender = v),
                    FieldLabel(L('تاريخ الميلاد', 'Date of birth').of(context)),
                    PickerBox(
                      icon: Icons.cake_rounded,
                      text: _birth ?? L('اختر', 'Pick').of(context),
                      placeholder: _birth == null,
                      onTap: () async {
                        final v = await _date(_birth);
                        if (v != null) setState(() => _birth = v);
                      },
                    ),
                    FieldLabel(L('الصف', 'Grade').of(context)),
                    chips(
                      options.strs('programs'),
                      _program,
                      (v) => _program = v,
                    ),
                    FieldLabel(L('العام الدراسي', 'Academic year').of(context)),
                    chips(
                      options.strs('academicYears'),
                      _year,
                      (v) => _year = v,
                    ),
                    for (final f in _text.skip(5)) ...[
                      FieldLabel(L(f.$2, f.$3).of(context)),
                      AppTextField(
                        controller: _ctrl[f.$1],
                        lines: f.$1 == 'notes' ? 3 : 1,
                      ),
                    ],
                    FieldLabel(L('تاريخ الخطاب', 'Letter date').of(context)),
                    PickerBox(
                      icon: Icons.event_rounded,
                      text: _letter ?? L('اليوم', 'Today').of(context),
                      placeholder: _letter == null,
                      onTap: () async {
                        final v = await _date(_letter);
                        if (v != null) setState(() => _letter = v);
                      },
                    ),
                    FieldLabel(
                      L(
                        'الوثائق المطلوبة من الأهل',
                        'Documents to bring',
                      ).of(context),
                    ),
                    for (final d in docs)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: _documents.contains(d),
                        onChanged: (on) => setState(
                          () => on == true
                              ? _documents.add(d)
                              : _documents.remove(d),
                        ),
                        title: Text(d, style: const TextStyle(fontSize: 12.5)),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
