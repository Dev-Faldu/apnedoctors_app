// Journeys J-137 … J-141: scans in the real app, on its real routes, against one memory centre that keeps the deployed
// migration's rules (`20261224180000_imaging`, IM-01–IM-10). The patient books the scan her doctor wrote at the one
// centre she picks (V13 → SCAN → SCAN-mine); an ultrasound in pregnancy needs her declaration; the centre marks her
// here, scans and the radiologist writes and signs (PTODAY → I1 → I-booking → I3-one); Form F is signed before the
// report (I2); the doctor who asked reads the report and sends her note (INBOX → INBOX-scan); and the centre's screens
// fit a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/account/account.dart' show AccountLoaded;
import 'package:apnedoctors/features/book/book.dart' show VisitStatus;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart' show RxCopy;
import 'package:apnedoctors/features/partners/imaging.dart';
import 'package:apnedoctors/features/partners/imaging_memory.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partners6_imaging.dart' show ScanWords;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;
import 'package:apnedoctors/screens/patient/p3_scan_live.dart' show ScanCopy;
import 'package:apnedoctors/screens/pro/pro10_lab_inbox.dart' show ProLabWords;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';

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

Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: _page, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// Today, 10:45 am in India: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);

/// Priya, signed in on her phone, her signed plan from Asha Rao opened (V13), with [scan] written in its tests.
Future<AppFlow> _toPlan(WidgetTester tester, MemoryImagingService imaging, String scan) async {
  final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8, reason: 'Pain in the tummy')])
    ..queue = (nowSeeing: 6, ahead: 1);
  final plan = FakePlanService(
    byVisit: {
      'visit-1': rxOf(tests: [scan], signedAt: DateTime.utc(2026, 12, 1, 6, 11)),
    },
  );
  imaging.addPrescription('rx-1', 'Asha Rao', 'Priya Sharma', [scan]);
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
    imaging: imaging,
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

/// Dr Kavya Desai, Clearview Imaging's radiologist, from "where it stands" into the centre's day (PTODAY).
Future<AppFlow> _toCentre(
  WidgetTester tester,
  MemoryImagingService imaging, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final partners = MemoryPartnersService()
    ..approve(ProKind.imaging, 'Clearview Imaging', city: 'Ahmedabad', id: 'o-scan');
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'imaging'
      ..savedBasics = jsonEncode({'first': 'Kavya', 'full': 'Kavya Desai', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(
      app: const ProApplication(
        id: 'app-9',
        kind: ProKind.imaging,
        status: ProStatus.approved,
        details: {'store_name': 'Clearview Imaging'},
      ),
    ),
    partners: partners,
    imaging: imaging,
  );
  await play(tester, 2);
  expect(where(f), '/s/P4');
  await _tap(tester, find.text(LiveProWords.partnerYesGo));
  await play(tester, 2);
  expect(where(f), '/s/PTODAY');
  expect(find.text('Clearview Imaging'), findsWidgets);
  return f;
}

void main() {
  _journey('J-137 a patient books the scan her doctor wrote at the one centre she picks, and sees it booked', (
    tester,
  ) async {
    final imaging = MemoryImagingService.sample();
    final f = await _toPlan(tester, imaging, 'Chest X-ray');
    await _tap(tester, find.text('Book a scan'));
    await play(tester, 2);
    expect(where(f), '/s/SCAN');
    await _see(tester, find.text('Clearview Imaging'));
    // only Clearview does a chest X-ray in its own words; Vision Scans isn't offered
    expect(find.text('Vision Scans'), findsNothing);
    await _tap(tester, find.text('Clearview Imaging'));
    await _tap(tester, find.text(ScanCopy.next));
    await play(tester, 2);
    // an X-ray never asks about a pregnancy
    expect(find.text(ScanCopy.pregnantQ), findsNothing);
    await _tap(tester, find.textContaining('· X-ray 1'));
    await _tap(tester, find.text(ScanCopy.book('Clearview Imaging')));
    await play(tester, 2);
    expect(where(f), '/s/SCAN-mine');
    expect(imaging.calls, contains('imaging_book'));
    final booked = imaging.scans.values.where((s) => s.mine).single;
    expect(booked.written, 'Chest X-ray');
    expect(booked.pregnant, isNull);
    await _see(tester, find.text('X-ray chest PA'));
    await _see(tester, find.text(ScanCopy.cancel));
  });

  _journey('J-138 an ultrasound during a pregnancy: her declaration first, then Form F is filled in ahead', (
    tester,
  ) async {
    final imaging = MemoryImagingService.sample();
    final f = await _toPlan(tester, imaging, 'USG obstetric');
    await _tap(tester, find.text('Book a scan'));
    await play(tester, 2);
    await _tap(tester, find.text('Clearview Imaging'));
    await _tap(tester, find.text(ScanCopy.next));
    await play(tester, 2);
    await _tap(tester, find.textContaining('· USG 1'));
    // asked first, plainly
    await _tap(tester, find.text(ScanCopy.book('Clearview Imaging')));
    await play(tester, 1);
    await _see(tester, find.text(ScanCopy.refusal('pregnant_asked')));
    await _tap(tester, find.text(ScanCopy.yes));
    await _tap(tester, find.text(ScanCopy.book('Clearview Imaging')));
    await play(tester, 1);
    await _see(tester, find.text(ScanCopy.refusal('declaration_needed')));
    await _tap(tester, find.text(ScanCopy.declare));
    await _tap(tester, find.text(ScanCopy.book('Clearview Imaging')));
    await play(tester, 2);
    expect(where(f), '/s/SCAN-mine');
    final booked = imaging.scans.values.where((s) => s.mine).single;
    expect(booked.pregnant, isTrue);
    expect(imaging.forms[booked.id], isNotNull, reason: 'Form F filled in ahead from the booking');
  });

  _journey('J-139 the centre: here, scanned, the report written and signed by the radiologist', (tester) async {
    final imaging = MemoryImagingService.sample(role: TeamRole.radiologist);
    final f = await _toCentre(tester, imaging);
    // the home leads with who's here and what waits for her report
    await _see(tester, find.text(ScanWords.hereCard('Suresh Rana')));
    await _tap(tester, find.text('Bookings'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/I1');
    await _tap(tester, find.text('Farida Khan'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/I-booking');
    await _tap(tester, find.text(ScanWords.arrived), last: true);
    await play(tester, 2);
    expect(imaging.scans['sc-5']!.status, ScanStatus.arrived);
    await _tap(tester, find.text(ScanWords.scanned), last: true);
    await play(tester, 2);
    expect(imaging.scans['sc-5']!.status, ScanStatus.scanned);
    await _tap(tester, find.text(ScanWords.write), last: true);
    await play(tester, 1);
    await tester.enterText(find.byType(EditableText).first, 'Liver, gall bladder, pancreas and both kidneys normal.');
    await tester.pump();
    await _tap(tester, find.text(ScanWords.saveReport), last: true);
    await play(tester, 2);
    await _tap(tester, find.text(ScanWords.sign), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(ScanWords.signYes), last: true);
    await play(tester, 2);
    expect(where(f), '/s/I3-one');
    expect(imaging.scans['sc-5']!.status, ScanStatus.signed);
    expect(imaging.scans['sc-5']!.signer, 'Kavya Desai');
    expect(imaging.calls, containsAll(['imaging_step', 'imaging_report_save', 'imaging_sign']));
  });

  _journey('J-140 Form F before the report; no word about the baby\'s sex goes in', (tester) async {
    final imaging = MemoryImagingService.sample(role: TeamRole.radiologist);
    final f = await _toCentre(tester, imaging);
    await _tap(tester, find.text('Bookings'), last: true);
    await play(tester, 2);
    await _tap(tester, find.text('Anita Shah'), last: true);
    await play(tester, 2);
    await _tap(tester, find.text(ScanWords.write), last: true);
    await play(tester, 1);
    await tester.enterText(find.byType(EditableText).first, 'Single live intrauterine pregnancy. A girl.');
    await tester.pump();
    await _tap(tester, find.text(ScanWords.saveReport), last: true);
    await play(tester, 1);
    // refused on the phone, before it's sent
    await _see(tester, find.text(ScanWords.refusal('sex_words')));
    expect(imaging.calls, isNot(contains('imaging_report_save')));
    await tester.enterText(find.byType(EditableText).first, 'Single live intrauterine pregnancy of about 20 weeks.');
    await tester.pump();
    await _tap(tester, find.text(ScanWords.saveReport), last: true);
    await play(tester, 2);
    await _tap(tester, find.text(ScanWords.sign), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(ScanWords.signYes), last: true);
    await play(tester, 2);
    await _see(tester, find.text(ScanWords.refusal('form_f_first')));
    expect(imaging.scans['sc-2']!.status, ScanStatus.scanned);
    // Form F: the weeks were filled in; she types what the scan showed and signs
    await _tap(tester, find.text(ScanWords.formFRow));
    await play(tester, 2);
    expect(where(f), '/s/I2');
    await _see(tester, find.text(ScanWords.noSexField));
    await _reach(tester, find.text(ScanWords.result));
    await tester.drag(_page, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(EditableText).last, 'Single live intrauterine pregnancy. No anomaly seen.');
    await tester.pump();
    await _tap(tester, find.text(ScanWords.signForm), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(ScanWords.signForm), last: true);
    await play(tester, 2);
    expect(imaging.forms['sc-2']!.signedAt, isNotNull);
    await _back(tester);
    await play(tester, 1);
    await _tap(tester, find.text(ScanWords.sign), last: true);
    await play(tester, 1);
    await _tap(tester, find.text(ScanWords.signYes), last: true);
    await play(tester, 2);
    expect(imaging.scans['sc-2']!.status, ScanStatus.signed);
  });

  _journey('J-141 the doctor who asked reads the scan report and sends her note; the patient then sees both', (
    tester,
  ) async {
    final imaging = MemoryImagingService.sample(doctorMe: true);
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
      book: FakeBookService(now: bookNow),
      imaging: imaging,
    );
    await play(tester, 2);
    await _tap(tester, find.text(LiveProWords.yesGo));
    await play(tester, 2);
    expect(where(f), '/s/P5');
    await _tap(tester, find.text('Inbox'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/INBOX');
    await _tap(tester, find.text(ProLabWords.scans));
    await _tap(tester, find.text('Ravi Patel'), last: true);
    await play(tester, 2);
    expect(where(f), '/s/INBOX-scan');
    await _see(tester, find.text(ProLabWords.asWritten));
    await _reach(tester, find.byType(EditableText));
    await tester.enterText(find.byType(EditableText).first, 'All normal. Nothing more needed.');
    await tester.pump();
    await _tap(tester, find.text(ProLabWords.send), last: true);
    await play(tester, 2);
    expect(imaging.scans['sc-1']!.note, 'All normal. Nothing more needed.');
    expect(imaging.scans['sc-1']!.released, isTrue);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-141b the centre at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'the day, one scan and Form F', (tester) async {
      final imaging = MemoryImagingService.sample(role: TeamRole.radiologist);
      final f = await _toCentre(tester, imaging, size: size, t: scale);
      await _tap(tester, find.text('Bookings'), last: true);
      await play(tester, 2);
      expect(where(f), '/s/I1');
      await _tap(tester, find.text('Meera Iyer'), last: true);
      await play(tester, 2);
      await _see(tester, find.text(ScanWords.sign));
      await _back(tester);
      await _tap(tester, find.text('Anita Shah'), last: true);
      await play(tester, 2);
      await _tap(tester, find.text(ScanWords.formFRow));
      await play(tester, 2);
      await _see(tester, find.text(ScanWords.noSexField));
      expect(tester.takeException(), isNull);
    });
  }
}
