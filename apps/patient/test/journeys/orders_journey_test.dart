// Journeys J-124 … J-127: medicines from a pharmacy in the real app, on its real routes, against one memory pharmacy
// that keeps the deployed migrations' rules (PO-01–PO-14). A patient sends her signed prescription from her plan (V13)
// to the one pharmacy she picks (V15), sees each line priced per pack, says no to a swap (M4), and collects with her
// code (PICKUP); the pharmacist checks, prices (never above the MRP), packs with batch and expiry and hands over against
// the code, which fills the H1 register (Q1 → Q3 → Q4 → Q5); the rider sees the address and the amount, never a
// medicine, and hands over at the door; and every screen fits a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle, PorcelainCard;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart' show RxCopy;
import 'package:apnedoctors/features/partners/orders.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners2_pharmacy.dart' show PharmacyWords;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;
import 'package:apnedoctors/screens/patient/p2_medicines_order.dart' show OrderWords;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) => testWidgets(name, (tester) async {
  final every = LiveVisitDay.every;
  LiveVisitDay.every = const Duration(seconds: 2);
  addTearDown(() => LiveVisitDay.every = every);
  await withClock(_tuesday(), () => body(tester));
});

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// The field a screen reader hears as [label], in the card of the medicine [line] when given (pages build lazily, so
/// the field is found by its card, never by its place in the page).
Future<void> _typeIn(WidgetTester tester, String label, String text, {String? line}) async {
  Finder field() {
    final labelled = find.descendant(
      of: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label),
      matching: find.byType(TextField),
    );
    if (line == null) return labelled;
    return find.descendant(
      of: find.ancestor(of: find.text(line).last, matching: find.byType(PorcelainCard)).first,
      matching: labelled,
    );
  }

  bool there() => (line == null || find.text(line).evaluate().isNotEmpty) && field().evaluate().isNotEmpty;
  // down the page first, then back up (the field may be above where the page is)
  for (var i = 0; i < 70 && !there(); i++) {
    await tester.drag(find.byType(Scrollable).first, Offset(0, i < 30 ? -150 : 150));
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.ensureVisible(field().first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(field().first, text);
  await tester.pump();
}

Future<void> _see(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

/// Today, 10:45 am in India: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);

/// The patient, Priya, signed in on her phone, her signed plan from Asha Rao opened (V13).
Future<AppFlow> _toPlan(
  WidgetTester tester,
  MemoryOrdersService orders, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8, reason: 'Fever since Saturday')])
    ..queue = (nowSeeing: 6, ahead: 1);
  final plan = FakePlanService(byVisit: {'visit-1': signedPlan()});
  orders.addPrescription('rx-1', 'Asha Rao', 'Priya Sharma', [paracetamol, cetirizine]);
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    book: book,
    plan: plan,
    orders: orders,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  await _tap(tester, find.text('Your place in line'));
  await play(tester, 1);
  book
    ..serverSets('visit-1', VisitStatus.inRoom)
    ..serverPlan('visit-1', 'signed');
  await play(tester, 4);
  await _tap(tester, find.text(RxCopy.seePlan));
  await play(tester, 1);
  expect(where(f), '/s/V13');
  return f;
}

/// Rakesh, Shree Medical's owner, from "where it stands" into the pharmacy's day (Q1).
Future<AppFlow> _toShop(
  WidgetTester tester,
  MemoryOrdersService orders, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'pharmacy'
      ..savedBasics = jsonEncode({'first': 'Rakesh', 'full': 'Rakesh Patel', 'gender': 'man', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-9',
        kind: ProKind.pharmacy,
        status: ProStatus.approved,
        details: {'store_name': 'Shree Medical'},
      ),
    ),
    partners: MemoryPartnersService.sample(),
    orders: orders,
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/Q1');
  return f;
}

void main() {
  _journey('J-124 a patient sends her prescription to the pharmacy she picks, says no to a swap and collects with '
      'her code', (tester) async {
    final orders = MemoryOrdersService.sample();
    final f = await _toPlan(tester, orders);

    // V13 → V15: only from a signed plan, to one pharmacy she picks by name
    await _tap(tester, find.text('Get them from a pharmacy'));
    await play(tester, 2);
    expect(where(f), '/s/V15');
    expect(find.text('Paracetamol 650 mg · Cetirizine 10 mg'), findsOneWidget);
    expect(find.text(OrderWords.byName), findsOneWidget);
    await _tap(tester, find.text(OrderWords.send('the pharmacy')));
    expect(find.text(OrderWords.pickFirst), findsOneWidget);
    expect(orders.calls, isNot(contains('send_order')), reason: 'nothing is sent before she picks');
    await _tap(tester, find.text('Shree Medical'));
    await _see(tester, find.text(OrderWords.whatGoes('Shree Medical', 'Asha Rao')));
    // a delivery asks where; a half address is refused in words
    await _tap(tester, find.text(OrderWords.delivery));
    await _typeIn(tester, OrderWords.address, 'Home');
    await _typeIn(tester, OrderWords.pincode, '380009');
    await _tap(tester, find.text(OrderWords.send('Shree Medical')));
    await play(tester, 1);
    expect(find.text(OrderWords.refusal('field_invalid:address')), findsOneWidget);
    await _tap(tester, find.text(OrderWords.pickup));
    await _tap(tester, find.text(OrderWords.send('Shree Medical')));
    await play(tester, 2);
    final id = orders.mineIds.single;
    expect(orders.orders[id]!.how, 'pickup');
    expect(find.text(OrderWords.sentLine), findsOneWidget);

    // the pharmacist prices it (per pack, never above the MRP) and asks about another brand of the cetirizine
    await tester.runAsync(() async {
      final lines = orders.orders[id]!.lines;
      await orders.accept(id, [
        (id: lines[0].id, have: true, packs: 2, mrpPaise: 3200, pricePaise: 3000),
        (id: lines[1].id, have: true, packs: 1, mrpPaise: 4500, pricePaise: 4500),
      ], clock.now().add(const Duration(hours: 1)));
      await orders.offerSwap(lines[1].id, (
        salt: 'cetirizine',
        strength: '10 mg',
        form: 'tablet',
        name: 'Okacet 10 tablet',
        swapSalt: 'cetirizine',
        swapStrength: '10 mg',
        swapForm: 'tablet',
        mrpPaise: 2000,
        pricePaise: 1800,
      ));
    });
    await play(tester, 23);
    await _see(tester, find.text('2 packs · ₹30 each · MRP ₹32'));
    await _see(tester, find.text(OrderWords.pay(2 * 3000 + 4500, false)));

    // M4: written beside offered; only she decides; no keeps what the doctor wrote
    await _tap(tester, find.text(OrderWords.seeSwap));
    await play(tester, 2);
    expect(where(f), '/s/M4');
    expect(find.text('Okacet 10 tablet'), findsOneWidget);
    expect(find.text(OrderWords.sameSalt('cetirizine')), findsOneWidget);
    expect(find.text(OrderWords.onlyYou('Asha Rao')), findsOneWidget);
    await _tap(tester, find.text(OrderWords.no));
    await play(tester, 2);
    expect(orders.orders[id]!.lines[1].swap!.state, 'no');
    expect(where(f), '/s/V15');

    // packed: her code, big, for the counter; it works once
    await tester.runAsync(() async {
      final lines = orders.orders[id]!.lines;
      await orders.ready(id, [
        (id: lines[0].id, batch: 'PC650', expiry: '2028-03', h1: false),
        (id: lines[1].id, batch: 'CT10A', expiry: '2027-11', h1: false),
      ]);
    });
    await play(tester, 23);
    await _tap(tester, find.text(OrderWords.showCode));
    await play(tester, 2);
    expect(where(f), '/s/PICKUP');
    final code = orders.orders[id]!.code!;
    expect(find.text(codeShown(code)), findsOneWidget);
    expect(find.text(OrderWords.pickupLine('Shree Medical')), findsOneWidget);

    // the counter types it; her order says so
    await tester.runAsync(() => orders.handOver(id, code));
    await _back(tester);
    await play(tester, 23);
    await _see(tester, find.textContaining('Handed over at'));
    expect(tester.takeException(), isNull);
  });

  _journey('J-125 the pharmacist checks a prescription, prices it, packs it and hands it over against the code', (
    tester,
  ) async {
    final orders = MemoryOrdersService.sample();
    final f = await _toShop(tester, orders);

    // Q1: the new prescription first, from what's real
    expect(find.text(PharmacyWords.newCard('Ravi')), findsOneWidget);
    await _tap(tester, find.text(PharmacyWords.check));
    await play(tester, 2);
    expect(where(f), '/s/Q4');
    await _see(
      tester,
      find.text(
        PharmacyWords.signedBy('Asha Rao', orders.orders['ord-ravi']!.sentAt.subtract(const Duration(minutes: 30))),
      ),
    );
    expect(find.text(PharmacyWords.asWritten), findsOneWidget);

    // a price above the MRP is refused on the phone, in words, before anything is sent
    await _typeIn(tester, PharmacyWords.mrp, '21', line: 'ORS sachet');
    await _typeIn(tester, PharmacyWords.price, '22', line: 'ORS sachet');
    await _typeIn(tester, PharmacyWords.mrp, '119', line: 'Azithral 500 tablet');
    await _typeIn(tester, PharmacyWords.price, '110', line: 'Azithral 500 tablet');
    await _tap(tester, find.text(PharmacyWords.readyIn60));
    await _tap(tester, find.text(PharmacyWords.sendPrices('Ravi')));
    await _see(tester, find.text(PharmacyWords.refusal('above_mrp')));
    expect(orders.orders['ord-ravi']!.status, OrderStatus.sent);
    await _typeIn(tester, PharmacyWords.price, '20', line: 'ORS sachet');
    await _tap(tester, find.text(PharmacyWords.sendPrices('Ravi')));
    await play(tester, 2);
    expect(orders.orders['ord-ravi']!.status, OrderStatus.accepted);
    expect(orders.orders['ord-ravi']!.lines.map((l) => (l.packs, l.mrpPaise, l.pricePaise)), [
      (1, 2100, 2000),
      (1, 11900, 11000),
    ]);

    // Q5: batch and expiry as printed; an expired pack is refused; H1 marked
    await _tap(tester, find.text(PharmacyWords.pack));
    await play(tester, 2);
    expect(where(f), '/s/Q5');
    await _typeIn(tester, PharmacyWords.batch, 'OR771', line: 'ORS sachet');
    await _typeIn(tester, PharmacyWords.expiry, '01/20', line: 'ORS sachet');
    await _typeIn(tester, PharmacyWords.batch, 'B23K9', line: 'Azithral 500 tablet');
    await _typeIn(tester, PharmacyWords.expiry, 'Jun 2028', line: 'Azithral 500 tablet');
    await _tap(tester, find.text(PharmacyWords.packed));
    await _see(tester, find.text(PharmacyWords.refusal('expired')));
    await _typeIn(tester, PharmacyWords.expiry, '01/28', line: 'ORS sachet');
    await _tap(tester, find.text(PharmacyWords.h1).last);
    await _tap(tester, find.text(PharmacyWords.packed));
    await play(tester, 2);
    expect(orders.orders['ord-ravi']!.status, OrderStatus.ready);

    // the code: a wrong one says how many tries are left; the right one hands it over and fills the register
    final code = orders.orders['ord-ravi']!.code!;
    await _typeIn(tester, PharmacyWords.codeTitle, 'AAAAAA');
    await _tap(tester, find.text(PharmacyWords.handIt));
    await play(tester, 1);
    expect(find.text(PharmacyWords.wrong(4)), findsOneWidget);
    await _typeIn(tester, PharmacyWords.codeTitle, code.toLowerCase());
    await _tap(tester, find.text(PharmacyWords.handIt));
    await play(tester, 2);
    await _see(tester, find.text(PharmacyWords.handedTitle('Ravi')));
    expect(orders.register.first.drug, 'Azithral 500 tablet');
    expect(orders.register.first.patient, 'Ravi Patel');
    expect(tester.takeException(), isNull);
  });

  _journey('J-126 the rider sees the address and what to collect, never a medicine, and hands over at the door', (
    tester,
  ) async {
    final orders = MemoryOrdersService.sample(role: TeamRole.delivery, me: 'u-suresh');
    final f = await _toShop(tester, orders);
    await _tap(tester, find.text('Orders').last);
    await play(tester, 2);
    expect(where(f), '/s/Q3');
    expect(find.text('Kiran'), findsWidgets);
    expect(find.text('Ravi'), findsNothing, reason: 'only the orders out with them');
    expect(find.textContaining('ORS'), findsNothing);
    await _tap(tester, find.text('Kiran').last);
    await play(tester, 2);
    expect(where(f), '/s/Q5');
    expect(find.text(PharmacyWords.collect(3 * 2000)), findsOneWidget);
    expect(find.text(PharmacyWords.riderMeds), findsOneWidget);
    expect(find.textContaining('ORS'), findsNothing);
    await _typeIn(tester, PharmacyWords.codeTitle, 'p3r w8d');
    await _tap(tester, find.text(PharmacyWords.handIt));
    await play(tester, 2);
    await _see(tester, find.text(PharmacyWords.handedTitle('Kiran')));
    expect(orders.orders['ord-kiran']!.status, OrderStatus.handedOver);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    _journey('J-127 the orders on both sides at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'nothing overflows', (tester) async {
      final shop = MemoryOrdersService.sample();
      final f = await _toShop(tester, shop, size: size, t: scale);
      for (final id in ['Q3', 'Q4', 'Q5', 'Q5-register']) {
        f.router.push('/s/$id');
        await play(tester, 2);
        expect(tester.takeException(), isNull, reason: id);
        f.router.pop();
        await play(tester, 1);
      }
    });
  }
}
