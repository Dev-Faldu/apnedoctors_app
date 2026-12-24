// Journeys J-142 … J-146: care at home in the real app, on its real routes, against one memory agency that keeps the
// deployed migration's rules (`20261224190000_home_care`, HC-01–HC-10). The patient asks the one agency she picks for a
// nurse at home, her doctor's advice going only because she turned it on (V13 → HCARE → HCARE-mine); the coordinator places
// the visit with the nurse the rules propose, and declines another with a reason (PTODAY → HC-visit → HC1); a nurse is
// let in by the patient's code and writes and signs her note (HC-visit → HC2-one); a locked code is made new from Care;
// and the agency's screens fit a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart' show AccountLoaded;
import 'package:apnedoctors/features/book/book.dart' show VisitStatus;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart' show RxCopy;
import 'package:apnedoctors/features/partners/homecare.dart';
import 'package:apnedoctors/features/partners/homecare_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners7_homecare.dart' show CareWords;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;
import 'package:apnedoctors/screens/patient/p3_homecare_live.dart' show CareCopy;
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

/// Types [text] into the field labelled [label] (the field just under it).
Future<void> _type(WidgetTester tester, String label, String text) async {
  await _reach(tester, find.text(label));
  await tester.drag(_page, const Offset(0, -120));
  await tester.pump(const Duration(milliseconds: 200));
  final fields = find.byType(EditableText);
  final labelY = tester.getTopLeft(find.text(label).first).dy;
  final below = fields.evaluate().map((e) => e.widget as EditableText).toList();
  var i = 0;
  for (; i < below.length; i++) {
    if (tester.getTopLeft(fields.at(i)).dy > labelY) break;
  }
  await tester.enterText(fields.at(i), text);
  await tester.pump();
}

/// Today, 10:45 am in India: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);

Future<AppFlow> _patient(WidgetTester tester, MemoryHomeCareService homecare, {bool signedPlan = true}) async {
  final book = FakeBookService(
    visits: [visitOf(ashaRao(), _today1045, token: 8, reason: 'Stitches after my operation')],
  )..queue = (nowSeeing: 6, ahead: 1);
  final plan = FakePlanService(
    byVisit: {
      'visit-1': rxOf(advice: ['Keep the wound dry'], signedAt: DateTime.utc(2026, 12, 1, 6, 11)),
    },
  );
  homecare.addPrescription('rx-1', 'Asha Rao', 'Priya Sharma', ['Keep the wound dry']);
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    book: book,
    plan: plan,
    homecare: homecare,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  if (!signedPlan) return f;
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

/// CareNest Home Nursing's own phone, from "where it stands" into its day (PTODAY), signed in as [role].
Future<AppFlow> _toAgency(
  WidgetTester tester,
  MemoryHomeCareService homecare, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final partners = MemoryPartnersService()
    ..approve(ProKind.homecare, 'CareNest Home Nursing', city: 'Ahmedabad', id: 'o-care');
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'homecare'
      ..savedBasics = jsonEncode({'first': 'Neha', 'full': 'Neha Joshi', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-7',
        kind: ProKind.homecare,
        status: ProStatus.approved,
        details: {'store_name': 'CareNest Home Nursing'},
      ),
    ),
    partners: partners,
    homecare: homecare,
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/PTODAY');
  expect(find.text('CareNest Home Nursing'), findsWidgets);
  return f;
}

void main() {
  _journey('J-142 a patient asks for a nurse at home; her doctor’s advice goes only because she turns it on', (
    tester,
  ) async {
    final homecare = MemoryHomeCareService.sample();
    final f = await _patient(tester, homecare);
    await _tap(tester, find.text('Care at home'));
    await play(tester, 2);
    expect(where(f), '/s/HCARE');
    await _see(tester, find.text(CareCopy.byName));
    await _tap(tester, find.text('CareNest Home Nursing'));
    await _tap(tester, find.text(CareCopy.next), last: true);
    await play(tester, 1);
    await _tap(tester, find.textContaining('Wound dressing ·'));
    await _tap(tester, find.text('Tomorrow'));
    await _tap(tester, find.text('9–11 am'));
    await _type(tester, CareCopy.address, '12, Shanti Kunj, Satellite Road, Ahmedabad');
    await _type(tester, CareCopy.pincode, '380015');
    await _tap(tester, find.text(CareCopy.woman));
    await _see(tester, find.text(CareCopy.doctor('Asha Rao')));
    await _tap(tester, find.text(CareCopy.doctor('Asha Rao')));
    await _tap(tester, find.text(CareCopy.ask('CareNest Home Nursing')), last: true);
    await play(tester, 2);
    expect(where(f), '/s/HCARE-mine');
    final v = homecare.visits.values.where((x) => x.mine).single;
    expect(v.service.name, 'Wound dressing');
    expect(v.wantsWoman, isTrue);
    expect(v.rxLines, ['Keep the wound dry']);
    expect(v.pincode, '380015');
    await _see(tester, find.text(CareCopy.asked));
    await _see(tester, find.text('Asked'));
  });

  _journey('J-143 the coordinator places a visit with the nurse the rules propose, and declines one with a reason', (
    tester,
  ) async {
    final homecare = MemoryHomeCareService.sample();
    final f = await _toAgency(tester, homecare);
    await _see(tester, find.text(CareWords.placeCard('Priya Sharma')));
    await _tap(tester, find.text(CareWords.look));
    await play(tester, 2);
    expect(where(f), '/s/HC-visit');
    await _see(tester, find.text(CareWords.womanAsked));
    await _tap(tester, find.text(CareWords.give('Meena Patel')), last: true);
    await play(tester, 2);
    expect(homecare.visits['hv-4']!.status, CareStatus.confirmed);
    expect(homecare.visits['hv-4']!.nurse, 'n-meena');
    expect(homecare.calls, contains('homecare_assign'));
    // HC1: the day, and Gopal's physiotherapy declined with the reason he'll see
    f.router.push('/s/HC1');
    await play(tester, 2);
    await _tap(tester, find.text('Gopal Das'), last: true);
    await play(tester, 2);
    await _tap(tester, find.text(CareWords.decline), last: true);
    await play(tester, 1);
    await tester.enterText(find.byType(EditableText).last, 'No physiotherapist free that afternoon.');
    await tester.pump();
    await _tap(tester, find.text(CareWords.declineYes), last: true);
    await play(tester, 2);
    expect(homecare.visits['hv-5']!.status, CareStatus.declined);
    expect(homecare.visits['hv-5']!.declinedReason, 'No physiotherapist free that afternoon.');
  });

  _journey('J-144 a nurse is let in by the patient’s code, then writes and signs her note', (tester) async {
    final homecare = MemoryHomeCareService.sample(role: TeamRole.nurse, nurse: 'n-rohit');
    final f = await _toAgency(tester, homecare);
    f.router.push('/s/HC1');
    await play(tester, 2);
    // a nurse sees only her own visits
    expect(find.text('Priya Sharma'), findsNothing);
    await _tap(tester, find.text('Farida Khan'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/HC-visit');
    await _tap(tester, find.text(CareWords.onWay), last: true);
    await play(tester, 2);
    expect(homecare.visits['hv-3']!.status, CareStatus.onWay);
    await _tap(tester, find.text(CareWords.here), last: true);
    await play(tester, 1);
    await tester.enterText(find.byType(EditableText).last, 'K7PM3X');
    await tester.pump();
    await _tap(tester, find.text(CareWords.codeYes), last: true);
    await play(tester, 1);
    await _see(tester, find.text(CareWords.wrongCode(4)));
    await tester.enterText(find.byType(EditableText).last, 'k7p-m3q');
    await tester.pump();
    await _tap(tester, find.text(CareWords.codeYes), last: true);
    await play(tester, 2);
    expect(homecare.visits['hv-3']!.status, CareStatus.arrived);
    expect(where(f), '/s/HC2-one');
    await _type(tester, CareWords.pulse, '84');
    await _type(tester, CareWords.care, 'Gave the injection in the left arm, as written.');
    await _tap(tester, find.text(CareWords.sign), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(CareWords.signYes), last: true);
    await play(tester, 2);
    final n = homecare.visits['hv-3']!;
    expect(n.status, CareStatus.done);
    expect(n.note!.pulse, 84);
    expect(n.note!.care, 'Gave the injection in the left arm, as written.');
    expect(n.note!.signer, 'Rohit Shah');
    expect(n.note!.signerRegistration, 'GNC 61204');
    await _see(tester, find.text('84 a minute'));
  });

  _journey('J-145 a locked code is made new from Care, and the patient sees the new one', (tester) async {
    final homecare = MemoryHomeCareService.sample()..patientVisit(CareStatus.confirmed);
    homecare.visits['mine-1']!.codeTries = 5;
    final f = await _patient(tester, homecare, signedPlan: false);
    f.router.push('/s/CARE');
    await play(tester, 2);
    await _tap(tester, find.text('Care at home'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/HCARE');
    await _tap(tester, find.text('Nursing visit'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/HCARE-mine');
    await _see(tester, find.text(CareCopy.locked));
    await _tap(tester, find.text(CareCopy.newCode), last: true);
    await play(tester, 2);
    final code = homecare.visits['mine-1']!.code!;
    expect(code, isNot('H4TR8W'));
    expect(homecare.visits['mine-1']!.codeTries, 0);
    await _see(tester, find.text('${code.substring(0, 3)} ${code.substring(3)}'));
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-146 the agency at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'the day, one visit and a signed note', (tester) async {
      final homecare = MemoryHomeCareService.sample();
      final f = await _toAgency(tester, homecare, size: size, t: scale);
      f.router.push('/s/HC1');
      await play(tester, 2);
      await _tap(tester, find.text('Priya Sharma'), last: true);
      await play(tester, 2);
      await _see(tester, find.text(CareWords.proposed));
      f.router.push('/s/HC2');
      await play(tester, 2);
      await _tap(tester, find.text('Kamla Sharma'), last: true);
      await play(tester, 2);
      await _see(tester, find.text('132/84'));
      expect(tester.takeException(), isNull);
    });
  }
}
