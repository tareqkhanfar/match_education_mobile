import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/accounts_api.dart';
import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'teacher_kit.dart';
import 'bidi_text.dart';

/// حساب الدخول المربوط بسجلّ شخص: اسم المستخدم وآخر دخول وحالته، وإنشاؤه
/// أو إصدار كلمة مرور جديدة. كلمة المرور تظهر مرة واحدة في نافذة للنسخ.
class AccountCard extends StatefulWidget {
  const AccountCard({
    super.key,
    required this.doctype,
    required this.name,
    this.canManage = true,
  });

  /// Student / Instructor / Guardian / MS Staff Member.
  final String doctype;
  final String name;
  final bool canManage;

  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  late Future<Map<String, dynamic>> _future = _load();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() =>
      context.read<Api>().accountFor(widget.doctype, widget.name);

  Future<void> _act(bool hasAccount) async {
    if (hasAccount) {
      final ok = await confirmAction(
        context,
        title: L('إصدار كلمة مرور جديدة؟', 'Issue a new password?').of(context),
        body: L(
          'تتوقف كلمة المرور الحالية فوراً، ويُطلب تغيير الجديدة عند أول دخول.',
          'The current password stops working at once.',
        ).of(context),
        confirm: L('إصدار', 'Issue').of(context),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    final api = context.read<Api>();
    try {
      final res = hasAccount
          ? await api.resetAccountPassword(widget.doctype, widget.name)
          : await api.issueAccount(widget.doctype, widget.name);
      if (!mounted) return;
      await showCredentials(context, res.obj('credentials'));
      if (mounted) {
        setState(() {
          _future = _load();
        });
      }
    } on ApiError catch (e) {
      if (mounted) showAppToast(context, e.displayIn(context.isArabic));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Skeleton(height: 96, radius: 16);
        }
        if (snap.hasError) return const SizedBox.shrink();
        final d = snap.data!;
        final has = d.flag('hasAccount');
        final acc = d.obj('account');
        return AppCard(
          radius: 16,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.key_rounded, size: 18, color: c.primary),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      L('حساب الدخول', 'Sign-in account').of(context),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ),
                  if (has)
                    Pill(
                      acc.flag('enabled')
                          ? L('مفعّل', 'Active').of(context)
                          : L('معطّل', 'Disabled').of(context),
                      tone: acc.flag('enabled') ? Tone.success : Tone.muted,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (!has)
                Text(
                  L(
                    'لا يوجد حساب دخول بعد.',
                    'No sign-in account yet.',
                  ).of(context),
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                )
              else ...[
                Row(
                  children: [
                    Text(
                      L('اسم المستخدم: ', 'Username: ').of(context),
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                    Num(
                      acc.str('username'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: c.fg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      L('آخر دخول: ', 'Last sign-in: ').of(context),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                    Num(
                      acc.str('lastLogin').isEmpty
                          ? L('لم يسجّل دخولاً بعد', 'Never').of(context)
                          : acc
                                .str('lastLogin')
                                .substring(
                                  0,
                                  acc.str('lastLogin').length.clamp(0, 16),
                                ),
                      style: TextStyle(fontSize: 12, color: c.muted),
                    ),
                  ],
                ),
                if (acc.flag('mustChange')) ...[
                  const SizedBox(height: 6),
                  Pill(
                    L(
                      'سيغيّر كلمة المرور عند الدخول',
                      'Will change password at sign-in',
                    ).of(context),
                    tone: Tone.warm,
                  ),
                ],
              ],
              if (widget.canManage) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _act(has),
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            has
                                ? Icons.lock_reset_rounded
                                : Icons.person_add_rounded,
                            size: 18,
                          ),
                    label: Text(
                      has
                          ? L('كلمة مرور جديدة', 'New password').of(context)
                          : L('إنشاء حساب', 'Create account').of(context),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// The one moment a password is readable: shown with copy buttons.
Future<void> showCredentials(
  BuildContext context,
  Map<String, dynamic> creds,
) async {
  final c = context.c;
  Widget line(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Text('$label: ', style: TextStyle(fontSize: 13, color: c.muted)),
        Expanded(
          child: Num(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.copy_rounded, size: 18),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: value));
            showAppToast(context, L('تم النسخ', 'Copied').of(context));
          },
        ),
      ],
    ),
  );
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        L('بيانات الدخول', 'Sign-in details').of(context),
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: c.fg,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(
            L('اسم المستخدم', 'Username').of(context),
            creds.str('username'),
          ),
          line(L('كلمة المرور', 'Password').of(context), creds.str('password')),
          const SizedBox(height: 4),
          Text(
            L(
              'انسخها الآن — لا تُحفظ في النظام ولن تظهر مرة أخرى.',
              'Copy it now — it is not stored and will not be shown again.',
            ).of(context),
            style: TextStyle(fontSize: 11.5, height: 1.5, color: c.muted),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L('تم', 'Done').of(context)),
        ),
      ],
    ),
  );
}
