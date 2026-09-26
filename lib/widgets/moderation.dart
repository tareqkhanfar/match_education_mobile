import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// الإبلاغ عن محتوى وحظر كاتبه، من أي شاشة تعرض ما يكتبه الناس.
///
/// الأداتان في يد القارئ لا الطاقم: هذا ما يشترطه المتجران على أي تطبيق
/// يحمل محتوى يكتبه مستخدموه، وهو أيضاً الفارق العملي — طالب يقرأ تعليقاً
/// مسيئاً الآن لا ينتظر أن يفتح أحدٌ في الإدارة شاشةً ما.

/// المفاتيح كما يعرفها الخادم؛ التسميات تُترجم عند العرض فقط.
const _reasons = <String>[
  'Abuse',
  'Harassment',
  'Spam',
  'Inappropriate',
  'Privacy',
  'Other',
];

String _reasonLabel(Strings s, String key) => switch (key) {
  'Abuse' => s.reasonAbuse,
  'Harassment' => s.reasonHarassment,
  'Spam' => s.reasonSpam,
  'Inappropriate' => s.reasonInappropriate,
  'Privacy' => s.reasonPrivacy,
  _ => s.reasonOther,
};

/// ورقة البلاغ. تعيد `true` إن أُرسل بلاغ.
Future<bool> showReportSheet(
  BuildContext context, {
  required String contentType,
  required String reference,
}) async {
  final sent = await showAppSheet<bool>(
    context,
    child: _ReportSheet(contentType: contentType, reference: reference),
  );
  return sent ?? false;
}

/// تأكيد الحظر ثم تنفيذه. تعيد `true` إن حُظر المستخدم فعلاً.
///
/// التأكيد ليس شكلياً: الحظر يقطع وصول رسائل هذا الشخص أيضاً، وأسرةٌ تحظر
/// مكتب المدرسة بالخطأ لن تعرف أنها فعلت إلا حين تفوتها رسالة.
Future<bool> confirmBlock(
  BuildContext context, {
  required String user,
  required String name,
}) async {
  final s = Strings.of(context);
  final c = context.c;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.blockUserNamed(name), style: const TextStyle(fontSize: 16)),
      content: Text(
        s.blockExplain,
        style: const TextStyle(fontSize: 13, height: 1.7),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(s.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(s.blockUser, style: TextStyle(color: c.danger)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;

  try {
    await context.read<Api>().blockUser(user);
  } catch (e) {
    if (context.mounted) showAppToast(context, '$e');
    return false;
  }
  if (context.mounted) showAppToast(context, s.blocked);
  return true;
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.contentType, required this.reference});

  final String contentType;
  final String reference;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String _reason = _reasons.first;
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = Strings.of(context);
    setState(() => _sending = true);
    try {
      final res = await context.read<Api>().reportContent(
        contentType: widget.contentType,
        reference: widget.reference,
        reason: _reason,
        details: _details.text.trim().isEmpty ? null : _details.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      showAppToast(
        context,
        res['already'] == true ? s.reportAlready : s.reportSent,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showAppToast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(title: s.reportContent),
        const SizedBox(height: 6),
        Text(s.reportWhy, style: TextStyle(fontSize: 12.5, color: c.muted)),
        const SizedBox(height: 10),
        for (final r in _reasons)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _sending ? null : () => setState(() => _reason = r),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Icon(
                    _reason == r
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 19,
                    color: _reason == r ? c.primary : c.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _reasonLabel(s, r),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: _reason == r
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: c.fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        TextField(
          controller: _details,
          enabled: !_sending,
          maxLines: 3,
          maxLength: 1000,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: s.reportDetails,
            hintStyle: TextStyle(fontSize: 12.5, color: c.muted),
            filled: true,
            fillColor: c.secondary,
            counterText: '',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        PrimaryButton(
          label: s.sendReport,
          onPressed: _sending ? null : _send,
          loading: _sending,
        ),
      ],
    );
  }
}

/// قواعد المشاركة، تُعرض مرة واحدة لكل مستخدم قبل أول دخول إلى المجتمع.
///
/// الشرط الذي تفرضه المتاجر هو أن يوافق المستخدم صراحةً على ألّا محتوى
/// مسيئاً، لا أن تُدفن الجملة في صفحة شروط. ولهذا هي نافذة لا تُغلق
/// بالضغط خارجها، والموافقة محفوظة لهذا الحساب وحده — حساب آخر على
/// الجهاز نفسه يوافق بنفسه.
class CommunityRulesGate {
  static const _prefix = 'match-edu-rules-accepted:';

  static Future<bool> accepted(String user) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_prefix$user') ?? false;
  }

  static Future<void> accept(String user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_prefix$user', true);
  }

  /// تُعرض النافذة إن لم يوافق هذا المستخدم بعد.
  static Future<void> ensure(BuildContext context, String user) async {
    if (user.isEmpty || await accepted(user)) return;
    if (!context.mounted) return;
    final s = Strings.of(context);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(s.communityRules, style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Text(
            s.communityRulesBody,
            style: const TextStyle(fontSize: 13, height: 1.8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.communityRulesAgree),
          ),
        ],
      ),
    );
    await accept(user);
  }
}
