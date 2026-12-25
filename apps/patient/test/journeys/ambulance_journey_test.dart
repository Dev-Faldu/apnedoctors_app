// Journeys J-147 … J-151: ambulances in the real app, on its real routes, against one memory service that keeps the
// deployed migration's rules (`20261224200000_ambulance`, AM-01–AM-10). A patient opens SOS from Today, sees 112 and 108
// first and also asks a partner ambulance near them, the medical ID going only because they turned it on (TODAY → SOS →
// AMB → AMB-mine); a crew on duty sees only how far, takes it with their own estimate, and only then sees who and where
// (PTODAY → A1 → A2-one), then each step to the hospital; with nobody on duty the patient is told to call 112 or 108 and
// nothing is made; and the service's screens fit a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart' show AccountLoaded;
import 'package:apnedoctors/features/book/book.dart' show Here;
import 'package:apnedoctors/features/companion/companion.dart' show CompanionCopy;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/partners/ambulance.dart';
import 'package:apnedoctors/features/partners/ambulance_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners8_ambulance.dart' show AmbWords;
import 'package:apnedoctors/screens/patient/p3_ambulance_live.dart' show AmbCopy;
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

const _home = Here(MemoryAmbulanceService.homeLat, MemoryAmbulanceService.homeLng);

Future<AppFlow> _patient(WidgetTester tester, MemoryAmbulanceService amb, {Here? at = _home}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    ambulance: amb,
    location: FakeLocation(at),
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  return f;
}

/// Jeevan Ambulance's own phone, from "where it stands" into its day (PTODAY), signed in as the driver on duty.
Future<AppFlow> _toService(
  WidgetTester tester,
  MemoryAmbulanceService amb, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final partners = MemoryPartnersService()
    ..approve(ProKind.ambulance, MemoryAmbulanceService.service, city: 'Ahmedabad', id: MemoryAmbulanceService.org);
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'ambulance'
      ..savedBasics = jsonEncode({'first': 'Ramesh', 'full': 'Ramesh Solanki', 'gender': 'man', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-8',
        kind: ProKind.ambulance,
        status: ProStatus.approved,
        details: {'store_name': 'Jeevan Ambulance'},
      ),
    ),
    partners: partners,
    ambulance: amb,
    location: FakeLocation(const Here(23.04, 72.55)),
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/PTODAY');
  expect(find.text(MemoryAmbulanceService.service), findsWidgets);
  return f;
}

void main() {
  _journey('J-147 from SOS, 112 and 108 first, then a partner ambulance; the medical ID goes only when turned on', (
    tester,
  ) async {
    final amb = MemoryAmbulanceService.sample();
    final f = await _patient(tester, amb);
    // Today's SOS strip opens the SOS sheet; the ambulance row is under 112 and the helplines
    await _tap(tester, find.text('Hold for 112'));
    await play(tester, 2);
    await _tap(tester, find.text(CompanionCopy.ambulance), last: true);
    await play(tester, 2);
    expect(where(f), '/s/AMB');
    await _see(tester, find.text(AmbCopy.first));
    expect(find.text(AmbCopy.call112), findsOneWidget);
    expect(find.text(AmbCopy.call108), findsOneWidget);
    await _tap(tester, find.text(AmbCopy.als));
    await tester.enterText(find.byType(EditableText).first, 'Gate 2, third floor');
    await tester.pump();
    await _tap(tester, find.text(AmbCopy.card));
    await _tap(tester, find.text(AmbCopy.ask), last: true);
    await play(tester, 2);
    // nothing ALS is free: ar-2's ALS vehicle is on a job, so none near
    await _see(tester, find.text(AmbCopy.noneNear));
    expect(amb.requests.values.where((r) => r.mine), isEmpty);
    await _tap(tester, find.text(AmbCopy.any));
    await _tap(tester, find.text(AmbCopy.ask), last: true);
    await play(tester, 2);
    expect(where(f), '/s/AMB-mine');
    final r = amb.requests.values.where((x) => x.mine).single;
    expect(r.landmark, 'Gate 2, third floor');
    expect(r.card?.bloodGroup, 'B+');
    expect(r.als, isFalse);
    await _see(tester, find.text(AmbCopy.askingLine));
    await _see(tester, find.text(AmbCopy.cardSent));
  });

  _journey('J-148 the crew sees only how far, takes it with their own minutes, then who and where', (tester) async {
    final amb = MemoryAmbulanceService.sample();
    final f = await _toService(tester, amb);
    // Today leads with the job on the way (Kiran's), the request waiting behind it
    await _see(tester, find.text('Suresh Rana'));
    f.router.push('/s/A1');
    await play(tester, 2);
    await _see(tester, find.text(AmbWords.openTitle(AmbOpen(id: 'ar-1', requestedAt: _never, km: 2.3))));
    await play(tester, 2);
    // before taking it: no name, no number, no words
    expect(find.text('Priya Sharma'), findsNothing);
    expect(find.textContaining('Satellite police'), findsNothing);
    await _tap(tester, find.text(AmbWords.take), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(AmbWords.minutes(10)), last: true);
    await play(tester, 2);
    expect(where(f), '/s/A2-one');
    expect(amb.requests['ar-1']!.status, AmbStatus.accepted);
    expect(amb.requests['ar-1']!.eta, 10);
    await _see(tester, find.text('Priya Sharma'));
    await _see(tester, find.text('Opposite the Satellite police station'));
    await _see(tester, find.text(AmbWords.blood('B+')));
    await _see(tester, find.text(AmbWords.callLabel('919812345678')));
  });

  _journey('J-149 each step to the hospital, named as the crew says it, and the vehicle free again', (tester) async {
    final amb = MemoryAmbulanceService.sample();
    await withClock(clock, () async => amb.accept('ar-1', 'va-1', 9));
    final f = await _toService(tester, amb);
    f.router.push('/s/A2');
    await play(tester, 2);
    await _tap(tester, find.text('Priya Sharma'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/A2-one');
    await _tap(tester, find.text(AmbWords.arrived), last: true);
    await play(tester, 2);
    expect(amb.requests['ar-1']!.status, AmbStatus.arrived);
    await _tap(tester, find.text(AmbWords.toHospital), last: true);
    await play(tester, 1);
    await tester.enterText(find.byType(EditableText).last, 'Sterling Hospital, Gurukul');
    await tester.pump();
    await _tap(tester, find.text(AmbWords.hospitalYes), last: true);
    await play(tester, 2);
    expect(amb.requests['ar-1']!.hospital, 'Sterling Hospital, Gurukul');
    await _tap(tester, find.text(AmbWords.handed), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(AmbWords.handedYes), last: true);
    await play(tester, 2);
    expect(amb.requests['ar-1']!.status, AmbStatus.handedOver);
    expect(amb.calls.where((c) => c == 'ambulance_step').length, 3);
  });

  _journey('J-150 no location: said with 112 and 108, nothing made', (tester) async {
    final amb = MemoryAmbulanceService.sample();
    final f = await _patient(tester, amb, at: null);
    f.router.push('/s/AMB');
    await play(tester, 2);
    await _tap(tester, find.text(AmbCopy.ask), last: true);
    await play(tester, 2);
    await _see(tester, find.text(AmbCopy.noPlace));
    expect(amb.calls, isNot(contains('ambulance_request')));
  });

  _journey('J-150 nobody on duty near: call 112 or 108, nothing made', (tester) async {
    final amb = MemoryAmbulanceService.sample();
    for (final v in amb.vehicles.values) {
      v.onDuty = null;
    }
    final f = await _patient(tester, amb);
    f.router.push('/s/AMB');
    await play(tester, 2);
    await _tap(tester, find.text(AmbCopy.ask), last: true);
    await play(tester, 2);
    await _see(tester, find.text(AmbCopy.noneNear));
    expect(amb.requests.values.where((r) => r.mine), isEmpty);
    expect(where(f), '/s/AMB');
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-151 the service at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'requests, one job and the patient’s side', (tester) async {
      final amb = MemoryAmbulanceService.sample();
      final f = await _toService(tester, amb, size: size, t: scale);
      f.router.push('/s/A1');
      await play(tester, 2);
      await _see(tester, find.text(AmbWords.take));
      f.router.push('/s/A2');
      await play(tester, 2);
      await _tap(tester, find.text('Suresh Rana'), last: true);
      await play(tester, 2);
      await _see(tester, find.text(AmbWords.toHospital));
      expect(tester.takeException(), isNull);
    });
  }

  _journey('J-164 AE-02 to a hospital on ApneDoctors OS: its ER is told with the crew’s note and their minutes', (
    tester,
  ) async {
    final amb = MemoryAmbulanceService.sample();
    await withClock(clock, () async => amb.accept('ar-1', 'va-1', 9));
    final f = await _toService(tester, amb);
    f.router.push('/s/A2');
    await play(tester, 2);
    await _tap(tester, find.text('Priya Sharma'), last: true);
    await play(tester, 2);
    await _tap(tester, find.text(AmbWords.arrived), last: true);
    await play(tester, 2);
    await _see(tester, find.text(AmbWords.erPick));
    await _tap(tester, find.text(AmbWords.toHospital), last: true);
    await play(tester, 1);
    // hospitals on ApneDoctors OS by name, their own city first; another one can still be typed
    expect(find.text('Narmada City Hospital'), findsOneWidget);
    expect(find.text(AmbWords.another), findsOneWidget);
    await _tap(tester, find.text('Sahyog Hospital'), last: true);
    await play(tester, 1);
    expect(find.text(AmbWords.erAsk('Sahyog Hospital')), findsOneWidget);
    // no minutes: nothing is sent and the crew is told what's missing
    await tester.enterText(find.byType(EditableText).at(0), 'Fainted at home, awake now, talking');
    await tester.pump();
    await _tap(tester, find.text(AmbWords.erYes), last: true);
    await play(tester, 1);
    expect(amb.calls, isNot(contains('ambulance_to_er')));
    await _see(tester, find.text(AmbWords.refusal('field_invalid:minutes')));
    await _tap(tester, find.text(AmbWords.toHospital), last: true);
    await play(tester, 1);
    await _tap(tester, find.text('Sahyog Hospital'), last: true);
    await play(tester, 1);
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'Fainted at home, awake now, talking');
    await tester.enterText(fields.at(1), '24');
    await tester.enterText(fields.at(2), '12');
    await tester.pump();
    await _tap(tester, find.text(AmbWords.erYes), last: true);
    await play(tester, 2);
    final r = amb.requests['ar-1']!;
    expect(
      (r.status, r.hospital, r.hospitalOrg, r.erNote, r.erAge, r.erMinutes),
      (AmbStatus.toHospital, 'Sahyog Hospital', 'h-sahyog', 'Fainted at home, awake now, talking', 24, 12),
    );
    await _see(tester, find.text('Their emergency room was told: you’d be there in about 12 min'));
    // the ER says it's ready: the crew sees when
    amb.erReady('ar-1');
    await play(tester, 11);
    await _see(tester, find.textContaining('Their ER said it’s ready at'));
  });
}

final _never = DateTime.utc(2026);
