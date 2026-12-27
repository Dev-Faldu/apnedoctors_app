// Edge cases on the place, the doctor and your live place (deep 03, F2, F5, V6; the server's side is
// supabase/tests/test_queue_notes.py): F2-01 a doctor who hasn't started yet says when they start, never a wait;
// F2-02 a paused doctor says so on the place page too; F5-01 nobody free in the 14 days that can be booked says so once,
// with others like them; V6-01 the doctor stepped out: your place stays and the clock waits; V6-02 an emergency came
// in: times moved, never who or why; F12-01 cancelling says nothing was paid in the app; F12-02 the doctor's own cancel
// says sorry. And the doctor tells everyone waiting from their day (P5).
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/live.dart' show LiveWorld;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome, TodayLiveWords;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro2_the_day.dart' show LiveDayWords;

import '../journeys/pro_journey_test.dart' show doctorStore, tuesdayTokens;
import '../support/returning_driver.dart';
import '../support/review_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _case(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(_tuesday(), () => body(tester)));

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

Future<AppFlow> _today(WidgetTester tester, FakeBookService book) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    book: book,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(find.byType(TodayHome), findsOneWidget);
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

/// Today → which kind → places → the place (F2).
Future<void> _toPlace(WidgetTester tester, AppFlow f, String kind, String place) async {
  await _tap(tester, find.text(TodayLiveWords.findDoctor));
  await play(tester, 1);
  await _tap(tester, find.text(kind));
  await play(tester, 1);
  await _tap(tester, find.text(place));
  await play(tester, 1);
  expect(where(f), '/s/F2');
}

/// 10:45 am today in India: token 8 with Asha Rao.
final _today1045 = DateTime.utc(2026, 12, 1, 5, 15);

void main() {
  test('F2-01 V6-01 V6-02 the note and the start time read as the server sends them', () {
    expect(queueNoteFrom({'note': 'stepped_out', 'at': '2026-12-01T05:40:00Z'})?.kind, QueueNoteKind.steppedOut);
    expect(queueNoteFrom({'note': 'emergency', 'at': '2026-12-01T05:40:00Z'})?.kind, QueueNoteKind.emergency);
    expect(queueNoteFrom({'note': 'lunch', 'at': '2026-12-01T05:40:00Z'}), isNull, reason: 'only the two notes');
    expect(queueNoteFrom({'note': 'emergency'}), isNull, reason: 'never without when');
    expect(queueNoteFrom(null), isNull);
    // 9:00 in India is 3:30 UTC: before it, not started; after it or once someone's seen, started
    const t = DoctorToday(inToday: true, inFrom: 9 * 60, inTill: 13 * 60);
    expect(t.notStarted(DateTime.utc(2026, 12, 1, 3, 0)), isTrue);
    expect(t.notStarted(DateTime.utc(2026, 12, 1, 3, 30)), isFalse);
    expect(const DoctorToday(nowSeeing: 1, inFrom: 9 * 60).notStarted(DateTime.utc(2026, 12, 1, 3, 0)), isFalse);
    expect(const DoctorToday().notStarted(DateTime.utc(2026, 12, 1, 3, 0)), isFalse, reason: 'closed today');
    expect(BookCopy.startsAt(9 * 60), 'Starts at 9:00 am');
    expect(BookCopy.fullyBooked(DateTime.utc(2026, 12, 1, 4, 30)), 'No free tokens till 14 Dec');
  });

  _case('F2-01 a doctor whose day hasn’t started says when it starts, never a wait', (tester) async {
    final f = await _today(tester, FakeBookService());
    await _toPlace(tester, f, 'Skin', 'Desai Skin Care');
    // Kiran Desai sees people from 5:00 pm; at 10:00 am nobody's been seen
    expect(find.textContaining(BookCopy.startsAt(17 * 60)), findsOneWidget);
    expect(find.textContaining('Kiran Desai'), findsWidgets);
    await _tap(tester, find.text('Kiran Desai'));
    await play(tester, 1);
    expect(where(f), '/s/F5');
    expect(find.text(BookCopy.startsAt(17 * 60)), findsOneWidget);
  });

  _case('F2-02 a paused doctor says so on the place page too', (tester) async {
    final book = FakeBookService();
    book.doctors.first.pausedUntil = DateTime.utc(2026, 12, 1, 18, 15);
    final f = await _today(tester, book);
    await _toPlace(tester, f, 'General medicine', 'Rao Clinic');
    expect(find.textContaining(BookCopy.backAt(DateTime.utc(2026, 12, 1, 18, 15), clock.now())), findsWidgets);
  });

  _case('F5-01 nobody free in 14 days: said once, with others like them', (tester) async {
    final book = FakeBookService()..full.add('doc-asha');
    final f = await _today(tester, book);
    await _toPlace(tester, f, 'General medicine', 'Rao Clinic');
    await _tap(tester, find.text('Asha Rao'));
    await play(tester, 1);
    expect(where(f), '/s/F5');
    expect(find.text(BookCopy.fullyBooked(clock.now())), findsOneWidget);
    await _tap(tester, find.text(BookCopy.findOthers));
    await play(tester, 1);
    expect(where(f), '/s/F1-list');
    expect(LiveWorld.read(tester.element(find.byType(Scrollable).first))?.book?.department, Department.general);
  });

  _case('V6-01 the doctor stepped out: your place stays, the clock waits', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8)])..queue = (nowSeeing: 6, ahead: 1);
    book.note = QueueNote(QueueNoteKind.steppedOut, DateTime.utc(2026, 12, 1, 4, 10));
    final f = await _today(tester, book);
    await _tap(tester, find.text('Your place in line'));
    await play(tester, 2);
    expect(where(f), '/s/V6');
    expect(find.text(BookCopy.steppedOutTitle), findsOneWidget);
    expect(find.text(BookCopy.steppedOut('Asha Rao', DateTime.utc(2026, 12, 1, 4, 10))), findsOneWidget);
    expect(find.text('Asha Rao stepped out at 9:40 am'), findsOneWidget);
    expect(find.text(BookCopy.steppedOutLine), findsOneWidget);
    expect(find.textContaining('Your turn about'), findsNothing, reason: 'no countdown while they’re away');
    expect(find.textContaining('About '), findsNothing);
    expect(find.text('1 ahead of you'), findsOneWidget, reason: 'your place stays');
  });

  _case('V6-02 an emergency came in: times moved, never who or why', (tester) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8)])..queue = (nowSeeing: 6, ahead: 1);
    book.note = QueueNote(QueueNoteKind.emergency, DateTime.utc(2026, 12, 1, 4, 20));
    await _today(tester, book);
    await _tap(tester, find.text('Your place in line'));
    await play(tester, 2);
    expect(find.text(BookCopy.emergency), findsOneWidget);
    expect(find.text(BookCopy.emergencyLine), findsOneWidget);
    expect(find.textContaining('Your turn about'), findsOneWidget, reason: 'the clock goes on, from the queue’s pace');
  });

  _case('F12-01 cancelling says nothing was paid in the app; F12-02 the doctor’s own cancel says sorry', (
    tester,
  ) async {
    final book = FakeBookService(visits: [visitOf(ashaRao(), _today1045, token: 8)])..queue = (nowSeeing: 6, ahead: 1);
    await _today(tester, book);
    await _tap(tester, find.text('Your place in line'));
    await play(tester, 2);
    await _tap(tester, find.text(BookCopy.cancel));
    await play(tester, 1);
    expect(find.text(BookCopy.cancelNothingPaid), findsOneWidget);
    expect(BookCopy.doctorCancelled, startsWith('Sorry, the doctor had to cancel'));
    expect(BookCopy.doctorCancelled, contains('nothing to refund'));
  });

  _case('V6-01 V6-02 the doctor tells everyone waiting from their day, and takes it back', (tester) async {
    final book = FakeBookService(day: tuesdayTokens(), now: bookNow);
    final f = await pumpFlow(
      tester,
      restore: true,
      signedIn: true,
      store: doctorStore(),
      porcelainHome: true,
      pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
      doctor: FakeDoctorService(),
      book: book,
    );
    await play(tester, 2);
    await _tap(tester, find.text(LiveProWords.yesGo));
    await play(tester, 2);
    expect(where(f), '/s/P5');
    await _tap(tester, find.text(LiveDayWords.steppedOut));
    await play(tester, 1);
    expect(book.notes, [QueueNoteKind.steppedOut]);
    expect(find.text(LiveDayWords.steppedOutOn('10:00 am')), findsOneWidget);
    await _tap(tester, find.text(LiveDayWords.steppedOut));
    await play(tester, 1);
    expect(book.notes, [QueueNoteKind.steppedOut, null], reason: 'back');
    await _tap(tester, find.text(LiveDayWords.emergency));
    await play(tester, 1);
    expect(book.notes.last, QueueNoteKind.emergency);
    expect(find.text(LiveDayWords.emergencyOn('10:00 am')), findsOneWidget);
  });
}
