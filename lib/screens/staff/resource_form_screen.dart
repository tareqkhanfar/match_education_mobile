import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show stripHtml;
import '../../widgets/attach_picker.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension ResourceApi on Api {
  /// `{courses, types: [{code, label}], groups: [{id, name}]}` — ما يدرّسه المستخدم.
  Future<Map<String, dynamic>> resourceOptions() async =>
      asMap(await client.get<dynamic>('resources_hub.resource_options'));

  Future<Map<String, dynamic>> saveResource(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('resources_hub.save_resource', {
      'payload': payload,
    }),
  );

  Future<void> deleteResource(String resource) => client.post<dynamic>(
    'resources_hub.delete_resource',
    {'resource': resource},
  );
}

const resourceTypesEn = {
  'Document': 'Document',
  'Video': 'Video',
  'Presentation': 'Presentation',
  'Worksheet': 'Worksheet',
  'Link': 'Link',
  'Audio': 'Audio',
  'Other': 'Other',
};

String resourceTypeLabel(BuildContext context, Map<String, dynamic> t) =>
    Strings.of(context).isArabic
    ? t.str('label', t.str('code'))
    : (resourceTypesEn[t.str('code')] ?? t.str('label'));

/// مصدر تعليمي جديد أو تعديله: ملفات أو رابط، لمادة وشعبة اختيارية،
/// يُنشر للطلاب أو يُحفظ مسودة.
class ResourceFormScreen extends StatefulWidget {
  const ResourceFormScreen({super.key, this.resource});

  /// المصدر كما جاء في `list_resources`، أو `null` لمصدر جديد.
  final Map<String, dynamic>? resource;

  @override
  State<ResourceFormScreen> createState() => _ResourceFormScreenState();
}

class _ResourceFormScreenState extends State<ResourceFormScreen> {
  late final _r = widget.resource;
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .resourceOptions();
  late final _title = TextEditingController(text: _r?.str('title') ?? '');
  late final _topic = TextEditingController(text: _r?.str('topic') ?? '');
  late final _url = TextEditingController(text: _r?.str('url') ?? '');
  late final _descText = stripHtml(_r?.str('description') ?? '');
  late final _description = TextEditingController(text: _descText);
  late String? _course = _r?.strOr('course');
  late String? _group = _r?.strOr('student_group');
  late String _type = _r?.str('type', 'Document') ?? 'Document';
  late final List<UploadedFile> _files = [
    for (final f in _r?.objs('files') ?? const <Map<String, dynamic>>[])
      UploadedFile.fromJson(f),
  ];
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _topic.dispose();
    _url.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final api = context.read<Api>();
    final picked = await pickAttachments(context);
    if (picked.isEmpty || !mounted) return;
    if (_files.length + picked.length > 10) {
      showAppToast(
        context,
        L('الحد الأقصى 10 ملفات.', 'At most 10 files.').of(context),
      );
      return;
    }
    setState(() => _uploading = true);
    final done = await uploadPicked(context, picked, api.uploadAssignmentFile);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _files.addAll(done);
    });
  }

  Future<void> _save(bool publish) async {
    if (_title.text.trim().isEmpty || _course == null) {
      showAppToast(
        context,
        L(
          'العنوان والمادة مطلوبان',
          'Title and subject are required',
        ).of(context),
      );
      return;
    }
    final url = _url.text.trim();
    if (url.isNotEmpty &&
        !(Uri.tryParse(url)?.hasScheme ?? false) &&
        !url.startsWith('www.')) {
      showAppToast(
        context,
        L('الرابط غير صالح', 'That link is not valid').of(context),
      );
      return;
    }
    if (publish && url.isEmpty && _files.isEmpty) {
      showAppToast(
        context,
        L(
          'أضف ملفاً أو رابطاً قبل النشر',
          'Add a file or a link before publishing',
        ).of(context),
      );
      return;
    }
    final desc = _r != null && _description.text.trim() == _descText.trim()
        ? _r.str('description')
        : (_description.text.trim().isEmpty
              ? ''
              : textToHtml(_description.text));
    final payload = {
      if (_r != null) 'id': _r.str('id'),
      'title': _title.text.trim(),
      'course': _course,
      'student_group': _group ?? '',
      'resource_type': _type,
      'status': publish ? 'Published' : 'Draft',
      'external_url': url.startsWith('www.') ? 'https://$url' : url,
      'topic': _topic.text.trim(),
      'description': desc,
      'files': [for (final f in _files) f.toJson()],
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveResource(payload),
      success: publish
          ? L('تم نشر المصدر للطلاب', 'Published to pupils').of(context)
          : L('تم حفظ المصدر كمسودة', 'Saved as a draft').of(context),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return TeacherPage(
      title: _r == null
          ? L('مصدر تعليمي جديد', 'New resource').of(context)
          : L('تعديل المصدر', 'Edit resource').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _saving || _uploading ? null : () => _save(false),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(L('حفظ مسودة', 'Save draft').of(context)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: PrimaryButton(
                label: L('نشر للطلاب', 'Publish').of(context),
                icon: Icons.send_rounded,
                loading: _saving,
                onPressed: _uploading ? null : () => _save(true),
              ),
            ),
          ],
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
              title: L('تعذّر التحميل', 'Could not load').of(context),
            );
          }
          final o = snap.data!;
          final courses = o.strs('courses');
          if (_course == null && courses.length == 1) _course = courses.first;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              FieldLabel(L('العنوان', 'Title').of(context), required: true),
              AppTextField(controller: _title),
              FieldLabel(L('المادة', 'Subject').of(context), required: true),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in {...courses, ?_course})
                    ChoiceChip(
                      label: Text(c),
                      selected: _course == c,
                      onSelected: (_) => setState(() => _course = c),
                    ),
                ],
              ),
              FieldLabel(L('النوع', 'Type').of(context)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in o.objs('types'))
                    ChoiceChip(
                      label: Text(resourceTypeLabel(context, t)),
                      selected: _type == t.str('code'),
                      onSelected: (_) => setState(() => _type = t.str('code')),
                    ),
                ],
              ),
              FieldLabel(
                L('الشعبة (اختياري)', 'Section (optional)').of(context),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(L('كل الشُعب', 'Every section').of(context)),
                    selected: _group == null,
                    onSelected: (_) => setState(() => _group = null),
                  ),
                  for (final g in o.objs('groups'))
                    ChoiceChip(
                      label: Text(g.str('name', g.str('id'))),
                      selected: _group == g.str('id'),
                      onSelected: (_) => setState(() => _group = g.str('id')),
                    ),
                ],
              ),
              FieldLabel(L('الوحدة / الموضوع', 'Unit / topic').of(context)),
              AppTextField(controller: _topic),
              FieldLabel(
                L(
                  'رابط خارجي (يوتيوب مثلاً)',
                  'External link (e.g. YouTube)',
                ).of(context),
              ),
              AppTextField(
                controller: _url,
                keyboard: TextInputType.url,
                hint: 'https://',
              ),
              FieldLabel(L('الوصف', 'Description').of(context)),
              AppTextField(
                controller: _description,
                lines: 3,
                hint: L('شرح مختصر…', 'A short note…').of(context),
              ),
              SectionLabel(
                '${L('الملفات', 'Files').of(context)} (${_files.length})',
                trailing: TextButton.icon(
                  onPressed: _uploading ? null : _attach,
                  icon: _uploading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.attach_file_rounded, size: 18),
                  label: Text(L('إرفاق', 'Attach').of(context)),
                ),
              ),
              AttachmentChips(
                files: _files,
                onRemove: (f) => setState(() => _files.remove(f)),
              ),
            ],
          );
        },
      ),
    );
  }
}
