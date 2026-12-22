// Sign in, when the number has no account yet (G6-none; plan/deep/01-getting-in.md G6, Porcelain 6a). Sign in never
// says whether a number has an account before the code: someone typing another person's number learns nothing. Once
// the code proves the number is yours, and only then, the page says so, kindly: your pass is already started. The
// number is written on it and stamped Checked, the name and born lines wait dashed with a caret blinking, and the a
// peeks over the top edge at the empty name. Set one up carries straight on into setup at your name (the number and the
// code are done); Use another number goes back. Nothing about anyone is shown: only the number you just proved.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../features/get_started/code_verifier.dart';
import '../../shared/indian_phone.dart';
import '../../shared/widgets/living_a.dart';
import '../kit.dart';

abstract final class NoAccountWords {
  static const title = 'No account on this number yet';
  static const line = 'It’s your number, so you’re one step in. Setting up takes about two minutes.';
  static const later = 'Not now? We forget this number after a day.';
  static const setUp = 'Set one up';
  static const another = 'Use another number';
  static const mobile = 'MOBILE';
  static const name = 'NAME';
  static const born = 'BORN';
  static const checked = 'Checked';
}

/// The atlas's codes: any six digits sign in, so the path can be walked without the network. Never in the app.
class SampleCodes implements CodeVerifier {
  const SampleCodes();

  @override
  Future<VerifyResult> verify(PhoneOk phone, String code) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return const Verified();
  }
}

class NoAccountYet extends StatefulWidget {
  const NoAccountYet({super.key, required this.phone, this.onSetUp, this.onAnother});

  /// The number the code just proved.
  final PhoneOk phone;

  final VoidCallback? onSetUp;
  final VoidCallback? onAnother;

  @override
  State<NoAccountYet> createState() => _NoAccountYetState();
}

class _NoAccountYetState extends State<NoAccountYet> with TickerProviderStateMixin {
  /// The pass filling in: the number writes itself, Checked comes down, the a peeks over the edge.
  late final _write = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  /// The caret on the empty name line.
  late final _caret = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  Timer? _start;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (_write.value == 0 && !_write.isAnimating && _start == null) {
        _start = Timer(const Duration(milliseconds: 350), () {
          if (mounted) _write.forward();
        });
      }
      if (!_caret.isAnimating) _caret.repeat();
    } else {
      _start?.cancel();
      _write.value = 1;
      _caret
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _start?.cancel();
    _write.dispose();
    _caret.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final top = math.max(mq.padding.top, 16.0) + 4;

    final words = Column(
      children: [
        Entrance(
          index: 1,
          child: Semantics(
            header: true,
            child: Text(
              NoAccountWords.title,
              textAlign: TextAlign.center,
              style: PorcelainText.greeting.copyWith(color: c.ink),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Entrance(
          index: 2,
          child: Text(
            NoAccountWords.line,
            textAlign: TextAlign.center,
            style: PorcelainText.body.copyWith(color: c.muted),
          ),
        ),
      ],
    );

    final actions = Entrance(
      index: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          dock2(NoAccountWords.setUp, widget.onSetUp, NoAccountWords.another, widget.onAnother),
          const SizedBox(height: 12),
          Text(
            NoAccountWords.later,
            textAlign: TextAlign.center,
            style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );

    final pass = Entrance(
      index: 0,
      child: _Pass(phone: widget.phone, write: _write, caret: _caret),
    );

    final back = Positioned(
      top: top,
      left: PorcelainSpace.s5,
      child: BackCircle(onPressed: widget.onAnother),
    );

    if (big) {
      return PorcelainPage(
        body: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, top + 64, PorcelainSpace.s5, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [pass, const SizedBox(height: 28), words, const SizedBox(height: 28), actions],
                ),
              ),
            ),
            back,
          ],
        ),
      );
    }

    return PorcelainPage(
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final pad = EdgeInsets.fromLTRB(PorcelainSpace.s5, top + 56, PorcelainSpace.s5, 12);
                      return SingleChildScrollView(
                        padding: pad,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: math.max(0.0, box.maxHeight - pad.vertical)),
                          child: Center(child: Column(children: [pass, const SizedBox(height: 30), words])),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    PorcelainSpace.s5,
                    8,
                    PorcelainSpace.s5,
                    math.max(mq.padding.bottom, 12),
                  ),
                  child: actions,
                ),
              ],
            ),
          ),
          back,
        ],
      ),
    );
  }
}

/// Your pass, already started: the number written and Checked; the name and born lines waiting, dashed; the a
/// peeking over the top edge at the empty name.
class _Pass extends StatelessWidget {
  const _Pass({required this.phone, required this.write, required this.caret});

  final PhoneOk phone;
  final Animation<double> write;
  final Animation<double> caret;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final number = '+91 ${phone.display}';
    return Semantics(
      label: 'Your number, +91 ${phone.display}, checked. Name and born still to fill in.',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: write,
          builder: (context, _) {
            final t = write.value;
            // 0–.45 the number writes itself; .45–.62 Checked comes down; .62–1 the a peeks over the edge.
            final shown = (number.length * (t / .45)).clamp(0, number.length).floor();
            final stamp = ((t - .45) / .17).clamp(0.0, 1.0);
            final peek = Curves.easeOutBack.transform(((t - .62) / .38).clamp(0.0, 1.0));
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                // The a, behind the pass's top edge, rising to look over it.
                Positioned(
                  top: 8 - 50 * peek,
                  right: 40,
                  child: Opacity(
                    opacity: peek.clamp(0.0, 1.0),
                    child: LivingA(mood: AMood.listening, size: 52, lookAt: .15, eyes: c.brandEyes),
                  ),
                ),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 360),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                  decoration: ShapeDecoration(
                    color: c.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(PorcelainRadius.hero),
                      side: BorderSide(color: c.hairline),
                    ),
                    shadows: p.shadows.floatHero,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _Dashed(size: const Size(52, 52), circle: true, colour: c.hairlineStrong),
                          const Spacer(),
                          Transform.scale(
                            scale: 1 + .5 * (1 - Curves.easeOutCubic.transform(stamp)),
                            child: Opacity(opacity: stamp, child: const _Checked()),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _Label(NoAccountWords.mobile),
                      const SizedBox(height: 4),
                      // Large text: the number shrinks to fit its line rather than lose a digit.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          number.substring(0, shown),
                          maxLines: 1,
                          style: PorcelainText.title.copyWith(
                            color: c.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _Label(NoAccountWords.name),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Opacity(
                            opacity: t >= 1 ? 1 : 0,
                            child: BlinkCaret(
                              clock: caret,
                              on: .55,
                              child: Container(width: 2, height: 22, color: c.ink),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _Dashed(size: const Size(double.infinity, 2), colour: c.hairlineStrong),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _Label(NoAccountWords.born),
                      const SizedBox(height: 8),
                      FractionallySizedBox(
                        widthFactor: .5,
                        child: _Dashed(size: const Size(double.infinity, 2), colour: c.hairlineStrong),
                      ),
                    ],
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

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: PorcelainText.caption.copyWith(color: Porcelain.of(context).colors.muted, letterSpacing: 1.2));
}

/// The mint stamp: a tick and Checked.
class _Checked extends StatelessWidget {
  const _Checked();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.mint),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RisoIcon(RisoGlyph.check, size: 18, color: c.mintDeep),
          const SizedBox(width: 4),
          Text(
            NoAccountWords.checked,
            style: PorcelainText.label.copyWith(color: c.mintDeep, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// A dashed line, or a dashed circle where your initial will be.
class _Dashed extends StatelessWidget {
  const _Dashed({required this.size, required this.colour, this.circle = false});

  final Size size;
  final Color colour;
  final bool circle;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size.width,
    height: size.height,
    child: CustomPaint(painter: _DashPainter(colour, circle)),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.colour, this.circle);

  final Color colour;
  final bool circle;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = colour
      ..strokeWidth = circle ? 1.6 : 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (circle) {
      const n = 22;
      final ring = (Offset.zero & size).deflate(1);
      for (var i = 0; i < n; i++) {
        canvas.drawArc(ring, i * 2 * math.pi / n, math.pi / n * .9, false, pen);
      }
      return;
    }
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + 5, size.width), size.height / 2), pen);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.colour != colour || old.circle != circle;
}
