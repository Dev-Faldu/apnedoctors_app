import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

/// The pieces of a parent's yes (GS4 · G11), drawn in the toran's own language.

/// Three marigolds on a string, a small toran of the teen's request: Asked · Sent · Their yes. A bead that's done is
/// a full marigold; the one being waited on breathes as a bud; one still to come is a quiet outline. When [done]
/// reaches 3 the last bud blooms. Sways gently on [time]; still with reduced motion. Screen readers hear where it
/// stands in words.
class MarigoldThread extends StatelessWidget {
  const MarigoldThread({
    super.key,
    required this.done,
    required this.time,
    required this.labels,
    this.reduced = false,
    this.bloomAt,
  });

  /// How many beads are done (0–3).
  final int done;
  final ValueListenable<double> time;
  final List<String> labels;
  final bool reduced;

  /// When (on [time]) the last bead started to bloom, for its little burst.
  final double? bloomAt;

  @override
  Widget build(BuildContext context) {
    final words = [
      for (var i = 0; i < labels.length; i++) '${labels[i]}: ${i < done ? 'done' : (i == done ? 'waiting' : 'next')}',
    ].join(', ');
    return Semantics(
      label: words,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 64, child: CustomPaint(painter: _ThreadPainter(done, time, reduced, bloomAt))),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: i < done
                        ? KpType.label.copyWith(color: AdColors.ink)
                        : (i == done ? KpType.label.copyWith(color: AdColors.vermilion) : KpType.label),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(this.done, this.time, this.reduced, this.bloomAt) : super(repaint: reduced ? null : time);
  final int done;
  final ValueListenable<double> time;
  final bool reduced;
  final double? bloomAt;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    final w = size.width;
    final sway = reduced ? 0.0 : math.sin(t * 2 * math.pi / 5.2) * 1.6;
    // the string: a shallow curve from edge to edge, swaying
    final dip = 18.0 + sway;
    final string = Path()
      ..moveTo(0, 10)
      ..quadraticBezierTo(w / 2, 10 + dip * 2, w, 10);
    canvas.drawPath(
      string,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = AdColors.toranString,
    );
    for (var i = 0; i < 3; i++) {
      final x = w * (i + .5) / 3;
      // on the curve: y of a quadratic at u = x / w
      final u = x / w;
      final y = 10 * (1 - u) * (1 - u) + (10 + dip * 2) * 2 * (1 - u) * u + 10 * u * u;
      final c = Offset(x, y + 6);
      canvas.drawLine(
        Offset(x, y),
        c,
        Paint()
          ..color = AdColors.toranString
          ..strokeWidth = 1.4,
      );
      if (i < done) {
        var grow = 1.0;
        final b = bloomAt;
        if (i == 2 && b != null && !reduced) {
          final p = ((t - b) / .6).clamp(0.0, 1.0);
          grow = Curves.easeOutBack.transform(p);
        }
        _marigold(canvas, c + const Offset(0, 14), 15 * grow, i.isEven ? AdColors.haldi : AdColors.marigold);
      } else if (i == done) {
        final breathe = reduced ? 0.0 : (math.sin(t * 2 * math.pi / 1.8) + 1) / 2;
        _bud(canvas, c + const Offset(0, 14), 9 + 2.5 * breathe, breathe);
      } else {
        canvas.drawCircle(
          c + const Offset(0, 14),
          9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = AdColors.fieldBorder,
        );
      }
    }
  }

  /// A marigold: ruffled petals in two rings and a brown heart, with an ink outline.
  void _marigold(Canvas canvas, Offset c, double r, Color color) {
    if (r <= 0) return;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = AdColors.ink;
    final petals = Path();
    const n = 12;
    for (var i = 0; i <= n * 2; i++) {
      final a = i / (n * 2) * 2 * math.pi;
      final rr = i.isEven ? r : r * .8;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      if (i == 0) {
        petals.moveTo(p.dx, p.dy);
      } else {
        petals.lineTo(p.dx, p.dy);
      }
    }
    petals.close();
    canvas.drawPath(petals, Paint()..color = color);
    canvas.drawPath(petals, ink);
    canvas.drawCircle(c, r * .55, Paint()..color = Color.lerp(color, AdColors.vermilion, .35)!);
    canvas.drawCircle(c, r * .22, Paint()..color = AdColors.toranString);
  }

  /// A bud: a small closed flower that breathes, haloed in a soft vermilion ring while it waits.
  void _bud(Canvas canvas, Offset c, double r, double breathe) {
    canvas.drawCircle(c, r + 6, Paint()..color = AdColors.vermilion.withValues(alpha: .10 + .08 * breathe));
    canvas.drawCircle(c, r, Paint()..color = AdColors.white);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AdColors.vermilion,
    );
    canvas.drawCircle(c, r * .38, Paint()..color = AdColors.haldi);
  }

  @override
  bool shouldRepaint(_ThreadPainter old) => old.done != done || old.bloomAt != bloomAt || old.reduced != reduced;
}

/// The message the teen will send, shown as a chat bubble they can read before it opens in WhatsApp or Messages.
class MessageCard extends StatelessWidget {
  const MessageCard({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _BubblePainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
        child: Text(text, style: KpType.why.copyWith(color: AdColors.ink)),
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromLTRBR(1, 1, size.width - 1, size.height - 13, const Radius.circular(20));
    final path = Path()
      ..addRRect(body)
      ..moveTo(26, size.height - 14)
      ..lineTo(22, size.height - 1)
      ..lineTo(42, size.height - 14)
      ..close();
    canvas.drawPath(path, Paint()..color = AdColors.white);
    canvas.drawPath(
      Path()
        ..addRRect(body)
        ..moveTo(26, size.height - 13)
        ..lineTo(22, size.height - 1)
        ..lineTo(42, size.height - 13),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = AdColors.ink,
    );
    // cover the outline inside the tail's mouth
    canvas.drawLine(
      Offset(27.5, size.height - 13),
      Offset(40.5, size.height - 13),
      Paint()
        ..strokeWidth = 2.4
        ..color = AdColors.white,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => false;
}

/// A chat bubble, drawn: send a message.
class ChatMark extends StatelessWidget {
  const ChatMark({super.key, this.size = 22, this.color = AdColors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _ChatPainter(color)),
  );
}

class _ChatPainter extends CustomPainter {
  const _ChatPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(12, 3.5)
        ..arcToPoint(const Offset(20.5, 12), radius: const Radius.circular(8.5))
        ..arcToPoint(const Offset(12, 20.5), radius: const Radius.circular(8.5))
        ..lineTo(5.5, 20.5)
        ..lineTo(6.8, 17.6)
        ..arcToPoint(const Offset(3.5, 12), radius: const Radius.circular(8.5), clockwise: false)
        ..arcToPoint(const Offset(12, 3.5), radius: const Radius.circular(8.5))
        ..close(),
      p,
    );
    for (final x in [8.6, 12.0, 15.4]) {
      canvas.drawCircle(Offset(x, 12), 1.2, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ChatPainter old) => old.color != color;
}
