// Journeys J-128 … J-131: the pharmacy's shelf and money in the real app, on its real routes, against one memory shop
// that keeps the deployed migration's rules (PS-01–PS-09). The owner sees what's running low at the shop's own pace and
// approves a reorder their phone sends (Q1 → Q6 → PAI4); records a sale and a delivery received, and approves a return
// of what's near its last day (Q6-med, EXPIRY); an order handed over comes off the shelf by itself (Q5 → Q6-med); money
// is what patients paid, by week, with nothing made up about payouts (Q7); and every screen fits a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/partners/orders.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/partners/stock.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners2_pharmacy.dart' show PharmacyWords;
import 'package:apnedoctors/screens/partners/partners3_stock.dart' show StockWords;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;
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

/// The page's own scroll (the floating stack is a sideways pager of its own).
final _page = find
    .byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical)
    .first;

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: _page, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _see(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: _page, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: _page, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// The bar's tab named [label] (the page may carry the same word as its title).
Future<void> _tab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await play(tester, 2);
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
  _journey(
    'J-128 the owner sees what\'s running low at the shop\'s own pace and approves a reorder their phone sends',
    (tester) async {
      final shop = MemoryOrdersService.sample();
      final f = await _toShop(tester, shop);

      // Q6: running low first, from this shop's own sales, said as a guess
      await _tab(tester, StockWords.stock);
      expect(where(f), '/s/Q6');
      expect(find.text(StockWords.runningLow), findsWidgets);
      expect(find.text('Likely to run out in about 4 days.'), findsOneWidget);

      // PAI4: two weeks of its own sales filled in, changed by the owner, nothing sent before the yes
      await _tap(tester, find.text(StockWords.draftReorder));
      await play(tester, 2);
      expect(where(f), '/s/PAI4');
      expect(find.text(StockWords.draftsOnly), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('More ${StockWords.packs}'));
      await _tap(tester, find.bySemanticsLabel('More ${StockWords.packs}'));
      expect(find.text('12'), findsOneWidget);
      await _tap(tester, find.text(StockWords.send('Shah Pharma')));
      await play(tester, 1);
      expect(find.text(StockWords.approveAsk), findsOneWidget);
      expect(shop.lists.length, 1, reason: 'nothing kept before the yes');
      expect(f.sharedText, isEmpty);
      await _tap(tester, find.text(StockWords.approve).last);
      await play(tester, 2);
      expect(shop.lists.last.lines, const [StockLine('Azithral 500 tablet', 12)]);
      expect(
        f.sharedText.single,
        startsWith('Order from Shree Medical, for Shah Pharma\n1. Azithral 500 tablet: 12 packs\n'),
      );
      await _see(tester, find.textContaining('sent from your phone'));
      expect(tester.takeException(), isNull);
    },
  );

  _journey('J-129 the owner records a sale and a delivery, and approves a return of what\'s near its last day', (
    tester,
  ) async {
    final shop = MemoryOrdersService.sample();
    final f = await _toShop(tester, shop);
    await _tab(tester, StockWords.stock);

    // Q6-med: a sale at the counter, then a delivery received
    await _tap(tester, _row('ORS sachet'));
    await play(tester, 2);
    expect(where(f), '/s/Q6-med');
    await _tap(tester, find.text(StockWords.sold).first);
    await play(tester, 1);
    await _tap(tester, find.bySemanticsLabel('More ${StockWords.packs}'));
    await _tap(tester, find.text(StockWords.moveSave(StockReason.sold, 2)));
    await play(tester, 2);
    expect(shop.stock['st-ors']!.packs, 38);
    await _tap(tester, find.text(StockWords.more).first);
    await play(tester, 1);
    await _tap(tester, find.text(StockWords.received).last);
    await play(tester, 1);
    for (var i = 0; i < 4; i++) {
      await _tap(tester, find.bySemanticsLabel('More ${StockWords.packs}'), 200);
    }
    await _tap(tester, find.text(StockWords.moveSave(StockReason.received, 5)));
    await play(tester, 2);
    expect(shop.stock['st-ors']!.packs, 43);
    await _see(
      tester,
      find.text('+5 · ${StockWords.move(StockMove(delta: 5, reason: StockReason.received, at: DateTime(2026)))}'),
    );
    await _back(tester);

    // EXPIRY: the gone batch, the one within 30 days and the one within 90; the return leaves Dolo out
    await _tap(tester, find.text(StockWords.radar).last);
    await play(tester, 2);
    expect(where(f), '/s/EXPIRY');
    await _see(tester, find.text(StockWords.goneTitle));
    await _see(tester, find.text(StockWords.soonTitle));
    await _see(tester, find.text(StockWords.laterTitle));
    await _tap(tester, find.textContaining('Dolo 650 tablet, batch D650A'));
    await _tap(tester, find.text(StockWords.approveReturn('Medplus Distributors')));
    await play(tester, 1);
    await _tap(tester, find.text(StockWords.approve).last);
    await play(tester, 2);
    expect(shop.lists.last.kind, 'return');
    expect(
      [for (final l in shop.lists.last.lines) (l.name, l.batch, l.packs)],
      [('Calpol 650 tablet', 'CP12', 3), ('Cetirizine 10 mg tablet', 'CZ10', 8)],
    );
    expect(f.sharedText.single, contains('Return from Shree Medical, for Medplus Distributors'));
    expect(tester.takeException(), isNull);
  });

  _journey('J-130 an order handed over at the counter comes off the shelf by itself, and the packing names the batch '
      'to hand out first', (tester) async {
    final shop = MemoryOrdersService.sample();
    final f = await _toShop(tester, shop);

    // Q5 for Anil's ready order: the code, then the shelf
    await _tab(tester, PharmacyWords.orders);
    await _tap(tester, find.text('Anil').last);
    await play(tester, 2);
    expect(where(f), '/s/Q5');
    await _typeCode(tester, 'k7q4mp');
    await _tap(tester, find.text(PharmacyWords.handIt));
    await play(tester, 2);
    await _see(tester, find.text(PharmacyWords.handedTitle('Anil')));
    expect(shop.stock['st-azi']!.packs, 4);

    f.router.pop();
    await play(tester, 1);
    await _tab(tester, StockWords.stock);
    await _tap(tester, _row('Azithral 500 tablet'));
    await play(tester, 2);
    expect(where(f), '/s/Q6-med');
    await _see(tester, find.text('−2 · Handed over in an order'));
    expect(find.text(StockWords.aboutTitle(3)), findsOneWidget);
    await _back(tester);

    // Q5 for Meera's order once she has answered: Dolo's first-to-expire batch, filled in only with a tap
    shop.orders['ord-meera']!.lines[0] = shop.orders['ord-meera']!.lines[0].copy(
      swap: const OrderSwap(
        name: 'Calpol 650 tablet',
        salt: 'paracetamol',
        strength: '650 mg',
        form: 'tablet',
        mrpPaise: 3000,
        pricePaise: 2800,
        state: 'no',
      ),
    );
    await _tab(tester, PharmacyWords.orders);
    await _tap(tester, find.text('Meera').last);
    await play(tester, 2);
    expect(where(f), '/s/Q5');
    final hint = find.textContaining('First to expire on your shelf: batch D650A');
    await _see(tester, hint);
    await _tap(tester, find.text(PharmacyWords.useIt).first);
    final fields = tester.widgetList<TextField>(find.byType(TextField)).map((t) => t.controller?.text).toList();
    expect(fields, contains('D650A'));
    expect(tester.takeException(), isNull);
  });

  _journey('J-131 money is what patients paid, by week, and nothing is said about payouts that don\'t exist yet', (
    tester,
  ) async {
    final shop = MemoryOrdersService.sample();
    final f = await _toShop(tester, shop);
    await _tab(tester, StockWords.money);
    expect(where(f), '/s/Q7');
    expect(find.text('₹40'), findsOneWidget);
    expect(find.text('Paid to you by patients for 1 order handed over.'), findsOneWidget);
    await _see(tester, find.text(StockWords.paymentsLine));
    expect(find.textContaining('%'), findsNothing, reason: 'no fee or tax rate is made up');
    expect(tester.takeException(), isNull);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    _journey('J-131 the shelf and money at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'nothing overflows', (tester) async {
      final shop = MemoryOrdersService.sample();
      final f = await _toShop(tester, shop, size: size, t: scale);
      for (final id in ['Q6', 'EXPIRY', 'PAI4', 'Q7']) {
        f.router.push('/s/$id');
        await play(tester, 2);
        expect(tester.takeException(), isNull, reason: id);
        if (id == 'Q6') {
          // one medicine, opened from its row
          await _tap(tester, _row('Azithral 500 tablet'));
          await play(tester, 2);
          expect(where(f), '/s/Q6-med');
          expect(tester.takeException(), isNull, reason: 'Q6-med');
          f.router.pop();
          await play(tester, 1);
        }
        f.router.pop();
        await play(tester, 1);
      }
    });
  }
}

/// A medicine's row on Q6 (heard as its name, then what's free).
Finder _row(String name) =>
    find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('$name, '));

/// The code box on Q5 (heard as its title).
Future<void> _typeCode(WidgetTester tester, String code) async {
  final field = find.descendant(
    of: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == PharmacyWords.codeTitle),
    matching: find.byType(TextField),
  );
  await tester.scrollUntilVisible(field, 200, scrollable: _page, maxScrolls: 40);
  await tester.enterText(field.first, code);
  await tester.pump();
}
