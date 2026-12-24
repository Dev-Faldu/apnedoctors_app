// The pharmacy's orders (plan "Partners": Q3, Q4, Q5; deep 14; look 6f). In the real app every screen here runs on
// `20261224140000_pharmacy_orders` (deployed 2026-12-24, PO-01–PO-12): a patient sends their doctor's signed
// prescription to one pharmacy; its pharmacist checks it and prices each line (never above the MRP), may ask once to
// give another brand of the same salt, strength and form (the patient decides), packs with batch and expiry, and hands
// over against the patient's one-time code at the counter or the door. Each role sees only its part: the rider never
// sees a prescription or a medicine's name, the counter never prices.
//
// In the atlas Shree Medical's day lives in memory with the server's own rules. Nothing is made up: no stock counts,
// no drug database's check (the pharmacist's own words), no payments (the patient pays at the pharmacy or the door).

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/orders.dart';
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/partners/stock.dart' show StockBatch, medicinesOf, stockKey;
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';

const _part = 'The pharmacy’s orders';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.pharmacy, b);

final List<ScreenEntry> pharmacyOrderScreens = [
  _e('Q3', 'Orders', (c) => const PharmacyOrders()),
  _e('Q3-rider', 'Orders, as the delivery rider', (c) => const PharmacyOrders(sampleRole: TeamRole.delivery)),
  _e('Q4', 'Check and price a prescription', (c) => const PharmacyOrderCheck(sampleOrder: 'ord-ravi')),
  _e('Q4-swap', 'An order waiting on the patient’s swap', (c) => const PharmacyOrderCheck(sampleOrder: 'ord-meera')),
  _e('Q5', 'Pack it', (c) => const PharmacyOrderPack(sampleOrder: 'ord-meera', sampleSwapAnswered: true)),
  _e('Q5-hand', 'Hand over at the counter', (c) => const PharmacyOrderPack(sampleOrder: 'ord-anil')),
  _e('Q5-door', 'Hand over at the door', (c) {
    return const PharmacyOrderPack(sampleOrder: 'ord-kiran', sampleRole: TeamRole.delivery);
  }),
  _e('Q5-register', 'Your H1 register', (c) => const PharmacyRegister()),
];

abstract final class PharmacyWords {
  static const orders = 'Orders';
  static String firstOut(String batch, DateTime expiry, int packs) =>
      'First to expire on your shelf: batch $batch, exp ${expiry.month.toString().padLeft(2, '0')}/${expiry.year}, '
      '${packs == 1 ? '1 pack' : '$packs packs'}. Check it matches the pack in your hand.';
  static const useIt = 'Use this batch';
  static String ordersLine(int waiting) => switch (waiting) {
    0 => 'Nothing waiting for you',
    1 => '1 waiting for you',
    _ => '$waiting waiting for you',
  };
  static const empty = 'No orders yet';
  static const emptyLine = 'When a patient sends you their doctor’s signed prescription, it lands here.';
  static const emptyRider = 'Nothing to take out';
  static const emptyRiderLine = 'When the shop sends an order out with you, its address and code check come here.';
  static String counts(int open) => switch (open) {
    0 => 'Nothing open right now.',
    1 => '1 order open.',
    _ => '$open orders open.',
  };
  static const paused = 'New orders are paused until your licence is changed. Orders already in still go out.';
  static const needYou = 'Needs you';
  static const packing = 'Packing';
  static const ready = 'Ready';
  static const out = 'On its way';
  static const done = 'Earlier';
  static const pillNew = 'New';
  static const pillSwap = 'Swap asked';
  static const pillPacking = 'Packing';
  static const pillReady = 'Ready';
  static const pillOut = 'On its way';
  static const pillDone = 'Handed over';
  static const pillDeclined = 'Couldn’t fill';
  static const pillCancelled = 'Cancelled';
  static String medicines(int n) => n == 1 ? '1 medicine' : '$n medicines';
  static String sent(DateTime t) => 'sent ${BookCopy.time(t)}';
  static String readyBy(DateTime t) => 'ready by ${BookCopy.time(t)}';
  static String withRider(String r) => 'with $r';
  static String handed(DateTime t) => 'handed over ${BookCopy.time(t)}';
  static const pickup = 'Pickup';
  static const delivery = 'Delivery';
  static String newCard(String who) => '$who sent a prescription';
  static String newLine(int n, DateTime t) => '${medicines(n)} · ${sent(t)}';
  static const check = 'Check it';
  static String readyCard(String who) => '$who’s order is ready';
  static const readyLine = 'Waiting for them to pick it up with their code.';
  static const handOver = 'Hand it over';
  static const delivers = 'We deliver';
  static const deliversLine = 'Patients can ask for delivery. Your rider takes it and checks their code at the door.';
  static const register = 'H1 register';
  static const registerLine = 'Every Schedule H1 medicine handed over, kept for 3 years.';
  static const pill = 'Order';
  // Q4
  static const prescription = 'The prescription';
  static String signedBy(String doctor, DateTime t) => 'Signed by Dr $doctor on ${BookCopy.date(t)}';
  static String registration(String? council, String? number) =>
      [?council, ?number].join(' ').isEmpty ? '' : 'Registration: ${[?council, ?number].join(' ')}';
  static String allergy(List<String> a) => 'Allergy the doctor kept in: ${a.join(', ')}';
  static const asWritten = 'Exactly as the doctor signed it. You give what’s written, or ask the patient first.';
  static String age(int a) => '$a years';
  static const deliverTo = 'Deliver to';
  static const haveIt = 'We have it';
  static const dontHave = 'We don’t have it';
  static const packs = 'Packs';
  static const mrp = 'MRP printed on the pack';
  static const price = 'Your price for one pack';
  static const neverAbove = 'Never above the MRP.';
  static const noSwap = 'No substitute';
  static const noSwapLine = 'The doctor asked for this brand only.';
  static const readyWhen = 'Ready by';
  static const readyIn30 = 'In 30 minutes';
  static const readyIn60 = 'In an hour';
  static const readyIn120 = 'In 2 hours';
  static const readyTomorrow = 'Tomorrow, 10 am';
  static String sendPrices(String who) => 'Send prices to $who';
  static const decline = 'We can’t fill this';
  static const declineTitle = 'Why can’t you fill it?';
  static const declineSay = 'They see this. Say it plainly.';
  static const declineWords = 'In your words (they read this)';
  static const declineSend = 'Tell them';
  static const reasons = {
    'not_in_stock': 'Not in stock',
    'schedule_x': 'Can’t be ordered through the app',
    'prescription_unclear': 'Need to see it in person',
    'other': 'Something else',
  };
  static const pickReason = 'Pick a reason.';
  static const offer = 'Offer another brand';
  static String waitingSwap(String who) => 'Waiting for $who to answer the swap. Nothing is packed until they do.';
  static String swapYes(String name) => 'They said yes to $name.';
  static String swapNo(String name) => 'They said no to $name. Give what’s written.';
  static const pack = 'Pack it';
  static const checkedBy = 'Their pharmacist checks and prices it.';
  static const declinedLine = 'You told them you couldn’t fill it.';
  static const cancelledLine = 'They cancelled this order.';
  // swap sheet
  static const swapTitle = 'Offer another brand';
  static const swapLine =
      'Same salt, same strength, same form, never above its MRP. The patient decides; no keeps what’s written.';
  static const writtenIs = 'What’s written';
  static const offerIs = 'What you offer';
  static const salt = 'Salt';
  static const strength = 'Strength';
  static const form = 'Form';
  static const name = 'Brand name as printed';
  static const swapAsk = 'Ask them';
  static const swapCheck = 'A drug database’s own check switches on soon. Type both as printed on the packs.';
  // Q5
  static const packTitle = 'Pack it';
  static const batch = 'Batch';
  static const expiry = 'Expiry (MM/YY)';
  static const h1 = 'Schedule H1';
  static const h1Line = 'It goes in your H1 register when it’s handed over.';
  static const packed = 'Packed. Make their code';
  static const counterWaits = 'Their pharmacist packs it.';
  static const codeTitle = 'Type their code';
  static const codeHint = 'Six letters and numbers';
  static String collect(int paise) => 'Collect ${rupees(paise)} at the door.';
  static String each(int packs, int paise) =>
      packs == 1 ? '1 pack · ${rupees(paise)}' : '$packs packs · ${rupees(paise)} each';
  static const codeLine = 'They show six letters and numbers in their app. It works once.';
  static const doorLine = 'Ask for the code at the door. Hand it over only when it’s right.';
  static const handIt = 'Hand over';
  static String wrong(int left) =>
      left == 1 ? 'That’s not their code. 1 try left.' : 'That’s not their code. $left tries left.';
  static const locked = 'Typed wrong too often. They can make a new code in their app.';
  static const sendWith = 'Send it out with';
  static String sendOut(String rider) => 'Send out with $rider';
  static const noRiders = 'Add a rider to your team first.';
  static const addRider = 'Your team';
  static String handedTitle(String who) => 'Handed to $who';
  static String handedLine(DateTime t) => 'At ${BookCopy.time(t)}. It’s in their medicines.';
  static String toPay(int paise) => 'They pay ${rupees(paise)}.';
  static const payLater = 'Payments in the app switch on soon.';
  static const riderMeds = 'Medicines stay sealed in the bag. Only the shop sees what’s inside.';
  static String bag(int n) => n == 1 ? '1 item in the bag' : '$n items in the bag';
  // register
  static const registerTitle = 'H1 register';
  static const registerEmpty = 'Nothing yet. A Schedule H1 medicine you hand over lands here, with its batch.';
  static const registerKeep = 'Kept for 3 years, as the Drugs Rules ask. Printing and export switch on soon.';
  static String registerRow(H1Entry e) => [
    'Dr ${e.prescriber}',
    ?e.registration,
    if (e.packs case final p?) p == 1 ? '1 pack' : '$p packs',
    if (e.batch case final b?) 'batch $b',
  ].where((s) => s.isNotEmpty).join(' · ');
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const tryAgain = 'Try again';
  static const notYours = 'This part is for the pharmacist.';
  static String refusal(String? w) => switch (w) {
    'above_mrp' => 'A price can’t be above the MRP printed on the pack.',
    'field_invalid:packs' => 'Packs are 1 to 50.',
    'field_invalid:mrp' => 'Type the MRP printed on the pack.',
    'field_invalid:ready_by' => 'Pick when it’s ready.',
    'nothing_to_give' => 'Nothing is ticked. If you can’t fill any of it, tell them why instead.',
    'field_invalid:name' => 'Type the other brand’s name as printed (not the same as what’s written).',
    'field_invalid:salt' => 'Type the salt, strength and form for both.',
    'swap_not_same' => 'Only the same salt, strength and form can be offered.',
    'already_asked' => 'You’ve already asked about this one.',
    'no_swap' => 'The doctor asked for this brand only.',
    'swap_waiting' => 'Wait for their answer to the swap first.',
    'field_invalid:batch' => 'Type the batch as printed.',
    'field_invalid:expiry' => 'Type the expiry as printed, like 06/27.',
    'expired' => 'That’s past its expiry. Use another pack.',
    'not_a_rider' => 'Pick someone with the Delivery role.',
    'field_invalid:words' => 'Say why in a few words.',
    'code_locked' => locked,
    'not_open' => 'This order has moved on. Pull down to read it again.',
    'not_your_part' => notYours,
    'pharmacy_paused' => paused,
    'off' => 'Orders switch on soon.',
    _ => 'That didn’t go through. Try again.',
  };
}

/// This screen's partners state: the real app's, else Shree Medical in memory as [role].
LivePartners _shop(BuildContext context, {TeamRole role = TeamRole.owner, String? order}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  final ps = LivePartners.sample(
    orders: MemoryOrdersService.sample(role: role, me: role == TeamRole.delivery ? 'u-suresh' : 'me'),
  );
  ps.order = order;
  return ps;
}

String _first(String name) => name.trim().split(RegExp(r'\s+')).first;

// ---------------------------------------------------------------------------------------------------------------- Q3

/// Q3: every order by where it stands: what needs you first (new prescriptions to check, orders ready to hand over),
/// then packing, ready, on its way, earlier. A rider sees only the orders out with them.
class PharmacyOrders extends StatefulWidget {
  const PharmacyOrders({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<PharmacyOrders> createState() => _PharmacyOrdersState();
}

class _PharmacyOrdersState extends State<PharmacyOrders> {
  LivePartners? _ps;
  bool _failed = false;
  bool _reading = false;
  int _page = 0;
  Timer? _tick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ps != null) return;
    _ps = _shop(context, role: widget.sampleRole);
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final ps = _ps!;
    if (_reading) return;
    _reading = true;
    if (ps.org == null) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        ps.org = list.where((o) => o.kind == ProKind.pharmacy).firstOrNull?.id ?? list.firstOrNull?.id;
      }
    }
    final org = ps.org;
    final r = org == null ? null : await ps.orders.orgOrders(org);
    _reading = false;
    if (!mounted) return;
    setState(() {
      if (r?.value case final got?) {
        ps.orgOrders[org!] = got;
        _failed = false;
      } else {
        _failed = true;
      }
    });
  }

  void _open(OrgOrderRow o, TeamRole role) {
    _ps!.order = o.id;
    final checks = role == TeamRole.owner || role == TeamRole.pharmacist;
    to(context, switch (o.status) {
      OrderStatus.sent || OrderStatus.declined || OrderStatus.cancelled => checks ? 'Q4' : 'Q5',
      OrderStatus.accepted => o.swapsWaiting > 0 && checks ? 'Q4' : 'Q5',
      _ => 'Q5',
    });
  }

  Future<void> _delivers(String org, bool on) async {
    final r = await _ps!.orders.setDelivers(org, on);
    if (!mounted) return;
    if (r.ok) await _read();
  }

  Widget _row(OrgOrderRow o, TeamRole role) {
    final (pill, tone) = switch (o.status) {
      OrderStatus.sent => (PharmacyWords.pillNew, Tone.now),
      OrderStatus.accepted when o.swapsWaiting > 0 => (PharmacyWords.pillSwap, Tone.waiting),
      OrderStatus.accepted => (PharmacyWords.pillPacking, Tone.info),
      OrderStatus.ready => (PharmacyWords.pillReady, Tone.done),
      OrderStatus.out => (PharmacyWords.pillOut, Tone.info),
      OrderStatus.handedOver => (PharmacyWords.pillDone, Tone.done),
      OrderStatus.declined => (PharmacyWords.pillDeclined, Tone.warning),
      OrderStatus.cancelled => (PharmacyWords.pillCancelled, Tone.warning),
    };
    final sub = [
      if (role == TeamRole.delivery) ...[?o.address, ?o.pincode] else PharmacyWords.medicines(o.lines),
      if (role != TeamRole.delivery) o.how == 'delivery' ? PharmacyWords.delivery : PharmacyWords.pickup,
      switch (o.status) {
        OrderStatus.sent => PharmacyWords.sent(o.sentAt),
        OrderStatus.accepted || OrderStatus.ready when o.readyBy != null => PharmacyWords.readyBy(o.readyBy!),
        OrderStatus.out when o.rider != null && role != TeamRole.delivery => PharmacyWords.withRider(o.rider!),
        OrderStatus.handedOver when o.handedAt != null => PharmacyWords.handed(o.handedAt!),
        _ => '',
      },
    ].where((s) => s.isNotEmpty).join(' · ');
    return ListRow(
      title: o.forName,
      subtitle: sub,
      leading: PartnerCircle(o.how == 'delivery' ? RisoGlyph.pin : RisoGlyph.capsule),
      trailing: StatePill(pill, tone: tone),
      onTap: () => _open(o, role),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final ps = _ps!;
    final got = ps.org == null ? null : ps.orgOrders[ps.org];
    final role = got?.role ?? widget.sampleRole;
    final rows = got?.orders ?? const <OrgOrderRow>[];
    final checks = role == TeamRole.owner || role == TeamRole.pharmacist;
    final needs = [
      for (final o in rows)
        if ((o.status == OrderStatus.sent && checks) ||
            (o.status == OrderStatus.ready && o.how == 'pickup' && role != TeamRole.delivery) ||
            (o.status == OrderStatus.ready && o.how == 'delivery' && role != TeamRole.delivery) ||
            (o.status == OrderStatus.out && role == TeamRole.delivery))
          o,
    ];
    final packing = [
      for (final o in rows)
        if (o.status == OrderStatus.accepted) o,
    ];
    final ready = [
      for (final o in rows)
        if (o.status == OrderStatus.ready && !needs.contains(o)) o,
    ];
    final out = [
      for (final o in rows)
        if (o.status == OrderStatus.out && !needs.contains(o)) o,
    ];
    final earlier = [
      for (final o in rows)
        if (!o.status.live) o,
    ];
    final open = rows.where((o) => o.status.live).length;
    final now = partnerNow();
    final cards = [
      for (final o in needs.take(3))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: PharmacyWords.pill, palette: p.palette),
            const SizedBox(height: 8),
            Txt.title(
              o.status == OrderStatus.sent ? PharmacyWords.newCard(o.forName) : PharmacyWords.readyCard(o.forName),
            ),
            Txt.sub(switch (o.status) {
              OrderStatus.sent => PharmacyWords.newLine(o.lines, o.sentAt),
              OrderStatus.out => [?o.address, ?o.pincode].join(' · '),
              _ when o.how == 'delivery' => PharmacyWords.sendWith,
              _ => PharmacyWords.readyLine,
            }, muted: true),
            const SizedBox(height: 16),
            CapsuleButton(
              label: o.status == OrderStatus.sent ? PharmacyWords.check : PharmacyWords.handOver,
              expand: true,
              onPressed: () => _open(o, role),
            ),
          ],
        ),
    ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.pharmacy.label, palette: p.palette),
          Txt.label(dayLine(now), muted: true),
        ],
      ),
      greeting: PharmacyWords.orders,
      rolling: got == null
          ? null
          : Semantics(
              liveRegion: true,
              child: Text(
                got.paused ? PharmacyWords.paused : PharmacyWords.counts(open),
                style: PorcelainText.body.copyWith(color: got.paused ? c.sos : c.muted),
              ),
            ),
      stack: got == null && !_failed
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : got == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Txt.sub(PharmacyWords.cantRead, muted: true),
                const SizedBox(height: 12),
                CapsuleButton(label: PharmacyWords.tryAgain, tone: CapsuleTone.white, onPressed: _read),
              ],
            )
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KindPill(label: PharmacyWords.pill, palette: PorcelainKind.report.palette(c)),
                const SizedBox(height: 8),
                Txt.title(
                  rows.isEmpty
                      ? (role == TeamRole.delivery ? PharmacyWords.emptyRider : PharmacyWords.empty)
                      : PartnerWords.nothing,
                ),
                Txt.sub(
                  role == TeamRole.delivery ? PharmacyWords.emptyRiderLine : PharmacyWords.emptyLine,
                  muted: true,
                ),
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (_failed && got != null) const Txt.sub(PharmacyWords.cantRead, muted: true),
        for (final (title, list) in [
          (PharmacyWords.needYou, needs),
          (PharmacyWords.packing, packing),
          (PharmacyWords.ready, ready),
          (PharmacyWords.out, out),
          (PharmacyWords.done, earlier),
        ])
          if (list.isNotEmpty) Section(title, child: ListCard(children: [for (final o in list) _row(o, role)])),
        if (got != null && role == TeamRole.owner)
          ListCard(
            children: [
              ToggleRow(
                PharmacyWords.delivers,
                subtitle: PharmacyWords.deliversLine,
                on: got.delivers,
                onChanged: (v) => unawaited(_delivers(ps.org!, v)),
              ),
            ],
          ),
        if (checks)
          ListCard(
            children: [
              ListRow(
                title: PharmacyWords.register,
                subtitle: PharmacyWords.registerLine,
                leading: const PartnerCircle(RisoGlyph.records),
                onTap: () => to(context, 'Q5-register'),
              ),
            ],
          ),
      ],
      caughtUp: PartnerWords.caughtUp,
      bar: partnerBar(context, ProKind.pharmacy, 1),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- Q4

/// One order's line being checked: what the pharmacist typed, kept until Send.
class _Check {
  _Check(OrderLine l)
    : have = l.have ?? true,
      packs = l.packs ?? 1,
      mrp = TextEditingController(text: l.mrpPaise == null ? '' : _plainRupees(l.mrpPaise!)),
      price = TextEditingController(text: l.pricePaise == null ? '' : _plainRupees(l.pricePaise!));
  bool have;
  int packs;
  final TextEditingController mrp;
  final TextEditingController price;

  void dispose() {
    mrp.dispose();
    price.dispose();
  }
}

String _plainRupees(int paise) => paise % 100 == 0 ? '${paise ~/ 100}' : (paise / 100).toStringAsFixed(2);

/// Reads one order for the pharmacy, keeping the last good read.
mixin _OrderRead<T extends StatefulWidget> on State<T> {
  LivePartners? ps;
  bool failed = false;
  String? said;

  OrgOrder? get order => ps?.order == null ? null : ps!.orderPages[ps!.order];

  Future<void> readOrder() async {
    final p = ps!;
    final id = p.order;
    if (id == null) return;
    final r = await p.orders.order(id);
    if (!mounted) return;
    setState(() {
      if (r.value case final got?) {
        p.orderPages[id] = got;
        failed = false;
      } else {
        failed = true;
        if (r.word == 'not_your_part') said = PharmacyWords.notYours;
      }
    });
  }

  Widget readingPage(BuildContext context, String title) => DetailScaffold(
    title: title,
    onBack: () => back(context),
    sections: [
      if (failed)
        Stacked([
          Txt.sub(said ?? PharmacyWords.cantRead, muted: true),
          if (said == null) CapsuleButton(label: PharmacyWords.tryAgain, tone: CapsuleTone.white, onPressed: readOrder),
        ], gap: 12)
      else
        const PorcelainCard(child: Skeleton(child: SkeletonBlock(height: 150))),
    ],
  );
}

/// Q4: the prescription exactly as the doctor signed it (owner and pharmacist only); each line ticked, its packs, the
/// MRP printed on the pack and the price (never above it); when it's ready; send the prices, or say why it can't be
/// filled. Once priced, a line may be offered as another brand, which the patient answers.
class PharmacyOrderCheck extends StatefulWidget {
  const PharmacyOrderCheck({super.key, this.sampleOrder});
  final String? sampleOrder;

  @override
  State<PharmacyOrderCheck> createState() => _PharmacyOrderCheckState();
}

class _PharmacyOrderCheckState extends State<PharmacyOrderCheck> with _OrderRead {
  final _checks = <String, _Check>{};
  Duration? _readyIn;
  bool _tomorrow = false;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ps != null) return;
    ps = _shop(context, order: widget.sampleOrder);
    unawaited(readOrder());
  }

  @override
  void dispose() {
    for (final c in _checks.values) {
      c.dispose();
    }
    super.dispose();
  }

  _Check _check(OrderLine l) => _checks.putIfAbsent(l.id, () => _Check(l));

  DateTime? get _readyBy {
    final now = clock.now();
    if (_tomorrow) {
      final ist = indiaTime(now);
      // 10 am in India tomorrow, as the moment it is
      final local = DateTime.utc(ist.year, ist.month, ist.day + 1, 10).subtract(const Duration(hours: 5, minutes: 30));
      return local.toLocal();
    }
    final d = _readyIn;
    return d == null ? null : now.add(d);
  }

  Future<void> _send(OrgOrder o) async {
    if (_busy) return;
    final by = _readyBy;
    final lines = <LineCheck>[];
    for (final l in o.lines) {
      final ch = _check(l);
      lines.add((
        id: l.id,
        have: ch.have,
        packs: ch.have ? ch.packs : null,
        mrpPaise: ch.have ? paiseFrom(ch.mrp.text) : null,
        pricePaise: ch.have ? paiseFrom(ch.price.text) : null,
      ));
    }
    if (by == null) {
      setState(() => said = PharmacyWords.refusal('field_invalid:ready_by'));
      return;
    }
    if (lines.any((l) => l.have && (l.mrpPaise == null || l.mrpPaise! < 1))) {
      setState(() => said = PharmacyWords.refusal('field_invalid:mrp'));
      return;
    }
    if (lines.any((l) => l.have && l.pricePaise == null)) {
      setState(() => said = 'Type your price for each medicine you have.');
      return;
    }
    if (lines.any((l) => l.have && l.pricePaise! > l.mrpPaise!)) {
      setState(() => said = PharmacyWords.refusal('above_mrp'));
      return;
    }
    setState(() {
      _busy = true;
      said = null;
    });
    final r = await ps!.orders.accept(o.id, lines, by);
    if (!mounted) return;
    setState(() {
      _busy = false;
      said = r.ok ? null : PharmacyWords.refusal(r.word);
    });
    if (r.ok) await readOrder();
  }

  Future<void> _decline(OrgOrder o) async {
    final done = await showPorcelainSheet<bool>(
      context,
      title: PharmacyWords.declineTitle,
      builder: (c) => _DeclineSheet(order: o, orders: ps!.orders),
    );
    if (done == true && mounted) await readOrder();
  }

  Future<void> _offer(OrgOrder o, OrderLine l) async {
    final done = await showPorcelainSheet<bool>(
      context,
      title: PharmacyWords.swapTitle,
      builder: (c) => _SwapSheet(line: l, orders: ps!.orders),
    );
    if (done == true && mounted) await readOrder();
  }

  Widget _rxCard(OrgOrder o) {
    final rx = o.rx;
    if (rx == null) return const SizedBox.shrink();
    return PorcelainCard(
      child: Stacked([
        Txt.label(PharmacyWords.prescription, muted: true),
        Txt.row(PharmacyWords.signedBy(rx.doctor, rx.signedAt)),
        if (PharmacyWords.registration(rx.council, rx.registration) case final r when r.isNotEmpty)
          Txt.sub(r, muted: true),
        if (rx.allergyKept.isNotEmpty)
          Txt.sub(PharmacyWords.allergy(rx.allergyKept), color: Porcelain.of(context).colors.warningDeep),
        for (final i in rx.items) Stacked([Txt.row(i.name), Txt.sub(i.howToRead, muted: true)], gap: 2),
        const Txt.caption(PharmacyWords.asWritten),
      ], gap: 10),
    );
  }

  Widget _lineEdit(OrderLine l) {
    final ch = _check(l);
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            Expanded(child: Txt.row(l.name)),
            if (l.noSwap) const StatePill(PharmacyWords.noSwap, tone: Tone.info),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PzChip(
              PharmacyWords.haveIt,
              palette: Porcelain.of(context).palette,
              on: ch.have,
              onTap: () => setState(() => ch.have = true),
            ),
            PzChip(
              PharmacyWords.dontHave,
              palette: Porcelain.of(context).palette,
              on: !ch.have,
              onTap: () => setState(() => ch.have = false),
            ),
          ],
        ),
        if (ch.have) ...[
          PackCount(
            label: PharmacyWords.packs,
            value: ch.packs,
            onLess: ch.packs <= 1 ? null : () => setState(() => ch.packs--),
            onMore: ch.packs >= 50 ? null : () => setState(() => ch.packs++),
          ),
          _Money(label: PharmacyWords.mrp, controller: ch.mrp, onChanged: () => setState(() {})),
          _Money(label: PharmacyWords.price, controller: ch.price, onChanged: () => setState(() {})),
          const Txt.caption(PharmacyWords.neverAbove),
        ],
      ], gap: 12),
    );
  }

  Widget _linePriced(OrgOrder o, OrderLine l) {
    final c = Porcelain.of(context).colors;
    final s = l.swap;
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            Expanded(child: Txt.row(l.name)),
            if (l.noSwap) const StatePill(PharmacyWords.noSwap, tone: Tone.info),
          ],
        ),
        Txt.sub(
          l.have == false
              ? PharmacyWords.dontHave
              : [
                  if (l.pricePaise case final pr?) PharmacyWords.each(l.packs ?? 1, pr),
                  if (l.mrpPaise case final m? when m != l.pricePaise) 'MRP ${rupees(m)}',
                ].join(' · '),
          muted: true,
        ),
        if (s != null)
          Txt.sub(switch (s.state) {
            'asked' => PharmacyWords.waitingSwap(_first(o.patientName)),
            'yes' => PharmacyWords.swapYes(s.name),
            _ => PharmacyWords.swapNo(s.name),
          }, color: s.state == 'asked' ? c.peachDeep : c.muted),
        if (s == null && l.have == true && !l.noSwap && o.status == OrderStatus.accepted)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: PharmacyWords.offer,
              tone: CapsuleTone.white,
              onPressed: () => unawaited(_offer(o, l)),
            ),
          ),
      ], gap: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final o = order;
    if (o == null) return readingPage(context, PharmacyWords.orders);
    final who = _first(o.patientName);
    final checks = o.checksRx;
    final open = o.status == OrderStatus.sent;
    final Widget? action = switch (o.status) {
      OrderStatus.sent when checks => dock(PharmacyWords.sendPrices(who), () => unawaited(_send(o)), busy: _busy),
      OrderStatus.accepted when !o.swapWaiting => dock(PharmacyWords.pack, () => to(context, 'Q5')),
      _ => null,
    };
    return DetailScaffold(
      title: o.patientName,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Txt.sub(
          [
            if (o.patientAge case final a?) PharmacyWords.age(a),
            o.delivery ? PharmacyWords.delivery : PharmacyWords.pickup,
            PharmacyWords.sent(o.sentAt),
          ].join(' · '),
          muted: true,
        ),
        if (o.delivery && o.address != null)
          Txt.sub('${PharmacyWords.deliverTo}: ${[o.address, ?o.pincode].join(', ')}'),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(PharmacyWords.cantRead, muted: true),
        if (!checks) const Txt.sub(PharmacyWords.checkedBy, muted: true),
        _rxCard(o),
        if (o.status == OrderStatus.declined)
          PorcelainCard(
            child: Stacked([
              const Txt.row(PharmacyWords.declinedLine),
              if (PharmacyWords.reasons[o.declinedReason] case final r?) Txt.sub(r, muted: true),
              if (o.declinedWords case final w?) Txt.sub('“$w”'),
            ], gap: 6),
          ),
        if (o.status == OrderStatus.cancelled) const PorcelainCard(child: Txt.row(PharmacyWords.cancelledLine)),
        if (open && checks) ...[
          for (final l in o.lines) _lineEdit(l),
          Section(
            PharmacyWords.readyWhen,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, d) in [
                  (PharmacyWords.readyIn30, const Duration(minutes: 30)),
                  (PharmacyWords.readyIn60, const Duration(hours: 1)),
                  (PharmacyWords.readyIn120, const Duration(hours: 2)),
                ])
                  PzChip(
                    label,
                    palette: Porcelain.of(context).palette,
                    on: !_tomorrow && _readyIn == d,
                    onTap: () => setState(() {
                      _readyIn = d;
                      _tomorrow = false;
                    }),
                  ),
                PzChip(
                  PharmacyWords.readyTomorrow,
                  palette: Porcelain.of(context).palette,
                  on: _tomorrow,
                  onTap: () => setState(() => _tomorrow = true),
                ),
              ],
            ),
          ),
        ] else if (o.status != OrderStatus.declined && o.status != OrderStatus.cancelled)
          for (final l in o.lines) _linePriced(o, l),
        if (said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (checks && (o.status == OrderStatus.sent || o.status == OrderStatus.accepted))
          Center(
            child: TextLink(label: PharmacyWords.decline, onPressed: () => unawaited(_decline(o))),
          ),
      ],
    );
  }
}

/// A count of packs with − and + (a screen reader hears "More packs", "Fewer packs").
class PackCount extends StatelessWidget {
  const PackCount({super.key, required this.label, required this.value, this.onLess, this.onMore});
  final String label;
  final int value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  Widget _round(BuildContext context, {required bool more, VoidCallback? onTap}) {
    final c = Porcelain.of(context).colors;
    final ink = onTap == null ? c.faint : c.ink;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '${more ? 'More' : 'Fewer'} $label',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: c.card,
            shape: BoxShape.circle,
            border: Border.all(color: c.hairline),
          ),
          alignment: Alignment.center,
          child: more
              ? RisoIcon(RisoGlyph.plus, size: 20, color: ink, printed: false)
              : Container(width: 14, height: 2, color: ink),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Txt.sub(label, muted: true)),
      _round(context, more: false, onTap: onLess),
      SizedBox(width: 56, child: Center(child: Txt.title('$value'))),
      _round(context, more: true, onTap: onMore),
    ],
  );
}

class _Money extends StatelessWidget {
  const _Money({required this.label, required this.controller, required this.onChanged});
  final String label;
  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.label(label, muted: true),
    Semantics(
      label: label,
      child: PzInput(
        controller: controller,
        hint: '₹',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => onChanged(),
      ),
    ),
  ], gap: 6);
}

class _DeclineSheet extends StatefulWidget {
  const _DeclineSheet({required this.order, required this.orders});
  final OrgOrder order;
  final OrdersService orders;

  @override
  State<_DeclineSheet> createState() => _DeclineSheetState();
}

class _DeclineSheetState extends State<_DeclineSheet> {
  String? _reason;
  final _words = TextEditingController();
  bool _busy = false;
  String? _said;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null) {
      setState(() => _said = PharmacyWords.pickReason);
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    final w = _words.text.trim();
    final r = await widget.orders.decline(widget.order.id, reason, w.isEmpty ? null : w);
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _said = PharmacyWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Stacked([
      const Txt.sub(PharmacyWords.declineSay, muted: true),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final MapEntry(:key, :value) in PharmacyWords.reasons.entries)
            PzChip(
              value,
              palette: Porcelain.of(context).palette,
              on: _reason == key,
              onTap: () => setState(() => _reason = key),
            ),
        ],
      ),
      Semantics(
        label: PharmacyWords.declineWords,
        child: PzInput(controller: _words, hint: PharmacyWords.declineWords, lines: 2),
      ),
      if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      CapsuleButton(label: PharmacyWords.declineSend, expand: true, busy: _busy, onPressed: _send),
    ], gap: 14);
  }
}

class _SwapSheet extends StatefulWidget {
  const _SwapSheet({required this.line, required this.orders});
  final OrderLine line;
  final OrdersService orders;

  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  final _f = {
    for (final k in ['salt', 'strength', 'form', 'name', 'swapSalt', 'swapStrength', 'swapForm', 'mrp', 'price'])
      k: TextEditingController(),
  };
  bool _busy = false;
  String? _said;

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _ask() async {
    if (_busy) return;
    final mrp = paiseFrom(_f['mrp']!.text);
    final price = paiseFrom(_f['price']!.text);
    if (mrp == null || price == null) {
      setState(() => _said = PharmacyWords.refusal('field_invalid:mrp'));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await widget.orders.offerSwap(widget.line.id, (
      salt: _f['salt']!.text,
      strength: _f['strength']!.text,
      form: _f['form']!.text,
      name: _f['name']!.text,
      swapSalt: _f['swapSalt']!.text,
      swapStrength: _f['swapStrength']!.text,
      swapForm: _f['swapForm']!.text,
      mrpPaise: mrp,
      pricePaise: price,
    ));
    if (!mounted) return;
    if (r.ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _said = PharmacyWords.refusal(r.word);
    });
  }

  Widget _field(String key, String label, {TextInputType? keyboard}) => Semantics(
    label: label,
    child: PzInput(controller: _f[key], hint: label, keyboardType: keyboard),
  );

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    const money = TextInputType.numberWithOptions(decimal: true);
    return Stacked([
      const Txt.sub(PharmacyWords.swapLine, muted: true),
      Txt.label('${PharmacyWords.writtenIs}: ${widget.line.name}', muted: true),
      _field('salt', PharmacyWords.salt),
      _field('strength', PharmacyWords.strength),
      _field('form', PharmacyWords.form),
      const Txt.label(PharmacyWords.offerIs, muted: true),
      _field('name', PharmacyWords.name),
      _field('swapSalt', PharmacyWords.salt),
      _field('swapStrength', PharmacyWords.strength),
      _field('swapForm', PharmacyWords.form),
      _field('mrp', PharmacyWords.mrp, keyboard: money),
      _field('price', PharmacyWords.price, keyboard: money),
      const Txt.caption(PharmacyWords.swapCheck),
      if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
      CapsuleButton(label: PharmacyWords.swapAsk, expand: true, busy: _busy, onPressed: _ask),
    ], gap: 12);
  }
}

// ---------------------------------------------------------------------------------------------------------------- Q5

/// Q5: pack each line with the batch and expiry printed on it (Schedule H1 marked), which makes the patient's one-time
/// code; then the code typed at the counter, or the order sent out with a rider who types it at the door. A rider sees
/// the address and how many items, never the medicines.
class PharmacyOrderPack extends StatefulWidget {
  const PharmacyOrderPack({
    super.key,
    this.sampleOrder,
    this.sampleRole = TeamRole.owner,
    this.sampleSwapAnswered = false,
  });
  final String? sampleOrder;
  final TeamRole sampleRole;

  /// The atlas: the sample's waiting swap answered no, so the order can be packed.
  final bool sampleSwapAnswered;

  @override
  State<PharmacyOrderPack> createState() => _PharmacyOrderPackState();
}

class _PharmacyOrderPackState extends State<PharmacyOrderPack> with _OrderRead {
  final _batch = <String, TextEditingController>{};
  final _expiry = <String, TextEditingController>{};
  final _h1 = <String, bool>{};
  final _code = TextEditingController();
  String? _rider;
  bool _busy = false;
  bool _locked = false;
  OrgOrderRow? _row;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ps != null) return;
    ps = _shop(context, role: widget.sampleRole, order: widget.sampleOrder);
    unawaited(_start());
  }

  Future<void> _start() async {
    if (widget.sampleSwapAnswered && LiveWorld.maybeOf(context)?.pro?.partners == null) {
      // the atlas: Meera already said no to the swap, so Dolo 650 goes as written
      final mem = ps!.orders;
      if (mem is MemoryOrdersService) {
        final o = mem.orders[widget.sampleOrder];
        if (o != null) {
          for (final (i, l) in o.lines.indexed) {
            if (l.swap case final s?) {
              o.lines[i] = l.copy(
                swap: OrderSwap(
                  name: s.name,
                  salt: s.salt,
                  strength: s.strength,
                  form: s.form,
                  mrpPaise: s.mrpPaise,
                  pricePaise: s.pricePaise,
                  state: 'no',
                ),
              );
            }
          }
        }
      }
    }
    await _readAll();
    // the shop's shelf (Q6), to say which batch to hand out first; nothing changes until they type what's packed
    final org = ps!.org;
    if (org == null || !mounted) return;
    final st = await ps!.orders.orgStock(org);
    if (!mounted) return;
    if (st.value case final got?) setState(() => ps!.stockViews[org] = got);
  }

  /// The batch of [name] on this shop's shelf to go out first, if it keeps one.
  StockBatch? _firstOut(String name) {
    final v = ps?.org == null ? null : ps!.stockViews[ps!.org];
    if (v == null) return null;
    return medicinesOf(v).where((m) => m.key == stockKey(name)).firstOrNull?.firstOut(v.today);
  }

  /// The order (everyone but a rider), and the shop's row for it (a rider's whole view: address, items, the code).
  Future<void> _readAll() async {
    final p = ps!;
    final rider =
        (p.org == null ? null : p.orgOrders[p.org]?.role) == TeamRole.delivery ||
        (LiveWorld.maybeOf(context)?.pro?.partners == null && widget.sampleRole == TeamRole.delivery);
    if (!rider) await readOrder();
    if (!mounted) return;
    if (rider || order == null) {
      if (p.org == null) {
        final all = await p.service.orgs();
        if (all.value case final list?) {
          p.orgs = list;
          p.org = list.where((o) => o.kind == ProKind.pharmacy).firstOrNull?.id ?? list.firstOrNull?.id;
        }
      }
      final org = p.org;
      final r = org == null ? null : await p.orders.orgOrders(org);
      if (!mounted) return;
      setState(() {
        if (r?.value case final got?) {
          p.orgOrders[org!] = got;
          _row = got.orders.where((x) => x.id == p.order).firstOrNull;
          failed = _row == null;
          if (_row != null) said = null;
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in [..._batch.values, ..._expiry.values]) {
      c.dispose();
    }
    _code.dispose();
    super.dispose();
  }

  Future<void> _packed(OrgOrder o) async {
    if (_busy) return;
    final lines = <LinePack>[];
    for (final l in o.lines.where((l) => l.have == true)) {
      final b = _batch[l.id]?.text.trim() ?? '';
      final e = monthFrom(_expiry[l.id]?.text ?? '');
      if (b.isEmpty) {
        setState(() => said = PharmacyWords.refusal('field_invalid:batch'));
        return;
      }
      if (e == null) {
        setState(() => said = PharmacyWords.refusal('field_invalid:expiry'));
        return;
      }
      lines.add((id: l.id, batch: b, expiry: e, h1: _h1[l.id] ?? false));
    }
    setState(() {
      _busy = true;
      said = null;
    });
    final r = await ps!.orders.ready(o.id, lines);
    if (!mounted) return;
    setState(() {
      _busy = false;
      said = r.ok ? null : PharmacyWords.refusal(r.word);
    });
    if (r.ok) await _readAll();
  }

  Future<void> _hand(String id) async {
    final typed = _code.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (_busy || typed.length != 6) return;
    setState(() {
      _busy = true;
      said = null;
    });
    final r = await ps!.orders.handOver(id, typed);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.value case final got?) {
        if (!got.handed) {
          said = got.triesLeft <= 0 ? PharmacyWords.locked : PharmacyWords.wrong(got.triesLeft);
          _locked = got.triesLeft <= 0;
          _code.clear();
        }
      } else {
        said = PharmacyWords.refusal(r.word);
        _locked = r.word == 'code_locked';
      }
    });
    if (r.value?.handed == true) {
      unawaited(HapticFeedback.mediumImpact());
      await _readAll();
    }
  }

  Future<void> _sendOut(OrgOrder o) async {
    final rider = _rider ?? (o.riders.length == 1 ? o.riders.first.id : null);
    if (_busy || rider == null) return;
    setState(() => _busy = true);
    final r = await ps!.orders.sendOut(o.id, rider);
    if (!mounted) return;
    setState(() {
      _busy = false;
      said = r.ok ? null : PharmacyWords.refusal(r.word);
    });
    if (r.ok) await _readAll();
  }

  Widget _codeBox(String id, String line) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Stacked([
        const Txt.title(PharmacyWords.codeTitle),
        Txt.sub(line, muted: true),
        Semantics(
          label: PharmacyWords.codeTitle,
          child: PzInput(controller: _code, hint: PharmacyWords.codeHint, big: true, onChanged: (_) => setState(() {})),
        ),
        if (said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        CapsuleButton(
          label: PharmacyWords.handIt,
          expand: true,
          busy: _busy,
          onPressed: _locked || _code.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '').length != 6
              ? null
              : () => unawaited(_hand(id)),
        ),
      ], gap: 12),
    );
  }

  Widget _handed(String who, DateTime at) => PorcelainCard(
    hero: true,
    child: Stacked([
      RisoIcon(RisoGlyph.check, size: 32, color: Porcelain.of(context).colors.ink),
      Txt.title(PharmacyWords.handedTitle(who)),
      Txt.sub(PharmacyWords.handedLine(at), muted: true),
    ], gap: 8),
  );

  Widget _riderPage(OrgOrderRow? row) {
    if (row == null) return readingPage(context, PharmacyWords.orders);
    return DetailScaffold(
      title: row.forName,
      onBack: () => back(context),
      hero: Stacked([
        Txt.row([?row.address, ?row.pincode].join(', ')),
        Txt.sub(PharmacyWords.bag(row.lines), muted: true),
        if (row.totalPaise case final t? when row.status == OrderStatus.out) Txt.row(PharmacyWords.collect(t)),
        const Txt.caption(PharmacyWords.riderMeds),
      ], gap: 6),
      sections: [
        if (row.status == OrderStatus.out) _codeBox(row.id, PharmacyWords.doorLine),
        if (row.status == OrderStatus.handedOver) _handed(row.forName, row.handedAt ?? clock.now()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final o = order;
    if (o == null) return _riderPage(_row);
    final who = _first(o.patientName);
    final checks = o.checksRx;
    final given = o.lines.where((l) => l.have == true).toList();
    final Widget? action = switch (o.status) {
      OrderStatus.accepted when checks && !o.swapWaiting => dock(
        PharmacyWords.packed,
        () => unawaited(_packed(o)),
        busy: _busy,
      ),
      OrderStatus.ready when o.delivery && o.riders.isNotEmpty => dock(
        PharmacyWords.sendOut(
          o.riders
                  .where((r) => r.id == (_rider ?? (o.riders.length == 1 ? o.riders.first.id : null)))
                  .firstOrNull
                  ?.name ??
              '…',
        ),
        () => unawaited(_sendOut(o)),
        busy: _busy,
      ),
      _ => null,
    };
    return DetailScaffold(
      title: o.status == OrderStatus.accepted ? PharmacyWords.packTitle : o.patientName,
      onBack: () => back(context),
      action: action,
      hero: Stacked([
        Txt.sub(
          [
            if (o.status == OrderStatus.accepted) o.patientName,
            o.delivery ? PharmacyWords.delivery : PharmacyWords.pickup,
            if (o.readyBy case final t?) PharmacyWords.readyBy(t),
          ].join(' · '),
          muted: true,
        ),
        if (o.delivery && o.address != null) Txt.sub([o.address, ?o.pincode].join(', ')),
        if (o.status != OrderStatus.handedOver) Txt.row(PharmacyWords.toPay(o.totalPaise)),
      ], gap: 6),
      sections: [
        if (failed) const Txt.sub(PharmacyWords.cantRead, muted: true),
        if (o.status == OrderStatus.accepted) ...[
          if (!checks) const Txt.sub(PharmacyWords.counterWaits, muted: true),
          if (o.swapWaiting) Txt.sub(PharmacyWords.waitingSwap(who), color: c.peachDeep),
          for (final l in given)
            PorcelainCard(
              child: Stacked([
                Txt.row(l.given),
                if (l.givenPrice case final pr?) Txt.sub(PharmacyWords.each(l.packs ?? 1, pr), muted: true),
                if (checks) ...[
                  if (_firstOut(l.given) case final b?)
                    Stacked([
                      Txt.caption(PharmacyWords.firstOut(b.batch, b.expiry, b.packs)),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CapsuleButton(
                          label: PharmacyWords.useIt,
                          tone: CapsuleTone.white,
                          onPressed: () => setState(() {
                            _batch.putIfAbsent(l.id, TextEditingController.new).text = b.batch;
                            _expiry.putIfAbsent(l.id, TextEditingController.new).text =
                                '${b.expiry.month.toString().padLeft(2, '0')}/${b.expiry.year}';
                            _h1[l.id] = b.h1;
                          }),
                        ),
                      ),
                    ], gap: 8),
                  Semantics(
                    label: PharmacyWords.batch,
                    child: PzInput(
                      controller: _batch.putIfAbsent(l.id, TextEditingController.new),
                      hint: PharmacyWords.batch,
                    ),
                  ),
                  Semantics(
                    label: PharmacyWords.expiry,
                    child: PzInput(
                      controller: _expiry.putIfAbsent(l.id, TextEditingController.new),
                      hint: PharmacyWords.expiry,
                      keyboardType: TextInputType.datetime,
                    ),
                  ),
                  ToggleRow(
                    PharmacyWords.h1,
                    subtitle: PharmacyWords.h1Line,
                    on: _h1[l.id] ?? false,
                    onChanged: (v) => setState(() => _h1[l.id] = v),
                  ),
                ],
              ], gap: 10),
            ),
          if (said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        ],
        if (o.status == OrderStatus.ready && !o.delivery) _codeBox(o.id, PharmacyWords.codeLine),
        if (o.status == OrderStatus.ready && o.delivery)
          Section(
            PharmacyWords.sendWith,
            child: o.riders.isEmpty
                ? Stacked([
                    const Txt.sub(PharmacyWords.noRiders, muted: true),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: CapsuleButton(
                        label: PharmacyWords.addRider,
                        tone: CapsuleTone.white,
                        onPressed: () => to(context, 'PT3'),
                      ),
                    ),
                  ], gap: 10)
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final r in o.riders)
                        PzChip(
                          r.name,
                          palette: Porcelain.of(context).palette,
                          on: (_rider ?? (o.riders.length == 1 ? o.riders.first.id : null)) == r.id,
                          onTap: () => setState(() => _rider = r.id),
                        ),
                    ],
                  ),
          ),
        if (o.status == OrderStatus.ready && o.delivery)
          if (said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.warningDeep)),
        if (o.status == OrderStatus.out)
          _codeBox(o.id, '${PharmacyWords.doorLine} ${PharmacyWords.withRider(o.rider?.name ?? '')}.'),
        if (o.status == OrderStatus.handedOver) _handed(who, o.handedAt ?? clock.now()),
        if (o.status != OrderStatus.accepted)
          ListCard(
            children: [
              for (final l in o.lines)
                ListRow(
                  title: l.given,
                  subtitle: l.have == false
                      ? PharmacyWords.dontHave
                      : [
                          if (l.packs case final p?) p == 1 ? '1 pack' : '$p packs',
                          if (l.batch case final b?) 'batch $b',
                          if (l.expiry case final e?) 'exp ${e.month.toString().padLeft(2, '0')}/${e.year % 100}',
                          if (l.h1) 'H1',
                        ].join(' · '),
                  leading: const PartnerCircle(RisoGlyph.capsule),
                ),
            ],
          ),
        const Txt.caption(PharmacyWords.payLater),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- Q5-register

/// The H1 register: every Schedule H1 medicine handed over, with the patient, the prescriber and their registration,
/// the packs and the batch; kept 3 years. Owner and pharmacist only.
class PharmacyRegister extends StatefulWidget {
  const PharmacyRegister({super.key});

  @override
  State<PharmacyRegister> createState() => _PharmacyRegisterState();
}

class _PharmacyRegisterState extends State<PharmacyRegister> {
  LivePartners? _ps;
  List<H1Entry>? _rows;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ps != null) return;
    _ps = _shop(context);
    unawaited(_read());
  }

  Future<void> _read() async {
    final ps = _ps!;
    if (ps.org == null) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        ps.org = list.where((o) => o.kind == ProKind.pharmacy).firstOrNull?.id ?? list.firstOrNull?.id;
      }
    }
    final org = ps.org;
    final r = org == null ? null : await ps.orders.h1(org);
    if (!mounted) return;
    setState(() {
      if (r?.value case final got?) {
        _rows = got;
        _said = null;
      } else {
        _said = r?.word == 'not_your_part' ? PharmacyWords.notYours : PharmacyWords.cantRead;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return DetailScaffold(
      title: PharmacyWords.registerTitle,
      onBack: () => back(context),
      hero: const Txt.sub(PharmacyWords.registerKeep, muted: true),
      sections: [
        if (_said case final s?)
          Stacked([
            Txt.sub(s, muted: true),
            if (s == PharmacyWords.cantRead)
              CapsuleButton(label: PharmacyWords.tryAgain, tone: CapsuleTone.white, onPressed: _read),
          ], gap: 12)
        else if (rows == null)
          const PorcelainCard(child: Skeleton(child: SkeletonBlock(height: 150)))
        else if (rows.isEmpty)
          const PorcelainCard(child: Txt.sub(PharmacyWords.registerEmpty))
        else
          ListCard(
            children: [
              for (final e in rows)
                ListRow(
                  title: '${e.drug} · ${e.patient}',
                  subtitle: '${BookCopy.date(e.at)} · ${PharmacyWords.registerRow(e)}',
                  leading: const PartnerCircle(RisoGlyph.records),
                ),
            ],
          ),
      ],
    );
  }
}
