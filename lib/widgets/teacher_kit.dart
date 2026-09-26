import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../api/client.dart';
import '../l10n/strings.dart';
import '../models/json.dart';
import '../theme/tokens.dart';
import 'kit.dart';
import 'bidi_text.dart';

/// أدوات مشتركة لشاشات المعلّم: صفحة تُفتح فوق الغلاف، وتنفيذ عملية على
/// الخادم مع رسالتها، وتأكيد، وحقل إدخال بنفس شكل بقية التطبيق.

/// صفحة كاملة تُفتح فوق الغلاف، بترويسة مثل بقية الصفحات المدفوعة.
class TeacherPage extends StatelessWidget {
  const TeacherPage({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.bottom,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: c.border)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: c.muted),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: c.fg,
          ),
        ),
        actions: actions,
      ),
      body: SafeArea(top: false, bottom: bottom == null, child: body),
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(top: false, child: bottom!),
    );
  }
}

Future<T?> pushPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// رسالة الخادم العربية/الإنجليزية من ردّ ناجح، إن وُجدت.
String? serverMessage(BuildContext context, Map<String, dynamic>? data) {
  if (data == null) return null;
  final ar = data.strOr('message_ar');
  final en = data.strOr('message_en');
  return Strings.of(context).isArabic ? (ar ?? en) : (en ?? ar);
}

/// ينفّذ عملية على الخادم ويعرض نتيجتها في رسالة عابرة.
///
/// يعيد نتيجة العملية، أو `null` إن فشلت — والفشل معروض للمستخدم برسالة
/// الخادم نفسها (مثلاً «الفصل مغلق»)، لا برسالة عامة.
Future<T?> runAction<T>(
  BuildContext context,
  Future<T> Function() op, {
  String? success,
}) async {
  final s = Strings.of(context);
  try {
    final result = await op();
    if (context.mounted) {
      final fromServer = result is Map<String, dynamic>
          ? serverMessage(context, result)
          : null;
      final text = fromServer ?? success;
      if (text != null && text.isNotEmpty) showAppToast(context, text);
    }
    return result;
  } on ApiError catch (e) {
    if (context.mounted) showAppToast(context, e.displayIn(s.isArabic));
    return null;
  } catch (_) {
    if (context.mounted) showAppToast(context, s.errGeneric);
    return null;
  }
}

/// سؤال تأكيد قبل عملية لا تُتراجع بسهولة.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? body,
  required String confirm,
  bool danger = false,
}) async {
  final c = context.c;
  final s = Strings.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: c.fg,
        ),
      ),
      content: body == null
          ? null
          : Text(
              body,
              style: TextStyle(fontSize: 13, height: 1.6, color: c.muted),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: danger ? c.danger : c.primary,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// حقل إدخال بشكل حقول التطبيق.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.hint,
    this.lines = 1,
    this.keyboard,
    this.onChanged,
    this.initialValue,
    this.number = false,
    this.dense = false,
    this.errorText,
    this.suffix,
    this.textAlign = TextAlign.start,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final String? hint;
  final int lines;
  final TextInputType? keyboard;
  final ValueChanged<String>? onChanged;
  final String? initialValue;
  final bool number;
  final bool dense;
  final String? errorText;
  final String? suffix;
  final TextAlign textAlign;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      enabled: enabled,
      maxLines: lines,
      minLines: 1,
      textAlign: textAlign,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : keyboard,
      inputFormatters: number
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-٠-٩٫]'))]
          : null,
      onChanged: onChanged,
      style: TextStyle(fontSize: 13.5, color: c.fg),
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: c.card,
        errorText: errorText,
        suffixText: suffix,
        contentPadding: dense
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 9)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: border(c.border),
        enabledBorder: border(c.border),
        focusedBorder: border(c.primary),
      ),
    );
  }
}

/// يقرأ رقماً كتبه المستخدم، بما فيه الأرقام العربية الهندية والفاصلة
/// العربية (`٨٫٥`).
double? parseNumber(String raw) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (final ch in raw.trim().split('')) {
    final i = arabic.indexOf(ch);
    buf.write(i >= 0 ? '$i' : (ch == '٫' ? '.' : ch));
  }
  return double.tryParse(buf.toString());
}

/// عنوان قسم صغير داخل الشاشة.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// زر صغير بأيقونة ونص، لأدوات الشاشة.
class ToolButton extends StatelessWidget {
  const ToolButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = Tone.primary,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: onTap == null ? c.muted : fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: onTap == null ? c.muted : fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نص عادي كتبه المعلّم إلى HTML يحفظه الخادم: فقرة لكل سطر، مع تهريب
/// الرموز حتى لا يُقرأ «<» في كلامه وسماً.
String textToHtml(String text) {
  String esc(String v) => v
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
  return text
      .trim()
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .map((l) => '<p>${esc(l.trim())}</p>')
      .join();
}

/// تاريخ بصيغة الخادم `YYYY-MM-DD`.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// وقت بصيغة الخادم `HH:MM:SS`.
String isoTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

/// خانة تُفتح منها أداة اختيار (تاريخ، وقت…).
class PickerBox extends StatelessWidget {
  const PickerBox({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.placeholder = false,
  });

  final IconData icon;
  final String text;
  final VoidCallback? onTap;
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: c.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: placeholder ? c.muted : c.fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// عنوان حقل صغير فوقه.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
      child: Text(
        required ? '$text *' : text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: c.muted,
        ),
      ),
    );
  }
}

/// مفتاح تشغيل بعنوان ووصف.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: c.fg,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(fontSize: 11.5, color: c.muted)),
    );
  }
}

/// رقم وعنوانه في مربع صغير — لثلاثة أو أربعة أرقام في صف على الهاتف.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.tone = Tone.primary,
  });

  final String value;
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          FittedBox(
            child: Num(
              value,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: fg,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// صفّ من [StatTile] بعرض متساوٍ.
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.tiles});

  final List<StatTile> tiles;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, t) in tiles.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: t),
      ],
    ],
  );
}

const _weekdaysAr = [
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _weekdaysEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// «الثلاثاء 2026-09-29».
String weekdayDate(BuildContext context, String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final names = Strings.of(context).isArabic ? _weekdaysAr : _weekdaysEn;
  // علامة LTR قبل التاريخ: بعد اسم يوم عربي تتحوّل أرقامه إلى أرقام عربية
  // الاتجاه فينقلب ترتيبها (29-09-2026).
  return '${names[d.weekday - 1]} \u200E$iso';
}

/// شريط اليوم: السابق، واليوم (يُضغط لاختيار تاريخ)، والتالي.
class DayBar extends StatelessWidget {
  const DayBar({
    super.key,
    required this.day,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
    this.nextEnabled = true,
  });

  final DateTime day;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onPick;
  final bool nextEnabled;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: L('اليوم السابق', 'Previous day').of(context),
            onPressed: onPrev,
            // الأيقونة تنعكس وحدها في العربية (matchTextDirection).
            icon: Icon(Icons.chevron_left_rounded, color: c.muted),
          ),
          Expanded(
            child: InkWell(
              onTap: onPick,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.event_rounded, size: 17, color: c.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        weekdayDate(context, isoDate(day)),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: c.fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: L('اليوم التالي', 'Next day').of(context),
            onPressed: nextEnabled ? onNext : null,
            icon: Icon(
              Icons.chevron_right_rounded,
              color: nextEnabled ? c.muted : c.border,
            ),
          ),
        ],
      ),
    );
  }
}

/// نص يُعرض من اليسار إلى اليمين كوحدة داخل سطر عربي (حجم ملف، رمز، رقم
/// بوحدة) — عزل LRI…PDI يمنع تبعثر «12 B» إلى «B … 12».
String ltr(String s) => '\u2066$s\u2069';

/// «2026-08-05 22:55:29.91» ← «2026-08-05 22:55».
String shortStamp(String raw) => raw.length > 16 ? raw.substring(0, 16) : raw;
