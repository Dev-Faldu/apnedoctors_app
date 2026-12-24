// Medicines from a pharmacy (plan "The visit day": V15, M4, PICKUP; deep 04; look 6b). In the real app every screen
// here runs on `20261224140000_pharmacy_orders` (deployed 2026-12-24, PO-01–PO-12): the patient picks one pharmacy
// (by name, never by who pays), sends the signed prescription there only, sees each line priced by its pharmacist
// (never above the MRP), decides any swap themselves, and collects with a one-time code. In the atlas Kamla's order at
// Shree Medical lives in memory with the server's own rules.
//
// Nothing is made up: no stock, ranking, distance or delivery time we don't have; paying in the app, a scannable QR, the
// rider's live map and a drug database's check say they switch on soon.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/orders.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Medicines from a pharmacy';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> orderScreens = [
  _e('V15', 'Get your medicines: pick a pharmacy', (c) => LiveGetMedicines(sample: LiveOrders.sample())),
  _e('V15-sent', 'Get your medicines: sent, their pharmacist checks', (c) {
    return LiveGetMedicines(sample: LiveOrders.sample(status: OrderStatus.sent));
  }),
  _e('V15-checked', 'Get your medicines: priced, a swap asked', (c) {
    return LiveGetMedicines(sample: LiveOrders.sample(status: OrderStatus.accepted, swap: true, missing: true));
  }),
  _e('V15-out', 'Get your medicines: on its way', (c) {
    return LiveGetMedicines(
      sample: LiveOrders.sample(status: OrderStatus.out, how: 'delivery'),
    );
  }),
  _e('V15-done', 'Get your medicines: handed over', (c) {
    return LiveGetMedicines(sample: LiveOrders.sample(status: OrderStatus.handedOver));
  }),
  _e('V15-declined', 'Get your medicines: they couldn’t fill it', (c) {
    return LiveGetMedicines(sample: LiveOrders.sample(status: OrderStatus.declined));
  }),
  _e('M4', 'The pharmacy asks to swap', (c) {
    return LiveOrderSwap(sample: LiveOrders.sample(status: OrderStatus.accepted, swap: true));
  }),
  _e('PICKUP', 'Ready to pick up', (c) => LiveOrderPickup(sample: LiveOrders.sample(status: OrderStatus.ready))),
];

abstract final class OrderWords {
  static const title = 'Get your medicines';
  static String fromDoctor(String doctor, String who, bool self) =>
      self ? 'Your prescription from Dr $doctor.' : 'The prescription from Dr $doctor, for $who.';
  static const search = 'Pharmacy name or city';
  static const byName =
      'By name, never by who pays. Stock and prices come once their pharmacist checks your prescription.';
  static const none = 'No pharmacy takes orders through ApneDoctors here yet.';
  static const noneLine = 'You can still show your prescription at any chemist.';
  static const pickFirst = 'Pick a pharmacy first.';
  static const delivers = 'Delivers';
  static const pickup = 'I’ll pick it up';
  static const delivery = 'Deliver it';
  static const address = 'Address';
  static const addressHint = 'House, street, area';
  static const pincode = 'PIN code';
  static String whatGoes(String shop, String doctor) =>
      'Only $shop gets this prescription: the medicines, Dr $doctor and when it was signed. Never your words to the '
      'doctor, your card or the doctor’s notes.';
  static String send(String shop) => 'Send to $shop';
  static const sending = 'Sending';
  static const steps = ['Sent', 'Checked', 'Packed', 'Handed over'];
  static const stepsDelivery = ['Sent', 'Checked', 'Packed', 'On its way', 'Handed over'];
  static const sentLine = 'Their pharmacist checks your prescription. Prices and when it’s ready come here.';
  static String readyBy(DateTime t, DateTime now) => 'Ready by ${BookCopy.when(t, now).replaceFirst('Today, ', '')}';
  static const dontHave = 'They don’t have this one';
  static String mrp(int paise) => 'MRP ${rupees(paise)}';
  static String packs(int n) => n == 1 ? '1 pack' : '$n packs';
  static String pay(int paise, bool delivery) =>
      delivery ? 'Pay ${rupees(paise)} when it arrives.' : 'Pay ${rupees(paise)} at the pharmacy.';
  static const payLater = 'Paying in the app switches on soon.';
  static String asks(String shop, String name) => '$shop asks about $name';
  static const seeSwap = 'See what they offer';
  static const readyTitle = 'Ready to pick up';
  static const showCode = 'Show your code';
  static String outLine(String shop) => '$shop sent it out. Give the rider your code at the door.';
  static const riderMap = 'The rider’s live map switches on soon.';
  static String handed(DateTime t) => 'Handed over at ${BookCopy.time(t)}.';
  static const cancelledLine = 'You cancelled this order.';
  static String declinedLine(String shop) => '$shop couldn’t fill this one.';
  static String reason(String? r) => switch (r) {
    'schedule_x' => 'This medicine can’t be ordered through the app. Take your prescription to the chemist.',
    'not_in_stock' => 'They don’t have it in stock.',
    'prescription_unclear' => 'They need to see the prescription in person.',
    _ => 'They said why below.',
  };
  static const another = 'Send it to another pharmacy';
  static const cancel = 'Cancel this order';
  static const cancelAsk = 'Cancel this order?';
  static const cancelLine = 'The pharmacy stops working on it. You can send your prescription again.';
  static const cancelYes = 'Cancel it';
  static const keep = 'Keep it';
  static const forWho = 'For';
  static const total = 'To pay';
  // M4
  static String swapTitle(String shop) => '$shop asks to give another brand';
  static const written = 'Written';
  static const offered = 'Offered';
  static String sameSalt(String s) => 'Same salt: $s';
  static String sameStrength(String s) => 'Same strength: $s';
  static String sameForm(String s) => 'Same form: $s';
  static const swapCheck = 'As their pharmacist typed them for both. A drug database’s own check switches on soon.';
  static String onlyYou(String doctor) => 'Only you decide. Saying no keeps what Dr $doctor wrote.';
  static const yes = 'Yes, take it';
  static const no = 'No';
  static const nothingAsked = 'Nothing is waiting for you here now.';
  // PICKUP
  static String pickupLine(String shop) => '$shop. Show this at the counter; they type it in. It works once.';
  static const doorLine = 'Give this to the rider at the door. It works once.';
  static const qrSoon = 'Scanning a code switches on soon.';
  static const locked = 'It was typed wrong too often, so it stopped working.';
  static const newCode = 'Make a new code';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const tryAgain = 'Try again';
  static String refusal(String? w) => switch (w) {
    'already_sent' => 'This prescription is already with a pharmacy. Cancel that order first.',
    'pharmacy_paused' => 'That pharmacy isn’t taking orders right now. Pick another.',
    'pharmacy_unavailable' => 'That pharmacy isn’t on ApneDoctors any more. Pick another.',
    'no_delivery' => 'That pharmacy doesn’t deliver. Pick it up, or pick another.',
    'field_invalid:address' => 'Write the address the rider should come to (10 letters or more).',
    'field_invalid:pincode' => 'A PIN code is six numbers.',
    'parent_needed' => 'A parent’s okay comes first for medicines.',
    'consent_needed' => 'Agree to your rules first, in You.',
    'not_signed' => 'Your doctor hasn’t signed this yet.',
    'too_late' => 'It’s already on its way.',
    'nothing_asked' => nothingAsked,
    'off' => 'Ordering from a pharmacy switches on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

Widget _waiting() => PorcelainCard(
  child: Skeleton(
    child: Column(children: [for (var i = 0; i < 2; i++) SkeletonRow(seed: i)]),
  ),
);

LiveOrders _ordersOf(BuildContext context, LiveOrders? sample) =>
    LiveWorld.maybeOf(context)?.orders ?? sample ?? LiveOrders.sample();

/// Reads the patient's orders, keeping the last good read when the server can't be reached.
mixin _Reads<T extends StatefulWidget> on State<T> {
  LiveOrders? _o;
  LiveOrders get o => _o!;
  bool get started => _o != null;
  bool reading = false;
  String? failed;
  Timer? _tick;

  void startReading(LiveOrders orders, {bool repeat = true}) {
    _o = orders;
    unawaited(read());
    if (repeat) _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(read()));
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

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ------------------------------------------------------------------------------------------------------------- V15

/// V15: pick one pharmacy and send the prescription there; then that order as it moves.
class LiveGetMedicines extends StatefulWidget {
  const LiveGetMedicines({super.key, this.sample});
  final LiveOrders? sample;

  @override
  State<LiveGetMedicines> createState() => _LiveGetMedicinesState();
}

class _LiveGetMedicinesState extends State<LiveGetMedicines> with _Reads {
  final _query = TextEditingController();
  final _address = TextEditingController();
  final _pin = TextEditingController();
  List<Pharmacy>? _shops;
  String? _picked;
  String _how = 'pickup';
  String? _said;
  bool _busy = false;
  bool _choosing = false;
  Timer? _typing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    startReading(_ordersOf(context, widget.sample));
    unawaited(_search());
  }

  @override
  void dispose() {
    _typing?.cancel();
    _query.dispose();
    _address.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final r = await o.service.pharmacies(_query.text.trim().isEmpty ? null : _query.text.trim());
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) {
        _shops = got;
        if (!got.any((s) => s.id == _picked)) _picked = null;
      }
    });
  }

  Pharmacy? get _shop => _shops?.where((s) => s.id == _picked).firstOrNull;

  Future<void> _send() async {
    final rx = o.sending;
    final shop = _shop;
    if (rx == null || _busy) return;
    if (shop == null) {
      setState(() => _said = OrderWords.pickFirst);
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final delivery = _how == 'delivery' && shop.delivers;
    final r = await o.service.send(
      rx.id,
      shop.id,
      delivery ? 'delivery' : 'pickup',
      address: delivery ? _address.text : null,
      pincode: delivery ? _pin.text : null,
    );
    if (!mounted) return;
    if (r.value case final id?) {
      o.open = id;
      _choosing = false;
      await read();
      if (mounted) setState(() => _busy = false);
      return;
    }
    setState(() {
      _busy = false;
      _said = OrderWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!started || (o.kept == null && failed == null)) return _skeleton();
    final live = o.open == null ? o.liveForSending : (o.openOrder ?? o.liveForSending);
    if (live != null && !_choosing) return _OrderPage(order: live, owner: this);
    final shown = o.openOrder;
    if (shown != null && !shown.status.live && !_choosing) return _OrderPage(order: shown, owner: this);
    return _chooser();
  }

  Widget _skeleton() => DetailScaffold(title: OrderWords.title, onBack: () => back(context), sections: [_waiting()]);

  void say(String words) => setState(() => _said = words);

  void chooseAgain() => setState(() {
    _choosing = true;
    o.open = null;
  });

  Widget _chooser() {
    final c = Porcelain.of(context).colors;
    final rx = o.sending;
    final shops = _shops;
    final shop = _shop;
    return DetailScaffold(
      title: OrderWords.title,
      onBack: () => back(context),
      action: dock(shop == null ? OrderWords.send('the pharmacy') : OrderWords.send(shop.name), _send, busy: _busy),
      hero: rx == null
          ? null
          : Stacked([
              Txt.row(rx.medicines.join(' · ')),
              Txt.sub(OrderWords.fromDoctor(rx.doctor, rx.forName, rx.forSelf), muted: true),
            ], gap: 6),
      sections: [
        if (failed != null && o.kept == null) Txt.sub(OrderWords.cantRead, color: c.warningDeep),
        Semantics(
          label: OrderWords.search,
          child: PzInput(
            controller: _query,
            hint: OrderWords.search,
            icon: RisoGlyph.search,
            onChanged: (_) {
              _typing?.cancel();
              _typing = Timer(const Duration(milliseconds: 350), () => unawaited(_search()));
            },
          ),
        ),
        if (shops == null)
          _waiting()
        else if (shops.isEmpty)
          PorcelainCard(child: Stacked([const Txt.row(OrderWords.none), Txt.sub(OrderWords.noneLine, muted: true)]))
        else
          ListCard(
            children: [
              for (final s in shops)
                ListRow(
                  title: s.name,
                  subtitle: s.city,
                  leading: const IconCircle(glyph: RisoGlyph.capsule, kind: PorcelainKind.now),
                  chevron: false,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (s.delivers) const StatePill(OrderWords.delivers, tone: Tone.done),
                      if (_picked == s.id) ...[
                        const SizedBox(width: 8),
                        RisoIcon(RisoGlyph.check, size: 18, color: c.ink, printed: false),
                      ],
                    ],
                  ),
                  onTap: () => setState(() {
                    _picked = s.id;
                    _said = null;
                    if (!s.delivers) _how = 'pickup';
                  }),
                ),
            ],
          ),
        const Txt.caption(OrderWords.byName),
        if (shop != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PzChip(OrderWords.pickup, on: _how == 'pickup', onTap: () => setState(() => _how = 'pickup')),
              if (shop.delivers)
                PzChip(OrderWords.delivery, on: _how == 'delivery', onTap: () => setState(() => _how = 'delivery')),
            ],
          ),
          if (_how == 'delivery' && shop.delivers)
            Stacked([
              const Txt.label(OrderWords.address, muted: true),
              Semantics(
                label: OrderWords.address,
                child: PzInput(controller: _address, hint: OrderWords.addressHint, lines: 2),
              ),
              const Txt.label(OrderWords.pincode, muted: true),
              Semantics(
                label: OrderWords.pincode,
                child: PzInput(controller: _pin, keyboardType: TextInputType.number),
              ),
            ], gap: 6),
          if (rx != null) Txt.sub(OrderWords.whatGoes(shop.name, rx.doctor), muted: true),
        ],
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      ],
    );
  }
}

/// One order as it moves: sent, checked with prices (a swap waiting for the patient), packed with its code, on the
/// way, handed over; or declined with the reason, or cancelled.
class _OrderPage extends StatelessWidget {
  const _OrderPage({required this.order, required this.owner});
  final PharmacyOrder order;
  final _LiveGetMedicinesState owner;

  int get _step => switch (order.status) {
    OrderStatus.sent => 0,
    OrderStatus.accepted => 1,
    OrderStatus.ready => 2,
    OrderStatus.out => 3,
    OrderStatus.handedOver => order.delivery ? 4 : 3,
    _ => 0,
  };

  Future<void> _cancel(BuildContext context) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: OrderWords.cancelAsk,
      builder: (c) => Stacked([
        const Txt.sub(OrderWords.cancelLine),
        CapsuleButton(label: OrderWords.cancelYes, expand: true, onPressed: () => Navigator.of(c).pop(true)),
        CapsuleButton(
          label: OrderWords.keep,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(c).pop(false),
        ),
      ]),
    );
    if (yes != true) return;
    final r = await owner.o.service.cancel(order.id);
    if (!owner.mounted) return;
    if (!r.ok) owner.say(OrderWords.refusal(r.word));
    await owner.read();
  }

  void _open(BuildContext context, String id) {
    owner.o.open = order.id;
    to(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final shop = order.pharmacy.name;
    final steps = order.delivery ? OrderWords.stepsDelivery : OrderWords.steps;
    final priced = order.status != OrderStatus.sent && order.status != OrderStatus.declined;
    final open =
        order.status == OrderStatus.sent || order.status == OrderStatus.accepted || order.status == OrderStatus.ready;
    final Widget? action = switch (order.status) {
      OrderStatus.accepted when order.swapsAsked.isNotEmpty => dock(OrderWords.seeSwap, () => _open(context, 'M4')),
      OrderStatus.ready || OrderStatus.out => dock(OrderWords.showCode, () => _open(context, 'PICKUP')),
      OrderStatus.declined || OrderStatus.cancelled => dock(OrderWords.another, owner.chooseAgain),
      _ => null,
    };
    return DetailScaffold(
      title: shop,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Txt.sub(
          [?order.pharmacy.city, if (!order.forSelf) '${OrderWords.forWho} ${order.forName}'].join(' · '),
          muted: true,
        ),
        if (order.status.live || order.status == OrderStatus.handedOver)
          StatusLine(steps: [for (final s in steps) (s, null)], current: _step),
      ], gap: 10),
      sections: [
        if (owner.failed != null) Txt.sub(OrderWords.cantRead, color: c.warningDeep),
        if (owner._said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        switch (order.status) {
          OrderStatus.sent => PorcelainCard(child: Txt.sub(OrderWords.sentLine)),
          OrderStatus.accepted => PorcelainCard(
            child: Stacked([
              if (order.readyBy case final t?) Txt.row(OrderWords.readyBy(t, now)),
              for (final l in order.swapsAsked) Txt.sub(OrderWords.asks(shop, l.name), color: c.peachDeep),
            ], gap: 6),
          ),
          OrderStatus.ready => PorcelainCard(child: Txt.row(OrderWords.readyTitle)),
          OrderStatus.out => PorcelainCard(
            child: Stacked([Txt.row(OrderWords.outLine(shop)), Txt.sub(OrderWords.riderMap, muted: true)], gap: 6),
          ),
          OrderStatus.handedOver => PorcelainCard(child: Txt.row(OrderWords.handed(order.handedAt ?? now))),
          OrderStatus.declined => PorcelainCard(
            child: Stacked([
              Txt.row(OrderWords.declinedLine(shop)),
              Txt.sub(OrderWords.reason(order.declinedReason), muted: true),
              if (order.declinedWords case final w?) Txt.sub('“$w”'),
            ], gap: 6),
          ),
          OrderStatus.cancelled => PorcelainCard(child: Txt.sub(OrderWords.cancelledLine)),
        },
        Section(
          'Medicines',
          child: ListCard(
            children: [
              for (final l in order.lines)
                kindRow(
                  l.given,
                  sub: l.have == false
                      ? OrderWords.dontHave
                      : !priced || l.givenPrice == null
                      ? null
                      : [
                          (l.packs ?? 1) == 1
                              ? '1 pack · ${rupees(l.givenPrice!)}'
                              : '${l.packs} packs · ${rupees(l.givenPrice!)} each',
                          if (l.swap?.state != 'yes' && l.mrpPaise != null && l.mrpPaise != l.pricePaise)
                            OrderWords.mrp(l.mrpPaise!),
                        ].join(' · '),
                  glyph: RisoGlyph.capsule,
                  kind: l.have == false ? null : PorcelainKind.now,
                  trailing: l.swapAsked ? const StatePill('Swap asked', tone: Tone.waiting) : null,
                ),
            ],
          ),
        ),
        if (priced && order.status != OrderStatus.cancelled)
          PorcelainCard(
            child: Stacked([
              Txt.title(OrderWords.pay(order.totalPaise, order.delivery)),
              const Txt.caption(OrderWords.payLater),
            ], gap: 4),
          ),
        if (open)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: OrderWords.cancel,
              tone: CapsuleTone.white,
              onPressed: () => unawaited(_cancel(context)),
            ),
          ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- M4

/// M4: the pharmacy asks to give another brand of one line. Only the patient decides.
class LiveOrderSwap extends StatefulWidget {
  const LiveOrderSwap({super.key, this.sample});
  final LiveOrders? sample;

  @override
  State<LiveOrderSwap> createState() => _LiveOrderSwapState();
}

class _LiveOrderSwapState extends State<LiveOrderSwap> with _Reads {
  bool _busy = false;
  String? _said;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(_ordersOf(context, widget.sample), repeat: false);
  }

  Future<void> _answer(OrderLine l, bool yes) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await o.service.answerSwap(l.id, yes);
    if (!mounted) return;
    if (r.ok) {
      await read();
      if (!mounted) return;
      setState(() => _busy = false);
      if ((o.openOrder?.swapsAsked ?? const []).isEmpty) back(context);
      return;
    }
    setState(() {
      _busy = false;
      _said = OrderWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final order = o.openOrder;
    final l = order?.swapsAsked.firstOrNull;
    if (order == null || l == null) {
      return DetailScaffold(
        title: OrderWords.title,
        onBack: () => back(context),
        sections: [if (o.kept == null && failed == null) _waiting() else const Txt.sub(OrderWords.nothingAsked)],
      );
    }
    final s = l.swap!;
    Widget med(String label, String name, int price, int? mrp) => Expanded(
      child: PorcelainCard(
        child: Stacked([
          Txt.label(label, muted: true),
          Txt.row(name),
          Txt.sub(rupees(price)),
          if (mrp != null && mrp != price) Txt.caption(OrderWords.mrp(mrp)),
        ], gap: 4),
      ),
    );
    return DetailScaffold(
      title: OrderWords.swapTitle(order.pharmacy.name),
      onBack: () => back(context),
      sections: [
        LayoutBuilder(
          builder: (context, box) {
            final written = med(OrderWords.written, l.name, l.pricePaise ?? 0, l.mrpPaise);
            final offered = med(OrderWords.offered, s.name, s.pricePaise, s.mrpPaise);
            // side by side, or one above the other when the words would squeeze
            if (box.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(16) > 24) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [written]),
                  const SizedBox(height: 10),
                  Row(children: [offered]),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [written, const SizedBox(width: 10), offered],
            );
          },
        ),
        Wrapped([
          StatePill(OrderWords.sameSalt(s.salt)),
          StatePill(OrderWords.sameStrength(s.strength)),
          StatePill(OrderWords.sameForm(s.form)),
        ]),
        const Txt.caption(OrderWords.swapCheck),
        Txt.sub(OrderWords.onlyYou(order.doctor)),
        if (_said case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
        Row(
          children: [
            Expanded(
              child: CapsuleButton(
                label: OrderWords.yes,
                large: true,
                expand: true,
                busy: _busy,
                onPressed: () => unawaited(_answer(l, true)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CapsuleButton(
                label: OrderWords.no,
                tone: CapsuleTone.white,
                large: true,
                expand: true,
                onPressed: _busy ? null : () => unawaited(_answer(l, false)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- PICKUP

/// PICKUP: the one-time code, big, for the counter or the rider at the door. Never shown to anyone else.
class LiveOrderPickup extends StatefulWidget {
  const LiveOrderPickup({super.key, this.sample});
  final LiveOrders? sample;

  @override
  State<LiveOrderPickup> createState() => _LiveOrderPickupState();
}

class _LiveOrderPickupState extends State<LiveOrderPickup> with _Reads {
  bool _started = false;
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    startReading(_ordersOf(context, widget.sample));
  }

  Future<void> _newCode(PharmacyOrder order) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await o.service.newCode(order.id);
    if (!mounted) return;
    if (r.ok) await read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok ? null : OrderWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final order = o.openOrder;
    final code = order?.code;
    if (order == null || code == null || !(order.status == OrderStatus.ready || order.status == OrderStatus.out)) {
      return DetailScaffold(
        title: OrderWords.readyTitle,
        onBack: () => back(context),
        sections: [
          if (o.kept == null && failed == null)
            _waiting()
          else
            Txt.sub(
              order?.status == OrderStatus.handedOver
                  ? OrderWords.handed(order!.handedAt ?? clock.now())
                  : OrderWords.nothingAsked,
            ),
        ],
      );
    }
    return FullMoment(
      hero: PorcelainCard(
        hero: true,
        child: Stacked([
          Semantics(
            label: 'Your code: ${code.split('').join(' ')}',
            excludeSemantics: true,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  codeShown(code),
                  style: PorcelainText.display.copyWith(
                    color: order.codeLocked ? c.muted : c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: 4,
                    decoration: order.codeLocked ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ),
          ),
          if (order.codeLocked)
            Txt.sub(OrderWords.locked, color: c.warningDeep)
          else
            const Center(child: Txt.caption(OrderWords.qrSoon)),
        ], gap: 10),
      ),
      title: order.status == OrderStatus.out ? order.pharmacy.name : OrderWords.readyTitle,
      line: order.status == OrderStatus.out ? OrderWords.doorLine : OrderWords.pickupLine(order.pharmacy.name),
      onClose: () => back(context),
      actions: [
        if (_said case final s?) Txt.sub(s, color: c.warningDeep),
        if (order.codeLocked) dock(OrderWords.newCode, () => unawaited(_newCode(order)), busy: _busy),
      ],
    );
  }
}
