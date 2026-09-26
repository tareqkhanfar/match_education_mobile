import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../state/app_state.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/kit.dart';
import '../state/saved_credentials.dart';
import '../widgets/bidi_text.dart';

/// تغيير كلمة المرور.
///
/// حين تكون `mustChangePassword` صحيحة تُعرض كبوّابة لا يمكن تجاوزها —
/// كما يفعل الويب — لأن الحساب ما زال على الكلمة التي أصدرتها المدرسة.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, this.forced = false});

  /// بوّابة إجبارية: لا زر رجوع ولا خروج إلا بتسجيل الخروج.
  final bool forced;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// تحقّق محلي قبل إزعاج الخادم برد مرفوض.
  String? _validate(Strings s) {
    if (_current.text.isEmpty) return s.enterCurrentPassword;
    if (_next.text.length < 8) return s.newPasswordTooShort;
    if (_next.text == _current.text) {
      return s.newMustDiffer;
    }
    if (_next.text != _confirm.text) return s.passwordsDoNotMatch;
    return null;
  }

  Future<void> _submit() async {
    final s = Strings.of(context);
    final problem = _validate(Strings.of(context));
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<Api>().changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      // كلمة المرور المحفوظة صارت قديمة. تحديثها لا تركها: من فعّل التذكّر
      // كان سيجد الحقل معبّأً بكلمة لم تعد صالحة عند كل دخول، فيرفضه الخادم
      // ويظنّ العطل في الحساب.
      await SavedCredentials.updatePasswordIfSaved(_next.text);
      if (!mounted) return;
      context.read<AppState>().clearMustChangePassword();
      if (!widget.forced) Navigator.of(context).maybePop();
      showAppToast(context, s.passwordChanged);
    } on ApiError catch (e) {
      if (mounted) {
        final message = e.displayIn(context.isArabic);
        setState(() {
          _saving = false;
          _error = message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = context.c;
    return PopScope(
      // البوّابة الإجبارية لا تُغلق بزر الرجوع.
      canPop: !widget.forced,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: widget.forced
            ? null
            : AppBar(
                backgroundColor: c.card,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: Border(bottom: BorderSide(color: c.border)),
                title: Text(
                  s.changePassword,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.fg,
                  ),
                ),
              ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            children: [
              if (widget.forced) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.warmSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 22, color: c.warmFg),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          s.stillSchoolPassword + s.changeToContinue,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.7,
                            fontWeight: FontWeight.w700,
                            color: c.warmFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
              ],
              _Field(
                controller: _current,
                label: s.currentPassword,
                icon: Icons.lock_outline_rounded,
              ),
              const SizedBox(height: 13),
              _Field(
                controller: _next,
                label: s.newPassword,
                icon: Icons.lock_rounded,
                helper: s.atLeast8,
              ),
              const SizedBox(height: 13),
              _Field(
                controller: _confirm,
                label: s.confirmPassword,
                icon: Icons.lock_rounded,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: c.dangerSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: c.danger,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: s.save,
                loading: _saving,
                onPressed: _submit,
              ),
              if (widget.forced) ...[
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => context.read<AppState>().signOut(),
                    child: Text(
                      s.signOut,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatefulWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.icon,
    this.helper,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final String? helper;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: TextStyle(fontSize: 12.5, color: c.muted)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 18, color: c.muted),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  obscureText: _obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: widget.onSubmitted,
                  style: TextStyle(fontSize: 13.5, color: c.fg),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _obscure = !_obscure),
                child: Icon(
                  _obscure
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 18,
                  color: c.muted,
                ),
              ),
            ],
          ),
        ),
        if (widget.helper != null) ...[
          const SizedBox(height: 6),
          Text(widget.helper!, style: TextStyle(fontSize: 11, color: c.muted)),
        ],
      ],
    );
  }
}
