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

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// An application to join the school, new or edited. The server rewrites the
/// guardians and siblings on every save, so the ones on file are always sent
/// back with it.
class ApplicantFormScreen extends StatefulWidget {
  const ApplicantFormScreen({super.key, this.detail});

  /// `admissions.get_applicant`, when editing.
  final Map<String, dynamic>? detail;

  @override
  State<ApplicantFormScreen> createState() => _ApplicantFormScreenState();
}

class _ApplicantFormScreenState extends State<ApplicantFormScreen> {
  static const _text = [
    'idNumber',
    'firstName',
    'middleName',
    'grandfatherName',
    'lastName',
    'mobile',
    'email',
    'addressLine1',
    'city',
  ];
  late final Map<String, TextEditingController> _c = {
    for (final f in _text)
      f: TextEditingController(text: widget.detail?.str(f) ?? ''),
  };
  late String _birth = widget.detail?.str('birthDate') ?? '';
  late String? _gender = widget.detail?['gender'] as String?;
  late String? _program = widget.detail?['program'] as String?;
  late String? _term = widget.detail?['academicTerm'] as String?;
  late String? _blood = widget.detail?['bloodGroup'] as String?;
  late final List<Map<String, dynamic>> _guardians = [
    for (final g
        in widget.detail?.objs('guardians') ?? const <Map<String, dynamic>>[])
      {'guardian': g['guardian'], 'name': g['name'], 'relation': g['relation']},
  ];
  late Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .applicantFormOptions();
  bool _saving = false;

  @override
  void dispose() {
    for (final x in _c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_c['idNumber']!.text.trim().isEmpty ||
        _c['firstName']!.text.trim().isEmpty) {
      showAppToast(
        context,
        L(
          'رقم الهوية والاسم الأول مطلوبان',
          'ID number and first name are required',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveApplicant({
        if (widget.detail != null) 'id': widget.detail!.str('id'),
        for (final f in _text) f: _c[f]!.text.trim(),
        'birthDate': _birth.isEmpty ? null : _birth,
        'gender': _gender,
        'program': _program,
        'academicTerm': _term,
        'bloodGroup': _blood,
        'guardians': [
          for (final g in _guardians)
            {'guardian': g['guardian'], 'relation': g['relation']},
        ],
        // Kept as they are: this form does not edit siblings.
        'siblings': widget.detail?['siblings'] ?? const [],
      }),
      success: L('تم حفظ الطلب', 'Application saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  Future<void> _addGuardian(Map<String, dynamic> opts) async {
    final picked = await showAppSheet<Map<String, dynamic>>(
      context,
      child: _GuardianPick(
        guardians: opts.objs('guardians'),
        relations: opts.objs('relations'),
      ),
    );
    if (picked != null) setState(() => _guardians.add(picked));
  }

  Widget _f(String key, L label, {TextInputType? kb}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FieldLabel(label.of(context)),
      AppTextField(controller: _c[key], keyboard: kb),
    ],
  );

  Widget _chips(
    List<String> values,
    String? current,
    void Function(String?) on, {
    List<String>? labels,
    bool ltr = false,
  }) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (var i = 0; i < values.length; i++)
        ChoiceChip(
          // Arabic labels run right to left (dates inside stay in order);
          // «A+» and the like are kept left to right.
          label: ltr
              ? Num(labels?[i] ?? values[i])
              : Text((labels?[i] ?? values[i]).bidi),
          selected: current == values[i],
          onSelected: (on_) => setState(() => on(on_ ? values[i] : null)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.detail == null
          ? L('طلب التحاق جديد', 'New application').of(context)
          : L('تعديل الطلب', 'Edit application').of(context),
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
        future: _options,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: Strings.of(context).errGeneric,
              onRetry: () => setState(() {
                _options = context.read<Api>().applicantFormOptions();
              }),
            );
          }
          final o = snap.data!;
          final genders = o.strs('genders');
          final terms = o.objs('academicTerms');
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
            children: [
              _f(
                'idNumber',
                L('رقم الهوية *', 'ID number *'),
                kb: TextInputType.number,
              ),
              _f('firstName', L('الاسم الأول *', 'First name *')),
              _f('middleName', L('اسم الأب', "Father's name")),
              _f('grandfatherName', L('اسم الجد', "Grandfather's name")),
              _f('lastName', L('اسم العائلة', 'Family name')),
              FieldLabel(L('تاريخ الميلاد', 'Date of birth').of(context)),
              OutlinedButton.icon(
                onPressed: () async {
                  final now = DateTime.now();
                  final p = await showDatePicker(
                    context: context,
                    initialDate:
                        DateTime.tryParse(_birth) ?? DateTime(now.year - 6),
                    firstDate: DateTime(now.year - 25),
                    lastDate: now,
                  );
                  if (p != null) setState(() => _birth = _iso(p));
                },
                icon: const Icon(Icons.event_rounded),
                label: Num(
                  _birth.isEmpty ? L('اختر', 'Pick').of(context) : _birth,
                ),
              ),
              if (genders.isNotEmpty) ...[
                FieldLabel(L('الجنس', 'Gender').of(context)),
                _chips(
                  genders,
                  _gender,
                  (v) => _gender = v,
                  labels: [
                    for (final g in genders)
                      g == 'Male'
                          ? L('ذكر', 'Male').of(context)
                          : (g == 'Female'
                                ? L('أنثى', 'Female').of(context)
                                : g),
                  ],
                ),
              ],
              FieldLabel(L('الصف المطلوب', 'Grade applied for').of(context)),
              _chips(o.strs('programs'), _program, (v) => _program = v),
              if (terms.isNotEmpty) ...[
                FieldLabel(L('الفصل', 'Term').of(context)),
                _chips(
                  [for (final t in terms) t.str('name')],
                  _term,
                  (v) => _term = v,
                ),
              ],
              _f('mobile', L('الهاتف', 'Mobile'), kb: TextInputType.phone),
              _f(
                'email',
                L('البريد الإلكتروني', 'Email'),
                kb: TextInputType.emailAddress,
              ),
              FieldLabel(L('فصيلة الدم', 'Blood group').of(context)),
              _chips(
                o.strs('bloodGroups'),
                _blood,
                (v) => _blood = v,
                ltr: true,
              ),
              _f('addressLine1', L('العنوان', 'Address')),
              _f('city', L('المدينة', 'City')),
              SectionLabel(
                L('أولياء الأمور', 'Guardians').of(context),
                trailing: TextButton.icon(
                  onPressed: () => _addGuardian(o),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(L('إضافة', 'Add').of(context)),
                ),
              ),
              for (final g in _guardians)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AppCard(
                    radius: 12,
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${g['name'] ?? g['guardian']}'
                            '${(g['relationLabel'] ?? g['relation']) == null ? '' : ' · ${g['relationLabel'] ?? g['relation']}'}',
                            style: TextStyle(fontSize: 13, color: c.fg),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: c.muted,
                          ),
                          onPressed: () => setState(() => _guardians.remove(g)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _GuardianPick extends StatefulWidget {
  const _GuardianPick({required this.guardians, required this.relations});

  final List<Map<String, dynamic>> guardians;
  final List<Map<String, dynamic>> relations;

  @override
  State<_GuardianPick> createState() => _GuardianPickState();
}

class _GuardianPickState extends State<_GuardianPick> {
  String _q = '';
  Map<String, dynamic>? _picked;
  String? _relation;

  @override
  Widget build(BuildContext context) {
    final shown = widget.guardians
        .where((g) => _q.isEmpty || g.str('guardian_name').contains(_q))
        .take(30)
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: L('ولي أمر مسجّل', 'A registered guardian').of(context),
          ),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              hintText: L('ابحث بالاسم…', 'Search by name…').of(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (v) => setState(() => _q = v.trim()),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final g in shown)
                  ListTile(
                    onTap: () => setState(() => _picked = g),
                    title: Text(g.str('guardian_name')),
                    trailing: _picked?.str('name') == g.str('name')
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: context.c.primary,
                          )
                        : null,
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in widget.relations)
                ChoiceChip(
                  label: Text(r.str('label', r.str('value'))),
                  selected: _relation == r.str('value'),
                  onSelected: (_) => setState(() => _relation = r.str('value')),
                ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _picked == null
                ? null
                : () => Navigator.of(context).pop(<String, dynamic>{
                    'guardian': _picked!.str('name'),
                    'name': _picked!.str('guardian_name'),
                    'relation': _relation,
                    'relationLabel': widget.relations
                        .where((r) => r.str('value') == _relation)
                        .firstOrNull
                        ?.str('label'),
                  }),
            child: Text(L('إضافة', 'Add').of(context)),
          ),
        ],
      ),
    );
  }
}
