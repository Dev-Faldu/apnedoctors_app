// The okay slip, shared by both ends of a parent's yes: the teen fills it in and sends it (G11), the parent opens the
// same slip from the text and stamps it (PP). One object travels between two phones, so it is drawn once, here.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../kit.dart';

/// The sample teen and the parent's number (sample world).
const slipWho = 'Rohan';
const slipAge = 16;
const slipNumber = '98240 11223';

/// What a parent's okay opens: the same three lines on both phones.
const slipOpens = ['Chat with verified doctors', 'Get medicines a doctor writes', 'Post in Discover'];

/// The small caps above a line of the slip ("TO A PARENT", "I AM HIS").
TextStyle slipLabel(PorcelainColors c) =>
    PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700, letterSpacing: 1.8);

/// What is written on the slip's line: big, in tabular digits.
TextStyle slipBig(PorcelainColors c) => PorcelainText.headline.copyWith(
  color: c.ink,
  fontWeight: FontWeight.w700,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The slip: what a yes opens above a tear line, [stub] below it. It arrives rising and turning straight. With [opens]
/// false the list folds away (while a parent signs, so the code stays in view).
class OkaySlip extends StatefulWidget {
  const OkaySlip({
    super.key,
    required this.stub,
    required this.label,
    this.opens = true,
    this.okayed = false,
    this.who = '$slipWho, $slipAge',
  });

  final Widget stub;

  /// Whose slip it is, as written at its top ("Rohan, 16").
  final String who;
  final String label;
  final bool opens;

  /// Stamped: the print across its top turns mint as the stamp comes down.
  final bool okayed;

  @override
  State<OkaySlip> createState() => _OkaySlipState();
}

class _OkaySlipState extends State<OkaySlip> with SingleTickerProviderStateMixin {
  late final _arrive = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  final _topKey = GlobalKey();
  bool? _moving;

  static const _tear = 18.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moving = porcelainMotion(context);
    if (moving == _moving) return;
    _moving = moving;
    moving ? _arrive.forward(from: 0) : _arrive.value = 1;
  }

  @override
  void dispose() {
    _arrive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return AnimatedBuilder(
      animation: _arrive,
      builder: (context, child) {
        final e = Curves.easeOutCubic.transform(_arrive.value);
        return Opacity(
          opacity: Curves.easeOut.transform(math.min(1, _arrive.value * 2)),
          child: Transform.translate(
            offset: Offset(0, 28 * (1 - e)),
            child: Transform.rotate(angle: -.05 * (1 - e), child: child),
          ),
        );
      },
      child: Semantics(
        container: true,
        label: widget.label,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: widget.okayed ? c.mintPrint : c.lilacPrint),
          duration: porcelainMotion(context) ? const Duration(milliseconds: 900) : const Duration(microseconds: 1),
          curve: Curves.easeInOut,
          builder: (context, waves, child) => CustomPaint(
            painter: _SlipPainter(
              topKey: _topKey,
              tear: _tear,
              colour: c.card,
              hairline: c.hairline,
              dash: c.hairlineStrong,
              shadows: p.shadows.floatHero,
              waves: waves ?? c.lilacPrint,
            ),
            child: child,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SlipTop(key: _topKey, opens: widget.opens, who: widget.who),
              const SizedBox(height: _tear),
              widget.stub,
            ],
          ),
        ),
      ),
    );
  }
}

/// The card behind the slip: rounded, a notch cut at each end of the tear line, the tear line dashed between them, and
/// a fine wavy print across its top like a ticket's.
class _SlipPainter extends CustomPainter {
  _SlipPainter({
    required this.topKey,
    required this.tear,
    required this.colour,
    required this.hairline,
    required this.dash,
    required this.shadows,
    required this.waves,
  });

  final GlobalKey topKey;
  final Color waves;
  final double tear;
  final Color colour;
  final Color hairline;
  final Color dash;
  final List<BoxShadow> shadows;

  static const _notch = 11.0;

  @override
  void paint(Canvas canvas, Size size) {
    final topBox = topKey.currentContext?.findRenderObject() as RenderBox?;
    final y = (topBox?.hasSize ?? false) ? topBox!.size.height + tear / 2 : size.height * .6;
    final card = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(PorcelainRadius.card)));
    final notches = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: _notch))
      ..addOval(Rect.fromCircle(center: Offset(size.width, y), radius: _notch));
    final shape = Path.combine(PathOperation.difference, card, notches);
    for (final s in shadows) {
      canvas.drawPath(
        shape.shift(s.offset),
        Paint()
          ..color = s.color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma),
      );
    }
    canvas.drawPath(shape, Paint()..color = colour);
    canvas
      ..save()
      ..clipPath(shape);
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var k = 0; k < 9; k++) {
      final path = Path();
      for (var x = 0.0; x <= size.width; x += 4) {
        final yy = 8 + k * 4.5 + math.sin(x / 26 + k * .55) * 5 + math.sin(x / 61 - k * .3) * 3;
        x == 0 ? path.moveTo(x, yy) : path.lineTo(x, yy);
      }
      canvas.drawPath(path, wave..color = waves.withValues(alpha: .42 * (1 - k / 9)));
    }
    canvas
      ..restore()
      ..drawPath(
        shape,
        Paint()
          ..color = hairline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    final pen = Paint()
      ..color = dash
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var x = _notch + 8; x < size.width - _notch - 8; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width - _notch - 8), y), pen);
    }
  }

  @override
  bool shouldRepaint(_SlipPainter old) => true;
}

class _SlipTop extends StatelessWidget {
  const _SlipTop({super.key, required this.opens, required this.who});

  final bool opens;
  final String who;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('OKAY SLIP', style: slipLabel(c))),
              const AMark(size: 30),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            who,
            style: PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w800),
          ),
          AnimatedSize(
            duration: porcelainMotion(context) ? const Duration(milliseconds: 420) : const Duration(microseconds: 1),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: !opens
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('would like to', style: PorcelainText.sub.copyWith(color: c.muted)),
                      const SizedBox(height: 12),
                      for (final o in slipOpens)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: RisoIcon(RisoGlyph.check, size: 18, color: c.ink, printed: false),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(o, style: PorcelainText.body.copyWith(color: c.ink)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The circle on the stub where a parent's okay lands.
enum StampLook {
  /// Nobody has stamped it yet: a dashed circle turning slowly.
  empty,

  /// Almost there (sent, or a parent signing): the circle in lilac with a soft pulse.
  waiting,

  /// Okayed: a mint stamp comes down with a thump.
  landed,

  /// Not this time: the circle stops, left unstamped.
  declined,
}

/// Where the okay lands, on the stub of the slip.
class StampSpot extends StatefulWidget {
  const StampSpot({super.key, required this.look, this.words = 'their\nokay'});

  final StampLook look;

  /// What the empty circle says.
  final String words;

  static const size = 70.0;

  @override
  State<StampSpot> createState() => _StampSpotState();
}

class _StampSpotState extends State<StampSpot> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StampSpot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final turning = porcelainMotion(context) && (widget.look == StampLook.empty || widget.look == StampLook.waiting);
    if (turning && !_turn.isAnimating) _turn.repeat();
    if (!turning) _turn.stop();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final look = widget.look;
    if (look == StampLook.landed) return const _Landed();
    final waiting = look == StampLook.waiting;
    final declined = look == StampLook.declined;
    return SizedBox.square(
      dimension: StampSpot.size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _turn,
          builder: (context, _) => CustomPaint(
            painter: _DashedRing(
              turn: _turn.value,
              colour: waiting ? c.lilacDeep : c.hairlineStrong,
              glow: waiting ? c.lilac : null,
            ),
            child: Center(
              child: Text(
                widget.words,
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: PorcelainText.caption.copyWith(
                  color: waiting
                      ? c.lilacDeep
                      : declined
                      ? c.muted.withValues(alpha: .55)
                      : c.muted,
                  height: 1.15,
                  fontSize: widget.words.split('\n').length > 2 ? 11 : 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  _DashedRing({required this.turn, required this.colour, this.glow});

  final double turn;
  final Color colour;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final g = glow;
    if (g != null) {
      final ph = (turn * 6) % 1;
      canvas.drawCircle(o, r * (.7 + .3 * ph), Paint()..color = g.withValues(alpha: .9 * (1 - ph)));
    }
    final pen = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    const dashes = 22;
    for (var i = 0; i < dashes; i++) {
      final a = turn * 2 * math.pi + i / dashes * 2 * math.pi;
      canvas.drawArc(Rect.fromCircle(center: o, radius: r), a, 2 * math.pi / dashes * .5, false, pen);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.turn != turn || old.colour != colour || old.glow != glow;
}

/// The okay, stamped: it comes down from above, turned a little, and settles with a soft ring going out.
class _Landed extends StatefulWidget {
  const _Landed();

  @override
  State<_Landed> createState() => _LandedState();
}

class _LandedState extends State<_Landed> with SingleTickerProviderStateMixin {
  late final _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  bool? _moving;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moving = porcelainMotion(context);
    if (moving == _moving) return;
    _moving = moving;
    if (moving) {
      _drop.forward(from: 0).then((_) => HapticFeedback.mediumImpact());
    } else {
      _drop.value = 1;
    }
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      label: 'Okayed',
      child: SizedBox.square(
        dimension: StampSpot.size,
        child: AnimatedBuilder(
          animation: _drop,
          builder: (context, _) {
            final t = _drop.value;
            final down = Curves.easeInCubic.transform((t / .4).clamp(0.0, 1.0));
            final ring = ((t - .4) / .6).clamp(0.0, 1.0);
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (ring > 0 && ring < 1)
                  Container(
                    width: StampSpot.size * (1 + .7 * Curves.easeOut.transform(ring)),
                    height: StampSpot.size * (1 + .7 * Curves.easeOut.transform(ring)),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: c.mintPrint.withValues(alpha: 1 - ring), width: 2),
                    ),
                  ),
                Opacity(
                  opacity: down,
                  child: Transform.rotate(
                    angle: -.2,
                    child: Transform.scale(
                      scale: 1.9 - .9 * down,
                      child: _StampFace(c: c),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StampFace extends StatelessWidget {
  const _StampFace({required this.c});

  final PorcelainColors c;

  @override
  Widget build(BuildContext context) => Container(
    width: StampSpot.size,
    height: StampSpot.size,
    decoration: BoxDecoration(
      color: c.mint,
      shape: BoxShape.circle,
      border: Border.all(color: c.mintDeep, width: 2),
    ),
    padding: const EdgeInsets.all(4),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.mintDeep.withValues(alpha: .5), width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RisoIcon(RisoGlyph.check, size: 22, color: c.mintDeep, printed: false),
          Text(
            'OKAY',
            textScaler: TextScaler.noScaling,
            style: PorcelainText.caption.copyWith(color: c.mintDeep, fontWeight: FontWeight.w800, letterSpacing: 1.6),
          ),
        ],
      ),
    ),
  );
}

/// What a parent never sees, said plainly where nobody can miss it ("Never shown to them", "Stays his").
class StaysTheirs extends StatelessWidget {
  const StaysTheirs({super.key, required this.title, required this.line});

  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: c.mint, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: RisoIcon(RisoGlyph.lock, size: 20, color: c.mintDeep, printed: false),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PorcelainText.row.copyWith(color: c.mintDeep)),
                const SizedBox(height: 2),
                Text(line, style: PorcelainText.sub.copyWith(color: c.mintDeep)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
