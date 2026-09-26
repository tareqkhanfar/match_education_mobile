import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/accounts_api.dart';
import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/student_picker.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// A pupil enrolled in a grade for a year (and term). Confirming it at once
/// enrols them in the grade's required subjects; a draft waits for review.
class EnrollmentFormScreen extends StatefulWidget {
  const EnrollmentFormScreen({super.key});

  @override
  State<EnrollmentFormScreen> createState() => _EnrollmentFormScreenState();
}

class _EnrollmentFormScreenState extends State<EnrollmentFormScreen> {
  PickedStudent? _student;
  String? _program;
  String? _year;
  String? _term;
  String? _batch;
  bool _submit = true;
  bool _saving = false;
  Map<String, dynamic> _opts = const {};
  late Future<void> _ready = _load();

  Future<void> _load() async {
    _opts = await context.read<Api>().enrollmentFormOptions(program: _program);
    _year ??= _opts['defaultAcademicYear'] as String?;
  }

  Future<void> _save() async {
    if (_student == null || _program == null) {
      showAppToast(
        context,
        L('اختر الطالب والصف', 'Choose the pupil and the grade').of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveEnrollment({
        'student': _student!.id,
        'program': _program,
        'academicYear': _year,
        'academicTerm': _term,
        'batch': _batch,
        'submit': _submit ? 1 : 0,
      }),
      success: L('تم التسجيل', 'Enrolled').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  Widget _chips(
    List<String> values,
    String? current,
    void Function(String?) on,
  ) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final v in values)
        ChoiceChip(
          label: Text(v.bidi),
          selected: current == v,
          onSelected: (sel) => setState(() => on(sel ? v : null)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: L('تسجيل جديد', 'New enrolment').of(context),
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
          if (snap.connectionState == ConnectionState.waiting &&
              _opts.isEmpty) {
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
          final terms = [
            for (final t in _opts.objs('academicTerms'))
              if (_year == null || t.str('academic_year') == _year)
                t.str('name'),
          ];
          final courses = _opts.objs('courses');
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
            children: [
              FieldLabel(L('الطالب', 'Pupil').of(context)),
              AppCard(
                radius: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                onTap: () async {
                  final p = await pickStudent(context);
                  if (p != null) setState(() => _student = p);
                },
                child: Row(
                  children: [
                    Icon(Icons.person_search_rounded, color: c.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _student == null
                            ? L('اختر الطالب', 'Choose the pupil').of(context)
                            : _student!.name,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              FieldLabel(L('الصف', 'Grade').of(context)),
              _chips(_opts.strs('programs'), _program, (v) {
                _program = v;
                _ready = _load();
              }),
              FieldLabel(L('العام الدراسي', 'Academic year').of(context)),
              _chips(_opts.strs('academicYears'), _year, (v) {
                _year = v;
                _term = null;
              }),
              if (terms.isNotEmpty) ...[
                FieldLabel(L('الفصل (اختياري)', 'Term (optional)').of(context)),
                _chips(terms, _term, (v) => _term = v),
              ],
              if (_opts.strs('batches').isNotEmpty) ...[
                FieldLabel(L('الشعبة (الدفعة)', 'Batch').of(context)),
                _chips(_opts.strs('batches'), _batch, (v) => _batch = v),
              ],
              if (courses.isNotEmpty) ...[
                FieldLabel(L('مواد الصف', "The grade's subjects").of(context)),
                Text(
                  [
                    for (final co in courses)
                      '${co.str('course')}${co.integer('required') == 1 ? '' : ' (${L('اختيارية', 'optional').of(context)})'}',
                  ].join('، ').bidi,
                  style: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
                ),
              ],
              const SizedBox(height: 8),
              SwitchRow(
                title: L(
                  'اعتماد التسجيل مباشرة',
                  'Confirm at once',
                ).of(context),
                subtitle: L(
                  'يُسجَّل الطالب في المواد الإجبارية للصف. أوقفه لحفظه مسودة.',
                  "Enrols the pupil in the grade's required subjects. Off keeps it a draft.",
                ).of(context),
                value: _submit,
                onChanged: (v) => setState(() => _submit = v),
              ),
            ],
          );
        },
      ),
    );
  }
}
