// Pro, getting in (plan "Pro · Getting in"; deep 11, P1–S3; look 6e). Built one screen at a time.
//
// P1, the switch into Pro: a doctor who is also a patient switches from You. A full moment: the a breathes in its white
// disc while the patient bar slides away, a thin indigo ring draws once around the disc, and Pro's bar rises in its
// place (Today, Patients, the orb, Inbox, Studio). Then one promise, said plainly: her own health never shows in Pro,
// and her patients never show in her own app. Switching back is the same moment in reverse, one tap away.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../features/launch/launch_state.dart' show ProStatus;
import '../../features/pro/pro.dart'
    show
        ProApplication,
        ProCopy,
        ProDoc,
        ProKind,
        ProSaveRefused,
        ProSaved,
        ProSubmitRefused,
        ProSubmitted,
        proFields,
        proTitleKey;
import '../../shared/widgets/living_a.dart';
import '../atlas.dart';
import '../kit.dart';
import '../partners/partner_kit.dart' show partnerHome;
import 'pro15_tools.dart';
import 'pro_kit.dart';

part 'pro1_getting_in_live.dart';

const _part = 'Getting in';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

/// The live screen in the real app (a LiveWorld carrying Pro), else the drawn one with the sample doctor.
Widget _live(BuildContext c, Widget live, Widget drawn) => LiveWorld.maybeOf(c)?.pro != null ? live : drawn;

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
  _e('P3', 'Your registration', (c) => _live(c, const LiveProRegistration(), const ProRegistration())),
  _e('P3-typed', 'Your registration: typed in', (c) => const ProRegistration(stage: Reg.typed)),
  _e(
    'P3-wrong',
    'Your registration: a character the register never uses',
    (c) => const ProRegistration(stage: Reg.wrong),
  ),
  _e('P3-looking', 'Your registration: looking in the register', (c) => const ProRegistration(stage: Reg.looking)),
  _e('P3-two', 'Your registration: registered in two states', (c) => const ProRegistration(stage: Reg.two)),
  _e(
    'P3-suspended',
    'Your registration: suspended in the register',
    (c) => const ProRegistration(stage: Reg.suspended),
  ),
  _e('P3-taken', 'Your registration: verified on another account', (c) => const ProRegistration(stage: Reg.taken)),
  _e('P3b', 'Found in the register', (c) => const ProFound()),
  _e('P3b-differs', 'Found in the register: another name', (c) => const ProFound(differs: true)),
  _e('P3c', 'Three papers', (c) => _live(c, const LiveProPapers(), const ProPapers())),
  _e('P3c-reading', 'Three papers: reading the certificate', (c) => const ProPapers(stage: Papers.reading)),
  _e('P3c-two', 'Three papers: two read', (c) => const ProPapers(stage: Papers.two)),
  _e('P3c-done', 'Three papers: all three read and matched', (c) => const ProPapers(stage: Papers.done)),
  _e('P3c-name', 'Three papers: another name on the degree', (c) => const ProPapers(stage: Papers.name)),
  _e('P3c-number', 'Three papers: another number on the certificate', (c) => const ProPapers(stage: Papers.number)),
  _e('P3c-big', 'Three papers: a file too big', (c) => const ProPapers(stage: Papers.big)),
  _e('P3d', 'A quick selfie', (c) => _live(c, const LiveProSelfie(), const ProSelfieAsk())),
  _e('P3d-camera', 'A quick selfie: the camera', (c) => const ProSelfie()),
  _e('P3d-hold', 'A quick selfie: hold still', (c) => const ProSelfie(stage: SelfieState.holding)),
  _e('P3d-done', 'A quick selfie: live and matched', (c) => const ProSelfie(stage: SelfieState.done)),
  _e('P3d-dark', 'A quick selfie: too dark', (c) => const ProSelfie(stage: SelfieState.again)),
  _e('P3d-unsure', 'A quick selfie: a person checks the match', (c) => const ProSelfie(stage: SelfieState.unsure)),
  _e('P3d-person', 'A video check with a person', (c) => const ProVideoCheck()),
  _e('P4', 'Under review', (c) => _live(c, const LiveProReview(), const ProReview())),
  _e('P4-flag', 'Under review: a pre-check found something', (c) => const ProReview(stage: Review.flag)),
  _e('P4-video', 'Under review: a video check booked', (c) => const ProReview(stage: Review.video)),
  _e('P4-late', 'Under review: taking longer than usual', (c) => const ProReview(stage: Review.late)),
  _e('P4-yes', 'Approved', (c) => const ProReview(stage: Review.yes)),
  _e('P4b', 'One thing to fix', (c) => _live(c, const LiveProReview(), const ProFix())),
  _e('P4b-read', 'One thing to fix: taken again and read', (c) => const ProFix(stage: Fix.read)),
  _e('P4b-still', 'One thing to fix: still cut off', (c) => const ProFix(stage: Fix.still)),
  _e('S1', 'We read it from your registration', (c) => _live(c, const LiveProSpecialty(), const ProSpecialty())),
  _e(
    'S1-ortho',
    'We read it from your registration: an orthopaedic surgeon',
    (c) => const ProSpecialty(qualifications: [('MS (Orthopaedics)', '2014'), ('MBBS', '2008')]),
  ),
  _e(
    'S1-unknown',
    'We read it from your registration: a qualification we don’t know yet',
    (c) => const ProSpecialty(qualifications: [('MD (Aviation Medicine)', '2015'), ('MBBS', '2011')]),
  ),
  _e('S2', 'How do you practise?', (c) => const ProPractise()),
  _e('S2-video', 'How do you practise? OPD and video', (c) => const ProPractise(on: {Practice.opd, Practice.video})),
  _e('S2-none', 'How do you practise? Nothing on', (c) => const ProPractise(on: {})),
  // in the real app, her tools on the server (pro15_tools.dart)
  _e(
    'S3',
    'Your Pro, built for you',
    (c) => LiveWorld.maybeOf(c)?.pro != null ? const LiveProBuilt() : const ProBuilt(),
  ),
  _e(
    'S3-mine',
    'Your Pro, built for you: her tools as the server has them',
    (c) => LiveProBuilt(sample: LiveTools.sample(), sampleName: 'Anjali Mehta'),
  ),
  _e(
    'S3-mine-waiting',
    'Your Pro, built for you: kept while a person checks her',
    (c) => LiveProBuilt(
      sample: LiveTools.sample(speciality: 'Paediatrics', approved: false),
      sampleName: 'Neha Patel',
    ),
  ),
  _e(
    'S3-mine-core',
    'Your Pro, built for you: a specialty with no tools of its own yet',
    (c) => LiveProBuilt(
      sample: LiveTools.sample(speciality: 'Sexual health'),
      sampleName: 'Ritu Sen',
    ),
  ),
  _e('S3-added', 'Your Pro, built for you: a tool added', (c) => const ProBuilt(added: {'Geriatrics'})),
  _e('S3-waiting', 'Your Pro, built for you: while a person checks', (c) => const ProBuilt(approved: false)),
];

// ------------------------------------------------------------------------------------------------------- P1 words

abstract final class SwitchWords {
  static const toPro = 'Switching to Pro';
  static const inPro = 'You’re in Pro';
  static const inProLine = 'Your patients, your day, your pad.';
  static const toYou = 'Back to your own health';
  static final inYou = back(ProSample.first);
  static String back(String first) => first.isEmpty ? 'You’re back' : 'You’re back, $first';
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
                          : (done
                                ? SwitchWords.back(LiveWorld.maybeOf(context)?.me.first ?? ProSample.first)
                                : SwitchWords.toYou);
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

// ---------------------------------------------------------------------------------------------- P3 your registration

/// P3's states in the atlas.
enum Reg { empty, typed, wrong, looking, two, suspended, taken }

/// The states and union territories with their own medical council, for "which state's council".
const councilStates = [
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chhattisgarh',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jammu and Kashmir',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Puducherry',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

abstract final class RegWords {
  static const question = 'Your registration';
  static const line = 'We look it up in the register for you, so there’s nothing to send twice.';
  static const header = 'REGISTRATION · DOCTOR';
  static const which = 'Which register?';
  static const state = 'My state’s medical council';
  static const national = 'NMC, the national register';
  static const pickState = 'Which state?';
  static String stateCouncil(String s) => '$s state medical council';
  static const nmc = 'National Medical Commission';
  static const number = 'Registration number, as printed';
  static const numberLabel = 'NUMBER';
  static const nameLabel = 'NAME';
  static const asOnAccount = 'From your account';
  static const change = 'Change';
  static const yourName = 'Your name, as registered';
  static const wrong = 'Use letters, numbers and / . - only, as on your certificate.';
  static const another = 'Registered in another state too?';
  static const addAnother = 'Add another council';
  static const both = 'We keep both. Either one verifies you.';
  static const look = 'Look it up';
  static String looking(String where) => 'Looking in the $where register…';
  static const alsoLabel = 'ALSO REGISTERED';
  static const suspendedTitle = 'The register lists this as suspended';
  static const suspended =
      'The Gujarat state medical council’s register says: “Suspended from 3 October 2026.” Pro opens once the council '
      'restores it. Nothing else is needed from you now.';
  static const takenTitle = 'This registration is verified on another account';
  static const taken =
      'One registration opens one Pro account. If it’s yours and you didn’t make that account, tell us and a person '
      'checks.';
  static const tellUs = 'Tell us it’s mine';
  static const other = 'Use another number';
}

/// The server's own rule for a registration number (save_pro_application): 3 to 24 letters, numbers and / . -.
final _regNumber = RegExp(r'^[A-Za-z0-9/ .-]{3,24}$');

/// P3. Your registration, built on a certificate card as it's typed; then looked up in the register.
class ProRegistration extends StatefulWidget {
  const ProRegistration({super.key, this.stage = Reg.empty});

  final Reg stage;

  /// How long the sample register takes to answer.
  static const lookup = Duration(milliseconds: 2400);

  @override
  State<ProRegistration> createState() => _ProRegistrationState();
}

class _ProRegistrationState extends State<ProRegistration> {
  late final _number = TextEditingController(
    text: switch (widget.stage) {
      Reg.empty => '',
      Reg.wrong => 'G#24518',
      _ => ProSample.number,
    },
  );
  late final _second = TextEditingController(text: widget.stage == Reg.two ? 'MMC-2011-08812' : '');
  late bool _national = false;
  late String? _state = widget.stage == Reg.empty ? null : 'Gujarat';
  late bool _two = widget.stage == Reg.two;
  late String? _secondState = widget.stage == Reg.two ? 'Maharashtra' : null;
  late bool _looking = widget.stage == Reg.looking;
  Timer? _answer;

  @override
  void initState() {
    super.initState();
    _number.addListener(() => setState(() {}));
    _second.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _answer?.cancel();
    _number.dispose();
    _second.dispose();
    super.dispose();
  }

  String? get _where => _national ? RegWords.nmc : (_state == null ? null : RegWords.stateCouncil(_state!));
  bool get _numberOk => _regNumber.hasMatch(_number.text.trim());
  bool get _wrongChars => _number.text.trim().isNotEmpty && !RegExp(r'^[A-Za-z0-9/ .-]*$').hasMatch(_number.text);
  bool get _ready =>
      _where != null && _numberOk && (!_two || (_secondState != null && _regNumber.hasMatch(_second.text.trim())));

  void _look() {
    setState(() => _looking = true);
    _answer = Timer(ProRegistration.lookup, () {
      if (!mounted) return;
      setState(() => _looking = false);
      to(context, 'P3b');
    });
  }

  Future<void> _pickState({required bool second}) async {
    final chosen = await showPorcelainSheet<String>(
      context,
      title: RegWords.pickState,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final st in councilStates)
            if (!second || st != _state)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ChoiceCapsule(
                  label: st,
                  selected: (second ? _secondState : _state) == st,
                  onTap: () => Navigator.of(context).pop(st),
                ),
              ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => second ? _secondState = chosen : _state = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final stage = widget.stage;
    final refused = stage == Reg.suspended || stage == Reg.taken;
    final where = _where;
    return FlowStepScaffold(
      question: RegWords.question,
      line: RegWords.line,
      onBack: () => back(context),
      step: 1,
      total: 4,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Certificate(
            where: where,
            number: _number.text.trim(),
            looking: _looking,
            refused: refused,
            also: _two && _secondState != null && _second.text.trim().isNotEmpty
                ? '${RegWords.stateCouncil(_secondState!)} · ${_second.text.trim()}'
                : null,
          ),
          const SizedBox(height: 22),
          if (stage == Reg.suspended)
            const ProNote(
              title: RegWords.suspendedTitle,
              body: RegWords.suspended,
              glyph: RisoGlyph.allergy,
              warning: true,
            )
          else if (stage == Reg.taken)
            ProNote(
              title: RegWords.takenTitle,
              body: RegWords.taken,
              glyph: RisoGlyph.lock,
              warning: true,
              footer: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  CapsuleButton(label: RegWords.tellUs, onPressed: () => to(context, 'S6')),
                  CapsuleButton(label: RegWords.other, tone: CapsuleTone.white, onPressed: () => to(context, 'P3')),
                ],
              ),
            )
          else ...[
            Text(RegWords.which, style: PorcelainText.row.copyWith(color: c.ink)),
            const SizedBox(height: 10),
            ChoiceCapsule(
              label: RegWords.state,
              selected: !_national,
              onTap: _looking ? null : () => setState(() => _national = false),
            ),
            const SizedBox(height: 8),
            ChoiceCapsule(
              label: RegWords.national,
              selected: _national,
              onTap: _looking ? null : () => setState(() => _national = true),
            ),
            AnimatedSize(
              duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
              curve: PorcelainCurves.easeOutSoft,
              alignment: Alignment.topCenter,
              child: _national
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: FieldCapsule(
                        label: RegWords.pickState,
                        icon: RisoGlyph.pin,
                        value: _state,
                        onTap: _looking ? null : () => _pickState(second: false),
                      ),
                    ),
            ),
            const SizedBox(height: 18),
            PzInput(hint: RegWords.number, controller: _number, keyboardType: TextInputType.visiblePassword),
            if (_wrongChars) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(RegWords.wrong, style: PorcelainText.body.copyWith(color: c.warningDeep)),
              ),
            ],
            const SizedBox(height: 18),
            if (!_two)
              Row(
                children: [
                  Expanded(
                    child: Text(RegWords.another, style: PorcelainText.body.copyWith(color: c.muted)),
                  ),
                  TextLink(
                    label: RegWords.addAnother,
                    onPressed: _looking || _national ? null : () => setState(() => _two = true),
                  ),
                ],
              )
            else ...[
              Text(RegWords.both, style: PorcelainText.body.copyWith(color: c.muted)),
              const SizedBox(height: 10),
              FieldCapsule(
                label: RegWords.pickState,
                icon: RisoGlyph.pin,
                value: _secondState,
                onTap: _looking ? null : () => _pickState(second: true),
              ),
              const SizedBox(height: 10),
              PzInput(hint: RegWords.number, controller: _second, keyboardType: TextInputType.visiblePassword),
            ],
          ],
        ],
      ),
      action: refused
          ? null
          : CapsuleButton(
              label: RegWords.look,
              expand: true,
              large: true,
              busy: _looking,
              onPressed: _ready && !_looking ? _look : null,
            ),
    );
  }
}

/// The registration as a certificate: which register, the number, her name; a dashed seal waits for the register.
class _Certificate extends StatefulWidget {
  const _Certificate({
    required this.where,
    required this.number,
    required this.looking,
    required this.refused,
    this.also,
    this.name = ProSample.name,
    this.lookingWords,
  });

  final String? where;
  final String number;

  /// A second registration in another state: kept with the first (P3-01).
  final String? also;
  final bool looking;
  final bool refused;

  /// The name on it: the sample doctor's in the atlas; in the real app, as they typed it.
  final String name;

  /// What the line under it says while it's busy; null for the register's own "Looking in the … register".
  final String? lookingWords;

  @override
  State<_Certificate> createState() => _CertificateState();
}

class _CertificateState extends State<_Certificate> with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Certificate old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final want = widget.looking && porcelainMotion(context);
    if (want && !_light.isAnimating) _light.repeat();
    if (!want && _light.isAnimating) _light.stop();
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
    final pro = p.palette;
    final where = widget.where;
    final number = widget.number;
    Widget line(String label, Widget value) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PorcelainText.caption.copyWith(color: c.muted, letterSpacing: 1.2)),
          const SizedBox(height: 3),
          value,
        ],
      ),
    );
    Widget dashes(double w) =>
        Container(width: w, height: 2, margin: const EdgeInsets.symmetric(vertical: 11), color: c.dotIdle);
    final card = Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.hero),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatHero,
      ),
      padding: const EdgeInsets.all(7),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PorcelainRadius.hero - 6),
          border: Border.all(color: pro.deep.withValues(alpha: .28)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 16, 16, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      RegWords.header,
                      style: PorcelainText.caption.copyWith(color: pro.deep, letterSpacing: 1.4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (where == null) dashes(150) else Text(where, style: PorcelainText.row.copyWith(color: c.ink)),
                  line(
                    RegWords.numberLabel,
                    number.isEmpty
                        ? dashes(110)
                        : Text(
                            number,
                            style: PorcelainText.title.copyWith(
                              color: c.ink,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                  ),
                  line(
                    RegWords.nameLabel,
                    widget.name.trim().isEmpty
                        ? dashes(130)
                        : Text(widget.name.trim(), style: PorcelainText.row.copyWith(color: c.ink)),
                  ),
                  if (widget.also case final a?)
                    line(RegWords.alsoLabel, Text(a, style: PorcelainText.row.copyWith(color: c.ink))),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ExcludeSemantics(
              child: CustomPaint(
                size: const Size.square(64),
                painter: _SealWaiting(widget.refused ? c.warningDeep : pro.deep.withValues(alpha: .45)),
                child: const SizedBox.square(
                  dimension: 64,
                  child: Center(child: Opacity(opacity: .22, child: AMark(size: 30))),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final w = where;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            card,
            if (widget.looking)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(child: CustomPaint(painter: _LightBand(_light, c.card))),
                ),
              ),
          ],
        ),
        if (widget.looking && w != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                const LiveDot(),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.lookingWords ?? RegWords.looking(w),
                    style: PorcelainText.body.copyWith(color: c.muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The dashed seal waiting for the register's answer.
class _SealWaiting extends CustomPainter {
  _SealWaiting(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final r = size.width / 2 - 2;
    const n = 28;
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * i / n;
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), a, math.pi / n, false, paint);
    }
  }

  @override
  bool shouldRepaint(_SealWaiting old) => old.colour != colour;
}

/// A soft band of light crossing the card while the register is searched, drawn at paint time.
class _LightBand extends CustomPainter {
  _LightBand(this.t, this.colour) : super(repaint: t);
  final Animation<double> t;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final x = -size.width * .4 + size.width * 1.8 * Curves.easeInOut.transform(t.value);
    final rect = Rect.fromLTWH(x - size.width * .25, 0, size.width * .5, size.height);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [colour.withValues(alpha: 0), colour.withValues(alpha: .75), colour.withValues(alpha: 0)],
      ).createShader(rect);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(PorcelainRadius.hero)));
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LightBand old) => old.colour != colour;
}

// ------------------------------------------------------------------------------------------- P3b found in the register

abstract final class FoundWords {
  static const title = 'Found in the register';
  static const from = 'FROM THE REGISTER';
  static String source(String council) => '$council’s register, looked up at 10:41 am';
  static const name = 'Name, as printed';
  static const council = 'Council';
  static const number = 'Registration';
  static const year = 'Registered';
  static const qualifications = 'Qualifications';
  static const status = 'Status';
  static const active = 'Active';
  static const stamp = 'FOUND';
  static const match = 'Matches Anjali Mehta, the name on your account. Only the order and an initial differ.';
  static const notYours = 'Not the name on your account, Anjali Mehta.';
  static const differsTitle = 'This isn’t the name on your account';
  static const differs =
      'The register says “MEHTA ANITA R.”; your account says Anjali Mehta. If this registration is yours, a person '
      'checks it before Pro opens.';
  static const yes = 'Yes, this is me';
  static const yesCheck = 'It’s me, a person can check';
  static const notMe = 'Not me';
}

/// P3b. What the register says, stamped; matched against her name; "Is this you?".
class ProFound extends StatelessWidget {
  const ProFound({super.key, this.differs = false});

  /// The register's name isn't the one on her account (a person checks).
  final bool differs;

  static const registerName = 'MEHTA ANJALI R.';
  static const otherName = 'MEHTA ANITA R.';

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final council = RegWords.stateCouncil('Gujarat');
    Widget row(String label, String value, {bool big = false}) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PorcelainText.label.copyWith(color: c.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            style: (big ? PorcelainText.title : PorcelainText.row).copyWith(
              color: c.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    return DetailScaffold(
      title: FoundWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        FoundWords.from,
                        style: PorcelainText.caption.copyWith(color: p.palette.deep, letterSpacing: 1.4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(FoundWords.source(council), style: PorcelainText.body.copyWith(color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const _RegisterStamp(),
            ],
          ),
          row(FoundWords.name, differs ? otherName : registerName, big: true),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _NameCheck(differs: differs),
          ),
          row(FoundWords.council, council),
          row(FoundWords.number, ProSample.number),
          row(FoundWords.year, ProSample.registeredYear),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(FoundWords.qualifications, style: PorcelainText.label.copyWith(color: c.muted)),
                for (final (q, year, college) in ProSample.qualifications)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$q, $year',
                            style: PorcelainText.row.copyWith(color: c.ink),
                          ),
                          TextSpan(
                            text: '  $college',
                            style: PorcelainText.body.copyWith(color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          row(FoundWords.status, FoundWords.active),
        ],
      ),
      sections: [
        if (differs)
          const ProNote(
            title: FoundWords.differsTitle,
            body: FoundWords.differs,
            glyph: RisoGlyph.allergy,
            warning: true,
          ),
      ],
      action: dock2(
        differs ? FoundWords.yesCheck : FoundWords.yes,
        () => to(context, 'P3c'),
        FoundWords.notMe,
        () => to(context, 'P3'),
      ),
    );
  }
}

/// Her name against the register's, right under it: mint when it's the same person (order and initials aside),
/// `warning` when it isn't the name on her account.
class _NameCheck extends StatelessWidget {
  const _NameCheck({required this.differs});

  final bool differs;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final ink = differs ? c.warningDeep : c.mintDeep;
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
        decoration: BoxDecoration(
          color: differs ? c.warning : c.mint,
          borderRadius: BorderRadius.circular(PorcelainRadius.chip + 3),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: RisoIcon(differs ? RisoGlyph.allergy : RisoGlyph.check, size: 18, color: ink, printed: false),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                differs ? FoundWords.notYours : FoundWords.match,
                style: PorcelainText.body.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The register's stamp: an indigo ring that lands once on the card's corner, with FOUND and a check.
class _RegisterStamp extends StatelessWidget {
  const _RegisterStamp();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final deep = p.palette.deep;
    final stamp = Transform.rotate(
      angle: -.16,
      child: CustomPaint(
        painter: _StampRings(deep),
        child: SizedBox.square(
          dimension: 66,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RisoIcon(RisoGlyph.check, size: 18, color: deep, printed: false),
              Text(
                FoundWords.stamp,
                style: PorcelainText.caption.copyWith(color: deep, fontSize: 10, letterSpacing: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
    // a mark, not words to read: it keeps its size at any text size
    final mark = MediaQuery.withNoTextScaling(child: stamp);
    if (!porcelainMotion(context)) return ExcludeSemantics(child: mark);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        builder: (context, t, child) {
          // waits a beat, then comes down with a thump
          final v = Curves.easeOutBack.transform(((t - .35) / .65).clamp(0, 1));
          return Opacity(
            opacity: ((t - .35) / .2).clamp(0, 1),
            child: Transform.scale(scale: 1.6 - .6 * v, child: child),
          );
        },
        child: mark,
      ),
    );
  }
}

class _StampRings extends CustomPainter {
  _StampRings(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.width / 2;
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(o, r - 1.5, paint..strokeWidth = 2.2);
    canvas.drawCircle(o, r - 6, paint..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_StampRings old) => old.colour != colour;
}

// ----------------------------------------------------------------------------------------------------- P3c three papers

/// P3c's states in the atlas.
enum Papers { none, reading, two, done, name, number, big }

/// The three papers a clinician sends.
enum Paper { certificate, degree, id }

/// Where a paper stands.
enum PaperState { empty, reading, read, nameDiffers, numberDiffers, tooBig, changeAdded }

abstract final class PaperWords {
  static const question = 'Three papers';
  static const line = 'Take a photo of each, or choose a file. Each is read and checked against the register.';
  static String title(Paper p) => switch (p) {
    Paper.certificate => 'Registration certificate',
    Paper.degree => 'Your degree',
    Paper.id => 'A photo ID',
  };
  static String what(Paper p) => switch (p) {
    Paper.certificate => 'From the Gujarat state medical council',
    Paper.degree => 'MBBS or your highest degree',
    Paper.id => 'Aadhaar, PAN, passport, voter ID or driving licence',
  };
  static const take = 'Take a photo';
  static const file = 'Choose a file';
  static String reading(Paper p) => switch (p) {
    Paper.certificate => 'Reading your certificate…',
    Paper.degree => 'Reading your degree…',
    Paper.id => 'Reading your ID…',
  };
  static const asRegister = 'Anjali Mehta, as on the register';
  static const numberTyped = 'G-24518, the number you typed';
  static const degreeRead = 'MBBS, 2010, B. J. Medical College';
  static const idName = 'Anjali Mehta';
  static const masked = 'Aadhaar, masked on this phone: XXXX XXXX 4821';
  static const maskRule = 'Only a masked Aadhaar is kept. Its first 8 digits are hidden here, before it’s sent.';
  static const otherName = 'It says Anjali R. Shah, not the name on the register.';
  static const otherNameWhat =
      'If your name changed, add the paper that shows it: a marriage certificate or a gazette notice.';
  static const addChange = 'Add that paper';
  static const changeAdded = 'The paper that shows your name changed';
  static const otherNumber = 'The certificate says G-24581. You typed G-24518.';
  static const again = 'Take it again';
  static const changeNumber = 'Change my number';
  static const tooBig = 'This file is 14 MB. Use a PDF, JPG or PNG under 10 MB.';
  static const go = 'Continue';
  static const left = 'Continue once all three are read.';
  static const person = 'A person looks at all three too, before Pro opens.';
}

/// P3c. Three papers, each read and checked as it comes in.
class ProPapers extends StatefulWidget {
  const ProPapers({super.key, this.stage = Papers.none});

  final Papers stage;

  /// How long the sample reading takes.
  static const read = Duration(milliseconds: 1800);

  @override
  State<ProPapers> createState() => _ProPapersState();
}

class _ProPapersState extends State<ProPapers> {
  late final Map<Paper, PaperState> _state = {
    Paper.certificate: switch (widget.stage) {
      Papers.none => PaperState.empty,
      Papers.reading => PaperState.reading,
      Papers.number => PaperState.numberDiffers,
      _ => PaperState.read,
    },
    Paper.degree: switch (widget.stage) {
      Papers.none || Papers.reading => PaperState.empty,
      Papers.name => PaperState.nameDiffers,
      _ => PaperState.read,
    },
    Paper.id: switch (widget.stage) {
      Papers.done || Papers.name || Papers.number => PaperState.read,
      Papers.big => PaperState.tooBig,
      _ => PaperState.empty,
    },
  };
  final _timers = <Paper, Timer>{};

  @override
  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _take(Paper p, {PaperState then = PaperState.read}) {
    setState(() => _state[p] = PaperState.reading);
    _timers[p]?.cancel();
    _timers[p] = Timer(ProPapers.read, () {
      if (mounted) setState(() => _state[p] = then);
    });
  }

  bool get _ready =>
      _state.values.every((s) => s == PaperState.read || s == PaperState.changeAdded || s == PaperState.nameDiffers);

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      question: PaperWords.question,
      line: PaperWords.line,
      onBack: () => back(context),
      step: 2,
      total: 4,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in Paper.values) ...[
            _PaperCard(
              paper: p,
              state: _state[p]!,
              onTake: () => _take(p),
              onAddChange: () => _take(p, then: PaperState.changeAdded),
              onChangeNumber: () => to(context, 'P3'),
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 4),
          Text(PaperWords.person, style: PorcelainText.body.copyWith(color: c.muted)),
        ],
      ),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CapsuleButton(
            label: PaperWords.go,
            expand: true,
            large: true,
            onPressed: _ready ? () => to(context, 'P3d') : null,
            semanticLabel: _ready ? null : '${PaperWords.go}. ${PaperWords.left}',
          ),
        ],
      ),
    );
  }
}

/// One paper: its sheet fills in as it's taken; what was read and checked, line by line.
class _PaperCard extends StatelessWidget {
  const _PaperCard({
    required this.paper,
    required this.state,
    required this.onTake,
    required this.onAddChange,
    required this.onChangeNumber,
  });

  final Paper paper;
  final PaperState state;
  final VoidCallback onTake;
  final VoidCallback onAddChange;
  final VoidCallback onChangeNumber;

  RisoGlyph get _glyph => switch (paper) {
    Paper.certificate => RisoGlyph.records,
    Paper.degree => RisoGlyph.degree,
    Paper.id => RisoGlyph.idcard,
  };

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final motion = porcelainMotion(context);
    Widget ok(String text) => _Line(text: text, good: true);
    Widget warn(String text) => _Line(text: text, good: false);
    // a Wrap, not a Row: at large text on a small phone the capsule takes the line and the link goes under it
    Widget takeRow() => Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        CapsuleButton(label: PaperWords.take, icon: RisoGlyph.camera, tone: CapsuleTone.white, onPressed: onTake),
        TextLink(label: PaperWords.file, onPressed: onTake),
      ],
    );
    final List<Widget> lines = switch (state) {
      PaperState.empty => const [],
      PaperState.reading => [
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const LiveDot(),
              const SizedBox(width: 10),
              Expanded(
                child: Text(PaperWords.reading(paper), style: PorcelainText.body.copyWith(color: c.muted)),
              ),
            ],
          ),
        ),
      ],
      PaperState.read || PaperState.changeAdded => switch (paper) {
        Paper.certificate => [ok(PaperWords.asRegister), ok(PaperWords.numberTyped)],
        Paper.degree => [
          ok(PaperWords.degreeRead),
          if (state == PaperState.changeAdded) ok(PaperWords.changeAdded) else ok(PaperWords.asRegister),
        ],
        Paper.id => [
          ok(PaperWords.idName),
          ok(PaperWords.masked),
          Text(PaperWords.maskRule, style: PorcelainText.body.copyWith(color: c.muted)),
        ],
      },
      PaperState.nameDiffers => [
        ok(PaperWords.degreeRead),
        warn(PaperWords.otherName),
        Text(PaperWords.otherNameWhat, style: PorcelainText.body.copyWith(color: c.muted)),
      ],
      PaperState.numberDiffers => [ok(PaperWords.asRegister), warn(PaperWords.otherNumber)],
      PaperState.tooBig => [warn(PaperWords.tooBig)],
    };
    final Widget? actions = switch (state) {
      PaperState.empty || PaperState.tooBig => takeRow(),
      PaperState.nameDiffers => Wrap(
        children: [
          CapsuleButton(
            label: PaperWords.addChange,
            icon: RisoGlyph.camera,
            tone: CapsuleTone.white,
            onPressed: onAddChange,
          ),
        ],
      ),
      PaperState.numberDiffers => Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          CapsuleButton(label: PaperWords.again, icon: RisoGlyph.camera, tone: CapsuleTone.white, onPressed: onTake),
          TextLink(label: PaperWords.changeNumber, onPressed: onChangeNumber),
        ],
      ),
      _ => null,
    };
    final done = state == PaperState.read || state == PaperState.changeAdded;
    return Semantics(
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          border: Border.all(color: c.hairline),
          boxShadow: p.shadows.floatCard,
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: AnimatedSize(
          duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
          curve: PorcelainCurves.easeOutSoft,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Sheet(
                    glyph: _glyph,
                    taken: state != PaperState.empty && state != PaperState.tooBig,
                    reading: state == PaperState.reading,
                    done: done,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(PaperWords.title(paper), style: PorcelainText.row.copyWith(color: c.ink)),
                        const SizedBox(height: 2),
                        Text(PaperWords.what(paper), style: PorcelainText.body.copyWith(color: c.muted)),
                        if (lines.isNotEmpty) const SizedBox(height: 10),
                        for (final w in lines) Padding(padding: const EdgeInsets.only(bottom: 6), child: w),
                      ],
                    ),
                  ),
                ],
              ),
              if (actions != null) ...[const SizedBox(height: 12), actions],
            ],
          ),
        ),
      ),
    );
  }
}

/// A line of what was read: a mint check when it matches, `warning` when it doesn't.
class _Line extends StatelessWidget {
  const _Line({required this.text, required this.good});

  final String text;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final ink = good ? c.mintDeep : c.warningDeep;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: RisoIcon(good ? RisoGlyph.check : RisoGlyph.allergy, size: 16, color: ink, printed: false),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: PorcelainText.body.copyWith(color: good ? c.ink : ink)),
        ),
      ],
    );
    if (good) return row;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 12, 7),
      decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
      child: Semantics(liveRegion: true, child: row),
    );
  }
}

/// The paper itself, small: a dashed outline waiting with its riso mark, then a white sheet with lines of print and a
/// mint check once it's read; a light crosses it while it's read.
class _Sheet extends StatefulWidget {
  const _Sheet({required this.glyph, required this.taken, required this.reading, required this.done});

  final RisoGlyph glyph;
  final bool taken;
  final bool reading;
  final bool done;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Sheet old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final want = widget.reading && porcelainMotion(context);
    if (want && !_light.isAnimating) _light.repeat();
    if (!want && _light.isAnimating) _light.stop();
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
    final motion = porcelainMotion(context);
    final sheet = widget.taken
        ? Transform.rotate(
            key: const ValueKey('taken'),
            angle: -.06,
            child: Container(
              width: 46,
              height: 58,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.hairline),
                boxShadow: p.shadows.floatChrome,
              ),
              child: Stack(
                children: [
                  Positioned.fill(child: CustomPaint(painter: _PrintLines(c.faint))),
                  if (widget.reading)
                    Positioned.fill(
                      child: RepaintBoundary(child: CustomPaint(painter: _LightBand(_light, c.card))),
                    ),
                ],
              ),
            ),
          )
        : CustomPaint(
            key: const ValueKey('empty'),
            painter: _DashedSheet(c.dotIdle),
            child: SizedBox(
              width: 46,
              height: 58,
              child: Center(child: RisoIcon(widget.glyph, size: 22, color: c.muted)),
            ),
          );
    return ExcludeSemantics(
      child: SizedBox(
        width: 52,
        height: 64,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AnimatedSwitcher(
              duration: motion ? PorcelainTimes.glide : Duration.zero,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(a), child: child),
              ),
              child: sheet,
            ),
            if (widget.done)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: c.mint,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.card, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: RisoIcon(RisoGlyph.check, size: 12, color: c.mintDeep, printed: false),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrintLines extends CustomPainter {
  _PrintLines(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    canvas.drawLine(Offset(8, 11), Offset(w * .62, 11), paint..strokeWidth = 3);
    for (var i = 0; i < 5; i++) {
      final y = 22.0 + i * 6.5;
      canvas.drawLine(Offset(8, y), Offset(w - (i.isEven ? 8 : 14), y), paint..strokeWidth = 1.6);
    }
  }

  @override
  bool shouldRepaint(_PrintLines old) => old.colour != colour;
}

class _DashedSheet extends CustomPainter {
  _DashedSheet(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSheet old) => old.colour != colour;
}

// ----------------------------------------------------------------------------------------------------- P3d the selfie

abstract final class SelfieWords {
  static const question = 'A quick selfie';
  static const line = 'So we know it’s really you, and that you match the photo on your ID.';
  static const live = 'A short capture checks it’s you, live.';
  static const match = 'It’s matched with the photo on your ID.';
  static const kept = 'Deleted once we decide. Only the result is kept.';
  static const open = 'Open the camera';
  static const person = 'A video check with a person';
  static const note = 'Deleted once we decide';
  static const fit = 'Fit your face in the oval, in good light';
  static const hold = 'Hold still…';
  static const done = 'It’s you, live, and you match your ID';
  static const dark = 'Too dark to see you. Move into the light and try again.';
  static const unsure = 'It doesn’t look enough like your ID’s photo. A person checks it.';
  static const go = 'Continue';
  static const again = 'Try again';
}

/// P3d. The selfie, asked first: what it's for, what happens to the photo, and a way without a face check.
class ProSelfieAsk extends StatelessWidget {
  const ProSelfieAsk({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    Widget why(RisoGlyph g, String text) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProIconCircle(g),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(text, style: PorcelainText.body.copyWith(color: c.ink)),
            ),
          ),
        ],
      ),
    );
    return FlowStepScaffold(
      question: SelfieWords.question,
      line: SelfieWords.line,
      onBack: () => back(context),
      step: 3,
      total: 4,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _OvalA()),
          const SizedBox(height: 10),
          why(RisoGlyph.camera, SelfieWords.live),
          why(RisoGlyph.idcard, SelfieWords.match),
          why(RisoGlyph.lock, SelfieWords.kept),
        ],
      ),
      action: dock2(
        SelfieWords.open,
        () => to(context, 'P3d-camera'),
        SelfieWords.person,
        () => to(context, 'P3d-person'),
      ),
    );
  }
}

/// The a, waiting inside the oval a face will fill: a dashed indigo oval drawn round it once.
class _OvalA extends StatelessWidget {
  const _OvalA();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final motion = porcelainMotion(context);
    final oval = CustomPaint(painter: _DashedOval(p.palette.deep.withValues(alpha: .5)), size: const Size(112, 144));
    return ExcludeSemantics(
      child: SizedBox(
        width: 132,
        height: 156,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 104,
              height: 136,
              decoration: BoxDecoration(
                color: p.palette.fill,
                borderRadius: const BorderRadius.all(Radius.elliptical(52, 68)),
              ),
            ),
            if (motion)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: PorcelainCurves.easeOutSoft,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.scale(scale: .9 + .1 * t, child: child),
                ),
                child: oval,
              )
            else
              oval,
            ACircle(size: 64, child: LivingA(size: 34, eyes: c.brandEyes)),
          ],
        ),
      ),
    );
  }
}

class _DashedOval extends CustomPainter {
  _DashedOval(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final m in (Path()..addOval(Offset.zero & size)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOval old) => old.colour != colour;
}

/// P3d. The front camera: fit, hold still while the ring draws, then live and matched (or a person checks).
class ProSelfie extends StatefulWidget {
  const ProSelfie({super.key, this.stage = SelfieState.ready});

  final SelfieState stage;

  /// How long she holds still for the capture.
  static const hold = Duration(milliseconds: 2000);

  @override
  State<ProSelfie> createState() => _ProSelfieState();
}

class _ProSelfieState extends State<ProSelfie> {
  late SelfieState _state = widget.stage;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _take() {
    setState(() => _state = SelfieState.holding);
    _timer?.cancel();
    _timer = Timer(ProSelfie.hold, () {
      if (mounted) setState(() => _state = SelfieState.done);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final hint = switch (state) {
      SelfieState.ready => SelfieWords.fit,
      SelfieState.holding => SelfieWords.hold,
      SelfieState.done => SelfieWords.done,
      SelfieState.again => SelfieWords.dark,
      SelfieState.unsure => SelfieWords.unsure,
    };
    final finished = state == SelfieState.done || state == SelfieState.unsure;
    return SelfieCameraScaffold(
      state: state,
      hint: hint,
      note: SelfieWords.note,
      hold: ProSelfie.hold,
      onShutter: state == SelfieState.ready || state == SelfieState.again ? _take : null,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (finished)
            CapsuleButton(
              label: SelfieWords.go,
              large: true,
              expand: true,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'P4'),
            )
          else if (state != SelfieState.holding)
            CapsuleButton(
              label: SelfieWords.person,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => to(context, 'P3d-person'),
            ),
        ],
      ),
    );
  }
}

abstract final class VideoCheckWords {
  static const question = 'A video check with a person';
  static const line =
      'Someone from ApneDoctors joins a short video call, about 3 minutes, and looks at you and your ID. Nothing is '
      'recorded; only the result is kept.';
  static const pick = 'Pick a time';
  static const times = ['Today, 4:30 pm', 'Today, 6:00 pm', 'Tomorrow, 10:00 am', 'Tomorrow, 12:30 pm'];
  static const bring = 'Keep the ID you sent nearby.';
  static const book = 'Book this time';
  static const selfie = 'Take the selfie instead';
}

/// P3d. A video check with a person, for anyone who'd rather not have a face check.
class ProVideoCheck extends StatefulWidget {
  const ProVideoCheck({super.key});

  @override
  State<ProVideoCheck> createState() => _ProVideoCheckState();
}

class _ProVideoCheckState extends State<ProVideoCheck> {
  String? _time;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = _time;
    return FlowStepScaffold(
      question: VideoCheckWords.question,
      line: VideoCheckWords.line,
      onBack: () => back(context),
      step: 3,
      total: 4,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(VideoCheckWords.pick, style: PorcelainText.row.copyWith(color: c.ink)),
          const SizedBox(height: 10),
          for (final time in VideoCheckWords.times) ...[
            ChoiceCapsule(label: time, selected: t == time, onTap: () => setState(() => _time = time)),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ProIconCircle(RisoGlyph.idcard),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(VideoCheckWords.bring, style: PorcelainText.body.copyWith(color: c.ink)),
                ),
              ),
            ],
          ),
        ],
      ),
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CapsuleButton(
            label: t == null ? VideoCheckWords.book : '${VideoCheckWords.book}: $t',
            expand: true,
            large: true,
            onPressed: t == null ? null : () => to(context, 'P4'),
          ),
          const SizedBox(height: 6),
          Center(
            child: TextLink(label: VideoCheckWords.selfie, onPressed: () => to(context, 'P3d-camera')),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ P4 under review

/// P4's states in the atlas.
enum Review { waiting, flag, video, late, yes }

abstract final class ReviewWords {
  static const title = 'With a person now';
  static const line = 'Every check is done. A person at ApneDoctors looks at it all and decides.';
  static const usually = 'Usually about 1 day, from the last 30 reviews.';
  static const lateLine =
      'Taking longer than usual. Nothing more is needed from you; we’ll say here the moment it’s decided.';
  static const yesTitle = 'Approved, Dr Mehta';
  static const yesLine = 'Your registration is verified. Patients see you once your Pro is set up.';
  static const heading = 'BEFORE A PERSON LOOKS';
  static const register = 'Found in the register';
  static const registerSub = 'Gujarat state medical council · G-24518';
  static const names = 'Names match';
  static const namesSub = 'The register, your certificate, degree and ID';
  static const namesFlag = 'A person checks the name on your degree';
  static const namesFlagSub = 'It says Anjali R. Shah; the paper you added shows the change';
  static const live = 'Live, and matches your ID';
  static const liveVideo = 'Video check booked';
  static const liveVideoSub = 'Tomorrow, 10:00 am, about 3 minutes';
  static const once = 'Not on another account';
  static const onceSub = 'One registration, one Pro';
  static const papers = 'Papers look right';
  static const papersSub = 'Their dates and format';
  static const person = 'A person decides';
  static const decided = 'Approved by a person';
  static const decidedSub = 'Today, 11:20 am';
  static const meanwhile = 'Set up your Pro while you wait';
  static const meanwhileLine = 'Nothing you set up is shown to patients until you’re approved.';
  static const setUp = 'Set up your Pro';
  static const asPatient = 'Use ApneDoctors as a patient';
}

/// P4. Under review: the pre-checks fill in, then a person decides; set up your Pro meanwhile.
class ProReview extends StatefulWidget {
  const ProReview({super.key, this.stage = Review.waiting});

  final Review stage;

  /// How long the beads take to fill, once.
  static const fill = Duration(milliseconds: 1500);

  @override
  State<ProReview> createState() => _ProReviewState();
}

class _ProReviewState extends State<ProReview> with SingleTickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(vsync: this, duration: ProReview.fill);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fill.isAnimating || _fill.value > 0) return;
    if (porcelainMotion(context)) {
      _fill.forward();
    } else {
      _fill.value = 1;
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final stage = widget.stage;
    final yes = stage == Review.yes;
    final checks = <_Check>[
      const _Check(ReviewWords.register, ReviewWords.registerSub),
      stage == Review.flag
          ? const _Check(ReviewWords.namesFlag, ReviewWords.namesFlagSub, flag: true)
          : const _Check(ReviewWords.names, ReviewWords.namesSub),
      stage == Review.video
          ? const _Check(ReviewWords.liveVideo, ReviewWords.liveVideoSub, flag: true)
          : const _Check(ReviewWords.live, null),
      const _Check(ReviewWords.once, ReviewWords.onceSub),
      const _Check(ReviewWords.papers, ReviewWords.papersSub),
      yes
          ? const _Check(ReviewWords.decided, ReviewWords.decidedSub)
          : _Check(ReviewWords.person, stage == Review.late ? null : ReviewWords.usually),
    ];
    return FullMoment(
      hero: _Looking(done: yes),
      title: yes ? ReviewWords.yesTitle : ReviewWords.title,
      line: switch (stage) {
        Review.yes => ReviewWords.yesLine,
        Review.late => ReviewWords.lateLine,
        _ => ReviewWords.line,
      },
      actions: [
        AnimatedBuilder(
          animation: _fill,
          builder: (context, _) {
            // the five pre-checks fill once; the last bead is the person, live until they decide
            final filled = (_fill.value * 5).floor().clamp(0, 5);
            return _CheckCard(checks: checks, filled: yes ? 6 : filled);
          },
        ),
        const SizedBox(height: 6),
        if (yes)
          CapsuleButton(label: ReviewWords.setUp, large: true, expand: true, onPressed: () => to(context, 'S1'))
        else ...[
          CapsuleButton(label: ReviewWords.meanwhile, large: true, expand: true, onPressed: () => to(context, 'S1')),
          Text(
            ReviewWords.meanwhileLine,
            textAlign: TextAlign.center,
            style: PorcelainText.body.copyWith(color: c.muted),
          ),
          TextLink(label: ReviewWords.asPatient, onPressed: () => to(context, 'P1-back')),
        ],
      ],
    );
  }
}

class _Check {
  const _Check(this.title, this.sub, {this.flag = false});
  final String title;
  final String? sub;

  /// Something for the person to look at (never a refusal).
  final bool flag;
}

/// The pre-checks as a line of beads on a white card; the person's bead is live until they decide.
class _CheckCard extends StatelessWidget {
  const _CheckCard({required this.checks, required this.filled});

  final List<_Check> checks;

  /// How many beads are done.
  final int filled;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatCard,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(ReviewWords.heading, style: PorcelainText.caption.copyWith(color: c.muted, letterSpacing: 1.4)),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < checks.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 22,
                    child: Column(
                      children: [
                        const SizedBox(height: 3),
                        _ReviewBead(done: i < filled, now: i == filled, flag: checks[i].flag && i < filled),
                        if (i < checks.length - 1)
                          Expanded(child: Container(width: 1.5, color: i < filled - 1 ? c.ink : c.hairlineStrong)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            checks[i].title,
                            style: PorcelainText.row.copyWith(
                              color: checks[i].flag && i < filled ? c.warningDeep : (i <= filled ? c.ink : c.muted),
                            ),
                          ),
                          if (checks[i].sub case final s?) Text(s, style: PorcelainText.body.copyWith(color: c.muted)),
                        ],
                      ),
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

class _ReviewBead extends StatelessWidget {
  const _ReviewBead({required this.done, required this.now, required this.flag});

  final bool done;
  final bool now;
  final bool flag;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (now) return const SizedBox(width: 16, height: 16, child: Center(child: LiveDot(size: 10)));
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? (flag ? c.warning : c.ink) : c.card,
        border: done
            ? (flag ? Border.all(color: c.warningDeep, width: 1.5) : null)
            : Border.all(color: c.hairlineStrong, width: 1.5),
      ),
      alignment: Alignment.center,
      child: done && !flag ? RisoIcon(RisoGlyph.check, size: 10, color: c.inkOn, printed: false) : null,
    );
  }
}

/// The a in its disc while a person looks: a thin indigo arc turning slowly round it, at paint time; decided, the ring
/// closes and stays.
class _Looking extends StatefulWidget {
  const _Looking({required this.done});
  final bool done;

  @override
  State<_Looking> createState() => _LookingState();
}

class _LookingState extends State<_Looking> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final want = !widget.done && porcelainMotion(context);
    if (want && !_turn.isAnimating) _turn.repeat();
    if (!want && _turn.isAnimating) _turn.stop();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 132,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(132),
                painter: _TurningArc(_turn, p.palette.deep, closed: widget.done),
              ),
            ),
            ACircle(size: 104, child: LivingA(size: 52, eyes: c.brandEyes)),
          ],
        ),
      ),
    );
  }
}

class _TurningArc extends CustomPainter {
  _TurningArc(this.t, this.colour, {required this.closed}) : super(repaint: t);
  final Animation<double> t;
  final Color colour;
  final bool closed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(3);
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    if (closed) {
      canvas.drawOval(rect, paint);
      return;
    }
    canvas.drawOval(
      rect,
      Paint()
        ..color = colour.withValues(alpha: .12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    canvas.drawArc(rect, -math.pi / 2 + 2 * math.pi * t.value, math.pi * .55, false, paint);
  }

  @override
  bool shouldRepaint(_TurningArc old) => old.colour != colour || old.closed != closed;
}

// -------------------------------------------------------------------------------------------------- P4b one thing to fix

/// P4b's states in the atlas.
enum Fix { asked, reading, read, still }

abstract final class FixWords {
  static const title = 'One thing to fix';
  static const from = 'Asked by a person at ApneDoctors, today at 2:10 pm';
  static const ask = 'Your certificate photo is cut off at the bottom. Take it again with all four corners in view.';
  static const paper = 'Registration certificate';
  static const asSent = 'As it came in';
  static const wanted = 'All four corners';
  static const take = 'Take it again';
  static const reading = 'Reading it…';
  static const read = 'All four corners in view. G-24518 matches what you typed.';
  static const still =
      'Still cut off at the bottom. Hold the phone a little higher, with the whole page on a dark table.';
  static const kept = 'Everything else stays as you sent it';
  static const keptItems = ['Your registration, found in the register', 'Your degree', 'Your photo ID', 'Your selfie'];
  static const send = 'Send it';
  static const sendWaits = 'Take it again first. The old photo can’t be sent back.';
}

/// P4b. One thing to fix, exactly as the person asked; only that paper opens.
class ProFix extends StatefulWidget {
  const ProFix({super.key, this.stage = Fix.asked});

  final Fix stage;

  static const read = Duration(milliseconds: 1800);

  @override
  State<ProFix> createState() => _ProFixState();
}

class _ProFixState extends State<ProFix> {
  late Fix _stage = widget.stage;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _take() {
    setState(() => _stage = Fix.reading);
    _timer?.cancel();
    _timer = Timer(ProFix.read, () {
      if (mounted) setState(() => _stage = Fix.read);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final stage = _stage;
    final good = stage == Fix.read;
    return DetailScaffold(
      title: FixWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(FixWords.from, style: PorcelainText.body.copyWith(color: c.muted)),
          const SizedBox(height: 8),
          Text('“${FixWords.ask}”', style: PorcelainText.title.copyWith(color: c.ink)),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _FixPaper(label: good ? FixWords.wanted : FixWords.asSent, cut: !good, good: good),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _FixPaper(label: FixWords.wanted, cut: false, good: false, wanted: true, faded: good),
              ),
            ],
          ),
          const SizedBox(height: 16),
          switch (stage) {
            Fix.asked => const SizedBox.shrink(),
            Fix.reading => Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  const LiveDot(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(FixWords.reading, style: PorcelainText.body.copyWith(color: c.muted)),
                  ),
                ],
              ),
            ),
            Fix.read => _Line(text: FixWords.read, good: true),
            Fix.still => _Line(text: FixWords.still, good: false),
          },
          if (stage != Fix.read && stage != Fix.reading) ...[
            if (stage == Fix.still) const SizedBox(height: 12),
            Wrap(
              children: [
                CapsuleButton(label: FixWords.take, icon: RisoGlyph.camera, tone: CapsuleTone.white, onPressed: _take),
              ],
            ),
            const SizedBox(height: 8),
            Text(FixWords.sendWaits, style: PorcelainText.body.copyWith(color: c.muted)),
          ],
        ],
      ),
      sections: [
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(PorcelainRadius.card),
            border: Border.all(color: c.hairline),
            boxShadow: p.shadows.floatCard,
          ),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(FixWords.kept, style: PorcelainText.row.copyWith(color: c.ink)),
              const SizedBox(height: 10),
              for (final k in FixWords.keptItems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Line(text: k, good: true),
                ),
            ],
          ),
        ),
      ],
      action: CapsuleButton(
        label: FixWords.send,
        large: true,
        expand: true,
        onPressed: good ? () => to(context, 'P4') : null,
        semanticLabel: good ? null : '${FixWords.send}. ${FixWords.sendWaits}',
      ),
    );
  }
}

/// The certificate drawn small: as it came in (its bottom torn away, the missing part dashed in `warning`), or what's
/// wanted (the whole page with four corner marks).
class _FixPaper extends StatelessWidget {
  const _FixPaper({
    required this.label,
    required this.cut,
    required this.good,
    this.wanted = false,
    this.faded = false,
  });

  final String label;
  final bool cut;
  final bool good;
  final bool wanted;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Opacity(
      opacity: faded ? .35 : 1,
      child: Column(
        children: [
          ExcludeSemantics(
            child: AspectRatio(
              aspectRatio: .78,
              child: CustomPaint(
                painter: _FixPaperPainter(
                  paper: c.card,
                  edge: c.hairlineStrong,
                  print: c.faint,
                  warn: c.warningDeep,
                  corner: wanted ? p.palette.deep : (good ? c.mintDeep : null),
                  cut: cut,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: PorcelainText.label.copyWith(color: cut ? c.warningDeep : c.muted),
          ),
        ],
      ),
    );
  }
}

class _FixPaperPainter extends CustomPainter {
  _FixPaperPainter({
    required this.paper,
    required this.edge,
    required this.print,
    required this.warn,
    required this.corner,
    required this.cut,
  });

  final Color paper;
  final Color edge;
  final Color print;
  final Color warn;
  final Color? corner;
  final bool cut;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(8);
    final cutAt = r.top + r.height * .72;
    final page = Path();
    if (cut) {
      page
        ..moveTo(r.left, r.top)
        ..lineTo(r.right, r.top)
        ..lineTo(r.right, cutAt);
      // a torn edge
      const teeth = 9;
      for (var i = 1; i <= teeth; i++) {
        page.lineTo(r.right - r.width * i / teeth, cutAt + (i.isOdd ? 5 : -2));
      }
      page.close();
    } else {
      page.addRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)));
    }
    canvas.drawShadow(page, const Color(0x33000000), 3, false);
    canvas.drawPath(page, Paint()..color = paper);
    canvas.drawPath(
      page,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final line = Paint()
      ..color = print
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(r.left + 12, r.top + 16), Offset(r.left + r.width * .6, r.top + 16), line..strokeWidth = 4);
    for (var i = 0; i < 7; i++) {
      final y = r.top + 32 + i * (r.height - 52) / 7;
      if (cut && y > cutAt - 6) break;
      canvas.drawLine(Offset(r.left + 12, y), Offset(r.right - (i.isEven ? 12 : 24), y), line..strokeWidth = 2);
    }
    // the seal and signature at the foot of the page, which a cut photo loses
    if (!cut) {
      canvas.drawCircle(
        Offset(r.right - 22, r.bottom - 22),
        10,
        line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      line.style = PaintingStyle.fill;
    }
    if (cut) {
      final missing = Path()..addRect(Rect.fromLTRB(r.left, cutAt + 6, r.right, r.bottom));
      final dash = Paint()
        ..color = warn
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      for (final m in missing.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 7) {
          canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), dash);
        }
      }
    }
    if (corner case final k?) {
      final g = Paint()
        ..color = k
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      const l = 12.0;
      final o = r.inflate(4);
      for (final (cx, cy, dx, dy) in [
        (o.left, o.top, 1.0, 1.0),
        (o.right, o.top, -1.0, 1.0),
        (o.left, o.bottom, 1.0, -1.0),
        (o.right, o.bottom, -1.0, -1.0),
      ]) {
        canvas.drawPath(
          Path()
            ..moveTo(cx, cy + dy * l)
            ..lineTo(cx, cy)
            ..lineTo(cx + dx * l, cy),
          g,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FixPaperPainter old) =>
      old.paper != paper ||
      old.edge != edge ||
      old.print != print ||
      old.warn != warn ||
      old.corner != corner ||
      old.cut != cut;
}

// ----------------------------------------------------------------------------------- S1 read from your registration

/// A specialty read from a qualification: what Pro calls it, and how the sentence names her.
typedef Specialty = ({String name, String as});

/// The fixed table from a qualification, as the register prints it, to a specialty. Postgraduate qualifications win; a
/// first degree alone means its own kind of practice. Extended by a person, never by the doctor.
const specialtyTable = <String, Specialty>{
  'MD (General Medicine)': (name: 'General medicine', as: 'a general physician'),
  'MS (Orthopaedics)': (name: 'Orthopaedics', as: 'an orthopaedic surgeon'),
  'MS (General Surgery)': (name: 'General surgery', as: 'a general surgeon'),
  'MD (Paediatrics)': (name: 'Paediatrics', as: 'a paediatrician'),
  'MS (Obstetrics and Gynaecology)': (name: 'Obstetrics and gynaecology', as: 'an obstetrician and gynaecologist'),
  'MD (Dermatology)': (name: 'Dermatology', as: 'a dermatologist'),
  'MD (Psychiatry)': (name: 'Psychiatry', as: 'a psychiatrist'),
  'MS (ENT)': (name: 'ENT', as: 'an ENT surgeon'),
  'MS (Ophthalmology)': (name: 'Ophthalmology', as: 'an eye surgeon'),
  'MD (Anaesthesiology)': (name: 'Anaesthesia', as: 'an anaesthetist'),
  'MD (Radiodiagnosis)': (name: 'Radiology', as: 'a radiologist'),
  'MD (Pathology)': (name: 'Pathology', as: 'a pathologist'),
  'DM (Cardiology)': (name: 'Cardiology', as: 'a cardiologist'),
  'DM (Neurology)': (name: 'Neurology', as: 'a neurologist'),
  'DM (Nephrology)': (name: 'Nephrology', as: 'a nephrologist'),
  'DM (Endocrinology)': (name: 'Endocrinology', as: 'an endocrinologist'),
  'MDS': (name: 'Dentistry', as: 'a dental specialist'),
  'BDS': (name: 'Dentistry', as: 'a dentist'),
  'BAMS': (name: 'Ayurveda', as: 'an Ayurveda doctor'),
  'BHMS': (name: 'Homoeopathy', as: 'a homoeopath'),
  'MBBS': (name: 'General practice', as: 'a general practitioner'),
};

/// The first degrees, which give a specialty only when nothing after them does.
const _firstDegrees = {'MBBS', 'BDS', 'BAMS', 'BHMS'};

/// What a register entry's qualifications mean, through [specialtyTable] only: each specialty once, with the line that
/// gave it; and any postgraduate qualification the table doesn't know yet, for a person to set up.
({List<(String, Specialty)> read, List<String> unknown}) readSpecialties(List<String> qualifications) {
  final read = <(String, Specialty)>[];
  final unknown = <String>[];
  final higher = qualifications.where((q) => !_firstDegrees.contains(q)).toList();
  for (final q in higher) {
    final s = specialtyTable[q];
    if (s == null) {
      unknown.add(q);
    } else if (!read.any((r) => r.$2.name == s.name)) {
      read.add((q, s));
    }
  }
  if (higher.isEmpty) {
    for (final q in qualifications) {
      final s = specialtyTable[q];
      if (s != null && !read.any((r) => r.$2.name == s.name)) read.add((q, s));
    }
  }
  return (read: read, unknown: unknown);
}

abstract final class SpecialtyWords {
  static const title = 'We read it from your registration';
  static const from = 'FROM THE REGISTER';
  static const council = 'Gujarat state medical council';
  static const yourPro = 'YOUR PRO';
  static String setUp(List<Specialty> s) => 'We’ve set you up as ${s.map((x) => x.as).join(' and ')}.';
  static const coreOnly = 'Your Pro opens with the core tools: Today, briefs, the pad, the inbox, letters.';
  static String unknown(String q) =>
      'We can’t match $q to a specialty yet. A person sets it up from your register entry.';
  static const how = 'How we read it';
  static String line(String q, Specialty s) => '$q → ${s.name}';
  static const howNote = 'From a fixed table of qualifications. Your Pro follows your register entry, not a choice.';
  static const wrong = 'Something not right?';
  static const change = 'Tell us';
  static const sheetTitle = 'What’s not right?';
  static const readWrong = 'My specialty is read wrong';
  static const newer = 'I have a qualification the register doesn’t show yet';
  static const sent = 'Sent. A person checks it against the register. Your Pro stays as it is until then.';
  static const go = 'Next';
}

/// S1. Her qualifications as the register prints them, down to the specialty they mean.
class ProSpecialty extends StatelessWidget {
  const ProSpecialty({super.key, this.qualifications});

  /// The register's qualifications, newest first; Dr Mehta's by default.
  final List<(String, String)>? qualifications;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final quals = qualifications ?? [for (final (q, year, _) in ProSample.qualifications.reversed) (q, year)];
    final read = readSpecialties([for (final (q, _) in quals) q]);
    final specialties = [for (final (_, s) in read.read) s];
    final known = read.unknown.isEmpty && specialties.isNotEmpty;
    return DetailScaffold(
      title: SpecialtyWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              SpecialtyWords.from,
              style: PorcelainText.caption.copyWith(color: p.palette.deep, letterSpacing: 1.4),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < quals.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: FitText(
                '${quals[i].$1}, ${quals[i].$2}',
                style: (i == 0 ? PorcelainText.title : PorcelainText.row).copyWith(color: i == 0 ? c.ink : c.muted),
              ),
            ),
          Text(SpecialtyWords.council, style: PorcelainText.body.copyWith(color: c.muted)),
          const _DownLine(),
          _SpecialtyBadge(
            names: known ? [for (final s in specialties) s.name] : const [],
            line: known
                ? SpecialtyWords.setUp(specialties)
                : SpecialtyWords.unknown(read.unknown.isEmpty ? quals.first.$1 : read.unknown.first),
          ),
        ],
      ),
      sections: [
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(PorcelainRadius.card),
            border: Border.all(color: c.hairline),
            boxShadow: p.shadows.floatCard,
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(SpecialtyWords.how, style: PorcelainText.row.copyWith(color: c.ink)),
              const SizedBox(height: 8),
              for (final (q, s) in read.read)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(SpecialtyWords.line(q, s), style: PorcelainText.body.copyWith(color: c.ink)),
                ),
              for (final q in read.unknown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('$q → a person sets it up', style: PorcelainText.body.copyWith(color: c.warningDeep)),
                ),
              const SizedBox(height: 4),
              Text(SpecialtyWords.howNote, style: PorcelainText.body.copyWith(color: c.muted)),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(SpecialtyWords.wrong, style: PorcelainText.body.copyWith(color: c.muted)),
            ),
            TextLink(label: SpecialtyWords.change, onPressed: () => _tellUs(context)),
          ],
        ),
      ],
      action: CapsuleButton(label: SpecialtyWords.go, large: true, expand: true, onPressed: () => to(context, 'S2')),
    );
  }

  Future<void> _tellUs(BuildContext context) =>
      showPorcelainSheet<void>(context, title: SpecialtyWords.sheetTitle, builder: (context) => const _TellUs());
}

class _TellUs extends StatefulWidget {
  const _TellUs();

  @override
  State<_TellUs> createState() => _TellUsState();
}

class _TellUsState extends State<_TellUs> {
  String? _what;
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (_sent) {
      return Semantics(liveRegion: true, child: _Line(text: SpecialtyWords.sent, good: true));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in [SpecialtyWords.readWrong, SpecialtyWords.newer]) ...[
          ChoiceCapsule(label: w, selected: _what == w, onTap: () => setState(() => _what = w)),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 6),
        CapsuleButton(
          label: SpecialtyWords.change,
          expand: true,
          large: true,
          onPressed: _what == null ? null : () => setState(() => _sent = true),
        ),
        const SizedBox(height: 4),
        Text(
          SpecialtyWords.howNote,
          textAlign: TextAlign.center,
          style: PorcelainText.body.copyWith(color: c.muted),
        ),
      ],
    );
  }
}

/// A thin indigo line drawn down once, from what the register says to what it means.
class _DownLine extends StatelessWidget {
  const _DownLine();

  @override
  Widget build(BuildContext context) {
    final deep = Porcelain.of(context).palette.deep;
    final motion = porcelainMotion(context);
    Widget line(double t) => CustomPaint(size: const Size(24, 40), painter: _DownPainter(deep, t));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ExcludeSemantics(
          child: motion
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: PorcelainCurves.easeOutSoft,
                  builder: (context, t, _) => line(t),
                )
              : line(1),
        ),
      ),
    );
  }
}

class _DownPainter extends CustomPainter {
  _DownPainter(this.colour, this.t);
  final Color colour;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const x = 12.0;
    final end = 4 + (size.height - 8) * t;
    canvas.drawLine(const Offset(x, 4), Offset(x, end), paint);
    if (t > .9) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 5, end - 5)
          ..lineTo(x, end)
          ..lineTo(x + 5, end - 5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DownPainter old) => old.t != t || old.colour != colour;
}

/// What it means: the specialty on Pro's indigo, big, with the sentence.
class _SpecialtyBadge extends StatelessWidget {
  const _SpecialtyBadge({required this.names, required this.line});

  final List<String> names;
  final String line;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final pro = p.palette;
    final c = p.colors;
    final known = names.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: known ? pro.fill : c.warning,
        borderRadius: BorderRadius.circular(PorcelainRadius.card - 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              SpecialtyWords.yourPro,
              style: PorcelainText.caption.copyWith(color: known ? pro.deep : c.warningDeep, letterSpacing: 1.4),
            ),
          ),
          const SizedBox(height: 4),
          if (known)
            for (final n in names) FitText(n, style: PorcelainText.greeting.copyWith(color: pro.deep)),
          const SizedBox(height: 4),
          Text(line, style: PorcelainText.body.copyWith(color: known ? pro.deep : c.warningDeep)),
          if (!known) ...[
            const SizedBox(height: 6),
            Text(SpecialtyWords.coreOnly, style: PorcelainText.body.copyWith(color: c.warningDeep)),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------ S2 how do you practise

/// The ways a clinician sees patients, each bringing its own tools.
enum Practice {
  opd('OPD', 'Tokens, the desk QR and today’s queue', RisoGlyph.ticket),
  procedures('Procedures', 'Consent forms and procedure notes', RisoGlyph.tube),
  ot('OT', 'Today’s OT list and op notes', RisoGlyph.plus),
  rounds('Ward rounds', 'Your inpatients and their round notes', RisoGlyph.patients),
  video('Video', 'Video consults in your own video hours', RisoGlyph.studio),
  home('Home visits', 'Visits on a map, in the areas you choose', RisoGlyph.pin);

  const Practice(this.title, this.brings, this.glyph);
  final String title;
  final String brings;
  final RisoGlyph glyph;
}

abstract final class PractiseWords {
  static const question = 'How do you practise?';
  static const line = 'Switch on what you do. Each adds its own tools to your Pro.';
  static const fromClinic = 'On because you have a clinic, Mehta Clinic. ';
  static const nothingYet = 'Switching one on shows nothing to patients until you set its hours.';
  static const none = 'Switch on at least one way you see patients.';
  static const go = 'Next';
}

/// S2. How she practises: six switches, each with what it brings.
class ProPractise extends StatefulWidget {
  const ProPractise({super.key, this.on = const {Practice.opd}});

  final Set<Practice> on;

  @override
  State<ProPractise> createState() => _ProPractiseState();
}

class _ProPractiseState extends State<ProPractise> {
  late final Set<Practice> _on = {...widget.on};

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final none = _on.isEmpty;
    return FlowStepScaffold(
      question: PractiseWords.question,
      line: PractiseWords.line,
      onBack: () => back(context),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListCard(
            children: [
              for (final w in Practice.values)
                ListRow(
                  title: w.title,
                  subtitle: w == Practice.opd && _on.contains(w) ? '${PractiseWords.fromClinic}${w.brings}' : w.brings,
                  leading: ProIconCircle(w.glyph),
                  trailing: PzToggle(
                    on: _on.contains(w),
                    label: w.title,
                    onChanged: (v) => setState(() => v ? _on.add(w) : _on.remove(w)),
                  ),
                  onTap: () => setState(() => _on.contains(w) ? _on.remove(w) : _on.add(w)),
                  chevron: false,
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (none)
            Semantics(
              liveRegion: true,
              child: Text(PractiseWords.none, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            )
          else
            Text(PractiseWords.nothingYet, style: PorcelainText.body.copyWith(color: c.muted)),
        ],
      ),
      action: CapsuleButton(
        label: PractiseWords.go,
        large: true,
        expand: true,
        onPressed: none ? null : () => to(context, 'S3'),
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------- S3 your Pro, built

/// A tool in her Pro: what it's called, what it does, its mark.
typedef ProTool = ({String name, String does, RisoGlyph glyph});

abstract final class BuiltWords {
  static const title = 'Your Pro, built for you';
  static const specialty = 'General medicine';
  static const ways = 'OPD';
  static const core = 'Every Pro has';
  static const always = 'Always on';
  static const coreTools = <ProTool>[
    (name: 'Today', does: 'Your day, the next patient, what needs you', glyph: RisoGlyph.today),
    (name: 'Briefs', does: 'Each patient’s story before they walk in', glyph: RisoGlyph.records),
    (name: 'The pad', does: 'Prescriptions you write and sign', glyph: RisoGlyph.capsule),
    (name: 'Inbox', does: 'Messages, replies drafted for you to check', glyph: RisoGlyph.chat),
    (name: 'Letters', does: 'Referrals, certificates and fitness letters', glyph: RisoGlyph.degree),
  ];
  static const forYou = 'For general medicine';
  static const yourTools = <ProTool>[
    (
      name: 'Reviews you set, overdue',
      does: 'Who’s past the review you asked for, with Remind and Book',
      glyph: RisoGlyph.calendar,
    ),
    (
      name: 'Today’s queue and the desk QR',
      does: 'From OPD: tokens, check-ins and who’s next',
      glyph: RisoGlyph.ticket,
    ),
  ];
  static const addedTitle = 'Added by you';
  static const others = <String, ProTool>{
    'Geriatrics': (
      name: 'One list of every medicine',
      does: 'From every doctor’s shared prescriptions',
      glyph: RisoGlyph.capsule,
    ),
    'Endocrinology': (
      name: '14 days of glucose as one day',
      does: 'From a glucose monitor, your target range',
      glyph: RisoGlyph.drop,
    ),
    'Pulmonology': (
      name: 'Breathing tests, predicted values',
      does: 'From the spirometer, GLI equations',
      glyph: RisoGlyph.clock,
    ),
  };
  static const add = 'Add a tool from another specialty';
  static const addTitle = 'Add a tool';
  static const addNote = 'Your specialty stays as your register says. Only the tool is added.';
  static const rule = 'Every number a tool works out names its formula and source. No tool makes a clinical judgement.';
  static const open = 'Open my Pro';
  static const waitingLine = 'Kept as you set it. Your Pro opens once a person approves you.';
  static const backToReview = 'Back to my review';
}

/// S3. Her Pro: the core always on, her specialty's set and her practice's tools as switches, more to add.
class ProBuilt extends StatefulWidget {
  const ProBuilt({super.key, this.added = const {}, this.approved = true});

  final Set<String> added;
  final bool approved;

  @override
  State<ProBuilt> createState() => _ProBuiltState();
}

class _ProBuiltState extends State<ProBuilt> {
  late final Set<String> _off = {};
  late final Set<String> _added = {...widget.added};

  Future<void> _addTool() async {
    await showPorcelainSheet<void>(
      context,
      title: BuiltWords.addTitle,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          final c = Porcelain.of(context).colors;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in BuiltWords.others.entries) ...[
                ChoiceCapsule(
                  label: '${e.key}: ${e.value.name}',
                  selected: _added.contains(e.key),
                  onTap: () {
                    setState(() => _added.contains(e.key) ? _added.remove(e.key) : _added.add(e.key));
                    setSheet(() {});
                  },
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 4),
              Text(
                BuiltWords.addNote,
                textAlign: TextAlign.center,
                style: PorcelainText.body.copyWith(color: c.muted),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    ListRow toolRow(ProTool t, {bool always = false}) => ListRow(
      title: t.name,
      subtitle: t.does,
      leading: ProIconCircle(t.glyph),
      trailing: always
          ? Text(BuiltWords.always, style: PorcelainText.label.copyWith(color: c.muted))
          : PzToggle(
              on: !_off.contains(t.name),
              label: t.name,
              onChanged: (v) => setState(() => v ? _off.remove(t.name) : _off.add(t.name)),
            ),
      onTap: always ? null : () => setState(() => _off.contains(t.name) ? _off.remove(t.name) : _off.add(t.name)),
      chevron: false,
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: PorcelainText.row.copyWith(color: c.ink)),
    );
    final added = [
      for (final k in BuiltWords.others.keys)
        if (_added.contains(k)) BuiltWords.others[k]!,
    ];
    return DetailScaffold(
      title: BuiltWords.title,
      onBack: () => back(context),
      hero: const _ProCard(),
      sections: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label(BuiltWords.forYou),
            ListCard(children: [for (final t in BuiltWords.yourTools) toolRow(t)]),
          ],
        ),
        if (added.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label(BuiltWords.addedTitle),
              ListCard(children: [for (final t in added) toolRow(t)]),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextLink(label: BuiltWords.add, onPressed: _addTool),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label(BuiltWords.core),
            ListCard(children: [for (final t in BuiltWords.coreTools) toolRow(t, always: true)]),
          ],
        ),
        Text(BuiltWords.rule, style: PorcelainText.body.copyWith(color: c.muted)),
        if (!widget.approved) Text(BuiltWords.waitingLine, style: PorcelainText.body.copyWith(color: p.palette.deep)),
      ],
      action: widget.approved
          ? CapsuleButton(label: BuiltWords.open, large: true, expand: true, onPressed: () => to(context, 'P5'))
          : CapsuleButton(
              label: BuiltWords.backToReview,
              large: true,
              expand: true,
              onPressed: () => to(context, 'P4'),
            ),
    );
  }
}

/// Her Pro on one card: her name, her specialty and how she practises as indigo pills, and Pro's own bar drawn small.
class _ProCard extends StatelessWidget {
  const _ProCard();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pro = p.palette;
    Widget pill(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: pro.fill),
      child: Text(t, style: PorcelainText.label.copyWith(color: pro.deep)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ACircle(size: 44, child: LivingA(size: 24, eyes: c.brandEyes)),
            const SizedBox(width: 12),
            Expanded(
              child: FitText(ProSample.doctor, style: PorcelainText.title.copyWith(color: c.ink)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [pill('Pro'), pill(BuiltWords.specialty), pill(BuiltWords.ways)]),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.card - 6)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                RisoIcon(RisoGlyph.today, size: 22, color: c.ink),
                RisoIcon(RisoGlyph.patients, size: 22, color: c.muted),
                ACircle(size: 36, child: LivingA(size: 18, eyes: c.brandEyes)),
                RisoIcon(RisoGlyph.chat, size: 22, color: c.muted),
                RisoIcon(RisoGlyph.studio, size: 22, color: c.muted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
