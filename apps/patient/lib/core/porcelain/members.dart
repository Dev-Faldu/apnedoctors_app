// What people pay for, made to feel like it (founder, 2026-12-28: "every thing thats paying should have extreme special
// classy everything … every paid subscription"). Porcelain's own rule stays: the member colour (`plus` champagne, and
// Pro's indigo for doctors) marks only what's paid, never care or safety, which look the same on every plan.
//
// The member card is the one object made of foil: a pearl ground in the plan's colour, a fine engraving drawn once, a
// double rule like a banknote's, and a band of light that crosses it as it arrives (and, on a plan's own page, now and
// then after). The light moves on its own layer at paint time, so nothing else redraws (smooth rule SM-01). Reduced
// motion: no light, everything in place.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'porcelain.dart';
import 'widgets.dart';

/// Which plan a member card is: Plus and Family wear champagne, Pro its indigo with champagne foil.
enum MemberTier { plus, family, pro }

/// The plan's colours: the ground, the words on it, the foil (rules, engraving and the member mark's print).
({Color fill, Color deep, Color foil, Color engrave}) memberColours(PorcelainColors c, MemberTier tier) =>
    switch (tier) {
      MemberTier.pro => (fill: c.pro, deep: c.proDeep, foil: c.plusPrint, engrave: c.proDeep),
      _ => (fill: c.plus, deep: c.plusDeep, foil: c.plusPrint, engrave: c.plusDeep),
    };

/// How often the light crosses a member card.
enum MemberShine {
  /// Once as it arrives, and again when it's pressed.
  once,

  /// As it arrives, then every 8 seconds: only on a plan's own page.
  loop,
}

/// The member mark (Porcelain's icons: "Plus member, a small star in a circle", print `plus-print`): an ink line over a
/// champagne print set a little off, like the riso icons.
class MemberMark extends StatelessWidget {
  const MemberMark({super.key, this.size = 22, this.color, this.print});

  final double size;
  final Color? color;
  final Color? print;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(line: color ?? c.plusDeep, print: print ?? c.plusPrint),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.line, required this.print});

  final Color line;
  final Color print;

  Path _star(Offset centre, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * .45;
      final o = centre + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final centre = size.center(Offset.zero);
    final w = math.max(1.2, s * .075);
    // the print, a little off to the bottom right
    canvas.drawPath(_star(centre + Offset(s * .06, s * .06), s * .27), Paint()..color = print);
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(centre, s / 2 - w / 2, stroke);
    canvas.drawPath(_star(centre, s * .27), stroke);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.line != line || old.print != print;
}

/// A small member capsule: the mark and a word ("Plus", "7 days free", "Member"), in the plan's colours.
class MemberBadge extends StatelessWidget {
  const MemberBadge(this.label, {super.key, this.tier = MemberTier.plus});

  final String label;
  final MemberTier tier;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    // a badge sits on a white card or on a member card; on Pro's card it wears champagne, as the plan badge does
    final m = memberColours(c, MemberTier.plus);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        decoration: BoxDecoration(
          color: m.fill,
          borderRadius: BorderRadius.circular(PorcelainRadius.pill),
          border: Border.all(color: m.foil),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MemberMark(size: 18, color: m.deep, print: m.foil),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: PorcelainText.caption.copyWith(color: m.deep, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One thing a plan has, on its member card or under it: the mark, then the words.
class MemberLine extends StatelessWidget {
  const MemberLine(this.text, {super.key, this.tier = MemberTier.plus, this.onCard = false});

  final String text;
  final MemberTier tier;

  /// On the member card itself (its own colours), or on a white card under it (ink words).
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final m = memberColours(c, tier);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: MemberMark(size: 20, color: onCard ? m.deep : c.ink, print: m.foil),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: PorcelainText.body.copyWith(color: onCard ? m.deep : c.ink)),
        ),
      ],
    );
  }
}

/// The member card: the plan as an object made of foil. Its words are the plan's own (name, price, what's in it) and
/// only ever true: a price says "once paying switches on" until it does.
class MemberCard extends StatefulWidget {
  const MemberCard({
    super.key,
    required this.tier,
    required this.title,
    this.eyebrow = 'ApneDoctors',
    this.price,
    this.note,
    this.detail,
    this.lines = const [],
    this.badge,
    this.footer,
    this.onTap,
    this.shine = MemberShine.once,
    this.compact = false,
  });

  final MemberTier tier;

  /// The plan's name, big: "Plus", "Family", "Pro".
  final String title;
  final String eyebrow;
  final String? price;
  final String? note;

  /// A second, quieter line under the note.
  final String? detail;
  final List<String> lines;

  /// Beside the eyebrow (the mark when null).
  final Widget? badge;
  final Widget? footer;
  final VoidCallback? onTap;
  final MemberShine shine;

  /// A smaller card for a list (Profile, AI settings): the name in `title` size, no engraving's full rosette.
  final bool compact;

  @override
  State<MemberCard> createState() => _MemberCardState();
}

class _MemberCardState extends State<MemberCard> with SingleTickerProviderStateMixin {
  // one cycle: the light crosses in its first 1.5 s; a loop waits out the rest
  static const _cross = Duration(milliseconds: 1500);
  static const _cycle = Duration(seconds: 8);

  late final AnimationController _light = AnimationController(vsync: this);
  bool _still = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (_started && still == _still) return;
    _still = still;
    _started = true;
    if (still) {
      _light.stop();
      _light.value = 1;
    } else {
      _shine();
    }
  }

  void _shine() {
    if (_still) return;
    if (widget.shine == MemberShine.loop) {
      _light.duration = _cycle;
      _light.repeat();
    } else {
      _light.duration = _cross;
      _light.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final m = memberColours(c, widget.tier);
    final r = widget.compact ? PorcelainRadius.card : PorcelainRadius.hero;
    final night = Porcelain.of(context).night;
    final loop = widget.shine == MemberShine.loop;
    final words = Padding(
      padding: EdgeInsets.all(widget.compact ? 18 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // the eyebrow and the badge share a line while they fit; at large text the badge goes under it
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                widget.eyebrow.toUpperCase(),
                style: PorcelainText.caption.copyWith(color: m.deep, fontWeight: FontWeight.w700, letterSpacing: 2.2),
              ),
              widget.badge ?? MemberMark(size: widget.compact ? 22 : 26, color: m.deep, print: m.foil),
            ],
          ),
          SizedBox(height: widget.compact ? 6 : 14),
          // the plan's name stays whole on one line: it shrinks before it would break
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              widget.title,
              maxLines: 1,
              style: (widget.compact ? PorcelainText.title : PorcelainText.display).copyWith(color: m.deep),
            ),
          ),
          if (widget.price != null) ...[
            SizedBox(height: widget.compact ? 2 : 6),
            Text(
              widget.price!,
              style: PorcelainText.headline.copyWith(
                color: m.deep,
                fontFeatures: const [ui.FontFeature.tabularFigures()],
              ),
            ),
          ],
          if (widget.note != null) ...[
            const SizedBox(height: 4),
            Text(widget.note!, style: PorcelainText.sub.copyWith(color: m.deep)),
          ],
          if (widget.detail != null) ...[
            const SizedBox(height: 2),
            Text(widget.detail!, style: PorcelainText.label.copyWith(color: m.deep)),
          ],
          if (widget.lines.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (final (i, l) in widget.lines.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: MemberLine(l, tier: widget.tier, onCard: true),
              ),
          ],
          if (widget.footer != null) ...[const SizedBox(height: 16), widget.footer!],
        ],
      ),
    );
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        border: Border.all(color: m.foil),
        boxShadow: p.shadows.floatHero,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(r - 1),
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  painter: _GroundPainter(
                    fill: m.fill,
                    card: c.card,
                    foil: m.foil,
                    engrave: m.engrave,
                    radius: r - 1,
                    compact: widget.compact,
                    night: night,
                  ),
                ),
              ),
            ),
            // the light crosses the foil, under the words, so they stay crisp as it passes
            if (!_still)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _LightPainter(
                        _light,
                        // the light is the page's brightest: white by day, the ink's near-white at night
                        light: night ? c.ink : c.card,
                        night: night,
                        // a loop's light crosses in the first part of its cycle; a single pass uses all of it
                        window: loop ? _cross.inMilliseconds / _cycle.inMilliseconds : 1,
                      ),
                    ),
                  ),
                ),
              ),
            RepaintBoundary(child: words),
          ],
        ),
      ),
    );
    final tappable = widget.onTap == null
        ? card
        : Pressable(
            onTap: () {
              if (!loop) _shine();
              widget.onTap!();
            },
            child: card,
          );
    return Semantics(container: true, child: tappable);
  }
}

/// The pearl ground, its engraving and its double rule: drawn once.
class _GroundPainter extends CustomPainter {
  _GroundPainter({
    required this.fill,
    required this.card,
    required this.foil,
    required this.engrave,
    required this.radius,
    required this.compact,
    required this.night,
  });

  final Color fill;
  final Color card;
  final Color foil;
  final Color engrave;
  final double radius;
  final bool compact;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // pearl: lighter at the top left, the plan's colour across, the foil's warmth at the bottom right
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.bottomRight,
          [Color.lerp(fill, card, night ? .2 : .55)!, fill, Color.lerp(fill, foil, night ? .35 : .55)!],
          const [0, .55, 1],
        ),
    );
    // the engraving: a guilloché rosette off to the top right, fine lines like a banknote's
    final centre = Offset(size.width * .92, size.height * (compact ? .1 : .16));
    final reach = math.max(size.width, size.height) * (compact ? .7 : .78);
    final line = Paint()
      ..color = engrave.withValues(alpha: night ? .16 : .11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7;
    const petals = 14;
    final rings = compact ? 7 : 12;
    for (var k = 0; k < rings; k++) {
      final base = reach * (.22 + .78 * k / rings);
      final wave = base * .07;
      final path = Path();
      const steps = 240;
      for (var i = 0; i <= steps; i++) {
        final t = i / steps * math.pi * 2;
        final rr = base + wave * math.sin(petals * t + k * .55);
        final o = centre + Offset(math.cos(t) * rr, math.sin(t) * rr);
        i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path..close(), line);
    }
    // the double rule, inset like a certificate's
    final inset = compact ? 5.0 : 7.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(inset), Radius.circular(math.max(4, radius - inset))),
      Paint()
        ..color = foil.withValues(alpha: night ? .55 : .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8,
    );
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.fill != fill || old.card != card || old.foil != foil || old.engrave != engrave || old.night != night;
}

/// The band of light crossing the foil, at paint time.
class _LightPainter extends CustomPainter {
  _LightPainter(this.t, {required this.light, required this.night, required this.window}) : super(repaint: t);

  final Animation<double> t;
  final Color light;
  final bool night;

  /// The share of the clock in which the light crosses (the rest it's gone).
  final double window;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value / window;
    if (v <= 0 || v >= 1) return;
    final e = Curves.easeInOutCubic.transform(v);
    final w = size.width;
    final band = w * .42;
    final x = -band + (w + band * 2) * e;
    final shine = light.withValues(alpha: night ? .12 : .55);
    final clear = light.withValues(alpha: 0);
    canvas.save();
    // a slanted band, as light falls across a card held in the hand
    canvas.translate(x, 0);
    canvas.transform(Matrix4.skewX(-.45).storage);
    canvas.drawRect(
      Rect.fromLTWH(-band / 2, 0, band, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-band / 2, 0),
          Offset(band / 2, 0),
          [clear, shine, clear],
          const [0, .5, 1],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.light != light || old.night != night || old.window != window || old.t != t;
}

/// Welcome to a plan (PL4): a champagne ring draws itself round the a in its white disc, the member mark at its top,
/// then a light goes slowly round it.
class MemberRing extends StatefulWidget {
  const MemberRing({super.key, required this.child, this.size = 168});

  /// What sits in the middle (the a in its disc).
  final Widget child;
  final double size;

  @override
  State<MemberRing> createState() => _MemberRingState();
}

class _MemberRingState extends State<MemberRing> with TickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final AnimationController _round = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  bool _still = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (_started && still == _still) return;
    _still = still;
    _started = true;
    if (still) {
      _draw.value = 1;
      _round.stop();
    } else {
      _draw.forward(from: 0).whenComplete(() {
        if (mounted && !_still) _round.repeat();
      });
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final s = widget.size;
    return SizedBox.square(
      dimension: s,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _RingPainter(
                  draw: _draw,
                  round: _round,
                  light: Porcelain.of(context).night ? c.ink : c.card,
                  foil: c.plusPrint,
                  deep: c.plusDeep,
                  fill: c.plus,
                  still: _still,
                ),
              ),
            ),
          ),
          SizedBox.square(dimension: s * .64, child: widget.child),
          Positioned(
            top: 0,
            child: FadeTransition(
              opacity: CurvedAnimation(parent: _draw, curve: const Interval(.7, 1)),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                child: MemberMark(size: 26, color: c.plusDeep, print: c.plusPrint),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.draw,
    required this.round,
    required this.light,
    required this.foil,
    required this.deep,
    required this.fill,
    required this.still,
  }) : super(repaint: Listenable.merge([draw, round]));

  final Animation<double> draw;
  final Animation<double> round;
  final Color light;
  final Color foil;
  final Color deep;
  final Color fill;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 16;
    // a soft champagne halo
    canvas.drawCircle(centre, r + 10, Paint()..color = fill.withValues(alpha: .7));
    final d = Curves.easeInOutCubic.transform(draw.value);
    final rect = Rect.fromCircle(center: centre, radius: r);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * d,
      false,
      Paint()
        ..color = foil
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      rect.deflate(9),
      -math.pi / 2,
      math.pi * 2 * d,
      false,
      Paint()
        ..color = deep.withValues(alpha: .35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9,
    );
    if (still || draw.value < 1) return;
    // the light going round: a short bright arc
    final a = -math.pi / 2 + round.value * math.pi * 2;
    canvas.drawArc(
      rect,
      a,
      .55,
      false,
      Paint()
        ..shader = ui.Gradient.sweep(
          centre,
          [foil, light.withValues(alpha: .9), foil],
          const [0, .5, 1],
          TileMode.clamp,
          a,
          a + .55,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.light != light || old.foil != foil || old.deep != deep || old.fill != fill || old.still != still;
}
