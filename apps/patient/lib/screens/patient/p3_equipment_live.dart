// Renting equipment (plan "Partners": E1 seen from the patient). In the real app every screen here runs on
// `20261224220000_equipment` (deployed 2026-12-24, EQ-01–EQ-10): the patient asks the one shop they choose (by name,
// never by who pays) for a kind of item it rents, from a day, for how many days, at the address they type, in their own
// words. The shop confirms with an item cleaned since it last came back (the patient sees when and what was done), hands
// it over with the deposit as taken, and takes it back with its condition in its own words. In the atlas Priya's
// wheelchair rental from Sahara Medical Rentals lives in memory.
//
// We never say which equipment a person needs: their doctor does. Paying happens at the door.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/partners/equipment.dart';
import '../../features/partners/orders.dart' show rupees;
import '../atlas.dart';
import '../kit.dart';

const _part = 'Equipment at home';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// EQUIP and EQUIP-mine, in the atlas with Priya's rental in each state.
final List<ScreenEntry> equipmentPatientScreens = [
  _e('EQUIP', 'Rent equipment for home', (c) => LiveRentEquipment(sample: LiveEquipment.sample())),
  _e('EQUIP-when', 'Rent equipment: what and when', (c) {
    return LiveRentEquipment(sample: LiveEquipment.sample(), second: true);
  }),
  _e('EQUIP-mine', 'Your rental, asked', (c) => LiveRentalPage(sample: LiveEquipment.sample(status: RentStatus.asked))),
  _e('EQUIP-held', 'Your rental, held for you', (c) {
    return LiveRentalPage(sample: LiveEquipment.sample(status: RentStatus.confirmed));
  }),
  _e('EQUIP-out', 'Your rental, with you', (c) => LiveRentalPage(sample: LiveEquipment.sample(status: RentStatus.out))),
  _e('EQUIP-back', 'Your rental, back', (c) {
    return LiveRentalPage(sample: LiveEquipment.sample(status: RentStatus.returned));
  }),
  _e('EQUIP-declined', 'Your rental, declined', (c) {
    return LiveRentalPage(sample: LiveEquipment.sample(status: RentStatus.declined));
  }),
];

abstract final class EquipCopy {
  static const title = 'Equipment at home';
  static const lead =
      'A wheelchair, a hospital bed, oxygen and more, rented from a shop near you. Your doctor can tell you what you need.';
  static const byName = 'By name. Never by who pays.';
  static const none = 'No rental shop takes rentals through ApneDoctors here yet.';
  static const noneLine = 'You can still call any shop yourself.';
  static String shopLine(EqShop s) => [
    [for (final k in s.kinds) k.kind.label].join(', '),
    ?s.city,
  ].join(' · ');
  static String freeLine(EqShop s) {
    final free = s.kinds.fold(0, (a, k) => a + k.free);
    return free == 1 ? '1 item free now' : '$free items free now';
  }

  static const next = 'Next';
  static const pickFirst = 'Pick a shop first.';
  static const what = 'What you need';
  static String kind(({EqKind kind, int free, int dayPaise, int depositPaise}) k) =>
      '${k.kind.label} · from ${rupees(k.dayPaise)} a day';
  static String kindLine(({EqKind kind, int free, int dayPaise, int depositPaise}) k) => [
    'Deposit from ${rupees(k.depositPaise)}',
    k.free == 0 ? 'none free right now: they’ll tell you when' : (k.free == 1 ? '1 free now' : '${k.free} free now'),
  ].join(' · ');
  static const from = 'From';
  static const howLong = 'For how many days';
  static String days(int n) => n == 1 ? '1 day' : '$n days';
  static const address = 'Your address';
  static const addressHint = 'House, street, area';
  static const pincode = 'PIN code';
  static const words = 'Anything they should know (optional)';
  static const wordsHint = 'Third floor, no lift';
  static String whatGoes(String shop) =>
      'Only $shop gets this: what you need, from when and for how long, your address and PIN code, and your words '
      'above. Never your card or your records.';
  static String ask(String shop) => 'Ask $shop';
  static const pay = 'Pay the rent and the deposit at the door. Paying in the app switches on soon.';

  static const yours = 'Your rentals';
  static String state(RentStatus s) => switch (s) {
    RentStatus.asked => 'Asked',
    RentStatus.confirmed => 'Held for you',
    RentStatus.out => 'With you',
    RentStatus.returned => 'Back',
    RentStatus.declined => 'Declined',
    RentStatus.cancelled => 'Cancelled',
  };
  static const steps = ['Asked', 'Held', 'With you', 'Back'];
  static String when(EqRental r, DateTime now) =>
      'From ${BookCopy.dayInLine(r.fromDay.add(const Duration(hours: 1)), now)}, for ${days(r.days)}';
  static const asked = 'The shop picks an item cleaned since it last came back. You’ll see it here.';
  static String held(String item) => '$item is held for you';
  static const heldLine = 'They bring it on the day. Pay the rent and the deposit at the door.';
  static const withYou = 'It’s with you';
  static String deposit(int r) => 'Deposit you paid: ₹$r';
  static String depositBack(int r) => 'Deposit given back: ₹$r';
  static const back = 'They took it back';
  static const condition = 'How they said it came back';
  static const theItem = 'The item';
  static String rate(int day, int deposit) => '${rupees(day)} a day · deposit ${rupees(deposit)}';
  static String cleaned(EqCleaning? c, DateTime now) =>
      c == null ? 'No cleaning recorded' : 'Cleaned ${BookCopy.when(c.at, now)} by ${c.by}: ${c.how}';
  static const cleanedWhy = 'Each item is cleaned and recorded before it goes out again.';
  static String declined(String? why) => why == null ? 'The shop couldn’t take this rental.' : 'The shop said: $why';
  static const askAgain = 'Ask again';
  static const cancelled = 'You cancelled this rental.';
  static const cancel = 'Cancel this rental';
  static const cancelAsk = 'Cancel this rental?';
  static const cancelLine = 'The shop is told, and anything held for you goes back.';
  static const cancelYes = 'Yes, cancel';
  static const keep = 'Keep it';
  static const yourWords = 'What you told them';
  static const cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notFound = 'This rental isn’t here any more.';

  static String refusal(String? w) => switch (w) {
    'consent_needed' => 'Agree to your rules for care first (You → Your rules).',
    'parent_needed' => 'A parent’s okay comes first for this.',
    'shop_unavailable' => 'This shop can’t take rentals right now. Pick another.',
    'shop_paused' => 'This shop has paused new rentals. Pick another.',
    'already_asked' => 'You’ve already asked this shop for one. Cancel it first to ask again.',
    'field_invalid:kind' => 'Pick what you need from this shop.',
    'field_invalid:day' => 'Pick a day in the next two weeks.',
    'field_invalid:days' => 'Pick from 1 to 90 days.',
    'field_invalid:address' => 'Type your address: house, street and area.',
    'field_invalid:pincode' => 'Type your 6-digit PIN code.',
    'field_invalid:words' => 'Keep your words under 300 letters.',
    'too_late' => 'It’s already with you, so it can’t be cancelled here. Call the shop.',
    'off' => 'Equipment rentals switch on soon.',
    _ => 'That didn’t go through. Check your connection and try again.',
  };
}

LiveEquipment _equipOf(BuildContext context, LiveEquipment? sample) =>
    LiveWorld.maybeOf(context)?.equipment ?? sample ?? LiveEquipment.sample();

/// Reads the patient's rentals, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveEquipment? _o;
  LiveEquipment get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveEquipment s, {bool repeat = true}) {
    _o = s;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(read()));
  }

  Future<void> read() async {
    if (reading) return;
    reading = true;
    final r = await o.service.mine();
    if (!mounted) return;
    setState(() {
      reading = false;
      if (r.value case final got?) {
        o.kept = got;
        failed = null;
      } else {
        failed = r.word;
      }
    });
  }

  bool get waitingFirst => !started || (o.kept == null && failed == null);

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------------------------------------------- EQUIP

/// EQUIP: pick one shop, then what you need, from when, for how long, your address and your words; ask, and the rental
/// opens as it moves (EQUIP-mine).
class LiveRentEquipment extends StatefulWidget {
  const LiveRentEquipment({super.key, this.sample, this.second = false});
  final LiveEquipment? sample;

  /// Open on the second step with the first shop picked (the atlas's EQUIP-when).
  final bool second;

  @override
  State<LiveRentEquipment> createState() => _LiveRentEquipmentState();
}

class _LiveRentEquipmentState extends State<LiveRentEquipment> with _Reads {
  final _address = TextEditingController();
  final _pin = TextEditingController();
  final _words = TextEditingController();
  String? _shopsFailed;
  String? _picked;
  bool _second = false;
  EqKind? _kind;
  int _start = 1;
  int _days = 7;
  String? _said;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_equipOf(context, widget.sample), repeat: false);
    unawaited(_shops(first: widget.second));
  }

  @override
  void dispose() {
    for (final c in [_address, _pin, _words]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _shops({bool first = false}) async {
    final r = await o.service.shops();
    if (!mounted) return;
    setState(() {
      _shopsFailed = r.word;
      if (r.value case final got?) {
        o.shops = got;
        if (!got.any((s) => s.id == _picked)) _picked = null;
      }
    });
    if (first && (o.shops?.isNotEmpty ?? false)) {
      _picked = o.shops!.first.id;
      _toSecond();
    }
  }

  EqShop? get _shop => o.shops?.where((s) => s.id == _picked).firstOrNull;

  void _toSecond() {
    final s = _shop;
    if (s == null) {
      setState(() => _said = EquipCopy.pickFirst);
      return;
    }
    setState(() {
      _second = true;
      _said = null;
      if (!s.kinds.any((k) => k.kind == _kind)) _kind = s.kinds.firstOrNull?.kind;
    });
  }

  Future<void> _ask() async {
    final s = _shop, kind = _kind;
    if (s == null || kind == null || _busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final words = _words.text.trim();
    final r = await o.service.ask(
      EqAsk(
        shop: s.id,
        kind: kind,
        fromDay: istDay(clock.now()).add(Duration(days: _start)),
        days: _days,
        address: _address.text,
        pincode: _pin.text,
        words: words.isEmpty ? null : words,
      ),
    );
    if (!mounted) return;
    if (r.value case final got?) {
      o.open = got.id;
      await read();
      if (!mounted) return;
      setState(() => _busy = false);
      to(context, 'EQUIP-mine');
      return;
    }
    setState(() {
      _busy = false;
      _said = EquipCopy.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final shops = started ? o.shops : null;
    if (!_second) {
      return DetailScaffold(
        title: EquipCopy.title,
        onBack: () => back(context),
        action: shops == null || shops.isEmpty ? null : dock(EquipCopy.next, _toSecond),
        hero: const Txt.sub(EquipCopy.lead, muted: true),
        sections: [
          if (started && o.kept != null && o.kept!.isNotEmpty)
            Section(
              EquipCopy.yours,
              child: ListCard(
                children: [
                  for (final r in o.kept!.take(5))
                    ListRow(
                      title: r.item ?? r.kind.label,
                      subtitle: '${EquipCopy.when(r, now)} · ${r.shop ?? ''}',
                      leading: const IconCircle(glyph: RisoGlyph.pressure, kind: PorcelainKind.visit),
                      below: StatePill(EquipCopy.state(r.status), tone: r.status.open ? Tone.now : Tone.info),
                      onTap: () {
                        o.open = r.id;
                        to(context, 'EQUIP-mine');
                      },
                    ),
                ],
              ),
            ),
          if (shops == null && _shopsFailed == null)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (shops == null)
            Stacked([
              Txt.sub(_shopsFailed == 'off' ? EquipCopy.refusal('off') : EquipCopy.neverRead, muted: true),
              if (_shopsFailed != 'off')
                CapsuleButton(label: EquipCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => _shops()),
            ])
          else if (shops.isEmpty)
            const Stacked([Txt.title(EquipCopy.none), Txt.sub(EquipCopy.noneLine, muted: true)], gap: 4)
          else ...[
            const Txt.caption(EquipCopy.byName),
            ListCard(
              children: [
                for (final s in shops)
                  ListRow(
                    title: s.name,
                    subtitle: EquipCopy.shopLine(s),
                    leading: const IconCircle(glyph: RisoGlyph.pressure, kind: PorcelainKind.visit),
                    trailing: s.id == _picked ? StatePill('Picked', tone: Tone.done) : null,
                    below: Txt.caption(EquipCopy.freeLine(s)),
                    onTap: () => setState(() {
                      _picked = s.id;
                      _said = null;
                    }),
                  ),
              ],
            ),
          ],
          if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        ],
      );
    }
    final s = _shop;
    final today = istDay(now);
    return DetailScaffold(
      title: s?.name ?? EquipCopy.title,
      onBack: () => setState(() => _second = false),
      action: s == null ? null : dock(EquipCopy.ask(s.name), () => unawaited(_ask()), busy: _busy),
      sections: [
        if (s != null) ...[
          const Txt.label(EquipCopy.what),
          ListCard(
            children: [
              for (final k in s.kinds)
                ListRow(
                  title: EquipCopy.kind(k),
                  subtitle: EquipCopy.kindLine(k),
                  leading: IconCircle(
                    glyph: k.kind == _kind ? RisoGlyph.check : RisoGlyph.pressure,
                    kind: PorcelainKind.visit,
                  ),
                  chevron: false,
                  onTap: () => setState(() => _kind = k.kind),
                ),
            ],
          ),
          const Txt.label(EquipCopy.from),
          Wrapped([
            for (var i = 0; i < 7; i++)
              PzChip(
                BookCopy.day(today.add(Duration(days: i, hours: 1)), now),
                on: i == _start,
                kind: PorcelainKind.visit,
                onTap: () => setState(() => _start = i),
              ),
          ]),
          const Txt.label(EquipCopy.howLong),
          Wrapped([
            for (final d in const [3, 7, 14, 30, 60])
              PzChip(
                EquipCopy.days(d),
                on: d == _days,
                kind: PorcelainKind.visit,
                onTap: () => setState(() => _days = d),
              ),
          ]),
          const Txt.label(EquipCopy.address),
          PzInput(
            controller: _address,
            hint: EquipCopy.addressHint,
            lines: 2,
            keyboardType: TextInputType.streetAddress,
          ),
          const Txt.label(EquipCopy.pincode),
          PzInput(controller: _pin, keyboardType: TextInputType.number),
          const Txt.label(EquipCopy.words),
          PzInput(controller: _words, hint: EquipCopy.wordsHint, lines: 2),
          Txt.caption(EquipCopy.whatGoes(s.name)),
          const Txt.caption(EquipCopy.pay),
        ],
        // last, just above the docked button
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- EQUIP-mine

/// EQUIP-mine: one rental as it moves: asked, held for you (the item, its rates and when it was last cleaned), with you
/// (the deposit you paid), back (their words on its condition and the deposit given back); declined with the shop's
/// reason; cancel before it reaches you.
class LiveRentalPage extends StatefulWidget {
  const LiveRentalPage({super.key, this.sample});
  final LiveEquipment? sample;

  @override
  State<LiveRentalPage> createState() => _LiveRentalPageState();
}

class _LiveRentalPageState extends State<LiveRentalPage> with _Reads {
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_equipOf(context, widget.sample));
  }

  Future<void> _cancel(EqRental r) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: EquipCopy.cancelAsk,
      builder: (c) => Stacked([
        const Txt.sub(EquipCopy.cancelLine, muted: true),
        CapsuleButton(label: EquipCopy.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: EquipCopy.keep,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final a = await o.service.cancel(r.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!a.ok) _said = EquipCopy.refusal(a.word);
    });
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final r = started ? o.openRental : null;
    if (r == null) {
      return DetailScaffold(
        title: EquipCopy.title,
        onBack: () => back(context),
        sections: [
          if (waitingFirst)
            const Skeleton(child: SkeletonBlock(height: 160))
          else if (o.kept == null)
            Stacked([
              const Txt.sub(EquipCopy.neverRead, muted: true),
              CapsuleButton(label: EquipCopy.tryAgain, tone: CapsuleTone.white, onPressed: read),
            ])
          else
            const Txt.sub(EquipCopy.notFound, muted: true),
        ],
      );
    }
    final step = switch (r.status) {
      RentStatus.asked => 0,
      RentStatus.confirmed => 1,
      RentStatus.out => 2,
      RentStatus.returned => 3,
      _ => -1,
    };
    return DetailScaffold(
      title: r.item ?? r.kind.label,
      onBack: () => back(context),
      hero: Stacked([
        KindPill(label: r.kind.label, palette: PorcelainKind.visit.palette(c)),
        Txt.title(EquipCopy.when(r, now)),
        if (r.shop case final shop?) Txt.sub(shop, muted: true),
      ], gap: 6),
      sections: [
        if (failed != null) const Txt.sub(EquipCopy.cantReach, muted: true),
        if (step >= 0)
          StatusLine(steps: [for (final x in EquipCopy.steps) (x, null)], current: step)
        else
          Txt.sub(r.status == RentStatus.declined ? EquipCopy.declined(r.reason) : EquipCopy.cancelled, muted: true),
        if (step < 0)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: EquipCopy.askAgain,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'EQUIP'),
            ),
          ),
        if (r.status == RentStatus.asked) const Txt.sub(EquipCopy.asked, muted: true),
        if (r.status == RentStatus.confirmed && r.item != null) ...[
          Txt.title(EquipCopy.held(r.item!)),
          const Txt.sub(EquipCopy.heldLine, muted: true),
        ],
        if (r.status == RentStatus.out) const Txt.title(EquipCopy.withYou),
        if (r.status == RentStatus.returned) const Txt.title(EquipCopy.back),
        if (r.item != null)
          Section(
            EquipCopy.theItem,
            child: ListCard(
              children: [
                ListRow(
                  title: [r.item!, ?r.serial].join(' · '),
                  subtitle: r.dayPaise == null ? null : EquipCopy.rate(r.dayPaise!, r.depositPaise ?? 0),
                  leading: const IconCircle(glyph: RisoGlyph.pressure, kind: PorcelainKind.visit),
                  below: Txt.caption(EquipCopy.cleaned(r.cleaned, now)),
                ),
              ],
            ),
          ),
        if (r.item != null) const Txt.caption(EquipCopy.cleanedWhy),
        if (r.depositTaken case final d?) Txt.sub(EquipCopy.deposit(d)),
        if (r.depositBack case final d?) Txt.sub(EquipCopy.depositBack(d)),
        if (r.condition case final w?) Section(EquipCopy.condition, child: PorcelainCard(child: Txt.sub(w))),
        if (r.words case final w?) Section(EquipCopy.yourWords, child: PorcelainCard(child: Txt.sub(w))),
        if (r.status == RentStatus.asked || r.status == RentStatus.confirmed) const Txt.caption(EquipCopy.pay),
        if (r.status.cancellable)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: EquipCopy.cancel,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => unawaited(_cancel(r)),
            ),
          ),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
      ],
    );
  }
}
