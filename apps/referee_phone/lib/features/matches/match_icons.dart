import 'package:flutter/material.dart';
import '../../precision.dart';

// FMobile Matches. Figma path coordinates on the original 24 dp grid.
enum Glyph {
  calendar,
  document,
  stadium,
  rules,
  crew,
  shirt,
  download,
  pulse,
  close,
  check,
  add,
  chevron,
  arrow,
  cone
}

Widget symbol(Glyph icon, {Color color = ink, double size = 24}) =>
    CustomPaint(size: Size.square(size), painter: _GlyphPainter(icon, color));

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.icon, this.color);
  final Glyph icon;
  final Color color;
  @override
  bool shouldRepaint(_GlyphPainter old) =>
      icon != old.icon || color != old.color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final path = switch (icon) {
      Glyph.calendar => Path()
        ..moveTo(8, 3)
        ..lineTo(8, 7)
        ..moveTo(16, 3)
        ..lineTo(16, 7)
        ..moveTo(4, 10)
        ..lineTo(20, 10)
        ..moveTo(4, 5)
        ..lineTo(20, 5)
        ..lineTo(20, 21)
        ..lineTo(4, 21)
        ..lineTo(4, 5)
        ..close(),
      Glyph.document => Path()
        ..moveTo(14, 3)
        ..lineTo(14, 8)
        ..lineTo(19, 8)
        ..moveTo(8, 12)
        ..lineTo(16, 12)
        ..moveTo(8, 16)
        ..lineTo(16, 16)
        ..moveTo(5, 3)
        ..lineTo(15, 3)
        ..lineTo(19, 7)
        ..lineTo(19, 21)
        ..lineTo(5, 21)
        ..lineTo(5, 3)
        ..close(),
      Glyph.stadium => Path()
        ..moveTo(2, 9)
        ..cubicTo(2, 10.32608, 3.05357, 11.59785, 4.92893, 12.53553)
        ..cubicTo(6.8043, 13.47322, 9.34784, 14, 12, 14)
        ..moveTo(2, 9)
        ..cubicTo(2, 7.67392, 3.05357, 6.40215, 4.92893, 5.46447)
        ..cubicTo(6.8043, 4.52678, 9.34784, 4, 12, 4)
        ..cubicTo(14.65216, 4, 17.1957, 4.52678, 19.07107, 5.46447)
        ..cubicTo(20.94643, 6.40215, 22, 7.67392, 22, 9)
        ..moveTo(2, 9)
        ..lineTo(2, 15)
        ..cubicTo(2, 18, 6.5, 20.5, 12, 20.5)
        ..moveTo(12, 14)
        ..cubicTo(14.65216, 14, 17.1957, 13.47322, 19.07107, 12.53553)
        ..cubicTo(20.94643, 11.59785, 22, 10.32608, 22, 9)
        ..moveTo(12, 14)
        ..lineTo(12, 20.5)
        ..moveTo(22, 9)
        ..lineTo(22, 15)
        ..cubicTo(22, 18, 17.5, 20.5, 12, 20.5)
        ..moveTo(6, 13)
        ..lineTo(6, 18.5)
        ..moveTo(18, 13)
        ..lineTo(18, 18.5)
        ..moveTo(12, 7)
        ..lineTo(12, 11)
        ..moveTo(8, 7)
        ..lineTo(16, 7)
        ..lineTo(16, 11)
        ..lineTo(8, 11)
        ..lineTo(8, 7)
        ..close(),
      Glyph.rules => Path()
        ..moveTo(4, 7)
        ..lineTo(20, 7)
        ..moveTo(4, 17)
        ..lineTo(20, 17)
        ..moveTo(8, 4)
        ..lineTo(8, 10)
        ..moveTo(16, 14)
        ..lineTo(16, 20),
      Glyph.crew => Path()
        ..moveTo(2, 21)
        ..lineTo(2, 18)
        ..cubicTo(2, 16.14348, 2.7375, 14.36301, 4.05025, 13.05025)
        ..cubicTo(5.36301, 11.7375, 7.14348, 11, 9, 11)
        ..cubicTo(10.85652, 11, 12.63699, 11.7375, 13.94975, 13.05025)
        ..cubicTo(15.2625, 14.36301, 16, 16.14348, 16, 18)
        ..lineTo(16, 21)
        ..moveTo(17, 4)
        ..cubicTo(17.79565, 4, 18.55871, 4.31607, 19.12132, 4.87868)
        ..cubicTo(19.68393, 5.44129, 20, 6.20435, 20, 7)
        ..cubicTo(20, 7.79565, 19.68393, 8.55871, 19.12132, 9.12132)
        ..cubicTo(18.55871, 9.68393, 17.79565, 10, 17, 10)
        ..moveTo(18, 14)
        ..cubicTo(19.14638, 14.23376, 20.17449, 14.86212, 20.90536, 15.77571)
        ..cubicTo(21.63623, 16.6893, 22.02359, 17.83027, 22, 19)
        ..lineTo(22, 21)
        ..moveTo(9, 10)
        ..cubicTo(9.39397, 10, 9.78407, 9.9224, 10.14805, 9.77164)
        ..cubicTo(10.51203, 9.62087, 10.84274, 9.3999, 11.12132, 9.12132)
        ..cubicTo(11.3999, 8.84274, 11.62087, 8.51203, 11.77164, 8.14805)
        ..cubicTo(11.9224, 7.78407, 12, 7.39397, 12, 7)
        ..cubicTo(12, 6.60603, 11.9224, 6.21593, 11.77164, 5.85195)
        ..cubicTo(11.62087, 5.48797, 11.3999, 5.15726, 11.12132, 4.87868)
        ..cubicTo(10.84274, 4.6001, 10.51203, 4.37913, 10.14805, 4.22836)
        ..cubicTo(9.78407, 4.0776, 9.39397, 4, 9, 4)
        ..cubicTo(8.20435, 4, 7.44129, 4.31607, 6.87868, 4.87868)
        ..cubicTo(6.31607, 5.44129, 6, 6.20435, 6, 7)
        ..cubicTo(6, 7.79565, 6.31607, 8.55871, 6.87868, 9.12132)
        ..cubicTo(7.44129, 9.68393, 8.20435, 10, 9, 10)
        ..close(),
      Glyph.shirt => Path()
        ..moveTo(8, 4)
        ..lineTo(3, 7)
        ..lineTo(6, 12)
        ..lineTo(8, 11)
        ..lineTo(8, 21)
        ..lineTo(16, 21)
        ..lineTo(16, 11)
        ..lineTo(18, 12)
        ..lineTo(21, 7)
        ..lineTo(16, 4)
        ..lineTo(12, 7)
        ..lineTo(8, 4)
        ..close(),
      Glyph.download => Path()
        ..moveTo(12, 3)
        ..lineTo(12, 15)
        ..moveTo(12, 15)
        ..lineTo(6, 9)
        ..moveTo(12, 15)
        ..lineTo(18, 9)
        ..moveTo(4, 16)
        ..lineTo(4, 21)
        ..lineTo(20, 21)
        ..lineTo(20, 16),
      Glyph.pulse => Path()
        ..moveTo(2, 12)
        ..lineTo(7, 12)
        ..lineTo(10, 5)
        ..lineTo(14, 19)
        ..lineTo(17, 12)
        ..lineTo(22, 12),
      Glyph.close => Path()
        ..moveTo(6, 6)
        ..lineTo(18, 18)
        ..moveTo(18, 6)
        ..lineTo(6, 18),
      Glyph.check => Path()
        ..moveTo(7, 12)
        ..lineTo(10, 15)
        ..lineTo(16, 9)
        ..moveTo(12, 2)
        ..cubicTo(9.34784, 2, 6.8043, 3.05357, 4.92893, 4.92893)
        ..cubicTo(3.05357, 6.8043, 2, 9.34784, 2, 12)
        ..cubicTo(2, 14.65216, 3.05357, 17.1957, 4.92893, 19.07107)
        ..cubicTo(6.8043, 20.94643, 9.34784, 22, 12, 22)
        ..cubicTo(14.65216, 22, 17.1957, 20.94643, 19.07107, 19.07107)
        ..cubicTo(20.94643, 17.1957, 22, 14.65216, 22, 12)
        ..cubicTo(22, 9.34784, 20.94643, 6.8043, 19.07107, 4.92893)
        ..cubicTo(17.1957, 3.05357, 14.65216, 2, 12, 2)
        ..close(),
      Glyph.add => Path()
        ..moveTo(12, 5)
        ..lineTo(12, 19)
        ..moveTo(5, 12)
        ..lineTo(19, 12),
      Glyph.chevron => Path()
        ..moveTo(9, 6)
        ..lineTo(15, 12)
        ..lineTo(9, 18),
      Glyph.arrow => Path()
        ..moveTo(3, 12)
        ..lineTo(20, 12)
        ..moveTo(20, 12)
        ..lineTo(14, 6)
        ..moveTo(20, 12)
        ..lineTo(14, 18),
      Glyph.cone => Path()
        ..moveTo(8.1, 10)
        ..lineTo(15.9, 10)
        ..moveTo(6.8, 14)
        ..lineTo(17.2, 14)
        ..moveTo(10.5, 3)
        ..lineTo(13.5, 3)
        ..lineTo(18.5, 18)
        ..lineTo(5.5, 18)
        ..lineTo(10.5, 3)
        ..close()
        ..moveTo(3, 18)
        ..lineTo(21, 18)
        ..lineTo(21, 21)
        ..lineTo(3, 21)
        ..lineTo(3, 18)
        ..close(),
    };
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
  }
}
