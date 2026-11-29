import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

Paint _ink(double w, [Color c = AdColors.ink]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = c;

/// A tab's icon, drawn: Today (a small sun over a line), Discover (a sparkle), Fam (two heads), Care (a heart with a
/// pulse). The tab you're on is filled vermilion.
class TabMark extends StatelessWidget {
  const TabMark({super.key, required this.index, required this.on});
  final int index;
  final bool on;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: const Size.square(26), painter: _TabPainter(index, on)),
  );
}

class _TabPainter extends CustomPainter {
  _TabPainter(this.index, this.on);
  final int index;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final ink = _ink(2, on ? AdColors.ink : AdColors.muted);
    final fill = Paint()..color = on ? AdColors.vermilion : AdColors.paperClear;
    switch (index) {
      case 0:
        canvas
          ..drawCircle(const Offset(12, 11), 5, fill)
          ..drawCircle(const Offset(12, 11), 5, ink)
          ..drawLine(const Offset(3, 20), const Offset(21, 20), ink);
        for (final a in [-2.4, -1.57, -.75]) {
          canvas.drawLine(
            const Offset(12, 11) + Offset(math.cos(a), math.sin(a)) * 7.5,
            const Offset(12, 11) + Offset(math.cos(a), math.sin(a)) * 9.5,
            ink,
          );
        }
      case 1:
        final star = Path()
          ..moveTo(12, 3)
          ..quadraticBezierTo(12, 12, 21, 12)
          ..quadraticBezierTo(12, 12, 12, 21)
          ..quadraticBezierTo(12, 12, 3, 12)
          ..quadraticBezierTo(12, 12, 12, 3)
          ..close();
        canvas
          ..drawPath(star, fill)
          ..drawPath(star, ink);
      case 3:
        canvas
          ..drawCircle(const Offset(8.5, 8), 3.2, fill)
          ..drawCircle(const Offset(8.5, 8), 3.2, ink)
          ..drawCircle(const Offset(16, 9.5), 2.6, ink)
          ..drawPath(
            Path()
              ..moveTo(3, 20)
              ..quadraticBezierTo(8.5, 11, 14, 20),
            ink,
          )
          ..drawPath(
            Path()
              ..moveTo(12, 20)
              ..quadraticBezierTo(16, 13, 21, 20),
            ink,
          );
      default:
        final heart = Path()
          ..moveTo(12, 20)
          ..cubicTo(3, 14, 3, 6, 8, 5.5)
          ..cubicTo(10, 5.3, 11.4, 6.5, 12, 8)
          ..cubicTo(12.6, 6.5, 14, 5.3, 16, 5.5)
          ..cubicTo(21, 6, 21, 14, 12, 20)
          ..close();
        canvas
          ..drawPath(heart, fill)
          ..drawPath(heart, ink)
          ..drawPath(
            Path()
              ..moveTo(6.5, 12)
              ..lineTo(9.5, 12)
              ..lineTo(11, 9.5)
              ..lineTo(13, 14.5)
              ..lineTo(14.5, 12)
              ..lineTo(17.5, 12),
            _ink(1.6, on ? AdColors.white : AdColors.muted),
          );
    }
  }

  @override
  bool shouldRepaint(_TabPainter old) => old.index != index || old.on != on;
}
