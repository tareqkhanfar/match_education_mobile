import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../l10n/strings.dart';
import '../state/app_lock.dart';
import '../state/app_state.dart';
import '../state/server_settings.dart';
import '../theme/nav.dart';
import '../theme/tokens.dart';
import '../widgets/developer_credit.dart';
import '../widgets/kit.dart';
import 'blocked_users_screen.dart';
import 'change_password_screen.dart';
import 'server_settings_sheet.dart';
import '../models/json.dart';
import '../widgets/bidi_text.dart';
import '../api/api.dart';
import '../models/models.dart' show Role;
import '../widgets/teacher_kit.dart' show runAction;

/// كل إعدادات التطبيق في مكان واحد.
///
/// كانت موزّعة بين بطاقة في أسفل القائمة وثلاثة مداخل بين ثمانٍ وعشرين شاشة،
/// فمن أراد تبديل اللغة مرّ على قائمة الدرجات والواجبات ليصل إليها. جمعُها
/// هنا يُخرج من القائمة ما ليس شاشةَ عمل، ويترك القائمة لما يُفتح يومياً.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.onOpen});

  /// لفتح شاشة من شاشات القائمة (أمان الحساب) داخل الغلاف نفسه.
  final void Function(AppScreen)? onOpen;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _lock = AppLock.instance;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lock.addListener(_onLock);
    _lock.refresh();
  }

  @override
  void dispose() {
    _lock.removeListener(_onLock);
    super.dispose();
  }

  void _onLock() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleLock(bool want) async {
    final s = Strings.of(context);
    setState(() => _busy = true);
    final ok = await _lock.setEnabled(want, s.biometricPrompt);
    if (!mounted) return;
    setState(() => _busy = false);
    if (want && !ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _lock.available
                ? s.biometricFailed
                : (_lock.needsEnrolment
                      ? s.biometricNotEnrolled
                      : s.biometricUnavailable),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final app = context.watch<AppState>();
    final session = app.session;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 26),
      children: [
        // من أنا وبأي دور — يجيب أول سؤال يخطر لمن يفتح الإعدادات.
        AppCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Avatar(
                initials: session?.initials ?? '',
                image: session?.image,
                size: 46,
                fontSize: 15,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      session?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      <String>[
                        s.roleLabel(app.role),
                        if (session?.academicYear?.isNotEmpty == true)
                          session!.academicYear!,
                      ].where((v) => v.isNotEmpty).join(' · ').bidi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        _Group(
          title: s.settingsAccount,
          children: [
            _Tap(
              icon: Icons.person_rounded,
              label: s.myProfile,
              sub: s.profileHint,
              onTap: () => widget.onOpen?.call(AppScreen.profile),
            ),
            _Tap(
              icon: Icons.lock_reset_rounded,
              label: s.changePassword,
              sub: s.changePasswordHint,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
              ),
            ),
            _Tap(
              icon: Icons.shield_rounded,
              label: screenMeta[AppScreen.security]!.title.of(context),
              sub: s.accountSecurityHint,
              onTap: () => widget.onOpen?.call(AppScreen.security),
            ),
          ],
        ),

        _Group(
          title: s.settingsSecurity,
          children: [
            _Toggle(
              icon: Icons.fingerprint_rounded,
              label: s.biometricLock,
              sub: _lock.available
                  ? s.biometricHint
                  : (_lock.needsEnrolment
                        ? s.biometricNotEnrolled
                        : s.biometricUnavailable),
              value: _lock.enabled && _lock.available,
              // جهاز بلا بصمة: نُبقي المفتاح ظاهراً معطّلاً بسبب مكتوب، لا
              // نخفيه — الإخفاء يجعل المستخدم يبحث عن ميزة سمع بها.
              onChanged: (_lock.available && !_busy) ? _toggleLock : null,
            ),
          ],
        ),

        _Group(
          title: s.settingsAppearance,
          children: [
            _Toggle(
              icon: Icons.dark_mode_rounded,
              label: s.darkMode,
              sub: s.darkModeHint,
              value: app.themeMode == ThemeMode.dark,
              onChanged: (_) => app.toggleTheme(),
            ),
            _LanguageRow(app: app),
          ],
        ),

        _Group(
          title: s.settingsAdvanced,
          children: [
            _Tap(
              icon: Icons.dns_rounded,
              label: s.serverSettings,
              sub:
                  Uri.tryParse(context.watch<ServerSettings>().baseUrl)?.host ??
                  '',
              onTap: () => showAppSheet<void>(
                context,
                child: const ServerSettingsSheet(),
              ),
            ),
            _Tap(
              icon: Icons.block_rounded,
              label: s.blockedUsers,
              sub: s.blockedUsersSub,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
              ),
            ),
          ],
        ),

        _Group(
          title: s.communityRules,
          children: [
            _Tap(
              icon: Icons.gavel_rounded,
              label: s.communityRules,
              sub: s.communityRulesSub,
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(
                    s.communityRules,
                    style: const TextStyle(fontSize: 16),
                  ),
                  content: SingleChildScrollView(
                    child: Text(
                      s.communityRulesBody,
                      style: const TextStyle(fontSize: 13, height: 1.8),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(s.closeAction),
                    ),
                  ],
                ),
              ),
            ),
            _Tap(
              icon: Icons.privacy_tip_outlined,
              label: s.privacyPolicy,
              sub: s.privacyPolicySub,
              onTap: () async {
                final uri = Uri.parse(kPrivacyPolicyUrl);
                if (!await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    ) &&
                    context.mounted) {
                  showAppToast(context, s.cannotOpenLink);
                }
              },
            ),
          ],
        ),

        if (app.role == Role.admin) const _SchoolPolicies(),

        _Group(
          title: s.aboutApp,
          children: const [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              child: DeveloperCredit(),
            ),
          ],
        ),

        const SizedBox(height: 8),
        _SignOutButton(app: app),
      ],
    );
  }
}

/// إعدادات المدرسة التي يملكها المدير — تُقرأ من الخادم وتُحفظ فيه.
class _SchoolPolicies extends StatefulWidget {
  const _SchoolPolicies();

  @override
  State<_SchoolPolicies> createState() => _SchoolPoliciesState();
}

class _SchoolPoliciesState extends State<_SchoolPolicies> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() async => asMap(
    await context.read<Api>().client.get<dynamic>('settings.get_settings'),
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final on = snap.data!.obj('policies').flag('attendance_homeroom_only');
        return _Group(
          title: L('إعدادات المدرسة', 'School settings').of(context),
          children: [
            _Toggle(
              icon: Icons.how_to_reg_rounded,
              label: L(
                'الحضور لمربي الصف فقط',
                'Attendance by class teachers only',
              ).of(context),
              sub: L(
                'لا يأخذ الحضور من المعلمين إلا مربي الصف لشعبته، إضافةً إلى الإدارة والسكرتارية.',
                'Only a section\'s class teacher (and the office) takes its attendance.',
              ).of(context),
              value: on,
              onChanged: (v) async {
                final api = context.read<Api>();
                final res = await runAction(
                  context,
                  () async => asMap(
                    await api.client.post<dynamic>('settings.save_settings', {
                      'payload': {'attendance_homeroom_only': v ? 1 : 0},
                    }),
                  ),
                  success: L('تم حفظ الإعداد', 'Saved').of(context),
                );
                if (res != null && mounted) setState(() => _future = _load());
              },
            ),
          ],
        );
      },
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 3, bottom: 8),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: c.muted,
              ),
            ),
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: c.border,
                      indent: 48,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final off = onChanged == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 12, 9, 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: off ? c.border : c.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: off ? c.muted : c.fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: TextStyle(fontSize: 11.5, height: 1.4, color: c.muted),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: c.success,
            inactiveTrackColor: c.secondary,
          ),
        ],
      ),
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap({
    required this.icon,
    required this.label,
    required this.sub,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: c.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.muted),
          ],
        ),
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      child: Row(
        children: [
          Icon(Icons.language_rounded, size: 20, color: c.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.languageLabel,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: c.fg,
              ),
            ),
          ),
          for (final lang in AppLanguage.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GestureDetector(
                onTap: () => app.setLanguage(lang),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: app.language == lang ? c.primary : c.secondary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    lang == AppLanguage.ar ? 'ع' : 'EN',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: app.language == lang ? Colors.white : c.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton({required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return GestureDetector(
      onTap: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              s.signOut,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
            content: Text(
              s.signOutQuestion,
              style: TextStyle(fontSize: 13, height: 1.7, color: c.muted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(s.cancel, style: TextStyle(color: c.muted)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  s.signOut,
                  style: TextStyle(
                    color: c.danger,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        );
        if (ok == true) await app.signOut();
      },
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.dangerSoft,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded, size: 19, color: c.danger),
            const SizedBox(width: 9),
            Text(
              s.signOut,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: c.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
