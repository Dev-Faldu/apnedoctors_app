import 'package:flutter/widgets.dart';

import '../../core/brand/living_a.dart' show AShape;
import '../../core/theme/tokens.dart';

/// The assistant's mark, wherever you can ask: the a in paper white on a vermilion round (Today's Ask button, the
/// Ask sheet, "say it in your words"). [ring] adds the paper ring and lift it wears raised out of the ink bar.
class AskMark extends StatelessWidget {
  const AskMark({super.key, required this.size, this.ring = false});
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AdColors.vermilion,
        shape: BoxShape.circle,
        border: ring ? Border.all(color: AdColors.paper, width: 4) : null,
        boxShadow: ring ? AdShadow.lift : null,
      ),
      alignment: Alignment.center,
      child: CustomPaint(
        size: Size(size * .5, size * .5 * AShape.bounds.height / AShape.bounds.width),
        painter: const _PaperA(),
      ),
    ),
  );
}

class _PaperA extends CustomPainter {
  const _PaperA();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / AShape.bounds.width;
    canvas
      ..scale(k)
      ..translate(-AShape.bounds.left, -AShape.bounds.top);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AShape.stroke
      ..strokeCap = StrokeCap.round
      ..color = AdColors.paper;
    canvas
      ..drawCircle(Offset.zero, AShape.bowlRadius, stroke)
      ..drawPath(AShape.stem, stroke)
      ..drawCircle(const Offset(-AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.paper)
      ..drawCircle(const Offset(AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.paper);
  }

  @override
  bool shouldRepaint(_PaperA old) => false;
}
