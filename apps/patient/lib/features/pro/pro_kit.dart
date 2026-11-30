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
  const ProPage({
    super.key,
    required this.body,
    this.dock,
    this.onBack,
    this.backLabel = 'Back',
    this.glow,
    this.label = 'APNEDOCTORS FOR PARTNERS',
    this.overlay,
  });

  /// Builds the scrolling body with the page's clock.
  final Widget Function(BuildContext context, ValueListenable<double> time) body;
  final Widget? dock;
  final VoidCallback? onBack;
  final String backLabel;
  final Color? glow;

  /// The words in indigo beside Back.
  final String label;

  /// Drawn over the whole page (a sheet).
  final Widget? overlay;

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
      value: SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: AdColors.paper,
        child: Stack(
          children: [
            Column(
              children: [
                SizedBox(height: mq.padding.top),
                // the partner side's mark, where the patient flows hang their toran: Back and "for partners" in indigo
                SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      if (widget.onBack != null)
                        ProBack(onTap: widget.onBack!, label: widget.backLabel)
                      else
                        const SizedBox(width: 16),
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                            style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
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
            ?widget.overlay,
          ],
        ),
      ),
    );
  }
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
      ..color = AdColors.ink,
  );

  @override
  bool shouldRepaint(_Chevron old) => false;
}

/// A quiet second action on ink, 48 px tall.
class ProQuiet extends StatelessWidget {
  const ProQuiet({super.key, required this.label, required this.onTap, this.color = AdColors.proIndigo});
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

/// The a in its seat, wearing its stethoscope: ink tubes round the bowl, the chest piece in haldi. Room is left below it
/// for the chest piece.
class StethoscopeA extends StatelessWidget {
  const StethoscopeA({super.key, required this.size, this.mood = AMood.breathing});

  /// The a's width (its bounds).
  final double size;
  final AMood mood;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: EdgeInsets.only(bottom: 36 * size / 125),
      child: LivingA(mood: mood, size: size, wear: paintStethoscope),
    ),
  );
}
