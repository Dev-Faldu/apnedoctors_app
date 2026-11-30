// Find and book (docs/product/specs/book.md, FB-01–FB-20) and the doctor's day (PR-52–PR-56). The server's own rules
// are tested in supabase/tests/test_book.py; here, what people see and do, against a fake with the same rules.
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/book/book_kit.dart';
import 'package:apnedoctors/features/book/day_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/today/today.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/review_driver.dart';
import 'practice_test.dart' show approved;

const priya = Remembered(first: 'Priya', national: '9876543210');

MemoryLaunchStore bookStore({bool teen = false}) => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': teen, 'space': 'her'});

Future<AppFlow> openToday(WidgetTester tester, {FakeBookService? book, bool teen = false, Size? size}) async {
  final f = await pumpFlow(
    tester,
    initial: Routes.today,
    store: bookStore(teen: teen),
    remembered: priya,
    book: book,
    size: size ?? const Size(390, 844),
  );
  await play(tester, 2);
  return f;
}

Future<AppFlow> openFind(WidgetTester tester, {FakeBookService? book, bool teen = false}) async {
  final f = await openToday(tester, book: book, teen: teen);
  await tapIt(tester, find.bySemanticsLabel(TodayCopy.suggestions[1]));
  return f;
}

Future<void> tapIt(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

Future<void> typeInto(WidgetTester tester, String label, String text) async {
  final f = find.bySemanticsLabel(label);
  await tester.ensureVisible(f);
  await tester.enterText(find.descendant(of: f, matching: find.byType(EditableText)), text);
  await tester.pump();
}

Finder card(String startsWith) => find.bySemanticsLabel(RegExp('^${RegExp.escape(startsWith)}'));

/// Today → find → Asha's page → 10:30 am today → the booking screen.
Future<AppFlow> openBooking(WidgetTester tester, {FakeBookService? book, bool teen = false}) async {
  final f = await openFind(tester, book: book, teen: teen);
  await tapIt(tester, card('Asha Rao.'));
  await tapIt(tester, find.bySemanticsLabel('10:30 am'));
  await tapIt(tester, find.bySemanticsLabel(BookCopy.bookAt(indiaTime(1, 10, 30), bookNow)));
  return f;
}

void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('everything from the server is read carefully; a row it can’t read is left out', () {
      final found = foundFrom([
        {
          'id': 'd1',
          'full_name': 'Asha Rao',
          'speciality': null,
          'clinic_name': 'Rao Clinic',
          'city': 'Ahmedabad',
          'fee_rupees': 500,
          'languages': ['Hindi', 4],
          'online': true,
          'next_free': '2026-12-01T05:00:00+00:00',
        },
        {'id': 'd2', 'full_name': 'No Fee'},
        'junk',
      ]);
      expect(found.length, 1);
      expect(found.single.languages, ['Hindi']);
      expect(found.single.nextFree, DateTime.utc(2026, 12, 1, 5));
      expect(found.single.speciality, isNull);
      expect(doctorFrom(null), isNull);
      expect(doctorFrom({'id': 'x', 'full_name': 'Y', 'practice': null}), isNull);
      expect(timesFrom(['2026-12-01T06:00:00Z', 'nope', '2026-12-01T05:30:00Z']), [
        DateTime.utc(2026, 12, 1, 5, 30),
        DateTime.utc(2026, 12, 1, 6),
      ]);
      expect(
        visitsFrom([
          {'id': 'v', 'fee_rupees': 1, 'status': 'lost'},
        ]),
        isEmpty,
      );
      expect(
        dayFrom([
          {'id': 'b', 'starts_at': '2026-12-01T06:00:00Z', 'ends_at': '2026-12-01T06:15:00Z', 'status': 'booked'},
          {'id': 'a', 'starts_at': '2026-12-01T04:00:00Z', 'ends_at': '2026-12-01T04:15:00Z', 'status': 'done'},
        ]).map((v) => v.id),
        ['a', 'b'],
      );
    });

    test('times and days read in India time', () {
      expect(BookCopy.when(indiaTime(1, 10, 30), bookNow), 'Today, 10:30 am');
      expect(BookCopy.when(indiaTime(2, 17), bookNow), 'Tomorrow, 5:00 pm');
      expect(BookCopy.when(indiaTime(3, 0, 15), bookNow), 'Thu 3 Dec, 12:15 am');
      // 11:45 pm on 1 December in India is still the 1st, though it's the 1st at 6:15 pm in UTC
      expect(BookCopy.day(indiaTime(1, 23, 45), bookNow), 'Today');
      expect(dayKey(istDay(indiaTime(2, 0, 10))), '2026-12-02');
      expect(BookCopy.fee(0), 'Free');
      expect(BookCopy.nextFree(null, bookNow), 'No free times in the next 2 weeks');
    });

    test('PR-53 PR-54 what can be marked, and when', () {
      DayVisit at(DateTime t, VisitStatus s) => DayVisit(id: 'v', startsAt: t, endsAt: t, visitorName: 'K', status: s);
      expect(marksFor(at(indiaTime(1, 9), VisitStatus.booked), bookNow), [VisitStatus.arrived, VisitStatus.missed]);
      expect(marksFor(at(indiaTime(1, 11), VisitStatus.booked), bookNow), [VisitStatus.arrived]);
      expect(marksFor(at(indiaTime(2, 9), VisitStatus.booked), bookNow), isEmpty);
      expect(marksFor(at(indiaTime(1, 9), VisitStatus.arrived), bookNow), [VisitStatus.done]);
      expect(marksFor(at(indiaTime(1, 9), VisitStatus.missed), bookNow), [VisitStatus.arrived]);
      expect(marksFor(at(indiaTime(1, 9), VisitStatus.done), bookNow), isEmpty);
      expect(marksFor(at(indiaTime(1, 9), VisitStatus.cancelled), bookNow), isEmpty);
      // yesterday's visit that nobody marked can still be marked "didn't come"
      expect(marksFor(at(indiaTime(1, 9).subtract(const Duration(days: 1)), VisitStatus.booked), bookNow), [
        VisitStatus.missed,
      ]);
    });

    test('a doctor’s round shows their initials, without the Dr', () {
      expect(DoctorRound.initialsOf('Dr. Asha Rao'), 'AR');
      expect(DoctorRound.initialsOf('kiranDoc'), 'K');
      expect(DoctorRound.initialsOf('  '), '');
    });
  });

  group('FB1 find a doctor', () {
    testWidgets('FB-01 FB-03 Today’s “Find me the right doctor” opens verified doctors, the soonest free first', (
      tester,
    ) async {
      final f = await openFind(tester);
      expect(where(f), Routes.find);
      expect(find.text(BookCopy.findLede), findsOneWidget);
      final ashaDoc = tester.getTopLeft(card('Asha Rao.'));
      final kiranDoc = tester.getTopLeft(card('Kiran Desai.'));
      expect(ashaDoc.dy, lessThan(kiranDoc.dy));
      expect(find.text('Next free: Today, 10:30 am'), findsOneWidget);
      expect(find.text('Next free: Today, 5:00 pm'), findsOneWidget);
      // Kiran is here now
      expect(find.text(BookCopy.hereNow), findsOneWidget);
    });

    testWidgets('FB-02 search by speciality, and pick a city', (tester) async {
      final book = FakeBookService();
      await openFind(tester, book: book);
      await typeInto(tester, BookCopy.search, 'skin');
      await play(tester, 2);
      expect(card('Kiran Desai.'), findsOneWidget);
      expect(card('Asha Rao.'), findsNothing);
      await typeInto(tester, BookCopy.search, 'heart');
      await play(tester, 2);
      expect(find.text(BookCopy.noMatch), findsOneWidget);
      await typeInto(tester, BookCopy.search, '');
      await play(tester, 2);
      await tapIt(tester, find.bySemanticsLabel('Ahmedabad'));
      expect(book.finds.last, (null, 'Ahmedabad'));
      expect(card('Asha Rao.'), findsOneWidget);
      expect(card('Kiran Desai.'), findsNothing);
    });

    testWidgets('FB-01 no verified doctors yet says so honestly', (tester) async {
      await openFind(tester, book: FakeBookService(doctors: []));
      expect(find.bySemanticsLabel('no doctors yet.'), findsOneWidget);
      expect(find.text(BookCopy.noneYetWhy), findsOneWidget);
    });

    testWidgets('can’t reach the server: what to do, and Try again', (tester) async {
      final book = FakeBookService()..unreachable = true;
      await openFind(tester, book: book);
      expect(find.text(BookCopy.couldNotLoad), findsOneWidget);
      book.unreachable = false;
      await tapIt(tester, find.bySemanticsLabel(BookCopy.tryAgain));
      expect(card('Asha Rao.'), findsOneWidget);
    });
  });

  group('FB2 the doctor', () {
    testWidgets('FB-05 who they are, as verified; their practice and week; the soonest free day open', (tester) async {
      await openFind(tester);
      await tapIt(tester, card('Asha Rao.'));
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.text(BookCopy.verified), findsOneWidget);
      expect(find.text('Registered with Gujarat Medical Council · G-28411'), findsOneWidget);
      expect(find.text('Rao Clinic'), findsOneWidget);
      expect(find.text(BookCopy.visitLength(15)), findsOneWidget);
      // the times of today, from 30 minutes on
      expect(find.bySemanticsLabel('10:15 am'), findsNothing);
      expect(find.bySemanticsLabel('10:30 am'), findsOneWidget);
      expect(find.bySemanticsLabel('12:45 pm'), findsOneWidget);
      // Sunday they're closed: the chip can't be picked and the week says so
      expect(find.bySemanticsLabel('Sunday 6 Dec. Closed'), findsOneWidget);
      expect(find.text(BookCopy.closed), findsOneWidget);
      // nothing picked yet
      final pick = tester.getSemantics(find.bySemanticsLabel(BookCopy.pickATime));
      expect(pick.flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('FB-07 another day shows its own times', (tester) async {
      await openFind(tester);
      await tapIt(tester, card('Asha Rao.'));
      await tapIt(tester, find.bySemanticsLabel('Wednesday 2 Dec'));
      expect(find.bySemanticsLabel('9:00 am'), findsOneWidget);
      expect(find.bySemanticsLabel('12:45 pm'), findsOneWidget);
    });

    testWidgets('FB-06 a doctor who can’t be booked says so', (tester) async {
      await pumpFlow(tester, initial: Routes.doctor, extra: const DoctorArgs('gone'), signedIn: true);
      await play(tester, 2);
      expect(find.text(BookCopy.gone), findsOneWidget);
    });
  });

  group('FB3 FB4 book and booked', () {
    testWidgets('FB-11 for me: booked, with the ticket, what’s paid where, and nothing paid in the app', (
      tester,
    ) async {
      final book = FakeBookService();
      final f = await openBooking(tester, book: book);
      expect(find.bySemanticsLabel('who’s visiting?'), findsOneWidget);
      expect(find.text(BookCopy.feeLine(500)), findsOneWidget);
      await typeInto(tester, BookCopy.reason, 'Fever for three days');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.book));
      expect(book.booked.single.self, isTrue);
      expect(book.booked.single.at, indiaTime(1, 10, 30));
      expect(book.booked.single.reason, 'Fever for three days');
      expect(where(f), Routes.booked);
      expect(find.bySemanticsLabel('you’re booked.'), findsOneWidget);
      expect(find.text('10:30 am'), findsOneWidget);
      expect(find.text(BookCopy.forWhom(book.visits_.single)), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.yourVisits));
      expect(where(f), Routes.visits);
      expect(card('Today, 10:30 am. Asha Rao'), findsOneWidget);
    });

    testWidgets('FB-14 for someone else: their name and age are needed before anything is sent', (tester) async {
      final book = FakeBookService();
      await openBooking(tester, book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.someoneElse));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.book));
      expect(book.booked, isEmpty);
      expect(find.text(BookCopy.nameNeeded), findsOneWidget);
      expect(find.text(BookCopy.ageNeeded), findsOneWidget);
      await typeInto(tester, BookCopy.theirName, 'Kamla Sharma');
      await typeInto(tester, BookCopy.theirAge, '62');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.book));
      expect(book.booked.single.name, 'Kamla Sharma');
      expect(book.booked.single.age, 62);
      expect(find.text('For Kamla Sharma, 62'), findsOneWidget);
    });

    testWidgets('FB-12 someone took the time first: say so, and pick another (it’s gone from the list)', (
      tester,
    ) async {
      final book = FakeBookService()..takenElsewhere.add(indiaTime(1, 10, 30));
      final f = await openBooking(tester, book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.book));
      expect(find.text(BookCopy.refused('time_taken')), findsOneWidget);
      // someone else's visit now holds it
      book.visits_.add(visitOf(ashaDoc, indiaTime(1, 10, 30), id: 'theirs'));
      await tapIt(tester, find.bySemanticsLabel('Pick another time'));
      expect(where(f), Routes.doctor);
      expect(find.bySemanticsLabel('10:30 am'), findsNothing);
      expect(find.bySemanticsLabel('10:45 am'), findsOneWidget);
    });

    testWidgets('FB-15 the server’s other refusals say what to do next', (tester) async {
      final book = FakeBookService()..refuse = const BookRefused('too_many');
      await openBooking(tester, book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.book));
      expect(find.text(BookCopy.refused('too_many')), findsOneWidget);
      book.unreachable = true;
      await tapIt(tester, find.bySemanticsLabel(BookCopy.book));
      expect(find.text(BookCopy.refused('failed')), findsOneWidget);
    });

    testWidgets('a teen booking for themselves is told to take a grown-up', (tester) async {
      await openBooking(tester, teen: true);
      expect(find.text(BookCopy.teenNote), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.someoneElse));
      expect(find.text(BookCopy.teenNote), findsNothing);
    });
  });

  group('FB5 your visits', () {
    testWidgets('FB-17 Care opens your visits: coming up first, then earlier; none says how to start', (tester) async {
      final book = FakeBookService(
        visits: [
          visitOf(ashaDoc, indiaTime(3, 9), id: 'later'),
          visitOf(kiranDoc, indiaTime(2, 17), id: 'sooner'),
          visitOf(ashaDoc, indiaTime(1, 9).subtract(const Duration(days: 5)), id: 'past', status: VisitStatus.done),
        ],
      );
      final f = await openToday(tester, book: book);
      await tapIt(tester, find.bySemanticsLabel('Care'));
      expect(where(f), Routes.visits);
      final sooner = tester.getTopLeft(card('Tomorrow, 5:00 pm. Kiran Desai'));
      final later = tester.getTopLeft(card('Thu 3 Dec, 9:00 am. Asha Rao'));
      final past = tester.getTopLeft(card('Thu 26 Nov, 9:00 am. Asha Rao'));
      expect(sooner.dy, lessThan(later.dy));
      expect(later.dy, lessThan(past.dy));
      expect(find.text(BookCopy.comingUp), findsOneWidget);
      expect(find.text(BookCopy.earlier), findsOneWidget);
    });

    testWidgets('FB-17 no visits yet', (tester) async {
      await pumpFlow(tester, initial: Routes.visits, signedIn: true, book: FakeBookService());
      await play(tester, 2);
      expect(find.text(BookCopy.noVisits), findsOneWidget);
      expect(find.bySemanticsLabel(BookCopy.findADoctor), findsOneWidget);
    });

    testWidgets('FB-18 cancel a visit: asked once, then cancelled, and it can’t be changed any more', (tester) async {
      final book = FakeBookService(visits: [visitOf(ashaDoc, indiaTime(2, 9))]);
      await pumpFlow(tester, initial: Routes.visits, signedIn: true, book: book);
      await play(tester, 2);
      await tapIt(tester, card('Tomorrow, 9:00 am. Asha Rao'));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.cancel));
      expect(find.bySemanticsLabel('cancel this visit?'), findsWidgets);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.keep));
      expect(book.visits_.single.status, VisitStatus.booked);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.cancel));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.yesCancel));
      expect(book.visits_.single.status, VisitStatus.cancelled);
      expect(find.text(BookCopy.cancelled), findsOneWidget);
      expect(find.bySemanticsLabel(BookCopy.change), findsNothing);
      expect(find.bySemanticsLabel(BookCopy.cancel), findsNothing);
    });

    testWidgets('FB-19 change the time: the doctor’s free times, then back with the new time', (tester) async {
      final book = FakeBookService(visits: [visitOf(ashaDoc, indiaTime(2, 9))]);
      await pumpFlow(tester, initial: Routes.visits, signedIn: true, book: book);
      await play(tester, 2);
      await tapIt(tester, card('Tomorrow, 9:00 am. Asha Rao'));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.change));
      // it opens on the visit's own day; its time is the visit's, so it isn't free
      expect(find.bySemanticsLabel('9:00 am'), findsNothing);
      await tapIt(tester, find.bySemanticsLabel('11:15 am'));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.moveTo(indiaTime(2, 11, 15), bookNow)));
      expect(book.visits_.single.startsAt, indiaTime(2, 11, 15));
      expect(find.text(BookCopy.moved), findsOneWidget);
      expect(find.text('11:15 am'), findsOneWidget);
    });

    testWidgets('FB-20 a visit the doctor cancelled says so', (tester) async {
      final book = FakeBookService(
        visits: [visitOf(ashaDoc, indiaTime(2, 9), status: VisitStatus.cancelled, cancelledBy: 'doctor')],
      );
      await pumpFlow(tester, initial: Routes.visits, signedIn: true, book: book);
      await play(tester, 2);
      await tapIt(tester, card('Tomorrow, 9:00 am. Asha Rao. Rao Clinic. Cancelled by the doctor'));
      expect(find.text(BookCopy.doctorCancelled), findsOneWidget);
      expect(find.bySemanticsLabel(BookCopy.change), findsNothing);
    });
  });

  group('PR10 the doctor’s day', () {
    final today = [
      DayVisit(
        id: 'k',
        startsAt: indiaTime(1, 9),
        endsAt: indiaTime(1, 9, 15),
        visitorName: 'Kamla Sharma',
        visitorAge: 62,
        reason: 'Knee pain when climbing stairs',
        status: VisitStatus.booked,
      ),
      DayVisit(
        id: 'r',
        startsAt: indiaTime(1, 11),
        endsAt: indiaTime(1, 11, 15),
        visitorName: 'Ravi Patel',
        visitorAge: 34,
        status: VisitStatus.booked,
      ),
      DayVisit(
        id: 'c',
        startsAt: indiaTime(1, 12),
        endsAt: indiaTime(1, 12, 15),
        visitorName: 'Neha Shah',
        status: VisitStatus.cancelled,
        cancelledBy: 'patient',
      ),
    ];

    Future<AppFlow> openHome(WidgetTester tester, FakeBookService book) async {
      final f = await pumpFlow(
        tester,
        initial: Routes.application,
        store: MemoryLaunchStore()
          ..openedBefore = true
          ..proKind = 'doctor',
        signedIn: true,
        pro: FakeProService(app: approved),
        practice: FakePracticeService(),
        book: book,
      );
      await play(tester, 2);
      return f;
    }

    testWidgets('PR-52 the home says how many today and who’s next; the day lists them with their words', (
      tester,
    ) async {
      final book = FakeBookService(day: [...today]);
      final f = await openHome(tester, book);
      expect(find.text(DayCopy.tile), findsOneWidget);
      expect(find.text('2 booked today. Next: 11:00 am, Ravi Patel.'), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.open));
      expect(where(f), Routes.myDay);
      expect(find.bySemanticsLabel('today’s patients.'), findsOneWidget);
      expect(find.text('Kamla Sharma, 62'), findsOneWidget);
      expect(find.text('“Knee pain when climbing stairs”'), findsOneWidget);
      expect(find.text('They cancelled'), findsOneWidget);
    });

    testWidgets('PR-53 PR-54 here, then seen; didn’t come only once its time has come', (tester) async {
      final book = FakeBookService(day: [...today]);
      await openHome(tester, book);
      await tapIt(tester, find.text(DayCopy.open));
      // Kamla's 9:00 has started: here or didn't come; Ravi's 11:00 hasn't: only here
      expect(find.text(DayCopy.mark(VisitStatus.missed)), findsOneWidget);
      expect(find.text(DayCopy.mark(VisitStatus.arrived)), findsNWidgets(2));
      await tapIt(tester, find.text(DayCopy.mark(VisitStatus.arrived)).first);
      expect(book.marked.single, ('k', VisitStatus.arrived));
      expect(find.text('Here'), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.mark(VisitStatus.done)));
      expect(book.marked.last, ('k', VisitStatus.done));
      expect(find.text('Seen'), findsOneWidget);
    });

    testWidgets('PR-55 a refused mark says why; another day shows its own visits', (tester) async {
      final book = FakeBookService(day: [...today])..refuseMark = 'not_today';
      await openHome(tester, book);
      await tapIt(tester, find.text(DayCopy.open));
      await tapIt(tester, find.text(DayCopy.mark(VisitStatus.arrived)).first);
      expect(find.text(DayCopy.refused('not_today')), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel('Tomorrow'));
      expect(find.bySemanticsLabel('tomorrow’s patients.'), findsOneWidget);
      expect(find.text(DayCopy.none), findsOneWidget);
    });
  });
}
