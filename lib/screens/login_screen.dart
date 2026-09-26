import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../state/server_settings.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/developer_credit.dart';
import '../widgets/kit.dart';
import 'server_settings_sheet.dart';
import '../state/saved_credentials.dart';
import '../widgets/bidi_text.dart';

/// The sign-in screen, transcribed from the prototype's `isLogin` branch: a
/// dark sidebar-coloured panel with two blurred colour orbs, the brand mark,
/// the welcome copy, then the fields and the amber primary action.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _remember = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  /// تعبئة الحقلين ممّا حُفظ سابقاً.
  ///
  /// وجود بيانات محفوظة هو نفسه دليل أن المستخدم طلب التذكّر، فنعلّم الصندوق
  /// — وإلا بدا غير مُعلَّم فوق حقول ممتلئة، ثم مسح إياها أول تسجيل دخول.
  Future<void> _restore() async {
    final saved = await SavedCredentials.read();
    if (!mounted || saved == null) return;
    setState(() {
      _email.text = saved.email;
      _password.text = saved.password;
      _remember = true;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    if (app.signingIn) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    final ok = await app.signIn(email, password);
    // لا نحفظ إلا بعد نجاح الدخول: حفظ كلمة مرور خاطئة يعني تعبئة الحقل
    // بها في كل مرّة، فيظنّ صاحبها أنها صحيحة ويشكو من رفض الخادم.
    if (!ok) return;
    if (_remember) {
      await SavedCredentials.save(email, password);
    } else {
      await SavedCredentials.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final app = context.watch<AppState>();

    return Scaffold(
      backgroundColor: c.sidebar,
      body: Stack(
        children: [
          // The two blurred orbs behind the panel.
          Positioned(
            top: -120,
            left: -90,
            child: _Orb(size: 340, color: c.primary, opacity: 0.55),
          ),
          Positioned(
            bottom: -90,
            right: -70,
            child: _Orb(size: 260, color: c.accent, opacity: 0.45),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 30),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 56,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Intro(),
                      const SizedBox(height: 36),
                      _Form(
                        email: _email,
                        password: _password,
                        obscure: _obscure,
                        remember: _remember,
                        onToggleRemember: (v) => setState(() => _remember = v),
                        onToggleObscure: () =>
                            setState(() => _obscure = !_obscure),
                        onSubmit: _submit,
                        signingIn: app.signingIn,
                        error: app.signInError,
                      ),
                      const SizedBox(height: 26),
                      const Center(child: DeveloperCredit(onDark: true)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Server settings: each school is its own site, so the address has
          // to be reachable before anyone can sign in.
          Positioned(
            top: 8,
            left: 12,
            child: SafeArea(
              child: _SettingsButton(
                onTap: () => showAppSheet<void>(
                  context,
                  child: const ServerSettingsSheet(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The gear on the login screen. Deliberately understated — most users never
/// need it, but without it the app cannot reach a school at all.
class _SettingsButton extends StatelessWidget {
  const _SettingsButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Icon(
            Icons.settings_rounded,
            size: 20,
            color: const Color(0xFFF2EFFB).withValues(alpha: 0.75),
          ),
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.color, required this.opacity});

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    // `filter:blur(80px)` in the prototype — a soft radial falloff reads the
    // same here and costs far less than a real blur pass.
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.5),
              color.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 34),
        // شعار التطبيق نفسه — الأيقونة التي يراها المستخدم على شاشة هاتفه
        // وفي المتجر — لا شعار الشركة المطوّرة، فالشاشة الأولى تُعرّف
        // بالتطبيق الذي فتحه.
        Container(
          width: 72,
          height: 72,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Image.asset('assets/brand/app-logo.png', fit: BoxFit.contain),
        ),
        const SizedBox(height: 14),
        Text(
          Strings.of(context).welcomeTitle,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            height: 1.25,
            color: Color(0xFFF2EFFB),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          s.tagline,
          style: TextStyle(
            fontSize: 14,
            height: 1.7,
            color: const Color(0xFFF2EFFB).withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

class _Form extends StatelessWidget {
  const _Form({
    required this.email,
    required this.password,
    required this.obscure,
    required this.remember,
    required this.onToggleRemember,
    required this.onToggleObscure,
    required this.onSubmit,
    required this.signingIn,
    required this.error,
  });

  final TextEditingController email;
  final TextEditingController password;
  final bool obscure;
  final bool remember;
  final ValueChanged<bool> onToggleRemember;
  final VoidCallback onToggleObscure;
  final Future<void> Function() onSubmit;
  final bool signingIn;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          s.emailOrId,
          style: TextStyle(
            fontSize: 12.5,
            color: const Color(0xFFF2EFFB).withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(height: 9),
        _Field(
          controller: email,
          icon: Icons.person_rounded,
          hint: 'name@match.edu',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 9),
        _Field(
          controller: password,
          icon: Icons.lock_rounded,
          hint: '••••••••',
          obscure: obscure,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmit(),
          trailing: GestureDetector(
            onTap: onToggleObscure,
            child: Icon(
              obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
              size: 19,
              color: const Color(0xFFF2EFFB).withValues(alpha: 0.6),
            ),
          ),
        ),
        const SizedBox(height: 4),
        _RememberBox(value: remember, onChanged: onToggleRemember),
        if (error != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.danger.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.danger.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 18, color: c.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    error!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFFE9E7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: signingIn ? null : onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: c.warm,
              disabledBackgroundColor: c.warm.withValues(alpha: 0.6),
              foregroundColor: const Color(0xFF3A2708),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: signingIn
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Color(0xFF3A2708),
                    ),
                  )
                : Text(
                    s.signIn,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        // Which school this app is pointed at. Easy to get wrong on a shared
        // device, so it is stated rather than hidden in settings.
        Center(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              Uri.tryParse(context.watch<ServerSettings>().baseUrl)?.host ?? '',
              style: TextStyle(
                fontSize: 11.5,
                color: const Color(0xFFF2EFFB).withValues(alpha: 0.5),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.icon,
    required this.hint,
    this.obscure = false,
    this.trailing,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final IconData icon;
  final String hint;
  final bool obscure;
  final Widget? trailing;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    const foreground = Color(0xFFF2EFFB);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: foreground.withValues(alpha: 0.6)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontSize: 14, color: foreground),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                hintText: hint,
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: foreground.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// صندوق «تذكّر كلمة المرور» على لوحة الدخول الداكنة.
class _RememberBox extends StatelessWidget {
  const _RememberBox({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    const ink = Color(0xFFF2EFFB);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            // مربّع مرسوم لا Checkbox: الأخير يأخذ ألوانه من ثيم المادّة
            // الفاتح، ويكاد يختفي على هذه اللوحة الداكنة.
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 21,
              height: 21,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: value ? ink : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: ink.withValues(alpha: value ? 1 : 0.45),
                  width: 1.6,
                ),
              ),
              child: value
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Color(0xFF1A224B),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.rememberPassword,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: ink.withValues(alpha: 0.92),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.rememberPasswordHint,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
