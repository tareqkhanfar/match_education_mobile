import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import '../theme/tokens.dart';

// عنوان مكتوب أو ملصوق نصاً: http(s)://… أو www.… — يقف قبل علامات الترقيم
// في آخره، فلا تدخل نقطة الجملة في الرابط.
final _url = RegExp(
  r'''(?:https?://|www\.)[^\s<>"'«»]+[^\s<>"'«».,;:!?،؛)\]]''',
  caseSensitive: false,
);

/// HTML المنشور نصّاً تبقى فيه عناوين الروابط: «اضغط هنا» المرتبطة بعنوان
/// كانت تفقده حين تُنزع الوسوم، فيُكتب العنوان بجانب نصّها.
String htmlToLinkText(String html) {
  final withLinks = html.replaceAllMapped(
    RegExp(
      r'''<a\b[^>]*href=["']([^"']+)["'][^>]*>(.*?)</a>''',
      caseSensitive: false,
      dotAll: true,
    ),
    (m) {
      final href = m.group(1)!.trim();
      final text = stripHtml(m.group(2) ?? '').trim();
      if (!href.toLowerCase().startsWith('http')) return text;
      return text.isEmpty || text == href ? href : '$text ($href)';
    },
  );
  return stripHtml(withLinks);
}

Uri _uriOf(String raw) =>
    Uri.parse(raw.toLowerCase().startsWith('www.') ? 'https://$raw' : raw);

/// نص فيه عناوين تُفتح بلمسة — في المتصفح، خارج التطبيق.
class LinkifiedText extends StatefulWidget {
  const LinkifiedText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final c = context.c;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _url.allMatches(widget.text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      }
      final raw = m.group(0)!;
      final tap = TapGestureRecognizer()
        ..onTap = () =>
            launchUrl(_uriOf(raw), mode: LaunchMode.externalApplication);
      _recognizers.add(tap);
      spans.add(
        TextSpan(
          // يبقى العنوان من اليسار إلى اليمين داخل سطر عربي.
          text: '\u2066$raw\u2069',
          style: TextStyle(
            color: c.primary,
            decoration: TextDecoration.underline,
            decorationColor: c.primary,
          ),
          recognizer: tap,
        ),
      );
      last = m.end;
    }
    if (last < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(last)));
    }
    return Text.rich(
      TextSpan(children: spans, style: widget.style),
      maxLines: widget.maxLines,
      overflow: widget.overflow,
    );
  }
}
