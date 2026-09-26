import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/tokens.dart';
import '../../widgets/kit.dart';
import '../../widgets/paged_list.dart';
import '../../widgets/teacher_kit.dart';
import '../../widgets/bidi_text.dart';

extension SubjectsApi on Api {
  /// المعلّم يرى ما يدرّسه فقط؛ الإدارة والسكرتاريا كل المواد.
  Future<List<Map<String, dynamic>>> subjects({
    String? search,
    String? program,
    String? department,
  }) async => asMaps(
    await client.get<dynamic>('academics.list_subjects', {
      if (search != null && search.isNotEmpty) 'search': search,
      'program': ?program,
      'department': ?department,
    }),
  );

  /// `{programs, departments}`.
  Future<Map<String, dynamic>> subjectFilterOptions() async =>
      asMap(await client.get<dynamic>('academics.subject_filter_options'));

  Future<Map<String, dynamic>> saveSubject(
    Map<String, dynamic> payload,
  ) async => asMap(
    await client.post<dynamic>('academics.save_subject', {'payload': payload}),
  );

  Future<Map<String, dynamic>> deleteSubject(String course) async => asMap(
    await client.post<dynamic>('academics.delete_subject', {'course': course}),
  );
}

/// المواد الدراسية: للمعلّم «موادي» (قراءة)، وللإدارة والسكرتاريا القائمة
/// كاملة مع الإضافة والتعديل والحذف وربط المادة بالصفوف.
class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .subjectFilterOptions();
  String _search = '';
  String? _program;
  String? _department;
  Timer? _debounce;

  Future<List<Map<String, dynamic>>> _load() => context.read<Api>().subjects(
    search: _search,
    program: _program,
    department: _department,
  );

  void _reload() => setState(() {
    _future = _load();
  });

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _edit([Map<String, dynamic>? subject]) async {
    final saved = await showAppSheet<bool>(
      context,
      child: _SubjectSheet(subject: subject),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Map<String, dynamic> subject) async {
    final ok = await confirmAction(
      context,
      title: L(
        'حذف المادة «${subject.str('course_name')}»؟',
        'Delete “${subject.str('course_name')}”?',
      ).of(context),
      body: L(
        'لا يمكن التراجع عن هذا الإجراء.',
        'This cannot be undone.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final api = context.read<Api>();
    final done = await runAction(
      context,
      () => api.deleteSubject(subject.str('id')),
    );
    if (done != null && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final manage = isBackOffice(context.watch<AppState>().role);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (manage) ...[
                PrimaryButton(
                  label: L('إضافة مادة', 'Add a subject').of(context),
                  icon: Icons.add_rounded,
                  onPressed: () => _edit(),
                ),
                const SizedBox(height: 10),
              ],
              SearchBox(
                hint: L(
                  'اسم المادة أو رمزها…',
                  'Subject name or code…',
                ).of(context),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 400), () {
                    _search = v.trim();
                    if (mounted) _reload();
                  });
                },
              ),
              FutureBuilder<Map<String, dynamic>>(
                future: _options,
                builder: (context, snap) {
                  final o = snap.data ?? const {};
                  final programs = sortGrades(o.strs('programs'));
                  final departments = o.strs('departments');
                  if (programs.isEmpty && departments.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        _chip(
                          L('كل الصفوف', 'All grades').of(context),
                          _program == null,
                          () => _program = null,
                        ),
                        for (final p in programs)
                          _chip(p, _program == p, () => _program = p),
                        if (departments.isNotEmpty) ...[
                          Container(
                            width: 1,
                            height: 22,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            color: c.border,
                          ),
                          for (final d in departments)
                            _chip(
                              d,
                              _department == d,
                              () => _department = _department == d ? null : d,
                            ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting &&
                  !snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ErrorView(
                  error: snap.error,
                  title: L(
                    'تعذّر تحميل المواد',
                    'Could not load subjects',
                  ).of(context),
                  onRetry: _reload,
                );
              }
              final rows = snap.data ?? const [];
              if (rows.isEmpty) {
                return EmptyState(
                  icon: Icons.menu_book_rounded,
                  title: L('لا توجد مواد دراسية', 'No subjects').of(context),
                );
              }
              final grades = {for (final r in rows) ...r.strs('grades')};
              final taught = rows
                  .where((r) => r.strs('teachers').isNotEmpty)
                  .length;
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _future;
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                  children: [
                    StatRow(
                      tiles: [
                        StatTile(
                          value: '${rows.length}',
                          label: L('عدد المواد', 'Subjects').of(context),
                        ),
                        StatTile(
                          value: '${grades.length}',
                          label: L('الصفوف المغطّاة', 'Grades').of(context),
                          tone: Tone.info,
                        ),
                        StatTile(
                          value: '$taught',
                          label: L('لها معلم', 'With a teacher').of(context),
                          tone: Tone.warm,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final r in rows)
                      _SubjectCard(
                        subject: r,
                        onEdit: manage ? () => _edit(r) : null,
                        onDelete: manage ? () => _delete(r) : null,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, bool selected, VoidCallback pick) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        pick();
        _reload();
      },
    ),
  );
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({required this.subject, this.onEdit, this.onDelete});

  final Map<String, dynamic> subject;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final teachers = subject.strs('teachers');
    final grades = sortGrades(subject.strs('grades'));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.tone(Tone.primary).$1,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.menu_book_rounded,
                    size: 20,
                    color: c.tone(Tone.primary).$2,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subject.str('course_name'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                      if (subject.str('department').isNotEmpty)
                        Text(
                          subject.str('department'),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                    ],
                  ),
                ),
                if (onEdit != null)
                  PopupMenuButton<String>(
                    tooltip: L('خيارات', 'Options').of(context),
                    onSelected: (v) => v == 'edit' ? onEdit!() : onDelete!(),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(L('تعديل', 'Edit').of(context)),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          L('حذف', 'Delete').of(context),
                          style: TextStyle(color: c.danger),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              teachers.length > 1
                  ? L('المعلمون', 'Teachers').of(context)
                  : L('المعلم المسؤول', 'Teacher').of(context),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
            const SizedBox(height: 3),
            if (teachers.isEmpty)
              Text(
                L('غير مُسند', 'Unassigned').of(context),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.muted,
                ),
              )
            else
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [for (final t in teachers) Pill(t, tone: Tone.muted)],
              ),
            const SizedBox(height: 8),
            Text(
              L('الصفوف', 'Grades').of(context),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
            const SizedBox(height: 3),
            if (grades.isEmpty)
              Text(
                L('غير مربوطة بصف', 'Not linked to a grade').of(context),
                style: TextStyle(fontSize: 12.5, color: c.muted),
              )
            else
              Wrap(
                spacing: 5,
                runSpacing: 5,
                children: [
                  for (final g in grades)
                    Pill(g.replaceFirst('الصف ', ''), tone: Tone.primary),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// إضافة مادة أو تعديلها: الاسم والقسم والصفوف التي تُدرَّس فيها.
class _SubjectSheet extends StatefulWidget {
  const _SubjectSheet({this.subject});

  final Map<String, dynamic>? subject;

  @override
  State<_SubjectSheet> createState() => _SubjectSheetState();
}

class _SubjectSheetState extends State<_SubjectSheet> {
  late final _name = TextEditingController(
    text: widget.subject?.str('course_name') ?? '',
  );
  late final _department = TextEditingController(
    text: widget.subject?.str('department') ?? '',
  );
  late final Set<String> _programs = {...?widget.subject?.strs('grades')};
  late final Future<Map<String, dynamic>> _filters = context
      .read<Api>()
      .client
      .get<dynamic>('students.filter_options')
      .then(asMap);
  bool _saving = false;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    _department.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(
        () => _nameError = L(
          'اسم المادة مطلوب',
          'A name is required',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final api = context.read<Api>();
    final res = await runAction(
      context,
      () => api.saveSubject({
        if (widget.subject != null) 'id': widget.subject!.str('id'),
        'course_name': _name.text.trim(),
        'department': _department.text.trim(),
        'programs': _programs.toList(),
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: widget.subject == null
              ? L('إضافة مادة', 'Add a subject').of(context)
              : L('تعديل المادة', 'Edit subject').of(context),
        ),
        FieldLabel(L('اسم المادة', 'Subject name').of(context), required: true),
        AppTextField(
          controller: _name,
          errorText: _nameError,
          onChanged: (_) {
            if (_nameError != null) setState(() => _nameError = null);
          },
        ),
        const SizedBox(height: 10),
        FieldLabel(L('القسم', 'Department').of(context)),
        AppTextField(
          controller: _department,
          hint: L('مثال: العلوم', 'e.g. Science').of(context),
        ),
        const SizedBox(height: 10),
        FieldLabel(
          L('الصفوف التي تُدرَّس فيها', 'Grades it is taught in').of(context),
        ),
        FutureBuilder<Map<String, dynamic>>(
          future: _filters,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in sortGrades(snap.data!.strs('grades')))
                  FilterChip(
                    label: Text(g.replaceFirst('الصف ', '')),
                    selected: _programs.contains(g),
                    onSelected: (on) => setState(
                      () => on ? _programs.add(g) : _programs.remove(g),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
