// An equipment rental shop's work (plan "Partners": E1 what's free, deposits and returns, each item's cleaning record;
// deep 14; look 6f). In the real app every screen here runs on `20261224220000_equipment` (deployed 2026-12-24,
// EQ-01–EQ-10): the shop's own items as it names them (serial as printed, rent a day, deposit); an item goes out only
// after a cleaning is recorded since it last came back; a patient's rental confirmed with a free item of its kind (held),
// handed over with the deposit as taken, back with its condition in the shop's words and the deposit given back. A rider
// sees only what's confirmed or out. We never say which equipment a person needs: their doctor does.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/equipment.dart';
import '../../features/partners/equipment_memory.dart';
import '../../features/partners/orders.dart' show rupees;
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners1_core.dart' show PartnerToday;
import 'partners4_lab.dart' show LabFields;

const _part = 'Equipment rentals';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.equipment, b);

final List<ScreenEntry> equipmentScreens = [
  _e('EQ-home', 'Today: equipment rentals', (c) => const PartnerToday(sampleKind: ProKind.equipment)),
  _e('E1-req', 'Rentals', (c) => const EquipRentalsPage()),
  _e('E1-rider', 'Rentals, as the rider', (c) => const EquipRentalsPage(sampleRole: TeamRole.delivery)),
  _e('E1', 'Your items and their cleaning', (c) => const EquipItemsPage()),
  _e('E1-owner', 'Your items, as the owner', (c) => const EquipItemsPage(sampleRole: TeamRole.owner)),
  _e('E1-one', 'One rental: asked', (c) => const EquipRentalPage(sampleRental: 'rent-1')),
  _e('E1-out', 'One rental: out with them', (c) => const EquipRentalPage(sampleRental: 'rent-2')),
];

/// Every word of the shop's side, in one place.
abstract final class EquipWords {
  static const rentals = 'Rentals';
  static const pill = 'Rentals';
  static const rental = 'Rental';
  static const open = 'Open';
  static const items = 'Your items';
  static const itemsPill = 'Items';

  static String counts(EqBoard b) {
    final asked = b.rentals.where((r) => r.status == RentStatus.asked).length;
    final confirmed = b.rentals.where((r) => r.status == RentStatus.confirmed).length;
    final out = b.rentals.where((r) => r.status == RentStatus.out).length;
    return [
      if (asked > 0) '$asked asked',
      if (confirmed > 0) '$confirmed to hand over',
      if (out > 0) '$out out',
      if (b.toClean.isNotEmpty) '${b.toClean.length} to clean',
    ].join(' · ');
  }

  static String shelf(EqBoard b) {
    final free = b.items.where((i) => i.status == ItemStatus.free).length;
    return [
      free == 1 ? '1 free' : '$free free',
      if (b.toClean.isNotEmpty) '${b.toClean.length} to clean',
      if (b.items.any((i) => i.status == ItemStatus.out))
        '${b.items.where((i) => i.status == ItemStatus.out).length} out',
    ].join(' · ');
  }

  static const nothingWaiting = 'No rental waiting';
  static const nothingLine = 'People who ask your shop for a wheelchair, a bed or oxygen come here.';
  static const riderNothing = 'Nothing to take or collect right now.';

  static String state(RentStatus s) => switch (s) {
    RentStatus.asked => 'Asked',
    RentStatus.confirmed => 'To hand over',
    RentStatus.out => 'Out with them',
    RentStatus.returned => 'Back',
    RentStatus.declined => 'Declined',
    RentStatus.cancelled => 'Cancelled',
  };
  static Tone tone(RentStatus s) => switch (s) {
    RentStatus.asked => Tone.waiting,
    RentStatus.confirmed || RentStatus.out => Tone.now,
    RentStatus.returned => Tone.done,
    RentStatus.declined || RentStatus.cancelled => Tone.info,
  };
  static const steps = ['Asked', 'Confirmed', 'Out', 'Back'];
  static int step(RentStatus s) => switch (s) {
    RentStatus.asked => 0,
    RentStatus.confirmed => 1,
    RentStatus.out => 2,
    RentStatus.returned => 3,
    _ => -1,
  };

  static String days(int n) => n == 1 ? '1 day' : '$n days';
  static String from(EqRental r, DateTime now) =>
      'From ${BookCopy.dayInLine(r.fromDay.add(const Duration(hours: 1)), now)}, for ${days(r.days)}';
  static String line(EqRental r, DateTime now) => '${r.kind.label} · ${from(r, now)}';
  static String where(EqRental r) => '${r.address} · ${r.pincode}';
  static String rate(int day, int deposit) => '${rupees(day)} a day · deposit ${rupees(deposit)}';
  static String date(DateTime d) => '${d.day} ${PartnerWords.months[d.month - 1]}';
  static String cleaned(EqCleaning? c) =>
      c == null ? 'No cleaning recorded yet' : 'Cleaned ${date(indiaTime(c.at))} by ${c.by}: ${c.how}';

  static String itemTitle(EqItem i) => [i.name, ?i.serial].join(' · ');
  static String itemState(ItemStatus s) => switch (s) {
    ItemStatus.free => 'Free',
    ItemStatus.held => 'Held for a rental',
    ItemStatus.out => 'Out',
    ItemStatus.cleaning => 'To clean',
    ItemStatus.repair => 'In repair',
    ItemStatus.retired => 'Retired',
  };
  static String itemLine(EqItem i) => [
    itemState(i.status),
    rate(i.dayPaise, i.depositPaise),
    if (i.status != ItemStatus.cleaning || i.cleaned != null) cleaned(i.cleaned),
  ].join(' · ');

  static const toClean = 'To clean';
  static String cleanCount(int n) =>
      n == 0 ? 'Everything is clean' : (n == 1 ? '1 item to clean' : '$n items to clean');
  static const toCleanLine = 'An item goes out only once its cleaning is recorded. The patient sees it.';
  static const byKind = 'Every item';
  static const cleanTitle = 'Record its cleaning';
  static const cleanLine = 'What was done, in your words. It stays with the item and the patient sees it.';
  static const cleanHint = 'Wiped with 70% alcohol, filter changed';
  static const cleanYes = 'Mark it clean';
  static const addItem = 'Add an item';
  static const kindLabel = 'What it is';
  static const nameLabel = 'Its name, as you call it';
  static const nameHint = '5 L oxygen concentrator';
  static const serialLabel = 'Serial, as printed (if any)';
  static const serialHint = 'OC-5L-0021';
  static const dayLabel = 'Rent a day, ₹';
  static const depositLabel = 'Deposit, ₹';
  static const addLine = 'It waits to be cleaned before its first rental.';
  static const save = 'Save';
  static const repair = 'Send it for repair';
  static const retire = 'Retire it';
  static const itemAskLine = 'In repair or retired, it isn’t offered to anyone.';
  static const counterLine = 'You record cleanings. The owner adds items and their prices.';
  static const emptyItems = 'No items yet';
  static const emptyLine = 'Add each item as you rent it out: its name, serial, rent and deposit.';

  // one rental
  static const theirWords = 'Their words';
  static const whereTo = 'Where it goes';
  static const directions = 'Directions';
  static const theItem = 'The item';
  static const deposit = 'Deposit';
  static String depositTaken(int r) => 'Taken at the door: ₹$r';
  static String depositBack(int r) => 'Given back: ₹$r';
  static String outBy(String n) => 'Handed over by $n';
  static String backBy(String n) => 'Collected by $n';
  static const condition = 'How it came back';
  static String declined(String w) => 'You said: $w';
  static const give = 'Give them one';
  static const giveLine = 'Only free items of this kind, each cleaned since it last came back. It’s held for them.';
  static String noneFree(EqKind k) =>
      'No free ${k.label.toLowerCase()} right now. Clean one, or decline in your words.';
  static const hold = 'Hold it for them';
  static const decline = 'Decline';
  static const declineAsk = 'Decline this rental?';
  static const declineLine = 'Say why, in your words. They see it as you write it. A held item is free again.';
  static const declineHint = 'All our concentrators are out this week.';
  static const handOver = 'Mark it handed over';
  static const handOverLine = 'The deposit as you took it at the door. Paying in the app switches on soon.';
  static const handOverYes = 'Handed over';
  static const takenLabel = 'Deposit taken, ₹';
  static const backAsk = 'Mark it back';
  static const backLine = 'It waits to be cleaned before anyone else gets it.';
  static const conditionHint = 'Working, a scratch on the side';
  static const backLabel = 'Deposit given back, ₹';
  static const backYes = 'It’s back';
  static const notNow = 'Not now';
  static const riderLine = 'You see where to take it and collect it. The shop decides who gets what.';

  static const paused = 'New rentals are paused: a required licence has lapsed. Change it in Licences.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for others in your shop.';
  static const notInOrg = 'You’re not in a rental shop’s team yet.';

  static String refusal(String? w) => switch (w) {
    'item_exists' => 'An item with that serial is already on your list.',
    'item_busy' => 'It’s held or out. Wait till it’s back.',
    'item_unavailable' => 'That item isn’t free any more. Read again.',
    'not_to_clean' => 'That item doesn’t need cleaning.',
    'field_invalid:name' => 'Give it a name, as you call it.',
    'field_invalid:serial' => 'Type the serial as printed, or leave it empty.',
    'field_invalid:price' => 'Type the rent and the deposit in rupees.',
    'field_invalid:how' => 'Say what was done, in a few words.',
    'field_invalid:words' => 'Say it in your words: they read it.',
    'field_invalid:deposit' => 'Type the deposit as you took it, in rupees.',
    'field_invalid:deposit_back' => 'Type what you gave back. It can’t be more than you took.',
    'not_confirmed' => 'Give them an item first.',
    'not_out' => 'It hasn’t gone out yet.',
    'too_late' => 'This has already moved on.',
    'owner_only' => 'Only the owner changes items.',
    'org_paused' => paused,
    'not_your_part' => notYours,
    'not_in_org' => notInOrg,
    'not_found' => 'This isn’t here any more.',
    'off' => 'Equipment rentals switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

int? _rupeesTyped(String t) {
  final s = t.trim().replaceAll(',', '').replaceAll('₹', '');
  return s.isEmpty ? null : int.tryParse(s);
}

/// The shop open in the real app, or Sahara Medical Rentals in memory (the atlas), signed in as [role].
LivePartners equipOf(BuildContext context, {TeamRole role = TeamRole.counter, String? rental}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  return LivePartners.sample(
    org: MemoryEquipmentService.org,
    equipment: MemoryEquipmentService.sample(role: role),
  )..eqOpen = rental;
}

/// Reads the shop's board once a screen opens and every [every]; keeps the last good read (cache-first).
mixin EquipRead<T extends StatefulWidget> on State<T> {
  late LivePartners ps;
  bool ready = false;
  bool failed = false;
  String? refusal;
  bool _reading = false;
  Timer? _tick;

  EqBoard? get board => ps.org == null ? null : ps.eqBoards[ps.org];

  void startReading(LivePartners p, {Duration every = const Duration(seconds: 20)}) {
    ps = p;
    unawaited(read());
    _tick = Timer.periodic(every, (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (_reading) return;
    _reading = true;
    if (ps.orgs == null || !(ps.orgs!.any((o) => o.id == ps.org && o.kind == ProKind.equipment))) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        if (!list.any((o) => o.id == ps.org && o.kind == ProKind.equipment)) {
          ps.org = list.where((o) => o.kind == ProKind.equipment).firstOrNull?.id ?? ps.org;
        }
      }
    }
    final org = ps.org;
    String? w = 'not_in_org';
    if (org != null) {
      final r = await ps.equipment.board(org);
      if (r.value case final got?) ps.eqBoards[org] = got;
      w = r.word;
    }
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
        'not_your_part' => EquipWords.notYours,
        'not_in_org' => EquipWords.notInOrg,
        'off' => EquipWords.refusal('off'),
        _ => EquipWords.neverRead,
      }, muted: true),
      if (refusal != 'not_your_part' && refusal != 'not_in_org' && refusal != 'off') ...[
        const SizedBox(height: 12),
        CapsuleButton(label: EquipWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
      ],
    ],
  );

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// A sheet that asks for the shop's own words; null when closed.
Future<String?> _wordsSheet(BuildContext context, String title, String line, String hint, String yes) =>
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

Widget _rentalCard(RolePalette pal, EqRental r, DateTime now, VoidCallback onOpen) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        KindPill(label: r.kind.label, palette: pal),
        StatePill(EquipWords.state(r.status), tone: EquipWords.tone(r.status)),
      ],
    ),
    const SizedBox(height: 8),
    Txt.title(r.forName),
    Txt.sub(EquipWords.from(r, now), muted: true),
    const SizedBox(height: 16),
    CapsuleButton(label: 'Open', expand: true, onPressed: onOpen),
  ],
);

// ------------------------------------------------------------------------------------------------------------- E1-req

/// E1's rentals: what's waiting first (asked, then to hand over, then out), by the day they start; closed ones for 14
/// days. A rider sees only what's confirmed or out.
class EquipRentalsPage extends StatefulWidget {
  const EquipRentalsPage({super.key, this.sampleRole = TeamRole.counter});
  final TeamRole sampleRole;

  @override
  State<EquipRentalsPage> createState() => _EquipRentalsPageState();
}

class _EquipRentalsPageState extends State<EquipRentalsPage> with EquipRead {
  bool _started = false;
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(equipOf(context, role: widget.sampleRole), every: const Duration(seconds: 15));
  }

  void _open(EqRental r) {
    ps.eqOpen = r.id;
    to(context, 'E1-one');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final b = board;
    final open = b?.open ?? const <EqRental>[];
    final closed = [
      for (final r in b?.rentals ?? const <EqRental>[])
        if (!r.status.open) r,
    ];
    final rider = b?.role == TeamRole.delivery;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.equipment.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: EquipWords.rentals,
      rolling: b == null || EquipWords.counts(b).isEmpty
          ? null
          : Text(EquipWords.counts(b), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready && b == null
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : b == null
          ? notRead()
          : open.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: EquipWords.pill, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(rider ? EquipWords.riderNothing : EquipWords.nothingWaiting),
                if (!rider) const Txt.sub(EquipWords.nothingLine, muted: true),
              ],
            )
          : FloatStack(
              page: _page,
              onPage: (i) => setState(() => _page = i),
              cards: [for (final r in open.take(3)) _rentalCard(p.palette, r, now, () => _open(r))],
            ),
      sections: [
        if (failed && b != null) const Txt.sub(EquipWords.cantRead, muted: true),
        if (b != null && b.paused) Txt.sub(EquipWords.paused, color: c.warningDeep),
        if (rider) const Txt.caption(EquipWords.riderLine),
        if (open.length > 3)
          Section(
            EquipWords.pill,
            child: ListCard(
              children: [
                for (final r in open.skip(3))
                  ListRow(
                    title: r.forName,
                    subtitle: '${EquipWords.state(r.status)} · ${EquipWords.line(r, now)}',
                    leading: const PartnerCircle(RisoGlyph.pressure),
                    onTap: () => _open(r),
                  ),
              ],
            ),
          ),
        if (closed.isNotEmpty)
          Section(
            'Closed',
            child: ListCard(
              children: [
                for (final r in closed)
                  ListRow(
                    title: r.forName,
                    subtitle: '${EquipWords.state(r.status)} · ${r.kind.label}',
                    leading: const PartnerCircle(RisoGlyph.records),
                    onTap: () => _open(r),
                  ),
              ],
            ),
          ),
      ],
      bar: partnerBar(context, ProKind.equipment, 1),
    );
  }
}

// ----------------------------------------------------------------------------------------------------------------- E1

/// E1: every item as the shop names it, what's waiting to be cleaned first (record a cleaning in your words), then
/// every item by kind with its rent, deposit and last cleaning. The owner adds items, sends one for repair or retires it.
class EquipItemsPage extends StatefulWidget {
  const EquipItemsPage({super.key, this.sampleRole = TeamRole.counter});
  final TeamRole sampleRole;

  @override
  State<EquipItemsPage> createState() => _EquipItemsPageState();
}

class _EquipItemsPageState extends State<EquipItemsPage> with EquipRead {
  bool _started = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(equipOf(context, role: widget.sampleRole), every: const Duration(seconds: 30));
  }

  Future<void> _clean(EqItem i) async {
    final w = await _wordsSheet(
      context,
      EquipWords.cleanTitle,
      EquipWords.cleanLine,
      EquipWords.cleanHint,
      EquipWords.cleanYes,
    );
    if (w == null || !mounted) return;
    final r = await ps.equipment.clean(i.id, w);
    if (!mounted) return;
    setState(() => _said = r.ok ? null : EquipWords.refusal(r.word));
    if (r.ok) unawaited(HapticFeedback.lightImpact());
    await read();
  }

  Future<void> _add(String org) async {
    var said = '';
    var kind = EqKind.oxygenConcentrator;
    final done = await showPorcelainSheet<bool>(
      context,
      title: EquipWords.addItem,
      builder: (c) => LabFields(
        initial: const {'name': null, 'serial': null, 'day': null, 'deposit': null},
        builder: (c, f, set) => Stacked([
          const Txt.label(EquipWords.kindLabel),
          Wrapped([
            for (final k in EqKind.values)
              PzChip(k.label, on: kind == k, kind: PorcelainKind.now, onTap: () => set(() => kind = k)),
          ]),
          const Txt.label(EquipWords.nameLabel),
          PzInput(controller: f['name']!, hint: EquipWords.nameHint),
          const Txt.label(EquipWords.serialLabel),
          PzInput(controller: f['serial']!, hint: EquipWords.serialHint),
          const Txt.label(EquipWords.dayLabel),
          PzInput(controller: f['day']!, hint: '350', keyboardType: TextInputType.number),
          const Txt.label(EquipWords.depositLabel),
          PzInput(controller: f['deposit']!, hint: '10000', keyboardType: TextInputType.number),
          const Txt.caption(EquipWords.addLine),
          if (said.isNotEmpty)
            Semantics(liveRegion: true, child: Txt.sub(said, color: Porcelain.of(c).colors.warningDeep)),
          CapsuleButton(
            label: EquipWords.save,
            expand: true,
            onPressed: () async {
              final day = _rupeesTyped(f['day']!.text), dep = _rupeesTyped(f['deposit']!.text);
              if (day == null || dep == null) return set(() => said = EquipWords.refusal('field_invalid:price'));
              final serial = f['serial']!.text.trim();
              final r = await ps.equipment.saveItem(
                org,
                null,
                kind: kind,
                name: f['name']!.text,
                serial: serial.isEmpty ? null : serial,
                dayPaise: day * 100,
                depositPaise: dep * 100,
              );
              if (!c.mounted) return;
              if (r.ok) {
                Navigator.of(c).pop(true);
              } else {
                set(() => said = EquipWords.refusal(r.word));
              }
            },
          ),
        ]),
      ),
    );
    if (done == true && mounted) await read();
  }

  Future<void> _change(String org, EqItem i) async {
    final to = await showPorcelainSheet<ItemStatus>(
      context,
      title: EquipWords.itemTitle(i),
      builder: (c) => Stacked([
        const Txt.sub(EquipWords.itemAskLine, muted: true),
        CapsuleButton(label: EquipWords.repair, expand: true, onPressed: () => Navigator.of(c).pop(ItemStatus.repair)),
        CapsuleButton(
          label: EquipWords.retire,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(ItemStatus.retired),
        ),
      ]),
    );
    if (to == null || !mounted) return;
    final r = await ps.equipment.saveItem(
      org,
      i.id,
      kind: i.kind,
      name: i.name,
      serial: i.serial,
      dayPaise: i.dayPaise,
      depositPaise: i.depositPaise,
      status: to,
    );
    if (!mounted) return;
    setState(() => _said = r.ok ? null : EquipWords.refusal(r.word));
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final org = ps.org;
    final b = board;
    final owner = b?.role == TeamRole.owner;
    final mayClean = b?.mayRun ?? false;
    final toClean = [
      for (final i in b?.items ?? const <EqItem>[])
        if (i.status == ItemStatus.cleaning || i.status == ItemStatus.repair) i,
    ];
    final rest = [
      for (final i in b?.items ?? const <EqItem>[])
        if (i.status != ItemStatus.cleaning && i.status != ItemStatus.repair) i,
    ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: EquipWords.itemsPill, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: EquipWords.items,
      rolling: b == null ? null : Text(EquipWords.shelf(b), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !ready && b == null
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : b == null
          ? notRead()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: EquipWords.itemsPill, palette: p.palette),
                const SizedBox(height: 8),
                Txt.title(EquipWords.cleanCount(toClean.length)),
                const Txt.sub(EquipWords.toCleanLine, muted: true),
                if (owner && org != null) ...[
                  const SizedBox(height: 16),
                  CapsuleButton(label: EquipWords.addItem, expand: true, onPressed: () => unawaited(_add(org))),
                ],
              ],
            ),
      sections: [
        if (failed && b != null) const Txt.sub(EquipWords.cantRead, muted: true),
        if (b != null && !owner && mayClean) const Txt.caption(EquipWords.counterLine),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
        if (toClean.isNotEmpty)
          Section(
            EquipWords.toClean,
            child: ListCard(
              children: [
                for (final i in toClean)
                  ListRow(
                    title: EquipWords.itemTitle(i),
                    subtitle: EquipWords.itemLine(i),
                    leading: const PartnerCircle(RisoGlyph.drop),
                    onTap: mayClean ? () => unawaited(_clean(i)) : null,
                  ),
              ],
            ),
          ),
        if (b != null && b.items.isEmpty)
          const Stacked([Txt.title(EquipWords.emptyItems), Txt.sub(EquipWords.emptyLine, muted: true)], gap: 4),
        if (rest.isNotEmpty)
          Section(
            EquipWords.byKind,
            child: ListCard(
              children: [
                for (final i in rest)
                  ListRow(
                    title: EquipWords.itemTitle(i),
                    subtitle: '${i.kind.label} · ${EquipWords.itemLine(i)}',
                    leading: PartnerCircle(i.status == ItemStatus.free ? RisoGlyph.check : RisoGlyph.pressure),
                    onTap: owner && org != null && i.status == ItemStatus.free
                        ? () => unawaited(_change(org, i))
                        : null,
                  ),
              ],
            ),
          ),
      ],
      bar: partnerBar(context, ProKind.equipment, 2),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- E1-one

/// One rental: who, what kind, from when and for how long, where it goes, their words; the steps by the right person
/// (the counter or owner give them a free item or decline; anyone hands it over with the deposit as taken and takes it
/// back with its condition).
class EquipRentalPage extends StatefulWidget {
  const EquipRentalPage({super.key, this.sampleRental, this.sampleRole = TeamRole.counter});
  final String? sampleRental;
  final TeamRole sampleRole;

  @override
  State<EquipRentalPage> createState() => _EquipRentalPageState();
}

class _EquipRentalPageState extends State<EquipRentalPage> with EquipRead {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(equipOf(context, role: widget.sampleRole, rental: widget.sampleRental));
  }

  EqRental? get _r => board?.rentals.where((r) => r.id == ps.eqOpen).firstOrNull;

  Future<void> _step(EqRental r, String step, {String? item, String? words, int? rupees}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final a = await ps.equipment.step(r.id, step, item: item, words: words, rupees: rupees);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!a.ok) _said = EquipWords.refusal(a.word);
    });
    if (a.ok) unawaited(HapticFeedback.lightImpact());
    await read();
  }

  Future<void> _give(EqRental r) async {
    final free = [
      for (final i in board?.items ?? const <EqItem>[])
        if (i.status == ItemStatus.free && i.kind == r.kind) i,
    ];
    final picked = await showPorcelainSheet<String>(
      context,
      title: EquipWords.give,
      builder: (c) => Stacked([
        const Txt.sub(EquipWords.giveLine, muted: true),
        if (free.isEmpty)
          Txt.sub(EquipWords.noneFree(r.kind), muted: true)
        else
          ListCard(
            children: [
              for (final i in free)
                ListRow(
                  title: EquipWords.itemTitle(i),
                  subtitle: '${EquipWords.rate(i.dayPaise, i.depositPaise)} · ${EquipWords.cleaned(i.cleaned)}',
                  leading: const PartnerCircle(RisoGlyph.check),
                  chevron: false,
                  onTap: () => Navigator.of(c).pop(i.id),
                ),
            ],
          ),
      ]),
    );
    if (picked == null || !mounted) return;
    await _step(r, 'confirm', item: picked);
  }

  Future<void> _decline(EqRental r) async {
    final w = await _wordsSheet(
      context,
      EquipWords.declineAsk,
      EquipWords.declineLine,
      EquipWords.declineHint,
      EquipWords.decline,
    );
    if (w != null && mounted) await _step(r, 'decline', words: w);
  }

  Future<void> _handOver(EqRental r) async {
    var said = '';
    final got = await showPorcelainSheet<int>(
      context,
      title: EquipWords.handOver,
      builder: (c) => LabFields(
        initial: {'d': r.depositPaise == null ? null : '${r.depositPaise! ~/ 100}'},
        builder: (c, f, set) => Stacked([
          const Txt.sub(EquipWords.handOverLine, muted: true),
          const Txt.label(EquipWords.takenLabel),
          PzInput(controller: f['d']!, hint: '10000', keyboardType: TextInputType.number),
          if (said.isNotEmpty) Txt.sub(said, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: EquipWords.handOverYes,
            expand: true,
            onPressed: () {
              final v = _rupeesTyped(f['d']!.text);
              if (v == null) return set(() => said = EquipWords.refusal('field_invalid:deposit'));
              Navigator.of(c).pop(v);
            },
          ),
        ]),
      ),
    );
    if (got != null && mounted) await _step(r, 'out', rupees: got);
  }

  Future<void> _back(EqRental r) async {
    var said = '';
    final got = await showPorcelainSheet<(String, int)>(
      context,
      title: EquipWords.backAsk,
      builder: (c) => LabFields(
        initial: {'w': null, 'd': r.depositTaken == null ? null : '${r.depositTaken}'},
        builder: (c, f, set) => Stacked([
          const Txt.sub(EquipWords.backLine, muted: true),
          const Txt.label(EquipWords.condition),
          PzInput(controller: f['w']!, hint: EquipWords.conditionHint, lines: 2),
          const Txt.label(EquipWords.backLabel),
          PzInput(controller: f['d']!, hint: '10000', keyboardType: TextInputType.number),
          if (said.isNotEmpty) Txt.sub(said, color: Porcelain.of(c).colors.warningDeep),
          CapsuleButton(
            label: EquipWords.backYes,
            expand: true,
            onPressed: () {
              final v = _rupeesTyped(f['d']!.text);
              if (v == null || v > (r.depositTaken ?? 0)) {
                return set(() => said = EquipWords.refusal('field_invalid:deposit_back'));
              }
              Navigator.of(c).pop((f['w']!.text, v));
            },
          ),
        ]),
      ),
    );
    if (got != null && mounted) await _step(r, 'back', words: got.$1, rupees: got.$2);
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final now = clock.now();
    final r = _r;
    if (r == null) {
      return DetailScaffold(
        title: EquipWords.rentals,
        onBack: () => back(context),
        sections: [if (!ready) const Skeleton(child: SkeletonBlock(height: 200)) else notRead()],
      );
    }
    final runs = board?.mayRun ?? false;
    final action = switch (r.status) {
      RentStatus.asked when runs => dock2(
        EquipWords.give,
        _busy ? null : () => unawaited(_give(r)),
        EquipWords.decline,
        _busy ? null : () => unawaited(_decline(r)),
      ),
      RentStatus.confirmed when runs => dock2(
        EquipWords.handOver,
        _busy ? null : () => unawaited(_handOver(r)),
        EquipWords.decline,
        _busy ? null : () => unawaited(_decline(r)),
      ),
      RentStatus.confirmed => dock(EquipWords.handOver, () => unawaited(_handOver(r)), busy: _busy),
      RentStatus.out => dock(EquipWords.backAsk, () => unawaited(_back(r)), busy: _busy),
      _ => null,
    };
    final step = EquipWords.step(r.status);
    return DetailScaffold(
      title: r.forName,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: EquipWords.rental, palette: p.palette),
            StatePill(EquipWords.state(r.status), tone: EquipWords.tone(r.status)),
          ],
        ),
        Txt.title(r.item ?? r.kind.label),
        Txt.sub(EquipWords.from(r, now), muted: true),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(EquipWords.cantRead, muted: true),
        if (step >= 0)
          StatusLine(steps: [for (final x in EquipWords.steps) (x, null)], current: step)
        else if (r.reason case final w?)
          Txt.sub(EquipWords.declined(w), muted: true),
        Section(
          EquipWords.whereTo,
          child: PorcelainCard(
            child: Stacked([
              Txt.sub(EquipWords.where(r)),
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(
                  label: EquipWords.directions,
                  tone: CapsuleTone.white,
                  icon: RisoGlyph.pin,
                  onPressed: () => LiveWorld.read(context)?.save(
                    OpenLink(
                      Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '${r.address} ${r.pincode}'}),
                    ),
                  ),
                ),
              ),
            ], gap: 10),
          ),
        ),
        if (r.words case final w?) Section(EquipWords.theirWords, child: PorcelainCard(child: Txt.sub(w))),
        if (r.item != null)
          Section(
            EquipWords.theItem,
            child: ListCard(
              children: [
                ListRow(
                  title: [r.item!, ?r.serial].join(' · '),
                  subtitle: r.dayPaise == null ? null : EquipWords.rate(r.dayPaise!, r.depositPaise ?? 0),
                  leading: const PartnerCircle(RisoGlyph.pressure),
                  below: Txt.caption(EquipWords.cleaned(r.cleaned)),
                ),
              ],
            ),
          ),
        if (r.depositTaken != null)
          Section(
            EquipWords.deposit,
            child: PorcelainCard(
              child: Stacked([
                Txt.sub(EquipWords.depositTaken(r.depositTaken!)),
                if (r.outBy case final n?) Txt.caption(EquipWords.outBy(n)),
                if (r.depositBack case final d?) Txt.sub(EquipWords.depositBack(d)),
                if (r.backBy case final n?) Txt.caption(EquipWords.backBy(n)),
              ], gap: 4),
            ),
          ),
        if (r.condition case final w?) Section(EquipWords.condition, child: PorcelainCard(child: Txt.sub(w))),
        // last, just above the docked buttons
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}
