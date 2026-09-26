import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../api/teacher_api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart' show stripHtml;
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/attach_picker.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

/// طرق التسليم كما يخزّنها الخادم.
const submissionTypes = <String, L>{
  'رفع ملف': L('رفع ملف', 'File upload'),
  'نص مكتوب': L('نص مكتوب', 'Written answer'),
  'في الصف': L('في الصف', 'In class'),
  'بدون تسليم': L('بدون تسليم', 'No submission'),
};

class _Link {
  _Link({this.title = '', this.url = ''});
  String title;
  String url;
}

/// إنشاء واجب أو تعديله — نفس حقول نافذة الويب: الأساسيات، التفاصيل
/// والمرفقات، النشر (الآن أو مسودة أو في موعد)، وحلول الواجب.
///
/// الواجب يُعطى لأكثر من شعبة دفعة واحدة كما في الويب: الورقة نفسها لكل
/// شعب المعلّم في المادة بدل تكرارها مرّات.
class AssignmentFormScreen extends StatefulWidget {
  const AssignmentFormScreen({
    super.key,
    this.assignmentId,
    this.initialGroup,
    this.initialCourse,
  });

  /// للتعديل؛ `null` لواجب جديد.
  final String? assignmentId;
  final String? initialGroup;
  final String? initialCourse;

  @override
  State<AssignmentFormScreen> createState() => _AssignmentFormScreenState();
}

class _AssignmentFormScreenState extends State<AssignmentFormScreen> {
  late Future<void> _future = _load();
  List<Map<String, dynamic>> _classes = const [];

  final _title = TextEditingController();
  final _max = TextEditingController(text: '100');
  final _description = TextEditingController();
  final _objectives = TextEditingController();
  final _requirements = TextEditingController();
  final _solution = TextEditingController();

  /// الوصف كما جاء من الخادم (HTML). يُرسل كما هو ما لم يُعدَّل، فلا تضيع
  /// تنسيقات كُتبت على الويب لمجرد فتح الواجب على الهاتف.
  String? _originalDescription;
  String? _originalDescriptionText;
  String? _originalSolution;
  String? _originalSolutionText;

  final Set<String> _groups = {};
  String? _course;
  DateTime? _due;
  String _submission = 'رفع ملف';
  bool _allowLate = true;
  bool _allowQuestions = true;
  bool _notifyGuardians = true;
  bool _solutionPublished = false;
  String _mode = 'now'; // now | draft | schedule
  DateTime? _publishAt;
  final List<_Link> _links = [];
  final List<UploadedFile> _files = [];
  final List<UploadedFile> _solutionFiles = [];
  bool _uploading = false;
  bool _saving = false;

  bool get _editing => widget.assignmentId != null;

  @override
  void dispose() {
    for (final c in [
      _title,
      _max,
      _description,
      _objectives,
      _requirements,
      _solution,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final api = context.read<Api>();
    _classes = await api.teacherClasses();
    if (widget.initialGroup != null) _groups.add(widget.initialGroup!);
    _course = widget.initialCourse;
    if (_editing) {
      final sheet = await api.gradingSheet(widget.assignmentId!);
      final a = sheet.obj('assignment');
      _title.text = a.str('title');
      _course = a.strOr('course');
      _groups
        ..clear()
        ..addAll(
          a.strs('groups').isNotEmpty
              ? a.strs('groups')
              : [a.str('student_group')],
        );
      _due = DateTime.tryParse(a.str('due_date'));
      _max.text = fmtNum(a.dblOr('maximum_score') ?? 100);
      _originalDescription = a.strOr('description');
      _originalDescriptionText = stripHtml(_originalDescription ?? '');
      _description.text = _originalDescriptionText!;
      _objectives.text = stripHtml(a.str('objectives'));
      _requirements.text = stripHtml(a.str('requirements'));
      if (submissionTypes.containsKey(a.str('submission_type'))) {
        _submission = a.str('submission_type');
      }
      _allowLate = a.flag('allow_late');
      _allowQuestions = a.flag('allow_questions');
      _solutionPublished = a.flag('solution_published');
      if (a.flag('is_draft')) {
        _mode = 'draft';
      } else if (a.strOr('publish_at') != null) {
        _mode = 'schedule';
        _publishAt = DateTime.tryParse(
          a.str('publish_at').replaceFirst(' ', 'T'),
        );
      }
      _links
        ..clear()
        ..addAll(
          a
              .objs('links')
              .map((l) => _Link(title: l.str('title'), url: l.str('url'))),
        );
      _files
        ..clear()
        ..addAll(a.objs('files').map(UploadedFile.fromJson));
      final solution = await api.solutionForEdit(widget.assignmentId!);
      _originalSolution = solution.strOr('body');
      _originalSolutionText = stripHtml(_originalSolution ?? '');
      _solution.text = _originalSolutionText!;
      _solutionFiles
        ..clear()
        ..addAll(solution.objs('files').map(UploadedFile.fromJson));
    }
    if (mounted) setState(() {});
  }

  /// المواد التي يدرّسها المعلّم في الشعب المختارة.
  List<String> get _subjects {
    final out = <String>{};
    for (final r in _classes) {
      if (_groups.isEmpty || _groups.contains(r.str('name'))) {
        out.addAll(r.strs('taught_subjects'));
      }
    }
    return out.toList();
  }

  Future<void> _attach(List<UploadedFile> into) async {
    final api = context.read<Api>();
    final picked = await pickAttachments(context);
    if (picked.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    final done = await uploadPicked(context, picked, api.uploadAssignmentFile);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      into.addAll(done);
    });
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _due ?? now.add(const Duration(days: 3)),
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _due = d);
  }

  Future<void> _pickPublishAt() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _publishAt ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 7, minute: 0),
    );
    if (t == null) return;
    setState(
      () => _publishAt = DateTime(d.year, d.month, d.day, t.hour, t.minute),
    );
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty ||
        _course == null ||
        _groups.isEmpty ||
        _due == null) {
      showAppToast(
        context,
        L(
          'العنوان والمادة والشعبة وتاريخ الاستحقاق مطلوبة',
          'Title, subject, section and due date are required',
        ).of(context),
      );
      return;
    }
    if (_mode == 'schedule' && _publishAt == null) {
      showAppToast(
        context,
        L('حدّد موعد النشر', 'Choose when to publish').of(context),
      );
      return;
    }
    final max = parseNumber(_max.text) ?? 100;
    if (max <= 0) {
      showAppToast(
        context,
        L(
          'العلامة العظمى يجب أن تكون أكبر من صفر',
          'The maximum must be above zero',
        ).of(context),
      );
      return;
    }
    final description =
        _description.text.trim() == (_originalDescriptionText ?? '').trim() &&
            _originalDescription != null
        ? _originalDescription
        : textToHtml(_description.text);
    final solution =
        _solution.text.trim() == (_originalSolutionText ?? '').trim() &&
            _originalSolution != null
        ? _originalSolution
        : textToHtml(_solution.text);
    final groups = _groups.toList();
    final payload = <String, dynamic>{
      'id': ?widget.assignmentId,
      'title': _title.text.trim(),
      'course': _course,
      'student_group': groups.first,
      'student_groups': groups,
      'due_date': isoDate(_due!),
      'maximum_score': max,
      'description': description,
      'objectives': _objectives.text.trim(),
      'requirements': _requirements.text.trim(),
      'submission_type': _submission,
      'allow_late': _allowLate ? 1 : 0,
      'allow_questions': _allowQuestions ? 1 : 0,
      'notify_guardians': _notifyGuardians ? 1 : 0,
      'links': [
        for (final l in _links)
          if (l.url.trim().isNotEmpty)
            {
              'title': l.title.trim().isEmpty ? l.url.trim() : l.title.trim(),
              'url': l.url.trim(),
              'kind': 'رابط',
            },
      ],
      'files': [for (final f in _files) f.toJson()],
      'solution_body': solution,
      'solution_files': [for (final f in _solutionFiles) f.toJson()],
      'solution_published': _solutionPublished ? 1 : 0,
      'is_draft': _mode == 'draft' ? 1 : 0,
      if (_mode == 'schedule')
        'publish_at':
            '${isoDate(_publishAt!)} ${isoTime(TimeOfDay.fromDateTime(_publishAt!))}',
    };
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveAssignment(payload),
      success: _mode == 'draft'
          ? L('تم حفظ المسودة', 'Draft saved').of(context)
          : _mode == 'schedule'
          ? L('تمت جدولة نشر الواجب', 'Publishing scheduled').of(context)
          : (_editing
                ? L('تم حفظ الواجب', 'Homework saved').of(context)
                : L('تم إنشاء الواجب', 'Homework created').of(context)),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final writable = context.watch<AppState>().periodWritable;
    return TeacherPage(
      title: _editing
          ? L('تعديل الواجب', 'Edit homework').of(context)
          : L('واجب جديد', 'New homework').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: _mode == 'draft'
              ? L('حفظ كمسودة', 'Save draft').of(context)
              : _mode == 'schedule'
              ? L('جدولة النشر', 'Schedule').of(context)
              : (_editing
                    ? L('حفظ', 'Save').of(context)
                    : L('نشر الواجب', 'Publish').of(context)),
          icon: Icons.send_rounded,
          loading: _saving,
          onPressed: (_uploading || !writable) ? null : _save,
        ),
      ),
      body: FutureBuilder<void>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر التحميل', 'Could not load').of(context),
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final subjects = _subjects;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              FieldLabel(
                L('عنوان الواجب', 'Title').of(context),
                required: true,
              ),
              AppTextField(
                controller: _title,
                hint: L(
                  'مثال: حل تمارين الوحدة الأولى',
                  'e.g. Unit 1 exercises',
                ).of(context),
              ),
              FieldLabel(L('الشعب', 'Sections').of(context), required: true),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final r in _classes)
                    FilterChip(
                      label: Text(r.str('student_group_name', r.str('name'))),
                      selected: _groups.contains(r.str('name')),
                      onSelected:
                          _editing &&
                              _groups.length == 1 &&
                              _groups.contains(r.str('name'))
                          ? null
                          : (v) => setState(() {
                              v
                                  ? _groups.add(r.str('name'))
                                  : _groups.remove(r.str('name'));
                              if (_course != null &&
                                  !_subjects.contains(_course)) {
                                _course = null;
                              }
                            }),
                    ),
                ],
              ),
              FieldLabel(L('المادة', 'Subject').of(context), required: true),
              if (subjects.isEmpty)
                Text(
                  L(
                    'اختر شعبة تدرّس فيها مادة.',
                    'Pick a section you teach a subject in.',
                  ).of(context),
                  style: TextStyle(fontSize: 12, color: c.muted),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final sub in subjects)
                      ChoiceChip(
                        label: Text(sub),
                        selected: _course == sub,
                        onSelected: (_) => setState(() => _course = sub),
                      ),
                  ],
                ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(
                          L('تاريخ الاستحقاق', 'Due date').of(context),
                          required: true,
                        ),
                        PickerBox(
                          icon: Icons.event_rounded,
                          text: _due == null
                              ? L('اختر التاريخ', 'Pick a date').of(context)
                              : isoDate(_due!),
                          placeholder: _due == null,
                          onTap: _pickDue,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 120,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FieldLabel(L('العلامة العظمى', 'Out of').of(context)),
                        AppTextField(
                          controller: _max,
                          number: true,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              FieldLabel(L('طريقة التسليم', 'How it is handed in').of(context)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in submissionTypes.entries)
                    ChoiceChip(
                      label: Text(t.value.of(context)),
                      selected: _submission == t.key,
                      onSelected: (_) => setState(() => _submission = t.key),
                    ),
                ],
              ),
              FieldLabel(L('الوصف والتعليمات', 'Description').of(context)),
              AppTextField(controller: _description, lines: 5),
              FieldLabel(L('أهداف الواجب', 'Objectives').of(context)),
              AppTextField(controller: _objectives, lines: 3),
              FieldLabel(L('المتطلبات', 'Requirements').of(context)),
              AppTextField(controller: _requirements, lines: 3),
              SectionLabel(
                L('المرفقات', 'Attachments').of(context),
                trailing: TextButton.icon(
                  onPressed: _uploading ? null : () => _attach(_files),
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
              SectionLabel(
                L('روابط', 'Links').of(context),
                trailing: TextButton.icon(
                  onPressed: () => setState(() => _links.add(_Link())),
                  icon: const Icon(Icons.add_link_rounded, size: 18),
                  label: Text(L('رابط', 'Link').of(context)),
                ),
              ),
              for (final (i, l) in _links.indexed)
                Padding(
                  key: ObjectKey(l),
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: AppTextField(
                          initialValue: l.title,
                          dense: true,
                          hint: L('العنوان', 'Title').of(context),
                          onChanged: (v) => l.title = v,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 3,
                        child: AppTextField(
                          initialValue: l.url,
                          dense: true,
                          hint: 'https://',
                          keyboard: TextInputType.url,
                          onChanged: (v) => l.url = v,
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: c.muted,
                        ),
                        onPressed: () => setState(() => _links.removeAt(i)),
                      ),
                    ],
                  ),
                ),
              SectionLabel(L('النشر', 'Publishing').of(context)),
              Wrap(
                spacing: 6,
                children: [
                  for (final (key, label) in [
                    ('now', L('الآن', 'Now')),
                    ('draft', L('مسودة', 'Draft')),
                    ('schedule', L('في موعد', 'Scheduled')),
                  ])
                    ChoiceChip(
                      label: Text(label.of(context)),
                      selected: _mode == key,
                      onSelected: (_) => setState(() => _mode = key),
                    ),
                ],
              ),
              if (_mode == 'schedule') ...[
                const SizedBox(height: 8),
                PickerBox(
                  icon: Icons.schedule_send_rounded,
                  text: _publishAt == null
                      ? L('موعد النشر', 'Publish at').of(context)
                      : '${isoDate(_publishAt!)} ${TimeOfDay.fromDateTime(_publishAt!).format(context)}',
                  placeholder: _publishAt == null,
                  onTap: _pickPublishAt,
                ),
              ],
              SwitchRow(
                title: L(
                  'السماح بالتسليم المتأخر',
                  'Allow late submissions',
                ).of(context),
                value: _allowLate,
                onChanged: (v) => setState(() => _allowLate = v),
              ),
              SwitchRow(
                title: L('السماح بالاستفسارات', 'Allow questions').of(context),
                subtitle: L(
                  'يسأل الطالب عن الواجب وتردّ عليه هنا',
                  'Pupils ask about it and you answer',
                ).of(context),
                value: _allowQuestions,
                onChanged: (v) => setState(() => _allowQuestions = v),
              ),
              SwitchRow(
                title: L('إشعار أولياء الأمور', 'Notify guardians').of(context),
                value: _notifyGuardians,
                onChanged: (v) => setState(() => _notifyGuardians = v),
              ),
              SectionLabel(L('حلول الواجب', 'Model answer').of(context)),
              AppTextField(
                controller: _solution,
                lines: 4,
                hint: L(
                  'الحل النموذجي (اختياري)',
                  'Model answer (optional)',
                ).of(context),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: AttachmentChips(
                      files: _solutionFiles,
                      onRemove: (f) => setState(() => _solutionFiles.remove(f)),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _uploading
                        ? null
                        : () => _attach(_solutionFiles),
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(L('ملف الحل', 'Answer file').of(context)),
                  ),
                ],
              ),
              SwitchRow(
                title: L(
                  'إظهار الحل للطلاب الآن',
                  'Show the answer to pupils now',
                ).of(context),
                value: _solutionPublished,
                onChanged: (v) => setState(() => _solutionPublished = v),
              ),
            ],
          );
        },
      ),
    );
  }
}
