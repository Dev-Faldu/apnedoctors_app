// Journeys J-152 … J-155: blood banks in the real app, on their real routes, against one memory centre that keeps the
// deployed migration's rules (`20261224210000_blood_bank`, BB-01–BB-10). A verified doctor asks a blood centre to
// cross-match for a patient she has seen today, refused until she says their written consent is taken (P5 → XM1 → XM-new
// → XM-one); the centre's technician takes an urgent request from the sample in to issued, picking the bag themselves
// (PTODAY → BB1-req → BB1-one); a bag goes on the shelf as printed, an expired one refused (BB1); and the centre's screens
// fit a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show DayVisit, VisitStatus;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/partners/bloodbank.dart';
import 'package:apnedoctors/features/partners/bloodbank_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners9_bloodbank.dart' show BloodWords;
import 'package:apnedoctors/screens/pro/pro11_blood.dart' show XmWords;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';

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

/// Dr Asha Rao's phone, approved, with Meera seen today.
Future<AppFlow> _doctor(WidgetTester tester, MemoryBloodBankService blood) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor'
      ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
    doctor: FakeDoctorService(),
    book: FakeBookService(
      now: bookNow,
      day: [
        DayVisit(
          id: 'v-meera',
          token: 3,
          startsAt: bookNow.subtract(const Duration(hours: 1)),
          endsAt: bookNow.subtract(const Duration(minutes: 45)),
          visitorName: 'Meera Shah',
          visitorAge: 29,
          status: VisitStatus.done,
        ),
      ],
    ),
    bloodbank: blood,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  return f;
}

/// Red Cross Blood Centre's own phone, from "where it stands" into its day (PTODAY), as its technician.
Future<AppFlow> _toCentre(
  WidgetTester tester,
  MemoryBloodBankService blood, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final partners = MemoryPartnersService()
    ..approve(ProKind.bloodbank, MemoryBloodBankService.name, city: 'Ahmedabad', id: MemoryBloodBankService.org);
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'bloodbank'
      ..savedBasics = jsonEncode({'first': 'Neha', 'full': 'Neha Joshi', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-9',
        kind: ProKind.bloodbank,
        status: ProStatus.approved,
        details: {'centre_name': MemoryBloodBankService.name},
      ),
    ),
    partners: partners,
    bloodbank: blood,
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/PTODAY');
  expect(find.text(MemoryBloodBankService.name), findsWidgets);
  return f;
}

void main() {
  _journey('J-152 the doctor asks a centre to cross-match for Meera, only once their consent is taken', (tester) async {
    final blood = MemoryBloodBankService.sample();
    final f = await _doctor(tester, blood);
    await _tap(tester, find.text(XmWords.row));
    await play(tester, 2);
    expect(where(f), '/s/XM1');
    await _tap(tester, find.text(XmWords.ask), last: true);
    await play(tester, 2);
    expect(where(f), '/s/XM-new');
    await _tap(tester, find.text('Meera Shah, 29'));
    await _tap(tester, find.text('B+'));
    await _tap(tester, find.text(MemoryBloodBankService.name));
    await _tap(tester, find.text('2'));
    await _tap(tester, find.text(XmWords.send), last: true);
    await play(tester, 1);
    await _see(tester, find.text(XmWords.pickConsent));
    expect(blood.calls, isNot(contains('blood_request_send')));
    await _tap(tester, find.text(XmWords.consent));
    await _tap(tester, find.text(XmWords.send), last: true);
    await play(tester, 2);
    await _see(tester, find.text('Sent to ${MemoryBloodBankService.name}'));
    final q = blood.requests.values.where((x) => x.forName == 'Meera Shah').single;
    expect((q.age, q.group, q.units, q.component), (29, BloodGroup.bPos, 2, BloodComponent.packedRedCells));
    // a second tap can't send it twice
    await _tap(tester, find.text(XmWords.follow), last: true);
    await play(tester, 2);
    expect(where(f), '/s/XM-one');
    await _see(tester, find.text('Meera Shah, 29'));
    expect(blood.calls.where((c) => c == 'blood_request_send').length, 1);
  });

  _journey('J-153 the technician takes an urgent request from the sample in to issued, picking the bag', (
    tester,
  ) async {
    final blood = MemoryBloodBankService.sample();
    final f = await _toCentre(tester, blood);
    // Today leads with the urgent request
    await _see(tester, find.text('Ravi Kumar, 41'));
    await _tap(tester, find.text(BloodWords.pill), last: true);
    await play(tester, 2);
    expect(where(f), '/s/BB1-req');
    await _tap(tester, find.text('Open'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/BB1-one');
    await _see(tester, find.text('Platelets 18,000 on today’s count.'));
    await _tap(tester, find.text(BloodWords.sampleIn), last: true);
    await play(tester, 2);
    expect(blood.requests['xr-2']!.status, XmStatus.sampleReceived);
    await _tap(tester, find.text(BloodWords.matched), last: true);
    await play(tester, 2);
    expect(blood.requests['xr-2']!.matchedBy, 'Neha Joshi');
    await _tap(tester, find.text(BloodWords.reserve), last: true);
    await play(tester, 1);
    await _see(tester, find.text(BloodWords.neverDecide));
    expect(find.text('RC-24-00133 · A+'), findsNothing, reason: 'plasma isn’t what was asked');
    await _tap(tester, find.text('RC-24-00131 · O+'), last: true);
    await _tap(tester, find.text(BloodWords.reserveN(1)), last: true);
    await play(tester, 2);
    expect(blood.requests['xr-2']!.status, XmStatus.reserved);
    await _tap(tester, find.text(BloodWords.issue), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(BloodWords.issueYes), last: true);
    await play(tester, 2);
    expect(blood.requests['xr-2']!.status, XmStatus.issued);
    expect(blood.bags.values.firstWhere((b) => b.bagNo == 'RC-24-00131').status, BagStatus.issued);
  });

  _journey('J-154 a bag goes on the shelf as printed; one already run out is refused', (tester) async {
    final blood = MemoryBloodBankService.sample();
    final f = await _toCentre(tester, blood);
    await _tap(tester, find.text(BloodWords.stockPill), last: true);
    await play(tester, 2);
    expect(where(f), '/s/BB1');
    await _tap(tester, find.text(BloodWords.addBag), last: true);
    await play(tester, 1);
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'rc-24-00500');
    await tester.enterText(fields.at(1), '350');
    await tester.enterText(fields.at(2), '28/11/2026');
    await tester.enterText(fields.at(3), '30/11/2026');
    await tester.pump();
    await _tap(tester, find.text('A−'), last: true);
    await _tap(tester, find.text(BloodWords.save), last: true);
    await play(tester, 1);
    await _see(tester, find.text(BloodWords.refusal('expired')));
    expect(blood.bags.values.any((b) => b.bagNo == 'RC-24-00500'), isFalse);
    await tester.enterText(find.byType(EditableText).at(3), '15 Jan 2027');
    await tester.pump();
    await _tap(tester, find.text(BloodWords.save), last: true);
    await play(tester, 2);
    final b = blood.bags.values.firstWhere((b) => b.bagNo == 'RC-24-00500');
    expect((b.group, b.volumeMl, b.expiresOn), (BloodGroup.aNeg, 350, DateTime.utc(2027, 1, 15)));
    await _see(tester, find.text('RC-24-00500 · A−'));
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-155 the centre at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: requests, one '
        'request and the shelf', (tester) async {
      final blood = MemoryBloodBankService.sample();
      final f = await _toCentre(tester, blood, size: size, t: scale);
      await _tap(tester, find.text(BloodWords.pill), last: true);
      await play(tester, 2);
      expect(where(f), '/s/BB1-req');
      await _tap(tester, find.text('Open'), last: true);
      await play(tester, 2);
      await _see(tester, find.text(BloodWords.sampleIn));
      expect(tester.takeException(), isNull);
      f.router.push('/s/BB1');
      await play(tester, 2);
      await _see(tester, find.text(BloodWords.stock));
      await _see(tester, find.text(BloodWords.addBag));
      expect(tester.takeException(), isNull);
    });
  }
}
