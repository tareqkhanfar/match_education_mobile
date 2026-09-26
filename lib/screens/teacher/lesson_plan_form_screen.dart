import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show stripHtml;
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// تحضير حصة واحدة: ما ينوي المعلّم فعله فيها.
///
/// التحضير غير «توثيق ما جرى»: هذا قبل الحصة، وذاك بعدها. الملاحظات الخاصة
/// لا تصل الطلاب ولا الأهالي أبداً، والتحضير لا يظهر لهم إلا حين يُنشر.
class LessonPlanFormScreen extends StatefulWidget {
  const LessonPlanFormScreen({super.key, required this.view});

  /// ردّ `lesson_plans.get_lesson_plan`: الحصة، و`plan` إن كان لها تحضير.
  final Map<String, dynamic> view;

  @override
  State<LessonPlanFormScreen> createState() => _LessonPlanFormScreenState();
}

class _LessonPlanFormScreenState extends State<LessonPlanFormScreen> {
  late final Map<String, dynamic>? _plan = widget.view['plan'] == null
      ? null
      : widget.view.obj('plan');
  late final _title = TextEditingController(text: _plan?.str('title') ?? '');
  late final _originals = {
    for (final k in ['objectives', 'content', 'homework'])
      k: stripHtml(_plan?.str(k) ?? ''),
  };
  late final _rich = {
    for (final e in _originals.entries)
      e.key: TextEditingController(text: e.value),
  };
  late final _resources = TextEditingController(
    text: _plan?.str('resources') ?? '',
  );
  late final _notes = TextEditingController(text: _plan?.str('notes') ?? '');
  late bool _published = _plan == null || _plan.flag('is_published');
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    for (final c in _rich.values) {
      c.dispose();
    }
    _resources.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// نص الحقل HTML — والحقل الذي لم يُلمس يعود كما كتبه الويب.
  String _html(String key) {
    final text = _rich[key]!.text;
    if (_plan != null && text.trim() == _originals[key]!.trim()) {
      return _plan.str(key);
    }
    return text.trim().isEmpty ? '' : textToHtml(text);
  }

  Future<void> _save() async {
    final payload = {
      'course_schedule': widget.view.str('course_schedule'),
      'title': _title.text.trim(),
      'objectives': _html('objectives'),
      'content': _html('content'),
      'homework': _html('homework'),
      'resources': _resources.text.trim(),
      'notes': _notes.text.trim(),
      'is_published': _published ? 1 : 0,
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveLessonPlan(payload),
      success: L('تم حفظ التحضير', 'Lesson plan saved').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final heading = [
      v.str('course'),
      v.str('class_name'),
    ].where((x) => x.isNotEmpty).join(' — ');
    return TeacherPage(
      title: _plan == null
          ? L('تحضير الحصة', 'Prepare the lesson').of(context)
          : L('تعديل التحضير', 'Edit lesson plan').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ التحضير', 'Save plan').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text(
            [
              heading,
              v.str('date'),
            ].where((x) => x.isNotEmpty).join(' · ').bidi,
            style: TextStyle(fontSize: 12.5, color: context.c.muted),
          ),
          FieldLabel(L('عنوان الدرس', 'Lesson title').of(context)),
          AppTextField(
            controller: _title,
            hint: L(
              'مثال: الجملة الاسمية',
              'e.g. Nominal sentences',
            ).of(context),
          ),
          FieldLabel(L('أهداف الدرس', 'Objectives').of(context)),
          AppTextField(
            controller: _rich['objectives'],
            lines: 3,
            hint: L(
              'ما الذي سيتقنه الطالب بنهاية الحصة؟',
              'What will pupils master by the end?',
            ).of(context),
          ),
          FieldLabel(L('محتوى الحصة', 'Lesson content').of(context)),
          AppTextField(
            controller: _rich['content'],
            lines: 4,
            hint: L(
              'العناوين والأنشطة وخطوات الشرح…',
              'Headings, activities and steps…',
            ).of(context),
          ),
          FieldLabel(L('الواجب البيتي', 'Homework').of(context)),
          AppTextField(
            controller: _rich['homework'],
            lines: 2,
            hint: L(
              'ما هو مطلوب من الطالب قبل الحصة القادمة؟',
              'What is due before the next lesson?',
            ).of(context),
          ),
          FieldLabel(L('روابط ومصادر', 'Links and resources').of(context)),
          AppTextField(
            controller: _resources,
            keyboard: TextInputType.url,
            hint: L(
              'روابط الملفات أو الفيديوهات، مفصولة بفاصلة',
              'Links, separated by commas',
            ).of(context),
          ),
          FieldLabel(L('ملاحظات خاصة بك', 'Private notes').of(context)),
          AppTextField(
            controller: _notes,
            hint: L(
              'لا تظهر للطلاب ولا لأولياء الأمور إطلاقاً',
              'Never shown to pupils or families',
            ).of(context),
          ),
          const SizedBox(height: 8),
          SwitchRow(
            title: L(
              'ظاهر للطلاب وأولياء الأمور',
              'Visible to pupils and families',
            ).of(context),
            subtitle: L(
              'أوقفه ما دمت تحضّر، ثم شغّله عندما يصبح جاهزاً.',
              'Keep it off while preparing; turn it on when ready.',
            ).of(context),
            value: _published,
            onChanged: (x) => setState(() => _published = x),
          ),
        ],
      ),
    );
  }
}
