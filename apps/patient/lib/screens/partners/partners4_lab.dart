// The lab's work (plan "Partners": L2, COLROUTE, L3, and checking an order from L1; deep 14; look 6f). In the real app
// every screen here runs on `20261224170000_lab_orders` (deployed 2026-12-24, LB-01–LB-12): an order is checked line by
// line in the lab's own words; a home visit goes to one collector, who sees the address, the code and the tubes, never
// a test; the same code at the door; every tube checked when it reaches the bench, a rejected one brought back free.
//
// Nothing is made up: the collector's live map and the shortest route need a map service and say so; visits are in the
// order of their windows until then.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/lab.dart';
import '../../features/partners/lab_memory.dart';
import '../../features/partners/orders.dart' show codeShown, rupees;
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';

const _part = 'The lab’s samples';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.lab, b);

final List<ScreenEntry> labWorkScreens = [
  _e('L2', 'Samples', (c) => const LabSamples()),
  _e('L2-collector', 'Samples, as a collector', (c) => const LabSamples(sampleRole: TeamRole.collector)),
  _e('L1-order', 'Check an order', (c) => const LabOrderCheck(sampleOrder: 'lo-kamla')),
  _e('L2-visit', 'One home visit', (c) => const LabVisitPage(sampleOrder: 'lo-ravi')),
  _e('L2-visit-collector', 'One home visit, as its collector', (c) {
    return const LabVisitPage(sampleOrder: 'lo-ravi', sampleRole: TeamRole.collector);
  }),
  _e('COLROUTE', 'Collector routes', (c) => const LabRoutes()),
  _e('L3', 'Receive tubes', (c) => const LabReceive(sampleOrder: 'lo-meera', sampleRole: TeamRole.technician)),
];

abstract final class LabSide {
  static const samples = 'Samples';
  static const yourVisits = 'Your visits';
  static String counts(LabOrgOrders o) => [
    if (o.toCheck.isNotEmpty) '${o.toCheck.length} to check',
    if (o.homeToday.isNotEmpty)
      o.homeToday.length == 1 ? '1 home visit today' : '${o.homeToday.length} home visits today',
    if (o.atDesk.isNotEmpty) '${o.atDesk.length} at the desk',
    if (o.inProcess.isNotEmpty) '${o.inProcess.length} in testing',
  ].join(' · ');
  static const pill = 'Tests';
  static const critical = 'Critical value';
  static String newCard(String who) => 'New: $who';
  static String tests(int n) => n == 1 ? '1 test' : '$n tests';
  static String newLine(LabVisit v, DateTime now) => [
    tests(v.tests),
    if (v.toMatch > 0) v.toMatch == 1 ? '1 to match' : '${v.toMatch} to match',
    when(v, now),
  ].join(' · ');
  static String when(LabVisit v, DateTime now) =>
      '${BookCopy.day(v.day.add(const Duration(hours: 1)), now)}, ${slotLabel(v.slot)}';
  static const check = 'Check it';
  static String lateCard(String who) => 'Late: $who';
  static String lateLine(LabVisit v) => '${slotLabel(v.slot)} · ${v.collector ?? nobody}';
  static const nobody = 'Nobody given it yet';
  static const openVisit = 'Open the visit';
  static String deskCard(int n) => n == 1 ? '1 order’s tubes to check' : '$n orders’ tubes to check';
  static const deskLine = 'Check each tube as it reaches the bench.';
  static const receive = 'Receive tubes';
  static String heldCard(String who) => '$who: a value held';
  static const heldLine = 'It moved past your line from their last report. A person checks it.';
  static const seeIt = 'See it';
  static String criticalLine(LabCritical c) =>
      '${c.test ?? c.result.name} ${[c.result.value, ?c.result.unit].join(' ')} · ${stepWho(c.step)}';
  static String stepWho(String step) => switch (step) {
    'doctor' => 'with the doctor who ordered it',
    'pathologist' => 'with your pathologist',
    'owner' => 'with the owner',
    _ => 'call the patient',
  };
  static const openCritical = 'Open it';

  static const toCheck = 'To check';
  static const homeToday = 'Home visits today';
  static const otherVisits = 'Coming up';
  static const atDesk = 'At the bench';
  static const inTesting = 'In testing';
  static const signed = 'Signed this week';
  static const routes = 'Collector routes';
  static const routesLine = 'Each collector’s visits by window';
  static const quality = 'Quality';
  static const qualityLine = 'Held values and control runs';
  static const chain = 'Critical values';
  static const chainLine = 'Who was told, and who saw it';
  static const catalogue = 'Your tests';
  static const catalogueLine = 'Names, prices, tubes and your own limits';
  static const late = 'Late';
  static String visitLine(LabVisit v, DateTime now) =>
      [when(v, now), if (v.atHome) v.collector ?? nobody else 'At the lab'].join(' · ');
  static String deskLine2(LabVisit v, DateTime now) =>
      v.collectedAt == null ? 'Collected' : 'Collected ${BookCopy.when(v.collectedAt!, now)}';
  static String testingLine(LabVisit v) => v.held > 0 ? (v.held == 1 ? '1 value held' : '${v.held} values held') : '';
  static const nothing = 'Nothing waits for you';
  static const nothingLine = 'New orders, visits and tubes come here as they arrive.';
  static const empty = 'No orders yet';
  static const emptyLine = 'Patients send their doctor’s tests to you from their plan.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for others in your lab.';
  static const notInOrg = 'You’re not in a lab’s team yet.';

  // the collector
  static String codeLine(String code) => 'Their code: ${codeShown(code)}';
  static String tubesLine(List<String> t) => t.isEmpty ? 'Tubes: as the lab says' : 'Tubes: ${t.join(', ')}';
  static String fasting(int h) => '$h hours without food first';
  static const noVisits = 'No visits for you yet';
  static const noVisitsLine = 'Visits given to you come here, with the address, the code and the tubes.';

  // checking an order
  static const checkTitle = 'Check the tests';
  static String fromDoctor(String? doctor) => doctor == null ? 'Booked by the patient' : 'From Dr $doctor';
  static const theirWords = 'In the doctor’s words';
  static const pickTest = 'Pick your test';
  static const cantDo = 'We can’t do this one';
  static const matchedBy = 'Matched by your own name for it';
  static const day = 'Day';
  static const window = 'Time';
  static const accept = 'Take these tests';
  static const decline = 'We can’t take these';
  static const declineTitle = 'Why can’t you take them?';
  static const reasons = [
    ('no_test', 'We don’t do one of these'),
    ('no_home', 'We can’t collect at home then'),
    ('slot_full', 'That time is full'),
    ('other', 'Something else'),
  ];
  static const words = 'In your words (the patient reads this)';
  static const send = 'Send';
  static const notNow = 'Not now';
  static String total(int p) => 'Total ${rupees(p)}';
  static String standsAt(LabStatus s) => switch (s) {
    LabStatus.sent => 'To check',
    LabStatus.accepted => 'Taken, waiting for the sample',
    LabStatus.collected => 'Collected',
    LabStatus.recollect => 'A new sample is needed',
    LabStatus.received => 'At the bench',
    LabStatus.testing => 'In testing',
    LabStatus.signed => 'Signed',
    LabStatus.declined => 'You couldn’t take these',
    LabStatus.cancelled => 'The patient cancelled',
  };

  // the visit
  static const visitTitle = 'The visit';
  static const giveTo = 'Who goes';
  static const onMyWay = 'I’m on my way';
  static String onWay(DateTime t) => 'On the way since ${BookCopy.time(t)}';
  static const collected = 'Sample taken';
  static const theCode = 'Their code';
  static const matchFirst = 'The patient’s phone shows the same code. Take nothing until it matches.';
  static const typeCode = 'The code the patient shows';
  static const barcode = 'Tube label';
  static const barcodeHint = 'PC-260412';
  static const tubesTitle = 'Each tube’s label, as printed';
  static String triesLeft(int n) => n == 1 ? 'Not their code. 1 try left.' : 'Not their code. $n tries left.';
  static const mapSoon = 'A live map and masked calls switch on soon.';

  // routes
  static const routesTitle = 'Collector routes';
  static const routesHow =
      'By each visit’s window. The shortest way between them switches on with a map service; the window always wins.';
  static const unassigned = 'Not given to anyone yet';

  // tubes
  static const receiveTitle = 'Receive tubes';
  static String since(DateTime t, DateTime now) {
    final m = now.difference(t).inMinutes;
    return m < 60 ? '$m min since collection' : '${m ~/ 60} h ${m % 60} min since collection';
  }

  static const enough = 'Enough in it';
  static const rightTube = 'The right tube';
  static const haemolysed = 'Haemolysed';
  static const take = 'It’s good';
  static const reject = 'We can’t use it';
  static const rejectTitle = 'Why can’t you use it?';
  static const rejectReasons = [
    ('volume', 'Not enough in it'),
    ('tube', 'The wrong tube'),
    ('haemolysed', 'Haemolysed'),
    ('too_old', 'Too long since collection'),
    ('other', 'Something else'),
  ];
  static const freeAgain = 'The patient is told plainly and gets a new sample free, with a new code.';
  static const noTubes = 'No tubes waiting here.';
  static const checked = 'Checked';
  static String rejected(String why) => 'Not used: $why';

  static String refusal(String? w) => switch (w) {
    'lines_needed' => 'Pick a test or “we can’t do this one” for every line first.',
    'nothing_to_do' => 'You can’t do any of these. Use “We can’t take these”.',
    'not_home' => 'One of these can’t be collected at home. Decline, so the patient can go to a lab.',
    'test_unavailable' => 'That test isn’t active in your list any more.',
    'slot_past' => 'That time has gone. Pick a later one.',
    'field_invalid:slot' => 'Pick a day within the next two weeks.',
    'field_invalid:reason' => 'Say why in a few words.',
    'already_answered' => 'Someone in your lab already answered this.',
    'not_a_collector' => 'Pick a collector, a technician or the owner.',
    'tubes_needed' => 'Type each tube’s label first.',
    'field_invalid:barcode' => 'A tube label is 4 to 30 letters, numbers or dashes.',
    'barcode_used' => 'That label is already on another tube here.',
    'code_locked' => 'Too many wrong codes. The patient makes a new one on their phone.',
    'checks_needed' => 'Answer every check first.',
    'field_invalid:rejected' => 'Say why in a few words.',
    'too_late' => 'This has already moved on.',
    'not_your_part' => notYours,
    'not_in_org' => notInOrg,
    'off' => 'Lab orders switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

/// The lab open in the real app, or Pathcare Labs in memory (the atlas): signed in as [role], with [order] open.
LivePartners labOf(BuildContext context, {TeamRole role = TeamRole.owner, String? order, String? critical}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  return LivePartners.sample(
      org: 'o-path',
      labs: MemoryLabService.sample(role: role),
    )
    ..labOrder = order
    ..labCritical = critical;
}

/// Reads what a lab screen needs once it opens and again every 20 s; keeps the last good read (cache-first).
mixin LabRead<T extends StatefulWidget> on State<T> {
  late LivePartners ps;
  bool ready = false;
  bool failed = false;
  String? refusal;
  bool _reading = false;
  Timer? _tick;

  /// What this screen reads for [org]; null when it landed, else the server's word.
  Future<String?> load(String org);

  void startReading(LivePartners p, {bool repeat = true}) {
    ps = p;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (_reading) return;
    _reading = true;
    if (ps.orgs == null || !(ps.orgs!.any((o) => o.id == ps.org && o.kind == ProKind.lab))) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        if (!list.any((o) => o.id == ps.org && o.kind == ProKind.lab)) {
          ps.org = list.where((o) => o.kind == ProKind.lab).firstOrNull?.id ?? ps.org;
        }
      }
    }
    final org = ps.org;
    final w = org == null ? 'not_in_org' : await load(org);
    _reading = false;
    if (!mounted) return;
    setState(() {
      ready = true;
      failed = w != null;
      refusal = w;
    });
  }

  /// Says what's wrong when nothing was ever read, with Try again unless it isn't theirs to see.
  Widget notRead() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Txt.sub(switch (refusal) {
        'not_your_part' => LabSide.notYours,
        'not_in_org' => LabSide.notInOrg,
        _ => LabSide.neverRead,
      }, muted: true),
      if (refusal != 'not_your_part' && refusal != 'not_in_org') ...[
        const SizedBox(height: 12),
        CapsuleButton(label: LabSide.tryAgain, tone: CapsuleTone.white, onPressed: read),
      ],
    ],
  );

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// A sheet's fields, kept and disposed by the sheet itself, so a field is never used after the sheet has gone (the
/// monkey found a sheet still drawing its closing frames with its fields already disposed).
class LabFields extends StatefulWidget {
  const LabFields({super.key, required this.initial, required this.builder});

  /// Each field's name and its first text.
  final Map<String, String?> initial;
  final Widget Function(BuildContext context, Map<String, TextEditingController> fields, StateSetter set) builder;

  @override
  State<LabFields> createState() => _LabFieldsState();
}

class _LabFieldsState extends State<LabFields> {
  late final _f = {for (final e in widget.initial.entries) e.key: TextEditingController(text: e.value)};

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _f, setState);
}

Widget _card(String pill, RolePalette pal, String title, String line, String go, VoidCallback onGo) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    KindPill(label: pill, palette: pal),
    const SizedBox(height: 8),
    Txt.title(title),
    Txt.sub(line, muted: true),
    const SizedBox(height: 16),
    CapsuleButton(label: go, expand: true, onPressed: onGo),
  ],
);

// ------------------------------------------------------------------------------------------------------------------ L2

/// L2: the lab's work by where each order stands: what to check, today's home visits (late first), tubes at the bench,
/// what's in testing, what was signed; the critical values open and the values held lead the stack. A collector sees
/// only the visits given to them, with the address, the code and the tubes.
class LabSamples extends StatefulWidget {
  const LabSamples({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<LabSamples> createState() => _LabSamplesState();
}

class _LabSamplesState extends State<LabSamples> with LabRead {
  bool _started = false;
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.labs.orgOrders(org);
    if (r.value case final got?) {
      ps.labOrders[org] = got;
      if (got.role != TeamRole.collector) {
        final c = await ps.labs.criticals(org);
        if (c.value case final list?) ps.labCriticals[org] = list;
      }
      return null;
    }
    return r.word;
  }

  void _open(String id, String order) {
    ps.labOrder = order;
    to(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final org = ps.org;
    final v = org == null ? null : ps.labOrders[org];
    final collector = v?.role == TeamRole.collector;
    final crit = org == null ? const <LabCritical>[] : (ps.labCriticals[org] ?? const <LabCritical>[]);
    final open = crit.where((x) => x.open).toList();
    final sos = RolePalette(fill: c.sosSoft, deep: c.sos, print: c.sos);
    final warn = RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep);
    final orders = v?.orders ?? const <LabVisit>[];
    final late = [
      for (final o in v?.homeToday ?? const <LabVisit>[])
        if (o.late(now)) o,
    ];
    final held = [
      for (final o in orders)
        if (o.held > 0) o,
    ];
    final List<Widget> cards = v == null
        ? const []
        : collector
        ? [
            for (final o in v.homeToday.where((o) => o.status != LabStatus.collected).take(2))
              _card(
                o.late(now) ? LabSide.late : LabSide.pill,
                o.late(now) ? warn : p.palette,
                o.forName,
                [slotLabel(o.slot), ?o.address].join(' · '),
                LabSide.openVisit,
                () => _open('L2-visit', o.id),
              ),
          ]
        : [
            for (final x in open.take(2))
              _card(LabSide.critical, sos, x.forName, LabSide.criticalLine(x), LabSide.openCritical, () {
                ps.labCritical = x.id;
                to(context, 'L5');
              }),
            for (final o in v.toCheck.take(2))
              _card(LabSide.pill, p.palette, LabSide.newCard(o.forName), LabSide.newLine(o, now), LabSide.check, () {
                _open('L1-order', o.id);
              }),
            for (final o in late.take(1))
              _card(LabSide.late, warn, LabSide.lateCard(o.forName), LabSide.lateLine(o), LabSide.openVisit, () {
                _open('L2-visit', o.id);
              }),
            if (v.atDesk.isNotEmpty)
              _card(LabSide.pill, p.palette, LabSide.deskCard(v.atDesk.length), LabSide.deskLine, LabSide.receive, () {
                _open('L3', v.atDesk.first.id);
              }),
            for (final o in held.take(1))
              _card(LabSide.quality, warn, LabSide.heldCard(o.forName), LabSide.heldLine, LabSide.seeIt, () {
                _open('L4', o.id);
              }),
          ];

    ListRow row(LabVisit o, String id, String sub, {bool lateOne = false}) => ListRow(
      title: o.forName,
      subtitle: sub,
      leading: const PartnerCircle(RisoGlyph.tube),
      trailing: lateOne ? StatePill(LabSide.late, tone: Tone.warning) : null,
      onTap: () => _open(id, o.id),
    );

    final others = orders
        .where((o) => (o.status == LabStatus.accepted || o.status == LabStatus.recollect) && !v!.homeToday.contains(o))
        .toList();
    final signed = orders.where((o) => o.status == LabStatus.signed).toList();
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.lab.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: collector ? LabSide.yourVisits : LabSide.samples,
      rolling: v == null || collector || LabSide.counts(v).isEmpty
          ? null
          : Text(LabSide.counts(v), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : v == null
          ? notRead()
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: LabSide.pill, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(
                  collector
                      ? LabSide.noVisits
                      : orders.isEmpty
                      ? LabSide.empty
                      : LabSide.nothing,
                ),
                Txt.sub(
                  collector
                      ? LabSide.noVisitsLine
                      : orders.isEmpty
                      ? LabSide.emptyLine
                      : LabSide.nothingLine,
                  muted: true,
                ),
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (failed && v != null) const Txt.sub(LabSide.cantRead, muted: true),
        if (v != null && collector) ...[
          if (v.homeToday.isNotEmpty)
            Section(
              LabSide.homeToday,
              child: ListCard(
                children: [
                  for (final o in v.homeToday)
                    ListRow(
                      title: o.forName,
                      subtitle: [
                        slotLabel(o.slot),
                        if (o.status == LabStatus.collected) LabSide.collected else ?o.address,
                      ].join(' · '),
                      leading: const PartnerCircle(RisoGlyph.pin),
                      trailing: o.late(now) ? StatePill(LabSide.late, tone: Tone.warning) : null,
                      onTap: () => _open('L2-visit', o.id),
                    ),
                ],
              ),
            ),
          if (others.isNotEmpty)
            Section(
              LabSide.otherVisits,
              child: ListCard(children: [for (final o in others) row(o, 'L2-visit', LabSide.when(o, now))]),
            ),
        ],
        if (v != null && !collector) ...[
          if (v.toCheck.isNotEmpty)
            Section(
              LabSide.toCheck,
              child: ListCard(children: [for (final o in v.toCheck) row(o, 'L1-order', LabSide.newLine(o, now))]),
            ),
          if (v.homeToday.where((o) => o.status != LabStatus.collected).isNotEmpty)
            Section(
              LabSide.homeToday,
              child: ListCard(
                children: [
                  for (final o in [
                    ...v.homeToday.where((o) => o.late(now)),
                    ...v.homeToday.where((o) => !o.late(now) && o.status != LabStatus.collected),
                  ])
                    row(o, 'L2-visit', LabSide.visitLine(o, now), lateOne: o.late(now)),
                ],
              ),
            ),
          if (others.isNotEmpty)
            Section(
              LabSide.otherVisits,
              child: ListCard(children: [for (final o in others) row(o, 'L2-visit', LabSide.visitLine(o, now))]),
            ),
          if (v.atDesk.isNotEmpty)
            Section(
              LabSide.atDesk,
              child: ListCard(children: [for (final o in v.atDesk) row(o, 'L3', LabSide.deskLine2(o, now))]),
            ),
          if (v.inProcess.isNotEmpty)
            Section(
              LabSide.inTesting,
              child: ListCard(
                children: [
                  for (final o in v.inProcess)
                    row(
                      o,
                      'L4',
                      [LabSide.tests(o.tests), LabSide.testingLine(o)].where((x) => x.isNotEmpty).join(' · '),
                    ),
                ],
              ),
            ),
          if (signed.isNotEmpty)
            Section(
              LabSide.signed,
              child: ListCard(
                children: [
                  for (final o in signed)
                    row(o, 'L6-one', o.signedAt == null ? LabSide.tests(o.tests) : BookCopy.when(o.signedAt!, now)),
                ],
              ),
            ),
          ListCard(
            children: [
              ListRow(
                title: LabSide.routes,
                subtitle: LabSide.routesLine,
                leading: const PartnerCircle(RisoGlyph.pin),
                onTap: () => to(context, 'COLROUTE'),
              ),
              ListRow(
                title: LabSide.chain,
                subtitle: LabSide.chainLine,
                leading: const PartnerCircle(RisoGlyph.bell),
                onTap: () => to(context, 'CHAIN'),
              ),
              if (v.role != TeamRole.counter)
                ListRow(
                  title: LabSide.quality,
                  subtitle: LabSide.qualityLine,
                  leading: const PartnerCircle(RisoGlyph.check),
                  onTap: () => to(context, 'QFLAG'),
                ),
              ListRow(
                title: LabSide.catalogue,
                subtitle: LabSide.catalogueLine,
                leading: const PartnerCircle(RisoGlyph.records),
                onTap: () => to(context, 'L1-tests'),
              ),
            ],
          ),
        ],
      ],
      caughtUp: PartnerWords.caughtUp,
      bar: partnerBar(context, ProKind.lab, 1),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ L1-order

/// L1's new order: each line in the doctor's words, matched to the lab's own test (or picked by hand, or "we can't do
/// this one"); the day and window; take them or say why not.
class LabOrderCheck extends StatefulWidget {
  const LabOrderCheck({super.key, this.sampleOrder, this.sampleRole = TeamRole.owner});
  final String? sampleOrder;
  final TeamRole sampleRole;

  @override
  State<LabOrderCheck> createState() => _LabOrderCheckState();
}

class _LabOrderCheckState extends State<LabOrderCheck> with LabRead {
  bool _started = false;
  final _pick = <String, String?>{};
  DateTime? _day;
  String? _slot;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole, order: widget.sampleOrder), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.labOrder;
    if (id == null) return 'not_found';
    final r = await ps.labs.order(id);
    if (r.value case final got?) {
      ps.labPages[id] = got;
      final t = await ps.labs.catalogue(org);
      if (t.value case final cat?) ps.labTests[org] = cat.tests;
      return null;
    }
    return r.word;
  }

  LabOrgOrder? get _o => ps.labOrder == null ? null : ps.labPages[ps.labOrder];

  Future<void> _pickFor(LabLine l) async {
    final tests = (ps.org == null ? null : ps.labTests[ps.org]) ?? const <LabTest>[];
    final got = await showPorcelainSheet<String>(
      context,
      title: l.written ?? l.title,
      builder: (c) => Stacked([
        ListCard(
          children: [
            for (final t in tests.where((t) => t.active))
              ListRow(
                title: t.name,
                subtitle: [rupees(t.pricePaise), t.tube, if (!t.home) 'At the lab only'].join(' · '),
                onTap: () => Navigator.of(c).pop(t.id),
              ),
          ],
        ),
        CapsuleButton(
          label: LabSide.cantDo,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(''),
        ),
      ]),
    );
    if (got == null || !mounted) return;
    setState(() => _pick[l.id] = got.isEmpty ? null : got);
  }

  Future<void> _accept(LabOrgOrder o) async {
    if (_busy) return;
    final day = _day ?? o.day;
    final slot = _slot ?? o.slot;
    setState(() {
      _busy = true;
      _said = null;
    });
    // only the lines picked here change; a line already matched keeps its match
    final lines = Map<String, String?>.of(_pick);
    final r = await ps.labs.accept(o.id, lines, day, slot);
    if (!mounted) return;
    if (r.ok) {
      await read();
      if (!mounted) return;
      setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _said = LabSide.refusal(r.word);
    });
  }

  Future<void> _decline(LabOrgOrder o) async {
    var reason = 'no_test';
    final done = await showPorcelainSheet<({String reason, String words})>(
      context,
      title: LabSide.declineTitle,
      builder: (c) => LabFields(
        initial: const {'words': null},
        builder: (c, f, set) => Stacked([
          Wrapped([
            for (final (k, label) in LabSide.reasons)
              PzChip(label, on: reason == k, kind: PorcelainKind.report, onTap: () => set(() => reason = k)),
          ]),
          const Txt.label(LabSide.words, muted: true),
          PzInput(controller: f['words']!, lines: 2),
          CapsuleButton(
            label: LabSide.send,
            expand: true,
            onPressed: () => Navigator.of(c).pop((reason: reason, words: f['words']!.text.trim())),
          ),
          CapsuleButton(
            label: LabSide.notNow,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(c).pop(),
          ),
        ]),
      ),
    );
    if (done == null || !mounted) return;
    final r = await ps.labs.decline(o.id, done.reason, done.words.isEmpty ? null : done.words);
    if (!mounted) return;
    if (!r.ok) setState(() => _said = LabSide.refusal(r.word));
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final o = _o;
    if (o == null) {
      return DetailScaffold(
        title: LabSide.checkTitle,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final cat = {for (final t in (ps.org == null ? null : ps.labTests[ps.org]) ?? const <LabTest>[]) t.id: t};
    final checking = o.status == LabStatus.sent && o.role != TeamRole.collector;
    final day = _day ?? o.day;
    final slot = _slot ?? o.slot;
    final today = istDay(now);
    final days = [for (var i = 0; i < 7; i++) today.add(Duration(days: i))];
    var total = 0;
    final rows = <Widget>[];
    for (final l in o.lines) {
      final picked = _pick.containsKey(l.id);
      final testId = picked ? _pick[l.id] : l.testId;
      final t = testId == null ? null : cat[testId];
      final cant = (picked && _pick[l.id] == null) || (!picked && l.canDo == false);
      if (!cant && (t != null || l.canDo == true)) total += t?.pricePaise ?? l.pricePaise ?? 0;
      rows.add(
        ListRow(
          title: cant ? (l.written ?? l.title) : (t?.name ?? l.name ?? l.written ?? ''),
          subtitle: cant
              ? LabSide.cantDo
              : t == null && l.name == null
              ? LabSide.pickTest
              : [
                  if (l.written != null && testKey(l.written!) != testKey(t?.name ?? l.name ?? '')) '“${l.written}”',
                  rupees(t?.pricePaise ?? l.pricePaise ?? 0),
                  ?(t?.tube ?? l.tube),
                ].join(' · '),
          leading: const PartnerCircle(RisoGlyph.tube),
          // what's still to pick is said in its line; no second pill
          onTap: checking ? () => _pickFor(l) : null,
        ),
      );
    }
    return DetailScaffold(
      title: o.forName,
      onBack: () => back(context),
      action: checking ? dock(LabSide.accept, () => unawaited(_accept(o)), busy: _busy) : null,
      hero: Stacked([
        KindPill(label: LabSide.standsAt(o.status), palette: Porcelain.of(context).palette),
        Txt.title(LabSide.fromDoctor(o.doctor)),
        Txt.sub(
          [
            if (o.atHome) 'At home' else 'At the lab',
            '${BookCopy.day(day.add(const Duration(hours: 1)), now)}, ${slotLabel(slot)}',
            ?o.address,
          ].join(' · '),
          muted: true,
        ),
      ], gap: 6),
      sections: [
        Section(checking ? LabSide.theirWords : LabSide.pill, child: ListCard(children: rows)),
        Line2(LabSide.total(total), '', bold: true),
        if (checking) ...[
          const Txt.caption(LabSide.matchedBy),
          const SizedBox(height: 8),
          const Txt.label(LabSide.day),
          Wrapped([
            for (final d in days)
              if (labSlots.any((s) => !slotPast(d, s)))
                PzChip(
                  BookCopy.day(d.add(const Duration(hours: 1)), now),
                  on: d == day,
                  kind: PorcelainKind.report,
                  onTap: () => setState(() => _day = d),
                ),
          ]),
          const SizedBox(height: 8),
          const Txt.label(LabSide.window),
          Wrapped([
            for (final s in labSlots)
              if (!slotPast(day, s))
                PzChip(slotLabel(s), on: s == slot, kind: PorcelainKind.report, onTap: () => setState(() => _slot = s)),
          ]),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: LabSide.decline, tone: CapsuleTone.white, onPressed: () => _decline(o)),
          ),
        ] else if (o.status == LabStatus.declined && o.declinedReason != null)
          Txt.sub(LabSide.reasons.firstWhere((r) => r.$1 == o.declinedReason, orElse: () => ('', '')).$2, muted: true),
        // last, just above the docked button the person tapped (never off screen at the top of a long page)
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ L2-visit

/// L2's one visit: who, where, the window, the code to match and the tubes to take; who goes; "I'm on my way"; the
/// sample taken with each tube's label as printed. At the lab's counter the patient's code is typed (five tries).
class LabVisitPage extends StatefulWidget {
  const LabVisitPage({super.key, this.sampleOrder, this.sampleRole = TeamRole.owner});
  final String? sampleOrder;
  final TeamRole sampleRole;

  @override
  State<LabVisitPage> createState() => _LabVisitPageState();
}

class _LabVisitPageState extends State<LabVisitPage> with LabRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole, order: widget.sampleOrder));
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.labOrder;
    if (id == null) return 'not_found';
    final r = await ps.labs.order(id);
    if (r.value case final got?) {
      ps.labPages[id] = got;
      if (got.role != TeamRole.collector) {
        final list = await ps.labs.orgOrders(org);
        if (list.value case final l?) ps.labOrders[org] = l;
      }
      return null;
    }
    return r.word;
  }

  LabOrgOrder? get _o => ps.labOrder == null ? null : ps.labPages[ps.labOrder];

  Future<void> _do(Future<MAnswer<Object?>> Function() call) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await call();
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _said = LabSide.refusal(r.word);
      });
      return;
    }
    await read();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _collect(LabOrgOrder o) async {
    final kinds = o.tubes.isEmpty ? ['Tube'] : o.tubes;
    String? said;
    final done = await showPorcelainSheet<bool>(
      context,
      title: LabSide.tubesTitle,
      builder: (c) => LabFields(
        initial: {'code': null, for (var i = 0; i < kinds.length; i++) 'tube$i': null},
        builder: (c, f, set) => Stacked([
          if (!o.atHome) ...[
            const Txt.label(LabSide.typeCode, muted: true),
            PzInput(controller: f['code']!, hint: 'K7Q 4MP'),
          ],
          for (var i = 0; i < kinds.length; i++) ...[
            Txt.label(kinds[i], muted: true),
            PzInput(controller: f['tube$i']!, hint: LabSide.barcodeHint),
          ],
          if (said case final s?) Txt.sub(s, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: LabSide.collected,
            expand: true,
            onPressed: () async {
              final tubes = [
                for (var i = 0; i < kinds.length; i++)
                  if (f['tube$i']!.text.trim().isNotEmpty) (barcode: f['tube$i']!.text.trim(), tube: kinds[i]),
              ];
              final r = await ps.labs.collect(o.id, tubes, code: o.atHome ? null : f['code']!.text);
              if (!c.mounted) return;
              if (r.value case final got?) {
                if (got.collected) {
                  Navigator.of(c).pop(true);
                } else {
                  set(() => said = LabSide.triesLeft(got.triesLeft));
                }
                return;
              }
              set(() => said = LabSide.refusal(r.word));
            },
          ),
        ]),
      ),
    );
    if (done == true) await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final o = _o;
    if (o == null) {
      return DetailScaffold(
        title: LabSide.visitTitle,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final collector = o.role == TeamRole.collector;
    final waiting = o.status == LabStatus.accepted || o.status == LabStatus.recollect;
    final team = (ps.org == null ? null : ps.labOrders[ps.org])?.team ?? const [];
    final mayCollect =
        waiting && (o.atHome ? (collector || o.role == TeamRole.owner || o.role == TeamRole.pathologist) : !collector);
    return DetailScaffold(
      title: o.forName,
      onBack: () => back(context),
      action: mayCollect ? dock(LabSide.collected, () => unawaited(_collect(o)), busy: _busy) : null,
      hero: Stacked([
        KindPill(label: LabSide.standsAt(o.status), palette: p.palette),
        Txt.title('${BookCopy.day(o.day.add(const Duration(hours: 1)), now)}, ${slotLabel(o.slot)}'),
        if (o.address case final a?) Txt.sub([a, ?o.pincode].join(' · '), muted: true),
        if (o.onWayAt case final t?)
          Row(
            children: [
              const LiveDot(),
              const SizedBox(width: 8),
              Expanded(child: Txt.label(LabSide.onWay(t))),
            ],
          ),
      ], gap: 6),
      sections: [
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (waiting && o.atHome && o.code != null)
          Section(
            LabSide.theCode,
            child: PorcelainCard(
              child: Stacked([
                Semantics(
                  label: 'Their code: ${o.code!.split('').join(' ')}',
                  excludeSemantics: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      codeShown(o.code!),
                      style: PorcelainText.display.copyWith(
                        color: c.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        letterSpacing: 4,
                      ),
                    ),
                  ),
                ),
                const Txt.sub(LabSide.matchFirst, muted: true),
              ], gap: 6),
            ),
          ),
        if (o.tubes.isNotEmpty || (o.fastingHours ?? 0) > 0)
          PorcelainCard(
            child: Stacked([
              Txt.sub(LabSide.tubesLine(o.tubes)),
              if ((o.fastingHours ?? 0) > 0) Txt.sub(LabSide.fasting(o.fastingHours!), muted: true),
            ], gap: 6),
          ),
        if (!collector && o.lines.isNotEmpty)
          Section(
            LabSide.pill,
            child: ListCard(
              children: [
                for (final l in o.lines.where((l) => l.canDo == true))
                  ListRow(title: l.title, subtitle: l.tube, leading: const PartnerCircle(RisoGlyph.tube)),
              ],
            ),
          ),
        if (!collector && waiting && o.atHome && team.isNotEmpty)
          Section(
            LabSide.giveTo,
            child: Wrapped([
              for (final m in team)
                PzChip(
                  m.name,
                  on: m.id == o.collectorId,
                  kind: PorcelainKind.report,
                  onTap: () => _do(() => ps.labs.assign(o.id, m.id)),
                ),
            ]),
          ),
        if (collector && waiting && o.onWayAt == null)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: LabSide.onMyWay,
              tone: CapsuleTone.white,
              icon: RisoGlyph.pin,
              onPressed: () => _do(() => ps.labs.onWay(o.id)),
            ),
          ),
        if (o.atHome) const Txt.caption(LabSide.mapSoon),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ COLROUTE

/// COLROUTE: each collector's visits today in the order of their windows; who has none yet. No map service yet, so no
/// made-up shortest route: the window always wins.
class LabRoutes extends StatefulWidget {
  const LabRoutes({super.key});

  @override
  State<LabRoutes> createState() => _LabRoutesState();
}

class _LabRoutesState extends State<LabRoutes> with LabRead {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.labs.orgOrders(org);
    if (r.value case final got?) {
      ps.labOrders[org] = got;
      return null;
    }
    return r.word;
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final v = ps.org == null ? null : ps.labOrders[ps.org];
    final today = v?.homeToday ?? const <LabVisit>[];
    final by = <String, List<LabVisit>>{};
    for (final o in today) {
      by.putIfAbsent(o.collector ?? LabSide.unassigned, () => []).add(o);
    }
    final names = by.keys.toList()
      ..sort((a, b) => a == LabSide.unassigned ? 1 : (b == LabSide.unassigned ? -1 : a.compareTo(b)));
    return DetailScaffold(
      title: LabSide.routesTitle,
      onBack: () => back(context),
      hero: const Txt.sub(LabSide.routesHow, muted: true),
      sections: [
        if (!ready)
          const Skeleton(child: SkeletonBlock(height: 160))
        else if (v == null)
          notRead()
        else if (today.isEmpty)
          const Txt.sub(LabSide.noVisits, muted: true)
        else
          for (final n in names)
            Section(
              n,
              child: ListCard(
                children: [
                  for (final o in by[n]!)
                    ListRow(
                      title: '${slotLabel(o.slot)} · ${o.forName}',
                      subtitle: [?o.address, ?o.pincode].join(' · '),
                      leading: const PartnerCircle(RisoGlyph.pin),
                      trailing: o.status == LabStatus.collected
                          ? StatePill(LabSide.collected)
                          : o.late(now)
                          ? StatePill(LabSide.late, tone: Tone.warning)
                          : null,
                      onTap: () {
                        ps.labOrder = o.id;
                        to(context, 'L2-visit');
                      },
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------------ L3

/// L3: every tube of an order as it reaches the bench: its label, the time since collection, and three checks (enough
/// in it, the right tube, haemolysed). A tube the lab can't use brings the order back for a free new sample.
class LabReceive extends StatefulWidget {
  const LabReceive({super.key, this.sampleOrder, this.sampleRole = TeamRole.owner});
  final String? sampleOrder;
  final TeamRole sampleRole;

  @override
  State<LabReceive> createState() => _LabReceiveState();
}

class _LabReceiveState extends State<LabReceive> with LabRead {
  bool _started = false;
  final _checks = <String, ({bool enough, bool right, bool haemo})>{};
  String? _busy;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(labOf(context, role: widget.sampleRole, order: widget.sampleOrder), repeat: false);
  }

  @override
  Future<String?> load(String org) async {
    final id = ps.labOrder;
    if (id == null) return 'not_found';
    final r = await ps.labs.order(id);
    if (r.value case final got?) {
      ps.labPages[id] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _answer(LabSample s, {String? reject, String? words}) async {
    if (_busy != null) return;
    final k = _checks[s.id] ?? (enough: true, right: true, haemo: false);
    setState(() {
      _busy = s.id;
      _said = null;
    });
    final r = await ps.labs.receive(
      s.id,
      volumeOk: k.enough,
      rightTube: k.right,
      haemolysed: k.haemo,
      rejected: reject,
      words: words,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = null;
        _said = LabSide.refusal(r.word);
      });
      return;
    }
    HapticFeedback.selectionClick();
    await read();
    if (mounted) setState(() => _busy = null);
  }

  Future<void> _reject(LabSample s) async {
    final k = _checks[s.id] ?? (enough: true, right: true, haemo: false);
    var why = !k.enough
        ? 'volume'
        : !k.right
        ? 'tube'
        : k.haemo
        ? 'haemolysed'
        : 'too_old';
    final words = await showPorcelainSheet<String>(
      context,
      title: LabSide.rejectTitle,
      builder: (c) => LabFields(
        initial: const {'words': null},
        builder: (c, f, set) => Stacked([
          Wrapped([
            for (final (key, label) in LabSide.rejectReasons)
              PzChip(label, on: why == key, kind: PorcelainKind.report, onTap: () => set(() => why = key)),
          ]),
          const Txt.label(LabSide.words, muted: true),
          PzInput(controller: f['words']!, lines: 2),
          const Txt.caption(LabSide.freeAgain),
          CapsuleButton(
            label: LabSide.reject,
            expand: true,
            onPressed: () => Navigator.of(c).pop(f['words']!.text.trim()),
          ),
          CapsuleButton(
            label: LabSide.notNow,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => Navigator.of(c).pop(),
          ),
        ]),
      ),
    );
    if (words != null) await _answer(s, reject: why, words: words.isEmpty ? null : words);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final o = ps.labOrder == null ? null : ps.labPages[ps.labOrder];
    if (o == null) {
      return DetailScaffold(
        title: LabSide.receiveTitle,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 160)) else notRead()],
      );
    }
    final tubes = o.samples.where((s) => s.replacedAt == null).toList();
    Widget tube(LabSample s) {
      final k = _checks[s.id] ?? (enough: true, right: true, haemo: false);
      void set(({bool enough, bool right, bool haemo}) n) => setState(() => _checks[s.id] = n);
      if (!s.waiting) {
        return ListRow(
          title: s.barcode,
          subtitle: [
            s.tube,
            if (s.rejected case final r?)
              LabSide.rejected(LabSide.rejectReasons.firstWhere((x) => x.$1 == r, orElse: () => (r, r)).$2)
            else
              LabSide.checked,
          ].join(' · '),
          leading: const PartnerCircle(RisoGlyph.tube),
        );
      }
      return PorcelainCard(
        child: Stacked([
          Txt.row(s.barcode),
          Txt.sub('${s.tube} · ${LabSide.since(s.collectedAt, now)}', muted: true),
          ToggleRow(LabSide.enough, on: k.enough, onChanged: (v) => set((enough: v, right: k.right, haemo: k.haemo))),
          ToggleRow(
            LabSide.rightTube,
            on: k.right,
            onChanged: (v) => set((enough: k.enough, right: v, haemo: k.haemo)),
          ),
          ToggleRow(
            LabSide.haemolysed,
            on: k.haemo,
            onChanged: (v) => set((enough: k.enough, right: k.right, haemo: v)),
          ),
          Wrapped([
            CapsuleButton(
              label: LabSide.take,
              busy: _busy == s.id,
              onPressed: k.enough && k.right && !k.haemo ? () => _answer(s) : null,
            ),
            CapsuleButton(label: LabSide.reject, tone: CapsuleTone.white, onPressed: () => _reject(s)),
          ]),
        ], gap: 8),
      );
    }

    return DetailScaffold(
      title: LabSide.receiveTitle,
      onBack: () => back(context),
      hero: Stacked([
        KindPill(label: LabSide.standsAt(o.status), palette: Porcelain.of(context).palette),
        Txt.title(o.forName),
        Txt.sub([for (final l in o.lines.where((l) => l.canDo == true)) l.title].join(', '), muted: true),
      ], gap: 6),
      sections: [
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (tubes.isEmpty)
          const Txt.sub(LabSide.noTubes, muted: true)
        else ...[
          for (final s in tubes.where((s) => s.waiting)) ...[tube(s), const SizedBox(height: 10)],
          if (tubes.any((s) => !s.waiting))
            ListCard(children: [for (final s in tubes.where((s) => !s.waiting)) tube(s)]),
        ],
        if (o.status == LabStatus.received || o.status == LabStatus.testing)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: 'Results', tone: CapsuleTone.white, onPressed: () => to(context, 'L4')),
          ),
      ],
    );
  }
}
