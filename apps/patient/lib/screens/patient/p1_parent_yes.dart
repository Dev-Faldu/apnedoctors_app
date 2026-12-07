// G11. A parent says yes: the teen's side (plan/deep/01-getting-in.md, G11; look 6a). Every Indian teen knows the
// permission slip. Here it is: one okay slip with what a yes opens, a "To" line for a parent's number, and a dashed
// circle waiting for their stamp. Under it, plainly, what a parent never sees. Sent, the same slip waits with a live
// dot; okayed, the stamp lands. The message goes from the teen's own phone (WhatsApp or a text), never from us.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../kit.dart';

enum OkayStage { ask, sent, okayed }

const _who = 'Rohan';
const _age = 16;
const _number = '98240 11223';

const _opens = ['Chat with verified doctors', 'Get medicines a doctor writes', 'Post in Discover'];

class ParentYes extends StatefulWidget {
  const ParentYes({super.key, this.stage = OkayStage.ask});

  final OkayStage stage;

  @override
  State<ParentYes> createState() => _ParentYesState();
}

class _ParentYesState extends State<ParentYes> {
  late var _stage = widget.stage;

  void _send() {
    HapticFeedback.lightImpact();
    setState(() => _stage = OkayStage.sent);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final (question, line) = switch (_stage) {
      OkayStage.ask => ('Get a parent’s okay', 'You’re $_age. Indian law asks a parent to okay accounts under 18.'),
      OkayStage.sent => (
        'Waiting for their okay',
        'You’ll see it here the moment they answer. The ask stays open 7 days.',
      ),
      OkayStage.okayed => ('Mumma said okay', 'Doctors, medicines and posts are open for you now.'),
    };
    return FlowStepScaffold(
      onBack: () => back(context),
      step: 5,
      total: 5,
      page: _stage,
      question: question,
      line: line,
      action: switch (_stage) {
        OkayStage.ask => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CapsuleButton(label: 'Send on WhatsApp', onPressed: _send, large: true, expand: true),
            TextLink(label: 'Send as a text instead', onPressed: _send),
          ],
        ),
        OkayStage.sent => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CapsuleButton(label: 'Send again in 1:48', onPressed: null, large: true, expand: true),
            TextLink(label: 'See what they’ll see', onPressed: () => to(context, 'PP')),
          ],
        ),
        OkayStage.okayed => dock('Continue', () => to(context, 'G10')),
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Slip(stage: _stage),
          const SizedBox(height: 16),
          if (_stage != OkayStage.okayed) ...[
            const _NeverShown(),
            const SizedBox(height: 12),
            Text(
              _stage == OkayStage.ask
                  ? 'They’ll see that you’re okayed, and only what you choose to share with fam.'
                  : 'While you wait, Discover and SOS already work.',
              style: PorcelainText.sub.copyWith(color: c.muted),
            ),
          ] else
            Text(
              'Your private space, anonymous questions and what you say to a doctor stay yours. It ends on your 18th '
              'birthday.',
              style: PorcelainText.sub.copyWith(color: c.muted),
            ),
        ],
      ),
    );
  }
}

/// The okay slip: a card with a tear line, what a yes opens above it, the parent's number and their stamp below.
class _Slip extends StatefulWidget {
  const _Slip({required this.stage});

  final OkayStage stage;

  @override
  State<_Slip> createState() => _SlipState();
}

class _SlipState extends State<_Slip> with TickerProviderStateMixin {
  late final _arrive = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final _turn = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  final _topKey = GlobalKey();
  bool? _moving;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moving = porcelainMotion(context);
    if (moving == _moving) return;
    _moving = moving;
    if (moving) {
      _arrive.forward(from: 0);
      _turn.repeat();
    } else {
      _arrive.value = 1;
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _arrive.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final tear = 18.0;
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
        label: 'Okay slip for $_who, $_age',
        child: CustomPaint(
          painter: _SlipPainter(
            topKey: _topKey,
            tear: tear,
            colour: c.card,
            hairline: c.hairline,
            dash: c.hairlineStrong,
            shadows: p.shadows.floatHero,
            waves: c.lilacPrint,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SlipTop(key: _topKey),
              SizedBox(height: tear),
              _SlipStub(stage: widget.stage, turn: _turn),
            ],
          ),
        ),
      ),
    );
  }
}

/// The card behind the slip: rounded, a notch cut at each end of the tear line, the tear line dashed between them.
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
    // a fine wavy pattern across the top, like the print on a ticket
    canvas
      ..save()
      ..clipPath(shape);
    final wave = Paint()
      ..color = waves.withValues(alpha: .5)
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
  const _SlipTop({super.key});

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
              Expanded(
                child: Text(
                  'OKAY SLIP',
                  style: PorcelainText.caption.copyWith(
                    color: c.muted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                  ),
                ),
              ),
              const AMark(size: 30),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$_who, $_age',
            style: PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w800),
          ),
          Text('would like to', style: PorcelainText.sub.copyWith(color: c.muted)),
          const SizedBox(height: 12),
          for (final o in _opens)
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
    );
  }
}

/// Below the tear: who it goes to, and the circle where their okay lands.
class _SlipStub extends StatelessWidget {
  const _SlipStub({required this.stage, required this.turn});

  final OkayStage stage;
  final Animation<double> turn;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final label = PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700, letterSpacing: 1.8);
    final big = PorcelainText.headline.copyWith(
      color: c.ink,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 18, 16),
      child: Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: porcelainMotion(context) ? PorcelainTimes.quick : Duration.zero,
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
              child: switch (stage) {
                OkayStage.ask => Column(
                  key: const ValueKey('ask'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TO A PARENT', style: label),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('+91 ', style: big.copyWith(color: c.muted)),
                        Flexible(child: _NumberLine(style: big)),
                      ],
                    ),
                  ],
                ),
                OkayStage.sent => Column(
                  key: const ValueKey('sent'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const LiveDot(),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text('SENT AT 10:12', style: label.copyWith(color: c.ink)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('+91 $_number', style: big),
                    Text('on WhatsApp', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
                OkayStage.okayed => Column(
                  key: const ValueKey('okayed'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('OKAYED AT 10:31', style: label.copyWith(color: c.mintDeep)),
                    const SizedBox(height: 6),
                    Text('Mumma', style: big),
                    Text('your mother, checked with a code', style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              },
            ),
          ),
          const SizedBox(width: 12),
          _Stamp(stage: stage, turn: turn),
        ],
      ),
    );
  }
}

/// The number written on the slip's line, as the teen types it.
class _NumberLine extends StatefulWidget {
  const _NumberLine({required this.style});

  final TextStyle style;

  @override
  State<_NumberLine> createState() => _NumberLineState();
}

class _NumberLineState extends State<_NumberLine> {
  final _text = TextEditingController(text: _number);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairlineStrong, width: 1.5)),
      ),
      child: EditableText(
        controller: _text,
        focusNode: FocusNode(),
        style: widget.style,
        cursorColor: c.ink,
        backgroundCursorColor: c.muted,
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')), LengthLimitingTextInputFormatter(11)],
        maxLines: 1,
      ),
    );
  }
}

/// Where their okay lands: a dashed circle turning slowly while it waits; okayed, a mint stamp comes down with a thump.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.stage, required this.turn});

  final OkayStage stage;
  final Animation<double> turn;

  static const size = 70.0;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (stage == OkayStage.okayed) return const _Landed();
    final waiting = stage == OkayStage.sent;
    return SizedBox.square(
      dimension: size,
      child: AnimatedBuilder(
        animation: turn,
        builder: (context, _) => CustomPaint(
          painter: _DashedRing(
            turn: turn.value,
            colour: waiting ? c.lilacDeep : c.hairlineStrong,
            glow: waiting ? c.lilac : null,
          ),
          child: Center(
            child: Text(
              waiting ? 'their\nokay\nlands here' : 'their\nokay',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: PorcelainText.caption.copyWith(
                color: waiting ? c.lilacDeep : c.muted,
                height: 1.15,
                fontSize: waiting ? 11 : 13,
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
        dimension: _Stamp.size,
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
                    width: _Stamp.size * (1 + .7 * Curves.easeOut.transform(ring)),
                    height: _Stamp.size * (1 + .7 * Curves.easeOut.transform(ring)),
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
    width: _Stamp.size,
    height: _Stamp.size,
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

/// What a parent never sees, said plainly where the teen can't miss it.
class _NeverShown extends StatelessWidget {
  const _NeverShown();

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
                Text('Never shown to them', style: PorcelainText.row.copyWith(color: c.mintDeep)),
                const SizedBox(height: 2),
                Text(
                  'Your private space, anonymous questions, what you tell a doctor.',
                  style: PorcelainText.sub.copyWith(color: c.mintDeep),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
