import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/brand/living_a.dart';
import '../../core/theme/tokens.dart';
import '../space/space.dart' show SpaceKind;
import '../space/space_art.dart';
import 'card.dart';

/// The emergency card as an object you want to keep: a collectible in the colour you picked, painted paper with a
/// grain and a Kalighat white dot border, a foil shine that follows your finger, the emblem of your space, the a
/// pressed into its back as a seal. Drag to tilt it; tap to flip it to who to call.
class CardStage extends StatefulWidget {
  const CardStage({
    super.key,
    required this.card,
    required this.name,
    required this.kind,
    required this.time,
    required this.width,
    required this.flipped,
    required this.enter,
    this.onFlip,
    this.shineAt,
    this.reduced = false,
  });

  final EmergencyCard card;
  final String name;
  final SpaceKind kind;
  final ValueListenable<double> time;
  final double width;

  /// Showing its back (who to call).
  final bool flipped;

  /// 0 → 1: the card rising and turning into place.
  final Animation<double> enter;

  /// Tapped: flip it.
  final VoidCallback? onFlip;

  /// Seconds on [time] when a bright shine should sweep across it (saved).
  final double? shineAt;
  final bool reduced;

  /// The card is designed at this size and scaled to [width].
  static const design = Size(342, 226);

  static double heightFor(double width) => width * design.height / design.width;

  @override
  State<CardStage> createState() => _CardStageState();
}

class _CardStageState extends State<CardStage> with TickerProviderStateMixin {
  late final _flip = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: widget.flipped ? 1 : 0,
  );
  late final _settle = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  Offset _tilt = Offset.zero;
  Offset _tiltFrom = Offset.zero;

  @override
  void initState() {
    super.initState();
    _settle.addListener(() {
      setState(() => _tilt = Offset.lerp(_tiltFrom, Offset.zero, Curves.elasticOut.transform(_settle.value))!);
    });
  }

  @override
  void didUpdateWidget(CardStage old) {
    super.didUpdateWidget(old);
    if (widget.flipped == old.flipped) return;
    if (widget.reduced) {
      _flip.value = widget.flipped ? 1 : 0;
    } else {
      widget.flipped
          ? _flip.animateTo(1, curve: Curves.easeInOutCubic)
          : _flip.animateBack(0, curve: Curves.easeInOutCubic);
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    _settle.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    if (widget.reduced) return;
    _settle.stop();
    setState(() {
      _tilt = Offset(
        (_tilt.dx + d.delta.dx / widget.width * 2.2).clamp(-1.0, 1.0),
        (_tilt.dy + d.delta.dy / widget.width * 2.2).clamp(-1.0, 1.0),
      );
    });
  }

  void _release([DragEndDetails? _]) {
    if (widget.reduced) return;
    _tiltFrom = _tilt;
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = CardStage.heightFor(w);
    return Semantics(
      label: CardCopy.spoken(widget.card, name: widget.name),
      button: widget.onFlip != null,
      onTapHint: 'flip the card',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onFlip == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onFlip!();
              },
        onPanUpdate: _drag,
        onPanEnd: _release,
        onPanCancel: _release,
        child: SizedBox(
          width: w,
          height: h,
          child: AnimatedBuilder(
            animation: Listenable.merge([_flip, widget.enter, widget.time]),
            builder: (context, _) {
              final e = Curves.easeOutBack.transform(widget.enter.value.clamp(0.0, 1.0));
              final turn = _flip.value * math.pi;
              final t = widget.reduced ? 0.0 : widget.time.value;
              // a breath of life when nobody is touching it
              final idle = widget.reduced ? Offset.zero : Offset(math.sin(t * .7) * .06, math.cos(t * .55) * .05);
              final tilt = _tilt + idle;
              final m = Matrix4.identity()
                ..setEntry(3, 2, .0011)
                ..translateByDouble(0, (1 - e) * 70, 0, 1)
                ..rotateX(-tilt.dy * .22 + (1 - e) * .9)
                ..rotateY(tilt.dx * .28 + turn);
              final back = turn > math.pi / 2;
              final face = MediaQuery.withNoTextScaling(
                child: FittedBox(
                  child: SizedBox.fromSize(
                    size: CardStage.design,
                    child: back
                        ? Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.rotationY(math.pi),
                            child: _CardBack(
                              card: widget.card,
                              time: widget.time,
                              tilt: tilt,
                              shineAt: widget.shineAt,
                              reduced: widget.reduced,
                            ),
                          )
                        : _CardFront(
                            card: widget.card,
                            name: widget.name,
                            kind: widget.kind,
                            time: widget.time,
                            tilt: tilt,
                            shineAt: widget.shineAt,
                            reduced: widget.reduced,
                          ),
                  ),
                ),
              );
              return Opacity(
                opacity: widget.enter.value.clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.center,
                  transform: m,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26 * w / CardStage.design.width),
                      boxShadow: [
                        BoxShadow(
                          color: AdColors.cardShade,
                          blurRadius: 30,
                          spreadRadius: -12,
                          offset: Offset(tilt.dx * -10, 22 + tilt.dy * 6),
                        ),
                      ],
                    ),
                    child: face,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The card's paper: its colour, a fine grain, a Kalighat white dot border, and the foil shine.
class _Paper extends StatelessWidget {
  const _Paper({
    required this.colour,
    required this.time,
    required this.tilt,
    required this.shineAt,
    required this.reduced,
    required this.child,
  });
  final CardColour colour;
  final ValueListenable<double> time;
  final Offset tilt;
  final double? shineAt;
  final bool reduced;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.all(Radius.circular(26)),
    child: CustomPaint(
      painter: _PaperPainter(colour, time.value, tilt, shineAt, reduced),
      foregroundPainter: _FoilPainter(colour, reduced ? 0 : time.value, tilt, shineAt, reduced),
      child: child,
    ),
  );
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(this.colour, this.t, this.tilt, this.shineAt, this.reduced);
  final CardColour colour;
  final double t;
  final Offset tilt;
  final double? shineAt;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // the paper, a touch lighter at the top like light falling on it
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.alphaBlend(AdColors.white.withValues(alpha: .1), colour.paper), colour.paper],
        ).createShader(rect),
    );
    // a fine grain, the same every time
    final r = math.Random(7);
    for (var i = 0; i < 260; i++) {
      canvas.drawCircle(
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height),
        .5 + r.nextDouble() * .6,
        Paint()..color = (i.isEven ? AdColors.white : AdColors.ink).withValues(alpha: .07),
      );
    }
    // a big soft painted lotus-petal sweep in the corner, the card's own pattern
    final sweep = Path()
      ..moveTo(size.width * .62, size.height)
      ..cubicTo(
        size.width * .7,
        size.height * .45,
        size.width * .95,
        size.height * .32,
        size.width * 1.05,
        size.height * .3,
      )
      ..lineTo(size.width * 1.05, size.height)
      ..close();
    canvas.drawPath(sweep, Paint()..color = AdColors.white.withValues(alpha: .07));
    // the white dot border
    final border = RRect.fromRectAndRadius(rect.deflate(10), const Radius.circular(18));
    final dot = Paint()..color = AdColors.white.withValues(alpha: colour == CardColour.haldi ? .95 : .78);
    for (final m in (Path()..addRRect(border)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        final p = m.getTangentForOffset(d);
        if (p != null) canvas.drawCircle(p.position, 1.15, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.colour != colour;
}

/// The foil: a soft band of light in the card's own palette, moving with the tilt and drifting slowly on its own; a
/// bright sweep when the card is saved.
class _FoilPainter extends CustomPainter {
  _FoilPainter(this.colour, this.t, this.tilt, this.shineAt, this.reduced);
  final CardColour colour;
  final double t;
  final Offset tilt;
  final double? shineAt;
  final bool reduced;

  void _band(Canvas canvas, Size size, double at, double width, double strength) {
    final cx = at * size.width;
    final band = Rect.fromLTWH(cx - width / 2, -size.height, width, size.height * 3);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-.42)
      ..translate(-size.width / 2, -size.height / 2);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: [
            AdColors.white.withValues(alpha: 0),
            AdColors.white.withValues(alpha: .26 * strength),
            colour.accent.withValues(alpha: .2 * strength),
            AdColors.pink.withValues(alpha: .18 * strength),
            AdColors.white.withValues(alpha: 0),
          ],
          stops: const [0, .35, .5, .65, 1],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final drift = reduced ? .72 : ((t / 9) % 1) * 1.6 - .3;
    _band(canvas, size, drift + tilt.dx * .45, size.width * .3, .9);
    final s = shineAt;
    if (s != null && !reduced) {
      final e = ((t - s) / 1.1).clamp(0.0, 1.0);
      if (e > 0 && e < 1) _band(canvas, size, -.3 + Curves.easeInOutCubic.transform(e) * 1.7, size.width * .22, 2.4);
    }
  }

  @override
  bool shouldRepaint(_FoilPainter old) => true;
}

/// A painted blood drop: the card's accent, an ink outline heavier down one side, a white shine.
class BloodDrop extends StatelessWidget {
  const BloodDrop({super.key, required this.fill, this.size = const Size(26, 34), this.outline = AdColors.ink});
  final Color fill;
  final Size size;
  final Color outline;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: size, painter: _DropPainter(fill, outline)),
  );
}

Path dropPath(Size s) => Path()
  ..moveTo(s.width / 2, 0)
  ..cubicTo(s.width * .72, s.height * .3, s.width, s.height * .48, s.width, s.height * .66)
  ..arcToPoint(Offset(0, s.height * .66), radius: Radius.circular(s.width / 2))
  ..cubicTo(0, s.height * .48, s.width * .28, s.height * .3, s.width / 2, 0)
  ..close();

class _DropPainter extends CustomPainter {
  _DropPainter(this.fill, this.outline);
  final Color fill;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final p = dropPath(size);
    final k = size.width / 26;
    canvas
      ..drawPath(p, Paint()..color = fill)
      ..drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * k
          ..color = outline,
      )
      // heavier down one side
      ..drawPath(
        Path()
          ..moveTo(size.width / 2, 0)
          ..cubicTo(size.width * .72, size.height * .3, size.width, size.height * .48, size.width, size.height * .66),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * k
          ..strokeCap = StrokeCap.round
          ..color = outline,
      )
      ..drawLine(
        Offset(size.width * .3, size.height * .58),
        Offset(size.width * .34, size.height * .74),
        Paint()
          ..strokeWidth = 2.2 * k
          ..strokeCap = StrokeCap.round
          ..color = AdColors.white.withValues(alpha: .8),
      );
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.fill != fill || old.outline != outline;
}

/// The a, pressed into the card like a seal.
class _Seal extends StatelessWidget {
  const _Seal({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(40, 34), painter: _SealPainter(color));
}

class _SealPainter extends CustomPainter {
  _SealPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / AShape.bounds.width;
    canvas
      ..scale(s)
      ..translate(-AShape.bounds.left, -AShape.bounds.top);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AShape.stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas
      ..drawCircle(Offset.zero, AShape.bowlRadius, stroke)
      ..drawPath(AShape.stem, stroke)
      ..drawCircle(const Offset(-AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = color)
      ..drawCircle(const Offset(AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.color != color;
}

/// A word that lands on the card: it drops in from a little above, bigger, and settles (a stamp).
class _Lands extends StatelessWidget {
  const _Lands({super.key, required this.child, this.reduced = false});
  final Widget child;
  final bool reduced;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 460),
    curve: Curves.easeOutBack,
    builder: (context, v, child) => Opacity(
      opacity: v.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, (1 - v) * -14),
        child: Transform.scale(scale: 1 + (1 - v) * .5, child: child),
      ),
    ),
    child: child,
  );
}

class _CardFront extends StatelessWidget {
  const _CardFront({
    required this.card,
    required this.name,
    required this.kind,
    required this.time,
    required this.tilt,
    required this.shineAt,
    required this.reduced,
  });
  final EmergencyCard card;
  final String name;
  final SpaceKind kind;
  final ValueListenable<double> time;
  final Offset tilt;
  final double? shineAt;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final c = card.colour;
    final quiet = c.onPaper.withValues(alpha: .78);
    final shown = card.allergies.take(2).toList();
    final more = card.allergies.length - shown.length;
    return _Paper(
      colour: c,
      time: time,
      tilt: tilt,
      shineAt: shineAt,
      reduced: reduced,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(CardCopy.cardTitle.toUpperCase(), style: KpType.cardLabel.copyWith(color: c.onPaper)),
                const Spacer(),
                // the emblem of your space, in a white seal
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AdColors.paper,
                    shape: BoxShape.circle,
                    border: Border.all(color: AdColors.white, width: 2),
                  ),
                  child: SpaceSymbol(
                    kind: kind,
                    open: kAlwaysCompleteAnimation,
                    time: time,
                    size: 36,
                    reduced: reduced,
                    ring: false,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(CardCopy.bloodTag.toUpperCase(), style: KpType.cardLabel.copyWith(color: quiet)),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: BloodDrop(fill: c.accent),
                        ),
                        const SizedBox(width: 10),
                        _Lands(
                          key: ValueKey(card.blood),
                          reduced: reduced,
                          child: Text(
                            card.blood?.printed ?? CardCopy.noBlood,
                            style: KpType.cardBlood.copyWith(color: card.blood == null ? quiet : c.onPaper),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KpType.cardHolder.copyWith(color: c.onPaper),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(CardCopy.allergicTo.toUpperCase(), style: KpType.cardLabel.copyWith(color: quiet)),
                const SizedBox(width: 10),
                if (shown.isEmpty) Text(CardCopy.nothingYet, style: KpType.cardQuiet.copyWith(color: quiet)),
                for (final a in shown)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: _Lands(
                        key: ValueKey('a:$a'),
                        reduced: reduced,
                        child: _Pill(text: a, colour: c),
                      ),
                    ),
                  ),
                if (more > 0) Text('+$more', style: KpType.cardPill.copyWith(color: c.onPaper)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.colour});
  final String text;
  final CardColour colour;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: colour.onPaper.withValues(alpha: .16),
      borderRadius: const BorderRadius.all(Radius.circular(12)),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: KpType.cardPill.copyWith(color: colour.onPaper),
    ),
  );
}

class _CardBack extends StatelessWidget {
  const _CardBack({
    required this.card,
    required this.time,
    required this.tilt,
    required this.shineAt,
    required this.reduced,
  });
  final EmergencyCard card;
  final ValueListenable<double> time;
  final Offset tilt;
  final double? shineAt;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final c = card.colour;
    final quiet = c.onPaper.withValues(alpha: .78);
    final stripe = c == CardColour.ink ? AdColors.white.withValues(alpha: .16) : AdColors.ink.withValues(alpha: .88);
    return _Paper(
      colour: c,
      time: time,
      tilt: tilt,
      shineAt: shineAt,
      reduced: reduced,
      child: Stack(
        children: [
          // the stripe across the back, like a real card's
          Positioned(
            left: 0,
            right: 0,
            top: 20,
            height: 34,
            child: Container(
              color: stripe,
              padding: const EdgeInsets.only(left: 24),
              alignment: Alignment.centerLeft,
              child: Text(CardCopy.call112.toUpperCase(), style: KpType.cardLabel.copyWith(color: AdColors.white)),
            ),
          ),
          Positioned(
            left: 24,
            right: 20,
            top: 66,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(CardCopy.whoToCall.toUpperCase(), style: KpType.cardLabel.copyWith(color: quiet)),
                const SizedBox(height: 6),
                if (card.contacts.isEmpty) Text(CardCopy.nobodyYet, style: KpType.cardQuiet.copyWith(color: quiet)),
                for (final p in card.contacts)
                  _Lands(
                    key: ValueKey('c:${p.phone}'),
                    reduced: reduced,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: p.name,
                                    style: KpType.cardContact.copyWith(color: c.onPaper),
                                  ),
                                  TextSpan(
                                    text: '  ${p.relation.label.toLowerCase()}',
                                    style: KpType.cardQuiet.copyWith(color: quiet),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(p.printed, style: KpType.cardNumber.copyWith(color: c.onPaper)),
                        ],
                      ),
                    ),
                  ),
                const Spacer(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: card.conditions.isEmpty
                          ? const SizedBox.shrink()
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  CardCopy.doctorKnows.toUpperCase(),
                                  style: KpType.cardLabel.copyWith(color: quiet),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  card.conditions.join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: KpType.cardQuiet.copyWith(color: c.onPaper),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 10),
                    _Seal(color: c.onPaper.withValues(alpha: .4)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A blood group to pick: a painted drop with the group inside it. Picked, it fills vermilion and the group turns
/// white; it bounces when tapped.
class DropToken extends StatelessWidget {
  const DropToken({super.key, required this.group, required this.on, required this.onTap});
  final BloodGroup group;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: on,
      label: group.spoken,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedScale(
          scale: on ? 1.08 : 1,
          duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          child: SizedBox(
            width: 64,
            height: 76,
            child: Stack(
              alignment: Alignment.center,
              children: [
                BloodDrop(
                  fill: on ? AdColors.vermilion : AdColors.white,
                  size: const Size(60, 74),
                  outline: on ? AdColors.ink : AdColors.ink.withValues(alpha: .55),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(
                      group.printed,
                      style: KpType.dropGroup.copyWith(color: on ? AdColors.white : AdColors.ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A colour to pick for the card: a painted round with a white dot ring; picked, an ink ring and a tick.
class ColourSwatch extends StatelessWidget {
  const ColourSwatch({super.key, required this.colour, required this.on, required this.onTap});
  final CardColour colour;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: on,
      label: '${colour.label} card',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 220),
          width: 56,
          height: 56,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: on ? AdColors.ink : AdColors.paperClear, width: 2.5),
          ),
          child: CustomPaint(painter: _SwatchPainter(colour, on)),
        ),
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.colour, this.on);
  final CardColour colour;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = colour.paper);
    for (var i = 0; i < 16; i++) {
      final a = i / 16 * 2 * math.pi;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (r - 5),
        1.2,
        Paint()..color = AdColors.white.withValues(alpha: .85),
      );
    }
    if (on) {
      final tick = Path()
        ..moveTo(c.dx - 7, c.dy)
        ..lineTo(c.dx - 2, c.dy + 5)
        ..lineTo(c.dx + 8, c.dy - 6);
      canvas.drawPath(
        tick,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = colour.onPaper,
      );
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.colour != colour || old.on != on;
}
