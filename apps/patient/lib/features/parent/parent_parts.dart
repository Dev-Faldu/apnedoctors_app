import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';

/// The pieces of a parent's yes (GS4 · G11), in the app's one system.

/// The teen's request as three beads on a line, the same timeline the partners' application uses: Asked · Sent ·
/// Their yes. A bead that's done is full vermilion with a tick; the one being waited on is a ring that breathes (and,
/// while they wait, a small dot travels the dashed line towards it); one still to come is a quiet outline. When [done]
/// reaches 3 the last bead fills with a small bounce. Still with reduced motion. Screen readers hear where it stands.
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

  /// When (on [time]) the last bead filled, for its bounce.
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
          SizedBox(height: 40, child: CustomPaint(painter: _ThreadPainter(done, time, reduced, bloomAt))),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++)
                Expanded(
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: i < done
                        ? KpType.label.copyWith(color: AdColors.ink)
                        : (i == done ? KpType.label.copyWith(color: AdColors.errorText) : KpType.label),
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
    final y = size.height / 2;
    Offset bead(int i) => Offset(size.width * (i + .5) / 3, y);
    const r = 14.0;
    final line = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 2; i++) {
      final from = bead(i) + const Offset(r + 4, 0), to = bead(i + 1) - const Offset(r + 4, 0);
      if (i + 1 < done || (i + 1 == done)) {
        canvas.drawLine(from, to, line..color = AdColors.vermilion);
      } else if (i + 1 == done + 1 && done == 2) {
        // they're waiting: the line still to travel is dashed, and a small dot makes its way along it
        for (var x = from.dx; x < to.dx; x += 9) {
          canvas.drawLine(Offset(x, y), Offset(math.min(to.dx, x + 4), y), line..color = AdColors.fieldBorder);
        }
        final p = reduced ? .5 : Curves.easeInOutCubic.transform(((t % 2.6) / 2.2).clamp(0.0, 1.0));
        canvas.drawCircle(Offset.lerp(from, to, p)!, 4, Paint()..color = AdColors.vermilion);
      } else {
        canvas.drawLine(from, to, line..color = AdColors.line);
      }
    }
    final tick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AdColors.white;
    for (var i = 0; i < 3; i++) {
      final c = bead(i);
      if (i < done) {
        var grow = 1.0;
        final b = bloomAt;
        if (i == 2 && b != null && !reduced) grow = Curves.easeOutBack.transform(((t - b) / .5).clamp(0.0, 1.0));
        if (grow <= 0) continue;
        canvas
          ..drawCircle(c, r * grow, Paint()..color = AdColors.vermilion)
          ..drawPath(
            Path()
              ..moveTo(c.dx - 5.5 * grow, c.dy + .5 * grow)
              ..lineTo(c.dx - 1.5 * grow, c.dy + 4.5 * grow)
              ..lineTo(c.dx + 6 * grow, c.dy - 4 * grow),
            tick,
          );
      } else if (i == done) {
        final breathe = reduced ? 0.0 : (math.sin(t * 2 * math.pi / 1.8) + 1) / 2;
        canvas
          ..drawCircle(
            c,
            r + 4 + 2 * breathe,
            Paint()..color = AdColors.vermilion.withValues(alpha: .1 + .06 * breathe),
          )
          ..drawCircle(c, r, Paint()..color = AdColors.white)
          ..drawCircle(
            c,
            r - 1.2,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4
              ..color = AdColors.vermilion,
          )
          ..drawCircle(c, 4, Paint()..color = AdColors.vermilion);
      } else {
        canvas
          ..drawCircle(c, r, Paint()..color = AdColors.white)
          ..drawCircle(
            c,
            r - 1,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = AdColors.fieldBorder,
          );
      }
    }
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
  Widget build(BuildContext context) => AdIcon(AdGlyph.chat, size: size, color: color, weight: 2);
}
