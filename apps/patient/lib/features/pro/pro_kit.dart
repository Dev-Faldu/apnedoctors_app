import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/living_a.dart';
import 'pro_art.dart';

/// The ink page every partner screen shares: calm ink paper with a fine grain and a soft glow of the kind's colour
/// that drifts slowly (still with reduced motion), a top bar with Back, the body, and the main action docked above
/// the keyboard.
class ProPage extends StatefulWidget {
  const ProPage({super.key, required this.body, this.dock, this.onBack, this.backLabel = 'Back', this.glow});

  /// Builds the scrolling body with the page's clock.
  final Widget Function(BuildContext context, ValueListenable<double> time) body;
  final Widget? dock;
  final VoidCallback? onBack;
  final String backLabel;
  final Color? glow;

  @override
  State<ProPage> createState() => _ProPageState();
}

class _ProPageState extends State<ProPage> with SingleTickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final dock = widget.dock;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: AdColors.proInk,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _Glow(_clock, widget.glow ?? AdColors.haldi, mq.disableAnimations)),
              ),
            ),
            Column(
              children: [
                SizedBox(height: mq.padding.top),
                SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      if (widget.onBack != null) ProBack(onTap: widget.onBack!, label: widget.backLabel),
                    ],
                  ),
                ),
                Expanded(child: widget.body(context, _clock)),
                if (dock != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      AdSpace.side,
                      8,
                      AdSpace.side,
                      math.max(16, mq.viewInsets.bottom > 0 ? 12 : mq.padding.bottom),
                    ),
                    child: SizedBox(width: double.infinity, child: dock),
                  ),
                SizedBox(height: mq.viewInsets.bottom),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends CustomPainter {
  _Glow(this.clock, this.color, this.reduced) : super(repaint: reduced ? null : clock);
  final ValueListenable<double> clock;
  final Color color;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : clock.value;
    void glow(Offset c, double r, double a) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: a),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    glow(
      Offset(size.width * (.86 + .05 * math.sin(t * .21)), size.height * (.1 + .03 * math.cos(t * .17))),
      size.width * .75,
      .16,
    );
    glow(
      Offset(size.width * (.1 + .05 * math.cos(t * .15)), size.height * (.88 + .02 * math.sin(t * .19))),
      size.width * .6,
      .08,
    );
    final r = math.Random(3);
    final dot = Paint()..color = AdColors.white.withValues(alpha: .035);
    for (var i = 0; i < 220; i++) {
      canvas.drawCircle(Offset(r.nextDouble() * size.width, r.nextDouble() * size.height), .7, dot);
    }
  }

  @override
  bool shouldRepaint(_Glow old) => old.color != color || old.reduced != reduced;
}

/// A scrolling body: [top] from the top, [bottom] at the bottom of the screen when there's room.
class ProScroll extends StatelessWidget {
  const ProScroll({super.key, required this.top, this.bottom = const SizedBox.shrink()});
  final List<Widget> top;
  final Widget bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: FillColumn(
        minHeight: box.maxHeight,
        top: Padding(
          padding: const EdgeInsets.fromLTRB(AdSpace.side, 8, AdSpace.side, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: top),
        ),
        bottom: Padding(padding: const EdgeInsets.fromLTRB(AdSpace.side, 0, AdSpace.side, 8), child: bottom),
      ),
    ),
  );
}

/// A partner screen's headline: lowercase, wide and heavy, in paper; one size per screen, never breaking a word.
class ProHeadline extends StatelessWidget {
  const ProHeadline(this.text, {super.key, this.room});
  final String text;

  /// Width left for it (the side margins already taken off).
  final double? room;

  @override
  Widget build(BuildContext context) {
    final width = room ?? MediaQuery.sizeOf(context).width - 2 * AdSpace.side;
    final h1 = HeadlineFit.fitted(ProType.h1(), text, width);
    return Semantics(
      header: true,
      label: text.replaceAll('\n', ' '),
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1, text, width),
        child: CssParagraph(text, style: h1),
      ),
    );
  }
}

/// Back, in paper, 48 px.
class ProBack extends StatelessWidget {
  const ProBack({super.key, required this.onTap, this.label = 'Back'});
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: CustomPaint(size: const Size(22, 22), painter: _Chevron()),
        ),
      ),
    ),
  );
}

class _Chevron extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(14, 4)
      ..lineTo(6, 11)
      ..lineTo(14, 18),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AdColors.paper,
  );

  @override
  bool shouldRepaint(_Chevron old) => false;
}

/// A quiet second action on ink, 48 px tall.
class ProQuiet extends StatelessWidget {
  const ProQuiet({super.key, required this.label, required this.onTap, this.color = AdColors.paper});
  final String label;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    enabled: onTap != null,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
            style: ProType.quiet.copyWith(
              color: color,
              decoration: TextDecoration.underline,
              decorationColor: color.withValues(alpha: .5),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The a on a die-cut paper sticker, wearing its stethoscope: ink tubes round the bowl, the chest piece in haldi. On
/// ink the a's own ink eyes need paper behind them.
class StethoscopeA extends StatelessWidget {
  const StethoscopeA({super.key, required this.size, this.mood = AMood.breathing});

  /// The a's width (its bounds); the sticker is about 1.4 times that.
  final double size;
  final AMood mood;

  @override
  Widget build(BuildContext context) {
    final s = size / 125;
    final d = 176 * s;
    return ExcludeSemantics(
      child: SizedBox(
        width: d,
        height: d,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _Sticker())),
            // the a's box: its bowl centre sits a little above and left of the sticker's centre, so the a and the
            // stethoscope hanging under it are centred together
            Positioned(
              left: 26 * s,
              top: -5 * s,
              child: LivingA(mood: mood, size: size, wear: paintStethoscope),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sticker extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas
      ..drawCircle(
        c + const Offset(0, 6),
        r,
        Paint()
          ..color = AdColors.black40
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      )
      ..drawCircle(c, r, Paint()..color = AdColors.white)
      ..drawCircle(c, r - 5, Paint()..color = AdColors.paper);
    final dot = Paint()..color = AdColors.haldi;
    const n = 44;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r - 11), 1.4, dot);
    }
  }

  @override
  bool shouldRepaint(_Sticker old) => false;
}
