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
  _e('P2', 'Who are you?', (c) => const ProWho()),
  _e('P2-doctor', 'Who are you? A doctor', (c) => const ProWho(chosen: Profession.doctor)),
  _e('P2-ayush', 'Who are you? An AYUSH doctor, which system', (c) => const ProWho(chosen: Profession.ayush)),
  _e(
    'P2-ayurveda',
    'Who are you? An Ayurveda doctor',
    (c) => const ProWho(chosen: Profession.ayush, system: AyushSystem.ayurveda),
  ),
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

// ------------------------------------------------------------------------------------------------- P2 who are you

/// The clinicians Pro is for, each with the council that registers them (deep 11, P3's table).
enum Profession {
  doctor('Doctor', 'NMC or your state medical council'),
  dentist('Dentist', 'the Dental Council of India or your state dental council'),
  ayush('AYUSH doctor', ''),
  physio('Physiotherapist', 'NCAHP, or your state council where there is one'),
  psychologist('Psychologist', 'the Rehabilitation Council of India (RCI), for clinical psychologists'),
  optometrist('Optometrist', 'NCAHP, or your state council where there is one');

  const Profession(this.label, this.council);
  final String label;
  final String council;
}

/// An AYUSH doctor's system: each registers with its own national commission.
enum AyushSystem {
  ayurveda('Ayurveda', 'NCISM or your state board'),
  unani('Unani', 'NCISM or your state board'),
  siddha('Siddha', 'NCISM or your state board'),
  sowaRigpa('Sowa-Rigpa', 'NCISM or your state board'),
  homoeopathy('Homoeopathy', 'NCH or your state board');

  const AyushSystem(this.label, this.council);
  final String label;
  final String council;
}

abstract final class WhoWords {
  static const question = 'Who are you?';
  static const line =
      'Pro is for people who see patients. Each registers with its own council, so we ask the right one.';
  static const whichSystem = 'Which system?';
  static String next(String council) => 'Next, your registration with $council.';
  static const pickSystem = 'Next, say which system.';
  static const partners = 'Run a pharmacy, lab or other service?';
  static const go = 'Next';
}

/// P2. Who are you: one of six clinicians, then (for AYUSH) the system; the chosen capsule says which council is next.
class ProWho extends StatefulWidget {
  const ProWho({super.key, this.chosen, this.system});

  final Profession? chosen;
  final AyushSystem? system;

  @override
  State<ProWho> createState() => _ProWhoState();
}

class _ProWhoState extends State<ProWho> {
  late Profession? _chosen = widget.chosen;
  late AyushSystem? _system = widget.system;

  String? get _council => switch (_chosen) {
    null => null,
    Profession.ayush => _system?.council,
    final p => p.council,
  };

  @override
  Widget build(BuildContext context) {
    final motion = porcelainMotion(context);
    final council = _council;
    return FlowStepScaffold(
      question: WhoWords.question,
      line: WhoWords.line,
      onBack: () => back(context),
      step: 0,
      total: 4,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in Profession.values) ...[
            _Choice(
              label: p.label,
              selected: _chosen == p,
              detail: _chosen != p
                  ? null
                  : council == null
                  ? WhoWords.pickSystem
                  : WhoWords.next(council),
              onTap: () => setState(() {
                _chosen = p;
                if (p != Profession.ayush) _system = null;
              }),
            ),
            if (p == Profession.ayush)
              AnimatedSize(
                duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                curve: PorcelainCurves.easeOutSoft,
                alignment: Alignment.topCenter,
                child: _chosen == Profession.ayush
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 0, 4),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in AyushSystem.values)
                              ChoiceCapsule(
                                label: a.label,
                                expand: false,
                                selected: _system == a,
                                onTap: () => setState(() => _system = a),
                              ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            const SizedBox(height: 10),
          ],
        ],
      ),
      action: CapsuleButton(
        label: WhoWords.go,
        expand: true,
        large: true,
        onPressed: council == null ? null : () => to(context, 'P3'),
      ),
      footer: Center(
        child: TextLink(label: WhoWords.partners, onPressed: () => to(context, 'PT1')),
      ),
    );
  }
}

/// A big white capsule that turns indigo when chosen and grows to say what comes next ([detail]).
class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap, this.detail});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pro = p.palette;
    final motion = porcelainMotion(context);
    final quick = motion ? PorcelainTimes.quick : Duration.zero;
    final d = detail;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Pressable(
        onTap: onTap,
        semanticLabel: d == null ? label : '$label. $d',
        child: AnimatedContainer(
          duration: quick,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: PorcelainSize.buttonHLg),
          padding: const EdgeInsets.fromLTRB(22, 15, 18, 15),
          decoration: ShapeDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PorcelainSize.buttonHLg / 2),
              side: BorderSide(color: selected ? pro.deep.withValues(alpha: .22) : c.hairline),
            ),
            color: selected ? pro.fill : c.card,
            shadows: selected ? const [] : p.shadows.floatChrome,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: PorcelainText.row.copyWith(color: selected ? pro.deep : c.ink, fontSize: 17),
                    ),
                  ),
                  AnimatedScale(
                    duration: motion ? const Duration(milliseconds: 320) : Duration.zero,
                    curve: selected ? Curves.easeOutBack : Curves.easeIn,
                    scale: selected ? 1 : 0,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: RisoIcon(RisoGlyph.check, size: 20, color: pro.deep, printed: false),
                    ),
                  ),
                ],
              ),
              AnimatedSize(
                duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                curve: PorcelainCurves.easeOutSoft,
                alignment: Alignment.topLeft,
                child: d == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: AnimatedSwitcher(
                          duration: quick,
                          layoutBuilder: (current, previous) =>
                              Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                          child: Text(
                            d,
                            key: ValueKey(d),
                            style: PorcelainText.body.copyWith(color: pro.deep),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
