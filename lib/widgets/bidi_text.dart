import 'package:flutter/material.dart' as m;

import '../models/json.dart';

final _arabic = RegExp('[؀-ۿ]');

/// `Text` الخاص بالتطبيق: يطابق `Text` في Flutter، ويعزل التواريخ والسنوات
/// والأوقات داخل السطر العربي.
///
/// بعد حرف عربي تصير الأرقام «أرقاماً عربية» في خوارزمية الاتجاه، فلا تعود
/// الشرطة تصل بينها، ويُعرض «2026-2027 (الفصل الاول)» على أنه «2027-2026».
/// الإصلاح هنا يشمل كل شاشة دفعة واحدة؛ النص الإنجليزي والرقمي الخالص لا يُمسّ.
/// الشاشات تستورد `material.dart` مع `hide Text` وتستورد هذا الملف.
class Text extends m.StatelessWidget {
  const Text(
    String this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.selectionColor,
  }) : textSpan = null;

  const Text.rich(
    m.InlineSpan this.textSpan, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.selectionColor,
  }) : data = null;

  final String? data;
  final m.InlineSpan? textSpan;
  final m.TextStyle? style;
  final m.StrutStyle? strutStyle;
  final m.TextAlign? textAlign;
  final m.TextDirection? textDirection;
  final m.Locale? locale;
  final bool? softWrap;
  final m.TextOverflow? overflow;
  final m.TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final m.TextWidthBasis? textWidthBasis;
  final m.Color? selectionColor;

  @override
  m.Widget build(m.BuildContext context) {
    final span = textSpan;
    if (span != null) {
      return m.Text.rich(
        span,
        style: style,
        strutStyle: strutStyle,
        textAlign: textAlign,
        textDirection: textDirection,
        locale: locale,
        softWrap: softWrap,
        overflow: overflow,
        textScaler: textScaler,
        maxLines: maxLines,
        semanticsLabel: semanticsLabel,
        textWidthBasis: textWidthBasis,
        selectionColor: selectionColor,
      );
    }
    final text = data!;
    return m.Text(
      _arabic.hasMatch(text) ? text.bidi : text,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel ?? (text != text.bidi ? text : null),
      textWidthBasis: textWidthBasis,
      selectionColor: selectionColor,
    );
  }
}
