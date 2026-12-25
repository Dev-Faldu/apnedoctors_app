// Insurance (plan Part 4; deep 09, INS1–INS4; look 6d, insurance in sky). Built one screen at a time.
//
// INS2, your claim in progress (below INS1): the claim is a pack. A sky wallet with the six papers the insurer asks for
// as tabs behind it; each one found rises into it and the count goes up, a missing one waits as a dashed place. The
// agent finds them (the hospital's through ApneDoctors OS, Ba's records, her plan, her card) and asks the hospital or you for
// what's missing. Three yeses, never skipped: the papers, the form (every line ticked against the paper it came from,
// the amount exactly the bill's), then the send (through NHCX, or a pack you send yourself where NHCX can't take it).
//
// INS3, claim status (below INS2): the claim's journey as one line of stops, each with its time and where the news came
// from (you, NHCX, the insurer), the stop now with the Now dot. The insurer's date hangs on a tear-off calendar page:
// expected, may move, was due, paid or decided. Anything cut or refused is in the insurer's words, with the clause they
// cite; anything to the insurer is a draft that goes only with your yes.
//
// INS4, the insurer asks for something (below INS3): their question big, in their words, with when and through what.
// Under it Ba's reply, written for your yes, as a letter with the papers it needs clipped on: one found in Ba's
// records at once, the other asked of the hospital through ApneDoctors OS while you were away (or, where the hospital isn't on
// ApneDoctors OS, their desk asked by you or the pages added by you). Each paper says what it is in plain words and where it
// came from, and opens as printed. The words are yours to change; nothing sends mid-change, and nothing sends at all
// without your yes. Sent, the letter is stamped.
//
// INS1, cashless approval: at admission the request is made from the admission details (the hospital's record, the
// doctor's own words, the estimate, the policy on your card). You see exactly what goes and to whom, and nothing goes
// without your yes. Sent, the insurer's hour is drawn as a dial of sixty minute ticks that light as the minutes pass,
// the Now dot on the minute it's in: IRDAI's master circular on health insurance (2024) asks insurers to decide a
// cashless request within an hour, and the final bill at discharge within three. Then their answer, in their words.
//
// It needs a hospital admission (ApneDoctors OS, or a hospital that sends FHIR documents) and ApneDoctors registered on NHCX,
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
  _e('INS2', 'Your claim: the papers being gathered', (c) => const ClaimInProgress()),
  _e('INS2-in', 'Your claim: all six papers in', (c) => const ClaimInProgress(stage: Claim.papersIn)),
  _e('INS2-form', 'Your claim: the form, line by line', (c) => const ClaimInProgress(stage: Claim.form)),
  _e('INS2-send', 'Your claim: send through NHCX', (c) => const ClaimInProgress(stage: Claim.send)),
  _e('INS2-pack', 'Your claim: the insurer’s own route', (c) => const ClaimInProgress(stage: Claim.pack)),
  _e('INS2-sent', 'Your claim: filed', (c) => const ClaimInProgress(stage: Claim.sent)),
  _e('INS2-two', 'Your claim: two policies', (c) => const ClaimInProgress(stage: Claim.two)),
  _e('INS3', 'Claim status: being decided', (c) => const ClaimStatus()),
  _e('INS3-asked', 'Claim status: the insurer asked for a paper', (c) => const ClaimStatus(now: ClaimNow.asked)),
  _e('INS3-late', 'Claim status: past the insurer’s date', (c) => const ClaimStatus(now: ClaimNow.late)),
  _e('INS3-paid', 'Claim status: paid in full', (c) => const ClaimStatus(now: ClaimNow.paid)),
  _e('INS3-cut', 'Claim status: paid, less what they cut', (c) => const ClaimStatus(now: ClaimNow.cut)),
  _e('INS3-no', 'Claim status: not paid', (c) => const ClaimStatus(now: ClaimNow.refused)),
  _e('INS4', 'The insurer asks: finding the papers', (c) => const InsurerAsks()),
  _e('INS4-ready', 'The insurer asks: the reply ready for your yes', (c) => const InsurerAsks(reply: Reply.ready)),
  _e('INS4-desk', 'The insurer asks: a paper only the hospital has', (c) => const InsurerAsks(reply: Reply.desk)),
  _e('INS4-sent', 'The insurer asks: the reply sent', (c) => const InsurerAsks(reply: Reply.sent)),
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
  static const refusedNote =
      '“The papers sent don’t yet confirm the planned procedure. The claim may be filed for reimbursement after '
      'discharge, with the full papers.”';
  static const refusedClause = 'Policy clause 7.3, claims by reimbursement, as they cite it';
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

// ------------------------------------------------------------------------------------------------------------- INS2

/// Where a claim stands: the papers gathered, your yes to them, the form checked line by line, then sent (through NHCX,
/// or a pack you send), and filed. [two] asks which of two policies goes first (INS-03).
enum Claim { gathering, papersIn, form, send, pack, sent, two }

/// One paper the insurer asks for: what it is, where it came from, and what it says as printed.
class ClaimPaper {
  const ClaimPaper(this.name, this.glyph, this.from, this.says);

  final String name;
  final RisoGlyph glyph;
  final String from;
  final List<String> says;
}

/// The sample claim: Ba's knee operation at Shalby, paid at discharge and claimed back (INS1-no led here).
abstract final class ClaimSample {
  static const bill = '₹2,86,400';
  static const inHospital = '18 Dec, 9:40 am to 21 Dec, 11:00 am';
  static const number = 'CLM-2612-0938';
  static const sentAt = '11:02 am';
  static const policy = InsSample.policy;
  static const second = 'ICICI Lombard';
  static const secondPolicy = 'ICICI Lombard ••••2209';
  static const coverFirst = '₹3,60,000';
  static const coverSecond = '₹2,00,000';

  /// The paper that the hospital is asked for, and the one only you have.
  static const fromDesk = 1;
  static const fromYou = 4;

  static const papers = [
    ClaimPaper('Discharge summary', RisoGlyph.records, 'From Shalby, through ApneDoctors OS · 3 pages', [
      'Shalby Hospital · Discharge summary',
      '${Sample.baFull}, 74 · 18 to 21 Dec',
      InsSample.doctorWords,
    ]),
    ClaimPaper('Final bill and receipts', RisoGlyph.rupee, 'From Shalby, through ApneDoctors OS · 6 pages', [
      'Shalby Hospital · Final bill',
      'Total $bill · paid 21 Dec',
    ]),
    ClaimPaper('Reports', RisoGlyph.tube, 'From Ba’s records · 4 papers', [
      'X-ray, right knee · 16 Dec',
      'Blood tests · 17 Dec',
    ]),
    ClaimPaper('Prescriptions', RisoGlyph.capsule, '${InsSample.doctor}’s, from Ba’s plan', [
      'Signed 21 Dec · 3 medicines, as he wrote them',
    ]),
    ClaimPaper('Ba’s ID', RisoGlyph.lock, 'A photo of the front, from you', ['The name and photo side only']),
    ClaimPaper('The policy', RisoGlyph.ticket, 'From Ba’s card · $policy', ['$policy · Ba insured']),
  ];
}

abstract final class ClaimWords {
  static const gatherTitle = 'Getting Ba’s claim ready';
  static String gatherLede(String ins) =>
      '$ins asks for six papers. We’re finding them in Ba’s records and from Shalby. You check each one.';
  static const inTitle = 'All six papers are in';
  static const inLede = 'Tap one to see what it says. Then say yes.';
  static String packLabel(String ins) => 'BA’S CLAIM · ${ins.toUpperCase()}';
  static String ofSix(int n) => '$n of 6';
  static const papersIn = 'papers in';
  static const steps = ['Papers', 'The form', 'Send'];
  static const askedDesk = 'Asked Shalby’s desk at 10:40';
  static const waiting = 'Waiting';
  static const justNow = 'From Shalby, through ApneDoctors OS · just now';
  static const idNeeded = 'Only you have it. A photo of the front.';
  static const add = 'Add';
  static const addedNow = 'Added by you, just now';
  static const found = 'Found';
  static const asPrinted = 'As printed';
  static String onlyFor(String ins) => 'Each paper goes only to $ins, and only for this claim.';
  static const yesWhenAll = 'Your yes comes once all six are in.';
  static const papersRight = 'These are right';

  static const formTitle = 'Check the form, line by line';
  static const formLede = 'Filled from the six papers. Tick each line that matches them.';
  static String formLabel(String ins) => 'CLAIM FORM · ${ins.toUpperCase()}';
  static String checked(int n, int of) => '$n of $of checked';
  static const neverDifferent = 'The amount is the bill’s, exactly. We never claim a different amount.';
  static String balance(String ins) => 'Then $ins, for what’s left.';
  static const formRight = 'The form is right';

  static String sendTitle(String ins) => 'Send Ba’s claim to $ins?';
  static const sendLede = 'The form and the six papers. Nothing else of Ba’s.';
  static const filed = 'Filed';
  static const ready = 'Ready';
  static const sealed = 'the form and 6 papers, sealed';
  static const throughNhcx = 'Through NHCX';
  static String nhcxLine(String ins) =>
      'NHCX is the national claims exchange. $ins gets it at once, and each step is kept in Ba’s claim.';
  static String sendIt(String ins) => 'Send to $ins';

  static String packTitle(String ins) => 'Send it on $ins’s own route';
  static const packLede = 'Where NHCX can’t take a claim yet, it goes as one pack that you send.';
  static const packFile = 'One PDF · the form and 6 papers';
  static String packTo(String ins) => 'To $ins’s claims desk, from you';
  static const sharePack = 'Share the pack';
  static String sharedAt(String t) => 'Shared at $t. Tell us once it’s sent.';
  static const sharedTitle = 'Shared';
  static const iSent = 'I’ve sent it';

  static String sentTitle(String ins) => 'Ba’s claim is with $ins';
  static const claimNo = 'Claim ${ClaimSample.number}';
  static String sentVia(String t) => 'Sent $t through NHCX';
  static String sentByYou(String t) => 'Sent by you at $t';
  static const nextTitle = 'What happens next';
  static String nextLine(String ins) =>
      '$ins checks the papers. Their expected date and their answer land in Ba’s claim.';
  static const follow = 'Follow Ba’s claim';
  static String followSub(String ins) => 'Live, with $ins’s expected date';
  static const asks = 'If they ask for something, we find the paper and draft a reply for your yes.';

  static const twoTitle = 'Ba has two policies. Which goes first?';
  static const twoLede = 'Your choice. The second gets the same papers and claims only what the first didn’t pay.';
  static const firstSub = 'Ba’s own · cover left ${ClaimSample.coverFirst}, as you entered it';
  static const secondSub =
      'Papa’s office policy, Ba covered as his mother · cover left ${ClaimSample.coverSecond}, as you entered it';
  static const pickOne = 'Pick one';
  static String first(String ins) => '$ins first';
}

/// INS2: one claim, from the papers gathered to filed.
class ClaimInProgress extends StatefulWidget {
  const ClaimInProgress({super.key, this.stage = Claim.gathering});

  final Claim stage;

  @override
  State<ClaimInProgress> createState() => _ClaimInProgressState();
}

class _ClaimInProgressState extends State<ClaimInProgress> with SingleTickerProviderStateMixin {
  late Claim _stage = widget.stage;
  late bool _billIn = widget.stage != Claim.gathering;
  late bool _idIn = widget.stage != Claim.gathering;
  bool _billJust = false;
  bool _idJust = false;

  /// The papers opened to read, and the form's lines ticked.
  final _open = <int>{};
  final _ticked = <int>{};

  /// Two policies (INS-03): the one picked to go first, and the other for the balance.
  String? _pick;
  String _insurer = InsSample.insurer;
  String? _second;

  String? _sharedAt;
  late String _sentAt = ClaimSample.sentAt;
  bool _byYou = false;

  Timer? _desk;

  // the sealed pack's one trip, from you to the insurer, when you say yes
  late final _trip = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    // Shalby's desk answers while you look (in the real app, when ApneDoctors OS sends the bill)
    if (_stage == Claim.gathering) {
      _desk = Timer(const Duration(seconds: 4), () {
        if (!mounted) return;
        setState(() {
          _billIn = true;
          _billJust = true;
        });
      });
    }
  }

  @override
  void dispose() {
    _desk?.cancel();
    _trip.dispose();
    super.dispose();
  }

  bool _found(int i) => switch (i) {
    ClaimSample.fromDesk => _billIn,
    ClaimSample.fromYou => _idIn,
    _ => true,
  };

  List<bool> get _all => [for (var i = 0; i < ClaimSample.papers.length; i++) _found(i)];

  int get _count => _all.where((f) => f).length;

  List<(String, String, String)> get _lines => [
    ('Patient', InsSample.who, 'from the policy'),
    ('Policy', _insurer == InsSample.insurer ? ClaimSample.policy : ClaimSample.secondPolicy, 'from Ba’s card'),
    ('Hospital', 'Shalby Hospital, Ahmedabad', 'from the discharge summary'),
    ('In hospital', ClaimSample.inHospital, 'from the discharge summary'),
    ('${InsSample.doctor} wrote', InsSample.doctorWords, 'from the discharge summary, as written'),
    ('Amount claimed', ClaimSample.bill, 'the final bill’s total, exactly'),
  ];

  String _now() {
    final n = DateTime.now();
    return _hm(n.hour, n.minute);
  }

  void _go(Claim to) => setState(() => _stage = to);

  Future<void> _send() async {
    if (_trip.isAnimating) return;
    if (porcelainMotion(context)) await _trip.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _sentAt = _now();
      _byYou = false;
      _stage = Claim.sent;
    });
  }

  @override
  Widget build(BuildContext context) {
    final band = _ThroughYou(Sample.ba);
    final ins = _insurer;
    void done() => back(context);
    final glyphs = [for (final p in ClaimSample.papers) p.glyph];
    final sealedPack = _Pack(
      glyphs: glyphs,
      found: const [true, true, true, true, true, true],
      label: ClaimWords.packLabel(ins),
      big: ClaimWords.ready,
      small: ClaimWords.sealed,
      sealed: true,
      trip: _trip,
    );
    return AnimatedSwitcher(
      duration: porcelainMotion(context) ? PorcelainTimes.glide : Duration.zero,
      child: KeyedSubtree(
        key: ValueKey(_stage),
        child: switch (_stage) {
          Claim.gathering || Claim.papersIn => _papers(band, ins, glyphs, done),
          Claim.form => DetailScaffold(
            band: band,
            title: ClaimWords.formTitle,
            onBack: () => _go(Claim.papersIn),
            sections: [
              const Txt.sub(ClaimWords.formLede, muted: true),
              const _Steps(current: 1),
              _ClaimForm(
                label: ClaimWords.formLabel(ins),
                lines: _lines,
                ticked: _ticked,
                onTick: (i) => setState(() => _ticked.contains(i) ? _ticked.remove(i) : _ticked.add(i)),
              ),
              if (_second case final s?) Txt.sub(ClaimWords.balance(s), muted: true),
              const Txt.caption(ClaimWords.neverDifferent),
            ],
            action: dock(ClaimWords.formRight, _ticked.length == _lines.length ? () => _go(Claim.send) : null),
          ),
          Claim.send => DetailScaffold(
            band: band,
            title: ClaimWords.sendTitle(ins),
            onBack: () => _go(Claim.form),
            sections: [
              const Txt.sub(ClaimWords.sendLede, muted: true),
              const _Steps(current: 2),
              sealedPack,
              Builder(
                builder: (context) => Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: KindPill(
                    label: ClaimWords.throughNhcx,
                    palette: PorcelainKind.visit.palette(Porcelain.of(context).colors),
                  ),
                ),
              ),
              Txt.caption(ClaimWords.nhcxLine(ins)),
            ],
            action: dock(ClaimWords.sendIt(ins), _send),
          ),
          Claim.pack => DetailScaffold(
            band: band,
            title: ClaimWords.packTitle(ins),
            onBack: () => _go(Claim.form),
            sections: [
              const Txt.sub(ClaimWords.packLede, muted: true),
              const _Steps(current: 2),
              sealedPack,
              InfoCard(
                leading: IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.visit),
                title: ClaimWords.packFile,
                lines: [ClaimWords.packTo(ins)],
              ),
              if (_sharedAt case final t?)
                InfoCard(
                  leading: IconCircle(glyph: RisoGlyph.check, kind: PorcelainKind.report),
                  title: ClaimWords.sharedTitle,
                  lines: [ClaimWords.sharedAt(t)],
                ),
            ],
            // the real app opens the phone's share sheet with the PDF; the atlas only notes the moment
            action: _sharedAt == null
                ? dock(ClaimWords.sharePack, () => setState(() => _sharedAt = _now()))
                : dock(
                    ClaimWords.iSent,
                    () => setState(() {
                      _sentAt = _now();
                      _byYou = true;
                      _stage = Claim.sent;
                    }),
                  ),
          ),
          Claim.sent => DetailScaffold(
            band: band,
            title: ClaimWords.sentTitle(ins),
            onBack: done,
            sections: [
              const _Steps(current: 3),
              _Pack(
                glyphs: glyphs,
                found: const [true, true, true, true, true, true],
                label: ClaimWords.packLabel(ins),
                big: ClaimWords.filed,
                small: ClaimWords.claimNo,
                sealed: true,
                filed: true,
              ),
              Txt.sub(_byYou ? ClaimWords.sentByYou(_sentAt) : ClaimWords.sentVia(_sentAt), muted: true, tabular: true),
              InfoCard(
                leading: IconCircle(glyph: RisoGlyph.clock, kind: PorcelainKind.visit),
                title: ClaimWords.nextTitle,
                lines: [ClaimWords.nextLine(ins)],
              ),
              ListCard(
                children: [
                  ListRow(
                    leading: IconCircle(glyph: RisoGlyph.search, kind: PorcelainKind.visit),
                    title: ClaimWords.follow,
                    subtitle: ClaimWords.followSub(ins),
                    onTap: () => to(context, 'INS3'),
                  ),
                ],
              ),
              const Txt.caption(ClaimWords.asks),
            ],
            action: dock(InsWords.done, done),
          ),
          Claim.two => DetailScaffold(
            band: band,
            title: ClaimWords.twoTitle,
            onBack: done,
            sections: [
              const Txt.sub(ClaimWords.twoLede, muted: true),
              ListCard(
                children: [
                  for (final (name, policy, sub) in [
                    (InsSample.insurer, ClaimSample.policy, ClaimWords.firstSub),
                    (ClaimSample.second, ClaimSample.secondPolicy, ClaimWords.secondSub),
                  ])
                    _PickRow(
                      title: policy,
                      subtitle: sub,
                      picked: _pick == name,
                      onTap: () => setState(() => _pick = name),
                    ),
                ],
              ),
            ],
            action: dock(
              _pick == null ? ClaimWords.pickOne : ClaimWords.first(_pick!),
              _pick == null
                  ? null
                  : () => setState(() {
                      _insurer = _pick!;
                      _second = _pick == InsSample.insurer ? ClaimSample.second : InsSample.insurer;
                      _stage = Claim.form;
                    }),
            ),
          ),
        },
      ),
    );
  }

  Widget _papers(Widget band, String ins, List<RisoGlyph> glyphs, VoidCallback done) {
    final c = Porcelain.of(context).colors;
    final all = _count == ClaimSample.papers.length;
    return DetailScaffold(
      band: band,
      title: all ? ClaimWords.inTitle : ClaimWords.gatherTitle,
      onBack: done,
      sections: [
        Txt.sub(all ? ClaimWords.inLede : ClaimWords.gatherLede(ins), muted: true),
        _Pack(
          glyphs: glyphs,
          found: _all,
          label: ClaimWords.packLabel(ins),
          big: ClaimWords.ofSix(_count),
          small: '${ClaimWords.papersIn} · ${ClaimSample.bill}, the final bill',
        ),
        const _Steps(current: 0),
        ListCard(children: [for (var i = 0; i < ClaimSample.papers.length; i++) _paperRow(c, i)]),
        Txt.caption(all ? ClaimWords.onlyFor(ins) : ClaimWords.yesWhenAll),
      ],
      action: dock(ClaimWords.papersRight, all ? () => _go(Claim.form) : null),
    );
  }

  Widget _paperRow(PorcelainColors c, int i) {
    final p = ClaimSample.papers[i];
    final found = _found(i);
    final waitingDesk = i == ClaimSample.fromDesk && !found;
    final needsYou = i == ClaimSample.fromYou && !found;
    final just = (i == ClaimSample.fromDesk && _billJust) || (i == ClaimSample.fromYou && _idJust);
    final sub = switch (i) {
      _ when waitingDesk => ClaimWords.askedDesk,
      _ when needsYou => ClaimWords.idNeeded,
      ClaimSample.fromDesk when _billJust => ClaimWords.justNow,
      ClaimSample.fromYou when _idJust => ClaimWords.addedNow,
      _ => p.from,
    };
    final Widget trailing = switch ((waitingDesk, needsYou)) {
      (true, _) => const Txt.caption(ClaimWords.waiting),
      (_, true) => CapsuleButton(
        label: ClaimWords.add,
        tone: CapsuleTone.white,
        // the real app opens the camera or a photo you took; the atlas takes it as added
        onPressed: () => setState(() {
          _idIn = true;
          _idJust = true;
        }),
      ),
      _ => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (just) ...[const NewDot(), const SizedBox(width: 8)],
          const _Tick(),
        ],
      ),
    };
    return ListRow(
      leading: IconCircle(glyph: p.glyph, print: c.skyPrint),
      title: p.name,
      subtitle: sub,
      live: waitingDesk,
      chevron: false,
      trailing: trailing,
      below: found && _open.contains(i) ? _Peek(p.says) : null,
      onTap: found ? () => setState(() => _open.contains(i) ? _open.remove(i) : _open.add(i)) : null,
    );
  }
}

/// A paper found: a mint circle with a check.
class _Tick extends StatelessWidget {
  const _Tick();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      label: ClaimWords.found,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.check, size: 16, color: c.mintDeep, printed: false),
      ),
    );
  }
}

/// What a paper says, as printed, opened under its row.
class _Peek extends StatelessWidget {
  const _Peek(this.says);

  final List<String> says;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          Txt.caption(ClaimWords.asPrinted.toUpperCase(), bold: true),
          for (final l in says) Txt.label(l, color: c.ink),
        ],
      ),
    );
  }
}

/// The three yeses, as beads on a line: the papers, the form, the send. Done ones mint with a check, the one now in
/// ink, the rest a ring.
class _Steps extends StatelessWidget {
  const _Steps({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    const names = ClaimWords.steps;
    final said = current >= names.length
        ? 'All three steps done'
        : 'Step ${current + 1} of ${names.length}: ${names[current]}';
    return Semantics(
      label: said,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < names.length; i++)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: 26,
                    child: Row(
                      children: [
                        Expanded(
                          child: i == 0
                              ? const SizedBox()
                              : Container(height: 1.5, color: i <= current ? c.ink : c.hairlineStrong),
                        ),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < current ? c.mint : (i == current ? c.ink : c.card),
                            border: i > current ? Border.all(color: c.hairlineStrong, width: 1.5) : null,
                          ),
                          alignment: Alignment.center,
                          child: i < current
                              ? RisoIcon(RisoGlyph.check, size: 14, color: c.mintDeep, printed: false)
                              : Text(
                                  '${i + 1}',
                                  style: PorcelainText.caption.copyWith(
                                    color: i == current ? c.inkOn : c.muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                        Expanded(
                          child: i == names.length - 1
                              ? const SizedBox()
                              : Container(height: 1.5, color: i < current ? c.ink : c.hairlineStrong),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Txt.label(names[i], center: true, color: i <= current ? c.ink : c.muted, bold: i == current),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The claim as a pack: a sky wallet holding the papers, each a small sheet standing up behind it with its riso mark;
/// a paper found rises into place, one still to come waits as a dashed outline. Sealed, the wallet turns mint and the
/// papers tuck down into it; on your yes it travels off to the insurer.
class _Pack extends StatelessWidget {
  const _Pack({
    required this.glyphs,
    required this.found,
    required this.label,
    required this.big,
    required this.small,
    this.sealed = false,
    this.filed = false,
    this.trip,
  });

  final List<RisoGlyph> glyphs;
  final List<bool> found;
  final String label;
  final String big;
  final String small;
  final bool sealed;

  /// With the insurer: the wallet turns mint.
  final bool filed;
  final Animation<double>? trip;

  static const _tabH = 96.0;
  static const _lift = 46.0;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final (fill, deep, ink) = filed ? (c.mint, c.mintDeep, c.mintPrint) : (c.sky, c.skyDeep, c.skyPrint);
    final pocket = Container(
      decoration: ShapeDecoration(
        color: fill,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
        shadows: p.shadows.floatHero,
      ),
      padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 18, PorcelainSpace.s5, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RisoIcon(filed ? RisoGlyph.check : RisoGlyph.records, size: 20, color: deep, print: ink),
              const SizedBox(width: 8),
              Expanded(child: Txt.label(label, color: deep, bold: true)),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Txt.display(big, color: deep, tabular: true),
          ),
          Txt.sub(small, color: deep, tabular: true),
        ],
      ),
    );
    final n = found.where((f) => f).length;
    final body = Semantics(
      label: '$label: ${sealed ? '$big, $small' : '$n of ${found.length} papers in'}',
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _tabH,
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final tw = math.min(80.0, w / 4.6);
                final step = (w - 36 - tw) / (glyphs.length - 1);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < glyphs.length; i++)
                      Positioned(
                        left: 18 + i * step,
                        // a pack, not a row: every other paper stands a little lower
                        top: i.isOdd ? 9 : 0,
                        width: tw,
                        height: _tabH,
                        child: _Tab(
                          glyph: glyphs[i],
                          found: found[i],
                          sealed: sealed,
                          index: i,
                          tilt: (i.isEven ? -1 : 1) * (.06 + .02 * (i % 3)),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: _lift),
            child: pocket,
          ),
        ],
      ),
    );
    final t = trip;
    if (t == null) return body;
    return AnimatedBuilder(
      animation: t,
      child: body,
      builder: (context, child) {
        final k = Curves.easeInCubic.transform(t.value);
        return Opacity(
          opacity: 1 - k,
          child: Transform.translate(
            offset: Offset(k * 140, -k * 16),
            child: Transform.rotate(angle: k * .07, child: child),
          ),
        );
      },
    );
  }
}

/// One paper standing up behind the wallet: a small white sheet with its riso mark and two faint lines of print; or,
/// not found yet, a dashed outline sitting low.
class _Tab extends StatelessWidget {
  const _Tab({required this.glyph, required this.found, required this.sealed, required this.index, required this.tilt});

  final RisoGlyph glyph;
  final bool found;
  final bool sealed;
  final int index;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final motion = porcelainMotion(context);
    final Widget sheet = found
        ? Container(
            decoration: ShapeDecoration(
              color: c.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                side: BorderSide(color: c.hairline),
              ),
              shadows: p.shadows.floatChrome,
            ),
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Column(
              spacing: 6,
              children: [
                RisoIcon(glyph, size: 22, print: c.skyPrint),
                for (final f in [.7, .5])
                  FractionallySizedBox(
                    widthFactor: f,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(color: c.hairlineStrong, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
              ],
            ),
          )
        : CustomPaint(painter: _DashedSheet(c.hairlineStrong));
    // found papers stand up; still to come they sit low; sealed, they tuck into the wallet
    final end = !found ? .5 : (sealed ? .55 : 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: motion ? 0 : end, end: end),
      duration: motion ? Duration(milliseconds: 520 + index * 70) : Duration.zero,
      curve: Curves.easeOutBack,
      child: sheet,
      builder: (context, v, child) => Transform.translate(
        offset: Offset(0, (1 - v) * 34),
        child: Transform.rotate(angle: tilt * v.clamp(0, 1), child: child),
      ),
    );
  }
}

class _DashedSheet extends CustomPainter {
  _DashedSheet(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(PorcelainRadius.chip)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSheet old) => old.color != color;
}

/// The claim form, filled from the papers: each line with the paper it came from and a circle you tick once it
/// matches. The amount is the bill's, exactly.
class _ClaimForm extends StatelessWidget {
  const _ClaimForm({required this.label, required this.lines, required this.ticked, required this.onTick});

  final String label;
  final List<(String, String, String)> lines;
  final Set<int> ticked;
  final ValueChanged<int> onTick;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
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
            padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 14, PorcelainSpace.s5, 14),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Txt.label(label, color: c.skyDeep, bold: true),
                Txt.label(ClaimWords.checked(ticked.length, lines.length), color: c.skyDeep, tabular: true),
              ],
            ),
          ),
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.only(left: 64), color: c.hairline),
            _FormLine(
              label: lines[i].$1,
              value: lines[i].$2,
              from: lines[i].$3,
              big: i == lines.length - 1,
              ticked: ticked.contains(i),
              onTap: () => onTick(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _FormLine extends StatelessWidget {
  const _FormLine({
    required this.label,
    required this.value,
    required this.from,
    required this.big,
    required this.ticked,
    required this.onTap,
  });

  final String label;
  final String value;
  final String from;
  final bool big;
  final bool ticked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : Duration.zero;
    return MergeSemantics(
      child: Semantics(
        checked: ticked,
        child: Pressable(
          onTap: onTap,
          semanticLabel: '$label: $value, $from',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(PorcelainSpace.s4, 14, PorcelainSpace.s5, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: quick,
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ticked ? c.mint : c.card,
                    border: Border.all(color: ticked ? c.mint : c.hairlineStrong, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: AnimatedOpacity(
                    duration: quick,
                    opacity: ticked ? 1 : 0,
                    child: RisoIcon(RisoGlyph.check, size: 16, color: c.mintDeep, printed: false),
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Txt.caption(label),
                      if (big) Txt.title(value, tabular: true) else Txt.row(value),
                      Txt.caption(from),
                    ],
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

/// One policy to choose (INS-03): nothing chosen until you choose.
class _PickRow extends StatelessWidget {
  const _PickRow({required this.title, required this.subtitle, required this.picked, required this.onTap});

  final String title;
  final String subtitle;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return MergeSemantics(
      child: Semantics(
        selected: picked,
        inMutuallyExclusiveGroup: true,
        child: ListRow(
          leading: IconCircle(glyph: RisoGlyph.ticket, kind: PorcelainKind.visit),
          title: title,
          subtitle: subtitle,
          chevron: false,
          onTap: onTap,
          trailing: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: picked ? c.ink : c.card,
              border: Border.all(color: picked ? c.ink : c.hairlineStrong, width: 1.5),
            ),
            alignment: Alignment.center,
            child: picked ? RisoIcon(RisoGlyph.check, size: 14, color: c.inkOn, printed: false) : null,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- INS3

/// Where Ba's filed claim stands: being decided, the insurer asked for a paper (INS4 answers it), past their date,
/// paid in full, paid less what they cut, or not paid (INS-02).
enum ClaimNow { deciding, asked, late, paid, cut, refused }

/// One stop on the claim's line, and how it's drawn.
enum _Stop { done, now, asked, late, next, paid, quiet }

abstract final class StatusSample {
  static const expected = 8;
  static const decided = 6;
  static const month = 'JAN 2027';
  static const paid = '₹2,74,150';
  static const less = '₹12,250';
  static const account = '••••3310';
  static const reference = 'N0062601451188';
  static const askedAt = '28 Dec, 3:15 pm';
  static const question =
      '“Please send the indoor case papers for the stay of 18 to 21 Dec, and the first consultation paper for the knee.”';
  static const cuts = [
    ('Non-payable items: gloves, masks, the admission kit', '₹4,250'),
    ('Room rent above the policy’s limit; charges linked to it reduced in proportion', '₹8,000'),
  ];
  static const cutClause = 'Clause 5.4 and the non-payable list, as they cite them';
  static const refusal =
      '“Claim not payable: facts material to the risk were not disclosed when the policy was taken.”';
  static const refusalClause = 'Policy clause 9.1, as they cite it';
}

abstract final class StatusWords {
  static String title(ClaimNow n) => switch (n) {
    ClaimNow.deciding => 'Being decided',
    ClaimNow.asked => '${InsSample.insurer} asked for two papers',
    ClaimNow.late => 'Past ${InsSample.insurer}’s date',
    ClaimNow.paid => 'Paid in full',
    ClaimNow.cut => 'Paid, less ${StatusSample.less}',
    ClaimNow.refused => 'Not paid',
  };

  static String foot(ClaimNow n) => switch (n) {
    ClaimNow.deciding => 'EXPECTED',
    ClaimNow.asked => 'MAY MOVE',
    ClaimNow.late => 'WAS DUE',
    ClaimNow.paid || ClaimNow.cut => 'PAID',
    ClaimNow.refused => 'DECIDED',
  };

  static String dateSaid(ClaimNow n) => switch (n) {
    ClaimNow.deciding => '${InsSample.insurer}’s expected date: 8 January 2027',
    ClaimNow.asked => '${InsSample.insurer}’s date was 8 January 2027. It may move',
    ClaimNow.late => '${InsSample.insurer}’s date was 8 January 2027',
    ClaimNow.paid || ClaimNow.cut => 'Paid on 6 January 2027',
    ClaimNow.refused => 'Decided on 6 January 2027',
  };

  static String amount(ClaimNow n) => switch (n) {
    ClaimNow.cut => StatusSample.paid,
    _ => ClaimSample.bill,
  };

  static String amountIs(ClaimNow n) => switch (n) {
    ClaimNow.paid => 'paid, the whole bill',
    ClaimNow.cut => 'paid of ${ClaimSample.bill} claimed',
    ClaimNow.refused => 'claimed, not paid',
    _ => 'claimed, the final bill',
  };

  static String live(ClaimNow n) => switch (n) {
    ClaimNow.deciding => 'Following it on NHCX · last news 24 Dec',
    ClaimNow.asked => 'Following it on NHCX · last news ${StatusSample.askedAt}',
    ClaimNow.late => 'Following it on NHCX · nothing since 24 Dec',
    _ => 'Closed · kept in Ba’s records',
  };

  static const filed = 'Filed through NHCX';
  static const filedAt = '22 Dec, 11:02 am · by you';
  static const has = '${InsSample.insurer} has it';
  static const hasAt = '22 Dec, 11:04 am · from NHCX';
  static const checked = 'Papers checked';
  static const checkedAt = '24 Dec · from ${InsSample.insurer}';
  static const deciding = 'Being decided';
  static const since = 'since 24 Dec';
  static const lateSince = 'since 24 Dec · 3 days past their date';
  static const askedStop = 'They asked for two papers';
  static const askedSub = '${StatusSample.askedAt} · your answer is next';
  static const decided = 'Decided';
  static const decidedAt = '6 Jan · from ${InsSample.insurer}';
  static const paidStop = 'Paid';
  static const theirDate = 'their date: 8 Jan';
  static const theirDateWas = 'their date was 8 Jan';
  static String paidAmount(String a) => 'Paid $a';
  static const paidAt = '6 Jan · into Ba’s account ${StatusSample.account}';
  static const cutAt = '6 Jan · ${StatusSample.less} less, their reasons below';
  static const refusedAt = '6 Jan · their words below';

  static const nothing = 'Nothing needs you now';
  static const nothingLine = 'When it moves, a note comes to Ba’s thread and your Today.';
  static const yesOnly = 'Nothing goes to ${InsSample.insurer} from here without your yes.';

  static final theirWords = 'IN ${InsSample.insurer.toUpperCase()}’S WORDS';
  static const askedThrough = 'Asked ${StatusSample.askedAt}, through NHCX';
  static const answer = 'Answer ${InsSample.insurer}';

  static const quiet = 'Nothing from them since 24 Dec';
  static const quietLine = 'Their expected date was 8 Jan.';
  static const askWhere = 'Ask ${InsSample.insurer} where it is';
  static const whereDraft =
      '“Ba’s claim ${ClaimSample.number} was filed on 22 Dec. Your expected date was 8 Jan. Please tell us where it is and '
      'when you’ll decide.”';

  static const intoAccount = 'Into Ba’s account';
  static const accountLines = [
    'The account ${InsSample.insurer} has on file for Ba, ${StatusSample.account}',
    'Their reference ${StatusSample.reference}',
  ];
  static const kept = 'Kept in Ba’s records';
  static const keptLine = 'The bill, the six papers and their letter, together.';

  static const notPaid = '${StatusSample.less} NOT PAID';
  static const askItems = 'Ask them for every item';
  static const askItemsSub = 'We draft it; it goes only with your yes';
  static const itemsDraft =
      '“Please send the full list of what wasn’t paid on claim ${ClaimSample.number}, with the amount for each and the '
      'clause it comes under.”';
  static const wrongSteps =
      'Write to their grievance team first; we draft it for your yes. Still not settled? Bima Bharosa, IRDAI’s '
      'complaints site, or the Insurance Ombudsman.';

  static const draft = 'DRAFT · GOES ONLY WITH YOUR YES';
  static const draftTo = 'To ${InsSample.insurer}, on Ba’s claim, through NHCX';
  static const sendIt = 'Send it';
  static const notNow = 'Not now';
  static String askedYou(String at) => 'Asked at $at';
  static const answerLands = 'Their answer lands here and in Ba’s thread.';
}

/// INS3: one filed claim, as it moves.
class ClaimStatus extends StatefulWidget {
  const ClaimStatus({super.key, this.now = ClaimNow.deciding});

  final ClaimNow now;

  @override
  State<ClaimStatus> createState() => _ClaimStatusState();
}

class _ClaimStatusState extends State<ClaimStatus> {
  /// A message to the insurer: drafted, then sent with your yes (the time it went).
  String? _draft;
  String? _askedAt;
  bool _wrong = false;
  bool _complain = false;

  String _clock() {
    final n = DateTime.now();
    return _hm(n.hour, n.minute);
  }

  List<(String, String, _Stop)> get _stops {
    const head = [
      (StatusWords.filed, StatusWords.filedAt, _Stop.done),
      (StatusWords.has, StatusWords.hasAt, _Stop.done),
      (StatusWords.checked, StatusWords.checkedAt, _Stop.done),
    ];
    return switch (widget.now) {
      ClaimNow.deciding => [
        ...head,
        (StatusWords.deciding, StatusWords.since, _Stop.now),
        (StatusWords.paidStop, StatusWords.theirDate, _Stop.next),
      ],
      ClaimNow.asked => [
        ...head,
        (StatusWords.askedStop, StatusWords.askedSub, _Stop.asked),
        (StatusWords.deciding, '', _Stop.next),
        (StatusWords.paidStop, '', _Stop.next),
      ],
      ClaimNow.late => [
        ...head,
        (StatusWords.deciding, StatusWords.lateSince, _Stop.late),
        (StatusWords.paidStop, StatusWords.theirDateWas, _Stop.next),
      ],
      ClaimNow.paid => [
        ...head,
        (StatusWords.decided, StatusWords.decidedAt, _Stop.done),
        (StatusWords.paidAmount(ClaimSample.bill), StatusWords.paidAt, _Stop.paid),
      ],
      ClaimNow.cut => [
        ...head,
        (StatusWords.decided, StatusWords.decidedAt, _Stop.done),
        (StatusWords.paidAmount(StatusSample.paid), StatusWords.cutAt, _Stop.paid),
      ],
      ClaimNow.refused => [...head, (StatusWords.title(ClaimNow.refused), StatusWords.refusedAt, _Stop.quiet)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.now;
    void done() => back(context);
    final open = n == ClaimNow.deciding || n == ClaimNow.asked || n == ClaimNow.late;
    final c = Porcelain.of(context).colors;
    final draft = _draft;
    final asked = _askedAt;
    final Widget? message = switch ((draft, asked)) {
      (_, final at?) => InfoCard(
        leading: const _Tick(),
        title: StatusWords.askedYou(at),
        lines: const [StatusWords.answerLands],
      ),
      (final d?, _) => _Draft(d, onNotNow: () => setState(() => _draft = null)),
      _ => null,
    };
    return DetailScaffold(
      band: _ThroughYou(Sample.ba),
      title: StatusWords.title(n),
      onBack: done,
      hero: _ClaimHead(now: n),
      sections: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (open) ...[
              // on the first line's middle, however large the text
              Padding(
                padding: EdgeInsets.only(
                  top: MediaQuery.textScalerOf(context).scale(PorcelainText.caption.fontSize ?? 12) * .55,
                ),
                child: const LiveDot(),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(child: Txt.caption(StatusWords.live(n))),
          ],
        ),
        _ClaimLine(_stops),
        ...switch (n) {
          ClaimNow.deciding => [
            const InfoCard(leading: _Tick(), title: StatusWords.nothing, lines: [StatusWords.nothingLine]),
            const Txt.caption(StatusWords.yesOnly),
          ],
          ClaimNow.asked => [
            Txt.label(StatusWords.theirWords, color: c.muted, bold: true),
            const _Quote(StatusSample.question),
            const Txt.caption(StatusWords.askedThrough),
          ],
          ClaimNow.late => [
            if (message != null)
              message
            else ...[
              InfoCard(
                leading: IconCircle(glyph: RisoGlyph.clock, kind: PorcelainKind.now),
                title: StatusWords.quiet,
                lines: const [StatusWords.quietLine],
              ),
              _complain
                  ? const InfoCard(title: InsWords.complainTitle, lines: [InsWords.complainLine])
                  : ListCard(
                      children: [
                        ListRow(
                          title: InsWords.complain,
                          subtitle: InsWords.complainSub,
                          onTap: () => setState(() => _complain = true),
                        ),
                      ],
                    ),
            ],
          ],
          ClaimNow.paid => [
            InfoCard(
              leading: IconCircle(glyph: RisoGlyph.rupee, kind: PorcelainKind.report),
              title: StatusWords.intoAccount,
              lines: StatusWords.accountLines,
            ),
            InfoCard(
              leading: IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.visit),
              title: StatusWords.kept,
              lines: const [StatusWords.keptLine],
            ),
          ],
          ClaimNow.cut => [
            const _Cut(),
            if (message != null)
              message
            else
              ListCard(
                children: [
                  ListRow(
                    title: StatusWords.askItems,
                    subtitle: StatusWords.askItemsSub,
                    onTap: () => setState(() => _draft = StatusWords.itemsDraft),
                  ),
                  if (!_wrong)
                    ListRow(
                      title: InsWords.wrongNo,
                      subtitle: InsWords.wrongNoSub,
                      onTap: () => setState(() => _wrong = true),
                    ),
                ],
              ),
            if (_wrong) const InfoCard(title: InsWords.wrongNo, lines: [StatusWords.wrongSteps]),
          ],
          ClaimNow.refused => [
            Txt.label(StatusWords.theirWords, color: c.muted, bold: true),
            const _Quote(StatusSample.refusal),
            const Txt.caption(StatusSample.refusalClause),
            if (_wrong)
              const InfoCard(title: InsWords.wrongNo, lines: [StatusWords.wrongSteps])
            else
              ListCard(
                children: [
                  ListRow(
                    title: InsWords.wrongNo,
                    subtitle: InsWords.wrongNoSub,
                    onTap: () => setState(() => _wrong = true),
                  ),
                ],
              ),
          ],
        },
      ],
      action: switch (n) {
        ClaimNow.deciding => null,
        ClaimNow.asked => dock(StatusWords.answer, () => to(context, 'INS4')),
        _ when draft != null && asked == null => dock(StatusWords.sendIt, () => setState(() => _askedAt = _clock())),
        ClaimNow.late when asked == null => dock(
          StatusWords.askWhere,
          () => setState(() => _draft = StatusWords.whereDraft),
        ),
        _ => dock(InsWords.done, done),
      },
    );
  }
}

/// The claim and the insurer's date: a tear-off calendar page (two rings at its top, the month on a band, the day
/// big, what the date is at its foot) beside the claim and its amount. It swings onto its nail once as the page opens.
class _ClaimHead extends StatelessWidget {
  const _ClaimHead({required this.now});

  final ClaimNow now;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context);
    final page = Semantics(
      label: StatusWords.dateSaid(now),
      excludeSemantics: true,
      child: _DatePage(now: now),
    );
    final swung = TweenAnimationBuilder<double>(
      tween: Tween(begin: motion ? 0 : 1, end: 1),
      duration: motion ? const Duration(milliseconds: 900) : Duration.zero,
      curve: Curves.easeOutBack,
      child: page,
      builder: (context, v, child) =>
          Transform.rotate(angle: (1 - v) * -.22, alignment: Alignment.topCenter, child: child),
    );
    final claim = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Txt.label(ClaimWords.packLabel(InsSample.insurer), color: c.skyDeep, bold: true),
        const Txt.caption(ClaimWords.claimNo, tabular: true),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Txt.title(StatusWords.amount(now), tabular: true),
        ),
        Txt.sub(StatusWords.amountIs(now), muted: true),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        // beside the page while the claim's words fit on a line or two; on a small phone at large text, under it
        final beside = box.maxWidth - 110 >= MediaQuery.textScalerOf(context).scale(190);
        if (!beside) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(alignment: AlignmentDirectional.centerStart, child: swung),
              const SizedBox(height: 16),
              claim,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            swung,
            const SizedBox(width: 18),
            Expanded(child: claim),
          ],
        );
      },
    );
  }
}

class _DatePage extends StatelessWidget {
  const _DatePage({required this.now});

  final ClaimNow now;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final (band, deep) = switch (now) {
      ClaimNow.deciding => (c.sky, c.skyDeep),
      ClaimNow.asked => (c.peach, c.peachDeep),
      ClaimNow.late => (c.warning, c.warningDeep),
      ClaimNow.paid || ClaimNow.cut => (c.mint, c.mintDeep),
      ClaimNow.refused => (c.stack2, c.muted),
    };
    final day = now == ClaimNow.paid || now == ClaimNow.cut || now == ClaimNow.refused
        ? StatusSample.decided
        : StatusSample.expected;
    Widget fit(Widget w) => FittedBox(fit: BoxFit.scaleDown, child: w);
    return Container(
      width: 92,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PorcelainRadius.chip),
          side: BorderSide(color: c.hairline),
        ),
        shadows: p.shadows.floatCard,
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: band,
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 7),
            child: Column(
              children: [
                // the two rings it hangs by
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 22,
                  children: [
                    for (var i = 0; i < 2; i++)
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                fit(Txt.caption(StatusSample.month, color: deep, bold: true, tabular: true)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
            child: fit(
              Txt.display(
                '$day',
                tabular: true,
                color: now == ClaimNow.asked || now == ClaimNow.refused ? c.muted : c.ink,
              ),
            ),
          ),
          Container(height: 1, margin: const EdgeInsets.symmetric(horizontal: 10), color: c.hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 9),
            child: fit(Txt.caption(StatusWords.foot(now), color: deep, bold: true)),
          ),
        ],
      ),
    );
  }
}

/// The claim's journey as one line of stops: travelled in ink, still to come dashed; the stop now carries the Now dot
/// (or the insurer's question in peach, or amber once past their date). Each stop rises in turn as the page opens.
class _ClaimLine extends StatelessWidget {
  const _ClaimLine(this.stops);

  final List<(String, String, _Stop)> stops;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < stops.length; i++)
          Entrance(
            index: i,
            child: _StopRow(
              title: stops[i].$1,
              sub: stops[i].$2,
              kind: stops[i].$3,
              first: i == 0,
              last: i == stops.length - 1,
              nextReached: i < stops.length - 1 && stops[i + 1].$3 != _Stop.next,
            ),
          ),
      ],
    ),
  );
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.title,
    required this.sub,
    required this.kind,
    required this.first,
    required this.last,
    required this.nextReached,
  });

  final String title;
  final String sub;
  final _Stop kind;
  final bool first;
  final bool last;
  final bool nextReached;

  static const _bead = 28.0;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final next = kind == _Stop.next;
    Widget circle(Color fill, Widget? child, {Color? rim}) => Container(
      width: _bead,
      height: _bead,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: rim == null ? null : Border.all(color: rim, width: 1.5),
      ),
      alignment: Alignment.center,
      child: child,
    );
    final bead = switch (kind) {
      _Stop.done => circle(c.mint, RisoIcon(RisoGlyph.check, size: 15, color: c.mintDeep, printed: false)),
      _Stop.paid => circle(c.mint, RisoIcon(RisoGlyph.rupee, size: 16, color: c.mintDeep, printed: false)),
      _Stop.now => circle(c.card, const NowDot(), rim: c.ink),
      _Stop.asked => circle(c.peach, RisoIcon(RisoGlyph.chat, size: 15, color: c.peachDeep, printed: false)),
      _Stop.late => circle(c.warning, RisoIcon(RisoGlyph.clock, size: 15, color: c.warningDeep, printed: false)),
      _Stop.quiet => circle(c.stack2, RisoIcon(RisoGlyph.close, size: 14, color: c.muted, printed: false)),
      _Stop.next => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: c.card,
          shape: BoxShape.circle,
          border: Border.all(color: c.hairlineStrong, width: 1.5),
        ),
      ),
    };
    final said = sub.isEmpty ? title : '$title, $sub';
    return MergeSemantics(
      child: Semantics(
        label: next ? '$said, still to come' : said,
        excludeSemantics: true,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 34,
                child: CustomPaint(
                  painter: _Rail(
                    ink: c.ink,
                    faint: c.hairlineStrong,
                    first: first,
                    last: last,
                    reached: !next,
                    nextReached: nextReached,
                    centre: _bead / 2,
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      height: _bead,
                      child: Center(child: bead),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 3, bottom: last ? 0 : 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      next ? Txt.row(title, muted: true) : Txt.row(title),
                      if (sub.isNotEmpty) Txt.caption(sub, tabular: true),
                    ],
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

/// The rail through a stop: solid ink where the claim has been, dashed where it's still to go.
class _Rail extends CustomPainter {
  _Rail({
    required this.ink,
    required this.faint,
    required this.first,
    required this.last,
    required this.reached,
    required this.nextReached,
    required this.centre,
  });

  final Color ink;
  final Color faint;
  final bool first;
  final bool last;
  final bool reached;
  final bool nextReached;
  final double centre;

  void _segment(Canvas canvas, double x, double from, double to, bool solid) {
    if (to <= from) return;
    final pen = Paint()
      ..color = solid ? ink : faint
      ..strokeWidth = solid ? 2 : 1.5
      ..strokeCap = StrokeCap.round;
    if (solid) {
      canvas.drawLine(Offset(x, from), Offset(x, to), pen);
      return;
    }
    for (var y = from; y < to; y += 7) {
      canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 3, to)), pen);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    if (!first) _segment(canvas, x, 0, centre, reached);
    if (!last) _segment(canvas, x, centre, size.height, nextReached);
  }

  @override
  bool shouldRepaint(_Rail old) =>
      old.ink != ink ||
      old.faint != faint ||
      old.first != first ||
      old.last != last ||
      old.reached != reached ||
      old.nextReached != nextReached ||
      old.centre != centre;
}

/// What the insurer didn't pay: an amber card with each reason in their words and its amount, and the clause.
class _Cut extends StatelessWidget {
  const _Cut();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s5),
      decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Txt.label(StatusWords.notPaid, color: c.warningDeep, bold: true, tabular: true),
          Txt.caption(InsWords.inTheirWords, color: c.warningDeep),
          for (final (why, amount) in StatusSample.cuts)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Txt.sub(why, color: c.warningDeep)),
                const SizedBox(width: 14),
                Txt.sub(amount, color: c.warningDeep, bold: true, tabular: true),
              ],
            ),
          Txt.caption(StatusSample.cutClause, color: c.warningDeep),
        ],
      ),
    );
  }
}

/// A message to the insurer, written for you: its words in quotes, where it goes, and nothing sent until Send it.
class _Draft extends StatelessWidget {
  const _Draft(this.words, {required this.onNotNow});

  final String words;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Txt.label(StatusWords.draft, color: c.lilacDeep, bold: true),
          Txt.row(words),
          const Txt.caption(StatusWords.draftTo),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextLink(label: StatusWords.notNow, onPressed: onNotNow),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- INS4

/// Where Ba's reply to the insurer stands: a paper still being found (asked of the hospital through ApneDoctors OS), both in,
/// the hospital not on ApneDoctors OS (their desk asked by you, or the pages added by you: INS-01), or sent with your yes.
enum Reply { finding, ready, desk, sent }

/// One paper the insurer asked for: their name for it, what it is in plain words, where it came from, and what it
/// says as printed.
class AskedPaper {
  const AskedPaper(this.name, this.what, this.glyph, this.from, this.says);

  final String name;
  final String what;
  final RisoGlyph glyph;
  final String from;
  final List<String> says;
}

/// The sample question: Star Health, on Ba's claim, asking for two papers (INS3-asked led here).
abstract final class AskSample {
  static const askedShalby = '3:16 pm';
  static const sentAt = '3:41 pm';

  /// The paper only Shalby has, asked of their desk through ApneDoctors OS.
  static const casePapers = AskedPaper(
    'Indoor case papers',
    'Shalby’s own notes from each day of Ba’s stay',
    RisoGlyph.records,
    'From Shalby, through ApneDoctors OS · 14 pages · 18 to 21 Dec, as asked',
    [
      '${InsSample.hospital} · Indoor case papers',
      '${Sample.baFull} · 18 to 21 Dec',
      'The doctors’ and nurses’ notes, day by day · 14 pages',
    ],
  );

  /// The paper already in Ba's records.
  static const firstPaper = AskedPaper(
    'First consultation paper',
    'The paper from Ba’s first visit about the knee',
    RisoGlyph.care,
    'Found in Ba’s records · ${InsSample.doctor}, 2 Dec',
    ['${InsSample.doctor} · Shalby outpatients · 2 Dec 2026', 'Seen for the right knee', 'X-ray advised'],
  );

  static const papers = [casePapers, firstPaper];
}

abstract final class AskWords {
  static String title(Reply r) => switch (r) {
    Reply.finding => '${InsSample.insurer} asked for two papers',
    Reply.ready => 'Ba’s reply is ready',
    Reply.desk => 'Only Shalby has one of them',
    Reply.sent => 'Ba’s reply is with ${InsSample.insurer}',
  };

  static final asked = '${InsSample.insurer.toUpperCase()} ASKED';
  static const askedWhen = '${StatusSample.askedAt} · through NHCX';
  static const onClaim = 'On Ba’s claim ${ClaimSample.number}';
  static String answered(String t) => 'Answered 28 Dec, $t';

  static const whileAway =
      'One was in Ba’s records. We asked Shalby for the other at ${AskSample.askedShalby}, a minute after the question '
      'came.';
  static const readyLede = 'Both papers are in. Read the reply, then say yes.';
  static const deskLede =
      'Shalby isn’t on ApneDoctors OS yet, so we can’t ask them from here. Ask their desk, or add the pages yourself.';
  static String sentLede(String t) => 'Sent at $t through NHCX. Nothing else of Ba’s went.';

  static const draft = 'BA’S REPLY · DRAFT, GOES ONLY WITH YOUR YES';
  static String sentLabel(String t) => 'BA’S REPLY · SENT $t';
  static const words =
      'For claim ${ClaimSample.number}: attached are the indoor case papers from ${InsSample.hospital} for 18 to 21 '
      'Dec, and ${InsSample.doctor}’s first consultation paper of 2 Dec.';
  static const change = 'Change the words';
  static const keep = 'Keep these words';
  static const changing = 'Your words go as you leave them. The two papers stay attached.';

  static const asking = 'Asked Shalby’s desk through ApneDoctors OS at ${AskSample.askedShalby}';
  static const notOnApneDoctorsOs = 'Shalby isn’t on ApneDoctors OS yet';
  static const askDesk = 'Ask Shalby’s desk';
  static String askedDeskAt(String t) => 'You asked Shalby’s desk at $t. Add the pages once they send them.';
  static const addPages = 'Add the pages';
  static const addedByYou = 'Added by you, just now · 14 pages';
  static const deskMessage =
      'Hello, this is about ${Sample.baFull}’s stay of 18 to 21 Dec. ${InsSample.insurer} asks for the indoor case '
      'papers for claim ${ClaimSample.number}. Could you share them? Thank you.';

  static const onlyThese = 'Only these two papers go, only to ${InsSample.insurer}, for this claim.';
  static const yesWhenBoth = 'Your yes comes once both are in.';
  static const send = 'Send to ${InsSample.insurer}';
  static const nextTitle = 'What happens next';
  static const nextLines = [
    'Their answer lands in Ba’s thread and on your Today.',
    'Their next date shows on Ba’s claim, as theirs.',
  ];
  static const follow = 'Follow Ba’s claim';
}

/// INS4: the insurer's question, and Ba's reply with the papers it needs, for your yes.
class InsurerAsks extends StatefulWidget {
  const InsurerAsks({super.key, this.reply = Reply.finding});

  final Reply reply;

  @override
  State<InsurerAsks> createState() => _InsurerAsksState();
}

class _InsurerAsksState extends State<InsurerAsks> {
  /// The case papers: in from Shalby through ApneDoctors OS, or added by you; [_just] while one drops onto the letter.
  bool _arrived = false;
  bool _added = false;
  bool _just = false;
  String? _deskAt;

  /// When the reply went with your yes; [_stamp] while its stamp comes down.
  String? _sentAt;
  bool _stamp = false;

  /// Your words for the reply, and whether you're changing them.
  late final _words = TextEditingController(text: AskWords.words);
  late String _kept = AskWords.words;
  bool _changing = false;

  final _open = <int>{};
  Timer? _desk;

  @override
  void initState() {
    super.initState();
    if (widget.reply == Reply.sent) _sentAt = AskSample.sentAt;
    // Shalby's desk sends the pages while you look (in the real app, when ApneDoctors OS sends them)
    if (widget.reply == Reply.finding) {
      _desk = Timer(const Duration(seconds: 4), () {
        if (!mounted) return;
        setState(() {
          _arrived = true;
          _just = true;
        });
      });
    }
  }

  @override
  void dispose() {
    _desk?.cancel();
    _words.dispose();
    super.dispose();
  }

  String _clock() {
    final n = DateTime.now();
    return _hm(n.hour, n.minute);
  }

  bool get _caseIn => switch (widget.reply) {
    Reply.finding => _arrived,
    Reply.desk => _added,
    Reply.ready || Reply.sent => true,
  };

  Reply get _now => switch (widget.reply) {
    _ when _sentAt != null => Reply.sent,
    _ when _caseIn => Reply.ready,
    final r => r,
  };

  void _keep() => setState(() {
    final w = _words.text.trim().replaceAll(RegExp('[“”]'), '');
    // left empty, the drafted words come back: the papers never go without a line saying what they are
    _kept = w.isEmpty ? AskWords.words : w;
    _words.text = _kept;
    _changing = false;
  });

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final sent = _sentAt;
    final lede = switch (now) {
      Reply.sent => AskWords.sentLede(sent ?? AskSample.sentAt),
      Reply.ready => AskWords.readyLede,
      Reply.desk => AskWords.deskLede,
      Reply.finding => AskWords.whileAway,
    };

    // the case papers: where they are, and (on the desk's route) what you can do
    final (String caseFrom, bool live) = switch (widget.reply) {
      _ when _caseIn && widget.reply == Reply.desk => (AskWords.addedByYou, false),
      _ when _caseIn => (AskSample.casePapers.from, false),
      Reply.desk => (_deskAt == null ? AskWords.notOnApneDoctorsOs : AskWords.askedDeskAt(_deskAt!), false),
      _ => (AskWords.asking, true),
    };

    final rows = [
      _Attached(
        paper: AskSample.casePapers,
        from: caseFrom,
        inHand: _caseIn,
        live: live,
        tilt: -.05,
        arriving: _just,
        open: _open.contains(0),
        onTap: _caseIn ? () => setState(() => _open.contains(0) ? _open.remove(0) : _open.add(0)) : null,
        actions: widget.reply == Reply.desk && !_caseIn
            ? [
                if (_deskAt == null)
                  CapsuleButton(
                    label: AskWords.askDesk,
                    tone: CapsuleTone.white,
                    onPressed: () => setState(() => _deskAt = _clock()),
                  ),
                CapsuleButton(
                  label: AskWords.addPages,
                  tone: CapsuleTone.white,
                  onPressed: () => setState(() {
                    _added = true;
                    _just = true;
                  }),
                ),
              ]
            : const [],
      ),
      _Attached(
        paper: AskSample.firstPaper,
        from: AskSample.firstPaper.from,
        inHand: true,
        tilt: .04,
        open: _open.contains(1),
        onTap: () => setState(() => _open.contains(1) ? _open.remove(1) : _open.add(1)),
      ),
    ];

    return DetailScaffold(
      band: _ThroughYou(Sample.ba),
      title: AskWords.title(now),
      onBack: () => back(context),
      hero: _Question(answeredAt: sent),
      sections: [
        Txt.sub(lede, muted: true),
        _Letter(
          sentAt: sent,
          stamp: _stamp,
          words: _changing ? PzInput(controller: _words, lines: 3) : Txt.row('“$_kept”'),
          change: sent != null
              ? null
              : _changing
              ? TextLink(label: AskWords.keep, onPressed: _keep)
              : TextLink(label: AskWords.change, onPressed: () => setState(() => _changing = true)),
          changing: _changing,
          papers: rows,
        ),
        if (sent == null) ...[
          const Txt.caption(AskWords.onlyThese),
          if (!_caseIn) const Txt.caption(AskWords.yesWhenBoth),
        ] else
          InfoCard(
            leading: IconCircle(glyph: RisoGlyph.bell, kind: PorcelainKind.later),
            title: AskWords.nextTitle,
            lines: AskWords.nextLines,
          ),
      ],
      action: sent != null
          ? dock(AskWords.follow, () => to(context, 'INS3'))
          // your yes: only once both papers are in, and never while the words are being changed
          : dock(
              AskWords.send,
              _caseIn && !_changing
                  ? () => setState(() {
                      _sentAt = _clock();
                      _stamp = true;
                      _open.clear();
                    })
                  : null,
            ),
    );
  }
}

/// The insurer's question, big and in their words, under a riso quote mark: who asked, when, and through what.
class _Question extends StatelessWidget {
  const _Question({this.answeredAt});

  final String? answeredAt;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final at = answeredAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.visit),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Txt.label(AskWords.asked, color: c.skyDeep, bold: true),
                  const Txt.caption(AskWords.askedWhen, tabular: true),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const ExcludeSemantics(child: _RisoQuote()),
        // big, but at large text no bigger than the page's body words, so a small phone still sees the reply
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: Txt.title(StatusSample.question.replaceAll(RegExp('[“”]'), '')),
        ),
        const SizedBox(height: 10),
        const Txt.caption(AskWords.onClaim, tabular: true),
        if (at != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              const _Tick(),
              const SizedBox(width: 10),
              Expanded(child: Txt.label(AskWords.answered(at), color: c.mintDeep, bold: true)),
            ],
          ),
        ],
      ],
    );
  }
}

/// A big opening quote mark, riso style: the ink mark over its sky print, a little off.
class _RisoQuote extends StatelessWidget {
  const _RisoQuote();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    TextStyle mark(Color color) => PorcelainText.display.copyWith(fontSize: 60, height: 1, color: color);
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        height: 34,
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          maxHeight: 80,
          child: Stack(
            children: [
              Transform.translate(
                offset: const Offset(3, 3),
                child: Text('“', style: mark(c.skyPrint)),
              ),
              Text('“', style: mark(c.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ba's reply as a letter: what it says (yours to change until it goes), the papers clipped on, where it goes. Sent,
/// a mint stamp comes down on it once.
class _Letter extends StatelessWidget {
  const _Letter({
    required this.sentAt,
    required this.stamp,
    required this.words,
    required this.change,
    required this.changing,
    required this.papers,
  });

  final String? sentAt;
  final bool stamp;
  final Widget words;
  final Widget? change;
  final bool changing;
  final List<Widget> papers;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final at = sentAt;
    final link = change;
    final letter = PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Padding(
            // clear of the stamp once it's down
            padding: EdgeInsetsDirectional.only(end: at == null ? 0 : 74),
            child: Txt.label(
              at == null ? AskWords.draft : AskWords.sentLabel(at),
              color: at == null ? c.lilacDeep : c.mintDeep,
              bold: true,
              tabular: true,
            ),
          ),
          words,
          if (changing) const Txt.caption(AskWords.changing),
          if (link != null) Align(alignment: AlignmentDirectional.centerStart, child: link),
          Container(height: 1, color: c.hairline),
          ...papers,
          const Txt.caption(StatusWords.draftTo),
        ],
      ),
    );
    if (at == null) return letter;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        letter,
        // on the letter's corner, clear of its words
        PositionedDirectional(
          top: -16,
          end: 12,
          child: ExcludeSemantics(child: _Stamp(at, land: stamp)),
        ),
      ],
    );
  }
}

/// SENT and the time, in mint, a little crooked like a real stamp; it comes down once when you say yes.
class _Stamp extends StatelessWidget {
  const _Stamp(this.at, {required this.land});

  final String at;
  final bool land;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final motion = porcelainMotion(context) && land;
    final mark = Transform.rotate(
      angle: -.14,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.mint,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.mintDeep, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: MediaQuery.withNoTextScaling(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Txt.label('SENT', color: c.mintDeep, bold: true),
                Txt.caption(at, color: c.mintDeep, tabular: true),
              ],
            ),
          ),
        ),
      ),
    );
    if (!motion) return mark;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      child: mark,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.scale(scale: 1.7 - .7 * v, child: child),
      ),
    );
  }
}

/// One paper on the letter: a small sheet clipped on (dashed while it's still on its way), its name, what it is, and
/// where it came from; tapped, what it says as printed.
class _Attached extends StatelessWidget {
  const _Attached({
    required this.paper,
    required this.from,
    required this.inHand,
    required this.tilt,
    required this.open,
    this.live = false,
    this.arriving = false,
    this.onTap,
    this.actions = const [],
  });

  final AskedPaper paper;
  final String from;
  final bool inHand;
  final bool live;
  final double tilt;
  final bool arriving;
  final bool open;
  final VoidCallback? onTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final sheet = _Sheet(glyph: paper.glyph, inHand: inHand, tilt: tilt, arriving: arriving);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Txt.row(paper.name),
        Txt.sub(paper.what, muted: true),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (live) ...[
              Padding(
                padding: EdgeInsets.only(
                  top: MediaQuery.textScalerOf(context).scale(PorcelainText.caption.fontSize ?? 12) * .55,
                ),
                child: const LiveDot(),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(child: Txt.caption(from, tabular: true)),
          ],
        ),
      ],
    );
    final row = LayoutBuilder(
      builder: (context, box) {
        // beside the paper while its longest word fits; at large text on a small phone, under it
        final room = box.maxWidth - 54 - (inHand ? 38 : 0);
        if (room < MediaQuery.textScalerOf(context).scale(16) * 9) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(children: [sheet, const Spacer(), if (inHand) const _Tick()]),
              words,
              if (actions.isNotEmpty) Wrap(spacing: 10, runSpacing: 10, children: actions),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                sheet,
                const SizedBox(width: 14),
                Expanded(child: words),
                if (inHand) ...[const SizedBox(width: 10), const _Tick()],
              ],
            ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 54),
                child: Wrap(spacing: 10, runSpacing: 10, children: actions),
              ),
          ],
        );
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        // each paper is its own stop for a screen reader: whether it's in, then its name, what it is and where from
        Semantics(
          container: true,
          button: onTap != null,
          label: inHand ? null : 'Still on its way',
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: row),
        ),
        if (open) _Peek(paper.says),
      ],
    );
  }
}

/// A small paper, clipped on: white with a folded corner and its riso mark, or a dashed place while it's on its way.
/// It drops onto the letter once when it arrives.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.glyph, required this.inHand, required this.tilt, this.arriving = false});

  final RisoGlyph glyph;
  final bool inHand;
  final double tilt;
  final bool arriving;

  static const _w = 40.0;
  static const _h = 50.0;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final Widget sheet = inHand
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: _w,
                height: _h,
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: c.hairlineStrong),
                  boxShadow: p.shadows.floatChrome,
                ),
                alignment: Alignment.center,
                child: RisoIcon(glyph, size: 20, color: c.ink, print: c.skyPrint),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: CustomPaint(size: const Size(11, 11), painter: _Fold(c.stack2, c.hairlineStrong)),
              ),
              Positioned(
                top: -7,
                left: 9,
                child: CustomPaint(size: const Size(8, 20), painter: _Clip(c.muted)),
              ),
            ],
          )
        : CustomPaint(size: const Size(_w, _h), painter: _DashedPaper(c.hairlineStrong));
    final tilted = ExcludeSemantics(
      child: Transform.rotate(angle: tilt, child: sheet),
    );
    if (!arriving || !porcelainMotion(context)) return tilted;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutBack,
      child: tilted,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.translate(offset: Offset(0, (1 - v) * -28), child: child),
      ),
    );
  }
}

/// The folded top corner of a small paper.
class _Fold extends CustomPainter {
  _Fold(this.fill, this.line);

  final Color fill;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final fold = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fold, Paint()..color = fill);
    canvas.drawPath(
      fold,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_Fold old) => old.fill != fill || old.line != line;
}

/// A paper clip, one line with round ends.
class _Clip extends CustomPainter {
  _Clip(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final clip = Path()
      ..moveTo(1, h - 3)
      ..lineTo(1, w / 2)
      ..arcToPoint(Offset(w - 1, w / 2), radius: Radius.circular(w / 2 - 1))
      ..lineTo(w - 1, h - 4)
      ..arcToPoint(Offset(2.6, h - 4), radius: Radius.circular((w - 3.6) / 2))
      ..lineTo(2.6, w / 2 + 2);
    canvas.drawPath(
      clip,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Clip old) => old.color != color;
}

/// A dashed place for a paper still on its way.
class _DashedPaper extends CustomPainter {
  _DashedPaper(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPaper old) => old.color != color;
}
