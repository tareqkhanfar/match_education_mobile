import 'package:flutter/material.dart';

/// Design tokens taken from the Claude Design prototype
/// (`Match Education Mobile.dc.html`), which in turn reuses the web app's
/// palette in `src/styles.css`.
///
/// The prototype declares colours in `oklch()`. Dart has no oklch literal, so
/// each value was converted through OKLab to sRGB rather than eyeballed — the
/// original oklch is kept in a comment beside every token so the two can be
/// checked against each other.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.page,
    required this.bg,
    required this.card,
    required this.fg,
    required this.muted,
    required this.border,
    required this.secondary,
    required this.primary,
    required this.primarySoft,
    required this.accent,
    required this.warm,
    required this.warmSoft,
    required this.warmFg,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.sidebar,
  });

  final Color page;
  final Color bg;
  final Color card;
  final Color fg;
  final Color muted;
  final Color border;
  final Color secondary;
  final Color primary;
  final Color primarySoft;
  final Color accent;
  final Color warm;
  final Color warmSoft;
  final Color warmFg;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color sidebar;

  static const light = AppColors(
    page: Color(0xFFE9E7F2), // #e9e7f2
    bg: Color(0xFFF8FAFE), // oklch(0.985 0.006 265)
    card: Color(0xFFFFFFFF), // #ffffff
    fg: Color(0xFF192133), // oklch(0.25 0.035 265)
    muted: Color(0xFF646C7E), // oklch(0.53 0.03 268)
    border: Color(0xFFE1E4ED), // oklch(0.92 0.012 268)
    secondary: Color(0xFFEEF2FA), // oklch(0.96 0.012 265)
    primary: Color(0xFF5162DB), // oklch(0.55 0.185 273)
    primarySoft: Color(0xFFE8EFFF), // oklch(0.955 0.035 273)
    accent: Color(0xFF00A8A8), // oklch(0.66 0.115 195)
    warm: Color(0xFFF7A830), // oklch(0.79 0.155 72)
    warmSoft: Color(0xFFFFF1D2), // oklch(0.965 0.045 82)
    warmFg: Color(0xFF3D2104), // oklch(0.28 0.06 62)
    success: Color(0xFF30A15B), // oklch(0.63 0.145 152)
    successSoft: Color(0xFFD7FBE2), // oklch(0.955 0.05 155)
    danger: Color(0xFFD8444B), // oklch(0.6 0.185 22)
    dangerSoft: Color(0xFFFFE9E7), // oklch(0.96 0.035 22)
    info: Color(0xFF3A81D7), // oklch(0.6 0.15 255)
    infoSoft: Color(0xFFDFF2FF), // oklch(0.955 0.04 255)
    sidebar: Color(0xFF1A224B), // oklch(0.27 0.075 272)
  );

  static const dark = AppColors(
    page: Color(0xFF15122A), // #15122a
    bg: Color(0xFF0E121F), // oklch(0.185 0.028 272)
    card: Color(0xFF191D2D), // oklch(0.235 0.032 272)
    fg: Color(0xFFECEEF4), // oklch(0.95 0.008 270)
    muted: Color(0xFFA3A7B5), // oklch(0.73 0.02 270)
    border: Color(0x24FFFFFF), // oklch(1 0 0 / 14%)
    secondary: Color(0xFF252A3D), // oklch(0.29 0.035 272)
    primary: Color(0xFF899CFF), // oklch(0.72 0.145 274)
    primarySoft: Color(0xFF282F56), // oklch(0.32 0.07 274)
    accent: Color(0xFF3FC0C0), // oklch(0.74 0.11 195)
    warm: Color(0xFFFBB54A), // oklch(0.82 0.145 74)
    warmSoft: Color(0xFF493006), // oklch(0.33 0.065 74)
    warmFg: Color(0xFFFDE4BB), // oklch(0.93 0.06 80)
    success: Color(0xFF52C180), // oklch(0.73 0.14 155)
    successSoft: Color(0xFF0A371F), // oklch(0.3 0.065 155)
    danger: Color(0xFFF46769), // oklch(0.69 0.175 22)
    dangerSoft: Color(0xFF532121), // oklch(0.32 0.075 22)
    info: Color(0xFF62A4F7), // oklch(0.71 0.14 255)
    infoSoft: Color(0xFF152E4E), // oklch(0.3 0.065 255)
    sidebar: Color(0xFF080B1A), // oklch(0.155 0.032 272)
  );

  /// The prototype's `toneOf`: every tone maps to a (soft background,
  /// foreground) pair, used by pills, KPI icons and status chips alike.
  (Color, Color) tone(Tone tone) => switch (tone) {
    Tone.primary => (primarySoft, primary),
    Tone.success => (successSoft, success),
    Tone.warm => (warmSoft, warmFg),
    Tone.danger => (dangerSoft, danger),
    Tone.info => (infoSoft, info),
    Tone.muted => (secondary, muted),
  };

  /// لون مصمت للأشرطة والتعبئة: كالنص إلا «الدافئ»، فنصّه بنّي داكن للقراءة
  /// على خلفية فاتحة ويبدو شريطه أسود.
  Color solid(Tone tone) => tone == Tone.warm ? warm : this.tone(tone).$2;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return t < 0.5 ? this : other;
  }
}

/// The prototype's tone vocabulary. Every coloured element picks one of these
/// rather than a raw colour, which is what keeps the five roles visually
/// consistent.
enum Tone { primary, success, warm, danger, info, muted }

Tone toneFromName(String? name) => switch (name) {
  'primary' => Tone.primary,
  'success' => Tone.success,
  'warm' => Tone.warm,
  'danger' => Tone.danger,
  'info' => Tone.info,
  _ => Tone.muted,
};

/// Convenience accessor so widgets read `context.c.primary`.
extension AppColorsX on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
}

class AppTheme {
  static ThemeData build(Brightness brightness) {
    final colors = brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light;
    return ThemeData(
      brightness: brightness,
      scaffoldBackgroundColor: colors.bg,
      fontFamily: 'Cairo',
      colorScheme: ColorScheme.fromSeed(
        seedColor: colors.primary,
        brightness: brightness,
      ).copyWith(surface: colors.card),
      extensions: [colors],
      splashFactory: InkRipple.splashFactory,
    );
  }
}
