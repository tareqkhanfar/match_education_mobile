import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../api/api.dart';
import '../api/client.dart';
import '../l10n/strings.dart';
import '../theme/tokens.dart';
import 'bidi_text.dart';

/// The prototype's shared visual vocabulary: pills, cards, KPI tiles, section
/// headers, sheets and toasts. Sizes, radii and weights are transcribed from
/// the inline styles in `Match Education Mobile.dc.html`.

/// Tabular-lining numerals, forced LTR — the prototype's `.num` class. Arabic
/// text runs right-to-left but figures like "92/100" and "1,500 ₪" must not.
class Num extends StatelessWidget {
  const Num(this.text, {super.key, this.style, this.textAlign});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Text(
      text,
      textAlign: textAlign,
      style: (style ?? const TextStyle()).copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

/// Rounded status chip. `padding:4px 9px;border-radius:99px;font-size:10.5px`.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.tone});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = context.c.tone(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

/// The standard surface: `border-radius:20px;border:1px solid border`.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.borderColor,
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? borderColor;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border),
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: content,
      ),
    );
  }
}

/// A KPI tile: label + tinted icon, then the value and a note.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.note,
    required this.icon,
    required this.tone,
  });

  final String label;
  final String value;
  final String note;
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return AppCard(
      radius: 19,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.muted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: fg),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Num(
            value,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: c.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// A row in "يحتاج انتباهك": tinted icon, title, subtitle, chevron.
class AttentionRow extends StatelessWidget {
  const AttentionRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tone,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = c.tone(tone);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: fg),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              // يرسم «>» في الإنجليزية و«<» في العربية: الأيقونة تنعكس مع اتجاه النص.
              Icon(Icons.chevron_right_rounded, size: 18, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card header with a title and a trailing text action.
class CardHeader extends StatelessWidget {
  const CardHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: c.primary,
              ),
            ),
          ),
      ],
    );
  }
}

/// Square monogram tile used for avatars throughout the prototype.
/// صورة الشخص، وإن لم تكن فحرفا اسمه.
///
/// الخادم يرسل `image` في الجلسة منذ البداية، لكن الواجهة كانت ترسم
/// [Monogram] دائماً — فبدا للمستخدم أن التطبيق لا يعرف صورته أصلاً. هذا
/// العنصر يجعل الصورة هي الأصل والأحرف بديلاً عند غيابها أو تعذّر تحميلها.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.initials,
    this.image,
    this.size = 40,
    this.fontSize = 13.5,
  });

  final String initials;
  final String? image;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final fallback = Monogram(initials, size: size, fontSize: fontSize);
    if (image == null || image!.trim().isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.35),
      child: SizedBox(
        width: size,
        height: size,
        child: RemoteImage(url: image, width: size, height: size),
      ),
    );
  }
}

class Monogram extends StatelessWidget {
  const Monogram(
    this.initials, {
    super.key,
    this.size = 40,
    this.fontSize = 13.5,
  });

  final String initials;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(size * 0.35),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: c.primary,
        ),
      ),
    );
  }
}

/// A thin progress track, as used by grades and assignment progress.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
  });

  /// 0..1
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        backgroundColor: context.c.secondary,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// The prototype's toast: a dark pill floating above the tab bar.
void showAppToast(BuildContext context, String message) {
  final c = context.c;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xEB140E2D),
      elevation: 0,
      duration: const Duration(milliseconds: 2200),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      content: Row(
        children: [
          Icon(Icons.check_circle_rounded, size: 19, color: c.warm),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// رسالة العناصر التي لا خادم خلفها بعد.
///
/// تبقى ثابتة عربية لأنها تُستدعى من مواضع بلا `BuildContext`؛ الشاشات
/// التي تملك سياقاً تستخدم `Strings.of(context).nextPhase`.
const kNextPhaseMessage = 'هذه الشاشة ضمن المرحلة القادمة';

/// حالة خطأ موحّدة لكل الشاشات.
///
/// تعرض رسالة الخادم العربية إن وُجدت، وتُظهر زر إعادة المحاولة فقط حين
/// يكون للإعادة معنى (شبكة أو مهلة أو خطأ خادم) — فإعادة المحاولة على
/// "غير مصرّح" لا تفيد المستخدم بشيء.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.error,
    required this.title,
    this.onRetry,
  });

  final Object? error;
  final String title;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error is ApiError ? error as ApiError : null;
    final retryable = e?.canRetry ?? true;
    return EmptyState(
      icon: switch (e?.kind) {
        ApiFailure.network => Icons.wifi_off_rounded,
        ApiFailure.timeout => Icons.hourglass_disabled_rounded,
        ApiFailure.auth => Icons.lock_outline_rounded,
        _ => Icons.cloud_off_rounded,
      },
      title: title,
      subtitle: e?.displayIn(Strings.of(context).isArabic),
      onRetry: retryable ? onRetry : null,
    );
  }
}

/// A bottom sheet matching the prototype: 26px top corners, grab area, title.
Future<T?> showAppSheet<T>(BuildContext context, {required Widget child}) {
  final c = context.c;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: c.card,
    barrierColor: const Color(0x73140C2D),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) {
      final media = MediaQuery.of(context);
      // أسفل الورقة فوق شريط أزرار النظام، لا تحته: على هاتف بأزرار تنقّل
      // كان آخر سطر في كل ورقة يختفي خلفها. ومع لوحة المفاتيح تكفي مساحتها،
      // فالأكبر من الاثنين لا مجموعهما.
      final bottom = media.viewInsets.bottom > media.viewPadding.bottom
          ? media.viewInsets.bottom
          : media.viewPadding.bottom;
      return Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 20,
          bottom: bottom + 26,
        ),
        child: child,
      );
    },
  );
}

/// Sheet title row with a close button, as every sheet in the prototype has.
class SheetHeader extends StatelessWidget {
  const SheetHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: c.fg,
            ),
          ),
        ),
        action ??
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.secondary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.close_rounded, size: 19, color: c.muted),
              ),
            ),
      ],
    );
  }
}

/// Full-width primary button, `padding:15px;border-radius:16px`.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.color,
    this.foreground,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final Color? foreground;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final bg = color ?? c.primary;
    final fg = foreground ?? Colors.white;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          disabledBackgroundColor: bg.withValues(alpha: 0.6),
          foregroundColor: fg,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: loading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: fg),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Empty and error states — the prototype has no screen for these, so they
/// follow its card idiom rather than inventing a new one.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onRetry,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.secondary,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 30, color: c.muted),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: c.fg,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.7, color: c.muted),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.primary,
                  side: BorderSide(color: c.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
                child: Text(
                  Strings.of(context).retry,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton block for loading states.
/// صورة مخزّنة على الخادم.
///
/// ملفات `/private/files` لا تُقدَّم إلا لجلسة موثّقة، فنمرّر ترويسة الجلسة
/// يدوياً — لا يوجد جرّة كوكيز على الهاتف.
class RemoteImage extends StatelessWidget {
  const RemoteImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final api = context.read<Api>();
    final resolved = api.client.fileUrl(url);
    if (resolved.isEmpty) {
      return _placeholder(c, Icons.image_not_supported_rounded);
    }
    return Image.network(
      resolved,
      headers: api.client.fileHeaders,
      fit: fit,
      width: width,
      height: height,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : _placeholder(c, null),
      errorBuilder: (context, _, _) =>
          _placeholder(c, Icons.broken_image_rounded),
    );
  }

  Widget _placeholder(AppColors c, IconData? icon) => Container(
    width: width,
    height: height,
    color: c.bg,
    alignment: Alignment.center,
    child: icon == null
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon, size: 22, color: c.muted),
  );
}

/// عارض صور بملء الشاشة مع تكبير وتمرير بين الصور.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.urls, this.initial = 0});

  final List<String> urls;
  final int initial;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _pages = PageController(
    initialPage: widget.initial,
  );
  late int _index = widget.initial;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.urls.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: RemoteImage(url: widget.urls[i], fit: BoxFit.contain),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  if (widget.urls.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 12, left: 12),
                      child: Num(
                        '${_index + 1} / ${widget.urls.length}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 80, this.radius = 18});

  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 0.9).animate(_controller),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: c.secondary,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}
