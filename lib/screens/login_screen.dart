import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../state/server_settings.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import 'server_settings_sheet.dart';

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
    await app.signIn(_email.text.trim(), _password.text);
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
                        onToggleObscure: () =>
                            setState(() => _obscure = !_obscure),
                        onSubmit: _submit,
                        signingIn: app.signingIn,
                        error: app.signInError,
                      ),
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
        Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Image.asset(
            'assets/brand/match-systems-logo.png',
            fit: BoxFit.contain,
          ),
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
    required this.onToggleObscure,
    required this.onSubmit,
    required this.signingIn,
    required this.error,
  });

  final TextEditingController email;
  final TextEditingController password;
  final bool obscure;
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
