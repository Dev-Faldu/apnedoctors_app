// Insurance (plan Part 4; deep 09, INS1–INS4; look 6d, insurance in sky). Built one screen at a time.
//
// INS1, cashless approval: at admission the request is made from the admission details (the hospital's record, the
// doctor's own words, the estimate, the policy on your card). You see exactly what goes and to whom, and nothing goes
// without your yes. Sent, the insurer's hour is drawn as a dial of sixty minute ticks that light as the minutes pass,
// the Now dot on the minute it's in: IRDAI's master circular on health insurance (2024) asks insurers to decide a
// cashless request within an hour, and the final bill at discharge within three. Then their answer, in their words.
//
// It needs a hospital admission (ApneOS, or a hospital that sends FHIR documents) and ApneDoctors registered on NHCX,
// the national claims exchange (a registered company): so it lives in the atlas with the sample world, and the real
// app says it switches on soon. Nothing here names a condition; the doctor's words are copied as written.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';

const _part = 'Insurance';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> insuranceScreens = [
  _e('INS1', 'Cashless approval: check, then send', (c) => const CashlessApproval()),
  _e('INS1-sent', 'Cashless approval: the insurer’s hour', (c) => const CashlessApproval(stage: Cashless.waiting)),
  _e('INS1-yes', 'Cashless approval: approved', (c) => const CashlessApproval(stage: Cashless.approved)),
  _e('INS1-late', 'Cashless approval: past the hour', (c) => const CashlessApproval(stage: Cashless.late)),
  _e('INS1-no', 'Cashless approval: not approved', (c) => const CashlessApproval(stage: Cashless.refused)),
];

/// Where a cashless request stands.
enum Cashless { check, waiting, approved, late, refused }

/// The sample admission: Ba at Shalby for a planned knee operation, her policy from her card.
abstract final class InsSample {
  static const insurer = 'Star Health';
  static const hospital = 'Shalby Hospital';
  static const desk = 'Shalby’s insurance desk';
  static const who = '${Sample.baFull}, 74';
  static const admitted = '$hospital · today, 9:40 am';
  static const doctor = 'Dr Vikram Iyer';
  static const doctorWords = '“Right knee: planned replacement.”';
  static const estimate = '₹2,80,000';
  static const policy = '$insurer ••••4471';
  static const approved = '₹2,40,000';

  /// When the sample request went (the atlas's held moments).
  static const sentHour = 10;
  static const sentMinute = 12;

  /// The insurer's words, as they wrote them.
  static const approvedNote = '“Approved as per policy terms. Room limited to the single private room in the plan.”';
  static const refusedNote = '“Waiting period of 2 years for joint replacement not completed.”';
  static const refusedClause = 'Policy clause 4.2, as they cite it';
}

abstract final class InsWords {
  static String band(String name) => '$name is in your account · you act for them';
  static const checkTitle = 'Send Ba’s cashless request?';
  static const made = 'Made from Ba’s admission at 9:40. Check it, then say yes.';
  static const who = 'Who';
  static const admitted = 'Admitted';
  static const wrote = '${InsSample.doctor} wrote';
  static const kind = 'CASHLESS REQUEST';
  static const estimateIs = 'the hospital’s estimate';
  static const routeSays = 'From ${InsSample.hospital} to ${InsSample.insurer}';
  static const policy = 'Policy';
  static const policyFrom = 'from Ba’s card';
  static const only = 'Only these five go to ${InsSample.insurer}. Nothing else of Ba’s.';
  static const route = '${InsSample.desk} sends it through NHCX, the national claims exchange.';
  static const send = 'Send to ${InsSample.insurer}';
  static const wrong = 'Something’s wrong';
  static const heldTitle = 'Held. Nothing has gone.';
  static const heldLine = 'We told ${InsSample.desk}. It comes back here for your yes once it’s fixed.';
  static const checkAgain = 'Check it again';

  static const waitingTitle = '${InsSample.insurer} is deciding';
  static const left = 'min left';
  static String due(String sent, String by) => 'Sent $sent · answer due by $by';
  static const hourTitle = 'An hour, by the rules';
  static const hourLine = 'IRDAI asks insurers to decide a cashless request within an hour.';
  static const sentTitle = 'What was sent';
  static const sentLines = [
    '${InsSample.who} · ${InsSample.hospital}',
    '${InsSample.estimate} estimate · ${InsSample.policy}',
  ];
  static const lands = 'Their answer lands here. ${InsSample.desk} sees it too.';

  static const yesTitle = 'Approved for cashless';
  static String answeredIn(int m) => 'Answered in $m minutes';
  static const ofEstimate = 'approved of the ${InsSample.estimate} estimate';
  static const inTheirWords = 'In ${InsSample.insurer}’s words';
  static const dischargeTitle = 'At discharge';
  static const dischargeLine = 'The final bill goes to ${InsSample.insurer}. IRDAI asks them to decide within 3 hours.';
  static const done = 'Done';

  static const lateTitle = 'Past the hour';
  static const since = 'min since it went';
  static const lateLine = '${InsSample.insurer} hasn’t answered. IRDAI asks for an answer within an hour.';
  static const chase = 'Ask Shalby’s desk to chase it';
  static const complain = 'Complain to ${InsSample.insurer}';
  static const chasedTitle = 'Shalby’s desk is chasing it';
  static String chasedLine(String at) => 'Asked at $at. Their answer still lands here.';
  static const complainTitle = 'Complain to ${InsSample.insurer}';
  static const complainSub = 'Their grievance team, then IRDAI';
  static const complainLine =
      'Their grievance team first. Not settled in 2 weeks? Bima Bharosa, IRDAI’s complaints site, comes next.';

  static const noTitle = 'Not approved for cashless';
  static const noCentre = 'Not cashless';
  static const canDo = 'What you can do';
  static const payBack = 'Pay now, claim it back';
  static const payBackSub = 'We gather the papers for the claim; you check each one';
  static const wrongNo = 'Think it’s wrong?';
  static const wrongNoSub = '${InsSample.insurer}’s grievance team first, then the Insurance Ombudsman';
}

String _hm(int h, int m) {
  final hh = h % 12 == 0 ? 12 : h % 12;
  return '$hh:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}

String _plus(int h, int m, int add) {
  final t = h * 60 + m + add;
  return _hm((t ~/ 60) % 24, t % 60);
}

/// INS1: one admission's cashless request, from your check to the insurer's answer.
class CashlessApproval extends StatefulWidget {
  const CashlessApproval({super.key, this.stage = Cashless.check, this.gone = 22});

  final Cashless stage;

  /// Minutes of the insurer's hour already gone (the atlas's held moment).
  final int gone;

  @override
  State<CashlessApproval> createState() => _CashlessApprovalState();
}

class _CashlessApprovalState extends State<CashlessApproval> with SingleTickerProviderStateMixin {
  late var _stage = widget.stage;
  late var _gone = widget.gone;
  var _sentH = InsSample.sentHour;
  var _sentM = InsSample.sentMinute;
  var _held = false;
  String? _chasedAt;
  var _complain = false;
  Timer? _minute;

  // the request's one trip, hospital to insurer, when you say yes
  late final _trip = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (_stage == Cashless.waiting) _tick();
  }

  void _tick() {
    _minute?.cancel();
    _minute = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() {
        _gone++;
        if (_gone >= 60) {
          _stage = Cashless.late;
          _minute?.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _minute?.cancel();
    _trip.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_trip.isAnimating) return;
    final now = DateTime.now();
    if (porcelainMotion(context)) await _trip.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _sentH = now.hour;
      _sentM = now.minute;
      _gone = 0;
      _stage = Cashless.waiting;
    });
    _tick();
  }

  void _chase() {
    final now = DateTime.now();
    setState(() => _chasedAt = _hm(now.hour, now.minute));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final band = _ThroughYou(Sample.ba);
    void done() => back(context);
    return AnimatedSwitcher(
      duration: porcelainMotion(context) ? PorcelainTimes.glide : Duration.zero,
      child: KeyedSubtree(
        key: ValueKey(_stage),
        child: switch (_stage) {
          Cashless.check => DetailScaffold(
            band: band,
            title: InsWords.checkTitle,
            onBack: done,
            sections: [
              const Txt.sub(InsWords.made, muted: true),
              _Request(trip: _trip),
              if (_held)
                InfoCard(
                  leading: IconCircle(glyph: RisoGlyph.clock, fill: c.lilac, print: c.lilacPrint),
                  title: InsWords.heldTitle,
                  lines: const [InsWords.heldLine],
                )
              else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RisoIcon(RisoGlyph.lock, size: 22, print: c.lilacPrint),
                    const SizedBox(width: 10),
                    const Expanded(child: Txt.sub(InsWords.only)),
                  ],
                ),
                const Txt.caption(InsWords.route),
                Center(
                  child: TextLink(label: InsWords.wrong, onPressed: () => setState(() => _held = true)),
                ),
              ],
            ],
            action: _held
                ? CapsuleButton(
                    label: InsWords.checkAgain,
                    tone: CapsuleTone.white,
                    large: true,
                    expand: true,
                    onPressed: () => setState(() => _held = false),
                  )
                : dock(InsWords.send, _send),
          ),
          Cashless.waiting => DetailScaffold(
            band: band,
            title: InsWords.waitingTitle,
            onBack: done,
            hero: Stacked([
              _Dial(
                gone: _gone,
                tone: _DialTone.waiting,
                semantics: '${60 - _gone} minutes left of the hour',
                centre: _Count('${60 - _gone}', InsWords.left),
              ),
              Txt.sub(
                InsWords.due(_hm(_sentH, _sentM), _plus(_sentH, _sentM, 60)),
                center: true,
                muted: true,
                tabular: true,
              ),
            ], gap: 14),
            sections: [
              InfoCard(
                leading: IconCircle(glyph: RisoGlyph.clock, kind: PorcelainKind.visit),
                title: InsWords.hourTitle,
                lines: const [InsWords.hourLine],
              ),
              InfoCard(
                leading: IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.visit),
                title: InsWords.sentTitle,
                lines: InsWords.sentLines,
              ),
              const Txt.caption(InsWords.lands),
            ],
          ),
          Cashless.approved => DetailScaffold(
            band: band,
            title: InsWords.yesTitle,
            onBack: done,
            hero: Stacked([
              _Dial(
                gone: 0,
                tone: _DialTone.yes,
                semantics: InsWords.answeredIn(41),
                centre: RisoIcon(RisoGlyph.check, size: 44, color: c.mintDeep, print: c.mintPrint),
              ),
              Txt.sub(InsWords.answeredIn(41), center: true, muted: true),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, child: Txt.display(InsSample.approved, tabular: true)),
              const Txt.sub(InsWords.ofEstimate, center: true, muted: true),
            ], gap: 8),
            sections: [
              Section(InsWords.inTheirWords, child: _Quote(InsSample.approvedNote)),
              InfoCard(
                leading: IconCircle(glyph: RisoGlyph.calendar, kind: PorcelainKind.visit),
                title: InsWords.dischargeTitle,
                lines: const [InsWords.dischargeLine],
              ),
            ],
            action: dock(InsWords.done, done),
          ),
          Cashless.late => DetailScaffold(
            band: band,
            title: InsWords.lateTitle,
            onBack: done,
            hero: Stacked([
              _Dial(
                gone: 0,
                tone: _DialTone.late,
                semantics: '74 ${InsWords.since}',
                centre: const _Count('74', InsWords.since),
              ),
              const Txt.sub(InsWords.lateLine, center: true, muted: true),
            ], gap: 14),
            sections: [
              if (_chasedAt case final at?)
                InfoCard(
                  leading: IconCircle(glyph: RisoGlyph.phone, kind: PorcelainKind.report),
                  title: InsWords.chasedTitle,
                  lines: [InsWords.chasedLine(at)],
                ),
              if (_complain)
                InfoCard(
                  leading: IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
                  title: InsWords.complainTitle,
                  lines: const [InsWords.complainLine],
                )
              else
                ListCard(
                  children: [
                    ListRow(
                      leading: IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
                      title: InsWords.complain,
                      subtitle: InsWords.complainSub,
                      onTap: () => setState(() => _complain = true),
                    ),
                  ],
                ),
            ],
            action: _chasedAt != null ? dock(InsWords.done, done) : dock(InsWords.chase, _chase),
          ),
          Cashless.refused => DetailScaffold(
            band: band,
            title: InsWords.noTitle,
            onBack: done,
            hero: Stacked([
              _Dial(
                gone: 0,
                tone: _DialTone.no,
                size: 200,
                semantics: InsWords.answeredIn(52),
                centre: _Count('', InsWords.noCentre),
              ),
              Txt.sub(InsWords.answeredIn(52), center: true, muted: true),
            ], gap: 10),
            sections: [
              Section(
                InsWords.inTheirWords,
                child: Stacked([_Quote(InsSample.refusedNote), const Txt.caption(InsSample.refusedClause)], gap: 8),
              ),
              Section(
                InsWords.canDo,
                child: ListCard(
                  children: [
                    ListRow(
                      leading: IconCircle(glyph: RisoGlyph.rupee, kind: PorcelainKind.visit),
                      title: InsWords.payBack,
                      subtitle: InsWords.payBackSub,
                      onTap: () => to(context, 'INS2'),
                    ),
                    ListRow(
                      leading: IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
                      title: InsWords.wrongNo,
                      subtitle: InsWords.wrongNoSub,
                    ),
                  ],
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}

/// "Ba is in your account · you act for them": the lilac band of someone you manage.
class _ThroughYou extends StatelessWidget {
  const _ThroughYou(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: double.infinity,
      color: c.lilac,
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
      child: Txt.label(InsWords.band(name), color: c.lilacDeep, bold: true),
    );
  }
}

/// The request as a ticket: a sky stub with what it asks for (the hospital's estimate, big) and where it goes, a torn
/// line with a notch at each side, then the four things that go with it, each as it was written. Your yes sends it:
/// the dot runs along the route to the insurer and the ticket slides off after it; then the page turns to their hour.
class _Request extends StatelessWidget {
  const _Request({required this.trip});

  final Animation<double> trip;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ticket = Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
        shadows: p.shadows.floatHero,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: c.sky,
            padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 18, PorcelainSpace.s5, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RisoIcon(RisoGlyph.ticket, size: 20, color: c.skyDeep, print: c.skyPrint),
                    const SizedBox(width: 8),
                    Expanded(child: Txt.label(InsWords.kind, color: c.skyDeep, bold: true)),
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Txt.display(InsSample.estimate, color: c.skyDeep, tabular: true),
                ),
                Txt.sub(InsWords.estimateIs, color: c.skyDeep),
                const SizedBox(height: 16),
                _Route(trip: trip),
              ],
            ),
          ),
          _Tear(ground: c.surface, line: c.hairlineStrong),
          const Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 4, PorcelainSpace.s5, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                _Fact(InsWords.who, InsSample.who),
                _Fact(InsWords.admitted, InsSample.admitted),
                _Fact(InsWords.wrote, InsSample.doctorWords),
                _Fact(InsWords.policy, InsSample.policy, after: InsWords.policyFrom),
              ],
            ),
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: trip,
      child: ticket,
      builder: (context, child) {
        // the dot runs first (the first 60%), then the ticket follows it off to the right
        final t = Curves.easeInCubic.transform(((trip.value - .55) / .45).clamp(0.0, 1.0));
        return Opacity(
          opacity: 1 - t,
          child: Transform.translate(
            offset: Offset(t * 120, -t * 12),
            child: Transform.rotate(angle: t * .06, child: child),
          ),
        );
      },
    );
  }
}

/// The torn line between the stub and the rest: a dashed line, a round notch cut at each side.
class _Tear extends StatelessWidget {
  const _Tear({required this.ground, required this.line});

  final Color ground;
  final Color line;

  @override
  Widget build(BuildContext context) => SizedBox(height: 28, child: CustomPaint(painter: _TearPainter(ground, line)));
}

class _TearPainter extends CustomPainter {
  _TearPainter(this.ground, this.line);

  final Color ground;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 11.0;
    final y = size.height / 2;
    final dash = Paint()
      ..color = line
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var x = r + 10; x < size.width - r - 10; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), dash);
    }
    final cut = Paint()..color = ground;
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = line;
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, y), r, cut);
      // the notch's edge, a hairline, so it shows on a white page too
      canvas.drawCircle(Offset(x, y), r, rim);
    }
  }

  @override
  bool shouldRepaint(_TearPainter old) => old.ground != ground || old.line != line;
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.after});

  final String label;
  final String value;
  final String? after;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [Txt.caption(label), Txt.row(value), if (after case final a?) Txt.caption(a)],
    ),
  );
}

/// From the hospital to the insurer on the stub: two names joined by a dotted line, a dot that runs along it once
/// when you say yes, the part it has travelled turning deep sky.
class _Route extends StatelessWidget {
  const _Route({required this.trip});

  final Animation<double> trip;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final name = PorcelainText.label.copyWith(color: c.skyDeep, fontWeight: FontWeight.w600);
    return Semantics(
      label: InsWords.routeSays,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          SizedBox(
            height: 14,
            child: RepaintBoundary(child: CustomPaint(painter: _RoutePainter(trip, c.skyPrint, c.skyDeep, c.card))),
          ),
          Row(
            children: [
              Expanded(child: Text(InsSample.hospital, style: name)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(InsSample.insurer, style: name, textAlign: TextAlign.end),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.trip, this.base, this.lit, this.dot) : super(repaint: trip);

  final Animation<double> trip;
  final Color base;
  final Color lit;
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeInOutCubic.transform((trip.value / .6).clamp(0.0, 1.0));
    final y = size.height / 2;
    const end = 6.0;
    final span = size.width - 2 * end;
    for (var x = end; x <= size.width - end; x += 8) {
      canvas.drawCircle(Offset(x, y), 1.8, Paint()..color = (x - end) / span <= t ? lit : base);
    }
    // the two ends: the hospital and the insurer
    for (final x in [end, size.width - end]) {
      canvas.drawCircle(Offset(x, y), end, Paint()..color = lit);
    }
    // the request, a white dot ringed in deep sky
    final at = Offset(end + span * t, y);
    canvas.drawCircle(at, 6.5, Paint()..color = dot);
    canvas.drawCircle(
      at,
      6.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = lit,
    );
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.base != base || old.lit != lit || old.dot != dot;
}

enum _DialTone { waiting, yes, late, no }

/// The insurer's hour: sixty minute ticks round a white disc. Gone minutes light in the tone's deep colour with their
/// pastel print a hair offset (riso); the minute it's in carries the Now dot. Answered, every tick turns its colour.
class _Dial extends StatelessWidget {
  const _Dial({required this.gone, required this.tone, required this.centre, required this.semantics, this.size});

  final int gone;
  final _DialTone tone;
  final Widget centre;
  final String semantics;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final (lit, print) = switch (tone) {
      _DialTone.waiting => (c.skyDeep, c.skyPrint),
      _DialTone.yes => (c.mintDeep, c.mintPrint),
      _DialTone.late => (c.warningDeep, c.warning),
      _DialTone.no => (c.muted, c.stack2),
    };
    return LayoutBuilder(
      builder: (context, box) {
        final d = math.min(box.maxWidth, size ?? 248);
        final r = d / 2 - 14;
        final a = -math.pi / 2 + (gone.clamp(0, 59) + .5) * 2 * math.pi / 60;
        final disc = d * .62;
        return Center(
          child: Semantics(
            label: semantics,
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: d,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  RepaintBoundary(
                    child: CustomPaint(
                      size: Size.square(d),
                      painter: _HourTicks(gone: gone, base: c.hairlineStrong, lit: lit, print: print),
                    ),
                  ),
                  Container(
                    width: disc,
                    height: disc,
                    decoration: ShapeDecoration(
                      shape: const CircleBorder(),
                      color: c.card,
                      shadows: p.shadows.floatOrb,
                    ),
                    alignment: Alignment.center,
                    padding: EdgeInsets.all(disc * .12),
                    child: FittedBox(fit: BoxFit.scaleDown, child: centre),
                  ),
                  if (tone == _DialTone.waiting)
                    Positioned(
                      left: d / 2 + math.cos(a) * (r + 13) - 3.5,
                      top: d / 2 + math.sin(a) * (r + 13) - 3.5,
                      child: const RepaintBoundary(child: NowDot()),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HourTicks extends CustomPainter {
  _HourTicks({required this.gone, required this.base, required this.lit, required this.print});

  final int gone;
  final Color base;
  final Color lit;
  final Color print;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.width / 2 - 14;
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4;
    for (var i = 0; i < 60; i++) {
      final a = -math.pi / 2 + (i + .5) * 2 * math.pi / 60;
      final dir = Offset(math.cos(a), math.sin(a));
      final on = i >= gone;
      // every fifth minute a little longer, like a watch's dial
      final len = (on ? 14.0 : 8.0) + (i % 5 == 4 ? 3 : 0);
      if (on) {
        canvas.drawLine(
          centre + dir * (r - len / 2) + const Offset(1.6, 1.6),
          centre + dir * (r + len / 2) + const Offset(1.6, 1.6),
          pen..color = print,
        );
      }
      canvas.drawLine(centre + dir * (r - len / 2), centre + dir * (r + len / 2), pen..color = on ? lit : base);
    }
  }

  @override
  bool shouldRepaint(_HourTicks old) => old.gone != gone || old.base != base || old.lit != lit || old.print != print;
}

/// A big number over what it counts, in the dial's middle.
class _Count extends StatelessWidget {
  const _Count(this.number, this.what);

  final String number;
  final String what;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [if (number.isNotEmpty) Txt.display(number, tabular: true), Txt.label(what, muted: true, center: true)],
  );
}

/// Someone else's words, quoted, on a soft card.
class _Quote extends StatelessWidget {
  const _Quote(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Txt.row(words),
    );
  }
}
