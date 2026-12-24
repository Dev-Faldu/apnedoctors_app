// Journeys J-156 … J-160: equipment rentals in the real app, on their real routes, against one memory shop that keeps
// the deployed migration's rules (`20261224220000_equipment`, EQ-01–EQ-10). A patient asks the one shop they pick for a
// wheelchair from Care (CARE → EQUIP → EQUIP-mine), what goes said first; the shop's counter gives Rakesh a cleaned
// concentrator, hands it over with the deposit and takes Hemant's back with its condition (PTODAY → E1-req → E1-one);
// an item waiting to be cleaned goes out only once its cleaning is recorded (E1); the patient cancels before it reaches
// them and the held item is free again; and the shop's screens fit a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart' show AccountLoaded;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/partners/equipment.dart';
import 'package:apnedoctors/features/partners/equipment_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners10_equipment.dart' show EquipWords;
import 'package:apnedoctors/screens/patient/p3_equipment_live.dart' show EquipCopy;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

final _page = find
    .byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical)
    .first;

Future<void> _reach(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 70 && f.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(_page, Offset(0, i < 30 ? -200 : 200));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tap(WidgetTester tester, Finder f, {bool last = false, int ms = 700}) async {
  await _reach(tester, f);
  final one = last ? f.last : f.first;
  await tester.ensureVisible(one);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(one);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _see(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) await _reach(tester, f);
  expect(f, findsWidgets);
}

/// Types [text] into the field just under [label].
Future<void> _type(WidgetTester tester, String label, String text) async {
  await _reach(tester, find.text(label));
  await tester.drag(_page, const Offset(0, -120));
  await tester.pump(const Duration(milliseconds: 200));
  final fields = find.byType(EditableText);
  final labelY = tester.getTopLeft(find.text(label).first).dy;
  var i = 0;
  for (; i < fields.evaluate().length; i++) {
    if (tester.getTopLeft(fields.at(i)).dy > labelY) break;
  }
  await tester.enterText(fields.at(i), text);
  await tester.pump();
}

/// Priya's phone, set up, on Today.
Future<AppFlow> _patient(WidgetTester tester, MemoryEquipmentService shop) => pumpFlow(
  tester,
  restore: true,
  signedIn: true,
  store: MemoryLaunchStore()
    ..openedBefore = true
    ..onboardingStep = 'done'
    ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
  porcelainHome: true,
  equipment: shop,
  account: FakeAccountService(
    answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
  ),
);

/// Sahara Medical Rentals' own phone, from "where it stands" into its day (PTODAY), as its counter.
Future<AppFlow> _toShop(
  WidgetTester tester,
  MemoryEquipmentService shop, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final partners = MemoryPartnersService()
    ..approve(ProKind.equipment, MemoryEquipmentService.name, city: 'Ahmedabad', id: MemoryEquipmentService.org);
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'equipment'
      ..savedBasics = jsonEncode({'first': 'Meena', 'full': 'Meena Desai', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-10',
        kind: ProKind.equipment,
        status: ProStatus.approved,
        details: {'store_name': MemoryEquipmentService.name},
      ),
    ),
    partners: partners,
    equipment: shop,
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/PTODAY');
  expect(find.text(MemoryEquipmentService.name), findsWidgets);
  return f;
}

void main() {
  _journey('J-156 Priya asks one shop for a wheelchair from Care, what goes said first', (tester) async {
    final shop = MemoryEquipmentService.sample();
    final f = await _patient(tester, shop);
    await play(tester, 2);
    f.router.push('/s/CARE');
    await play(tester, 2);
    await _tap(tester, find.text('Equipment at home'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/EQUIP');
    await _see(tester, find.text(EquipCopy.byName));
    // Next before a shop is picked asks for one
    await _tap(tester, find.text(EquipCopy.next), last: true);
    await _see(tester, find.text(EquipCopy.pickFirst));
    await _tap(tester, find.text(MemoryEquipmentService.name));
    await _tap(tester, find.text(EquipCopy.next), last: true);
    await play(tester, 1);
    await _tap(tester, find.textContaining('Wheelchair ·'));
    await _tap(tester, find.text('14 days'));
    await _type(tester, EquipCopy.address, '14 Sunrise Park, Bodakdev, Ahmedabad');
    await _type(tester, EquipCopy.pincode, '380054');
    await _see(tester, find.text(EquipCopy.whatGoes(MemoryEquipmentService.name)));
    await _tap(tester, find.text(EquipCopy.ask(MemoryEquipmentService.name)), last: true);
    await play(tester, 2);
    expect(where(f), '/s/EQUIP-mine');
    final r = shop.rentals.values.where((x) => x.mine).single;
    expect((r.kind, r.days, r.pincode), (EqKind.wheelchair, 14, '380054'));
    await _see(tester, find.text(EquipCopy.asked));
    expect(shop.calls.where((c) => c == 'equipment_ask').length, 1);
  });

  _journey('J-157 the counter gives Rakesh a cleaned concentrator and hands it over with the deposit', (tester) async {
    final shop = MemoryEquipmentService.sample();
    final f = await _toShop(tester, shop);
    // Today leads with the rental waiting for a person
    await _see(tester, find.text('Rakesh Patel'));
    await _tap(tester, find.text(EquipWords.open));
    await play(tester, 2);
    expect(where(f), '/s/E1-one');
    await _see(tester, find.text('For my mother after her discharge tomorrow. Third floor, no lift.'));
    await _tap(tester, find.text(EquipWords.give), last: true);
    await play(tester, 1);
    await _see(tester, find.text(EquipWords.giveLine));
    expect(find.textContaining('OC-5L-0022'), findsNothing, reason: 'that one is out');
    await _tap(tester, find.text('5 L oxygen concentrator · OC-5L-0021'), last: true);
    await play(tester, 2);
    expect(shop.items['it-1']!.status, ItemStatus.held);
    await _tap(tester, find.text(EquipWords.handOver), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(EquipWords.handOverYes), last: true);
    await play(tester, 2);
    expect(shop.rentals['rent-1']!.status, RentStatus.out);
    expect(shop.rentals['rent-1']!.depositTaken, 10000, reason: 'the item’s deposit, as filled in');
    expect(shop.items['it-1']!.status, ItemStatus.out);
  });

  _journey('J-158 Hemant’s concentrator comes back with its condition; it goes out again only once cleaned', (
    tester,
  ) async {
    // nothing asked today, so the rentals lead with Hemant's, out with him
    final shop = MemoryEquipmentService.sample()..rentals.remove('rent-1');
    final f = await _toShop(tester, shop);
    await _tap(tester, find.text(EquipWords.pill), last: true);
    await play(tester, 2);
    expect(where(f), '/s/E1-req');
    await _see(tester, find.text('Hemant Shah'));
    await _tap(tester, find.text(EquipWords.open), last: true);
    await play(tester, 2);
    expect(where(f), '/s/E1-one');
    await _tap(tester, find.text(EquipWords.backAsk), last: true);
    await play(tester, 1);
    await _type(tester, EquipWords.condition, 'Working, filter dusty');
    await _tap(tester, find.text(EquipWords.backYes), last: true);
    await play(tester, 2);
    expect(shop.rentals['rent-2']!.status, RentStatus.returned);
    expect(shop.rentals['rent-2']!.condition, 'Working, filter dusty');
    expect(shop.items['it-2']!.status, ItemStatus.cleaning);
    // E1: record its cleaning, and it's free
    f.router.push('/s/E1');
    await play(tester, 2);
    await _tap(tester, find.text('5 L oxygen concentrator · OC-5L-0022'), last: true);
    await play(tester, 1);
    await _type(tester, EquipWords.cleanLine, 'Filter changed, wiped with 70% alcohol');
    await _tap(tester, find.text(EquipWords.cleanYes), last: true);
    await play(tester, 2);
    expect(shop.items['it-2']!.status, ItemStatus.free);
    expect(shop.items['it-2']!.cleanings.last.how, 'Filter changed, wiped with 70% alcohol');
  });

  _journey('J-159 Priya cancels before it reaches her; the held wheelchair is free again', (tester) async {
    final shop = MemoryEquipmentService.sample()..patientRental(RentStatus.confirmed);
    final f = await _patient(tester, shop);
    await play(tester, 2);
    f.router.push('/s/CARE');
    await play(tester, 2);
    await _tap(tester, find.text('Equipment at home'), last: true);
    await play(tester, 2);
    await _tap(tester, find.text('Folding wheelchair'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/EQUIP-mine');
    await _see(tester, find.text(EquipCopy.held('Folding wheelchair')));
    await _see(tester, find.textContaining('Washed, seat and arms disinfected'));
    await _tap(tester, find.text(EquipCopy.cancel), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(EquipCopy.cancelYes), last: true);
    await play(tester, 2);
    expect(shop.rentals['mine-1']!.status, RentStatus.cancelled);
    expect(shop.items['it-3']!.status, ItemStatus.free);
    await _see(tester, find.text(EquipCopy.cancelled));
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-160 the shop at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: rentals, one '
        'rental and the items', (tester) async {
      final shop = MemoryEquipmentService.sample();
      final f = await _toShop(tester, shop, size: size, t: scale);
      await _tap(tester, find.text(EquipWords.pill), last: true);
      await play(tester, 2);
      expect(where(f), '/s/E1-req');
      await _tap(tester, find.text(EquipWords.open), last: true);
      await play(tester, 2);
      await _see(tester, find.text(EquipWords.give));
      expect(tester.takeException(), isNull);
      f.router.push('/s/E1');
      await play(tester, 2);
      await _see(tester, find.text(EquipWords.items));
      await _see(tester, find.text(EquipWords.toClean));
      expect(tester.takeException(), isNull);
    });
  }
}
