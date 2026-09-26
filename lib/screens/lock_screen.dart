import 'package:flutter/material.dart' hide Text;

import '../l10n/strings.dart';
import '../state/app_lock.dart';
import '../theme/tokens.dart';
import '../widgets/bidi_text.dart';

/// شاشة القفل: تحجب الواجهة حتى يتحقّق صاحب الجهاز.
///
/// تطلب البصمة تلقائياً عند الظهور — من فتح تطبيقه يريد الدخول، لا الضغط على
/// زرّ ليطلب الدخول. والزرّ يبقى لمن ألغى الطلب أو فشلت بصمته.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _asking = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (_asking) return;
    setState(() {
      _asking = true;
      _failed = false;
    });
    final ok = await AppLock.instance.authenticate(
      Strings.of(context).biometricPrompt,
    );
    if (!mounted) return;
    setState(() {
      _asking = false;
      _failed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(
                    Icons.fingerprint_rounded,
                    size: 44,
                    color: c.primary,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  s.locked,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _failed ? s.biometricFailed : s.biometricPrompt,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color: _failed ? c.danger : c.muted,
                  ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: 190,
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _asking ? null : _ask,
                    style: FilledButton.styleFrom(
                      backgroundColor: c.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _asking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.lock_open_rounded, size: 19),
                    label: Text(
                      s.unlock,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
