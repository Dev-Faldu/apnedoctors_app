import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'porcelain.dart';

/// Loading in Porcelain (6-every-screen.md, Loading; 5-flutter.md, `SkeletonBlock`): the screen's own layout drawn as
/// soft `stack-1` blocks with the same radii, one slow shimmer (1.6 s) sweeping across them like light over glaze;
/// never a full-screen spinner. Inside a button: three breathing dots ([BreathingDots]). With reduced motion the
/// blocks stay still.
///
/// The one waiting after EN (memory, 2026-12-16): a screen opens from what's on the phone at once, and a skeleton
/// stands only where something new is arriving. Lines take the height of the text they stand for, at the person's text
/// size, so nothing jumps when the real words land ([Arriving]).

/// One slow sweep, the same for every skeleton on screen.
const skeletonPeriod = Duration(milliseconds: 1600);

/// The blocks' colours: the block, and the light that crosses it.
({Color block, Color glint}) skeletonTones(PorcelainData p) {
  final c = p.colors;
  return p.night
      ? (block: c.stack1, glint: Color.lerp(c.stack2, c.lilacPrint, .10)!)
      : (block: Color.lerp(c.stack1, c.stack2, .7)!, glint: Color.lerp(c.card, c.lilacPrint, .10)!);
}

/// Everything under it shimmers as one: blocks are drawn in [skeletonTones]' block and one band of light crosses them
/// all every [skeletonPeriod]. Every skeleton on screen reads the same clock (the frame's time), so two cards sweep
/// together. A screen reader hears [label] once, never the blocks.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child, this.label = 'Loading'});

  final Widget child;

  /// What a screen reader hears once; null when another skeleton beside it already says it.
  final String? label;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _phase = ValueNotifier<double>(.3);

  void _tick(Duration _) {
    final now = SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds;
    _phase.value = (now % skeletonPeriod.inMicroseconds) / skeletonPeriod.inMicroseconds;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = porcelainMotion(context);
    if (motion && !_ticker.isActive) _ticker.start();
    if (!motion && _ticker.isActive) {
      _ticker.stop();
      _phase.value = .3;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tones = skeletonTones(Porcelain.of(context));
    final still = !porcelainMotion(context);
    // The sheen moves over blocks drawn once (their own layer); the mask is the only thing redrawn each frame, and on
    // a layer of its own so the page around the skeleton never is.
    final blocks = ExcludeSemantics(
      child: ValueListenableBuilder<double>(
        valueListenable: _phase,
        builder: (context, t, child) => RepaintBoundary(
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) => _sheen(bounds, tones.block, still ? tones.block : tones.glint, t),
            child: child,
          ),
        ),
        child: RepaintBoundary(child: widget.child),
      ),
    );
    final label = widget.label;
    return label == null ? blocks : Semantics(container: true, label: label, child: blocks);
  }

  /// A soft diagonal band, wider than a block's corner, travelling from just off the left to just off the right.
  static Shader _sheen(Rect bounds, Color block, Color glint, double t) {
    final centre = -.35 + t * 1.7;
    double at(double s) => s.clamp(0.0, 1.0);
    return LinearGradient(
      begin: const Alignment(-1, -.35),
      end: const Alignment(1, .35),
      colors: [block, block, glint, block, block],
      stops: [0, at(centre - .22), at(centre), at(centre + .22), 1],
    ).createShader(bounds);
  }
}

/// One block: a picture, a pill, a number. Its radius matches what it stands for.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, this.width, required this.height, this.radius = PorcelainRadius.chip});

  /// A round block (an icon circle, a face).
  const SkeletonBlock.circle(double size, {super.key}) : width = size, height = size, radius = size / 2;

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: skeletonTones(Porcelain.of(context)).block,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// One line of words still to come: as tall as a line of [style] at the person's text size, its bar about the height
/// of the letters, [widthFactor] of the space it has.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, required this.style, this.widthFactor = 1});

  final TextStyle style;
  final double widthFactor;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize ?? 16);
    final line = size * (style.height ?? 1.3);
    return SizedBox(
      height: line,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: widthFactor,
          child: SkeletonBlock(height: size * .62, radius: size),
        ),
      ),
    );
  }
}

/// A list row still to come, the shape of `ListRow` with an icon circle: the circle, its title, its line under.
/// [seed] varies the lengths so a column of them looks like words, not bars.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key, this.seed = 0, this.subtitle = true});

  final int seed;
  final bool subtitle;

  static const _titles = [.62, .48, .7, .55];
  static const _subs = [.82, .66, .74, .9];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s4, vertical: 14),
    child: Row(
      children: [
        const SkeletonBlock.circle(PorcelainSize.iconCircle),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonLine(style: PorcelainText.row, widthFactor: _titles[seed % _titles.length]),
              if (subtitle) ...[
                const SizedBox(height: 2),
                SkeletonLine(style: PorcelainText.label, widthFactor: _subs[seed % _subs.length]),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// The skeleton until [ready], then the real thing: the blocks fade as the words fade in and rise a few pixels into
/// their place (`glide`); the space eases to its new height. With reduced motion it simply swaps.
class Arriving extends StatelessWidget {
  const Arriving({super.key, required this.ready, required this.skeleton, required this.child});

  final bool ready;
  final Widget skeleton;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final now = ready
        ? KeyedSubtree(key: const ValueKey('arrived'), child: child)
        : KeyedSubtree(key: const ValueKey('arriving'), child: skeleton);
    if (!porcelainMotion(context)) return now;
    return AnimatedSize(
      duration: PorcelainTimes.glide,
      curve: PorcelainCurves.easeOutSoft,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: AnimatedSwitcher(
        duration: PorcelainTimes.glide,
        switchInCurve: PorcelainCurves.easeOutSoft,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final p in previous) Positioned(left: 0, right: 0, top: 0, child: ExcludeSemantics(child: p)),
            ?current,
          ],
        ),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: now,
      ),
    );
  }
}

/// Inside a button that's working: three dots breathing one after another (1.2 s). Still with reduced motion.
class BreathingDots extends StatefulWidget {
  const BreathingDots({super.key, required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  State<BreathingDots> createState() => _BreathingDotsState();
}

class _BreathingDotsState extends State<BreathingDots> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = porcelainMotion(context);
    if (motion && !_c.isAnimating) _c.repeat();
    if (!motion && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = !porcelainMotion(context);
    // A little bigger with large text, so they still read beside the words.
    final d = MediaQuery.textScalerOf(context).scale(widget.size).clamp(widget.size, widget.size * 1.6);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          // scaled down, never overflowing, when a busy button is narrow and the words are large
          builder: (context, _) => FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) SizedBox(width: d * .8),
                  _dot(d, still ? .6 : _breath(_c.value - i * .18)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 0..1 for one dot: a soft rise and fall in the first two thirds, then rest.
  static double _breath(double t) {
    final x = t % 1;
    if (x > .66) return 0;
    final u = x / .66;
    return Curves.easeInOut.transform(u < .5 ? u * 2 : (1 - u) * 2);
  }

  Widget _dot(double d, double b) => Transform.scale(
    scale: .78 + .22 * b,
    child: Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        color: widget.color.withValues(alpha: .35 + .65 * b),
        shape: BoxShape.circle,
      ),
    ),
  );
}
