import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';
import '../api/accounts_api.dart';
import '../state/app_state.dart';
import '../widgets/student_picker.dart';
import '../widgets/teacher_kit.dart';

/// الصفوف والمواد.
///
/// شاشة قراءة: الشعب مع نسبة الامتلاء وروستر كل شعبة، والمواد مع الصفوف
/// التي تُدرَّس فيها. الإنشاء والتعديل يبقيان على الويب حيث الشاشة أوسع.
class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  late int _tab = widget.initialTab;
  late Future<List<ClassRow>> _classes = context.read<Api>().listClasses();
  late Future<List<SubjectRow>> _subjects = context.read<Api>().listSubjects();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final tabs = [s.sectionsTab, s.subjectsTab];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _tab ? c.primarySoft : c.card,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: i == _tab ? c.primary : c.border,
                        ),
                      ),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: i == _tab ? c.primary : c.muted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          child: IndexedStack(
            index: _tab,
            sizing: StackFit.expand,
            children: [
              _ClassesTab(
                future: _classes,
                onRetry: () => setState(() {
                  _classes = context.read<Api>().listClasses();
                }),
              ),
              _SubjectsTab(
                future: _subjects,
                onRetry: () => setState(() {
                  _subjects = context.read<Api>().listSubjects();
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClassesTab extends StatelessWidget {
  const _ClassesTab({required this.future, required this.onRetry});

  // The same callback reloads after the office changes a section.

  final Future<List<ClassRow>> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<List<ClassRow>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (_, _) => const Skeleton(height: 96, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.cannotLoadSections,
            onRetry: onRetry,
          );
        }
        final rows = snapshot.data ?? const <ClassRow>[];
        final office = isBackOffice(context.watch<AppState>().role);
        final programs = {
          for (final r in rows)
            if ((r.program ?? '').isNotEmpty) r.program!,
        }.toList()..sort();
        final list = rows.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 40),
                  EmptyState(
                    icon: Icons.meeting_room_rounded,
                    title: s.noSectionsFound,
                  ),
                ],
              )
            : ListView.separated(
                padding: EdgeInsets.fromLTRB(18, 0, 18, office ? 92 : 22),
                itemCount: rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 11),
                itemBuilder: (context, i) => _ClassCard(
                  row: rows[i],
                  office: office,
                  programs: programs,
                  onChanged: onRetry,
                ),
              );
        if (!office) return list;
        return Stack(
          children: [
            Positioned.fill(child: list),
            Positioned(
              bottom: 18,
              left: 18,
              child: FilledButton.icon(
                onPressed: () async {
                  final saved = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ClassFormScreen(programs: programs),
                    ),
                  );
                  if (saved == true) onRetry();
                },
                icon: const Icon(Icons.add_rounded),
                label: Text(L('شعبة جديدة', 'New section').of(context)),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({
    required this.row,
    this.office = false,
    this.programs = const [],
    this.onChanged,
  });

  final ClassRow row;
  final bool office;
  final List<String> programs;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final left = row.seatsLeft;
    // شعبة ممتلئة أو تجاوزت السعة تحتاج انتباه الإدارة.
    final tone = left == null
        ? Tone.muted
        : (left <= 0 ? Tone.danger : (left <= 3 ? Tone.warm : Tone.success));

    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(15),
      onTap: () async {
        await showAppSheet<bool>(
          context,
          child: _RosterSheet(row: row, office: office, programs: programs),
        );
        // The office may have changed the list or the section itself.
        if (office) onChanged?.call();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
              Num(
                row.capacity > 0
                    ? '${row.students}/${row.capacity}'
                    : '${row.students}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: c.muted,
                ),
              ),
            ],
          ),
          if (row.homeroom != null && row.homeroom!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              s.homeroomTeacher(row.homeroom!),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
          if (row.capacity > 0) ...[
            const SizedBox(height: 10),
            Meter(value: row.fillRatio, color: c.tone(tone).$2, height: 7),
          ],
          if (row.subjects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              s.subjectsCount(row.subjects.length),
              style: TextStyle(fontSize: 11, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// روستر الشعبة، يُحمَّل عند الفتح فقط.
class _RosterSheet extends StatefulWidget {
  const _RosterSheet({
    required this.row,
    this.office = false,
    this.programs = const [],
  });

  final ClassRow row;
  final bool office;
  final List<String> programs;

  @override
  State<_RosterSheet> createState() => _RosterSheetState();
}

class _RosterSheetState extends State<_RosterSheet> {
  late Future<List<RosterStudent>> _future = _load();
  List<RosterStudent> _rows = const [];

  Future<List<RosterStudent>> _load() async =>
      _rows = await context.read<Api>().classStudents(widget.row.name);

  Future<void> _setRoster(List<String> ids) async {
    final res = await runAction(
      context,
      () => context.read<Api>().setClassStudents(widget.row.name, ids),
    );
    if (res != null && mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<void> _add() async {
    final p = await pickStudent(
      context,
      title: L(
        'إضافة طالب إلى ${widget.row.label}',
        'Add a pupil to ${widget.row.label}',
      ).of(context),
    );
    if (p == null || !mounted) return;
    if (_rows.any((r) => r.id == p.id)) {
      showAppToast(
        context,
        L('الطالب في الشعبة بالفعل', 'Already in this section').of(context),
      );
      return;
    }
    await _setRoster([..._rows.map((r) => r.id), p.id]);
  }

  Future<void> _remove(RosterStudent st) async {
    final ok = await confirmAction(
      context,
      title: L('إخراج ${st.name} من الشعبة؟', 'Remove ${st.name}?').of(context),
      confirm: L('إخراج', 'Remove').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    await _setRoster([
      for (final r in _rows)
        if (r.id != st.id) r.id,
    ]);
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ClassFormScreen(row: widget.row, programs: widget.programs),
      ),
    );
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: L('حذف الشعبة؟', 'Delete the section?').of(context),
      body: L(
        'لا تُحذف شعبة فيها طلاب — أخرجهم أولاً.',
        'A section with pupils cannot be deleted — remove them first.',
      ).of(context),
      confirm: L('حذف', 'Delete').of(context),
      danger: true,
    );
    if (!ok || !mounted) return;
    final res = await runAction(
      context,
      () => context.read<Api>().deleteClass(widget.row.name),
    );
    if (res != null && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: widget.row.label),
          if (widget.office)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.person_add_rounded, size: 18),
                  label: Text(L('إضافة طالب', 'Add a pupil').of(context)),
                ),
                OutlinedButton.icon(
                  onPressed: _edit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(L('تعديل الشعبة', 'Edit section').of(context)),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: c.danger),
                  onPressed: _delete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(L('حذف', 'Delete').of(context)),
                ),
              ],
            ),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<List<RosterStudent>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    error: snapshot.error,
                    title: s.cannotLoadRoster,
                  );
                }
                final rows = snapshot.data ?? const <RosterStudent>[];
                if (rows.isEmpty) {
                  return EmptyState(
                    icon: Icons.person_off_rounded,
                    title: s.noStudentsInSection,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final name = rows[i].name;
                    return AppCard(
                      radius: 14,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Monogram(monogram(name), size: 34, fontSize: 11),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: c.fg,
                              ),
                            ),
                          ),
                          if (rows[i].rollNumber != null)
                            Num(
                              '${rows[i].rollNumber}',
                              style: TextStyle(fontSize: 11.5, color: c.muted),
                            ),
                          if (widget.office)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: c.muted,
                              ),
                              onPressed: () => _remove(rows[i]),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectsTab extends StatelessWidget {
  const _SubjectsTab({required this.future, required this.onRetry});

  final Future<List<SubjectRow>> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return FutureBuilder<List<SubjectRow>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (_, _) => const Skeleton(height: 72, radius: 17),
          );
        }
        if (snapshot.hasError) {
          return ErrorView(
            error: snapshot.error,
            title: s.cannotLoadSubjects,
            onRetry: onRetry,
          );
        }
        final rows = snapshot.data ?? const <SubjectRow>[];
        if (rows.isEmpty) {
          return EmptyState(icon: Icons.menu_book_rounded, title: s.noSubjects);
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: 11),
          itemBuilder: (context, i) {
            final t = Strings.of(context);
            final s = rows[i];
            return AppCard(
              radius: 17,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      size: 19,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: c.fg,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          s.grades.isEmpty
                              ? (s.department ?? '')
                              : t.gradesCount(s.grades.length),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// A section created or edited: its name, grade and seats.
class ClassFormScreen extends StatefulWidget {
  const ClassFormScreen({super.key, this.row, this.programs = const []});

  final ClassRow? row;
  final List<String> programs;

  @override
  State<ClassFormScreen> createState() => _ClassFormScreenState();
}

class _ClassFormScreenState extends State<ClassFormScreen> {
  late final _name = TextEditingController(text: widget.row?.label ?? '');
  late final _capacity = TextEditingController(
    text: (widget.row?.capacity ?? 0) > 0 ? '${widget.row!.capacity}' : '',
  );
  late String? _program = widget.row?.program;
  // مربي الصف: معلم واحد للشعبة. يُضاف إلى معلمي الشعبة دون أن يُزال أحد.
  late String? _homeroom = widget.row?.homeroomId;
  late String? _homeroomName = widget.row?.homeroomId == null
      ? null
      : widget.row?.homeroom;
  bool _saving = false;

  Future<void> _pickHomeroom() async {
    final api = context.read<Api>();
    final picked = await showAppSheet<(String, String)>(
      context,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHeader(title: L('مربي الصف', 'Homeroom teacher').of(context)),
            Flexible(
              child: FutureBuilder<List<TeacherRow>>(
                future: api.listTeachers(),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.block_rounded),
                        title: Text(L('بدون', 'None').of(context)),
                        onTap: () => Navigator.of(context).pop(('', '')),
                      ),
                      for (final t in snap.data!)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.person_rounded),
                          title: Text(t.name),
                          selected: t.id == _homeroom,
                          onTap: () =>
                              Navigator.of(context).pop((t.id, t.name)),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _homeroom = picked.$1.isEmpty ? null : picked.$1;
      _homeroomName = picked.$1.isEmpty ? null : picked.$2;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || (_program ?? '').isEmpty) {
      showAppToast(
        context,
        L(
          'اسم الشعبة والصف مطلوبان',
          'A name and a grade are required',
        ).of(context),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await runAction(
      context,
      () => context.read<Api>().saveClass({
        if (widget.row != null) 'id': widget.row!.name,
        'student_group_name': _name.text.trim(),
        'program': _program,
        if (_capacity.text.trim().isNotEmpty)
          'max_strength': int.tryParse(_capacity.text.trim()) ?? 0,
        // Only when changed: a missing key leaves the homeroom as it is.
        if (_homeroom != widget.row?.homeroomId)
          'homeroom_instructor': _homeroom ?? '',
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return TeacherPage(
      title: widget.row == null
          ? L('شعبة جديدة', 'New section').of(context)
          : L('تعديل الشعبة', 'Edit section').of(context),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
        child: PrimaryButton(
          label: L('حفظ', 'Save').of(context),
          icon: Icons.check_rounded,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 26),
        children: [
          FieldLabel(L('اسم الشعبة', 'Section name').of(context)),
          AppTextField(
            controller: _name,
            hint: L('مثال: الصف السابع - أ', 'e.g. Grade 7 - A').of(context),
          ),
          FieldLabel(L('الصف', 'Grade').of(context)),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in {...widget.programs, ?_program})
                ChoiceChip(
                  label: Text(p),
                  selected: _program == p,
                  onSelected: (_) => setState(() => _program = p),
                ),
            ],
          ),
          FieldLabel(L('عدد المقاعد', 'Seats').of(context)),
          AppTextField(controller: _capacity, number: true),
          FieldLabel(L('مربي الصف', 'Homeroom teacher').of(context)),
          PickerBox(
            icon: Icons.person_pin_rounded,
            text: _homeroomName ?? L('غير محدد', 'Not set').of(context),
            placeholder: _homeroomName == null,
            onTap: _pickHomeroom,
          ),
          if (widget.row != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                L(
                  'تغيير الاسم ينقل معه الجدول والعلامات والتسجيل.',
                  'Renaming carries the timetable, marks and enrolment with it.',
                ).of(context),
                style: TextStyle(fontSize: 11.5, color: context.c.muted),
              ),
            ),
        ],
      ),
    );
  }
}
