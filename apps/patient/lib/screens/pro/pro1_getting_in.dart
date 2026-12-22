// Pro, getting in (plan "Pro · Getting in"; deep 11, P1–S3; look 6e). Built one screen at a time.
//
// P1, the switch into Pro: a doctor who is also a patient switches from You. A full moment: the a breathes in its white
// disc while the patient bar slides away, a thin indigo ring draws once around the disc, and Pro's bar rises in its
// place (Today, Patients, the orb, Inbox, Studio). Then one promise, said plainly: her own health never shows in Pro,
// and her patients never show in her own app. Switching back is the same moment in reverse, one tap away.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../shared/widgets/living_a.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Getting in';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proGettingInScreens = [
  _e('P1', 'The switch into Pro', (c) => const ProSwitch()),
  _e('P1-back', 'The switch back to your own health', (c) => const ProSwitch(toPro: false)),
];

// ------------------------------------------------------------------------------------------------------- P1 words

abstract final class SwitchWords {
  static const toPro = 'Switching to Pro';
  static const inPro = 'You’re in Pro';
  static const inProLine = 'Your patients, your day, your pad.';
  static const toYou = 'Back to your own health';
  static final inYou = 'You’re back, ${ProSample.first}';
  static const inYouLine = 'Your day, your medicines, your people.';
  static const apartTitle = 'Two sides, kept apart';
  static const apart = 'Your own health never shows in Pro. Your patients never show in your own app.';
  static const openToday = 'Open today';
  static const openYourToday = 'Open Today';
  static const asPatient = 'Use ApneDoctors as a patient';
  static const backToPro = 'Back to Pro';
}

// ------------------------------------------------------------------------------------------------- P1 the switch

/// P1. The switch: [toPro] into Pro from the patient app, or back to her own health.
class ProSwitch extends StatefulWidget {
  const ProSwitch({super.key, this.toPro = true});

  final bool toPro;

  /// The whole moment: the bar out, the ring, the other bar in, the words.
  static const length = Duration(milliseconds: 2600);

  @override
  State<ProSwitch> createState() => _ProSwitchState();
}

class _ProSwitchState extends State<ProSwitch> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: ProSwitch.length);
  bool _started = false;

  // The moment's parts, as shares of its length.
  static const _out = Interval(.08, .34, curve: Curves.easeIn);
  static const _ring = Interval(.2, .62, curve: PorcelainCurves.easeOutSoft);
  static const _words = Interval(.84, 1, curve: PorcelainCurves.easeOutSoft);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (porcelainMotion(context)) {
      _t.forward();
    } else {
      _t.value = 1;
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final toPro = widget.toPro;
    final motion = porcelainMotion(context);
    final bottomPad = 28 + mq.padding.bottom * .5;

    // The bar that arrives is the real one: it glides up on its own once the ring has drawn.
    final arriving = Porcelain(
      data: p.withRole(toPro ? PorcelainRole.pro : PorcelainRole.patient),
      child: PorcelainBar(
        tabs: toPro ? proTabs : patientTabs,
        current: 0,
        enterDelay: Duration(milliseconds: (ProSwitch.length.inMilliseconds * .56).round()),
        onTab: (i) => to(context, toPro ? proTabIds[i] : const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, toPro ? 'PAI1' : 'AI2'),
        orbLabel: toPro ? 'Assistant' : 'Ask',
      ),
    );

    // The bar that leaves: the other side's, sliding down and away.
    final leaving = motion
        ? Positioned(
            left: 18,
            right: 18,
            bottom: bottomPad,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _t,
                builder: (context, child) {
                  final v = _out.transform(_t.value);
                  return Opacity(
                    opacity: 1 - v,
                    child: Transform.translate(offset: Offset(0, 110 * v), child: child),
                  );
                },
                child: MediaQuery(
                  data: mq.copyWith(disableAnimations: true),
                  child: Porcelain(
                    data: p.withRole(toPro ? PorcelainRole.patient : PorcelainRole.pro),
                    child: ExcludeSemantics(
                      child: PorcelainBar(
                        tabs: toPro ? patientTabs : proTabs,
                        current: 0,
                        enterDelay: Duration.zero,
                        onTab: (_) {},
                        onAsk: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          )
        : null;

    return PorcelainPage(
      bar: arriving,
      body: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, mq.padding.top + 72, PorcelainSpace.s5, 160),
              child: Column(
                children: [
                  _SwitchDisc(t: _t, ring: _ring, toPro: toPro, colour: c.proDeep),
                  const SizedBox(height: 30),
                  AnimatedBuilder(
                    animation: _t,
                    builder: (context, _) {
                      final done = _t.value >= _words.begin;
                      final title = toPro
                          ? (done ? SwitchWords.inPro : SwitchWords.toPro)
                          : (done ? SwitchWords.inYou : SwitchWords.toYou);
                      return Semantics(
                        header: true,
                        liveRegion: true,
                        child: AnimatedSwitcher(
                          duration: motion ? PorcelainTimes.quick : Duration.zero,
                          child: Text(
                            title,
                            key: ValueKey(title),
                            textAlign: TextAlign.center,
                            style: PorcelainText.greeting.copyWith(color: c.ink),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  _After(
                    t: _t,
                    interval: _words,
                    child: Column(
                      children: [
                        Text(
                          toPro ? SwitchWords.inProLine : SwitchWords.inYouLine,
                          textAlign: TextAlign.center,
                          style: PorcelainText.body.copyWith(color: c.muted),
                        ),
                        const SizedBox(height: 26),
                        const _Apart(),
                        const SizedBox(height: 24),
                        CapsuleButton(
                          label: toPro ? SwitchWords.openToday : SwitchWords.openYourToday,
                          expand: true,
                          onPressed: () => to(context, toPro ? 'P5' : 'TODAY'),
                        ),
                        const SizedBox(height: 14),
                        TextLink(
                          label: toPro ? SwitchWords.asPatient : SwitchWords.backToPro,
                          onPressed: () => to(context, toPro ? 'P1-back' : 'P1'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          ?leaving,
        ],
      ),
    );
  }
}

/// The a breathing in its white disc, and the thin indigo ring drawn once around it (into Pro) or taken away (back).
class _SwitchDisc extends StatelessWidget {
  const _SwitchDisc({required this.t, required this.ring, required this.toPro, required this.colour});

  final Animation<double> t;
  final Interval ring;
  final bool toPro;
  final Color colour;

  static const disc = 132.0;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SizedBox.square(
      dimension: disc + 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          RepaintBoundary(
            child: CustomPaint(size: const Size.square(disc + 36), painter: _RingPainter(t, ring, toPro, colour)),
          ),
          ACircle(
            size: disc,
            child: LivingA(size: disc * .5, eyes: c.brandEyes),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.ring, this.toPro, this.colour) : super(repaint: t);

  final Animation<double> t;
  final Interval ring;
  final bool toPro;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final drawn = ring.transform(t.value);
    final share = toPro ? drawn : 1 - drawn;
    if (share <= 0) return;
    final r = size.width / 2 - 4;
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: size.center(Offset.zero), radius: r),
      -math.pi / 2,
      2 * math.pi * share,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.toPro != toPro || old.colour != colour;
}

/// Fades its child in over [interval] of the moment, and keeps it out of the way (and of taps) until then.
class _After extends StatelessWidget {
  const _After({required this.t, required this.interval, required this.child});

  final Animation<double> t;
  final Interval interval;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: t,
    builder: (context, child) {
      final v = interval.transform(t.value);
      return IgnorePointer(
        ignoring: v < 1,
        child: Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
        ),
      );
    },
    child: child,
  );
}

/// The one promise: the two sides never mix.
class _Apart extends StatelessWidget {
  const _Apart();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ProIconCircle(RisoGlyph.lock),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(SwitchWords.apartTitle, style: PorcelainText.row.copyWith(color: c.ink)),
                const SizedBox(height: 4),
                Text(SwitchWords.apart, style: PorcelainText.body.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
