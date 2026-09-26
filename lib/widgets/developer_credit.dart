import 'package:flutter/material.dart' hide Text;
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// رقم التواصل مع الجهة المطوّرة، كما يُكتب ويُعرض.
const String kDeveloperPhone = '00970593081003';

/// الرقم نفسه بصيغة الاتصال الدولية.
const String _dialNumber = '+970593081003';

/// «برمجة وتطوير: شركة ماتش سيستمز…» مع رقم تواصل يُضغط للاتصال.
///
/// شعار الشركة يظهر هنا، بجانب اسمها — لا في رأس شاشة الدخول، التي تعرّف
/// بالتطبيق نفسه.
class DeveloperCredit extends StatelessWidget {
  const DeveloperCredit({super.key, this.onDark = false});

  /// على خلفية داكنة (شاشة الدخول) النصّ فاتح؛ وإلا يتبع ألوان السمة.
  final bool onDark;

  Future<void> _call(BuildContext context) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: _dialNumber));
    if (!ok && context.mounted) {
      showAppToast(context, Strings.of(context).cannotOpenLink);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    final text = onDark
        ? const Color(0xFFF2EFFB).withValues(alpha: 0.72)
        : c.muted;
    final strong = onDark ? const Color(0xFFF2EFFB) : c.fg;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: onDark ? 0.92 : 1),
                borderRadius: BorderRadius.circular(6),
                border: onDark ? null : Border.all(color: c.border),
              ),
              child: Image.asset(
                'assets/brand/match-systems-logo.png',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${s.developedBy} '),
                    TextSpan(
                      text: s.developerName,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: strong,
                      ),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, height: 1.6, color: text),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: () => _call(context),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.phone_rounded, size: 13, color: text),
                const SizedBox(width: 5),
                Num(
                  kDeveloperPhone,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: strong,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
