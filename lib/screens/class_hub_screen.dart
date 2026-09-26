import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/teacher_api.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../state/app_state.dart';
import '../theme/nav.dart';
import '../theme/tokens.dart';
import '../widgets/class_picker.dart';
import '../widgets/kit.dart';
import '../widgets/teacher_kit.dart';
import 'shell.dart';
import '../widgets/bidi_text.dart';

extension ClassHubApi on Api {
  /// كل ما يمكن فعله من داخل شعبة، مع العدّادات:
  /// `{name, program, students, courses, connections, groups}`.
  Future<Map<String, dynamic>> classConnections(String group) async => asMap(
    await client.get<dynamic>('connections.for_class', {
      'student_group': group,
    }),
  );
}

/// مفتاح الرابط من الخادم ← شاشة التطبيق.
const _screens = <String, AppScreen>{
  'students': AppScreen.people,
  'timetable': AppScreen.schedule,
  'attendance': AppScreen.attendance,
  'gradebook': AppScreen.grades,
  'assessment-plan': AppScreen.grades,
  'record': AppScreen.marksRecord,
  'finals': AppScreen.finals,
  'quarter-results': AppScreen.quarterResults,
  'exams': AppScreen.exams,
  'assignments': AppScreen.assignments,
  'quizzes': AppScreen.quizzes,
  'resources': AppScreen.resources,
  'files': AppScreen.drive,
  'print-requests': AppScreen.printRequests,
  'mail': AppScreen.mail,
  'community': AppScreen.community,
  'gallery': AppScreen.gallery,
  'surveys': AppScreen.surveys,
  'behaviour': AppScreen.wellbeing,
  'evaluations': AppScreen.evaluations,
  'class-log': AppScreen.classLog,
  'activities': AppScreen.activities,
  'reports': AppScreen.reports,
};

/// أيقونات الخادم (أسماء lucide) ← أيقونات Material.
const _icons = <String, IconData>{
  'Users': Icons.groups_rounded,
  'BookOpen': Icons.menu_book_rounded,
  'CalendarDays': Icons.calendar_month_rounded,
  'ClipboardCheck': Icons.how_to_reg_rounded,
  'BookOpenCheck': Icons.grading_rounded,
  'Award': Icons.workspace_premium_rounded,
  'Layers': Icons.layers_rounded,
  'FileText': Icons.description_rounded,
  'FileSpreadsheet': Icons.event_note_rounded,
  'NotebookPen': Icons.edit_note_rounded,
  'FileQuestion': Icons.quiz_rounded,
  'BookMarked': Icons.bookmarks_rounded,
  'FolderOpen': Icons.folder_open_rounded,
  'Printer': Icons.print_rounded,
  'Mail': Icons.mail_rounded,
  'Users2': Icons.forum_rounded,
  'Images': Icons.photo_library_rounded,
  'ClipboardList': Icons.checklist_rounded,
  'ShieldAlert': Icons.shield_rounded,
  'Ticket': Icons.confirmation_number_rounded,
  'BarChart3': Icons.bar_chart_rounded,
};

/// شعب المعلّم: لكل شعبة صفّها وعدد طلابها وما يدرّسه فيها، وتفتح مركزها.
class TeacherClassesScreen extends StatefulWidget {
  const TeacherClassesScreen({super.key});

  @override
  State<TeacherClassesScreen> createState() => _TeacherClassesScreenState();
}

class _TeacherClassesScreenState extends State<TeacherClassesScreen> {
  late Future<List<Map<String, dynamic>>> _future = context
      .read<Api>()
      .teacherClasses();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return ErrorView(
            error: snap.error,
            title: L(
              'تعذّر تحميل الشعب',
              'Could not load sections',
            ).of(context),
            onRetry: () => setState(() {
              _future = context.read<Api>().teacherClasses();
            }),
          );
        }
        final rows = snap.data!;
        if (rows.isEmpty) {
          return EmptyState(
            icon: Icons.groups_rounded,
            title: L(
              'لا شعب مسندة إليك',
              'No sections assigned to you',
            ).of(context),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final r = rows[i];
            final name = r.str('student_group_name', r.str('name'));
            final homeroom =
                r.str('homeroom') == context.read<AppState>().session?.name;
            return AppCard(
              padding: const EdgeInsets.all(14),
              onTap: () => pushPage<void>(
                context,
                ClassHubScreen(group: r.str('name'), title: name),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.groups_rounded, color: c.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: c.fg,
                                ),
                              ),
                            ),
                            if (homeroom) ...[
                              const SizedBox(width: 6),
                              Pill(
                                L('مربّية الصف', 'Homeroom').of(context),
                                tone: Tone.warm,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          L(
                            '${r.str('program')} · ${r.integer('students')} طالباً',
                            '${r.str('program')} · ${r.integer('students')} pupils',
                          ).of(context),
                          style: TextStyle(fontSize: 11.5, color: c.muted),
                        ),
                        if (r.strs('taught_subjects').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              for (final s in r.strs('taught_subjects'))
                                Pill(s, tone: Tone.primary),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// مركز الشعبة: كل ما يُفعل داخلها مجمّعاً، وكل رابط يفتح شاشته على هذه
/// الشعبة مباشرة.
class ClassHubScreen extends StatefulWidget {
  const ClassHubScreen({super.key, required this.group, required this.title});

  final String group;
  final String title;

  @override
  State<ClassHubScreen> createState() => _ClassHubScreenState();
}

class _ClassHubScreenState extends State<ClassHubScreen> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().classConnections(widget.group);

  Future<void> _open(Map<String, dynamic> row) async {
    final screen = _screens[row.str('key')];
    if (screen == null) return;
    final role = context.read<AppState>().role;
    await pushPage<void>(
      context,
      TeacherPage(
        title: '${row.str('label')} — ${widget.title}',
        body: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ClassFocus(
            group: widget.group,
            child: buildAppScreen(screen, role, (_) {}),
          ),
        ),
      ),
    );
    // العدّادات قد تغيّرت (واجب جديد، منشور…).
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return TeacherPage(
      title: widget.title,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorView(
              error: snap.error,
              title: L('تعذّر عرض الروابط', 'Could not load').of(context),
              onRetry: () => setState(() {
                _future = _load();
              }),
            );
          }
          final d = snap.data!;
          final rows = d
              .objs('connections')
              .where((r) => _screens.containsKey(r.str('key')))
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (d.str('program').isNotEmpty)
                    Pill(d.str('program'), tone: Tone.muted),
                  Pill(
                    L(
                      '${d.integer('students')} طالباً',
                      '${d.integer('students')} pupils',
                    ).of(context),
                    tone: Tone.primary,
                  ),
                  for (final course in d.objs('courses'))
                    Pill(course.str('name'), tone: Tone.info),
                ],
              ),
              for (final group in d.strs('groups')) ...[
                if (rows.any((r) => r.str('group') == group)) ...[
                  SectionLabel(group),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Material(
                      color: Colors.transparent,
                      child: Column(
                        children: [
                          for (final (i, r)
                              in rows
                                  .where((r) => r.str('group') == group)
                                  .indexed) ...[
                            if (i > 0) Divider(height: 1, color: c.border),
                            ListTile(
                              onTap: () => _open(r),
                              leading: Icon(
                                _icons[r.str('icon')] ?? Icons.link_rounded,
                                color: c.primary,
                              ),
                              title: Text(
                                r.str('label'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.fg,
                                ),
                              ),
                              // العدد يُعرض حيث حُسب فقط: «0» معلومة، والفراغ لا.
                              subtitle: r['count'] == null
                                  ? null
                                  : Text(
                                      L(
                                        '${r.integer('count')} حالياً',
                                        '${r.integer('count')} now',
                                      ).of(context),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: c.muted,
                                      ),
                                    ),
                              trailing: r.flag('action')
                                  ? Pill(
                                      L('إضافة +', 'Add +').of(context),
                                      tone: Tone.success,
                                    )
                                  : Icon(
                                      Icons.chevron_right_rounded,
                                      color: c.muted,
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
