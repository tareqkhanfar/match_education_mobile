import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/paged_list.dart';

/// الطلاب والمعلمون وأولياء الأمور.
///
/// تبويب واحد لكل نوع، وكل قائمة مقسّمة صفحات مع بحث. المعلم يرى الطلاب
/// والمواد فقط؛ قوائم أولياء الأمور مقصورة على الإدارة (يفرضه الباك اند).
class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  late int _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final role = context.watch<AppState>().role;
    final backOffice = isBackOffice(role);

    // المعلم لا يملك صلاحية قوائم المعلمين وأولياء الأمور.
    final tabs = <String>[
      s.students,
      if (backOffice) s.teachers,
      if (backOffice) s.guardians,
    ];
    final index = _tab.clamp(0, tabs.length - 1);

    return Column(
      children: [
        if (tabs.length > 1) ...[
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
                          color: i == index ? c.primarySoft : c.card,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: i == index ? c.primary : c.border,
                          ),
                        ),
                        child: Text(
                          tabs[i],
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: i == index ? c.primary : c.muted,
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
        ],
        Expanded(
          child: IndexedStack(
            index: index,
            sizing: StackFit.expand,
            children: [
              const _StudentsList(),
              if (backOffice) const _TeachersList(),
              if (backOffice) const _GuardiansList(),
            ],
          ),
        ),
      ],
    );
  }
}

class _StudentsList extends StatefulWidget {
  const _StudentsList();

  @override
  State<_StudentsList> createState() => _StudentsListState();
}

class _StudentsListState extends State<_StudentsList> {
  /// خيارات الترشيح تُحسب من السجلات الموجودة، فنقرأها من الباك اند بدل
  /// تثبيت قائمة صفوف قد لا تطابق هذه المدرسة.
  late final Future<Map<String, dynamic>> _options = context
      .read<Api>()
      .studentFilterOptions();

  GlobalKey<PagedListState<StudentRow>> _listKey = GlobalKey();
  String? _grade;

  void _setGrade(String? g) {
    if (g == _grade) return;
    setState(() {
      _grade = g;
      // مفتاح جديد ⇒ تبدأ القائمة من الصفحة الأولى بالفلتر الجديد.
      _listKey = GlobalKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final api = context.read<Api>();
    return PagedList<StudentRow>(
      key: _listKey,
      searchHint: s.searchStudents,
      emptyTitle: s.noStudents,
      errorTitle: s.cannotLoadStudents,
      header: FutureBuilder<Map<String, dynamic>>(
        future: _options,
        builder: (context, snapshot) {
          final grades = ((snapshot.data?['grades'] as List?) ?? const [])
              .cast<String>();
          // لا شريط ترشيح قبل وصول الخيارات، ولا حين لا توجد صفوف.
          if (grades.isEmpty) return const SizedBox.shrink();
          return SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: grades.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, i) {
                final value = i == 0 ? null : grades[i - 1];
                final label = i == 0 ? s.allGrades : grades[i - 1];
                final active = value == _grade;
                return GestureDetector(
                  onTap: () => _setGrade(value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? c.primary : c.card,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: active ? c.primary : c.border),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : c.fg,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
      fetch: (page, search) =>
          api.listStudents(page: page, search: search, program: _grade),
      itemBuilder: (context, s) => _StudentCard(student: s),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student});

  final StudentRow student;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 17,
      padding: const EdgeInsets.all(14),
      onTap: () =>
          showAppSheet<void>(context, child: _StudentSheet(student: student)),
      child: Row(
        children: [
          Monogram(student.initials, size: 42, fontSize: 13),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  student.name,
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
                  student.classLabel.isEmpty ? student.id : student.classLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // المتبقّي من الرسوم هو أكثر ما تبحث عنه السكرتارية في السجل.
          if (student.feeOutstanding > 0)
            Pill(money(student.feeOutstanding), tone: Tone.danger)
          else if (!student.active)
            Pill(s.inactive, tone: Tone.muted),
        ],
      ),
    );
  }
}

/// ملف الطالب: يُحمَّل عند الفتح فقط.
class _StudentSheet extends StatefulWidget {
  const _StudentSheet({required this.student});

  final StudentRow student;

  @override
  State<_StudentSheet> createState() => _StudentSheetState();
}

class _StudentSheetState extends State<_StudentSheet> {
  late final Future<Map<String, dynamic>> _future = context
      .read<Api>()
      .getStudent(widget.student.id);

  @override
  Widget build(BuildContext context) {
    final t = Strings.of(context);
    final c = context.c;
    final s = widget.student;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: s.name),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: t.attendance,
                  value: '${s.attendanceRate.round()}%',
                  tone: s.attendanceRate >= 90 ? Tone.success : Tone.warm,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _Stat(
                  label: t.average,
                  value: '${s.average.round()}%',
                  tone: Tone.primary,
                ),
              ),
              // الرسوم شأن الإدارة والأسرة؛ المعلّم يفتح الطالب ليدرّسه.
              if (context.read<AppState>().role != Role.teacher) ...[
                const SizedBox(width: 9),
                Expanded(
                  child: _Stat(
                    label: t.remaining,
                    value: money(s.feeOutstanding),
                    tone: s.feeOutstanding > 0 ? Tone.danger : Tone.success,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Flexible(
            child: FutureBuilder<Map<String, dynamic>>(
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
                    title: t.cannotLoadProfile,
                  );
                }
                final data = snapshot.data ?? const <String, dynamic>{};
                final profile =
                    data['profile'] as Map<String, dynamic>? ?? const {};
                final guardians = (data['guardians'] as List?) ?? const [];
                return ListView(
                  shrinkWrap: true,
                  children: [
                    _Field(label: t.studentNumber, value: s.id),
                    if (s.classLabel.isNotEmpty)
                      _Field(label: t.grade, value: s.classLabel),
                    if ((profile['birthDate'] as String?)?.isNotEmpty ?? false)
                      _Field(
                        label: t.birthDate,
                        value: profile['birthDate'] as String,
                      ),
                    if (s.email != null && s.email!.isNotEmpty)
                      _Field(label: t.email, value: s.email!),
                    if (s.phone != null && s.phone!.isNotEmpty)
                      _Field(label: t.phone, value: s.phone!),
                    if (guardians.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        t.guardiansOf,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: c.muted,
                        ),
                      ),
                      const SizedBox(height: 9),
                      for (final g in guardians.cast<Map<String, dynamic>>())
                        Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: AppCard(
                            radius: 14,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                Monogram(
                                  monogram((g['name'] ?? '') as String),
                                  size: 34,
                                  fontSize: 11,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        (g['name'] ?? '') as String,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: c.fg,
                                        ),
                                      ),
                                      if (g['relation'] != null)
                                        Text(
                                          '${g['relation']}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: c.muted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (g['phone'] != null)
                                  Num(
                                    '${g['phone']}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.tone});

  final String label;
  final String value;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Num(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          const SizedBox(height: 3),
          Text(label, style: TextStyle(fontSize: 10.5, color: c.muted)),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeachersList extends StatelessWidget {
  const _TeachersList();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = context.read<Api>();
    final c = context.c;
    return PagedList<TeacherRow>(
      searchHint: s.searchTeacher,
      emptyTitle: s.noTeachers,
      errorTitle: s.cannotLoadTeachers,
      // النقطة تعيد القائمة كاملة بلا ترقيم، فنعرضها صفحةً واحدة.
      fetch: (page, search) async {
        if (page > 1) return (items: <TeacherRow>[], total: 0);
        final rows = await api.listTeachers(search: search);
        return (items: rows, total: rows.length);
      },
      itemBuilder: (context, t) => AppCard(
        radius: 17,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Monogram(t.initials, size: 42, fontSize: 13),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.name,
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
                    t.classes.isEmpty
                        ? (t.department ?? s.noSections)
                        : s.sectionsCount(t.classes.length),
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
            ),
            if (!t.isActive) Pill(s.inactive, tone: Tone.muted),
          ],
        ),
      ),
    );
  }
}

class _GuardiansList extends StatelessWidget {
  const _GuardiansList();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = context.read<Api>();
    final c = context.c;
    return PagedList<GuardianRow>(
      searchHint: s.searchGuardian,
      emptyTitle: s.noGuardians,
      errorTitle: s.cannotLoadGuardians,
      fetch: (page, search) => api.listGuardians(page: page, search: search),
      itemBuilder: (context, g) => AppCard(
        radius: 17,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Monogram(g.initials, size: 42, fontSize: 13),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    g.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (g.childrenCount > 0)
                        Num(
                          s.childrenCount(g.childrenCount),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      if (g.phone != null && g.phone!.isNotEmpty) ...[
                        if (g.childrenCount > 0)
                          Text(' · ', style: TextStyle(color: c.muted)),
                        Num(
                          g.phone!,
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            // وجود حساب دخول يحدّد ما إذا كان ولي الأمر يستطيع استخدام
            // التطبيق أصلاً — معلومة تبحث عنها السكرتارية كثيراً.
            if (!g.hasLogin) Pill(s.noAccount, tone: Tone.warm),
          ],
        ),
      ),
    );
  }
}
