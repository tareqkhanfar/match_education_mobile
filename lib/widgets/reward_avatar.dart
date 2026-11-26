import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/rewards_api.dart';

/// The pupil's character (التحفيز) — the same drawing as the web's
/// `reward-avatar.tsx`, built from the same path data, so a child sees the
/// same character on the phone and on the school's screen.
///
/// A pupil who never chose one still has a stable character: [defaultAvatar]
/// derives it from the record id with the web's hash.

const _bodies = [
  (Color(0xFF60A5FA), Color(0xFF3B82F6)),
  (Color(0xFFF472B6), Color(0xFFEC4899)),
  (Color(0xFF4ADE80), Color(0xFF22C55E)),
  (Color(0xFFFBBF24), Color(0xFFF59E0B)),
  (Color(0xFFA78BFA), Color(0xFF8B5CF6)),
  (Color(0xFFFB923C), Color(0xFFF97316)),
  (Color(0xFF2DD4BF), Color(0xFF14B8A6)),
  (Color(0xFFF87171), Color(0xFFEF4444)),
];
const _backgrounds = [
  Color(0xFFE0F2FE),
  Color(0xFFFCE7F3),
  Color(0xFFDCFCE7),
  Color(0xFFFEF9C3),
  Color(0xFFEDE9FE),
  Color(0xFFFFEDD5),
];

/// Swatches the character editor offers, in part order.
List<Color> get avatarBodyColors => [for (final b in _bodies) b.$1];
List<Color> get avatarBackgrounds => _backgrounds;

/// FNV-1a over UTF-16 code units, 32-bit — `hash()` in the web file.
int _hash(String text) {
  var h = 2166136261;
  for (final unit in text.codeUnits) {
    h ^= unit;
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

AvatarSpec defaultAvatar(String seed) {
  final h = _hash(seed.isEmpty ? 'x' : seed);
  return AvatarSpec(
    body: h % 8,
    eyes: (h >> 3) % 6,
    mouth: (h >> 6) % 6,
    bg: (h >> 9) % 6,
  );
}

class RewardAvatar extends StatelessWidget {
  const RewardAvatar({
    super.key,
    required this.seed,
    this.spec,
    this.size = 64,
    this.bare = false,
  });

  final String seed;
  final AvatarSpec? spec;
  final double size;

  /// The character without its round background.
  final bool bare;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _AvatarPainter(spec ?? defaultAvatar(seed), bare),
    ),
  );
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(this.spec, this.bare);

  final AvatarSpec spec;
  final bool bare;

  static const _ink = Color(0xFF1F2937);
  static const _pink = Color(0xFFFB7185);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final (fill, shade) = _bodies[spec.body % _bodies.length];

    if (!bare) {
      _circle(canvas, 50, 50, 50, _backgrounds[spec.bg % _backgrounds.length]);
    }
    if (spec.acc == 'halo') _accessory(canvas, 'halo');
    // ears
    _circle(canvas, 31, 33, 8, shade);
    _circle(canvas, 69, 33, 8, shade);
    _circle(canvas, 31, 33, 4, const Color(0x55FFFFFF));
    _circle(canvas, 69, 33, 4, const Color(0x55FFFFFF));
    // body, its shading, belly and cheeks
    _fill(
      canvas,
      'M19 62 C19 38 33 27 50 27 C67 27 81 38 81 62 C81 81 67 91 50 91 C33 91 19 81 19 62 Z',
      fill,
    );
    _fill(
      canvas,
      'M19 62 C19 81 33 91 50 91 C67 91 81 81 81 62 C77 78 66 86 50 86 C34 86 23 78 19 62 Z',
      shade.withValues(alpha: 0.55),
    );
    _ellipse(canvas, 50, 76, 16, 10, Colors.white.withValues(alpha: 0.32));
    _circle(canvas, 33, 64, 4.2, _pink.withValues(alpha: 0.45));
    _circle(canvas, 67, 64, 4.2, _pink.withValues(alpha: 0.45));
    _eyes(canvas, spec.eyes);
    _mouth(canvas, spec.mouth);
    if (spec.acc != 'halo') _accessory(canvas, spec.acc);
    canvas.restore();
  }

  void _eyes(Canvas canvas, int kind) {
    switch (kind) {
      case 1:
        _stroke(canvas, 'M35 55 Q40 49 45 55', _ink, 3);
        _stroke(canvas, 'M55 55 Q60 49 65 55', _ink, 3);
      case 2:
        _circle(canvas, 40, 53, 6.5, Colors.white);
        _circle(canvas, 60, 53, 6.5, Colors.white);
        _circle(canvas, 41, 54, 4, _ink);
        _circle(canvas, 61, 54, 4, _ink);
        _circle(canvas, 42.5, 52.3, 1.4, Colors.white);
        _circle(canvas, 62.5, 52.3, 1.4, Colors.white);
      case 3:
        _stroke(canvas, 'M35 54 H45', _ink, 3);
        _stroke(canvas, 'M55 54 H65', _ink, 3);
      case 4:
        _fill(
          canvas,
          'M40 47 L42 52 L47 54 L42 56 L40 61 L38 56 L33 54 L38 52 Z',
          _ink,
        );
        _fill(
          canvas,
          'M60 47 L62 52 L67 54 L62 56 L60 61 L58 56 L53 54 L58 52 Z',
          _ink,
        );
      case 5:
        _circle(canvas, 40, 54, 3.6, _ink);
        _stroke(canvas, 'M55 55 Q60 50 65 55', _ink, 3);
      default:
        _circle(canvas, 40, 54, 3.8, _ink);
        _circle(canvas, 60, 54, 3.8, _ink);
        _circle(canvas, 41.3, 52.7, 1.1, Colors.white);
        _circle(canvas, 61.3, 52.7, 1.1, Colors.white);
    }
  }

  void _mouth(Canvas canvas, int kind) {
    switch (kind) {
      case 1:
        _fill(canvas, 'M41 65 Q50 77 59 65 Z', _ink);
        _fill(canvas, 'M45 70 Q50 74 55 70 Q50 72 45 70 Z', _pink);
      case 2:
        _ellipse(canvas, 50, 68, 3.6, 4.2, _ink);
      case 3:
        _stroke(canvas, 'M42 65 Q50 72 58 65', _ink, 3);
        _fill(canvas, 'M47 68 Q50 75 53 68 Z', _pink);
      case 4:
        _stroke(canvas, 'M43 66 Q46.5 70 50 66 Q53.5 70 57 66', _ink, 2.6);
      case 5:
        _fill(canvas, 'M41 65 H59 Q57 73 50 73 Q43 73 41 65 Z', _ink);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(45, 65, 10, 3.2),
            const Radius.circular(1),
          ),
          Paint()..color = Colors.white,
        );
      default:
        _stroke(canvas, 'M42 65 Q50 72 58 65', _ink, 3);
    }
  }

  void _accessory(Canvas canvas, String kind) {
    switch (kind) {
      case 'cap':
        _fill(canvas, 'M30 34 Q50 14 70 34 Z', const Color(0xFF1D4ED8));
        _fill(
          canvas,
          'M62 33 Q78 32 82 36 Q72 38 62 36 Z',
          const Color(0xFF1E40AF),
        );
        _circle(canvas, 50, 21, 2.5, const Color(0xFFFBBF24));
      case 'bow':
        _fill(canvas, 'M66 28 L56 21 L56 35 Z', const Color(0xFFE11D48));
        _fill(canvas, 'M66 28 L76 21 L76 35 Z', const Color(0xFFE11D48));
        _circle(canvas, 66, 28, 3, const Color(0xFFBE123C));
      case 'glasses':
        _circle(canvas, 40, 54, 8, const Color(0x33FFFFFF));
        _circle(canvas, 60, 54, 8, const Color(0x33FFFFFF));
        final p = _strokePaint(const Color(0xFF111827), 2.4);
        canvas.drawCircle(const Offset(40, 54), 8, p);
        canvas.drawCircle(const Offset(60, 54), 8, p);
        _stroke(canvas, 'M48 54 H52', const Color(0xFF111827), 2.4);
      case 'headphones':
        _stroke(
          canvas,
          'M24 56 Q24 22 50 22 Q76 22 76 56',
          const Color(0xFF334155),
          4.5,
        );
        final p = Paint()..color = const Color(0xFF0F172A);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(17, 50, 10, 16),
            const Radius.circular(4),
          ),
          p,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(73, 50, 10, 16),
            const Radius.circular(4),
          ),
          p,
        );
      case 'flower':
        canvas.save();
        canvas.translate(68, 30);
        for (final a in [0, 72, 144, 216, 288]) {
          canvas.save();
          canvas.rotate(a * math.pi / 180);
          _ellipse(canvas, 0, -5, 3.6, 5.4, const Color(0xFFF9A8D4));
          canvas.restore();
        }
        _circle(canvas, 0, 0, 3.2, const Color(0xFFFACC15));
        canvas.restore();
      case 'star':
        const d =
            'M50 9 L54.4 18.6 L64.8 19.6 L56.9 26.5 L59.2 36.7 L50 31.4 L40.8 36.7 L43.1 26.5 L35.2 19.6 L45.6 18.6 Z';
        _fill(canvas, d, const Color(0xFFFACC15));
        _stroke(canvas, d, const Color(0xFFEAB308), 1.2);
      case 'scarf':
        _fill(
          canvas,
          'M27 79 Q50 90 73 79 L73 86 Q50 97 27 86 Z',
          const Color(0xFFDC2626),
        );
        _fill(canvas, 'M60 86 L66 99 L58 99 L55 88 Z', const Color(0xFFB91C1C));
        _stroke(
          canvas,
          'M33 82 H39 M45 85 H51 M57 85 H63',
          Colors.white,
          1.6,
          round: false,
        );
      case 'graduation':
        _fill(canvas, 'M50 12 L80 24 L50 36 L20 24 Z', const Color(0xFF111827));
        _fill(
          canvas,
          'M34 30 L34 38 Q50 44 66 38 L66 30 L50 36 Z',
          const Color(0xFF1F2937),
        );
        _stroke(
          canvas,
          'M78 25 L78 38',
          const Color(0xFFFACC15),
          2,
          round: false,
        );
        _circle(canvas, 78, 40, 2.6, const Color(0xFFFACC15));
      case 'halo':
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(50, 15), width: 34, height: 10),
          _strokePaint(const Color(0xFFFDE047), 4),
        );
      case 'crown':
        const d = 'M31 33 L33 15 L42 25 L50 11 L58 25 L67 15 L69 33 Z';
        _fill(canvas, d, const Color(0xFFFBBF24));
        _stroke(canvas, d, const Color(0xFFD97706), 1.4, round: false);
        _circle(canvas, 50, 26, 2.6, const Color(0xFFEF4444));
        _circle(canvas, 39, 29, 2, const Color(0xFF3B82F6));
        _circle(canvas, 61, 29, 2, const Color(0xFF22C55E));
      case 'laurel':
        for (var i = 0; i < 5; i++) {
          _leaf(canvas, 30 + i * 3, 34 - i * 4.2, -50 + i * 14);
          _leaf(canvas, 70 - i * 3, 34 - i * 4.2, 50 - i * 14);
        }
    }
  }

  void _leaf(Canvas canvas, double cx, double cy, double deg) {
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(deg * math.pi / 180);
    _ellipse(canvas, 0, 0, 3, 5.5, const Color(0xFF65A30D));
    canvas.restore();
  }

  void _circle(Canvas canvas, double x, double y, double r, Color color) =>
      canvas.drawCircle(Offset(x, y), r, Paint()..color = color);

  void _ellipse(
    Canvas canvas,
    double x,
    double y,
    double rx,
    double ry,
    Color color,
  ) => canvas.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
    Paint()..color = color,
  );

  void _fill(Canvas canvas, String d, Color color) =>
      canvas.drawPath(svgPath(d), Paint()..color = color);

  Paint _strokePaint(Color color, double width, {bool round = true}) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
    ..strokeJoin = StrokeJoin.round;

  void _stroke(
    Canvas canvas,
    String d,
    Color color,
    double width, {
    bool round = true,
  }) => canvas.drawPath(svgPath(d), _strokePaint(color, width, round: round));

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.spec != spec || old.bare != bare;
}

final _pathCache = <String, Path>{};
final _token = RegExp(r'[MLHVCQZ]|-?\d*\.?\d+');

/// The absolute SVG path commands the drawing uses: M L H V C Q Z.
Path svgPath(String d) => _pathCache.putIfAbsent(d, () {
  final path = Path();
  final tokens = _token.allMatches(d).map((m) => m.group(0)!).toList();
  var i = 0;
  var cmd = 'M';
  double x = 0, y = 0;
  double n() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp(r'^[A-Z]$').hasMatch(tokens[i])) cmd = tokens[i++];
    switch (cmd) {
      case 'M':
        x = n();
        y = n();
        path.moveTo(x, y);
        cmd = 'L'; // further pairs after M are lines
      case 'L':
        x = n();
        y = n();
        path.lineTo(x, y);
      case 'H':
        x = n();
        path.lineTo(x, y);
      case 'V':
        y = n();
        path.lineTo(x, y);
      case 'C':
        final x1 = n(), y1 = n(), x2 = n(), y2 = n();
        x = n();
        y = n();
        path.cubicTo(x1, y1, x2, y2, x, y);
      case 'Q':
        final x1 = n(), y1 = n();
        x = n();
        y = n();
        path.quadraticBezierTo(x1, y1, x, y);
      case 'Z':
        path.close();
        if (i < tokens.length && !RegExp(r'^[A-Z]$').hasMatch(tokens[i])) {
          cmd = 'L';
        }
    }
  }
  return path;
});
