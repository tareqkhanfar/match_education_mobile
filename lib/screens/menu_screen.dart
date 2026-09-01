import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/background_poll.dart';
import '../state/notifications.dart';
import '../state/screen_usage.dart';
import '../state/server_settings.dart';
import '../theme/nav.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'api_log_screen.dart';
import 'change_password_screen.dart';
import 'server_settings_sheet.dart';

/// القائمة: بطاقة المستخدم، ثم بحث، ثم ما يُستعمل فعلاً، ثم بقية الأقسام.
///
/// ثمانية وعشرون مدخلاً في مجموعتين كانت لفّة طويلة بلا طريقة للوصول: من يعرف
/// اسم الشاشة يظلّ يمرّرها بعينه. فصار في أعلى القائمة حقل بحث يصفّي فوراً،
/// وتحته أكثر ست شاشات يفتحها هذا المستخدم — مبنية من استعماله لا من تثبيت
/// يدوي، لأن أكثر الناس لا يثبّتون شيئاً أبداً.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.onNavigate});

  final ValueChanged<AppScreen?> onNavigate;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  ScreenUsage? _usage;

  @override
  void initState() {
    super.initState();
    ScreenUsage.load().then((u) {
      if (mounted) setState(() => _usage = u);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(AppScreen? screen) {
    if (screen != null) _usage?.record(screen);
    widget.onNavigate(screen);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final app = context.watch<AppState>();
    final session = app.session;
    final groups = menuGroupsByRole[app.role] ?? const <MenuGroup>[];

    final needle = _query.trim();
    final matches = needle.isEmpty
        ? null
        : [
            for (final g in groups)
              for (final e in g.items)
                if (e.label.of(context).contains(needle) ||
                    g.title.of(context).contains(needle))
                  e,
          ];

    // أكثر ما يفتحه، مُسقطاً عليه ما يسمح به دوره — فقد يتغيّر الدور والعدّادات
    // محفوظة على الجهاز.
    final all = <AppScreen, MenuEntry>{
      for (final g in groups)
        for (final e in g.items)
          if (e.screen != null) e.screen!: e,
    };
    final frequent = (_usage?.top() ?? const <AppScreen>[])
        .map((sc) => all[sc])
        .whereType<MenuEntry>()
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
      children: [
        AppCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Monogram(session?.initials ?? '', size: 48, fontSize: 15),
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
                      ].where((v) => v.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => _confirmSignOut(context, app),
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: c.border),
                  ),
                  child: Icon(Icons.logout_rounded, size: 19, color: c.danger),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // البحث أولاً: من يعرف اسم الشاشة لا ينبغي أن يمرّرها بعينه.
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 13.5, color: c.fg),
          decoration: InputDecoration(
            hintText: s.menuSearchHint,
            hintStyle: TextStyle(fontSize: 13, color: c.muted),
            prefixIcon: Icon(Icons.search_rounded, size: 19, color: c.muted),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.close_rounded, size: 17, color: c.muted),
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                  ),
            filled: true,
            fillColor: c.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 2),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(color: c.primary),
            ),
          ),
        ),
        const SizedBox(height: 16),

        if (matches != null) ...[
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34),
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: s.menuNoMatch,
                subtitle: s.menuNoMatchHint,
              ),
            )
          else
            for (final item in matches)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MenuRow(
                  entry: item,
                  onTap: () => _open(item.screen),
                ),
              ),
        ] else ...[
          if (frequent.isNotEmpty) ...[
            _SectionLabel(text: s.menuFrequent),
            for (final item in frequent)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MenuRow(
                  entry: item,
                  onTap: () => _open(item.screen),
                  highlight: true,
                ),
              ),
            const SizedBox(height: 16),
          ],
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.only(right: 2, bottom: 9),
            child: Text(
              group.title.of(context),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.04,
                color: c.muted,
              ),
            ),
          ),
          // صفوف لا بلاطات: البلاطة تعرض ستّ مداخل في الشاشة، والصف يعرض
          // أحد عشر — وحين تكون المداخل ثمانية وعشرين فهذا فرق بين لفّتين
          // وأربع.
          for (final item in group.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _MenuRow(entry: item, onTap: () => _open(item.screen)),
            ),
          const SizedBox(height: 16),
        ],
        ],
        _SettingsCard(app: app),
      ],
    );
  }

  Future<void> _confirmSignOut(BuildContext context, AppState app) async {
    final s = Strings.of(context);
    final c = context.c;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
          style: TextStyle(fontSize: 13.5, color: c.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.cancel, style: TextStyle(color: c.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              s.exit,
              style: TextStyle(color: c.danger, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await app.signOut();
  }
}

/// عنوان قسم صغير.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(right: 2, bottom: 9),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.04,
          color: c.muted,
        ),
      ),
    );
  }
}

/// صف واحد في القائمة: أيقونة، اسم، سهم.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.entry,
    required this.onTap,
    this.highlight = false,
  });

  final MenuEntry entry;
  final VoidCallback onTap;

  /// المستخدمة كثيراً تُميَّز بلون خفيف، لتُرى قبل أن تُقرأ.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlight ? c.primary.withValues(alpha: 0.35) : c.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: highlight
                      ? c.primary.withValues(alpha: 0.13)
                      : c.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(entry.icon, size: 18, color: c.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  entry.label.of(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
              ),
              Icon(Icons.chevron_left_rounded, size: 20, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// App settings. Only the theme is a real switch today; the rest need device
/// capabilities (push tokens, biometrics, an offline store) that are not part
/// of this build, so they answer with the prototype's "next phase" message
/// rather than flipping a switch that does nothing.
class _SettingsCard extends StatefulWidget {
  const _SettingsCard({required this.app});

  final AppState app;

  @override
  State<_SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<_SettingsCard> {
  bool _notifs = false;

  @override
  void initState() {
    super.initState();
    Notifications.enabled().then((v) {
      if (mounted) setState(() => _notifs = v);
    });
  }

  /// طلب الإذن من النظام. الرفض ليس خطأً — يُقال للمستخدم أين يغيّره.
  Future<void> _toggleNotifications(bool wanted) async {
    if (!wanted) {
      if (!mounted) return;
      showAppToast(context, Strings.of(context).pushOffHint);
      return;
    }
    final granted = await Notifications.requestPermission();
    if (!mounted) return;
    setState(() => _notifs = granted);
    if (granted) {
      await BackgroundPoll.start();
      if (mounted) showAppToast(context, Strings.of(context).pushOn);
    } else {
      showAppToast(context, Strings.of(context).pushDenied);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final s = Strings.of(context);
    final c = context.c;
    return AppCard(
      radius: 19,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.settings,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 13),
          _SettingRow(
            icon: Icons.dark_mode_rounded,
            label: s.darkMode,
            sub: s.appearance,
            value: app.themeMode == ThemeMode.dark,
            onChanged: (_) => app.toggleTheme(),
          ),
          const SizedBox(height: 13),
          _SettingRow(
            icon: Icons.notifications_rounded,
            label: s.pushNotifications,
            sub: s.pushSubtitle,
            value: _notifs,
            onChanged: (v) => _toggleNotifications(v),
          ),
          const SizedBox(height: 13),
          _SettingRow(
            icon: Icons.fingerprint_rounded,
            label: s.biometricLogin,
            sub: s.biometricSubtitle,
            value: false,
            onChanged: (_) => showAppToast(context, kNextPhaseMessage),
          ),
          const SizedBox(height: 13),
          _SettingRow(
            icon: Icons.cloud_off_rounded,
            label: s.offlineMode,
            sub: s.offlineSubtitle,
            value: false,
            onChanged: (_) => showAppToast(context, kNextPhaseMessage),
          ),
          const SizedBox(height: 13),
          // مبدّل اللغة: الاتجاه ينقلب تلقائياً مع اللغة.
          Row(
            children: [
              Icon(Icons.language_rounded, size: 20, color: c.muted),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  s.language2,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: c.fg,
                  ),
                ),
              ),
              for (final (lang, label) in const [
                (AppLanguage.ar, 'عربي'),
                (AppLanguage.en, 'EN'),
              ]) ...[
                GestureDetector(
                  onTap: () => app.setLanguage(lang),
                  child: Container(
                    margin: const EdgeInsets.only(left: 7),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: app.language == lang ? c.primary : c.secondary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: app.language == lang ? Colors.white : c.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 13),
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
            ),
            child: Row(
              children: [
                Icon(Icons.lock_rounded, size: 20, color: c.muted),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.changePassword,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.changePasswordHint,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, size: 19, color: c.muted),
              ],
            ),
          ),
          const SizedBox(height: 13),
          Divider(height: 1, color: c.border),
          const SizedBox(height: 13),
          // Diagnostics, reachable once signed in as well as from the login
          // screen — support usually needs it after someone is already in.
          GestureDetector(
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ApiLogScreen())),
            child: Row(
              children: [
                Icon(Icons.receipt_long_rounded, size: 20, color: c.muted),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.apiLog,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.serverLog,
                        style: TextStyle(fontSize: 11, color: c.muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, size: 19, color: c.muted),
              ],
            ),
          ),
          const SizedBox(height: 13),
          GestureDetector(
            onTap: () =>
                showAppSheet<void>(context, child: const ServerSettingsSheet()),
            child: Row(
              children: [
                Icon(Icons.dns_rounded, size: 20, color: c.muted),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.serverSettings,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.fg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          Uri.tryParse(
                                context.watch<ServerSettings>().baseUrl,
                              )?.host ??
                              '',
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded, size: 19, color: c.muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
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
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Icon(icon, size: 20, color: c.muted),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.fg,
                ),
              ),
              const SizedBox(height: 2),
              Text(sub, style: TextStyle(fontSize: 11, color: c.muted)),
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
    );
  }
}
