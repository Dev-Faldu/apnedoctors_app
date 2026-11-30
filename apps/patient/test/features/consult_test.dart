// In the room and after, and the doctor's pad (docs/product/specs/consult.md: SH, RM, PL, PD, CI, FB). The server's own
// rules are tested in supabase/tests/test_consult.py; here, what people see and do, against fakes with the same rules.
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/book/day_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/care_now.dart';
import 'package:apnedoctors/features/pad/plan_screens.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/review_driver.dart' show FakePracticeService;
import 'book_test.dart' show careStore, priya, tapIt, typeInto;
import 'practice_test.dart' show approved;

/// The patient's side: Priya's own app.
Future<AppFlow> openCare(
  WidgetTester tester,
  String route, {
  Object? extra,
  FakeBookService? book,
  FakePlanService? plan,
}) async {
  final f = await pumpFlow(
    tester,
    initial: route,
    extra: extra,
    store: careStore(),
    remembered: priya,
    book: book,
    plan: plan,
  );
  await play(tester, 2);
  return f;
}

/// The doctor's side: a verified doctor's phone.
Future<AppFlow> openPro(
  WidgetTester tester,
  String route, {
  Object? extra,
  FakeBookService? book,
  FakePadService? pad,
}) async {
  final f = await pumpFlow(
    tester,
    initial: route,
    extra: extra,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor',
    signedIn: true,
    pro: FakeProService(app: approved),
    practice: FakePracticeService(),
    book: book,
    pad: pad,
  );
  await play(tester, 2);
  return f;
}

Visit visitNow(VisitStatus s, {DateTime? inRoomAt, String? plan, String? reason}) =>
    visitOf(ashaRao(), indiaTime(1, 10, 30), token: 14, status: s, inRoomAt: inRoomAt, plan: plan, reason: reason);

DayVisit inRoom({String? plan}) => DayVisit(
  id: 'visit-1',
  token: 3,
  startsAt: indiaTime(1, 9, 30),
  endsAt: indiaTime(1, 9, 45),
  visitorName: 'Meera Shah',
  visitorAge: 34,
  reason: 'Fever since two days, body ache',
  status: VisitStatus.inRoom,
  shared: true,
  plan: plan,
);

void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('PD-02 a line reads in plain words made only from the doctor’s fields', () {
      expect(
        paracetamol.howToRead,
        'Take 1 tablet when temperature above 100°F. Up to 3 a day, at least 6 hours apart, after food. For 3 days.',
      );
      expect(cetirizine.howToRead, 'Take 1 tablet every night. For 5 days.');
      expect(const RxItem(name: 'x', morning: true, afternoon: true, night: true).howToRead, contains('afternoon and'));
      expect(const RxItem(name: 'x', morning: true).howToRead, endsWith('Until your doctor says stop.'));
    });

    test('PD-04 the allergy check matches the stated word only, and says nothing it can’t know', () {
      expect(allergyClash('Penicillin V 250 mg', ['Penicillin']), 'Penicillin');
      expect(allergyClash('Sulfamethoxazole', ['Sulfa drugs']), 'Sulfa drugs');
      // drug families are beyond it: the band stays on the pad for the doctor
      expect(allergyClash('Amoxicillin 500 mg', ['Penicillin']), isNull);
      expect(allergyClash('Paracetamol', const []), isNull);
    });

    test('what the server sends is read carefully; a row it can’t read is left out', () {
      final rx = prescriptionFrom({
        'id': 'rx',
        'visit_id': 'v',
        'signed_at': '2026-12-01T06:11:00Z',
        'items': [
          {'id': 'i', 'name': 'Paracetamol 650 mg', 'amount': '1', 'schedule': 'needed', 'when_needed': 'fever'},
          {'amount': 2},
        ],
        'tests': ['CBC'],
        'review_days': 7,
        'patient': {
          'name': 'Meera Shah',
          'day': '2026-12-01',
          'card': {
            'allergies': ['Penicillin'],
          },
        },
        'doctor': {'full_name': 'Asha Rao', 'council': 'Gujarat Medical Council', 'registration_number': 'G-12345'},
      })!;
      expect(
        (rx.signed, rx.items.single.name, rx.items.single.needed, rx.reviewDays),
        (true, 'Paracetamol 650 mg', true, 7),
      );
      expect(rx.tests, ['CBC']);
      expect(rx.patient.allergies, ['Penicillin']);
      expect(prescriptionFrom({'id': 'x'}), isNull);
      expect(
        checkinsFrom([
          {'visit_id': 'v', 'doctor': 'Asha Rao', 'doctor_id': 'd'},
          'junk',
        ]).single.doctorId,
        'd',
      );
      expect(
        templatesFrom([
          {'id': 't'},
        ]),
        isEmpty,
      );
      expect(
        historyFrom([
          {'id': 'h'},
        ]),
        isEmpty,
      );
    });

    test('Today shows one thing: a token today first, then a check-in, then a running plan', () {
      final token = visitNow(VisitStatus.checkedIn);
      const c = Checkin(visitId: 'old', doctor: 'Asha Rao');
      final p = RunningPlan(visitId: 'old', signedAt: bookNow, doctor: 'Asha Rao', items: const [paracetamol]);
      expect(careNow([token], const [c], [p], bookNow), isA<NowToken>());
      expect(careNow(const [], const [c], [p], bookNow), isA<NowCheckin>());
      expect((careNow(const [], const [], [p], bookNow)! as NowPlan).visit, isNull);
      expect(careNow(const [], const [], const [], bookNow), isNull);
      // a token on another day, or one that's over, isn't "now"
      expect(careNow([visitNow(VisitStatus.done)], const [], const [], bookNow), isNull);
    });

    test('Share carries the doctor’s own words and nothing else', () {
      final t = planText(signedPlan());
      expect(t, contains('Prescription from Asha Rao, General medicine'));
      expect(t, contains('Gujarat Medical Council, registration G-12345'));
      expect(t, contains('Allergy: Penicillin'));
      expect(t, contains('1. Paracetamol 650 mg (for fever): ${paracetamol.howToRead}'));
      expect(t, contains('· CBC'));
      expect(t, contains(RxCopy.seeAgainIn(7)));
      expect(t, contains('· Trouble breathing'));
      expect(t, isNot(contains('Asthma')));
    });
  });

  group('SH sharing for today (V5)', () {
    testWidgets('SH-01 after checking in: what, why, how long; Share for today', (tester) async {
      final book = FakeBookService(visits: [visitNow(VisitStatus.checkedIn)]);
      final plan = FakePlanService();
      await openCare(tester, Routes.visit, extra: visitNow(VisitStatus.checkedIn), book: book, plan: plan);
      expect(find.text(RxCopy.shareWhatLine), findsOneWidget);
      expect(find.text(RxCopy.shareHowLine), findsOneWidget);
      expect(find.text(RxCopy.shareNo), findsOneWidget);
      await tapIt(tester, find.text(RxCopy.shareYes));
      expect(plan.shares.single, ('visit-1', true));
      expect(find.text(RxCopy.shared), findsOneWidget);
      expect(find.text(RxCopy.shareYes), findsNothing);
    });

    testWidgets('SH-02 Not this time: nothing shared, the place in line unchanged', (tester) async {
      final book = FakeBookService(visits: [visitNow(VisitStatus.checkedIn)]);
      final plan = FakePlanService();
      await openCare(tester, Routes.visit, extra: visitNow(VisitStatus.checkedIn), book: book, plan: plan);
      await tapIt(tester, find.text(RxCopy.shareNotNow));
      expect(plan.shares.single, ('visit-1', false));
      expect(find.text(RxCopy.shared), findsNothing);
      expect(find.text('~30 min'), findsOneWidget);
    });

    testWidgets('SH-02 a card with nothing on it: says nothing was shared', (tester) async {
      final book = FakeBookService(visits: [visitNow(VisitStatus.checkedIn)]);
      await openCare(
        tester,
        Routes.visit,
        extra: visitNow(VisitStatus.checkedIn),
        book: book,
        plan: FakePlanService(cardHasSomething: false),
      );
      await tapIt(tester, find.text(RxCopy.shareYes));
      expect(find.text(RxCopy.nothingShared), findsOneWidget);
    });

    testWidgets('SH-01 already shared: no ask, it says so', (tester) async {
      final book = FakeBookService(visits: [visitNow(VisitStatus.checkedIn)])..serverShared('visit-1', shared: true);
      await openCare(tester, Routes.visit, extra: book.visits_.single, book: book, plan: FakePlanService());
      expect(find.text(RxCopy.shareYes), findsNothing);
      expect(find.text(RxCopy.shared), findsOneWidget);
    });
  });

  group('RM PL in the room, the plan arriving, your plan', () {
    testWidgets('RM-01 in the room: minutes since the consult began; their words, big, for the doctor', (tester) async {
      final v = visitNow(
        VisitStatus.inRoom,
        inRoomAt: bookNow.subtract(const Duration(minutes: 6)),
        reason: 'Fever since two days',
      );
      await openCare(
        tester,
        Routes.visit,
        extra: v,
        book: FakeBookService(visits: [v]),
      );
      expect(find.bySemanticsLabel('you’re with Asha Rao.'), findsOneWidget);
      expect(find.text('In the room · 6 minutes'), findsOneWidget);
      await tapIt(tester, find.text(RxCopy.showWords));
      expect(find.text('“Fever since two days”'), findsOneWidget);
      await tapIt(tester, find.text('Done'));
      expect(find.text('“Fever since two days”'), findsNothing);
    });

    testWidgets('PL-01 PL-02 PL-03 lines arrive as the doctor writes; signed, the plan opens and is kept as opened', (
      tester,
    ) async {
      final v = visitNow(VisitStatus.inRoom, inRoomAt: bookNow, plan: 'draft');
      final book = FakeBookService(visits: [v]);
      final plan = FakePlanService(
        byVisit: {
          'visit-1': rxOf(items: const [paracetamol]),
        },
      );
      final f = await openCare(tester, Routes.visit, extra: v, book: book, plan: plan);
      expect(find.text('Paracetamol 650 mg'), findsOneWidget);
      expect(find.text(RxCopy.onlyDoctor('Asha Rao')), findsOneWidget);
      expect(plan.opened, isEmpty);
      // the doctor adds a line
      plan.byVisit['visit-1'] = rxOf(items: const [paracetamol, cetirizine]);
      await tester.pump(const Duration(seconds: 10));
      await play(tester, 1);
      expect(find.text('Cetirizine 10 mg'), findsOneWidget);
      // and signs
      plan.byVisit['visit-1'] = signedPlan();
      book.serverPlan('visit-1', 'signed');
      await tester.pump(const Duration(seconds: 10));
      await play(tester, 1);
      expect(plan.opened, isEmpty);
      await tapIt(tester, find.text(RxCopy.seePlan));
      expect(where(f), Routes.plan);
      expect(plan.opened, ['visit-1']);
      expect(find.bySemanticsLabel('here’s your plan, Priya.'), findsOneWidget);
      expect(find.text(RxCopy.medicinesTile(2)), findsOneWidget);
      expect(find.text(RxCopy.watchFor(2)), findsOneWidget);
      expect(find.text(paracetamol.howToRead), findsOneWidget);
      expect(find.text(RxCopy.dosesOnly('Asha Rao')), findsOneWidget);
      expect(find.byType(DayArc), findsOneWidget);
      expect(find.text('CBC'), findsOneWidget);
      expect(find.text('Trouble breathing'), findsOneWidget);
      expect(find.text(signedPlan().note!), findsOneWidget);
      expect(find.text(RxCopy.signedBy(ashaDoctor, signedPlan().signedAt!)), findsOneWidget);
    });

    testWidgets('PL-02 come back straight away: 108 is a tap away; book the follow-up with the same doctor', (
      tester,
    ) async {
      final v = visitNow(VisitStatus.done, plan: 'signed');
      final f = await openCare(
        tester,
        Routes.plan,
        extra: v,
        book: FakeBookService(visits: [v]),
        plan: FakePlanService(byVisit: {'visit-1': signedPlan()}),
      );
      await tapIt(tester, find.text(RxCopy.call108));
      expect(f.opened.last, Uri(scheme: 'tel', path: '108'));
      await tapIt(tester, find.textContaining('Book the follow-up'));
      expect(where(f), Routes.doctor);
    });

    testWidgets('show at the chemist: the paper, big; Share sends the doctor’s words', (tester) async {
      final v = visitNow(VisitStatus.done, plan: 'signed');
      final f = await openCare(
        tester,
        Routes.plan,
        extra: v,
        book: FakeBookService(visits: [v]),
        plan: FakePlanService(byVisit: {'visit-1': signedPlan()}),
      );
      await tapIt(tester, find.bySemanticsLabel(RxCopy.showChemist));
      expect(where(f), Routes.chemist);
      expect(find.byType(RxPaper), findsOneWidget);
      expect(find.text(RxCopy.chemistLine), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.share));
      expect(f.sharedText.single, planText(signedPlan()));
    });

    testWidgets('FB-01 did you feel heard: once, private to the clinic', (tester) async {
      final v = visitNow(VisitStatus.done, plan: 'signed');
      final plan = FakePlanService(byVisit: {'visit-1': signedPlan()});
      await openCare(
        tester,
        Routes.plan,
        extra: v,
        book: FakeBookService(visits: [v]),
        plan: plan,
      );
      expect(find.text(RxCopy.heardPrivate), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.heardSomewhat));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.heardYes));
      expect(plan.heards, [('visit-1', 'somewhat')]);
      expect(find.text(RxCopy.heardThanks), findsOneWidget);
    });

    testWidgets('a plan not signed yet says so, and adds nothing of its own', (tester) async {
      final v = visitNow(VisitStatus.done);
      await openCare(
        tester,
        Routes.plan,
        extra: v,
        book: FakeBookService(visits: [v]),
        plan: FakePlanService(),
      );
      expect(find.text(RxCopy.notSignedYet), findsOneWidget);
      expect(find.bySemanticsLabel(RxCopy.showChemist), findsNothing);
    });

    testWidgets('a seen visit with a signed plan: See your plan, and book again stays', (tester) async {
      final v = visitNow(VisitStatus.done, plan: 'signed');
      final f = await openCare(
        tester,
        Routes.visit,
        extra: v,
        book: FakeBookService(visits: [v]),
        plan: FakePlanService(byVisit: {'visit-1': signedPlan()}),
      );
      expect(find.text(BookCopy.bookAgainFree(7)), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.seePlan));
      expect(where(f), Routes.plan);
    });
  });

  group('CI the next morning, and Today', () {
    testWidgets('CI-01 CI-02 Today asks; Worse tells the doctor, offers 108 and an earlier visit', (tester) async {
      final plan = FakePlanService(
        checkins_: const [Checkin(visitId: 'visit-1', doctor: 'Asha Rao', doctorId: 'doc-asha')],
      );
      final f = await openCare(tester, Routes.today, book: FakeBookService(), plan: plan);
      await tapIt(tester, find.text(RxCopy.checkinCard('Asha Rao')));
      expect(where(f), Routes.checkin);
      expect(find.bySemanticsLabel('how are you feeling, Priya?'), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.worse));
      expect(plan.answers.single, ('visit-1', 'worse'));
      expect(find.text(RxCopy.thanksWorse('Asha Rao')), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.call108));
      expect(f.opened.last, Uri(scheme: 'tel', path: '108'));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.bookEarlier));
      expect(where(f), Routes.doctor);
    });

    testWidgets('CI-02 Better: kept once, a kind word, back to Today', (tester) async {
      final plan = FakePlanService(
        checkins_: const [Checkin(visitId: 'visit-1', doctor: 'Asha Rao')],
      );
      final f = await openCare(
        tester,
        Routes.checkin,
        extra: plan.checkins_.single,
        book: FakeBookService(),
        plan: plan,
      );
      await tapIt(tester, find.bySemanticsLabel(RxCopy.better));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.worse));
      expect(plan.answers, [('visit-1', 'better')]);
      expect(find.text(RxCopy.thanksBetter), findsOneWidget);
      expect(find.bySemanticsLabel(RxCopy.bookEarlier), findsNothing);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.backToday));
      expect(where(f), Routes.today);
    });

    testWidgets('Today: your token today comes first and opens your visit', (tester) async {
      final v = visitNow(VisitStatus.booked);
      final f = await openCare(
        tester,
        Routes.today,
        book: FakeBookService(visits: [v]),
        plan: FakePlanService(
          checkins_: const [Checkin(visitId: 'old', doctor: 'Asha Rao')],
        ),
      );
      expect(find.text('Token 14 · Asha Rao'), findsOneWidget);
      expect(find.text(RxCopy.checkinCard('Asha Rao')), findsNothing);
      await tapIt(tester, find.text('Token 14 · Asha Rao'));
      expect(where(f), Routes.visit);
    });

    testWidgets('Today: a running plan opens your plan', (tester) async {
      final v = visitOf(ashaRao(), indiaTime(0, 10), status: VisitStatus.done, plan: 'signed');
      final running = RunningPlan(
        visitId: 'visit-1',
        signedAt: bookNow,
        doctor: 'Asha Rao',
        items: const [paracetamol, cetirizine],
      );
      final f = await openCare(
        tester,
        Routes.today,
        book: FakeBookService(visits: [v]),
        plan: FakePlanService(running: [running], byVisit: {'visit-1': signedPlan()}),
      );
      expect(find.text(RxCopy.planCard(running)), findsOneWidget);
      expect(find.text('Today: night, as the doctor wrote.'), findsOneWidget);
      await tapIt(tester, find.text(RxCopy.planCard(running)));
      expect(where(f), Routes.plan);
    });

    testWidgets('Today: nothing in your care, no card and no gap', (tester) async {
      await openCare(tester, Routes.today, book: FakeBookService(), plan: FakePlanService());
      expect(find.byType(CareNowCard), findsOneWidget);
      expect(find.text(RxCopy.todayToken), findsNothing);
      expect(find.text(RxCopy.todayPlan), findsNothing);
    });
  });

  group('PD the doctor’s pad', () {
    const brief = Brief(
      visitId: 'visit-1',
      token: 3,
      name: 'Meera Shah',
      age: 34,
      reason: 'Fever since two days, body ache',
      status: 'in_room',
      checkedIn: true,
      allergies: ['Penicillin'],
      conditions: ['Asthma'],
      shared: true,
    );

    testWidgets('P15 the brief: the allergy band, their words, the last visit and the day after; Write', (
      tester,
    ) async {
      final f = await openPro(
        tester,
        Routes.brief,
        extra: 'visit-1',
        pad: FakePadService(
          brief_: Brief(
            visitId: brief.visitId,
            token: 3,
            name: 'Meera Shah',
            age: 34,
            reason: brief.reason,
            status: 'in_room',
            checkedIn: true,
            allergies: brief.allergies,
            conditions: brief.conditions,
            shared: true,
            lastDay: DateTime.utc(2026, 11, 2),
            lastReason: 'Cough',
            lastMedicines: const ['Cetirizine 10 mg'],
            lastCheckin: 'better',
          ),
        ),
      );
      expect(find.text(RxCopy.allergyBand(['Penicillin'])), findsOneWidget);
      expect(find.text(RxCopy.conditions(['Asthma'])), findsOneWidget);
      expect(find.text('“Fever since two days, body ache”'), findsOneWidget);
      expect(find.text('Cetirizine 10 mg'), findsOneWidget);
      expect(find.text(RxCopy.dayAfter('better')), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.write));
      expect(where(f), Routes.pad);
    });

    testWidgets('P15 no allergies shared: it says to ask; first visit says so', (tester) async {
      await openPro(
        tester,
        Routes.brief,
        extra: 'visit-1',
        pad: FakePadService(
          brief_: const Brief(visitId: 'visit-1', token: 3, name: 'Meera Shah', status: 'called'),
        ),
      );
      expect(find.text(RxCopy.noAllergyShared), findsOneWidget);
      expect(find.text(RxCopy.firstVisit), findsOneWidget);
      expect(find.text(RxCopy.noWords), findsOneWidget);
    });

    testWidgets('PD-02 add a medicine: the line the patient will read updates as the doctor goes', (tester) async {
      final pad = FakePadService();
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      expect(find.text(RxCopy.allergyBand(['Penicillin'])), findsOneWidget);
      expect(find.bySemanticsLabel(RxCopy.writeSomething), findsOneWidget);
      await tapIt(tester, find.text(RxCopy.addMedicine));
      // a name is needed
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(find.text(RxCopy.field('name')), findsOneWidget);
      await typeInto(tester, RxCopy.name, 'Cetirizine 10 mg');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.morning));
      final line = const RxItem(name: 'Cetirizine 10 mg', night: true, food: 'after', days: 3).howToRead;
      expect(find.text(line), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.days(5)));
      final five = const RxItem(name: 'Cetirizine 10 mg', night: true, food: 'after', days: 5).howToRead;
      expect(find.text(five), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(pad.rx['visit-1']!.items.single.name, 'Cetirizine 10 mg');
      expect(find.text(five), findsOneWidget);
      expect(find.bySemanticsLabel(RxCopy.checkOnce), findsOneWidget);
    });

    testWidgets('PD-02 when needed: only if is required, then the line reads it', (tester) async {
      final pad = FakePadService();
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      await tapIt(tester, find.text(RxCopy.addMedicine));
      await typeInto(tester, RxCopy.name, 'Paracetamol 650 mg');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.whenNeeded));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(find.text(RxCopy.field('when_needed')), findsOneWidget);
      await typeInto(tester, RxCopy.onlyIf, 'temperature above 100°F');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(pad.rx['visit-1']!.items.single.whenNeeded, 'temperature above 100°F');
      expect(pad.rx['visit-1']!.items.single.needed, isTrue);
    });

    testWidgets('PD-04 a stated allergy word in the name asks; Keep it is noted on the prescription', (tester) async {
      final pad = FakePadService();
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      await tapIt(tester, find.text(RxCopy.addMedicine));
      await typeInto(tester, RxCopy.name, 'Penicillin V 250 mg');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(find.text(RxCopy.allergyWhy('Meera Shah', 'Penicillin', 'Penicillin V 250 mg')), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.keepIt));
      expect(pad.rx['visit-1']!.allergyKept, ['Penicillin V 250 mg']);
      expect(find.text(RxCopy.allergyNoted), findsOneWidget);
    });

    testWidgets('PD-04 Choose another takes the line off', (tester) async {
      final pad = FakePadService();
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      await tapIt(tester, find.text(RxCopy.addMedicine));
      await typeInto(tester, RxCopy.name, 'Penicillin V 250 mg');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.chooseAnother));
      expect(pad.rx['visit-1']!.items, isEmpty);
      expect(pad.calls, contains('removeItem'));
    });

    testWidgets('PD-03 Repeat last copies the doctor’s own lines, each to be checked before the preview', (
      tester,
    ) async {
      final pad = FakePadService(lastLines: const [paracetamol]);
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      await tapIt(tester, find.text(RxCopy.repeatLast));
      expect(find.text(RxCopy.copiedCheck), findsOneWidget);
      expect(find.bySemanticsLabel(RxCopy.checkCopied), findsOneWidget);
      await tapIt(tester, find.text(RxCopy.checkIt));
      expect(pad.rx['visit-1']!.allChecked, isTrue);
      expect(find.bySemanticsLabel(RxCopy.checkOnce), findsOneWidget);
    });

    testWidgets('PD-03 nothing to repeat says so', (tester) async {
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: FakePadService());
      await tapIt(tester, find.text(RxCopy.repeatLast));
      expect(find.text(RxCopy.nothingToRepeat), findsOneWidget);
    });

    testWidgets('P20 tests, advice and come back sooner from the doctor’s own words; see again in a week', (
      tester,
    ) async {
      final pad = FakePadService(
        words_: const DoctorWords(tests: ['CBC'], advice: ['Drink plenty of water'], comeBackIf: ['Trouble breathing']),
      );
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      await tapIt(tester, find.bySemanticsLabel('+ CBC'));
      await tapIt(tester, find.bySemanticsLabel('+ Drink plenty of water'));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.review(7)));
      await typeInto(tester, RxCopy.addSign, 'Fever above 103°F');
      await tapIt(tester, find.text(RxCopy.add).last);
      final rx = pad.rx['visit-1']!;
      expect(rx.tests, ['CBC']);
      expect(rx.advice, ['Drink plenty of water']);
      expect(rx.reviewDays, 7);
      expect(rx.comeBackIf, ['Fever above 103°F']);
      // a chip on the list comes off with a tap
      await tapIt(tester, find.bySemanticsLabel('CBC, remove'));
      expect(pad.rx['visit-1']!.tests, isEmpty);
    });

    testWidgets('PD-05 check it once, sign: the seal, sent; Seen, back to Today', (tester) async {
      final book = FakeBookService(day: [inRoom()]);
      final pad = FakePadService(
        rx: {
          'visit-1': rxOf(items: const [paracetamol]),
        },
      );
      final f = await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad, book: book);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.checkOnce));
      expect(find.byType(RxPaper), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.sign));
      expect(pad.rx['visit-1']!.signed, isTrue);
      expect(find.bySemanticsLabel(RxCopy.sent), findsOneWidget);
      expect(find.text(RxCopy.sentLine(pad.rx['visit-1']!.signedAt!, 'Meera Shah')), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.seenBack));
      expect(book.advanced.single, ('visit-1', VisitStatus.done));
      expect(where(f), Routes.myDay);
    });

    testWidgets('PD-05 a signed prescription opens as it was signed and can’t change', (tester) async {
      final pad = FakePadService(rx: {'visit-1': signedPlan()});
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      expect(find.byType(RxPaper), findsOneWidget);
      expect(find.bySemanticsLabel(RxCopy.sign), findsNothing);
      expect(find.text(RxCopy.edit), findsNothing);
    });

    testWidgets('P24 save as a template, then use it on the next one: its lines come unchecked', (tester) async {
      final pad = FakePadService(
        rx: {
          'visit-1': rxOf(items: const [paracetamol]),
        },
      );
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.checkOnce));
      await tapIt(tester, find.text(RxCopy.saveTemplate));
      await typeInto(tester, RxCopy.templateName, 'Viral fever');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.saveTemplate).last);
      expect(pad.templates_.single.name, 'Viral fever');
      expect(find.text(RxCopy.templateSaved), findsOneWidget);
      // the next patient
      pad.rx['visit-2'] = rxOf(id: 'rx-2', visitId: 'visit-2');
      await openPro(tester, Routes.pad, extra: 'visit-2', pad: pad);
      await tapIt(tester, find.text(RxCopy.useTemplate));
      await tapIt(tester, find.text('Viral fever'));
      expect(pad.rx['visit-2']!.items.single.checked, isFalse);
      expect(find.text(RxCopy.copiedCheck), findsOneWidget);
    });

    testWidgets('PD-01 a visit not open for a prescription says so', (tester) async {
      final pad = FakePadService()..refuseOpen = 'visit_not_open';
      await openPro(tester, Routes.pad, extra: 'visit-1', pad: pad);
      expect(find.text(RxCopy.refused('visit_not_open')), findsOneWidget);
    });

    testWidgets('P5 the doctor’s Today: once they’re in the room, Write prescription; the brief any time today', (
      tester,
    ) async {
      final book = FakeBookService(day: [inRoom()]);
      final f = await openPro(
        tester,
        Routes.myDay,
        book: book,
        pad: FakePadService(brief_: brief),
      );
      expect(find.text(DayCopy.shared), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.pad(null)));
      expect(where(f), Routes.pad);
      f.router.pop();
      await play(tester, 2);
      await tapIt(tester, find.text(DayCopy.brief));
      expect(where(f), Routes.brief);
    });

    testWidgets('P12 the pad: who’s in your room, your templates, signed today; P25 every prescription', (
      tester,
    ) async {
      final pad = FakePadService(
        templates_: const [RxTemplate(id: 't', name: 'Viral fever', medicines: 2, tests: 1, used: 4)],
        history_: [
          RxHistoryRow(
            id: 'h1',
            visitId: 'v1',
            signedAt: bookNow,
            name: 'Meera Shah',
            age: 34,
            opened: true,
            medicines: 2,
          ),
          RxHistoryRow(
            id: 'h2',
            visitId: 'v2',
            signedAt: DateTime.utc(2026, 11, 28, 5),
            name: 'Ravi Patel',
            medicines: 1,
          ),
        ],
      );
      final f = await openPro(
        tester,
        Routes.padHome,
        book: FakeBookService(day: [inRoom(plan: 'draft')]),
        pad: pad,
      );
      expect(find.text('Meera Shah, 34'), findsWidgets);
      expect(find.text(RxCopy.keepWriting), findsOneWidget);
      expect(find.text('Viral fever'), findsOneWidget);
      expect(find.text(RxCopy.opened), findsOneWidget);
      expect(find.text('Ravi Patel'), findsNothing);
      await tapIt(tester, find.text(RxCopy.allPrescriptions));
      expect(where(f), Routes.prescriptions);
      expect(find.text('Ravi Patel'), findsOneWidget);
      expect(find.text(RxCopy.notOpened), findsOneWidget);
    });

    testWidgets('P12 nobody in the room, no templates, nothing signed: each says so', (tester) async {
      await openPro(tester, Routes.padHome, book: FakeBookService(), pad: FakePadService());
      expect(find.text(RxCopy.nobodyInRoom), findsOneWidget);
      expect(find.text(RxCopy.noTemplates), findsOneWidget);
      expect(find.text(RxCopy.noneToday), findsOneWidget);
    });

    testWidgets('the doctor’s home has the pad', (tester) async {
      final f = await openPro(tester, Routes.application, book: FakeBookService(), pad: FakePadService());
      await tapIt(tester, find.text(RxCopy.padTileLine));
      await tapIt(tester, find.text('Open').last);
      expect(where(f), Routes.padHome);
    });
  });
}
