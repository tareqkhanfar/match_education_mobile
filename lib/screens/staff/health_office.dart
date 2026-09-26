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

const _visitTypes = {
  'Illness': L('مرض', 'Illness'),
  'Injury': L('إصابة', 'Injury'),
  'Medication': L('دواء', 'Medication'),
  'Checkup': L('فحص', 'Check-up'),
  'Other': L('أخرى', 'Other'),
};
const _outcomes = {
  'Returned to Class': L('عاد للصف', 'Back to class'),
  'Sent Home': L('أُرسل للمنزل', 'Sent home'),
  'Referred to Hospital': L('حُوّل للمستشفى', 'Referred to hospital'),
  'Rest in Clinic': L('استراحة في العيادة', 'Rest in the clinic'),
};
// The visit list sends the outcome in Arabic only; read it back to its code.
const _outcomeFromAr = {
  'عاد للصف': 'Returned to Class',
  'أُرسل للمنزل': 'Sent Home',
  'حُوّل للمستشفى': 'Referred to Hospital',
  'استراحة في العيادة': 'Rest in Clinic',
};
const _bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A pupil's health file for the office: the record itself and the clinic
/// visits, all editable here.
class HealthFileScreen extends StatefulWidget {
  const HealthFileScreen({
    super.key,
    required this.student,
    required this.name,
  });

  final String student;
  final String name;

  @override
  State<HealthFileScreen> createState() => _HealthFileScreenState();
}

class _HealthFileScreenState extends State<HealthFileScreen> {
  static const _text = [
    'height_cm',
    'weight_kg',
    'allergies',
    'chronic_conditions',
    'medications',
    'special_needs',
    'immunisations',
    'last_checkup',
    'emergency_contact_name',
    'emergency_contact_phone',
    'physician_name',
    'physician_phone',
    'notes',
  ];
  final Map<String, TextEditingController> _c = {
    for (final f in _text) f: TextEditingController(),
  };
  String _blood = '';
  List<Map<String, dynamic>> _visits = const [];
  late Future<void> _ready = _load();
  bool _saving = false;

  Future<void> _load() async {
    final d = await context.read<Api>().healthRecord(widget.student);
    final r = d['record'] is Map ? d.obj('record') : <String, dynamic>{};
    for (final f in _text) {
      final v = r[f];
      _c[f]!.text = v == null || v == 0 || v == 0.0
          ? ''
          : (v is num ? fmtNum(v) : '$v');
    }
    _blood = r.str('blood_group');
    _visits = d.objs('visits');
  }

  void _reload() => setState(() {
    _ready = _load();
  });

  @override
  void dispose() {
    for (final x in _c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await runAction(
      context,
      () => context.read<Api>().saveHealthRecord({
        'student': widget.student,
        'blood_group': _blood,
        for (final f in _text)
          f: f == 'height_cm' || f == 'weight_kg'
              ? (double.tryParse(_c[f]!.text.trim()) ?? 0)
              : (f == 'last_checkup' && _c[f]!.text.trim().isEmpty
                    ? null
                    : _c[f]!.text.trim()),
      }),
    );
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _visit([Map<String, dynamic>? v]) async {
    final res = await showAppSheet<Map<String, dynamic>>(
      context,
      child: _VisitSheet(visit: v),
    );
    if (res == null || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(
      context,
      () => res['delete'] == true
          ? api.deleteHealthVisit(v!.str('id'))
          : api.saveHealthVisit({
              if (v != null) 'id': v.str('id'),
              'student': widget.student,
              ...res,
            }),
    );
    if (done != null && mounted) _reload();
  }

  Widget _field(
    String key,
    L label, {
    bool number = false,
    int lines = 1,
    String? hint,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FieldLabel(label.of(context)),
      AppTextField(
        controller: _c[key],
        number: number,
        lines: lines,
        hint: hint,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.name,
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ الملف الصحي', 'Save health file').of(context),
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
              onRetry: _reload,
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
            children: [
              FieldLabel(L('فصيلة الدم', 'Blood group').of(context)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final b in _bloodGroups)
                    ChoiceChip(
                      // «A+» stays left to right inside an Arabic line.
                      label: Num(b),
                      selected: _blood == b,
                      onSelected: (on) => setState(() => _blood = on ? b : ''),
                    ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'height_cm',
                      L('الطول (سم)', 'Height (cm)'),
                      number: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      'weight_kg',
                      L('الوزن (كغ)', 'Weight (kg)'),
                      number: true,
                    ),
                  ),
                ],
              ),
              _field('allergies', L('الحساسية', 'Allergies'), lines: 2),
              _field(
                'chronic_conditions',
                L('أمراض مزمنة', 'Chronic conditions'),
                lines: 2,
              ),
              _field('medications', L('الأدوية', 'Medications'), lines: 2),
              _field(
                'special_needs',
                L('احتياجات خاصة', 'Special needs'),
                lines: 2,
              ),
              _field(
                'immunisations',
                L('التطعيمات', 'Immunisations'),
                lines: 2,
              ),
              _field(
                'last_checkup',
                L('آخر فحص', 'Last check-up'),
                hint: 'YYYY-MM-DD',
              ),
              _field(
                'emergency_contact_name',
                L('جهة الطوارئ', 'Emergency contact'),
              ),
              _field(
                'emergency_contact_phone',
                L('هاتف الطوارئ', 'Emergency phone'),
              ),
              _field('physician_name', L('الطبيب', 'Physician')),
              _field('physician_phone', L('هاتف الطبيب', "Physician's phone")),
              _field('notes', L('ملاحظات', 'Notes'), lines: 3),
              SectionLabel(
                '${L('زيارات العيادة', 'Clinic visits').of(context)} (${_visits.length})',
                trailing: TextButton.icon(
                  onPressed: () => _visit(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(L('زيارة', 'Visit').of(context)),
                ),
              ),
              for (final v in _visits)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    radius: 14,
                    padding: const EdgeInsets.all(12),
                    onTap: () => _visit(v),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                v.str('type'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            Num(
                              v.str('date'),
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          ],
                        ),
                        if (v.str('complaint').isNotEmpty)
                          Text(
                            v.str('complaint'),
                            style: TextStyle(fontSize: 12, color: c.fg),
                          ),
                        if (v.str('outcome').isNotEmpty)
                          Text(
                            v.str('outcome'),
                            style: TextStyle(fontSize: 11.5, color: c.muted),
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

class _VisitSheet extends StatefulWidget {
  const _VisitSheet({this.visit});

  final Map<String, dynamic>? visit;

  @override
  State<_VisitSheet> createState() => _VisitSheetState();
}

class _VisitSheetState extends State<_VisitSheet> {
  late DateTime _date =
      DateTime.tryParse(widget.visit?.str('date') ?? '') ?? DateTime.now();
  late String _type = widget.visit?.str('type_raw', 'Illness') ?? 'Illness';
  late String _outcome =
      _outcomeFromAr[widget.visit?.str('outcome') ?? ''] ?? 'Returned to Class';
  late bool _notified = widget.visit?.flag('parent_notified') ?? false;
  late final _complaint = TextEditingController(
    text: widget.visit?.str('complaint') ?? '',
  );
  late final _treatment = TextEditingController(
    text: widget.visit?.str('treatment') ?? '',
  );

  @override
  void dispose() {
    _complaint.dispose();
    _treatment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: widget.visit == null
                ? L('زيارة عيادة', 'Clinic visit').of(context)
                : L('تعديل الزيارة', 'Edit visit').of(context),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final p = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(_date.year - 2),
                lastDate: DateTime.now().add(const Duration(days: 1)),
              );
              if (p != null) setState(() => _date = p);
            },
            icon: const Icon(Icons.event_rounded),
            label: Num(_iso(_date)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in _visitTypes.entries)
                ChoiceChip(
                  label: Text(e.value.of(context)),
                  selected: _type == e.key,
                  onSelected: (_) => setState(() => _type = e.key),
                ),
            ],
          ),
          FieldLabel(L('الشكوى', 'Complaint').of(context)),
          AppTextField(controller: _complaint, lines: 2),
          FieldLabel(L('الإجراء / العلاج', 'Treatment').of(context)),
          AppTextField(controller: _treatment, lines: 2),
          FieldLabel(L('النتيجة', 'Outcome').of(context)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in _outcomes.entries)
                ChoiceChip(
                  label: Text(e.value.of(context)),
                  selected: _outcome == e.key,
                  onSelected: (_) => setState(() => _outcome = e.key),
                ),
            ],
          ),
          SwitchRow(
            title: L('أُبلغ ولي الأمر', 'Parent informed').of(context),
            value: _notified,
            onChanged: (v) => setState(() => _notified = v),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.of(context).pop({
              'visit_date': _iso(_date),
              'visit_type': _type,
              'complaint': _complaint.text.trim(),
              'treatment': _treatment.text.trim(),
              'outcome': _outcome,
              'parent_notified': _notified ? 1 : 0,
            }),
            child: Text(L('حفظ', 'Save').of(context)),
          ),
          if (widget.visit != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: context.c.danger),
              onPressed: () async {
                final ok = await confirmAction(
                  context,
                  title: L('حذف الزيارة؟', 'Delete the visit?').of(context),
                  confirm: L('حذف', 'Delete').of(context),
                  danger: true,
                );
                if (ok && context.mounted) {
                  Navigator.of(context).pop({'delete': true});
                }
              },
              child: Text(L('حذف الزيارة', 'Delete visit').of(context)),
            ),
        ],
      ),
    );
  }
}
