import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

/// Every small icon in the app, drawn in one hand: a 24-unit grid, one even line with round ends, one colour, no
/// faces, no fills except the odd small dot. Places, moods, documents and promises all speak through these, so the
/// whole app reads as one thing (the soft white system, docs/product/memory.md 2026-11-30).
enum AdGlyph {
  stethoscope,
  pill,
  flask,
  hospital,
  certificate,
  idCard,
  selfie,
  lock,
  eye,
  sliders,
  doc,
  calendar,
  bell,
  family,
  sparkle,
  sun,
  moon,
  waves,
  cloud,
  spiral,
  dots,
  shield,
  heart,
  compass,
  phone,
  chat,
  check,
  plus,
  clock,
  drop,
  ring,
  search,
}

class AdIcon extends StatelessWidget {
  const AdIcon(this.glyph, {super.key, this.size = 24, this.color = AdColors.ink, this.weight = 1.8});
  final AdGlyph glyph;
  final double size;
  final Color color;

  /// The line's width on the 24-unit grid; it scales with [size].
  final double weight;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: AdIconPainter(glyph, color, weight)),
  );
}

class AdIconPainter extends CustomPainter {
  const AdIconPainter(this.glyph, this.color, [this.weight = 1.8]);
  final AdGlyph glyph;
  final Color color;
  final double weight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = weight
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final dot = Paint()..color = color;
    void path(Path p) => canvas.drawPath(p, line);
    void seg(double x1, double y1, double x2, double y2) => canvas.drawLine(Offset(x1, y1), Offset(x2, y2), line);
    void circle(double x, double y, double r) => canvas.drawCircle(Offset(x, y), r, line);
    void spot(double x, double y, double r) => canvas.drawCircle(Offset(x, y), r, dot);
    void rrect(double l, double t, double w, double h, double r) =>
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)), line);

    switch (glyph) {
      case AdGlyph.stethoscope:
        path(
          Path()
            ..moveTo(5, 3.5)
            ..lineTo(5, 8.5)
            ..cubicTo(5, 12.2, 7.6, 14.5, 10, 14.5)
            ..cubicTo(12.4, 14.5, 15, 12.2, 15, 8.5)
            ..lineTo(15, 3.5),
        );
        path(
          Path()
            ..moveTo(10, 14.5)
            ..lineTo(10, 16)
            ..cubicTo(10, 18.8, 12.2, 20.5, 14.8, 20.5)
            ..cubicTo(17.4, 20.5, 19, 18.6, 19, 16.2)
            ..lineTo(19, 14.8),
        );
        circle(19, 12.6, 2.2);
        seg(3.8, 3.5, 6.2, 3.5);
        seg(13.8, 3.5, 16.2, 3.5);
      case AdGlyph.pill:
        canvas
          ..save()
          ..translate(12, 12)
          ..rotate(-math.pi / 4)
          ..translate(-12, -12);
        rrect(3, 8.2, 18, 7.6, 3.8);
        seg(12, 8.2, 12, 15.8);
        canvas.restore();
      case AdGlyph.flask:
        path(
          Path()
            ..moveTo(9.5, 3)
            ..lineTo(9.5, 9)
            ..lineTo(4.6, 17.6)
            ..cubicTo(3.8, 19.2, 4.8, 21, 6.6, 21)
            ..lineTo(17.4, 21)
            ..cubicTo(19.2, 21, 20.2, 19.2, 19.4, 17.6)
            ..lineTo(14.5, 9)
            ..lineTo(14.5, 3),
        );
        seg(8, 3, 16, 3);
        seg(6.8, 14.5, 17.2, 14.5);
      case AdGlyph.hospital:
        path(
          Path()
            ..moveTo(3, 21)
            ..lineTo(21, 21),
        );
        path(
          Path()
            ..moveTo(5, 21)
            ..lineTo(5, 7.5)
            ..quadraticBezierTo(5, 6, 6.5, 6)
            ..lineTo(17.5, 6)
            ..quadraticBezierTo(19, 6, 19, 7.5)
            ..lineTo(19, 21),
        );
        seg(12, 9, 12, 14);
        seg(9.5, 11.5, 14.5, 11.5);
        path(
          Path()
            ..moveTo(10, 21)
            ..lineTo(10, 18)
            ..lineTo(14, 18)
            ..lineTo(14, 21),
        );
      case AdGlyph.certificate:
        path(
          Path()
            ..moveTo(12.5, 19)
            ..lineTo(5.5, 19)
            ..quadraticBezierTo(4, 19, 4, 17.5)
            ..lineTo(4, 5.5)
            ..quadraticBezierTo(4, 4, 5.5, 4)
            ..lineTo(18.5, 4)
            ..quadraticBezierTo(20, 4, 20, 5.5)
            ..lineTo(20, 10),
        );
        seg(8, 8.5, 16, 8.5);
        seg(8, 12, 12, 12);
        circle(17, 15, 2.8);
        path(
          Path()
            ..moveTo(15.4, 17.4)
            ..lineTo(15, 21.5)
            ..lineTo(17, 20.4)
            ..lineTo(19, 21.5)
            ..lineTo(18.6, 17.4),
        );
      case AdGlyph.idCard:
        rrect(2.5, 5, 19, 14, 2.5);
        circle(8.5, 10.5, 2);
        path(
          Path()
            ..moveTo(5.5, 15.8)
            ..cubicTo(6.2, 14.1, 7.2, 13.4, 8.5, 13.4)
            ..cubicTo(9.8, 13.4, 10.8, 14.1, 11.5, 15.8),
        );
        seg(14, 10, 18.5, 10);
        seg(14, 13.5, 17, 13.5);
      case AdGlyph.selfie:
        path(
          Path()
            ..moveTo(3, 8)
            ..lineTo(3, 5)
            ..quadraticBezierTo(3, 3, 5, 3)
            ..lineTo(8, 3),
        );
        path(
          Path()
            ..moveTo(16, 3)
            ..lineTo(19, 3)
            ..quadraticBezierTo(21, 3, 21, 5)
            ..lineTo(21, 8),
        );
        path(
          Path()
            ..moveTo(21, 16)
            ..lineTo(21, 19)
            ..quadraticBezierTo(21, 21, 19, 21)
            ..lineTo(16, 21),
        );
        path(
          Path()
            ..moveTo(8, 21)
            ..lineTo(5, 21)
            ..quadraticBezierTo(3, 21, 3, 19)
            ..lineTo(3, 16),
        );
        circle(12, 10, 3);
        path(
          Path()
            ..moveTo(7, 18)
            ..cubicTo(8, 15.5, 9.8, 14.4, 12, 14.4)
            ..cubicTo(14.2, 14.4, 16, 15.5, 17, 18),
        );
      case AdGlyph.lock:
        rrect(5, 10.5, 14, 10.5, 2.5);
        path(
          Path()
            ..moveTo(8, 10.5)
            ..lineTo(8, 7.5)
            ..cubicTo(8, 5.1, 9.8, 3.5, 12, 3.5)
            ..cubicTo(14.2, 3.5, 16, 5.1, 16, 7.5)
            ..lineTo(16, 10.5),
        );
        seg(12, 14.5, 12, 17);
      case AdGlyph.eye:
        path(
          Path()
            ..moveTo(2.5, 12)
            ..cubicTo(4.8, 7.6, 8.2, 5.5, 12, 5.5)
            ..cubicTo(15.8, 5.5, 19.2, 7.6, 21.5, 12)
            ..cubicTo(19.2, 16.4, 15.8, 18.5, 12, 18.5)
            ..cubicTo(8.2, 18.5, 4.8, 16.4, 2.5, 12)
            ..close(),
        );
        circle(12, 12, 3);
      case AdGlyph.search:
        circle(10.5, 10.5, 6.5);
        seg(15.4, 15.4, 20.5, 20.5);
      case AdGlyph.sliders:
        seg(4, 7, 11, 7);
        seg(17, 7, 20, 7);
        circle(14, 7, 2.6);
        seg(4, 17, 7, 17);
        seg(13, 17, 20, 17);
        circle(10, 17, 2.6);
      case AdGlyph.doc:
        path(
          Path()
            ..moveTo(14, 3)
            ..lineTo(7, 3)
            ..quadraticBezierTo(5, 3, 5, 5)
            ..lineTo(5, 19)
            ..quadraticBezierTo(5, 21, 7, 21)
            ..lineTo(17, 21)
            ..quadraticBezierTo(19, 21, 19, 19)
            ..lineTo(19, 8)
            ..close(),
        );
        path(
          Path()
            ..moveTo(14, 3)
            ..lineTo(14, 8)
            ..lineTo(19, 8),
        );
        seg(8.5, 12.5, 15.5, 12.5);
        seg(8.5, 16.5, 13, 16.5);
      case AdGlyph.calendar:
        rrect(3.5, 5, 17, 16, 2.5);
        seg(3.5, 10, 20.5, 10);
        seg(8, 3, 8, 6.5);
        seg(16, 3, 16, 6.5);
        spot(8.5, 14.5, 1.2);
        spot(12, 14.5, 1.2);
        spot(15.5, 14.5, 1.2);
      case AdGlyph.bell:
        path(
          Path()
            ..moveTo(5, 17)
            ..lineTo(6.2, 15.4)
            ..quadraticBezierTo(6.8, 14.6, 6.8, 13.6)
            ..lineTo(6.8, 10)
            ..cubicTo(6.8, 6.9, 9.1, 4.5, 12, 4.5)
            ..cubicTo(14.9, 4.5, 17.2, 6.9, 17.2, 10)
            ..lineTo(17.2, 13.6)
            ..quadraticBezierTo(17.2, 14.6, 17.8, 15.4)
            ..lineTo(19, 17)
            ..close(),
        );
        path(
          Path()
            ..moveTo(10, 20)
            ..quadraticBezierTo(12, 21.6, 14, 20),
        );
      case AdGlyph.family:
        circle(9, 8, 3.2);
        circle(16.5, 9, 2.6);
        path(
          Path()
            ..moveTo(3, 20)
            ..cubicTo(3.4, 16, 6, 14, 9, 14)
            ..cubicTo(12, 14, 14.6, 16, 15, 20),
        );
        path(
          Path()
            ..moveTo(15.2, 14.2)
            ..cubicTo(18.6, 14.2, 20.6, 16.4, 21, 20),
        );
      case AdGlyph.sparkle:
        path(
          Path()
            ..moveTo(12, 3)
            ..cubicTo(12.7, 8.6, 15.4, 11.3, 21, 12)
            ..cubicTo(15.4, 12.7, 12.7, 15.4, 12, 21)
            ..cubicTo(11.3, 15.4, 8.6, 12.7, 3, 12)
            ..cubicTo(8.6, 11.3, 11.3, 8.6, 12, 3)
            ..close(),
        );
      case AdGlyph.sun:
        circle(12, 12, 4.2);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          seg(12 + 7 * math.cos(a), 12 + 7 * math.sin(a), 12 + 9 * math.cos(a), 12 + 9 * math.sin(a));
        }
      case AdGlyph.moon:
        path(
          Path()
            ..moveTo(19.5, 14.6)
            ..cubicTo(18.4, 17.8, 15.4, 20, 12, 20)
            ..cubicTo(7.6, 20, 4, 16.4, 4, 12)
            ..cubicTo(4, 8.6, 6.2, 5.6, 9.4, 4.5)
            ..cubicTo(8.9, 5.6, 8.6, 6.8, 8.6, 8)
            ..cubicTo(8.6, 12.1, 11.9, 15.4, 16, 15.4)
            ..cubicTo(17.2, 15.4, 18.4, 15.1, 19.5, 14.6)
            ..close(),
        );
      case AdGlyph.waves:
        for (final y in [8.5, 15.5]) {
          path(
            Path()
              ..moveTo(3, y)
              ..cubicTo(5.2, y - 2.6, 7.3, y - 2.6, 9, y)
              ..cubicTo(10.7, y + 2.6, 13.3, y + 2.6, 15, y)
              ..cubicTo(16.7, y - 2.6, 18.8, y - 2.6, 21, y),
          );
        }
      case AdGlyph.cloud:
        path(
          Path()
            ..moveTo(7.5, 16)
            ..cubicTo(5, 16, 3.5, 14.4, 3.5, 12.5)
            ..cubicTo(3.5, 10.6, 5, 9.1, 6.9, 9)
            ..cubicTo(7.6, 6.4, 9.6, 4.8, 12.2, 4.8)
            ..cubicTo(15.2, 4.8, 17.4, 6.9, 17.8, 9.6)
            ..cubicTo(19.4, 9.8, 20.5, 11.1, 20.5, 12.8)
            ..cubicTo(20.5, 14.6, 19.1, 16, 17.2, 16)
            ..close(),
        );
        seg(8.5, 19, 8, 20.8);
        seg(12.5, 19, 12, 20.8);
        seg(16.5, 19, 16, 20.8);
      case AdGlyph.spiral:
        final p = Path()..moveTo(12, 12);
        for (var t = 0.0; t <= 2.2 * math.pi * 2; t += .12) {
          final r = .64 * t;
          p.lineTo(12 + r * math.cos(t), 12 + r * math.sin(t));
        }
        path(p);
      case AdGlyph.dots:
        circle(8, 9, 2);
        circle(15.5, 7.5, 1.5);
        circle(15, 15, 2.4);
        circle(7.5, 16.5, 1.3);
      case AdGlyph.shield:
        path(
          Path()
            ..moveTo(12, 3)
            ..lineTo(19, 5.6)
            ..lineTo(19, 11)
            ..cubicTo(19, 15.6, 16, 19.2, 12, 21)
            ..cubicTo(8, 19.2, 5, 15.6, 5, 11)
            ..lineTo(5, 5.6)
            ..close(),
        );
        path(
          Path()
            ..moveTo(9, 12)
            ..lineTo(11.2, 14.2)
            ..lineTo(15.2, 10),
        );
      case AdGlyph.heart:
        path(
          Path()
            ..moveTo(12, 20)
            ..cubicTo(6, 16.2, 3, 12.8, 3, 9.2)
            ..cubicTo(3, 6.4, 5.1, 4.5, 7.6, 4.5)
            ..cubicTo(9.5, 4.5, 11, 5.6, 12, 7.2)
            ..cubicTo(13, 5.6, 14.5, 4.5, 16.4, 4.5)
            ..cubicTo(18.9, 4.5, 21, 6.4, 21, 9.2)
            ..cubicTo(21, 12.8, 18, 16.2, 12, 20)
            ..close(),
        );
      case AdGlyph.compass:
        circle(12, 12, 9);
        path(
          Path()
            ..moveTo(15.8, 8.2)
            ..lineTo(13.6, 13.6)
            ..lineTo(8.2, 15.8)
            ..lineTo(10.4, 10.4)
            ..close(),
        );
      case AdGlyph.phone:
        path(
          Path()
            ..moveTo(5.2, 3.8)
            ..lineTo(8.4, 3.8)
            ..lineTo(10, 8)
            ..lineTo(8, 9.4)
            ..cubicTo(9.1, 11.8, 12.2, 14.9, 14.6, 16)
            ..lineTo(16, 14)
            ..lineTo(20.2, 15.6)
            ..lineTo(20.2, 18.8)
            ..cubicTo(20.2, 19.6, 19.6, 20.2, 18.8, 20.2)
            ..cubicTo(10.9, 19.6, 4.4, 13.1, 3.8, 5.2)
            ..cubicTo(3.8, 4.4, 4.4, 3.8, 5.2, 3.8)
            ..close(),
        );
      case AdGlyph.chat:
        path(
          Path()
            ..moveTo(12, 4)
            ..cubicTo(16.9, 4, 20.5, 7.3, 20.5, 11.5)
            ..cubicTo(20.5, 15.7, 16.9, 19, 12, 19)
            ..cubicTo(10.9, 19, 9.8, 18.8, 8.8, 18.5)
            ..lineTo(4.5, 20)
            ..lineTo(5.6, 16.4)
            ..cubicTo(4.3, 15, 3.5, 13.3, 3.5, 11.5)
            ..cubicTo(3.5, 7.3, 7.1, 4, 12, 4)
            ..close(),
        );
      case AdGlyph.check:
        path(
          Path()
            ..moveTo(5, 12.5)
            ..lineTo(9.8, 17)
            ..lineTo(19, 7.5),
        );
      case AdGlyph.plus:
        seg(12, 5, 12, 19);
        seg(5, 12, 19, 12);
      case AdGlyph.clock:
        circle(12, 12, 8.5);
        path(
          Path()
            ..moveTo(12, 7.5)
            ..lineTo(12, 12)
            ..lineTo(15, 14),
        );
      case AdGlyph.drop:
        path(
          Path()
            ..moveTo(12, 3)
            ..cubicTo(15.8, 7.6, 18.5, 11.2, 18.5, 14.4)
            ..cubicTo(18.5, 18.2, 15.6, 21, 12, 21)
            ..cubicTo(8.4, 21, 5.5, 18.2, 5.5, 14.4)
            ..cubicTo(5.5, 11.2, 8.2, 7.6, 12, 3)
            ..close(),
        );
      case AdGlyph.ring:
        // a private space: a ring of days, a few of them full
        for (var i = 0; i < 12; i++) {
          final a = -math.pi / 2 + i * math.pi / 6;
          final c = Offset(12 + 8 * math.cos(a), 12 + 8 * math.sin(a));
          if (i < 3) {
            canvas.drawCircle(c, 1.9, dot);
          } else {
            canvas.drawCircle(c, 1.1, dot);
          }
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(AdIconPainter old) => old.glyph != glyph || old.color != color || old.weight != weight;
}
