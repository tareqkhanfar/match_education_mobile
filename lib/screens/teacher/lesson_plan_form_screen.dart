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
import '../../api/staff_api.dart';
import '../../widgets/attach_picker.dart';
import '../../widgets/record_attachments.dart';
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
  // مطفأ حتى يقول المعلّم إنه جاهز: التحضير قيد الكتابة ليس إعلاناً للأهالي.
  late bool _published = _plan != null && _plan.flag('is_published');
  bool _saving = false;
  // Files picked before the plan's first save; uploaded once it has an id.
  final List<PickedFile> _pending = [];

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
    if (await _persist() && mounted) Navigator.of(context).pop(true);
  }

  /// النسخ ينسخ المحفوظ، فيُحفظ النموذج أولاً.
  Future<void> _copy() async {
    if (!await _persist() || !mounted) return;
    final copied = await showAppSheet<bool>(
      context,
      child: _CopyPlanSheet(source: widget.view.str('course_schedule')),
    );
    if (copied == true && mounted) Navigator.of(context).pop(true);
  }

  Future<bool> _persist() async {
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
    if (!mounted) return res != null;
    final id = (res?['id'] as String?) ?? '';
    if (res != null && _pending.isNotEmpty && id.isNotEmpty) {
      for (final f in _pending) {
        try {
          await api.uploadRecordAttachment('MS Lesson Plan', id, f.path);
        } catch (_) {
          if (mounted) {
            showAppToast(
              context,
              L(
                'تعذّر رفع ${f.name}',
                'Could not upload ${f.name}',
              ).of(context),
            );
          }
        }
      }
    }
    if (!mounted) return res != null;
    setState(() => _saving = false);
    _pending.clear();
    return res != null;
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
        child: Row(
          children: [
            // التحضير نفسه لحصة المادة نفسها في شعب المعلّم الأخرى.
            OutlinedButton.icon(
              onPressed: _saving ? null : _copy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(L('نسخ لشعب أخرى', 'Copy to sections').of(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PrimaryButton(
                label: L('حفظ التحضير', 'Save plan').of(context),
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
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
          const SizedBox(height: 6),
          if (((_plan?['id'] as String?) ?? '').isNotEmpty)
            RecordAttachments(
              doctype: 'MS Lesson Plan',
              name: _plan!['id'] as String,
              title: L('ملفات مرفقة', 'Attached files'),
              emptyHint: L(
                'ورقة عمل، عرض تقديمي، صور… تظهر للطلاب مع التحضير عند نشره.',
                'Worksheets, slides, photos… shown to pupils once published.',
              ),
            )
          else ...[
            FieldLabel(L('ملفات مرفقة', 'Attached files').of(context)),
            for (final f in _pending)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: AppCard(
                  radius: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.attach_file_rounded, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => setState(() => _pending.remove(f)),
                      ),
                    ],
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await pickAttachments(context);
                if (picked.isNotEmpty && mounted) {
                  setState(() => _pending.addAll(picked));
                }
              },
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(
                L(
                  'إرفاق ملف (يُرفع عند الحفظ)',
                  'Attach a file (uploaded on save)',
                ).of(context),
              ),
            ),
          ],
          const SizedBox(height: 6),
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

/// The same plan for the same subject in the teacher's other sections — a
/// teacher of three sections writes it once. A lesson with its own plan is kept
/// unless replacing is asked for.
class _CopyPlanSheet extends StatefulWidget {
  const _CopyPlanSheet({required this.source});

  final String source;

  @override
  State<_CopyPlanSheet> createState() => _CopyPlanSheetState();
}

class _CopyPlanSheetState extends State<_CopyPlanSheet> {
  late final Future<List<Map<String, dynamic>>> _targets = context
      .read<Api>()
      .lessonPlanCopyTargets(widget.source);
  Set<String>? _chosen;
  bool _overwrite = false;
  bool _busy = false;

  Future<void> _go(List<String> picked) async {
    setState(() => _busy = true);
    final res = await runAction(
      context,
      () => context.read<Api>().copyLessonPlan(
        widget.source,
        picked,
        overwrite: _overwrite,
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res != null) {
      showAppToast(
        context,
        L(
          'نُسخ التحضير إلى ${res.integer('copied')} حصة',
          'Copied to ${res.integer('copied')} lessons',
        ).of(context),
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _targets,
      builder: (context, snap) {
        final lessons = snap.data ?? const <Map<String, dynamic>>[];
        // لا شيء مختار في البداية: المعلم يختار الشعب بنفسه، و«تحديد الكل»
        // بضغطة.
        final picked = _chosen ?? <String>{};
        final allPicked = lessons.isNotEmpty && picked.length == lessons.length;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(
              title: L(
                'نسخ التحضير إلى شعب أخرى',
                'Copy the plan to other sections',
              ).of(context),
            ),
            if (!snap.hasData && !snap.hasError)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (lessons.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  L(
                    'لا توجد حصص لهذه المادة في شعب أخرى خلال أسبوع من هذا التاريخ.',
                    'No lessons of this subject in other sections within a week.',
                  ).of(context),
                  style: TextStyle(color: c.muted),
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Text(
                      '${picked.length} / ${lessons.length}',
                      style: TextStyle(color: c.muted, fontSize: 12),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() {
                        _chosen = allPicked
                            ? <String>{}
                            : {
                                for (final l in lessons)
                                  l.str('course_schedule'),
                              };
                      }),
                      child: Text(
                        allPicked
                            ? L('إلغاء التحديد', 'Clear').of(context)
                            : L('تحديد الكل', 'Select all').of(context),
                      ),
                    ),
                  ],
                ),
              ),
              for (final l in lessons)
                CheckboxListTile(
                  value: picked.contains(l.str('course_schedule')),
                  onChanged: (on) => setState(() {
                    final next = {...picked};
                    on == true
                        ? next.add(l.str('course_schedule'))
                        : next.remove(l.str('course_schedule'));
                    _chosen = next;
                  }),
                  title: Text(l.str('class_name')),
                  subtitle: Text(
                    '${String.fromCharCode(0x2066)}${l.str('date')} ${l.str('from')}${String.fromCharCode(0x2069)}'
                    '${l.flag('hasPlan') ? ' · ${L('لها تحضير', 'has a plan').of(context)}' : ''}',
                  ),
                ),
              if (lessons.any((l) => l.flag('hasPlan')))
                SwitchListTile(
                  value: _overwrite,
                  onChanged: (v) => setState(() => _overwrite = v),
                  title: Text(
                    L(
                      'استبدال التحضير الموجود',
                      'Replace existing plans',
                    ).of(context),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: Text(
                  L(
                    'المرفقات تبقى مع الحصة الأصلية.',
                    'Attachments stay with the original lesson.',
                  ).of(context),
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: PrimaryButton(
                  label: L(
                    'نسخ إلى ${picked.length} حصة',
                    'Copy to ${picked.length} lessons',
                  ).of(context),
                  icon: Icons.copy_rounded,
                  loading: _busy,
                  onPressed: _busy || picked.isEmpty
                      ? null
                      : () => _go(picked.toList()),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
