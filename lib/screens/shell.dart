import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/nav.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../widgets/period_sheet.dart';
import 'absence_report_screen.dart';
import 'class_mode_screen.dart';
import 'staff/school_sheets_screens.dart';
import 'rewards_screen.dart';
import 'activities_screen.dart';
import 'admissions_screen.dart';
import 'alerts_screen.dart';
import 'assignments_screen.dart';
import 'attendance_screen.dart';
import 'certificates_screen.dart';
import 'chat_screen.dart';
import 'enrollment_screen.dart';
import 'exams_screen.dart';
import 'class_hub_screen.dart';
import 'classes_screen.dart';
import 'fees_screen.dart';
import 'grades_screen.dart';
import 'home_screen.dart';
import 'calendar_screen.dart';
import 'staff/leadership_reports_screen.dart';
import 'child_picker_screen.dart';
import 'finals_screen.dart';
import 'library_screen.dart';
import 'profile_screen.dart';
import 'security_screen.dart';
import 'settings_screen.dart';
import 'transport_screen.dart';
import 'appointments_screen.dart';
import 'class_files_screen.dart';
import 'class_log_screen.dart';
import 'community_screen.dart';
import 'comparison_screen.dart';
import 'evaluations_screen.dart';
import 'gallery_screen.dart';
import 'mail_screen.dart';
import 'menu_screen.dart';
import 'people_screen.dart';
import 'print_requests_screen.dart';
import 'help_screen.dart';
import 'staff/issue_accounts_screen.dart';
import 'staff/secretaries_screen.dart';
import 'staff/term_review_screen.dart';
import 'staff/promotion_screen.dart';
import 'statement_screen.dart';
import 'family_finance_screen.dart';
import 'quizzes_screen.dart';
import 'reports_screen.dart';
import 'resources_screen.dart';
import 'schedule_screen.dart';
import 'surveys_screen.dart';
import 'wellbeing_screen.dart';
import 'staff/drive_screen.dart';
import 'staff/fees_office_screen.dart';
import 'staff/subjects_screen.dart';
import 'staff/evaluations_screen.dart';
import 'staff/results_screens.dart';
import 'staff/specialist_forms_screen.dart';
import 'teacher/assignments_screen.dart';
import 'teacher/class_log_screen.dart';
import 'teacher/marks_screen.dart';
import 'teacher/performance_screen.dart';
import 'teacher/quizzes_screen.dart';
import 'teacher/term_screen.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';
import 'teacher/periodic_evaluations_screen.dart';
import 'staff/admission_requests_screen.dart';
import 'staff/transfers_screen.dart';
import 'staff/cover_duty_screen.dart';

/// The signed-in shell: header, scrolling body and the five-tab bar, matching
/// the prototype's `inApp` branch.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// سجلّ التنقّل داخل الصدفة.
  ///
  /// التبويبات لا تُكدّس: الضغط على تبويب يبدأ مساراً جديداً، بينما فتح
  /// شاشة من القائمة أو من "يحتاج انتباهك" يُضاف فوق الحالي — وهذا ما
  /// يجعل زر الرجوع (وزر أندرويد الخلفي) يعود للمكان الصحيح.
  // شاشة الهبوط أول تبويب في شريط الدور — لوليّ الأمر «المتابعة» وللطالب
  // «الرئيسية». الرجوع من أي شاشة ينتهي هنا، ومنها يخرج من التطبيق.
  late final NavStack _nav = NavStack(
    landingScreenFor(context.read<AppState>().role),
  );
  int _notifCount = 0;

  AppScreen get _screen => _nav.current;
  bool get _canPop => _nav.canPop;

  @override
  void initState() {
    super.initState();
    _loadNotifCount();
  }

  Future<void> _loadNotifCount() async {
    try {
      final count = await context.read<Api>().unreadCount();
      if (mounted) setState(() => _notifCount = count);
    } catch (_) {
      // A failed badge must never block the shell.
    }
  }

  /// فتح شاشة فوق الحالية.
  void _go(AppScreen? screen) {
    if (screen == null) {
      showAppToast(context, kNextPhaseMessage);
      return;
    }
    if (_nav.push(screen)) setState(() {});
  }

  /// اختيار تبويب: يبدأ مساراً جديداً بدل التكديس.
  void _selectTab(AppScreen screen) {
    if (_nav.selectTab(screen)) setState(() {});
  }

  /// رجوع خطوة واحدة. يعيد false إذا لم يعد هناك ما نرجع إليه.
  bool _pop() {
    if (!_nav.pop()) return false;
    setState(() {});
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final app = context.watch<AppState>();
    final role = app.role;
    final tabs = tabsFor(app.session, role);
    // القائمة هي شاشة الهبوط، والرئيسية تبويب داخلها. كلتاهما تُصدَّران
    // بترويسة شخصية: الاسم والصورة والفصل الحالي، لا عنوان شاشة جافّ.
    final personal = _screen == AppScreen.home || _screen == AppScreen.menu;
    final meta =
        (app.session?.staffRole == StaffRole.supervisor
            ? supervisorScreenMeta[_screen]
            : null) ??
        (role == Role.teacher ? teacherScreenMeta[_screen] : null) ??
        screenMeta[_screen];

    // التسميات ثنائية اللغة: تُحلّ وفق لغة الشاشة الحالية.
    final title = personal
        ? (homeTitles[role]?.of(context) ?? '')
        : (meta?.title.of(context) ?? '');
    final sub = personal ? _homeSubtitle(app) : (meta?.sub.of(context) ?? '');

    return PopScope(
      // نتولّى زر الرجوع بأنفسنا ما دام في السجل شاشات؛ وإلا نترك
      // النظام يخرج من التطبيق كالمعتاد.
      canPop: !_canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pop();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _Header(
                title: title,
                subtitle: sub,
                initials: app.session?.initials ?? '',
                avatar: app.session?.image,
                showBack: _canPop,
                showAvatar: personal,
                notifCount: _notifCount,
                onBack: _pop,
                onNotifications: _openNotifications,
                onSwitchChild: (role == Role.parent && app.children.length > 1)
                    ? _switchChild
                    : null,
                // الفترة تُبدَّل من سطرها تحت الاسم، كما في ترويسة الويب.
                onPeriod: personal ? () => showPeriodSheet(context) : null,
              ),
              // حساب المشرف للاطلاع: يُقال مرة في أعلى كل شاشة، فلا يُفاجأ
              // برفض الحفظ.
              if (app.session?.readOnly == true)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    L(
                      'حساب ${app.session!.roleLabel} للاطلاع فقط — تعرض الشاشات الشعب التي تشرف عليها',
                      'Read-only ${app.session!.roleLabel} account — screens show the sections you supervise',
                    ).of(context),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: c.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              // الشاشات تبقى حيّة بين التنقّلات: التبديل فوري ولا يُعاد
              // تحميل الشبكة في كل ضغطة تبويب. المفتاح يحمل الابن المختار
              // حتى يُعاد البناء عند تبديل ولي الأمر لابنه فقط.
              Expanded(
                child: _ScreenHost(
                  // تغيير الفترة يعيد بناء الشاشات فتُعيد تحميل بياناتها.
                  key: ValueKey('${app.activeChild}|${app.periodVersion}'),
                  screen: _screen,
                  role: role,
                  onNavigate: _go,
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _TabBar(
          tabs: tabs,
          current: _screen,
          onSelect: _selectTab,
        ),
      ),
    );
  }

  String _homeSubtitle(AppState app) {
    final session = app.session;
    if (session == null) return '';
    final period = app.period?.label;
    // A guardian's home is scoped to one child; everyone else sees the term.
    if (app.role == Role.parent) {
      final child = app.activeChildRef;
      final term = session.academicTerm;
      return [
        child?.name,
        term,
      ].where((v) => v != null && v.isNotEmpty).join(' · ').bidi;
    }
    if (period != null && period.isNotEmpty) return period;
    return [
      session.academicYear,
      session.academicTerm,
    ].whereType<String>().where((v) => v.isNotEmpty).join(' · ').bidi;
  }

  /// شاشة اختيار الابن من داخل التطبيق.
  ///
  /// تُفتح فوق الغلاف لا محلّه، فالرجوع منها دون اختيار يُبقي وليّ الأمر
  /// حيث كان بدل أن يجد نفسه خارج التطبيق.
  Future<void> _switchChild() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChildPickerScreen(
          showClose: true,
          onPicked: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  Future<void> _openNotifications() async {
    final api = context.read<Api>();
    await showAppSheet<void>(
      context,
      child: _NotificationsSheet(
        api: api,
        onAllRead: () {
          setState(() => _notifCount = 0);
        },
      ),
    );
  }
}

/// يحافظ على الشاشات التي زارها المستخدم حيّة داخل `IndexedStack`.
///
/// الشاشة تُبنى أول مرة تُطلب فقط (كسول)، ثم يحتفظ بحالتها — موضع
/// التمرير والبيانات المحمّلة — فيصبح التنقّل فورياً بلا وميض ولا
/// طلبات شبكة مكرّرة.
class _ScreenHost extends StatefulWidget {
  const _ScreenHost({
    super.key,
    required this.screen,
    required this.role,
    required this.onNavigate,
  });

  final AppScreen screen;
  final Role role;
  final ValueChanged<AppScreen?> onNavigate;

  @override
  State<_ScreenHost> createState() => _ScreenHostState();
}

class _ScreenHostState extends State<_ScreenHost> {
  /// الشاشات التي زارها المستخدم، بترتيب أول زيارة.
  final List<AppScreen> _built = [];

  @override
  void initState() {
    super.initState();
    _built.add(widget.screen);
  }

  @override
  void didUpdateWidget(covariant _ScreenHost old) {
    super.didUpdateWidget(old);
    if (!_built.contains(widget.screen)) _built.add(widget.screen);
    if (old.screen != widget.screen) {
      unawaited(context.read<AppState>().refreshPageBlocks());
    }
  }

  Widget _build(AppScreen screen) {
    final session = context.read<AppState>().session;
    // صفحة حجبتها المدرسة عن صاحب الحساب: يُقال له ذلك ولماذا وإلى متى.
    final block = blockOfScreen(context.watch<AppState>().pageBlocks, screen);
    if (block != null) return _PageBlockedView(block: block);
    // رابطٌ أو اختصار يقود دوراً إلى شاشة خارج صلاحياته: يُقال السبب بدل
    // رفضٍ من الخادم بلا شرح.
    if (!allowsScreen(session, screen)) {
      return EmptyState(
        icon: Icons.lock_outline_rounded,
        title: L(
          'هذه الشاشة خارج صلاحيات ${session?.roleLabel ?? ''}',
          'This screen is outside your role',
        ).of(context),
        subtitle: L(
          session?.staffRole == StaffRole.nurse
              ? 'صلاحيات التمريض: الملفات الصحية ونماذج التمريض.'
              : session?.staffRole == StaffRole.supervisor
              ? 'صلاحيات المشرف: الأمور الأكاديمية للشعب التي يشرف عليها.'
              : 'الأمور المالية غير متاحة لدورك.',
          'Not available to your role.',
        ).of(context),
      );
    }
    return buildAppScreen(screen, widget.role, widget.onNavigate);
  }

  @override
  Widget build(BuildContext context) {
    final index = _built.indexOf(widget.screen);
    return IndexedStack(
      index: index < 0 ? 0 : index,
      sizing: StackFit.expand,
      children: [for (final s in _built) _build(s)],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.initials,
    required this.avatar,
    required this.showBack,
    required this.showAvatar,
    required this.notifCount,
    required this.onBack,
    required this.onNotifications,
    this.onSwitchChild,
    this.onPeriod,
  });

  final String title;
  final String subtitle;
  final String initials;

  /// صورة المستخدم إن وُجدت؛ الأحرف بديلها.
  final String? avatar;
  final bool showBack;
  final bool showAvatar;
  final int notifCount;
  final VoidCallback onBack;
  final VoidCallback onNotifications;

  /// لوليّ الأمر وحده: العودة إلى شاشة اختيار الابن. `null` لبقية الأدوار.
  final VoidCallback? onSwitchChild;

  /// فتح مبدّل الفترة الدراسية من سطر العام والفصل.
  final VoidCallback? onPeriod;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      child: Row(
        children: [
          if (showBack) ...[
            _IconButtonBox(
              // سهم «رجوع» ينعكس مع اتجاه النص: ← في الإنجليزية و→ في العربية.
              icon: Icons.arrow_back_rounded,
              onTap: onBack,
            ),
            const SizedBox(width: 11),
          ],
          if (showAvatar) ...[
            Avatar(initials: initials, image: avatar, size: 40),
            const SizedBox(width: 11),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 1.5),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onPeriod,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ),
                        if (onPeriod != null)
                          Icon(
                            Icons.expand_more_rounded,
                            size: 16,
                            color: c.muted,
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onSwitchChild != null) ...[
            const SizedBox(width: 8),
            _IconButtonBox(
              icon: Icons.switch_account_rounded,
              onTap: onSwitchChild!,
            ),
          ],
          const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _IconButtonBox(
                icon: Icons.notifications_rounded,
                onTap: onNotifications,
              ),
              if (notifCount > 0)
                Positioned(
                  top: -4,
                  left: -4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: c.danger,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Num(
                      '$notifCount',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconButtonBox extends StatelessWidget {
  const _IconButtonBox({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: c.border),
          ),
          child: Icon(icon, size: 19, color: c.muted),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.tabs,
    required this.current,
    required this.onSelect,
  });

  final List<TabItem> tabs;
  final AppScreen current;
  final ValueChanged<AppScreen> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          child: Row(
            children: [
              for (final tab in tabs)
                Expanded(
                  child: _Tab(
                    tab: tab,
                    active: tab.screen == current,
                    onTap: () => onSelect(tab.screen),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.active, required this.onTap});

  final TabItem tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: active ? c.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(tab.icon, size: 23, color: active ? c.primary : c.muted),
              const SizedBox(height: 4),
              Text(
                tab.label.of(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: active ? c.primary : c.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationsSheet extends StatefulWidget {
  const _NotificationsSheet({required this.api, required this.onAllRead});

  final Api api;
  final VoidCallback onAllRead;

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  late Future<List<NotificationRow>> _future = widget.api.notifications();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(
            title: s.notifications,
            action: GestureDetector(
              onTap: () async {
                try {
                  await widget.api.markAllRead();
                  widget.onAllRead();
                  if (!mounted) return;
                  setState(() {
                    _future = widget.api.notifications();
                  });
                } catch (_) {
                  if (!mounted) return;
                  showAppToast(this.context, s.cannotUpdateNotifications);
                }
              },
              child: Text(
                s.markAllRead,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 13),
          Flexible(
            child: FutureBuilder<List<NotificationRow>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final items = snapshot.data ?? const <NotificationRow>[];
                if (items.isEmpty) {
                  return EmptyState(
                    icon: Icons.notifications_off_rounded,
                    title: s.noNotifications,
                  );
                }
                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 9),
                  itemBuilder: (context, i) => _NotificationTile(row: items[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.row});

  final NotificationRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // The feed already carries the severity it wants shown; fall back to the
    // category only when an older payload omits it.
    final tone = switch (row.tone.toLowerCase()) {
      'danger' || 'critical' => Tone.danger,
      'warning' || 'warn' => Tone.warm,
      'success' => Tone.success,
      'info' => Tone.info,
      _ => switch (row.type.toLowerCase()) {
        'grade' || 'gradebook' => Tone.success,
        'attendance' => Tone.primary,
        'assignment' => Tone.warm,
        'fee' || 'fees' || 'payment' => Tone.danger,
        _ => Tone.info,
      },
    };
    final icon = switch (row.type.toLowerCase()) {
      'grade' || 'gradebook' => Icons.grade_rounded,
      'attendance' => Icons.how_to_reg_rounded,
      'assignment' => Icons.assignment_rounded,
      'fee' || 'fees' || 'payment' => Icons.payments_rounded,
      'announcement' => Icons.campaign_rounded,
      'print' => Icons.print_rounded,
      'reward' => Icons.emoji_events_rounded,
      _ => Icons.notifications_rounded,
    };
    final (bg, fg) = c.tone(tone);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: c.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: fg),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  row.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
                if (row.body.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    row.body,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.6,
                      color: c.muted,
                    ),
                  ),
                ],
                if (row.time.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Num(
                    row.time,
                    style: TextStyle(fontSize: 10.5, color: c.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// الشاشة التي تمثّل [screen] لهذا الدور. تستخدمها الواجهة الرئيسية، وتفتحها
/// صفحات أخرى مستقلّةً (مثل مركز الشعبة) داخل [TeacherPage].
Widget buildAppScreen(
  AppScreen screen,
  Role role,
  ValueChanged<AppScreen?> onNavigate,
) {
  // الطاقم يكتب (المعلّم والإدارة والسكرتاريا)، والأسرة تقرأ.
  final staff = const {Role.teacher, Role.admin, Role.secretary}.contains(role);
  return switch (screen) {
    AppScreen.home => HomeScreen(onNavigate: onNavigate),
    AppScreen.schedule => const ScheduleScreen(),
    AppScreen.attendance => const AttendanceScreen(),
    // المعلّم يرصد العلامات؛ الطالب ووليّ الأمر يقرآنها.
    // الطاقم يرصد العلامات ويتابعها؛ الطالب ووليّ الأمر يقرآنها.
    AppScreen.grades =>
      staff ? const TeacherMarksScreen() : const GradesScreen(),
    AppScreen.assignments =>
      staff ? const TeacherAssignmentsScreen() : const AssignmentsScreen(),
    AppScreen.fees =>
      isBackOffice(role) ? const StaffFeesScreen() : const FeesScreen(),
    AppScreen.chat => const ChatScreen(),
    AppScreen.alerts => const AlertsScreen(),
    AppScreen.quizzes =>
      staff ? const TeacherQuizzesScreen() : const QuizzesScreen(),
    AppScreen.reports => const ReportsScreen(),
    AppScreen.wellbeing => const WellbeingScreen(),
    AppScreen.activities => const ActivitiesScreen(),
    AppScreen.resources => const ResourcesScreen(),
    AppScreen.surveys => const SurveysScreen(),
    AppScreen.certificates => const CertificatesScreen(),
    AppScreen.people => const PeopleScreen(),
    AppScreen.teachers => const PeopleScreen(initialTab: 1),
    AppScreen.guardians => const PeopleScreen(initialTab: 2),
    AppScreen.classes =>
      role == Role.teacher
          ? const TeacherClassesScreen()
          : const ClassesScreen(),
    AppScreen.admissions => const AdmissionsScreen(),
    AppScreen.exams => const ExamsScreen(),
    AppScreen.enrollment => const EnrollmentScreen(),
    AppScreen.finals =>
      staff ? const StaffFinalsScreen() : const FinalsScreen(),
    AppScreen.library => const LibraryScreen(),
    AppScreen.transport => const TransportScreen(),
    AppScreen.calendar => const CalendarScreen(),
    AppScreen.security => const SecurityScreen(),
    AppScreen.mail => const MailScreen(),
    AppScreen.admissionRequests => const AdmissionRequestsScreen(),
    AppScreen.transfers => const TransfersScreen(),
    AppScreen.coverTable => const CoverTableScreen(),
    AppScreen.dutyRota => const DutyRotaScreen(),
    AppScreen.periodicEvaluations => PeriodicEvaluationsScreen(
      office: role != Role.teacher,
    ),
    AppScreen.evaluations =>
      staff ? const StaffEvaluationsScreen() : const EvaluationsScreen(),
    AppScreen.classLog =>
      staff ? const TeacherClassLogScreen() : const ClassLogScreen(),
    AppScreen.appointments => const AppointmentsScreen(),
    AppScreen.term => const TeacherTermScreen(),
    AppScreen.marksRecord => const MarksRecordScreen(),
    AppScreen.quarterResults => const QuarterResultsScreen(),
    AppScreen.specialistForms => const SpecialistFormsHub(),
    AppScreen.appraisal => const PerformanceFileScreen(),
    AppScreen.drive => const DriveScreen(),
    AppScreen.subjects => const SubjectsScreen(),
    AppScreen.comparison => const ComparisonScreen(),
    AppScreen.classFiles => const ClassFilesScreen(),
    AppScreen.community => const CommunityScreen(),
    AppScreen.gallery => const GalleryScreen(),
    AppScreen.printRequests => const PrintRequestsScreen(),
    AppScreen.help => const HelpScreen(),
    AppScreen.issueAccounts => const IssueAccountsScreen(),
    AppScreen.secretaries => const SecretariesScreen(),
    AppScreen.leadershipReports => const LeadershipReportsScreen(),
    AppScreen.termReview => const TermReviewScreen(),
    AppScreen.promotion => const PromotionScreen(),
    AppScreen.statement => const StatementScreen(),
    AppScreen.familyFinance => FamilyFinanceScreen(onNavigate: onNavigate),
    AppScreen.rewards => const RewardsScreen(),
    AppScreen.classMode => const ClassModeScreen(),
    AppScreen.weeklyPrep => const WeeklyPrepScreen(),
    AppScreen.examSchedule => const ExamScheduleScreen(),
    AppScreen.invigilation => const InvigilationScreen(),
    AppScreen.absenceReport => const AbsenceReportScreen(),
    AppScreen.profile => const ProfileScreen(),
    AppScreen.settings => SettingsScreen(onOpen: onNavigate),
    AppScreen.menu => MenuScreen(onNavigate: onNavigate),
  };
}

/// ما يراه من حُجبت عنه صفحة: قرار الإدارة ورسالتها ومتى يُرفع.
class _PageBlockedView extends StatelessWidget {
  const _PageBlockedView({required this.block});

  final Map<String, dynamic> block;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ends = block.str('endsOn');
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 40, 22, 30),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: c.tone(Tone.muted).$1,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              block.flag('everything')
                  ? Icons.block_rounded
                  : Icons.lock_rounded,
              size: 32,
              color: c.tone(Tone.muted).$2,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          block.flag('everything')
              ? L(
                  'الوصول محجوب مؤقتاً',
                  'Access is temporarily blocked',
                ).of(context)
              : L('هذه الصفحة محجوبة', 'This page is blocked').of(context),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Text(
          L('بقرار من إدارة المدرسة', "By the school's decision").of(context),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: c.muted),
        ),
        const SizedBox(height: 20),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                block.str('title'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              if (block.str('message').isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  block.str('message'),
                  style: TextStyle(fontSize: 13, color: c.muted, height: 1.5),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(Icons.event_rounded, size: 16, color: c.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                ends.isNotEmpty
                    ? '${L('يُرفع الحجب تلقائياً', 'Lifts automatically').of(context)}: ${ends.length > 16 ? ends.substring(0, 16) : ends}'
                    : L(
                        'يبقى حتى ترفعه إدارة المدرسة.',
                        'Until the school lifts it.',
                      ).of(context),
                style: TextStyle(fontSize: 12, color: c.muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
