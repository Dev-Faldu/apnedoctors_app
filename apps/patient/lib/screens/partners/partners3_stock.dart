// The pharmacy's stock, expiry radar, reorder drafts and money (plan "Partners": Q6, EXPIRY, PAI4, Q7; deep 14; look
// 6f). In the real app every screen here runs on `20261224160000_pharmacy_stock` (deployed 2026-12-24, PS-01–PS-09):
// batches as printed, every change kept, an order handed over taking its packs off the shelf by itself.
//
// The guesses are this shop's own: packs gone in the last 4 weeks at its counter and through its orders, and nothing
// else (no seasons, no one else's sales, no drug database). A reorder or return list is a draft until the owner
// approves it; then the owner's own phone sends it to the distributor. Money is what patients paid this shop for orders
// handed over: paying in the app isn't switched on, so no fee, payout or tax line is shown.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy;
import '../../features/partners/orders.dart';
import '../../features/partners/partners.dart' show TeamRole;
import '../../features/partners/stock.dart';
import '../../features/pro/pro.dart' show ProKind;
import '../atlas.dart';
import '../kit.dart';
import 'partner_kit.dart';
import 'partners2_pharmacy.dart' show PackCount;

const _part = 'The pharmacy’s stock and money';

ScreenEntry _e(String id, String name, WidgetBuilder b) => partnerEntry(_part, id, name, ProKind.pharmacy, b);

final List<ScreenEntry> pharmacyStockScreens = [
  _e('Q6', 'Stock', (c) => const PharmacyStock()),
  _e('Q6-none', 'Stock: nothing yet', (c) => const PharmacyStock(sampleEmpty: true)),
  _e('Q6-counter', 'Stock, as the counter', (c) => const PharmacyStock(sampleRole: TeamRole.counter)),
  _e('Q6-med', 'One medicine on the shelf', (c) => const PharmacyStockMedicine(sampleKey: 'azithral500tablet')),
  _e('EXPIRY', 'Expiry radar', (c) => const PharmacyExpiry()),
  _e('EXPIRY-none', 'Expiry radar: nothing near', (c) => const PharmacyExpiry(sampleEmpty: true)),
  _e('PAI4', 'Forecast and reorder', (c) => const PharmacyReorder()),
  _e('PAI4-none', 'Forecast and reorder: nothing low', (c) => const PharmacyReorder(sampleEmpty: true)),
  _e('Q7', 'Money', (c) => const PharmacyMoney()),
  _e('Q7-team', 'Money, as the pharmacist', (c) => const PharmacyMoney(sampleRole: TeamRole.pharmacist)),
];

abstract final class StockWords {
  static const stock = 'Stock';
  static String counts(int meds, int low) => [
    meds == 1 ? '1 medicine' : '$meds medicines',
    if (low > 0) low == 1 ? '1 running low' : '$low running low',
  ].join(' · ');
  static const runningLow = 'Running low';
  static const everything = 'On your shelf';
  static const restTitle = 'Everything else';
  static String about(int days) => switch (days) {
    0 => 'Out once the orders go',
    1 => 'about 1 day',
    _ => 'about $days days',
  };
  static String lowLine(StockMedicine m) {
    if (m.free < 0) return 'Orders want ${-m.free} more than you have.';
    if (m.daysLeft case final d?) {
      return d == 0
          ? 'Nothing left once the open orders go out.'
          : 'Likely to run out in about $d ${d == 1 ? 'day' : 'days'}.';
    }
    if (m.belowLine) return 'At or below your own line of ${m.reorderAt}.';
    return 'Nothing left on the shelf.';
  }

  static String aboutTitle(int days) =>
      days == 0 ? 'Out once the orders go' : 'About $days ${days == 1 ? 'day' : 'days'} left';
  static String freeLine(StockMedicine m) => [
    '${m.free < 0 ? 0 : m.free} free',
    if (m.waiting > 0) '${m.waiting} in orders',
    if (m.past > 0) '${m.past} past their last day',
  ].join(' · ');
  static const noGuess = 'Not enough sales yet to guess';
  static const how =
      'Guessed from your own sales in the last 4 weeks, at your counter and through ApneDoctors. Seasons come in once a '
      'year of sales is.';
  static const draftReorder = 'Draft a reorder';
  static const openIt = 'Open it';
  static String nearCard(int n) => n == 1 ? '1 batch near its last day' : '$n batches near their last day';
  static String nearLine(StockBatch b) => '${b.name} goes out by ${BookCopy.date(b.lastDay)}.';
  static const seeRadar = 'See the radar';
  static const radar = 'Expiry radar';
  static String radarLine(int n) =>
      n == 0 ? 'Nothing near its last day' : (n == 1 ? '1 batch to look at' : '$n batches to look at');
  static const drafts = 'Reorder drafts';
  static String draftsLine(int n) => n == 0 ? 'Nothing running low' : (n == 1 ? '1 draft ready' : '$n drafts ready');
  static const add = 'Add a batch';
  static const addLine = 'As printed on the pack: its name, batch and expiry.';
  static const empty = 'Nothing on the shelf yet';
  static const emptyLine =
      'Add what you have, batch by batch, as printed. Orders handed over come off it by themselves.';
  static const emptyCounter = 'The owner or the pharmacist adds the stock. Sales at your counter are kept here.';
  static const cantRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const neverRead = 'Can’t reach ApneDoctors right now.';
  static const tryAgain = 'Try again';
  static const notYours = 'Stock is for the owner, the pharmacist and the counter.';

  // one medicine
  static String perDay(StockMedicine m) {
    final r = m.perDay;
    final went = m.sold == 1 ? '1 pack went' : '${m.sold} packs went';
    final over = m.days >= StockRules.window ? 'in the last 4 weeks' : 'in ${m.days} ${m.days == 1 ? 'day' : 'days'}';
    if (r == null) {
      return '$went $over. A guess starts once it’s been in stock a week and ${StockRules.minSold} packs have gone.';
    }
    final pace = r >= 1 ? 'about ${r.round()} a day' : 'about 1 every ${(1 / r).round()} days';
    return '$went $over, $pace.';
  }

  static String shelfLine(StockMedicine m) =>
      '${m.packs} on the shelf${m.waiting > 0 ? ', ${m.waiting} promised in orders' : ''}.';
  static const batches = 'Batches, first to expire first';
  static String batchTitle(StockBatch b) => 'Batch ${b.batch}';
  static String batchLine(StockBatch b) => [
    'Exp ${_month(b.expiry)}',
    b.packs == 1 ? '1 pack' : '${b.packs} packs',
    if (b.mrpPaise != null) 'MRP ${rupees(b.mrpPaise!)}',
    ?b.distributor,
  ].join(' · ');
  static const sellFirst = 'Sell first';
  static const gone = 'Can’t go out';
  static const h1 = 'Schedule H1';
  static const sold = 'Sold at the counter';
  static const more = 'More';
  static const received = 'Received';
  static const returned = 'Returned to the distributor';
  static const damaged = 'Damaged or lost';
  static const countAgain = 'Count it again';
  static const remove = 'Take it off the shelf';
  static String removeAsk(StockBatch b) => 'Take batch ${b.batch} off the shelf? Its history goes with it.';
  static const removeYes = 'Take it off';
  static const keep = 'Keep it';
  static const changes = 'What changed';
  static String move(StockMove m) => switch (m.reason) {
    StockReason.received => 'Received',
    StockReason.sold => 'Sold at the counter',
    StockReason.order => 'Handed over in an order',
    StockReason.returned => 'Returned',
    StockReason.damaged => 'Damaged or lost',
    StockReason.counted => 'Counted again',
  };
  static String delta(int d) => d > 0 ? '+$d' : '−${-d}';
  static String when(DateTime t) => '${BookCopy.date(t)}, ${BookCopy.time(t)}';
  static const packs = 'Packs';
  static String moveSave(StockReason r, int n) => switch (r) {
    StockReason.received => n == 1 ? 'Add 1 pack' : 'Add $n packs',
    _ => n == 1 ? 'Take off 1 pack' : 'Take off $n packs',
  };

  // the batch sheet
  static const newBatch = 'A new batch';
  static const editBatch = 'This batch';
  static const name = 'Name, as printed on the pack';
  static const batch = 'Batch';
  static const expiry = 'Expiry, as printed (Jun 27)';
  static const packsNow = 'Packs on the shelf';
  static const mrp = 'MRP for one pack';
  static const distributor = 'Distributor (optional)';
  static const line = 'Your reorder line (optional)';
  static const lineHint = 'Packs';
  static const h1Line = 'A Schedule H1 medicine goes in the register when it’s handed over.';
  static const save = 'Save';
  static String refusal(String? code) => switch (code) {
    'expired' => 'That pack is in its expiry month or past it. It can’t go on the shelf.',
    'name_needed' => 'Type its name as printed on the pack.',
    'batch_needed' => 'Type the batch as printed: letters, numbers, / . or -.',
    'expiry_needed' => 'Type the expiry as printed, like Jun 27 or 06/2027.',
    'packs_needed' => 'Type how many packs.',
    'mrp_wrong' => 'Type the MRP as printed, like 119 or 119.50.',
    'reorder_wrong' => 'Your line is a number of packs.',
    'stock_exists' => 'That batch is already on your shelf. Open it to change it.',
    'not_enough' => 'There aren’t that many on the shelf. Count it again if the shelf is right.',
    'not_your_part' => 'Only the owner or the pharmacist changes that.',
    'owner_only' => 'Only the owner approves a list.',
    'lines_needed' => 'Every line needs at least one pack.',
    'not_in_org' => 'You’re not on this pharmacy’s team any more.',
    _ => 'Can’t reach ApneDoctors. Try again in a moment.',
  };

  // the radar
  static const radarLede = 'Batches with packs, by the last day each can go out.';
  static const lastDayWhy =
      'Orders through ApneDoctors don’t take a pack in its expiry month, so each counts to the end of the month before.';
  static const goneTitle = 'Can’t go out any more';
  static const soonTitle = 'Within 30 days';
  static const laterTitle = 'Within 90 days';
  static String byLine(StockBatch b, DateTime today) => [
    'Batch ${b.batch}',
    b.packs == 1 ? '1 pack' : '${b.packs} packs',
    b.gone(today) ? 'past ${BookCopy.date(b.lastDay)}' : 'goes out by ${BookCopy.date(b.lastDay)}',
  ].join(' · ');
  static String days(int d) => d < 0 ? 'Past' : (d == 1 ? '1 day' : '$d days');
  static const sellOrder = 'Sell the first to expire first: they’re at the top.';
  static const returns = 'Return lists';
  static String returnTo(String? d) => d == null ? 'No distributor named' : 'Return to $d';
  static String returnLine(StockBatch b) =>
      '${b.name}, batch ${b.batch}: ${b.packs == 1 ? '1 pack' : '${b.packs} packs'}';
  static String approveReturn(String? d) => d == null ? 'Approve and send' : 'Approve and send to $d';
  static const radarEmpty = 'Nothing near its last day';
  static const radarEmptyLine = 'Batches show here 90 days before the last day they can go out.';
  static const ownerApproves = 'Only the owner approves a list. It’s ready for them here.';

  // reorder
  static const reorderTitle = 'Reorder drafts';
  static const draftsOnly = 'Drafts only';
  static const draftsOnlyLine =
      'Nothing reaches a distributor until you approve a list and send it from your phone, on WhatsApp or as a text.';
  static String orderFrom(String? d) => d ?? 'No distributor named';
  static String suggestedLine(StockMedicine m) => m.suggested == null
      ? 'No guess yet: choose how many.'
      : 'Filled in: 2 weeks of your own sales. Change it any time.';

  static const leaveOut = 'Leave it out';
  static const putBack = 'Put it back';
  static String send(String? d) => d == null ? 'Approve and send' : 'Send to $d';
  static const approveAsk = 'Approve this list?';
  static const approveLine = 'It’s kept as you approved it. Your phone then sends it; ApneDoctors never does.';
  static const approve = 'Approve and send';
  static const notNow = 'Not now';
  static const approved = 'Approved';
  static String approvedLine(DateTime t) => 'Approved ${BookCopy.date(t)}, ${BookCopy.time(t)} · sent from your phone';
  static const lately = 'Approved lately';
  static String listLine(StockList l) => [
    l.kind == 'return' ? 'Return' : 'Reorder',
    l.lines.length == 1 ? '1 line' : '${l.lines.length} lines',
    BookCopy.date(l.approvedAt),
  ].join(' · ');
  static const reorderEmpty = 'Nothing running low';
  static const reorderEmptyLine =
      'A draft appears when a medicine is likely to run out within a week at your own pace, or reaches your own line.';
  static String otherKinds(String kind) => 'Forecasts for a ${kind.toLowerCase()} switch on with its stock, soon.';

  // money
  static const money = 'Money';
  static const thisWeek = 'This week';
  static String paidLine(MoneyWeek w) => w.orders == 0
      ? 'No orders handed over yet this week.'
      : 'Paid to you by patients for ${w.orders == 1 ? '1 order' : '${w.orders} orders'} handed over'
            '${w.delivery == 0 ? '' : ' (${w.pickup} at the counter, ${w.delivery} at the door)'}.';
  static String rolling(MoneyWeek w) => 'This week: ${w.paid} for ${w.orders == 1 ? '1 order' : '${w.orders} orders'}';
  static const earlier = 'Earlier weeks';
  static String from(DateTime d) => 'From ${BookCopy.date(d)}';
  static String orders(int n) => n == 1 ? '1 order' : '$n orders';
  static const payments = 'Payments in the app';
  static const paymentsLine =
      'Switch on soon. Until then patients pay you at the counter or the door, and nothing passes through ApneDoctors.';
  static const willShow = 'Once they do, each payout shows';
  static const payoutLines = [
    'What each patient paid, order by order',
    'ApneDoctors’ fee and the GST on it',
    'TDS under section 194-O',
    'What reaches your bank, and when',
    'Statements to download',
  ];
  static const ownerOnly = 'Only the owner sees money';
  static const ownerOnlyLine = 'What patients paid and, once payments switch on, your payouts.';
  static const fromOrders =
      'From orders handed over through ApneDoctors. Sales at your counter outside the app aren’t in it.';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// A pack's expiry as printed: "Jun 2027".
String _month(DateTime d) => '${_months[d.month - 1]} ${d.year}';

/// The shop this screen reads: the real one in the app, Shree Medical in memory otherwise.
LivePartners _shop(BuildContext context, {TeamRole role = TeamRole.owner, bool empty = false}) {
  final live = LiveWorld.maybeOf(context)?.pro?.partners;
  if (live != null) return live;
  final orders = MemoryOrdersService.sample(role: role);
  if (empty) {
    orders.stock.clear();
    orders.lists.clear();
  }
  return LivePartners.sample(orders: orders);
}

String _shopName(LivePartners ps) =>
    ps.orgs?.where((o) => o.id == ps.org).firstOrNull?.name ?? ps.home?.org.name ?? 'your pharmacy';

/// Reads the shop's stock once it's open and again every 30 s; keeps the last good read.
mixin _StockRead<T extends StatefulWidget> on State<T> {
  late LivePartners ps;
  bool failed = false;
  bool _reading = false;
  Timer? _tick;

  StockView? get view => ps.org == null ? null : ps.stockViews[ps.org];

  void startReading() {
    unawaited(read());
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => unawaited(read()));
  }

  Future<void> read() async {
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
    final r = org == null ? null : await ps.orders.orgStock(org);
    _reading = false;
    if (!mounted) return;
    setState(() {
      if (r?.value case final got?) {
        ps.stockViews[org!] = got;
        failed = false;
      } else {
        failed = true;
        refusal = r?.word;
      }
    });
  }

  String? refusal;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------------------------------------------- Q6

/// Q6: every medicine on the shelf, what's running low first, each with how long it's likely to last at this shop's own
/// pace (a bead a day, two weeks at most); the radar and the drafts; adding a batch.
class PharmacyStock extends StatefulWidget {
  const PharmacyStock({super.key, this.sampleRole = TeamRole.owner, this.sampleEmpty = false});
  final TeamRole sampleRole;
  final bool sampleEmpty;

  @override
  State<PharmacyStock> createState() => _PharmacyStockState();
}

class _PharmacyStockState extends State<PharmacyStock> with _StockRead {
  bool _started = false;
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    ps = _shop(context, role: widget.sampleRole, empty: widget.sampleEmpty);
    startReading();
  }

  void _openMed(StockMedicine m) {
    ps.stockOpen = m.key;
    to(context, 'Q6-med');
  }

  Future<void> _add() async {
    final org = ps.org;
    if (org == null) return;
    final saved = await showPorcelainSheet<bool>(
      context,
      title: StockWords.newBatch,
      builder: (_) => _BatchSheet(org: org, orders: ps.orders),
    );
    if (saved == true) await read();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final v = view;
    final meds = v == null ? const <StockMedicine>[] : medicinesOf(v);
    final low = meds.where((m) => m.low).toList();
    final rest = meds.where((m) => !m.low).toList();
    final radar = v == null ? null : expiryRadar(v);
    final near = radar == null ? const <StockBatch>[] : [...radar.gone, ...radar.soon];
    final drafts = reorderDrafts(meds);
    final keeps = v?.keeps ?? (widget.sampleRole == TeamRole.owner || widget.sampleRole == TeamRole.pharmacist);
    final owner = v?.role == TeamRole.owner;
    final warn = RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep);
    final cards = [
      for (final m in low.take(2))
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: StockWords.runningLow, palette: warn),
            const SizedBox(height: 8),
            Txt.title(m.name),
            Txt.sub(StockWords.lowLine(m), muted: true),
            const SizedBox(height: 16),
            CapsuleButton(
              label: owner ? StockWords.draftReorder : StockWords.openIt,
              expand: true,
              onPressed: () => owner ? to(context, 'PAI4') : _openMed(m),
            ),
          ],
        ),
      if (near.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: StockWords.radar, palette: PorcelainKind.later.palette(c)),
            const SizedBox(height: 8),
            Txt.title(StockWords.nearCard(near.length)),
            Txt.sub(StockWords.nearLine(near.first), muted: true),
            const SizedBox(height: 16),
            CapsuleButton(label: StockWords.seeRadar, expand: true, onPressed: () => to(context, 'EXPIRY')),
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
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: StockWords.stock,
      rolling: v == null || meds.isEmpty
          ? null
          : Text(StockWords.counts(meds.length, low.length), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: v == null && !failed
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : v == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.sub(refusal == 'not_your_part' ? StockWords.notYours : StockWords.neverRead, muted: true),
                if (refusal != 'not_your_part') ...[
                  const SizedBox(height: 12),
                  CapsuleButton(label: StockWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
                ],
              ],
            )
          : cards.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: StockWords.stock, palette: PorcelainKind.report.palette(c)),
                const SizedBox(height: 8),
                Txt.title(meds.isEmpty ? StockWords.empty : PartnerWords.nothing),
                Txt.sub(
                  meds.isEmpty ? (keeps ? StockWords.emptyLine : StockWords.emptyCounter) : StockWords.how,
                  muted: true,
                ),
                if (meds.isEmpty && keeps) ...[
                  const SizedBox(height: 16),
                  CapsuleButton(label: StockWords.add, expand: true, onPressed: _add),
                ],
              ],
            )
          : FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
      sections: [
        if (failed && v != null) const Txt.sub(StockWords.cantRead, muted: true),
        if (low.isNotEmpty)
          Section(
            StockWords.runningLow,
            child: ListCard(children: [for (final m in low) _MedRow(m, () => _openMed(m))]),
          ),
        if (rest.isNotEmpty)
          Section(
            low.isEmpty ? StockWords.everything : StockWords.restTitle,
            child: ListCard(children: [for (final m in rest) _MedRow(m, () => _openMed(m))]),
          ),
        if (meds.isNotEmpty) const Txt.caption(StockWords.how),
        if (v != null)
          ListCard(
            children: [
              ListRow(
                title: StockWords.radar,
                subtitle: StockWords.radarLine(near.length + (radar?.later.length ?? 0)),
                leading: const PartnerCircle(RisoGlyph.today),
                onTap: () => to(context, 'EXPIRY'),
              ),
              ListRow(
                title: StockWords.drafts,
                subtitle: StockWords.draftsLine(drafts.length),
                leading: const PartnerCircle(RisoGlyph.records),
                onTap: () => to(context, 'PAI4'),
              ),
              if (keeps && meds.isNotEmpty)
                ListRow(
                  title: StockWords.add,
                  subtitle: StockWords.addLine,
                  leading: const PartnerCircle(RisoGlyph.plus),
                  onTap: _add,
                ),
            ],
          ),
      ],
      caughtUp: PartnerWords.caughtUp,
      bar: partnerBar(context, ProKind.pharmacy, 2),
    );
  }
}

/// A medicine as a row: its name, what's free, and a bead for each day it's likely to last (two weeks at most).
class _MedRow extends StatelessWidget {
  const _MedRow(this.m, this.onTap);
  final StockMedicine m;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final d = m.daysLeft;
    return Semantics(
      button: true,
      label: [m.name, StockWords.freeLine(m), if (d == null) StockWords.noGuess else StockWords.about(d)].join(', '),
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PartnerCircle(RisoGlyph.capsule),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt.row(m.name),
                    const SizedBox(height: 2),
                    Txt.sub(StockWords.freeLine(m), muted: true),
                    const SizedBox(height: 8),
                    if (d == null)
                      const Txt.caption(StockWords.noGuess)
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Beads(d, low: m.low),
                          Text(
                            StockWords.about(d),
                            style: PorcelainText.label.copyWith(color: m.low ? c.warningDeep : c.muted),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two weeks as beads, one lit for each day it's likely to last.
class _Beads extends StatelessWidget {
  const _Beads(this.days, {required this.low});
  final int days;
  final bool low;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final lit = days.clamp(0, StockRules.cover);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < StockRules.cover; i++)
          Container(
            width: 8,
            height: 8,
            margin: EdgeInsets.only(right: i == StockRules.cover - 1 ? 0 : 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < lit ? (low ? c.warningDeep : c.ink) : null,
              border: i < lit ? null : Border.all(color: c.hairline, width: 1.2),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ Q6-med

/// One medicine: how long it's likely to last and why, its batches first-to-expire first (sell that one first), each
/// with a sale at the counter and the rest; what changed, newest first.
class PharmacyStockMedicine extends StatefulWidget {
  const PharmacyStockMedicine({super.key, this.sampleKey});
  final String? sampleKey;

  @override
  State<PharmacyStockMedicine> createState() => _PharmacyStockMedicineState();
}

class _PharmacyStockMedicineState extends State<PharmacyStockMedicine> with _StockRead {
  bool _started = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    ps = _shop(context);
    if (widget.sampleKey != null && LiveWorld.maybeOf(context)?.pro?.partners == null) ps.stockOpen = widget.sampleKey;
    startReading();
  }

  Future<void> _move(StockBatch b, StockReason r) async {
    final n = await showPorcelainSheet<int>(
      context,
      title: switch (r) {
        StockReason.received => StockWords.received,
        StockReason.returned => StockWords.returned,
        StockReason.damaged => StockWords.damaged,
        _ => StockWords.sold,
      },
      builder: (_) => _MoveSheet(batch: b, reason: r, orders: ps.orders),
    );
    if (n != null) await read();
  }

  Future<void> _more(StockBatch b, bool keeps) async {
    final pick = await showPorcelainSheet<String>(
      context,
      title: StockWords.batchTitle(b),
      builder: (sc) => Stacked([
        for (final (id, label) in [
          ('received', StockWords.received),
          ('returned', StockWords.returned),
          ('damaged', StockWords.damaged),
          ('count', StockWords.countAgain),
          ('remove', StockWords.remove),
        ])
          CapsuleButton(label: label, tone: CapsuleTone.white, expand: true, onPressed: () => Navigator.of(sc).pop(id)),
      ], gap: 10),
    );
    if (!mounted || pick == null) return;
    switch (pick) {
      case 'received':
        await _move(b, StockReason.received);
      case 'returned':
        await _move(b, StockReason.returned);
      case 'damaged':
        await _move(b, StockReason.damaged);
      case 'count':
        final saved = await showPorcelainSheet<bool>(
          context,
          title: StockWords.editBatch,
          builder: (_) => _BatchSheet(org: ps.org!, orders: ps.orders, batch: b),
        );
        if (saved == true) await read();
      case 'remove':
        final yes = await showPorcelainSheet<bool>(
          context,
          title: StockWords.remove,
          builder: (sc) => Stacked([
            Txt.sub(StockWords.removeAsk(b)),
            CapsuleButton(label: StockWords.removeYes, expand: true, onPressed: () => Navigator.of(sc).pop(true)),
            CapsuleButton(
              label: StockWords.keep,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => Navigator.of(sc).pop(false),
            ),
          ], gap: 12),
        );
        if (yes != true) return;
        final r = await ps.orders.stockRemove(b.id);
        if (!mounted) return;
        if (!r.ok) {
          setState(() => _said = StockWords.refusal(r.word));
          return;
        }
        await read();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final v = view;
    final m = v == null ? null : medicinesOf(v).where((x) => x.key == ps.stockOpen).firstOrNull;
    final keeps = v?.keeps ?? false;
    if (m == null) {
      return DetailScaffold(
        title: StockWords.stock,
        onBack: () => back(context),
        hero: v == null && !failed
            ? const Skeleton(child: SkeletonBlock(height: 120))
            : Txt.sub(v == null ? StockWords.neverRead : StockWords.empty, muted: true),
        sections: const [],
      );
    }
    final first = m.firstOut(v!.today);
    final d = m.daysLeft;
    final moves = [
      for (final b in m.batches)
        for (final mv in b.moves) (b, mv),
    ]..sort((a, b) => b.$2.at.compareTo(a.$2.at));
    return DetailScaffold(
      title: m.name,
      onBack: () => back(context),
      hero: Stacked([
        Text(
          d == null ? StockWords.noGuess : StockWords.aboutTitle(d),
          style: PorcelainText.title.copyWith(color: m.low ? c.warningDeep : c.ink),
        ),
        Txt.sub(StockWords.perDay(m), muted: true),
        Txt.sub(StockWords.shelfLine(m), muted: true),
        if (m.low && (m.daysLeft == null || m.free < 0 || m.belowLine)) Txt.sub(StockWords.lowLine(m)),
      ], gap: 6),
      sections: [
        if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!)),
        if (failed) const Txt.sub(StockWords.cantRead, muted: true),
        Section(
          StockWords.batches,
          child: Stacked([
            for (final b in m.batches)
              PorcelainCard(
                child: Stacked([
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Txt.row(StockWords.batchTitle(b)),
                      if (b.gone(v.today))
                        const StatePill(StockWords.gone, tone: Tone.warning)
                      else if (identical(b, first))
                        const StatePill(StockWords.sellFirst, tone: Tone.done),
                      if (b.h1) const StatePill(StockWords.h1, tone: Tone.info),
                    ],
                  ),
                  Txt.sub(StockWords.batchLine(b), muted: true),
                  Wrapped([
                    if (b.packs > 0 && !b.gone(v.today))
                      CapsuleButton(label: StockWords.sold, onPressed: () => _move(b, StockReason.sold)),
                    if (keeps)
                      CapsuleButton(label: StockWords.more, tone: CapsuleTone.white, onPressed: () => _more(b, keeps)),
                  ]),
                ], gap: 10),
              ),
          ], gap: 12),
        ),
        if (moves.isNotEmpty)
          Section(
            StockWords.changes,
            child: ListCard(
              children: [
                for (final (b, mv) in moves.take(20))
                  ListRow(
                    title: '${StockWords.delta(mv.delta)} · ${StockWords.move(mv)}',
                    subtitle: '${StockWords.batchTitle(b)} · ${StockWords.when(mv.at)}',
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Packs in or out of one batch, one reason at a time.
class _MoveSheet extends StatefulWidget {
  const _MoveSheet({required this.batch, required this.reason, required this.orders});
  final StockBatch batch;
  final StockReason reason;
  final OrdersService orders;

  @override
  State<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends State<_MoveSheet> {
  int _n = 1;
  bool _busy = false;
  String? _said;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await widget.orders.stockMove(widget.batch.id, _n, widget.reason);
    if (!mounted) return;
    if (r.ok) {
      unawaited(HapticFeedback.lightImpact());
      Navigator.of(context).pop(_n);
      return;
    }
    setState(() {
      _busy = false;
      _said = StockWords.refusal(r.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.batch;
    final out = widget.reason != StockReason.received;
    return Stacked([
      Txt.sub(StockWords.batchLine(b), muted: true),
      PackCount(
        label: StockWords.packs,
        value: _n,
        onLess: _n > 1 ? () => setState(() => _n--) : null,
        onMore: out && _n >= b.packs ? null : () => setState(() => _n++),
      ),
      if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!)),
      CapsuleButton(label: StockWords.moveSave(widget.reason, _n), expand: true, busy: _busy, onPressed: _save),
    ], gap: 14);
  }
}

/// A batch as printed on its pack: new, or counted again.
class _BatchSheet extends StatefulWidget {
  const _BatchSheet({required this.org, required this.orders, this.batch});
  final String org;
  final OrdersService orders;
  final StockBatch? batch;

  @override
  State<_BatchSheet> createState() => _BatchSheetState();
}

class _BatchSheetState extends State<_BatchSheet> {
  late final _f = {
    'name': TextEditingController(text: widget.batch?.name),
    'batch': TextEditingController(text: widget.batch?.batch),
    'expiry': TextEditingController(
      text: widget.batch == null
          ? null
          : '${widget.batch!.expiry.month.toString().padLeft(2, '0')}/${widget.batch!.expiry.year}',
    ),
    'packs': TextEditingController(text: widget.batch == null ? null : '${widget.batch!.packs}'),
    'mrp': TextEditingController(
      text: widget.batch?.mrpPaise == null
          ? null
          : rupees(widget.batch!.mrpPaise!).replaceAll('₹', '').replaceAll(',', ''),
    ),
    'dist': TextEditingController(text: widget.batch?.distributor),
    'line': TextEditingController(text: widget.batch?.reorderAt == null ? null : '${widget.batch!.reorderAt}'),
  };
  late bool _h1 = widget.batch?.h1 ?? false;
  bool _busy = false;
  String? _said;

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final month = monthFrom(_f['expiry']!.text);
    final packs = int.tryParse(_f['packs']!.text.trim());
    final mrpText = _f['mrp']!.text.trim();
    final mrp = mrpText.isEmpty ? null : paiseFrom(mrpText);
    final lineText = _f['line']!.text.trim();
    final line = lineText.isEmpty ? null : int.tryParse(lineText);
    String? wrong;
    if (_f['name']!.text.trim().length < 2) {
      wrong = 'name_needed';
    } else if (_f['batch']!.text.trim().length < 2) {
      wrong = 'batch_needed';
    } else if (month == null) {
      wrong = 'expiry_needed';
    } else if (packs == null) {
      wrong = 'packs_needed';
    } else if (mrpText.isNotEmpty && (mrp == null || mrp < 1)) {
      wrong = 'mrp_wrong';
    } else if (lineText.isNotEmpty && line == null) {
      wrong = 'reorder_wrong';
    }
    if (wrong != null) {
      setState(() => _said = StockWords.refusal(wrong));
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final parts = month!.split('-');
    final r = await widget.orders.stockSave(widget.org, (
      id: widget.batch?.id,
      name: _f['name']!.text,
      batch: _f['batch']!.text,
      expiry: DateTime(int.parse(parts[0]), int.parse(parts[1])),
      packs: packs!,
      mrpPaise: mrp,
      distributor: _f['dist']!.text,
      reorderAt: line,
      h1: _h1,
    ));
    if (!mounted) return;
    if (r.ok) {
      unawaited(HapticFeedback.lightImpact());
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _said = StockWords.refusal(r.word);
    });
  }

  Widget _field(String key, String label, {TextInputType? type}) => Stacked([
    Txt.label(label, muted: true),
    Semantics(
      label: label,
      child: PzInput(controller: _f[key]!, hint: label, keyboardType: type),
    ),
  ], gap: 6);

  @override
  Widget build(BuildContext context) => Stacked([
    _field('name', StockWords.name),
    _field('batch', StockWords.batch),
    _field('expiry', StockWords.expiry),
    _field('packs', StockWords.packsNow, type: TextInputType.number),
    _field('mrp', StockWords.mrp, type: const TextInputType.numberWithOptions(decimal: true)),
    _field('dist', StockWords.distributor),
    _field('line', StockWords.line, type: TextInputType.number),
    ListCard(
      children: [
        ToggleRow(StockWords.h1, subtitle: StockWords.h1Line, on: _h1, onChanged: (v) => setState(() => _h1 = v)),
      ],
    ),
    if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!)),
    CapsuleButton(label: StockWords.save, expand: true, busy: _busy, onPressed: _save),
  ], gap: 14);
}

// ------------------------------------------------------------------------------------------------------------ EXPIRY

/// EXPIRY: batches with packs by the last day each can go out (past it, within 30 days, within 90), the first to expire
/// on top; a return list per distributor, which only the owner approves and their phone sends.
class PharmacyExpiry extends StatefulWidget {
  const PharmacyExpiry({super.key, this.sampleEmpty = false});
  final bool sampleEmpty;

  @override
  State<PharmacyExpiry> createState() => _PharmacyExpiryState();
}

class _PharmacyExpiryState extends State<PharmacyExpiry> with _StockRead {
  bool _started = false;
  final _left = <String>{};
  final _done = <String?, DateTime>{};
  bool _busy = false;
  String? _said;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    ps = _shop(context, empty: widget.sampleEmpty);
    startReading();
  }

  Future<void> _approve(String? distributor, List<StockBatch> batches) async {
    final lines = [
      for (final b in batches)
        if (!_left.contains(b.id)) StockLine(b.name, b.packs, batch: b.batch),
    ];
    if (lines.isEmpty || _busy) return;
    final yes = await _ask(context, lines);
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    final r = await ps.orders.stockApprove(ps.org!, 'return', distributor, lines);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.value case final x?) {
      setState(() => _done[distributor] = x.approvedAt);
      await LiveWorld.maybeOf(context)?.save(
        ShareText(
          listText(
            kind: 'return',
            shop: _shopName(ps),
            distributor: distributor,
            lines: x.lines,
            by: 'the owner',
            at: x.approvedAt,
          ),
        ),
      );
      await read();
    } else {
      setState(() => _said = StockWords.refusal(r.word));
    }
  }

  Widget _rows(List<StockBatch> list, DateTime today) => ListCard(
    children: [
      for (final b in list)
        ListRow(
          title: b.name,
          subtitle: StockWords.byLine(b, today),
          leading: const PartnerCircle(RisoGlyph.capsule),
          trailing: StatePill(
            StockWords.days(b.daysLeft(today)),
            tone: b.gone(today) ? Tone.warning : (b.daysLeft(today) <= StockRules.soon ? Tone.now : Tone.waiting),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final v = view;
    final r = v == null ? null : expiryRadar(v);
    final all = r == null ? 0 : r.gone.length + r.soon.length + r.later.length;
    final owner = v?.role == TeamRole.owner;
    return DetailScaffold(
      title: StockWords.radar,
      onBack: () => back(context),
      hero: v == null && !failed
          ? const Skeleton(child: SkeletonBlock(height: 90))
          : v == null
          ? Txt.sub(refusal == 'not_your_part' ? StockWords.notYours : StockWords.neverRead, muted: true)
          : Stacked([
              Txt.title(all == 0 ? StockWords.radarEmpty : StockWords.radarLine(all)),
              Txt.sub(all == 0 ? StockWords.radarEmptyLine : StockWords.radarLede, muted: true),
            ], gap: 6),
      sections: [
        if (v != null && r != null && all > 0) ...[
          if (failed) const Txt.sub(StockWords.cantRead, muted: true),
          const Txt.caption(StockWords.lastDayWhy),
          if (r.gone.isNotEmpty) Section(StockWords.goneTitle, child: _rows(r.gone, v.today)),
          if (r.soon.isNotEmpty) Section(StockWords.soonTitle, child: _rows(r.soon, v.today)),
          if (r.later.isNotEmpty) Section(StockWords.laterTitle, child: _rows(r.later, v.today)),
          const Txt.caption(StockWords.sellOrder),
          Section(
            StockWords.returns,
            child: Stacked([
              if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!)),
              for (final d in returnDrafts(v))
                PorcelainCard(
                  child: Stacked([
                    Txt.row(StockWords.returnTo(d.distributor)),
                    if (_done[d.distributor] case final at?)
                      Txt.sub(StockWords.approvedLine(at), muted: true)
                    else ...[
                      ListCard(
                        children: [
                          for (final b in d.batches)
                            ToggleRow(
                              StockWords.returnLine(b),
                              on: !_left.contains(b.id),
                              onChanged: owner
                                  ? (on) => setState(() => on ? _left.remove(b.id) : _left.add(b.id))
                                  : null,
                            ),
                        ],
                      ),
                      if (owner)
                        CapsuleButton(
                          label: StockWords.approveReturn(d.distributor),
                          expand: true,
                          busy: _busy,
                          onPressed: d.batches.every((b) => _left.contains(b.id))
                              ? null
                              : () => _approve(d.distributor, d.batches),
                        )
                      else
                        const Txt.caption(StockWords.ownerApproves),
                    ],
                  ], gap: 12),
                ),
            ], gap: 12),
          ),
        ],
      ],
    );
  }
}

/// The owner's yes for a list, asked once with every line in it.
Future<bool?> _ask(BuildContext context, List<StockLine> lines) => showPorcelainSheet<bool>(
  context,
  title: StockWords.approveAsk,
  builder: (sc) => Stacked([
    for (final l in lines)
      Txt.sub(
        '${l.name}${l.batch == null ? '' : ', batch ${l.batch}'}: ${l.packs == 1 ? '1 pack' : '${l.packs} packs'}',
      ),
    const Txt.caption(StockWords.approveLine),
    CapsuleButton(label: StockWords.approve, expand: true, onPressed: () => Navigator.of(sc).pop(true)),
    CapsuleButton(
      label: StockWords.notNow,
      tone: CapsuleTone.white,
      expand: true,
      onPressed: () => Navigator.of(sc).pop(false),
    ),
  ], gap: 12),
);

// -------------------------------------------------------------------------------------------------------------- PAI4

/// PAI4: what's running low, drafted as one list per distributor with two weeks of this shop's own sales (or nothing
/// filled in when there's no guess). Drafts only: the owner changes any line, approves, and their phone sends it.
class PharmacyReorder extends StatefulWidget {
  const PharmacyReorder({super.key, this.sampleEmpty = false});
  final bool sampleEmpty;

  @override
  State<PharmacyReorder> createState() => _PharmacyReorderState();
}

class _PharmacyReorderState extends State<PharmacyReorder> with _StockRead {
  bool _started = false;
  final _packs = <String, int>{};
  final _left = <String>{};
  final _done = <String?, DateTime>{};
  bool _busy = false;
  String? _said;
  bool _pharmacy = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    ps = _shop(context, empty: widget.sampleEmpty);
    final kind = ps.home?.org.kind ?? ps.orgs?.where((o) => o.id == ps.org).firstOrNull?.kind;
    _pharmacy = kind == null || kind == ProKind.pharmacy;
    if (_pharmacy) startReading();
  }

  int _n(StockMedicine m) => _packs[m.key] ?? m.suggested ?? 0;

  Future<void> _approve(ReorderDraft d) async {
    final lines = [
      for (final m in d.medicines)
        if (!_left.contains(m.key)) StockLine(m.name, _n(m)),
    ];
    if (lines.isEmpty || _busy) return;
    if (lines.any((l) => l.packs < 1)) {
      setState(() => _said = StockWords.refusal('lines_needed'));
      return;
    }
    final yes = await _ask(context, lines);
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final r = await ps.orders.stockApprove(ps.org!, 'reorder', d.distributor, lines);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.value case final x?) {
      setState(() => _done[d.distributor] = x.approvedAt);
      await LiveWorld.maybeOf(context)?.save(
        ShareText(
          listText(
            kind: 'reorder',
            shop: _shopName(ps),
            distributor: d.distributor,
            lines: x.lines,
            by: 'the owner',
            at: x.approvedAt,
          ),
        ),
      );
      await read();
    } else {
      setState(() => _said = StockWords.refusal(r.word));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_pharmacy) {
      final kind = ps.home?.org.kind ?? ProKind.lab;
      return DetailScaffold(
        title: StockWords.reorderTitle,
        onBack: () => back(context),
        hero: Txt.sub(StockWords.otherKinds(kind.label), muted: true),
        sections: const [],
      );
    }
    final v = view;
    final drafts = v == null ? const <ReorderDraft>[] : reorderDrafts(medicinesOf(v));
    final owner = v?.role == TeamRole.owner;
    return DetailScaffold(
      title: StockWords.reorderTitle,
      onBack: () => back(context),
      hero: Stacked([
        const StatePill(StockWords.draftsOnly, tone: Tone.waiting),
        const Txt.sub(StockWords.draftsOnlyLine, muted: true),
      ], gap: 8),
      sections: [
        if (v == null && !failed) const Skeleton(child: SkeletonBlock(height: 160)),
        if (v == null && failed) ...[
          Txt.sub(refusal == 'not_your_part' ? StockWords.notYours : StockWords.neverRead, muted: true),
          if (refusal != 'not_your_part')
            CapsuleButton(label: StockWords.tryAgain, tone: CapsuleTone.white, onPressed: read),
        ],
        if (v != null && failed) const Txt.sub(StockWords.cantRead, muted: true),
        if (_said != null) Semantics(liveRegion: true, child: Txt.sub(_said!)),
        if (v != null && drafts.isEmpty)
          PorcelainCard(
            child: Stacked([
              const Txt.row(StockWords.reorderEmpty),
              const Txt.sub(StockWords.reorderEmptyLine, muted: true),
            ], gap: 6),
          ),
        for (final d in drafts)
          PorcelainCard(
            child: Stacked([
              Txt.title(StockWords.orderFrom(d.distributor)),
              if (_done[d.distributor] case final at?)
                Txt.sub(StockWords.approvedLine(at), muted: true)
              else ...[
                for (final m in d.medicines)
                  Stacked([
                    Txt.row(m.name),
                    Txt.sub(StockWords.lowLine(m), muted: true),
                    if (_left.contains(m.key))
                      CapsuleButton(
                        label: StockWords.putBack,
                        tone: CapsuleTone.white,
                        onPressed: () => setState(() => _left.remove(m.key)),
                      )
                    else ...[
                      Txt.caption(StockWords.suggestedLine(m)),
                      PackCount(
                        label: StockWords.packs,
                        value: _n(m),
                        onLess: owner && _n(m) > 0 ? () => setState(() => _packs[m.key] = _n(m) - 1) : null,
                        onMore: owner ? () => setState(() => _packs[m.key] = _n(m) + 1) : null,
                      ),
                      if (owner)
                        CapsuleButton(
                          label: StockWords.leaveOut,
                          tone: CapsuleTone.white,
                          onPressed: () => setState(() => _left.add(m.key)),
                        ),
                    ],
                  ], gap: 8),
                if (owner)
                  CapsuleButton(
                    label: StockWords.send(d.distributor),
                    expand: true,
                    busy: _busy,
                    onPressed: d.medicines.every((m) => _left.contains(m.key)) ? null : () => _approve(d),
                  )
                else
                  const Txt.caption(StockWords.ownerApproves),
              ],
            ], gap: 14),
          ),
        if (v != null && v.lists.isNotEmpty)
          Section(
            StockWords.lately,
            child: ListCard(
              children: [
                for (final l in v.lists.take(10))
                  ListRow(
                    title: StockWords.orderFrom(l.distributor),
                    subtitle: StockWords.listLine(l),
                    leading: PartnerCircle(l.kind == 'return' ? RisoGlyph.records : RisoGlyph.capsule),
                  ),
              ],
            ),
          ),
        if (v != null) const Txt.caption(StockWords.how),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------- Q7

/// Q7: what patients paid this shop for orders handed over, this week and the 7 before, for the owner. Paying in the app
/// isn't on, so no fee, payout or tax line is shown; it says what each payout will show once it is.
class PharmacyMoney extends StatefulWidget {
  const PharmacyMoney({super.key, this.sampleRole = TeamRole.owner});
  final TeamRole sampleRole;

  @override
  State<PharmacyMoney> createState() => _PharmacyMoneyState();
}

class _PharmacyMoneyState extends State<PharmacyMoney> {
  late LivePartners _ps;
  bool _started = false;
  bool _failed = false;
  String? _refusal;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _ps = _shop(context, role: widget.sampleRole);
    unawaited(_read());
  }

  Future<void> _read() async {
    final ps = _ps;
    if (ps.org == null) {
      final all = await ps.service.orgs();
      if (all.value case final list?) {
        ps.orgs = list;
        ps.org = list.where((o) => o.kind == ProKind.pharmacy).firstOrNull?.id ?? list.firstOrNull?.id;
      }
    }
    final org = ps.org;
    final r = org == null ? null : await ps.orders.orgMoney(org);
    if (!mounted) return;
    setState(() {
      if (r?.value case final got?) {
        ps.money[org!] = got;
        _failed = false;
      } else {
        _failed = true;
        _refusal = r?.word;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final m = _ps.org == null ? null : _ps.money[_ps.org];
    final week = m?.weeks.firstOrNull;
    final owner = _refusal != 'owner_only';
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          KindPill(label: ProKind.pharmacy.label, palette: p.palette),
          Txt.label(dayLine(partnerNow()), muted: true),
        ],
      ),
      greeting: StockWords.money,
      rolling: week == null ? null : Text(StockWords.rolling(week), style: PorcelainText.body.copyWith(color: c.muted)),
      stack: !owner
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: StockWords.money, palette: PorcelainKind.later.palette(c)),
                const SizedBox(height: 8),
                const Txt.title(StockWords.ownerOnly),
                const Txt.sub(StockWords.ownerOnlyLine, muted: true),
              ],
            )
          : m == null && !_failed
          ? const Skeleton(child: SkeletonBlock(height: 150))
          : m == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Txt.sub(StockWords.neverRead, muted: true),
                const SizedBox(height: 12),
                CapsuleButton(label: StockWords.tryAgain, tone: CapsuleTone.white, onPressed: _read),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                KindPill(label: StockWords.thisWeek, palette: PorcelainKind.report.palette(c)),
                const SizedBox(height: 10),
                Text(week?.paid ?? rupees(0), style: PorcelainText.display.copyWith(color: c.ink)),
                const SizedBox(height: 4),
                Txt.sub(StockWords.paidLine(week ?? MoneyWeek(from: m.today)), muted: true),
              ],
            ),
      sections: [
        if (owner && m != null) ...[
          if (_failed) const Txt.sub(StockWords.cantRead, muted: true),
          Section(
            StockWords.earlier,
            child: ListCard(
              children: [
                for (final w in m.weeks.skip(1))
                  ListRow(
                    title: StockWords.from(w.from),
                    subtitle: StockWords.orders(w.orders),
                    trailing: Txt.row(w.paid),
                  ),
              ],
            ),
          ),
          const Txt.caption(StockWords.fromOrders),
        ],
        Section(
          StockWords.payments,
          child: Stacked([
            const SoonCard(title: StockWords.payments, line: StockWords.paymentsLine),
            PorcelainCard(
              child: Stacked([
                const Txt.label(StockWords.willShow, muted: true),
                for (final l in StockWords.payoutLines) Txt.sub('· $l'),
              ], gap: 8),
            ),
          ], gap: 12),
        ),
      ],
      caughtUp: PartnerWords.caughtUp,
      bar: partnerBar(context, ProKind.pharmacy, 3),
    );
  }
}
