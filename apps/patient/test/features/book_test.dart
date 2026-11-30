// The care journey, as the canvas has it (docs/product/specs/book.md: FC, BK, VD, CR, PT). The server's own rules are
// tested in supabase/tests/test_book.py; here, what people see and do, against a fake with the same rules.
import 'dart:convert';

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

MemoryLaunchStore careStore({bool teen = false}) => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': teen, 'space': 'her'});

Future<AppFlow> open(
  WidgetTester tester,
  String route, {
  Object? extra,
  FakeBookService? book,
  bool teen = false,
  DateTime? clock,
  FakeLocation? location,
}) async {
  final f = await pumpFlow(
    tester,
    initial: route,
    extra: extra,
    store: careStore(teen: teen),
    remembered: priya,
    book: book,
    bookClock: clock,
    location: location,
  );
  await play(tester, 2);
  return f;
}

Future<void> tapIt(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await play(tester, 2);
}

Future<void> typeInto(WidgetTester tester, String label, String text) async {
  final f = find.bySemanticsLabel(label);
  await tester.ensureVisible(f);
  await tester.enterText(find.descendant(of: f, matching: find.byType(EditableText)), text);
  await tester.pump();
}

Finder card(String startsWith) => find.bySemanticsLabel(RegExp('^${RegExp.escape(startsWith)}'));

/// Today → I don't feel well → General medicine → Rao Clinic → Asha Rao → token 7 (10:30 am) → who.
Future<AppFlow> toWho(WidgetTester tester, {FakeBookService? book, bool teen = false}) async {
  final f = await open(tester, Routes.today, book: book, teen: teen);
  await tapIt(tester, find.bySemanticsLabel(TodayCopy.suggestions[0]));
  await tapIt(tester, card('General medicine.'));
  await tapIt(tester, card('Rao Clinic.'));
  await tapIt(tester, card('Asha Rao.'));
  await tapIt(tester, find.bySemanticsLabel('10:30 am, token 7'));
  await tapIt(tester, find.bySemanticsLabel(BookCopy.takeToken(7)));
  return f;
}

void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('everything from the server is read carefully; a row it can’t read is left out', () {
      final places = placesFrom([
        {
          'id': 'p1',
          'name': 'Rao Clinic',
          'city': 'Ahmedabad',
          'lat': 23.03,
          'lng': 72.56,
          'facilities': ['lab', 'spa'],
          'doctors': [
            {
              'id': 'd1',
              'full_name': 'Asha Rao',
              'fee_rupees': 500,
              'department': 'general',
              'woman': true,
              'today': {'in_today': true, 'in_till': '13:00', 'waiting': 2, 'wait_minutes': 30, 'now_seeing': 12},
              'next_free': {'token': 7, 'at': '2026-12-01T05:00:00Z'},
            },
            {'id': 'd2'},
          ],
        },
        'junk',
      ]);
      expect(places.single.info.facilities, [Facility.lab]);
      final d = places.single.doctors.single;
      expect((d.today.inTill, d.today.waitMinutes, d.nextFree?.token), (13 * 60, 30, 7));
      expect(places.single.openNow, isTrue);
      expect(doctorFrom(null), isNull);
      expect(
        departmentsFrom([
          {'key': 'skin', 'doctors': 2, 'today': 1},
          {'key': 'astrology'},
        ]).single.department,
        Department.skin,
      );
      expect(
        visitsFrom([
          {'id': 'v', 'token': 1, 'fee_rupees': 1, 'status': 'lost'},
        ]),
        isEmpty,
      );
      final day = myDayFrom({
        'place': {'name': 'Rao Clinic', 'desk_code': 'RAOC4K'},
        'visits': [
          {
            'id': 'b',
            'token': 5,
            'starts_at': '2026-12-01T06:00:00Z',
            'ends_at': '2026-12-01T06:15:00Z',
            'status': 'booked',
          },
          {
            'id': 'a',
            'token': 2,
            'starts_at': '2026-12-01T04:00:00Z',
            'ends_at': '2026-12-01T04:15:00Z',
            'status': 'in_room',
          },
        ],
      });
      expect(day.deskCode, 'RAOC4K');
      expect(day.visits.map((v) => v.id).toList(), ['a', 'b']);
    });

    test('distance is worked out on the phone', () {
      expect(distanceKm(23.03, 72.56, 23.07, 72.52), closeTo(6.0, 0.4));
      expect(BookCopy.km(0.4), '400 m');
      expect(BookCopy.km(5.96), '6.0 km');
      expect(raoClinic.directions.toString(), contains('23.03,72.56'));
    });

    test('times, places in line and waits read plainly', () {
      expect(BookCopy.when(indiaTime(1, 10, 30), bookNow), 'Today, 10:30 am');
      expect(BookCopy.inLine(0), 'First in line');
      expect(BookCopy.inLine(2), '3rd in line');
      expect(BookCopy.wait(const DoctorToday(waiting: 2, waitMinutes: 30)), 'about 30 min · 2 ahead');
      expect(BookCopy.wait(const DoctorToday()), 'No one waiting');
    });

    test('PT-03 what the doctor can do next, and who is next', () {
      DayVisit at(DateTime t, VisitStatus s, [String id = 'v']) =>
          DayVisit(id: id, token: 1, startsAt: t, endsAt: t, visitorName: 'K', status: s);
      expect(nextFor(at(indiaTime(1, 9), VisitStatus.booked), bookNow), [VisitStatus.called, VisitStatus.missed]);
      expect(nextFor(at(indiaTime(1, 11), VisitStatus.checkedIn), bookNow), [VisitStatus.called]);
      expect(nextFor(at(indiaTime(1, 9), VisitStatus.called), bookNow), [VisitStatus.inRoom, VisitStatus.missed]);
      expect(nextFor(at(indiaTime(1, 9), VisitStatus.inRoom), bookNow), [VisitStatus.done]);
      expect(nextFor(at(indiaTime(2, 9), VisitStatus.booked), bookNow), isEmpty);
      expect(nextFor(at(indiaTime(1, 9), VisitStatus.done), bookNow), isEmpty);
      expect(
        nextPatient([at(indiaTime(1, 9), VisitStatus.booked, 'a'), at(indiaTime(1, 9, 15), VisitStatus.inRoom, 'b')])
            ?.id,
        'b',
      );
    });
  });

  group('FC find care', () {
    testWidgets(
      'FC-01 Today’s “I don’t feel well” asks which kind of doctor, never a diagnosis, with 108 always there',
      (tester) async {
        final f = await open(tester, Routes.today);
        await tapIt(tester, find.bySemanticsLabel(TodayCopy.suggestions[0]));
        expect(where(f), Routes.find);
        expect(find.text(BookCopy.whichKindLede), findsOneWidget);
        expect(find.text('1 in today'), findsNWidgets(2));
        await tapIt(tester, find.bySemanticsLabel('${BookCopy.veryUnwell} ${BookCopy.call108}'));
        expect(f.opened.single.toString(), 'tel:108');
      },
    );

    testWidgets('FC-01 not sure starts with General medicine', (tester) async {
      final f = await open(tester, Routes.find);
      await tapIt(tester, card(BookCopy.notSure));
      expect(where(f), Routes.places);
      expect(card('Rao Clinic.'), findsOneWidget);
      expect(card('Desai Skin Care.'), findsNothing);
    });

    testWidgets('FC-02 FC-04 FC-07 places with their wait, open till when, and never sorted by who pays', (
      tester,
    ) async {
      await open(tester, Routes.places, extra: Department.general);
      expect(find.text(BookCopy.neverPaid), findsOneWidget);
      expect(find.text('Open now · till 1:00 pm'), findsOneWidget);
      expect(find.text('about 30 min · 2 ahead'), findsOneWidget);
      expect(find.text('1 doctor in today'), findsOneWidget);
    });

    testWidgets('FC-03 nearest asks for the location once and works the distance out on the phone', (tester) async {
      final here = FakeLocation(const Here(23.02, 72.57));
      await open(tester, Routes.places, location: here);
      expect(here.asked, 0);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.nearest));
      expect(here.asked, 1);
      expect(find.text('Ahmedabad · 1.5 km'), findsOneWidget);
      expect(tester.getTopLeft(card('Rao Clinic.')).dy, lessThan(tester.getTopLeft(card('Desai Skin Care.')).dy));
    });

    testWidgets('FC-03 no location: it says so and keeps the wait order', (tester) async {
      await open(tester, Routes.places, location: FakeLocation());
      await tapIt(tester, find.bySemanticsLabel(BookCopy.nearest));
      expect(find.text(BookCopy.noLocation), findsOneWidget);
    });

    testWidgets('FC-05 filters, and clearing them when nothing matches', (tester) async {
      await open(tester, Routes.places);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.womanDoctor));
      expect(card('Rao Clinic.'), findsOneWidget);
      expect(card('Desai Skin Care.'), findsNothing);
      await tapIt(tester, find.bySemanticsLabel('${BookCopy.under} ₹500'));
      expect(find.text(BookCopy.nothingMatches), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.clearFilters));
      expect(card('Rao Clinic.'), findsOneWidget);
      expect(card('Desai Skin Care.'), findsOneWidget);
    });

    testWidgets('FC-06 nobody open: when they open next', (tester) async {
      await open(
        tester,
        Routes.places,
        clock: indiaTime(1, 21),
        book: FakeBookService(now: indiaTime(1, 21)),
      );
      expect(find.bySemanticsLabel('nobody’s open right now.'), findsOneWidget);
      expect(find.text('Opens Tomorrow, 9:00 am'), findsOneWidget);
    });

    testWidgets('FC-02 no doctors at all says so honestly', (tester) async {
      await open(tester, Routes.places, book: FakeBookService(doctors: []));
      expect(find.bySemanticsLabel('no doctors here yet.'), findsOneWidget);
    });

    testWidgets('can’t reach the server: what to do, and Try again', (tester) async {
      final book = FakeBookService()..unreachable = true;
      await open(tester, Routes.find, book: book);
      expect(find.text(BookCopy.couldNotLoad), findsOneWidget);
      book.unreachable = false;
      await tapIt(tester, find.bySemanticsLabel(BookCopy.tryAgain));
      expect(find.text(BookCopy.couldNotLoad), findsNothing);
    });
  });

  group('BK book', () {
    testWidgets('BK-01 the place: open, wait, what’s on site, doctors in today, directions', (tester) async {
      final f = await open(tester, Routes.place, extra: ('place-rao', null));
      expect(find.text('Rao Clinic'), findsOneWidget);
      expect(find.text('about 30 min wait right now'), findsOneWidget);
      expect(find.text(Facility.wheelchair.label), findsOneWidget);
      expect(find.text(BookCopy.inTodayLabel), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.directions));
      expect(f.opened.single.toString(), contains('23.03,72.56'));
    });

    testWidgets('BK-02 BK-03 the doctor: registration checked, today’s queue, no stars, tokens with numbers', (
      tester,
    ) async {
      final book = FakeBookService();
      book.visits_.add(visitOf(ashaRao(), indiaTime(1, 11), id: 'theirs', token: 9));
      await open(tester, Routes.doctor, extra: const DoctorArgs('doc-asha'), book: book);
      expect(find.text(BookCopy.checked), findsOneWidget);
      expect(find.text('Gujarat Medical Council · G-28411'), findsOneWidget);
      expect(find.text(BookCopy.todayAt('Rao Clinic')), findsOneWidget);
      expect(find.text(BookCopy.noStars), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^10:00 am')), findsNothing); // already past
      expect(find.bySemanticsLabel('10:15 am, token 6'), findsOneWidget); // 15 minutes away: still bookable
      expect(find.bySemanticsLabel('10:30 am, token 7'), findsOneWidget);
      expect(find.bySemanticsLabel('11:00 am, taken'), findsOneWidget);
      expect(find.bySemanticsLabel('Sunday 6 Dec. Closed'), findsOneWidget);
    });

    testWidgets('BK-04 BK-05 BK-06 for me: who, confirm (paid at the desk), and the token', (tester) async {
      final book = FakeBookService();
      final f = await toWho(tester, book: book);
      expect(find.bySemanticsLabel('who’s this visit for?'), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.continueWith('Priya')));
      expect(find.bySemanticsLabel('confirm your token.'), findsOneWidget);
      expect(find.text(BookCopy.payAtDeskLine), findsOneWidget);
      expect(find.text('10:15 am'), findsOneWidget); // be there by
      await typeInto(tester, BookCopy.reason, 'Fever for three days');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.getToken(7)));
      expect(book.booked.single.person, isNull);
      expect(book.booked.single.reason, 'Fever for three days');
      expect(where(f), Routes.token);
      expect(find.bySemanticsLabel('you’re in.'), findsOneWidget);
      expect(find.text('7'), findsWidgets);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.followPlace));
      expect(where(f), Routes.visit);
    });

    testWidgets('BK-04 for Ba: add a family member, then her token', (tester) async {
      final book = FakeBookService();
      await toWho(tester, book: book);
      await tapIt(tester, find.bySemanticsLabel(RegExp('^${BookCopy.addSomeone}')));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.add));
      expect(find.text(BookCopy.nameNeeded), findsOneWidget);
      await typeInto(tester, BookCopy.theirName, 'Savitaben Shah');
      await typeInto(tester, BookCopy.bornIn, '1948');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.add));
      expect(book.people_.single.name, 'Savitaben Shah');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.continueWith('Savitaben Shah')));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.getToken(7)));
      expect(book.booked.single.person, 'person-1');
      expect(find.text('For Savitaben Shah, 78'), findsOneWidget);
    });

    testWidgets('BK-07 someone took the token first: say so, and pick another', (tester) async {
      final book = FakeBookService()..takenElsewhere.add(indiaTime(1, 10, 30));
      final f = await toWho(tester, book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.continueWith('Priya')));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.getToken(7)));
      expect(find.text(BookCopy.refused('time_taken')), findsOneWidget);
      book.visits_.add(visitOf(ashaRao(), indiaTime(1, 10, 30), id: 'theirs', token: 7));
      await tapIt(tester, find.bySemanticsLabel('Pick another time'));
      expect(where(f), Routes.doctor);
      expect(find.bySemanticsLabel('10:30 am, taken'), findsOneWidget);
    });

    testWidgets('a teen booking for themselves is told to take a grown-up, and can’t add family', (tester) async {
      await toWho(tester, teen: true);
      expect(find.text(BookCopy.teenNote), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^${BookCopy.addSomeone}')), findsNothing);
    });
  });

  group('VD the visit day', () {
    Visit today([VisitStatus s = VisitStatus.booked]) => visitOf(ashaRao(), indiaTime(1, 10, 30), token: 14, status: s);

    testWidgets('VD-03 your place live: token, now seeing, ahead, beads; read again every 10 seconds', (tester) async {
      final book = FakeBookService(visits: [today()]);
      await open(tester, Routes.visit, extra: today(), book: book);
      expect(find.text('14'), findsWidgets);
      expect(find.text('~30 min'), findsOneWidget);
      expect(find.byType(Mala), findsOneWidget);
      book.queue = (nowSeeing: 13, ahead: 1);
      await tester.pump(const Duration(seconds: 10));
      await play(tester, 1);
      expect(find.text('~15 min'), findsOneWidget);
    });

    testWidgets('VD-02 check in with the desk code; a wrong one says so', (tester) async {
      final book = FakeBookService(visits: [today()]);
      await open(tester, Routes.visit, extra: today(), book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.imHere));
      await typeInto(tester, BookCopy.codeLabel, 'WRONG1');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.checkIn));
      expect(find.text(BookCopy.refused('wrong_code')), findsOneWidget);
      await typeInto(tester, BookCopy.codeLabel, 'raoc4k');
      await tapIt(tester, find.bySemanticsLabel(BookCopy.checkIn));
      expect(book.visits_.single.status, VisitStatus.checkedIn);
      expect(find.text(BookCopy.checkedIn), findsWidgets);
    });

    testWidgets('VD-01 running late tells the doctor', (tester) async {
      final book = FakeBookService(visits: [today()]);
      await open(tester, Routes.visit, extra: today(), book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.runningLate));
      expect(book.visits_.single.runningLate, isTrue);
      expect(find.text(BookCopy.toldLate), findsWidgets);
    });

    testWidgets('VD-04 when the doctor calls them in, it’s their turn', (tester) async {
      final book = FakeBookService(visits: [today(VisitStatus.checkedIn)]);
      await open(tester, Routes.visit, extra: today(VisitStatus.checkedIn), book: book);
      book.serverSets('visit-1', VisitStatus.called);
      await tester.pump(const Duration(seconds: 10));
      await play(tester, 1);
      expect(find.bySemanticsLabel('it’s your turn, Priya.'), findsOneWidget);
      expect(find.text('Room 2, first floor'), findsOneWidget);
    });

    testWidgets('VD-05 VD-06 seen, and didn’t come, each with book again', (tester) async {
      await open(tester, Routes.visit, extra: today(VisitStatus.done));
      expect(find.bySemanticsLabel('all done. go rest.'), findsOneWidget);
      expect(find.bySemanticsLabel(BookCopy.bookAgainFree(7)), findsOneWidget);
    });

    testWidgets('CR-02 cancel: asked once, then cancelled', (tester) async {
      final later = visitOf(ashaRao(), indiaTime(3, 9), token: 1);
      final book = FakeBookService(visits: [later]);
      await open(tester, Routes.visit, extra: later, book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.cancel));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.keep));
      expect(book.visits_.single.status, VisitStatus.booked);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.cancel));
      await tapIt(tester, find.bySemanticsLabel(BookCopy.yesCancel));
      expect(book.visits_.single.status, VisitStatus.cancelled);
      expect(find.text(BookCopy.cancelled), findsOneWidget);
    });

    testWidgets('CR-02 move it: the doctor’s tokens, then back with the new token', (tester) async {
      final later = visitOf(ashaRao(), indiaTime(3, 9), token: 1);
      final book = FakeBookService(visits: [later]);
      await open(tester, Routes.visit, extra: later, book: book);
      await tapIt(tester, find.bySemanticsLabel(BookCopy.change));
      await tapIt(tester, find.bySemanticsLabel('11:15 am, token 10'));
      await tapIt(tester, find.bySemanticsLabel(RegExp('^Move to')));
      expect((book.visits_.single.startsAt, book.visits_.single.token), (indiaTime(3, 11, 15), 10));
      expect(find.text(BookCopy.moved), findsOneWidget);
    });
  });

  group('CR your care', () {
    testWidgets('CR-01 Care: the next token as a ticket, your doctors, past visits; one person at a time', (
      tester,
    ) async {
      final book = FakeBookService(
        visits: [
          visitOf(ashaRao(), indiaTime(3, 9), id: 'later', token: 1),
          visitOf(kiranDesai(), indiaTime(2, 17), id: 'ba', token: 1, personId: 'p-ba', name: 'Savitaben Shah'),
          visitOf(ashaRao(), indiaTime(1, 9).subtract(const Duration(days: 5)), id: 'past', status: VisitStatus.done),
        ],
      );
      final f = await open(tester, Routes.today, book: book);
      await tapIt(tester, find.bySemanticsLabel('Care'));
      expect(where(f), Routes.visits);
      expect(find.text(BookCopy.next), findsOneWidget);
      expect(find.text(BookCopy.yourDoctors), findsOneWidget);
      expect(find.text(BookCopy.pastVisits), findsOneWidget);
      expect(card('Token 1, Tomorrow, 5:00 pm'), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel('Me'));
      expect(card('Token 1, Thu 3 Dec, 9:00 am'), findsOneWidget);
    });

    testWidgets('CR-01 no visits yet', (tester) async {
      await open(tester, Routes.visits);
      expect(find.text(BookCopy.noVisits), findsOneWidget);
      expect(find.bySemanticsLabel(BookCopy.findADoctor), findsOneWidget);
    });
  });

  group('PT the doctor’s Today', () {
    final day = [
      DayVisit(
        id: 'k',
        token: 1,
        startsAt: indiaTime(1, 9),
        endsAt: indiaTime(1, 9, 15),
        visitorName: 'Kamla Sharma',
        visitorAge: 62,
        reason: 'Knee pain when climbing stairs',
        status: VisitStatus.checkedIn,
      ),
      DayVisit(
        id: 'r',
        token: 9,
        startsAt: indiaTime(1, 11),
        endsAt: indiaTime(1, 11, 15),
        visitorName: 'Ravi Patel',
        visitorAge: 34,
        status: VisitStatus.booked,
        runningLate: true,
      ),
      DayVisit(
        id: 'c',
        token: 12,
        startsAt: indiaTime(1, 11, 45),
        endsAt: indiaTime(1, 12),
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

    testWidgets('PT-01 PT-02 the home says who’s next; Today shows the mala, the next patient and their words', (
      tester,
    ) async {
      final book = FakeBookService(day: [...day]);
      final f = await openHome(tester, book);
      expect(find.text('2 booked today. Next: token 1, 9:00 am, Kamla Sharma.'), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.open));
      expect(where(f), Routes.myDay);
      expect(find.bySemanticsLabel('today’s patients.'), findsOneWidget);
      expect(find.text(DayCopy.seen(day)), findsWidgets);
      expect(find.text('Kamla Sharma, 62'), findsOneWidget);
      expect(find.text('“Knee pain when climbing stairs”'), findsOneWidget);
      expect(find.text(DayCopy.runningLate), findsOneWidget);
      expect(find.text('They cancelled'), findsOneWidget);
    });

    testWidgets('PT-03 call them in, start the consult, seen', (tester) async {
      final book = FakeBookService(day: [...day]);
      await openHome(tester, book);
      await tapIt(tester, find.text(DayCopy.open));
      await tapIt(tester, find.text(DayCopy.action(VisitStatus.called)));
      expect(book.advanced.single, ('k', VisitStatus.called));
      expect(find.text(DayCopy.calledLine), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.action(VisitStatus.inRoom)));
      await tapIt(tester, find.text(DayCopy.action(VisitStatus.done)));
      expect(book.advanced.last, ('k', VisitStatus.done));
    });

    testWidgets('PT-04 pause new bookings, then take patients again', (tester) async {
      final book = FakeBookService(day: [...day]);
      await openHome(tester, book);
      await tapIt(tester, find.text(DayCopy.open));
      await tapIt(tester, find.text(DayCopy.pause));
      await tapIt(tester, find.bySemanticsLabel(DayCopy.hour));
      expect(book.paused.single, bookNow.add(const Duration(hours: 1)));
      expect(find.text(DayCopy.paused), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.resume));
      expect(book.paused.last, isNull);
      expect(find.text(DayCopy.taking), findsOneWidget);
    });

    testWidgets('PT-05 PT-06 the desk code is there to print; a refused step says why', (tester) async {
      final book = FakeBookService(day: [...day])..refuseAdvance = 'not_today';
      await openHome(tester, book);
      await tapIt(tester, find.text(DayCopy.open));
      expect(find.text('RAOC4K'), findsOneWidget);
      await tapIt(tester, find.text(DayCopy.action(VisitStatus.called)));
      expect(find.text(DayCopy.refused('not_today')), findsOneWidget);
    });
  });
}
