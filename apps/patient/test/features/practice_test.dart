// PR9 · a verified doctor's practice and hours (docs/product/specs/book.md, PR-41–PR-51), from their home. The
// server's own rules are tested in supabase/tests/test_practice.py.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/practice.dart';
import 'package:apnedoctors/features/pro/pro.dart';

import '../support/fonts.dart';
import '../support/harness.dart' show findParagraph;
import '../support/returning_driver.dart';
import '../support/review_driver.dart';

const approved = ProApplication(
  id: 'app-1',
  kind: ProKind.doctor,
  status: ProStatus.approved,
  documents: {ProDoc.certificate, ProDoc.governmentId, ProDoc.selfie},
  details: {
    'full_name': 'Asha Rao',
    'council': 'Gujarat Medical Council',
    'registration_number': 'G-28411',
    'registration_year': '2014',
    'speciality': 'General medicine',
  },
);

Future<void> openHome(WidgetTester tester, FakePracticeService practice, {Size size = const Size(390, 844)}) async {
  await pumpFlow(
    tester,
    initial: Routes.application,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor',
    signedIn: true,
    pro: FakeProService(app: approved),
    practice: practice,
    size: size,
  );
  await play(tester, 2);
}

Future<void> tapThing(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

Future<void> type(WidgetTester tester, String label, String text) async {
  final f = find.bySemanticsLabel(label);
  await tester.ensureVisible(f);
  await tester.enterText(find.descendant(of: f, matching: find.byType(EditableText)), text);
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('the practice and hours are read carefully', () {
      final m = myPracticeFrom({
        'practice': {
          'fee_rupees': 500,
          'clinic_name': 'Rao Clinic',
          'address': '12 Station Road',
          'city': 'Ahmedabad',
          'pincode': '380009',
          'about': null,
          'languages': ['English', 3],
          'visit_minutes': 15,
        },
        'hours': [
          {'weekday': 1, 'starts': '09:00', 'ends': '13:00'},
          {'weekday': 1, 'starts': 'nine', 'ends': '13:00'},
        ],
      });
      expect(m.practice!.languages, ['English']);
      expect(m.practice!.about, isNull);
      expect(m.hours, [const HoursRange(1, 540, 780)]);
      expect(myPracticeFrom(null).ready, isFalse);
      expect(myPracticeFrom({'practice': null, 'hours': []}).practice, isNull);
    });

    test('PR-45 PR-46 hours: quarter hours, one visit long, two a day at most, never overlapping', () {
      expect(hoursProblem(const [HoursRange(1, 540, 780), HoursRange(1, 1020, 1200)], 15), isNull);
      expect(hoursProblem(const [HoursRange(2, 545, 600)], 15), 2);
      expect(hoursProblem(const [HoursRange(3, 540, 550)], 15), 3);
      expect(hoursProblem(const [HoursRange(4, 540, 555)], 30), 4);
      expect(hoursProblem(const [HoursRange(5, 540, 720), HoursRange(5, 690, 780)], 15), 5);
      expect(hoursProblem(const [HoursRange(6, 420, 480), HoursRange(6, 540, 600), HoursRange(6, 660, 720)], 15), 6);
      expect(
        hoursProblem(const [HoursRange(1, 540, 720), HoursRange(1, 720, 780)], 15),
        isNull,
        reason: 'back to back',
      );
      expect(hoursProblem(const [], 15), isNull, reason: 'every day off (PR-47)');
    });

    test('the days and times in words', () {
      HoursRange d(int w) => HoursRange(w, 540, 600);
      expect(openDays([for (var w = 1; w <= 6; w++) d(w)]), 'Mon–Sat');
      expect(openDays([d(1), d(3), d(5)]), 'Mon, Wed, Fri');
      expect(openDays([d(1), d(2), d(4), d(5), d(6)]), 'Mon, Tue, Thu–Sat');
      expect(openDays(const []), 'No days yet');
      expect(
        (clock12(0), clock12(9 * 60 + 30), clock12(12 * 60), clock12(20 * 60 + 45)),
        ('12:00 am', '9:30 am', '12:00 pm', '8:45 pm'),
      );
    });
  });

  group('PR9', () {
    testWidgets('the home says what\'s missing; set up the practice and the hours; back home, the summary', (
      tester,
    ) async {
      final practice = FakePracticeService();
      await openHome(tester, practice);
      expect(find.text(PracticeCopy.notReady), findsOneWidget);
      await tapThing(tester, find.text(PracticeCopy.setUp));
      expect(findParagraph(PracticeCopy.practice), findsOneWidget);

      await type(tester, 'Fee for a visit (₹)', '500');
      await type(tester, 'Clinic name', 'Rao Clinic');
      await type(tester, 'Address', '12 Station Road, Navrangpura');
      await type(tester, 'City', 'Ahmedabad');
      await type(tester, 'PIN code', '380009');
      await tapThing(tester, find.bySemanticsLabel('Hindi'));
      await tapThing(tester, find.bySemanticsLabel('English'));
      await tapThing(tester, find.bySemanticsLabel('20 min'));
      await tapThing(tester, find.text(PracticeCopy.next));
      expect(practice.saved.single.languages, ['English', 'Hindi'], reason: 'in the list\'s own order');
      expect(
        (practice.saved.single.feeRupees, practice.saved.single.visitMinutes, practice.saved.single.about),
        (500, 20, null),
      );

      // PR9 hours: Monday opens at 10 to 1; an evening; the same every weekday
      expect(findParagraph(PracticeCopy.hours), findsOneWidget);
      await tapThing(tester, find.bySemanticsLabel('Monday open'));
      await tapThing(tester, find.text(PracticeCopy.addEvening).first);
      await tapThing(tester, find.text(PracticeCopy.sameEveryWeekday));
      await tapThing(tester, find.text(PracticeCopy.saveHours));
      final week = practice.savedHours.single;
      expect(week.where((h) => h.weekday == 1), const [HoursRange(1, 600, 780), HoursRange(1, 840, 1020)]);
      expect({for (final h in week) h.weekday}, {1, 2, 3, 4, 5, 6}, reason: 'Sunday as it was: closed (PR-48)');

      // back home with the summary
      expect(find.textContaining('₹500 · Rao Clinic, Ahmedabad · Mon–Sat'), findsOneWidget);
    });

    testWidgets('PR-44 opened again: everything as it was left, from the server', (tester) async {
      await openHome(
        tester,
        FakePracticeService(
          mine: const MyPractice(practice: ashaPractice, hours: [HoursRange(1, 540, 780)]),
        ),
      );
      await tapThing(tester, find.text(PracticeCopy.change));
      expect(find.text('Rao Clinic'), findsOneWidget);
      expect(find.text('380009'), findsOneWidget);
      expect(find.bySemanticsLabel('Gujarati'), findsOneWidget);
    });

    testWidgets('PR-42 a field that doesn\'t fit says what to do; nothing is sent; PR-43 a language is needed', (
      tester,
    ) async {
      final practice = FakePracticeService();
      await openHome(tester, practice);
      await tapThing(tester, find.text(PracticeCopy.setUp));
      await type(tester, 'Fee for a visit (₹)', '500');
      await type(tester, 'Clinic name', 'Rao Clinic');
      await type(tester, 'Address', '12 Station Road');
      await type(tester, 'City', 'Ahmedabad');
      await type(tester, 'PIN code', '080009');
      await tapThing(tester, find.text(PracticeCopy.next));
      expect(find.text('A PIN code is 6 digits.'), findsOneWidget);
      expect(find.text(PracticeCopy.pickLanguage), findsOneWidget);
      expect(practice.saved, isEmpty);
    });

    testWidgets('PR-42 the server names a field it refused: said under it', (tester) async {
      final practice = FakePracticeService(
        mine: const MyPractice(practice: ashaPractice),
        refuse: const PracticeRefused('field_invalid', what: 'city'),
      );
      await openHome(tester, practice);
      await tapThing(tester, find.text(PracticeCopy.change));
      await tapThing(tester, find.text(PracticeCopy.next));
      expect(find.text('The city your clinic is in.'), findsOneWidget);
      expect(findParagraph(PracticeCopy.practice), findsOneWidget);
    });

    testWidgets('PR-45 PR-46 the server refuses a day\'s hours: it names the day', (tester) async {
      final practice = FakePracticeService(
        mine: const MyPractice(practice: ashaPractice, hours: [HoursRange(2, 540, 780)]),
        refuseHours: const PracticeRefused('hours_invalid', what: '2'),
      );
      await openHome(tester, practice);
      await tapThing(tester, find.text(PracticeCopy.change));
      await tapThing(tester, find.text(PracticeCopy.next));
      await tapThing(tester, find.text(PracticeCopy.saveHours));
      expect(find.text(PracticeCopy.dayProblem(2, 15)), findsOneWidget);
    });

    testWidgets('PR-49 can\'t reach the server: nothing lost on screen, try again', (tester) async {
      final practice = FakePracticeService(mine: const MyPractice(practice: ashaPractice));
      await openHome(tester, practice);
      await tapThing(tester, find.text(PracticeCopy.change));
      practice.unreachable = true;
      await tapThing(tester, find.text(PracticeCopy.next));
      expect(find.text(PracticeCopy.notSaved), findsOneWidget);
      expect(find.text('Rao Clinic'), findsOneWidget);
    });

    testWidgets('PR-51 a time turns up and down a quarter hour at a time, for a screen reader too', (tester) async {
      final handle = tester.ensureSemantics();
      final practice = FakePracticeService(
        mine: const MyPractice(practice: ashaPractice, hours: [HoursRange(1, 600, 780)]),
      );
      await openHome(tester, practice);
      await tapThing(tester, find.text(PracticeCopy.change));
      await tapThing(tester, find.text(PracticeCopy.next));
      final from = find.bySemanticsLabel('Monday first time, from');
      expect(tester.getSemantics(from).value, '10:00 am');
      tester.semantics.increase(find.semantics.byLabel('Monday first time, from'));
      await tester.pump();
      expect(tester.getSemantics(from).value, '10:15 am');
      handle.dispose();
    });
  });
}
