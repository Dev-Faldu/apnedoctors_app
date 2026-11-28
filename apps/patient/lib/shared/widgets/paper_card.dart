import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';

/// A white card with a soft shadow and a painted vermilion dot border: what you told us (About you), our promises to you
/// (your rules). [padding] inside. With [glint] running 0 → 1, a bright wave goes round the dots once (something good
/// just happened to the card).
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 20, 22, 12),
    this.glint,
    this.frame = true,
  });
  final Widget child;
  final EdgeInsets padding;
  final Animation<double>? glint;

  /// False: only the [child] at its place, no paper, shadow or dots (another layer is drawing them for a moment).
  final bool frame;

  static const decoration = BoxDecoration(
    color: AdColors.white,
    borderRadius: BorderRadius.all(Radius.circular(24)),
    boxShadow: [BoxShadow(color: Color(0x0F1A1410), blurRadius: 24, offset: Offset(0, 8))],
  );

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: frame ? CardDots(glint: glint) : null,
      child: Container(padding: padding, decoration: frame ? decoration : null, child: child),
    );
  }
}

/// The painted vermilion dot border inside a white card's edge (Kalighat pop). [opacity] fades it with its card.
class CardDots extends CustomPainter {
  CardDots({this.glint, this.opacity = 1}) : super(repaint: glint);
  final Animation<double>? glint;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final rect = (Offset.zero & size).deflate(7);
    final metric = (Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(17)))).computeMetrics().first;
    final n = (metric.length / 10).floor();
    final step = metric.length / n;
    final g = glint?.value ?? 0;
    final p = Paint();
    for (var i = 0; i < n; i++) {
      // the wave: a bump that travels once round the border, starting at the top right corner
      var bump = 0.0;
      if (g > 0 && g < 1) {
        final at = ((i / n) - .18) % 1;
        final d = (g * 1.2 - at).abs();
        bump = d < .12 ? math.cos(d / .12 * math.pi / 2) : 0;
      }
      p.color = AdColors.vermilion.withValues(alpha: (.55 + .45 * bump) * opacity);
      canvas.drawCircle(metric.getTangentForOffset(i * step)!.position, 1.4 * (1 + .9 * bump), p);
    }
  }

  @override
  bool shouldRepaint(CardDots old) => old.opacity != opacity || old.glint != glint;
}
