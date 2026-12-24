// A blood centre's work (plan "Partners": BB1 stock and cross-match; Pro S20; deep 14; look 6f). In the real app every
// screen here runs on `20261224210000_blood_bank` (deployed 2026-12-24, BB-01–BB-10): the centre's own bags as printed
// (bag number, group, component, dates), counted by group and component, an expired one never added and never counted;
// a verified doctor's cross-match request for a patient from her own visits, with their written consent; each step by
// the centre's staff (the sample in, cross-matched, the bags they pick reserved or short in their words, issued, or
// declined in their words). ApneDoctors never decides which blood suits whom: the centre's own cross-match does.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/bloodbank.dart';
import '../../features/partners/bloodbank_memory.dart';
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners1_core.dart' show PartnerToday;
import 'partners4_lab.dart' show LabFields;

const _part = 'Blood bank';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.bloodbank, b);

final List<ScreenEntry> bloodbankScreens = [
  _e('BB-home', 'Today: blood bank', (c) => const PartnerToday(sampleKind: ProKind.bloodbank)),
  _e('BB1-req', 'Cross-match requests', (c) => const BloodRequestsPage()),
  _e('BB1', 'Stock: the shelf by group', (c) => const BloodStockPage()),
  _e('BB1-counter', 'Stock, at the counter', (c) => const BloodStockPage(sampleRole: TeamRole.counter)),
  _e('BB1-one', 'One request: the sample in', (c) => const BloodRequestPage(sampleRequest: 'xr-1')),
  _e('BB1-short', 'One request: short, in their words', (c) => const BloodRequestPage(sampleRequest: 'xr-3')),
];

/// Every word of the centre's side, in one place.
abstract final class BloodWords {
  static const requests = 'Cross-match requests';
  static const pill = 'Requests';
  static const stock = 'The shelf';
  static const stockPill = 'Stock';
  static String counts(XmBoard b) {
    final open = b.open;
    final urgent = open.where((q) => q.urgent).length;
    final sample = open.where((q) => q.status == XmStatus.sent).length;
    return [
      open.isEmpty ? 'None waiting' : (open.length == 1 ? '1 open' : '${open.length} open'),
      if (urgent > 0) '$urgent urgent',
      if (sample > 0) sample == 1 ? '1 sample to come' : '$sample samples to come',
    ].join(' · ');
  }

  static String shelf(BloodStock s) => [
    s.total == 1 ? '1 bag on the shelf' : '${s.total} bags on the shelf',
    if (s.expiring > 0) '${s.expiring} run out within 7 days',
  ].join(' · ');
  static const nothingWaiting = 'No request waiting';
  static const nothingLine = 'Doctors’ cross-match requests for their patients come here.';
  static const emptyShelf = 'Nothing on the shelf yet';
  static const emptyLine = 'Add each bag as printed on its label.';

  static String units(int n, BloodComponent c) => '$n ${n == 1 ? 'unit' : 'units'} of ${c.label.toLowerCase()}';
  static String group(BloodGroup? g) => g == null ? 'group not known: you group the sample' : '${g.label} as known';
  static String title(XmRequest q) => '${q.forName}${q.age == null ? '' : ', ${q.age}'}';
  static String needed(XmRequest q, DateTime now) => 'Needed ${BookCopy.day(q.neededOn, now).toLowerCase()}';
  static String line(XmRequest q, DateTime now) => [units(q.units, q.component), needed(q, now)].join(' · ');
  static String doctor(XmRequest q) => ['Dr ${q.doctor}', ?q.registration].join(' · ');
  static String held(XmRequest q, DateTime now) => q.heldTill == null
      ? ''
      : 'Held till ${BookCopy.time(q.heldTill!)}, ${BookCopy.day(q.heldTill!, now).toLowerCase()}';

  static String state(XmStatus s) => switch (s) {
    XmStatus.sent => 'Sent',
    XmStatus.sampleReceived => 'Sample in',
    XmStatus.crossMatched => 'Cross-matched',
    XmStatus.reserved => 'Reserved',
    XmStatus.short => 'Short',
    XmStatus.issued => 'Issued',
    XmStatus.declined => 'Declined',
    XmStatus.cancelled => 'Cancelled',
  };
  static Tone tone(XmStatus s) => switch (s) {
    XmStatus.short => Tone.warning,
    XmStatus.reserved || XmStatus.sampleReceived || XmStatus.crossMatched => Tone.now,
    XmStatus.issued => Tone.done,
    XmStatus.declined || XmStatus.cancelled => Tone.info,
    XmStatus.sent => Tone.waiting,
  };
  static const steps = ['Sent', 'Sample in', 'Cross-matched', 'Reserved', 'Issued'];
  static int step(XmStatus s) => switch (s) {
    XmStatus.sent => 0,
    XmStatus.sampleReceived => 1,
    XmStatus.crossMatched => 2,
    XmStatus.reserved || XmStatus.short => 3,
    XmStatus.issued => 4,
    _ => -1,
  };
  static const urgent = 'Urgent';
  static const theirWords = 'The doctor’s words';
  static const yourWords = 'In your words';
  static String matchedBy(String n) => 'Cross-matched by $n';
  static const bagsHeld = 'Bags held for them';
  static const neverDecide =
      'Pick the bags your own cross-match found compatible. ApneDoctors never decides which blood suits whom.';
  static const consent = 'Their written consent to transfusion was taken by the doctor.';

  // the steps
  static const sampleIn = 'The sample is in';
  static const matched = 'Mark it cross-matched';
  static const reserve = 'Reserve bags';
  static String reserveN(int n) => n == 1 ? 'Reserve 1 bag' : 'Reserve $n bags';
  static String pickLine(XmRequest q, int held) =>
      'Asked for ${q.units}${held > 0 ? ', $held held already' : ''}. Fewer than asked is short: say why.';
  static const noBags = 'No bag of this component is on the shelf and in date.';
  static const shortWhy = 'Why fewer, in your words (the doctor sees it)';
  static const shortHint = 'One unit now. The second comes tomorrow morning.';
  static const short = 'Say it’s short';
  static const shortAsk = 'Short of what they asked?';
  static const shortLine = 'Say what you can do, in your words. The doctor sees it as you write it.';
  static const issue = 'Mark it issued';
  static const issueYes = 'Issued';
  static const issueAsk = 'Issued to the ward?';
  static const issueLine = 'Each bag held leaves the shelf as issued. This can’t be undone here.';
  static const decline = 'Decline';
  static const declineAsk = 'Decline this request?';
  static const declineLine = 'Say why in your words. Any bags held go back on the shelf.';
  static const declineHint = 'The sample was haemolysed. Please send a new one.';
  static const send = 'Send';
  static const notNow = 'Not now';

  // the shelf
  static const components = 'Component';
  static String tile(int n) => n == 1 ? '1 bag' : '$n bags';
  static String soon(int n) => '$n soon';
  static String soonLong(int n) => n == 1 ? '1 runs out within 7 days' : '$n run out within 7 days';
  static const bags = 'Each bag, soonest to run out first';
  static String bagTitle(BloodBag b) => '${b.bagNo} · ${b.group.label}';
  static String bagLine(BloodBag b, DateTime now) => [
    b.component.label,
    switch (b.status) {
      BagStatus.available when b.expired => 'ran out ${date(b.expiresOn)}',
      BagStatus.available => 'runs out ${date(b.expiresOn)}',
      BagStatus.reserved => 'held for a request',
      BagStatus.issued => 'issued',
      BagStatus.discarded => 'taken off: ${b.discardedReason ?? ''}',
    },
    if (b.volumeMl case final v?) '$v ml',
  ].join(' · ');
  static String date(DateTime d) => '${d.day} ${PartnerWords.months[d.month - 1]} ${d.year}';
  static String expired(int n) => n == 1
      ? '1 bag ran out on the shelf. Take it off with its reason.'
      : '$n bags ran out on the shelf. Take each off with its reason.';
  static const addBag = 'Add a bag';
  static const bagNo = 'Bag number, as on its label';
  static const bagHint = 'RC-24-00117';
  static const groupLabel = 'Group, as on the label';
  static const volume = 'Volume in ml (if printed)';
  static const collected = 'Collected on, as printed';
  static const expires = 'Runs out on, as printed';
  static const dateHint = '12/01/2027';
  static const save = 'Save';
  static const takeOff = 'Take it off the shelf';
  static const takeOffLine = 'Say why, in your words. It stays in the list as taken off.';
  static const reasonHint = 'Seal broken';
  static const counterLine = 'You can see the shelf. The owner or a technician adds and takes off bags.';
  static const paused = 'New requests are paused: a required licence has lapsed. Change it in Licences.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for others in your centre.';
  static const notInOrg = 'You’re not in a blood centre’s team yet.';

  static String refusal(String? w) => switch (w) {
    'unit_exists' => 'A bag with that number is already on your list.',
    'expired' => 'That bag has already run out. It can’t go on the shelf.',
    'field_invalid:bag' => 'Type the bag number as on its label.',
    'field_invalid:collected' => 'Type the collection date as printed (12/01/2027). It can’t be after today.',
    'field_invalid:expires' => 'Type the date it runs out as printed. It can’t be before it was collected.',
    'field_invalid:volume' => 'Type the volume in ml as printed, or leave it empty.',
    'field_invalid:reason' => 'Say why it comes off, in a few words.',
    'field_invalid:words' => 'Say it in your words: the doctor reads it.',
    'field_invalid:units' => 'Pick at least one bag.',
    'not_available' => 'That bag isn’t on the shelf any more.',
    'unit_unavailable' => 'One of those bags isn’t free, is out of date or isn’t what was asked for. Read again.',
    'too_many' => 'That’s more bags than they asked for.',
    'no_sample' => 'Mark the sample in first.',
    'not_matched' => 'Mark it cross-matched first.',
    'not_reserved' => 'Reserve the bags first.',
    'too_late' => 'This has already moved on.',
    'org_paused' => paused,
    'not_your_part' => notYours,
    'not_in_org' => notInOrg,
    'not_found' => 'This request isn’t here any more.',
    'off' => 'Blood bank requests switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

/// The centre open in the real app, or Red Cross Blood Centre in memory (the atlas), signed in as [role].
LivePartners bloodOf(BuildContext context, {TeamRole role = TeamRole.technician, String? request}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  return LivePartners.sample(
    org: MemoryBloodBankService.org,
    bloodbank: MemoryBloodBankService.sample(role: role),
  )..bbOpen = request;
}

/// Reads what a centre's screen needs once it opens and every [every]; keeps the last good read (cache-first).
mixin BloodRead<T extends StatefulWidget> on State<T> {
  late LivePartners ps;
  bool ready = false;
  bool failed = false;
  String? refusal;
  bool _reading = false;
  Timer? _tick;

  Future<String?> load(String org);

  void startReading(LivePartners p, {Duration? every = const Duration(seconds: 20)}) {
    ps = p;
    unawaited(read());
    if (every != null) _tick = Timer.periodic(every, (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (_reading) return;
    _reading = true;
    if (ps.orgs == null || !(ps.orgs!.any((o) => o.id == ps.org && o.kind == ProKind.bloodbank))) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        if (!list.any((o) => o.id == ps.org && o.kind == ProKind.bloodbank)) {
          ps.org = list.where((o) => o.kind == ProKind.bloodbank).firstOrNull?.id ?? ps.org;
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

  Widget notRead() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Txt.sub(switch (refusal) {
        'not_your_part' => BloodWords.notYours,
        'not_in_org' => BloodWords.notInOrg,
        'off' => BloodWords.refusal('off'),
        _ => BloodWords.neverRead,
      }, muted: true),
      if (refusal != 'not_your_part' && refusal != 'not_in_org' && refusal != 'off') ...[
        const SizedBox(height: 12),
        CapsuleButton(label: BloodWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
      ],
    ],
  );

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// A sheet that asks for the centre's own words; null when closed.
Future<String?> bloodWords(BuildContext context, String title, String line, String hint, String yes) =>
    showPorcelainSheet<String>(
      context,
      title: title,
      builder: (c) => LabFields(
        initial: const {'w': null},
        builder: (c, f, set) => Stacked([
          Txt.sub(line, muted: true),
          PzInput(controller: f['w']!, hint: hint, lines: 3),
          CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(f['w']!.text)),
        ]),
      ),
    );

Future<bool> bloodAsk(BuildContext context, String title, String line, String yes) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (c) => Stacked([
        Txt.sub(line, muted: true),
        CapsuleButton(label: yes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: BloodWords.notNow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    ) ==
    true;

Widget _requestCard(BuildContext context, RolePalette pal, XmRequest q, DateTime now, VoidCallback onOpen) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        KindPill(label: q.urgent ? BloodWords.urgent : BloodWords.pill, palette: pal),
        StatePill(BloodWords.state(q.status), tone: BloodWords.tone(q.status)),
      ],
    ),
    const SizedBox(height: 8),
    Txt.title(BloodWords.title(q)),
    Txt.sub('${BloodWords.line(q, now)} · ${BloodWords.group(q.group)}', muted: true),
    const SizedBox(height: 16),
    CapsuleButton(label: 'Open', expand: true, onPressed: onOpen),
  ],
);

// ------------------------------------------------------------------------------------------------------------ BB1-req

/// BB1's requests: open first (urgent, then the day needed), each as it moved; closed ones for 14 days.
class BloodRequestsPage extends StatefulWidget {
  const BloodRequestsPage({super.key, this.sampleRole = TeamRole.technician});
  final TeamRole sampleRole;

  @override
  State<BloodRequestsPage> createState() => _BloodRequestsPageState();
}

class _BloodRequestsPageState extends State<BloodRequestsPage> with BloodRead {
  bool _started = false;
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(bloodOf(context, role: widget.sampleRole), every: const Duration(seconds: 15));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.bloodbank.board(org);
    if (r.value case final got?) {
      ps.bbBoards[org] = got;
      return null;
    }
    return r.word;
  }

  void _open(XmRequest q) {
    ps.bbOpen = q.id;
    to(context, 'BB1-one');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final b = ps.org == null ? null : ps.bbBoards[ps.org];
    final open = b?.open ?? const <XmRequest>[];
    final closed = [
      for (final q in b?.requests ?? const <XmRequest>[])
        if (!q.status.open) q,
    ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.bloodbank.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: BloodWords.requests,
      rolling: b == null ? null : Text(BloodWords.counts(b), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready && b == null
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : b == null
          ? notRead()
          : open.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: BloodWords.pill, palette: p.palette),
                const SizedBox(height: 8),
                const Txt.title(BloodWords.nothingWaiting),
                const Txt.sub(BloodWords.nothingLine, muted: true),
              ],
            )
          : FloatStack(
              page: _page,
              onPage: (i) => setState(() => _page = i),
              cards: [for (final q in open.take(3)) _requestCard(context, p.palette, q, now, () => _open(q))],
            ),
      sections: [
        if (failed && b != null) const Txt.sub(BloodWords.cantRead, muted: true),
        if (b != null && b.paused) Txt.sub(BloodWords.paused, color: c.warningDeep),
        if (open.length > 3)
          Section(
            BloodWords.pill,
            child: ListCard(
              children: [
                for (final q in open.skip(3))
                  ListRow(
                    title: BloodWords.title(q),
                    subtitle: '${BloodWords.state(q.status)} · ${BloodWords.line(q, now)}',
                    leading: const PartnerCircle(RisoGlyph.drop),
                    onTap: () => _open(q),
                  ),
              ],
            ),
          ),
        if (closed.isNotEmpty)
          Section(
            'Closed',
            child: ListCard(
              children: [
                for (final q in closed)
                  ListRow(
                    title: BloodWords.title(q),
                    subtitle: '${BloodWords.state(q.status)} · ${BloodWords.units(q.units, q.component)}',
                    leading: const PartnerCircle(RisoGlyph.records),
                    onTap: () => _open(q),
                  ),
              ],
            ),
          ),
        const Txt.caption(BloodWords.neverDecide),
      ],
      bar: partnerBar(context, ProKind.bloodbank, 1),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- BB1

/// BB1: the shelf by group for one component at a time (in date and free; how many run out within 7 days), every bag
/// soonest to run out first, Add a bag as printed, take one off with its reason. The counter reads it.
class BloodStockPage extends StatefulWidget {
  const BloodStockPage({super.key, this.sampleRole = TeamRole.technician});
  final TeamRole sampleRole;

  @override
  State<BloodStockPage> createState() => _BloodStockPageState();
}

class _BloodStockPageState extends State<BloodStockPage> with BloodRead {
  bool _started = false;
  BloodComponent _component = BloodComponent.packedRedCells;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(bloodOf(context, role: widget.sampleRole), every: const Duration(seconds: 30));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.bloodbank.stock(org);
    if (r.value case final got?) {
      ps.bbStocks[org] = got;
      return null;
    }
    return r.word;
  }

  Future<void> _add(String org) async {
    var said = '';
    var group = BloodGroup.oPos;
    var component = _component;
    final done = await showPorcelainSheet<bool>(
      context,
      title: BloodWords.addBag,
      builder: (c) => LabFields(
        initial: const {'no': null, 'ml': null, 'from': null, 'till': null},
        builder: (c, f, set) => Stacked([
          const Txt.label(BloodWords.bagNo),
          PzInput(controller: f['no']!, hint: BloodWords.bagHint),
          const Txt.label(BloodWords.groupLabel),
          Wrapped([
            for (final g in BloodGroup.values)
              PzChip(g.label, on: group == g, kind: PorcelainKind.now, onTap: () => set(() => group = g)),
          ]),
          const Txt.label(BloodWords.components),
          Wrapped([
            for (final x in BloodComponent.values)
              PzChip(x.label, on: component == x, kind: PorcelainKind.now, onTap: () => set(() => component = x)),
          ]),
          const Txt.label(BloodWords.volume),
          PzInput(controller: f['ml']!, hint: '350', keyboardType: TextInputType.number),
          const Txt.label(BloodWords.collected),
          PzInput(controller: f['from']!, hint: BloodWords.dateHint, keyboardType: TextInputType.datetime),
          const Txt.label(BloodWords.expires),
          PzInput(controller: f['till']!, hint: BloodWords.dateHint, keyboardType: TextInputType.datetime),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: BloodWords.save,
            expand: true,
            onPressed: () async {
              final from = readBagDate(f['from']!.text), till = readBagDate(f['till']!.text);
              final mlText = f['ml']!.text.trim();
              final ml = mlText.isEmpty ? null : int.tryParse(mlText);
              if (from == null) return set(() => said = BloodWords.refusal('field_invalid:collected'));
              if (till == null) return set(() => said = BloodWords.refusal('field_invalid:expires'));
              if (mlText.isNotEmpty && ml == null) return set(() => said = BloodWords.refusal('field_invalid:volume'));
              final r = await ps.bloodbank.addBag(
                org,
                bagNo: f['no']!.text,
                group: group,
                component: component,
                volumeMl: ml,
                collectedOn: from,
                expiresOn: till,
              );
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = BloodWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done == true && mounted) await read();
  }

  Future<void> _takeOff(BloodBag b) async {
    final w = await bloodWords(context, b.bagNo, BloodWords.takeOffLine, BloodWords.reasonHint, BloodWords.takeOff);
    if (w == null || !mounted) return;
    final r = await ps.bloodbank.discard(b.id, w);
    if (!mounted) return;
    setState(() => _said = r.ok ? null : BloodWords.refusal(r.word));
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final org = ps.org;
    final s = org == null ? null : ps.bbStocks[org];
    final may = s?.mayChange ?? false;
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: BloodWords.stockPill, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: BloodWords.stock,
      rolling: s == null ? null : Text(BloodWords.shelf(s), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready && s == null
          ? const Skeleton(child: SkeletonBlock(height: 200))
          : s == null
          ? notRead()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrapped([
                  for (final x in BloodComponent.values)
                    PzChip(
                      x.label,
                      on: _component == x,
                      kind: PorcelainKind.now,
                      onTap: () => setState(() => _component = x),
                    ),
                ]),
                const SizedBox(height: 16),
                _Shelf(stock: s, component: _component, columns: big ? 2 : 4),
                if (may && org != null) ...[
                  const SizedBox(height: 16),
                  CapsuleButton(label: BloodWords.addBag, expand: true, onPressed: () => unawaited(_add(org))),
                ],
              ],
            ),
      sections: [
        if (failed && s != null) const Txt.sub(BloodWords.cantRead, muted: true),
        if (s != null && !may) const Txt.caption(BloodWords.counterLine),
        if (s != null && s.expired > 0) Txt.sub(BloodWords.expired(s.expired), color: c.warningDeep),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
        if (s != null && s.bags.isEmpty)
          const Stacked([Txt.title(BloodWords.emptyShelf), Txt.sub(BloodWords.emptyLine, muted: true)], gap: 4),
        if (s != null && s.bags.isNotEmpty)
          Section(
            BloodWords.bags,
            child: ListCard(
              children: [
                for (final b in s.bags)
                  ListRow(
                    title: BloodWords.bagTitle(b),
                    subtitle: BloodWords.bagLine(b, now),
                    leading: PartnerCircle(b.status == BagStatus.available ? RisoGlyph.drop : RisoGlyph.records),
                    onTap: may && b.status == BagStatus.available ? () => unawaited(_takeOff(b)) : null,
                  ),
              ],
            ),
          ),
      ],
      bar: partnerBar(context, ProKind.bloodbank, 2),
    );
  }
}

/// The eight groups for one component, as tiles: how many bags are free and in date, and how many run out soon.
class _Shelf extends StatelessWidget {
  const _Shelf({required this.stock, required this.component, required this.columns});
  final BloodStock stock;
  final BloodComponent component;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final w = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final g in BloodGroup.values)
              Builder(
                builder: (context) {
                  final n = stock.of(g, component);
                  final soon = stock.counts
                      .where((x) => x.group == g && x.component == component)
                      .fold(0, (a, x) => a + x.expiring);
                  return Semantics(
                    container: true,
                    label: '${g.label}: ${BloodWords.tile(n)}${soon > 0 ? ', ${BloodWords.soonLong(soon)}' : ''}',
                    excludeSemantics: true,
                    child: Container(
                      width: w,
                      padding: const EdgeInsets.all(12),
                      decoration: ShapeDecoration(
                        color: n == 0 ? c.card : p.palette.fill,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(PorcelainRadius.tileIcon),
                          side: BorderSide(color: c.hairline),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(g.label, style: PorcelainText.title.copyWith(color: n == 0 ? c.muted : p.palette.deep)),
                          Text(BloodWords.tile(n), style: PorcelainText.body.copyWith(color: c.ink), maxLines: 1),
                          // every tile keeps the third line, so a row stays one height
                          Text(
                            soon > 0 ? BloodWords.soon(soon) : ' ',
                            style: PorcelainText.body.copyWith(color: c.warningDeep),
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ BB1-one

/// One request: who it's for (from the doctor's visit), what she asked for and her words, the steps; the next step by
/// the right person (the counter marks the sample in; the owner or a technician cross-match, reserve, issue, decline).
class BloodRequestPage extends StatefulWidget {
  const BloodRequestPage({super.key, this.sampleRequest, this.sampleRole = TeamRole.technician});
  final String? sampleRequest;
  final TeamRole sampleRole;

  @override
  State<BloodRequestPage> createState() => _BloodRequestPageState();
}

class _BloodRequestPageState extends State<BloodRequestPage> with BloodRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(bloodOf(context, role: widget.sampleRole, request: widget.sampleRequest));
  }

  @override
  Future<String?> load(String org) async {
    final r = await ps.bloodbank.board(org);
    final s = await ps.bloodbank.stock(org);
    if (s.value case final got?) ps.bbStocks[org] = got;
    if (r.value case final got?) {
      ps.bbBoards[org] = got;
      return null;
    }
    return r.word;
  }

  XmRequest? get _q {
    final b = ps.org == null ? null : ps.bbBoards[ps.org];
    return b?.requests.where((q) => q.id == ps.bbOpen).firstOrNull;
  }

  Future<void> _step(XmRequest q, String step, {String? words, List<String>? bags}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.bloodbank.step(q.id, step, words: words, bags: bags);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!r.ok) _said = BloodWords.refusal(r.word);
    });
    if (r.ok) unawaited(HapticFeedback.lightImpact());
    await read();
  }

  Future<void> _reserve(XmRequest q) async {
    final s = ps.org == null ? null : ps.bbStocks[ps.org];
    final free = [
      for (final b in s?.bags ?? const <BloodBag>[])
        if (b.status == BagStatus.available && !b.expired && b.component == q.component) b,
    ];
    final held = q.bags.where((b) => b.status == BagStatus.reserved).length;
    final room = q.units - held;
    var picked = <String>{};
    var said = '';
    final got = await showPorcelainSheet<(List<String>, String?)>(
      context,
      title: BloodWords.reserve,
      builder: (c) => LabFields(
        initial: const {'w': null},
        builder: (c, f, set) => Stacked([
          Txt.sub(BloodWords.pickLine(q, held), muted: true),
          const Txt.caption(BloodWords.neverDecide),
          if (free.isEmpty)
            const Txt.sub(BloodWords.noBags, muted: true)
          else
            ListCard(
              children: [
                for (final b in free)
                  ListRow(
                    title: BloodWords.bagTitle(b),
                    subtitle: 'runs out ${BloodWords.date(b.expiresOn)}',
                    leading: PartnerCircle(picked.contains(b.id) ? RisoGlyph.check : RisoGlyph.drop),
                    chevron: false,
                    onTap: () => set(() {
                      if (picked.contains(b.id)) {
                        picked = {...picked}..remove(b.id);
                      } else if (picked.length < room) {
                        picked = {...picked, b.id};
                      }
                    }),
                  ),
              ],
            ),
          if (picked.isNotEmpty && picked.length < room) ...[
            const Txt.label(BloodWords.shortWhy),
            PzInput(controller: f['w']!, hint: BloodWords.shortHint, lines: 2),
          ],
          if (said.isNotEmpty) Txt.sub(said, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: picked.isEmpty ? BloodWords.reserve : BloodWords.reserveN(picked.length),
            expand: true,
            onPressed: picked.isEmpty
                ? null
                : () {
                    final w = f['w']!.text.trim();
                    if (picked.length < room && w.length < 2) {
                      return set(() => said = BloodWords.refusal('field_invalid:words'));
                    }
                    Navigator.of(c).pop((picked.toList(), picked.length < room ? w : null));
                  },
          ),
        ]),
      ),
    );
    if (got == null || !mounted) return;
    await _step(q, 'reserve', bags: got.$1, words: got.$2);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final q = _q;
    if (q == null) {
      return DetailScaffold(
        title: BloodWords.requests,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 200)) else notRead()],
      );
    }
    final b = ps.org == null ? null : ps.bbBoards[ps.org];
    final staff = b != null && (b.role == TeamRole.owner || b.role == TeamRole.technician);
    Future<void> decline() async {
      final w = await bloodWords(
        context,
        BloodWords.declineAsk,
        BloodWords.declineLine,
        BloodWords.declineHint,
        BloodWords.decline,
      );
      if (w != null && mounted) await _step(q, 'decline', words: w);
    }

    final action = switch (q.status) {
      XmStatus.sent => dock(BloodWords.sampleIn, () => unawaited(_step(q, 'sample')), busy: _busy),
      XmStatus.sampleReceived when staff => dock2(
        BloodWords.matched,
        _busy ? null : () => unawaited(_step(q, 'matched')),
        BloodWords.decline,
        _busy ? null : () => unawaited(decline()),
      ),
      XmStatus.crossMatched || XmStatus.short when staff => dock2(
        BloodWords.reserve,
        _busy ? null : () => unawaited(_reserve(q)),
        q.status == XmStatus.short ? BloodWords.decline : BloodWords.short,
        _busy
            ? null
            : () async {
                if (q.status == XmStatus.short) return decline();
                final w = await bloodWords(
                  context,
                  BloodWords.shortAsk,
                  BloodWords.shortLine,
                  BloodWords.shortHint,
                  BloodWords.send,
                );
                if (w != null && mounted) await _step(q, 'short', words: w);
              },
      ),
      XmStatus.reserved when staff => dock(BloodWords.issue, () async {
        if (await bloodAsk(context, BloodWords.issueAsk, BloodWords.issueLine, BloodWords.issueYes)) {
          await _step(q, 'issue');
        }
      }, busy: _busy),
      _ => null,
    };
    final step = BloodWords.step(q.status);
    return DetailScaffold(
      title: BloodWords.title(q),
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: q.urgent ? BloodWords.urgent : q.component.label, palette: p.palette),
            StatePill(BloodWords.state(q.status), tone: BloodWords.tone(q.status)),
          ],
        ),
        Txt.title(BloodWords.units(q.units, q.component)),
        Txt.sub('${BloodWords.needed(q, now)} · ${BloodWords.group(q.group)}', muted: true),
        Txt.sub(BloodWords.doctor(q), muted: true),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(BloodWords.cantRead, muted: true),
        if (step >= 0) StatusLine(steps: [for (final x in BloodWords.steps) (x, null)], current: step),
        if (q.note case final n?) Section(BloodWords.theirWords, child: PorcelainCard(child: Txt.sub(n))),
        if (q.bankWords case final w?) Section(BloodWords.yourWords, child: PorcelainCard(child: Txt.sub(w))),
        if (q.matchedBy case final m?) Txt.sub(BloodWords.matchedBy(m), muted: true),
        if (q.bags.isNotEmpty)
          Section(
            BloodWords.bagsHeld,
            child: ListCard(
              children: [
                for (final bag in q.bags)
                  ListRow(
                    title: BloodWords.bagTitle(bag),
                    subtitle: BloodWords.bagLine(bag, now),
                    leading: const PartnerCircle(RisoGlyph.drop),
                  ),
              ],
            ),
          ),
        if (BloodWords.held(q, now) case final h when h.isNotEmpty) Txt.sub(h, muted: true),
        const Txt.caption(BloodWords.consent),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

/// The day a request is needed on, as India's date.
DateTime bloodToday() => istDay(clock.now());
