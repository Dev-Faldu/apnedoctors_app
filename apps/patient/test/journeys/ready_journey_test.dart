// Journeys J-176 … J-179: getting ready for the next visit (READY), the doctor running late (X5) and another place's
// desk code (X7) in the real app, through the production routes, against stand-ins that keep the server's rules
// (FakeBookService). A question is saved for the doctor you're following, as typed, once; crisis words get the numbers
// first; one waiting can be deleted; the doctor's lateness comes from the live queue; a code from another desk says
// whose desk it is.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveVisitDay;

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

/// Today, 10:45 am in India, and tomorrow at the same time: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);
final _tomorrow1045 = DateTime.utc(2026, 12, 2, 5, 15);

Future<AppFlow> _open(
  WidgetTester tester, {
  required FakeBookService book,
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: text,
    book: book,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(TextField).last, words);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  _journey('J-176 from tomorrow’s token: save a question for Asha Rao as typed, once; delete one while it waits', (
    tester,
  ) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _tomorrow1045, token: 8)]);
    final f = await _open(tester, book: book);
    f.router.push('/s/CARE');
    await play(tester, 2);
    await _tap(tester, find.text(BookCopy.readyTitle));
    expect(where(f), '/s/READY');
    await play(tester, 2);
    expect(find.text(BookCopy.readyFor('Asha Rao', 'tomorrow', '10:45 am')), findsOneWidget);
    expect(find.text(BookCopy.yourQuestions('Asha Rao')), findsOneWidget);
    expect(find.text(BookCopy.noQuestions), findsOneWidget);

    // too short is said in words, nothing kept
    await _type(tester, 'ok');
    await _tap(tester, find.text(BookCopy.saveQuestion));
    expect(find.text(BookCopy.questionRefused('field_invalid')), findsOneWidget);
    expect(book.savedQuestions, isEmpty);

    await _type(tester, '  Can I travel to Pune next week?  ');
    await _tap(tester, find.text(BookCopy.saveQuestion));
    await play(tester, 1);
    expect(book.savedQuestions.single.text, 'Can I travel to Pune next week?');
    expect(find.text('“Can I travel to Pune next week?”'), findsOneWidget);
    // the same words again stay one question
    await _type(tester, 'can i travel to pune next week?');
    await _tap(tester, find.text(BookCopy.saveQuestion));
    await play(tester, 1);
    expect(book.savedQuestions, hasLength(1));

    await _tap(tester, find.text(BookCopy.deleteQuestion));
    await play(tester, 1);
    expect(book.savedQuestions, isEmpty);
    expect(find.text(BookCopy.noQuestions), findsOneWidget);
  });

  _journey('J-177 crisis words typed as a question get the numbers first; doses and readings to bring', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _tomorrow1045, token: 8)]);
    final f = await _open(tester, book: book);
    f.router.push('/s/READY');
    await play(tester, 2);
    await _type(tester, 'I want to end my life');
    expect(find.text('Call 14416'), findsOneWidget);
    await _tap(tester, find.text('Call 14416'));
    expect(f.opened.last, Uri(scheme: 'tel', path: '14416'));
    await _tap(tester, find.text(BookCopy.doses));
    expect(where(f), '/s/MD15');
  });

  _journey('J-178 X5: the doctor running late shows on the live place, from the queue; X7: another desk’s code', (
    tester,
  ) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8)])..queue = (nowSeeing: 4, ahead: 4);
    final f = await _open(tester, book: book);
    await _tap(tester, find.text('Your place in line'));
    expect(where(f), '/s/V6');
    await play(tester, 1);
    // four ahead at about 15 min each from 10:00 is 11:00: 15 minutes past 10:45, not late yet
    expect(find.textContaining('is running about'), findsNothing);
    book.queue = (nowSeeing: 2, ahead: 6);
    await play(tester, 4);
    expect(find.text(BookCopy.doctorLate('Asha Rao', 45)), findsOneWidget);
    expect(find.text(BookCopy.doctorLateLine), findsOneWidget);

    // X7: a code from Desai Skin Care's desk says whose it is; nothing changes
    await _tap(tester, find.text(BookCopy.imHere));
    await tester.enterText(find.byType(TextField).last, 'desa-7m');
    await _tap(tester, find.text(BookCopy.checkIn));
    expect(find.text(BookCopy.otherDesk('Desai Skin Care', 'Rao Clinic')), findsOneWidget);
    expect(book.visits_.single.status, VisitStatus.booked);
    // a code that's nobody's stays the plain refusal
    await tester.enterText(find.byType(TextField).last, 'zzzz22');
    await _tap(tester, find.text(BookCopy.checkIn));
    expect(find.text(BookCopy.refused('wrong_code')), findsOneWidget);
  });

  _journey('J-179 READY with no doctor yet says where questions go; both phone sizes at 200%', (tester) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      final f = await _open(tester, book: FakeBookService(), size: size, text: 2);
      f.router.push('/s/READY');
      await play(tester, 2);
      expect(find.text(BookCopy.noDoctors), findsOneWidget);
      await _tap(tester, find.text(BookCopy.findDoctor));
      expect(where(f), '/s/F3');
      expect(tester.takeException(), isNull);
    }
    final book = FakeBookService(visits: [visitOf(ashaRao(), _tomorrow1045, token: 8)]);
    final g = await _open(tester, book: book, size: const Size(360, 640), text: 2);
    g.router.push('/s/READY');
    await play(tester, 2);
    await _type(tester, 'Should I keep taking it with food?');
    await _tap(tester, find.text(BookCopy.saveQuestion));
    await play(tester, 1);
    expect(book.savedQuestions, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
