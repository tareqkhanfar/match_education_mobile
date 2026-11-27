import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../../api/api.dart';
import '../../l10n/strings.dart';
import '../../models/json.dart';
import '../../state/app_state.dart';
import '../../theme/nav.dart';
import '../../theme/tokens.dart';
import '../../widgets/bidi_text.dart';
import '../../widgets/kit.dart';
import '../../widgets/teacher_kit.dart';

/// «من أنا هنا» لأدوار الطاقم: الدور، وللمشرف شعبه.
extension RolesApi on Api {
  Future<Map<String, dynamic>> myScope() async =>
      asMap(await client.get<dynamic>('roles.my_scope', const {}));
}

/// The supervisor's front page: the sections they watch, grouped by grade,
/// each a tap away from attendance, marks and the timetable. Everything behind
/// it is read-only, and the server narrows every screen to these sections.
class SupervisorHome extends StatefulWidget {
  const SupervisorHome({super.key, required this.onNavigate});

  final ValueChanged<AppScreen?> onNavigate;

  @override
  State<SupervisorHome> createState() => _SupervisorHomeState();
}

class _SupervisorHomeState extends State<SupervisorHome> {
  late Future<Map<String, dynamic>> _future = context.read<Api>().myScope();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    return RefreshIndicator(
      onRefresh: () async {
        setState(() => _future = context.read<Api>().myScope());
        await _future.catchError((_) => <String, dynamic>{});
      },
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(18),
              children: const [
                Skeleton(height: 90),
                SizedBox(height: 12),
                Skeleton(height: 160),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                ErrorView(
                  error: snap.error,
                  title: L(
                    'تعذّر تحميل شعبك',
                    'Could not load your sections',
                  ).of(context),
                  onRetry: () =>
                      setState(() => _future = context.read<Api>().myScope()),
                ),
              ],
            );
          }
          final sections = (snap.data ?? const <String, dynamic>{}).objs(
            'sections',
          );
          final pupils = sections.fold<int>(
            0,
            (n, s) => n + s.integer('students'),
          );
          final grades = <String, List<Map<String, dynamic>>>{};
          for (final s in sections) {
            grades.putIfAbsent(s.str('program', '—'), () => []).add(s);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      value: '${sections.length}',
                      label: L('شعبة', 'Sections').of(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      value: '$pupils',
                      label: L('طالب', 'Students').of(context),
                      tone: Tone.success,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      value: '${grades.length}',
                      label: L('صف', 'Grades').of(context),
                      tone: Tone.info,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // تقارير المتابعة: من حضّر ومن أدخل علاماته في شعب الإشراف.
              AppCard(
                onTap: () => widget.onNavigate(AppScreen.leadershipReports),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.insights_rounded, color: c.primary, size: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            L('تقارير المتابعة', 'Follow-up reports').of(context),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: c.fg,
                            ),
                          ),
                          Text(
                            L(
                              'التحضير والعلامات ونشاط المعلمين، والطلاب الذين يحتاجون دعماً',
                              'Preparation, marks, teacher activity, pupils at risk',
                            ).of(context),
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      context.isArabic
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      color: c.muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (sections.isEmpty)
                EmptyState(
                  icon: Icons.school_outlined,
                  title: L(
                    'لم تُحدَّد لك شعب بعد',
                    'No sections assigned yet',
                  ).of(context),
                  subtitle: L(
                    'يحدّد المدير الصفوف والشعب التي تشرف عليها من ملفك في «الطاقم الإداري».',
                    'The principal sets the grades and sections you supervise.',
                  ).of(context),
                )
              else
                for (final entry in grades.entries) ...[
                  CardHeader(title: entry.key),
                  const SizedBox(height: 8),
                  for (final s in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.str('label'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Pill(
                                  L(
                                    '${s.integer('students')} طالب',
                                    '${s.integer('students')} students',
                                  ).of(context),
                                  tone: Tone.muted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.str('homeroom').isEmpty
                                  ? L(
                                      'بلا مربي صف',
                                      'No class teacher',
                                    ).of(context)
                                  : '${L('مربي الصف', 'Class teacher').of(context)}: ${s.str('homeroom')}',
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final (screen, label, icon) in [
                                  (
                                    AppScreen.attendance,
                                    L('الحضور', 'Attendance'),
                                    Icons.how_to_reg_rounded,
                                  ),
                                  (
                                    AppScreen.grades,
                                    L('العلامات', 'Marks'),
                                    Icons.grade_rounded,
                                  ),
                                  (
                                    AppScreen.schedule,
                                    L('الجدول', 'Timetable'),
                                    Icons.calendar_month_rounded,
                                  ),
                                  (
                                    AppScreen.people,
                                    L('الطلاب', 'Students'),
                                    Icons.groups_rounded,
                                  ),
                                ])
                                  ToolButton(
                                    icon: icon,
                                    label: label.of(context),
                                    onTap: () => widget.onNavigate(screen),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              if (app.session?.readOnly == true) ...[
                const SizedBox(height: 6),
                Text(
                  L(
                    'هذا الحساب للاطلاع: يعرض شعبك ولا يحفظ أي تعديل.',
                    'This account reads only: it shows your sections and saves nothing.',
                  ).of(context),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The nurse's front page: their tools in reach. The health file itself is
/// web-only in the app's store build, so it is pointed at rather than opened.
class NurseHome extends StatelessWidget {
  const NurseHome({super.key, required this.onNavigate});

  final ValueChanged<AppScreen?> onNavigate;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.c;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        AppCard(
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: c.tone(Tone.danger).$1,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.medical_services_rounded,
                  color: c.tone(Tone.danger).$2,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.session?.roleLabel.isNotEmpty == true
                          ? app.session!.roleLabel
                          : L('التمريض', 'Nursing').of(context),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      L(
                        'نماذج التمريض والحضور والغياب والمراسلات. الملف الصحي وزيارات العيادة وتقاريرها من نسخة الويب.',
                        'Nursing forms, attendance and mail. Health files, clinic visits and their reports are on the web.',
                      ).of(context),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final (screen, label, icon) in [
          (
            AppScreen.specialistForms,
            L('نماذج التمريض', 'Nursing forms'),
            Icons.assignment_rounded,
          ),
          (
            AppScreen.attendance,
            L('الحضور والغياب', 'Attendance'),
            Icons.how_to_reg_rounded,
          ),
          (AppScreen.mail, L('المراسلات', 'Mail'), Icons.mail_rounded),
          (
            AppScreen.calendar,
            L('التقويم الدراسي', 'School calendar'),
            Icons.event_rounded,
          ),
          (
            AppScreen.community,
            L('مجتمع المدرسة', 'Community'),
            Icons.groups_2_rounded,
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              onTap: () => onNavigate(screen),
              child: Row(
                children: [
                  Icon(icon, color: c.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label.of(context),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, color: c.muted),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
