import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import 'space.dart';

/// The pictures of each space, in the app's one system: a ring of fine dots in the space's colour, the way her ring of
/// days looks once she's inside, and the set's line icons. No flowers, feathers or faces.

double _window(double v, double from, double span) => ((v - from) / span).clamp(0.0, 1.0);

/// The space's colour for dots and rings, and for words and lines on white (AA).
extension SpaceColours on SpaceKind {
  Color get dots => switch (this) {
    SpaceKind.her => AdColors.rani,
    SpaceKind.his => AdColors.indigo,
    SpaceKind.your => AdColors.haldi,
  };

  Color get onWhite => switch (this) {
    SpaceKind.her => AdColors.raniText,
    SpaceKind.his => AdColors.cardIndigo,
    SpaceKind.your => AdColors.errorText,
  };
}

/// The emblem of a space at [size]: a ring of dots in its colour arriving clockwise as [open] runs 0 → 1, the first
/// few full, and a lock in the middle (a place that is only yours). One brighter dot travels slowly round it on
/// [time]; still with [reduced]. [lock] false leaves the middle empty (a small mark, where a lock would mislead).
class SpaceSymbol extends StatelessWidget {
  const SpaceSymbol({
    super.key,
    required this.kind,
    required this.open,
    required this.time,
    this.size = 200,
    this.reduced = false,
    this.lock = true,
    this.colour,
  });

  final SpaceKind kind;
  final Animation<double> open;
  final ValueListenable<double> time;
  final double size;
  final bool reduced;
  final bool lock;

  /// The dots' colour, when it must differ from the space's own (on ink, a lighter pink reads better).
  final Color? colour;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size.square(size), painter: _RingPainter(colour ?? kind.dots, open, time, reduced)),
          if (lock)
            AnimatedBuilder(
              animation: open,
              builder: (context, child) {
                final v = Curves.easeOutBack.transform(_window(open.value, .45, .4));
                return Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Transform.scale(scale: .7 + .3 * v, child: child),
                );
              },
              child: AdIcon(AdGlyph.lock, size: size * .3, color: kind.onWhite, weight: 1.6),
            ),
        ],
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.dots, this.open, this.time, this.reduced)
    : super(repaint: reduced ? open : Listenable.merge([open, time]));
  final Color dots;
  final Animation<double> open;
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    final k = s / 200;
    final v = open.value;
    final small = s < 60;
    final n = small ? 12 : 28;
    final rad = s / 2 - (small ? 4 : 10) * k;
    if (!small) {
      // a faint tinted disc inside, so the ring reads as a place
      canvas.drawCircle(c, rad - 18 * k, Paint()..color = dots.withValues(alpha: .07 * _window(v, 0, .4)));
    }
    final travel = reduced ? -1 : ((time.value / 6) % 1 * n).floor();
    for (var i = 0; i < n; i++) {
      final p = Curves.easeOutBack.transform(_window(v, i / n * .6, .3));
      if (p <= 0) continue;
      final a = -math.pi / 2 + i / n * 2 * math.pi;
      final full = i < (small ? 3 : 5);
      final lit = i == travel;
      final r =
          (full
              ? 5.0
              : lit
              ? 4.0
              : 2.6) *
          (small ? 1.9 : 1) *
          k;
      final colour = full || lit ? dots : dots.withValues(alpha: .45);
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * rad, r * p, Paint()..color = colour);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.dots != dots || old.reduced != reduced;
}

/// A small ring that gathers when [on] turns true (the gender step, on the chosen "Woman" tile, which is ink), and
/// fades when it turns false.
class LotusBloom extends StatefulWidget {
  const LotusBloom({super.key, required this.on, this.size = 34});
  final bool on;
  final double size;

  @override
  State<LotusBloom> createState() => _LotusBloomState();
}

class _LotusBloomState extends State<LotusBloom> with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: widget.on ? 1 : 0,
  );

  @override
  void didUpdateWidget(LotusBloom old) {
    super.didUpdateWidget(old);
    if (widget.on == old.on) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = widget.on ? 1 : 0;
    } else if (widget.on) {
      _open.forward(from: 0);
    } else {
      _open.reverse();
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpaceSymbol(
    kind: SpaceKind.her,
    open: _open,
    time: const AlwaysStoppedAnimation(0),
    size: widget.size,
    reduced: true,
    lock: false,
    colour: AdColors.pink,
  );
}

/// The icons of a space's promises, from the app's one set, in the space's colour on a soft tile. Decorative: the
/// words say it.
enum PromiseMark { symbol, lock, doctor }

class SpacePromiseIcon extends StatelessWidget {
  const SpacePromiseIcon({super.key, required this.mark, required this.kind, required this.time, this.reduced = false});
  final PromiseMark mark;
  final SpaceKind kind;
  final ValueListenable<double> time;
  final bool reduced;

  static AdGlyph glyphOf(PromiseMark m, SpaceKind k) => switch (m) {
    PromiseMark.lock => AdGlyph.lock,
    PromiseMark.doctor => AdGlyph.stethoscope,
    PromiseMark.symbol => switch (k) {
      SpaceKind.her => AdGlyph.heart,
      SpaceKind.his => AdGlyph.chat,
      SpaceKind.your => AdGlyph.sliders,
    },
  };

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: kind.dots.withValues(alpha: .1),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
      ),
      child: AdIcon(glyphOf(mark, kind), size: 24, color: kind.onWhite),
    ),
  );
}
