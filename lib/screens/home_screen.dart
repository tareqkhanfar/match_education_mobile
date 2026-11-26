import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/nav.dart';
import 'rewards_screen.dart';
import 'staff/leadership_reports_screen.dart';
import 'staff/staff_role_home.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/bidi_text.dart';

/// Home — the prototype's variant A ("نسخة أ · بطاقات"): a 2×2 KPI grid, a
/// scrolling row of quick actions, the day timeline, then "يحتاج انتباهك".
///
/// All five roles share this layout; what differs is the payload, which the
/// backend already shapes per persona in `dashboard.summary`.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onNavigate});

  final ValueChanged<AppScreen?> onNavigate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<Map<String, dynamic>> _future;
  String? _loadedForChild;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A guardian switching child must reload the whole dashboard.
    final active = context.watch<AppState>().activeChild;
    if (_loadedForChild != active) {
      _loadedForChild = active;
      _future = _load();
    }
  }

  Future<Map<String, dynamic>> _load() async {
    final app = context.read<AppState>();
    final api = context.read<Api>();
    // المشرف والممرض لهما شاشتهما (staff_role_home)؛ لوحة الإدارة ليست لهما.
    final staff = app.session?.staffRole;
    if (staff == StaffRole.supervisor || staff == StaffRole.nurse) return {};
    // A guardian's home is one child's overview; every other persona gets the
    // role-shaped summary.
    final data = app.role == Role.parent && app.activeChild != null
        ? await api.childOverview(app.activeChild!)
        : await api.summary();

    // الاستبيانات الإلزامية تُعرض ضمن "يحتاج انتباهك". فشلها لا يمنع الصفحة.
    if (app.role != Role.admin && app.role != Role.secretary) {
      try {
        final pending = await api.pendingSurveys();
        if (pending.isNotEmpty) {
          data['_pending_surveys'] = pending.length;
        }
      } catch (_) {}
    }
    return data;
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    await _future.catchError((_) => <String, dynamic>{});
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final app = context.watch<AppState>();
    final role = app.role;
    switch (app.session?.staffRole) {
      case StaffRole.supervisor:
        return SupervisorHome(onNavigate: widget.onNavigate);
      case StaffRole.nurse:
        return NurseHome(onNavigate: widget.onNavigate);
      default:
        break;
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _HomeSkeleton();
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: [
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: s.cannotLoadPage,
                  subtitle: error is ApiError
                      ? error.displayIn(context.isArabic)
                      : s.checkServer,
                  onRetry: _refresh,
                ),
              ],
            );
          }

          final data = snapshot.data ?? const <String, dynamic>{};
          final model = HomeModel.from(role, data, app, s);

          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            children: [
              if (app.children.length > 1) ...[
                _ChildSwitcher(app: app),
                const SizedBox(height: 14),
              ],
              // نائب المدير: قائد المعلمين، يبدأ بملخص القيادة.
              if (app.session?.staffRole == StaffRole.vicePrincipal) ...[
                LeadershipSummaryCard(
                  onOpen: () => widget.onNavigate(AppScreen.leadershipReports),
                ),
                const SizedBox(height: 14),
              ],
              if (role == Role.student || role == Role.parent) ...[
                _Greeting(
                  name: app.session?.name ?? '',
                  role: role,
                  slots: model.schedule,
                ),
                const SizedBox(height: 14),
                RewardsHomeCard(
                  onOpen: () => widget.onNavigate(AppScreen.rewards),
                ),
              ],
              if (role == Role.teacher && (app.session?.rewards ?? false)) ...[
                _ClassModeCard(
                  onOpen: () => widget.onNavigate(AppScreen.classMode),
                ),
                const SizedBox(height: 14),
              ],
              if (model.kpis.isNotEmpty) ...[
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 11,
                  crossAxisSpacing: 11,
                  childAspectRatio: 1.42,
                  children: [
                    for (final kpi in model.kpis)
                      KpiCard(
                        label: kpi.label,
                        value: kpi.value,
                        note: kpi.note,
                        icon: kpi.icon,
                        tone: kpi.tone,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              _QuickActions(role: role, onNavigate: widget.onNavigate),
              const SizedBox(height: 14),
              _TimelineCard(
                title: timelineTitle(role).of(context),
                slots: model.schedule,
                onSeeAll: () => widget.onNavigate(AppScreen.schedule),
              ),
              if (model.attention.isNotEmpty) ...[
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.needsAttention,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: context.c.fg,
                        ),
                      ),
                      const SizedBox(height: 11),
                      for (var i = 0; i < model.attention.length; i++) ...[
                        if (i > 0) const SizedBox(height: 9),
                        AttentionRow(
                          title: model.attention[i].title,
                          subtitle: model.attention[i].subtitle,
                          icon: model.attention[i].icon,
                          tone: model.attention[i].tone,
                          onTap: () =>
                              widget.onNavigate(model.attention[i].target),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (model.announcements.isNotEmpty) ...[
                const SizedBox(height: 14),
                _Announcements(items: model.announcements),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The guardian's child picker. Without one choice held here, each screen
/// would show whichever child it happened to load first.
/// The way into «الحصة الذكية» from the teacher's home (التحفيز add-on).
class _ClassModeCard extends StatelessWidget {
  const _ClassModeCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ar = context.isArabic;
    return AppCard(
      onTap: onOpen,
      color: c.primary,
      borderColor: c.primary,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'الحصة الذكية' : 'Smart lesson',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                Text(
                  ar
                      ? 'شجّع طلاب حصتك الآن بكبسة'
                      : 'Encourage the pupils in your lesson with a tap',
                  style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                ),
              ],
            ),
          ),
          Icon(
            ar ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            color: Colors.white,
          ),
        ],
      ),
    );
  }
}

class _ChildSwitcher extends StatelessWidget {
  const _ChildSwitcher({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: app.children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final child = app.children[i];
          final active = child.id == app.activeChild;
          return GestureDetector(
            onTap: () => app.setActiveChild(child.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? c.primary : c.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: active ? c.primary : c.border),
              ),
              child: Text(
                child.name,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : c.fg,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.role, required this.onNavigate});

  final Role role;
  final ValueChanged<AppScreen?> onNavigate;

  /// الإجراءات السريعة لكل دور.
  ///
  /// دالّة لا ثابتاً، لأن التسميات تُحلّ وفق لغة الشاشة الحالية.
  static Map<Role, List<(String, IconData, AppScreen?)>> _actionsFor(
    Strings s,
  ) => {
    Role.student: [
      (s.submitWork, Icons.upload_file_rounded, AppScreen.assignments),
      (s.myTimetable, Icons.calendar_month_rounded, AppScreen.schedule),
      (s.myQuizzes, Icons.quiz_rounded, AppScreen.quizzes),
      (s.myGrades, Icons.grade_rounded, AppScreen.grades),
      (s.myMessages, Icons.chat_rounded, AppScreen.chat),
      (s.subjectResources, Icons.menu_book_rounded, null),
    ],
    Role.parent: [
      (s.payFees, Icons.credit_card_rounded, AppScreen.fees),
      (s.attendance, Icons.how_to_reg_rounded, AppScreen.attendance),
      (s.grades, Icons.grade_rounded, AppScreen.grades),
      (s.messageTeacher, Icons.chat_rounded, AppScreen.chat),
      (s.bus, Icons.directions_bus_rounded, null),
      (s.alerts, Icons.warning_rounded, AppScreen.alerts),
    ],
    Role.teacher: [
      (s.takeAttendance, Icons.how_to_reg_rounded, AppScreen.attendance),
      (s.enterGrades, Icons.grade_rounded, AppScreen.grades),
      (s.newAssignment, Icons.post_add_rounded, AppScreen.assignments),
      (s.myTimetable, Icons.calendar_month_rounded, AppScreen.schedule),
      (s.messagesShort, Icons.chat_rounded, AppScreen.chat),
    ],
    Role.admin: [
      (s.reportsShort, Icons.analytics_rounded, AppScreen.reports),
      (s.newAnnouncement, Icons.campaign_rounded, AppScreen.chat),
      (s.alerts, Icons.warning_rounded, AppScreen.alerts),
      (s.studentsShort, Icons.groups_rounded, null),
      (s.feesShort, Icons.payments_rounded, AppScreen.fees),
      (s.settingsShort, Icons.settings_rounded, null),
    ],
    Role.secretary: [
      (s.collectFees, Icons.point_of_sale_rounded, AppScreen.fees),
      (s.newApplication, Icons.person_add_rounded, null),
      (s.issueDocument, Icons.description_rounded, null),
      (s.absenceAlert, Icons.warning_rounded, AppScreen.alerts),
      (s.messagesShort, Icons.chat_rounded, AppScreen.chat),
      (s.studentsShort, Icons.groups_rounded, null),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    final actions = _actionsFor(s)[role] ?? const [];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: actions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (context, i) {
          final (label, icon, target) = actions[i];
          return Material(
            color: c.card,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: () => onNavigate(target),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: c.primary),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({
    required this.title,
    required this.slots,
    required this.onSeeAll,
  });

  final String title;
  final List<ScheduleSlot> slots;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: CardHeader(
              title: title,
              actionLabel: s.fullTimetable,
              onAction: onSeeAll,
            ),
          ),
          Divider(height: 1, color: c.border),
          if (slots.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Text(
                s.noLessonsToday,
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
            )
          else
            for (var i = 0; i < slots.length; i++)
              _TimelineRow(slot: slots[i], last: i == slots.length - 1),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.slot, required this.last});

  final ScheduleSlot slot;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final status = lessonStatus(slot, Strings.of(context));
    final (_, fg) = c.tone(status.tone);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Num(
              slot.start,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Container(
            width: 3,
            height: 34,
            decoration: BoxDecoration(
              color: fg,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  slot.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                    decoration: slot.cancelled
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                if (slot.meta.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    slot.meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Pill(status.label, tone: status.tone),
        ],
      ),
    );
  }
}

/// Where a lesson sits relative to now — the prototype hardcodes
/// "منتهية / الآن / قادمة"; here it is derived from the clock.
({String label, Tone tone}) lessonStatus(ScheduleSlot slot, Strings s) {
  if (slot.cancelled) return (label: s.cancelled, tone: Tone.danger);

  final now = DateTime.now();
  final minutes = now.hour * 60 + now.minute;
  int? parse(String value) {
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  final start = parse(slot.fromTime);
  final end = parse(slot.toTime);
  if (start == null || end == null) return (label: s.upcoming, tone: Tone.info);
  if (minutes >= end) return (label: s.finished, tone: Tone.muted);
  if (minutes >= start) return (label: s.now, tone: Tone.primary);
  return (label: s.upcoming, tone: Tone.info);
}

class _Announcements extends StatelessWidget {
  const _Announcements({required this.items});

  final List<AnnouncementRow> items;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.announcements,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 11),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: c.warmSoft,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.campaign_rounded, size: 18, color: c.warmFg),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          items[i].title,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: c.warmFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (items[i].plainBody.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(
                      items[i].plainBody,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.7,
                        color: c.warmFg,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
    children: const [
      Row(
        children: [
          Expanded(child: Skeleton(height: 104, radius: 19)),
          SizedBox(width: 11),
          Expanded(child: Skeleton(height: 104, radius: 19)),
        ],
      ),
      SizedBox(height: 11),
      Row(
        children: [
          Expanded(child: Skeleton(height: 104, radius: 19)),
          SizedBox(width: 11),
          Expanded(child: Skeleton(height: 104, radius: 19)),
        ],
      ),
      SizedBox(height: 14),
      Skeleton(height: 44, radius: 14),
      SizedBox(height: 14),
      Skeleton(height: 220, radius: 20),
    ],
  );
}

// ---------------------------------------------------------------- view model

class KpiItem {
  const KpiItem(this.label, this.value, this.note, this.icon, this.tone);
  final String label;
  final String value;
  final String note;
  final IconData icon;
  final Tone tone;
}

class AttentionItem {
  const AttentionItem(
    this.title,
    this.subtitle,
    this.icon,
    this.tone,
    this.target,
  );
  final String title;
  final String subtitle;
  final IconData icon;
  final Tone tone;
  final AppScreen? target;
}

/// Maps each role's `dashboard.summary` payload onto the prototype's home
/// layout: four KPI tiles, a timeline and the "needs your attention" list.
class HomeModel {
  HomeModel({
    required this.kpis,
    required this.schedule,
    required this.attention,
    required this.announcements,
  });

  final List<KpiItem> kpis;
  final List<ScheduleSlot> schedule;
  final List<AttentionItem> attention;
  final List<AnnouncementRow> announcements;

  static HomeModel from(
    Role role,
    Map<String, dynamic> data,
    AppState app,
    Strings s,
  ) {
    final kpi = data['kpi'] as Map<String, dynamic>? ?? const {};
    final schedule =
        (data['today_schedule'] as List?)
            ?.map((e) => ScheduleSlot.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const <ScheduleSlot>[];
    final announcements =
        (data['announcements'] as List?)
            ?.map((e) => AnnouncementRow.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const <AnnouncementRow>[];

    num n(String key) => (kpi[key] as num?) ?? 0;
    String pct(String key) => '${n(key).round()}%';

    final kpis = switch (role) {
      // الطالب وولي الأمر بلا بطاقات أرقام. أربعة أرقام في صدر الشاشة —
      // المعدل ونسبة الحضور والواجبات المتأخّرة والرسوم المتبقية — تجعل أول
      // ما يراه الطالب كل صباح حكماً على نفسه، وأول ما يراه وليّ الأمر
      // مطالبةً مالية. ما يحتاجانه فعلاً هو يومهما: الحصة القادمة، وما
      // يستحقّ الانتباه، وأخبار المدرسة. والأرقام كلها باقية في شاشاتها.
      Role.student || Role.parent => const <KpiItem>[],
      Role.teacher => [
        KpiItem(
          s.myClasses,
          '${n('classes').round()}',
          s.sectionUnit,
          Icons.school_rounded,
          Tone.primary,
        ),
        KpiItem(
          s.myStudents,
          '${n('students').round()}',
          s.inMyClasses,
          Icons.groups_rounded,
          Tone.info,
        ),
        KpiItem(
          s.attendanceToday,
          pct('attendance_today'),
          s.fromMyClasses,
          Icons.how_to_reg_rounded,
          Tone.success,
        ),
        KpiItem(
          s.toGrade,
          '${n('pending_grading').round()}',
          s.awaitingYou,
          Icons.assignment_rounded,
          Tone.warm,
        ),
      ],
      Role.admin || Role.secretary => [
        KpiItem(
          s.studentCount,
          '${n('students').round()}',
          s.schoolWide,
          Icons.groups_rounded,
          Tone.primary,
        ),
        KpiItem(
          s.teachers,
          '${n('teachers').round()}',
          s.teachingStaff,
          Icons.school_rounded,
          Tone.info,
        ),
        KpiItem(
          s.attendanceToday,
          pct('attendance_today'),
          s.schoolWide,
          Icons.how_to_reg_rounded,
          Tone.success,
        ),
        KpiItem(
          s.sections,
          '${n('classes').round()}',
          s.sectionUnit,
          Icons.meeting_room_rounded,
          Tone.warm,
        ),
      ],
    };

    // "يحتاج انتباهك" is derived from the same payload rather than invented:
    // only genuine outstanding items appear.
    final attention = <AttentionItem>[];

    final pendingSurveys = (data['_pending_surveys'] as num?)?.toInt() ?? 0;
    if (pendingSurveys > 0) {
      attention.add(
        AttentionItem(
          s.surveyAwaitingYou,
          s.surveysPending(pendingSurveys),
          Icons.poll_rounded,
          Tone.info,
          AppScreen.surveys,
        ),
      );
    }
    if (role == Role.student || role == Role.parent) {
      final pending = n('pending_assignments').round();
      if (pending > 0) {
        attention.add(
          AttentionItem(
            s.assignmentsAwaiting,
            s.assignmentsDue(pending),
            Icons.assignment_late_rounded,
            Tone.warm,
            AppScreen.assignments,
          ),
        );
      }
      final fees = n('outstanding_fees');
      if (fees > 0) {
        attention.add(
          AttentionItem(
            s.outstandingFees,
            s.amountOutstanding(money(fees)),
            Icons.payments_rounded,
            Tone.danger,
            AppScreen.fees,
          ),
        );
      }
      final rate = n('attendance_rate');
      if (rate > 0 && rate < 90) {
        attention.add(
          AttentionItem(
            s.lowAttendance,
            s.percentThisTerm(rate.round()),
            Icons.warning_rounded,
            Tone.danger,
            AppScreen.attendance,
          ),
        );
      }
    } else if (role == Role.teacher) {
      final grading = n('pending_grading').round();
      if (grading > 0) {
        attention.add(
          AttentionItem(
            s.submissionsAwaitingGrading,
            s.submissionsToGrade(grading),
            Icons.assignment_rounded,
            Tone.warm,
            AppScreen.assignments,
          ),
        );
      }
      if (schedule.isNotEmpty) {
        attention.add(
          AttentionItem(
            s.takeLessonAttendance,
            s.lessonsToday(schedule.length),
            Icons.how_to_reg_rounded,
            Tone.info,
            AppScreen.attendance,
          ),
        );
      }
    } else {
      final today = n('attendance_today');
      if (today > 0 && today < 95) {
        attention.add(
          AttentionItem(
            s.attendanceBelowAverage,
            s.percentSchoolWide(today.round()),
            Icons.how_to_reg_rounded,
            Tone.danger,
            AppScreen.reports,
          ),
        );
      }
      attention.add(
        AttentionItem(
          s.followUpFees,
          s.overdueInvoices,
          Icons.payments_rounded,
          Tone.warm,
          AppScreen.fees,
        ),
      );
    }

    return HomeModel(
      kpis: kpis,
      schedule: schedule,
      attention: attention,
      announcements: announcements,
    );
  }
}

/// ترحيب اليوم: من أنت، وما الذي ينتظرك الآن.
///
/// حلّ محلّ أربع بطاقات أرقام. الرقم يقول للطالب "معدلك ٦٢٪" كل صباح؛ هذا
/// السطر يقول له "حصتك القادمة: الأحياء، ٩:٤٠" — وهو ما يفيده في اللحظة.
class _Greeting extends StatelessWidget {
  const _Greeting({
    required this.name,
    required this.role,
    required this.slots,
  });

  final String name;
  final Role role;
  final List<ScheduleSlot> slots;

  /// الاسم الأول وحده: "صباح الخير، محمد أحمد كراكرة" تحيّة موظّف رسمي.
  String get _firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? '' : parts.first;
  }

  /// أول حصة لم تنتهِ بعد. الأوقات تصل "HH:mm:ss" فالمقارنة النصّية صحيحة
  /// ما دامت الخانات مصفوفة، وهي كذلك دائماً من الخادم.
  ScheduleSlot? _next() {
    final now = TimeOfDay.now();
    final clock =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
    for (final slot in slots) {
      if (slot.cancelled) continue;
      final end = slot.toTime.length >= 5 ? slot.toTime.substring(0, 5) : '';
      if (end.isEmpty || end.compareTo(clock) >= 0) return slot;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final hour = DateTime.now().hour;
    final hello = hour < 12
        ? s.goodMorning
        : (hour < 17 ? s.goodAfternoon : s.goodEvening);

    final next = _next();
    final String line;
    final IconData icon;
    if (slots.isEmpty) {
      line = s.dayFree;
      icon = Icons.weekend_rounded;
    } else if (next == null) {
      line = s.noMoreLessons;
      icon = Icons.check_circle_rounded;
    } else {
      final from = next.fromTime.length >= 5
          ? next.fromTime.substring(0, 5)
          : next.fromTime;
      line = '${next.subject} · $from';
      icon = Icons.schedule_rounded;
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _firstName.isEmpty ? hello : '$hello، $_firstName',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: c.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      next == null
                          ? s.today
                          : (role == Role.parent
                                ? s.nextLessonChild
                                : s.nextLesson),
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
