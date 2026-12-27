// Journeys J-18 … J-24: the real Today and booking a token, through the production routes, against stand-ins that keep
// the server's rules (FakeMedsService, FakeBookService). Today reads the account and ranks it (TODAY-01 … TODAY-05,
// AG-21); a dose marked on Today is kept on the account, with Undo; a token is booked on the live service once (F3 → F8),
// paid at the desk, and lands on Today.
import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome, TodayLiveWords;

import '../support/returning_driver.dart';

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(_tuesday(), () => body(tester)));

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

Future<AppFlow> _today(
  WidgetTester tester, {
  FakeMedsService? meds,
  FakeBookService? book,
  FakeLocation? location,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    meds: meds ?? FakeMedsService(),
    book: book ?? FakeBookService(),
    location: location,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  expect(find.byType(TodayHome), findsOneWidget);
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  // below the fold on a small phone at large text, a lazy list hasn't built it yet: scroll down to it as a person would
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Today's medicines read slowly: the brief waits as a skeleton, never as "nothing needs you".
class _SlowMeds extends FakeMedsService {
  _SlowMeds({super.medicines});
  final gate = Completer<void>();

  @override
  Future<MedsView> view({String? personId}) async {
    await gate.future;
    return super.view(personId: personId);
  }
}

void main() {
  _journey('J-18 Today reads her account: the dose her doctor wrote, marked taken for real, with Undo; Later too', (
    tester,
  ) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem)]);
    final f = await _today(tester, meds: meds);
    expect(find.text('Good morning, Priya'), findsOneWidget);
    expect(find.text('Your morning dose'), findsOneWidget, reason: 'breakfast’s ORS, from Asha Rao’s plan');
    expect(find.textContaining('1 sachet, as Asha Rao wrote'), findsOneWidget);
    expect(
      find.textContaining('ORS'),
      findsNothing,
      reason: 'Today’s card names the amount and the doctor, not the pack',
    );

    await _tap(tester, find.text('Mark as taken'));
    expect(meds.doses.single.status, DoseStatus.taken);
    expect((meds.doses.single.key, meds.doses.single.slot), ('rx:i-ors', Slot.morning));
    expect(find.text('Taken at 10:00'), findsOneWidget);

    await _tap(tester, find.text('Undo'));
    expect(meds.doses, isEmpty, reason: 'Undo takes it back on the account too');
    expect(find.text('Mark as taken'), findsOneWidget);

    await _tap(tester, find.text('Later'));
    expect(meds.doses.single.status, DoseStatus.later);
    expect(find.text('Later, at 10:30'), findsOneWidget);
    expect(where(f), '/s/TODAY');
  });

  _journey('J-18b a mark that can’t be kept goes back and says why; never a tick that isn’t saved', (tester) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem)]);
    await _today(tester, meds: meds);
    meds.unreachable = true;
    await _tap(tester, find.text('Mark as taken'));
    expect(meds.doses, isEmpty);
    expect(find.text('Mark as taken'), findsOneWidget, reason: 'the card is open again');
    expect(find.text(MedCopy.refused('failed')), findsOneWidget);
  });

  _journey('J-19 OP1-02 the first read is slow: Today waits as a skeleton, then ranks what came', (tester) async {
    final meds = _SlowMeds(medicines: [docMed(orsItem)]);
    await _today(tester, meds: meds);
    expect(find.text(TodayLiveWords.reading), findsWidgets);
    expect(
      find.text('Nothing needs you yet.'),
      findsNothing,
      reason: 'never “nothing” before the account has answered',
    );
    meds.gate.complete();
    await play(tester, 2);
    expect(find.text('Your morning dose'), findsOneWidget);
    expect(find.text(TodayLiveWords.reading), findsNothing);
  });

  _journey('J-20 nothing real yet: Today says nothing needs you, and a doctor is one tap away', (tester) async {
    final f = await _today(tester);
    expect(find.text('Nothing needs you yet.'), findsOneWidget);
    await _tap(tester, find.text(TodayLiveWords.findDoctor));
    expect(where(f), '/s/F3');
  });

  _journey('J-21 a token, booked for real: kind → place → doctor → token → who → confirm → you’re in → Today', (
    tester,
  ) async {
    final book = FakeBookService();
    final f = await _today(tester, book: book);
    await _tap(tester, find.text(TodayLiveWords.findDoctor));
    expect(where(f), '/s/F3');
    await play(tester, 1);
    // only our own words pick the kind: “fever” is in general medicine’s line
    await tester.enterText(find.byType(TextField).first, 'fever');
    await tester.pump();
    expect(find.text('Skin'), findsNothing);
    await _tap(tester, find.text('General medicine'));
    expect(where(f), '/s/F1-list');
    await play(tester, 1);
    expect(find.text('Rao Clinic'), findsOneWidget);
    expect(find.text('Desai Skin Clinic'), findsNothing, reason: 'only places with that kind of doctor');

    await _tap(tester, find.text('Rao Clinic'));
    expect(where(f), '/s/F2');
    await play(tester, 1);
    expect(find.text('Doctors in today, shortest wait first'), findsOneWidget);
    await _tap(tester, find.text('Asha Rao'));
    expect(where(f), '/s/F5');
    await play(tester, 1);
    expect(find.textContaining('Gujarat Medical Council'), findsOneWidget);
    expect(find.text(BookCopy.pickATime), findsOneWidget, reason: 'nothing picked: the button waits');

    // 10:00 now: tokens before 10:15 are gone; the first free is 10:15
    await _tap(tester, find.textContaining('· 10:15 am'));
    final token = book.doctors.first.id == 'doc-asha' ? find.textContaining('Take token') : find.text('');
    expect(token, findsOneWidget);
    await _tap(tester, token);
    expect(where(f), '/s/F6');
    await play(tester, 1);
    await _tap(tester, find.text('Continue with Priya'));
    expect(where(f), '/s/F7');
    await play(tester, 1);
    expect(find.text('To pay at the desk'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget, reason: 'no booking fee');

    // two quick taps: one token
    final get = find.textContaining('Get token');
    await tester.ensureVisible(get);
    await tester.tap(get);
    await tester.tap(get, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(book.booked, hasLength(1));
    expect(book.booked.single.doctor, 'doc-asha');
    expect(where(f), '/s/F8');
    expect(find.text('You’re in'), findsOneWidget);

    await _tap(tester, find.text(BookCopy.done), 900);
    expect(where(f), '/s/TODAY');
    await play(tester, 2);
    expect(find.textContaining('for Asha Rao'), findsWidgets, reason: 'Today now has the token, read from the account');
  });

  _journey('J-22 the server says no (someone took the token): said in words, nothing booked, pick another', (
    tester,
  ) async {
    final book = FakeBookService()..refuse = const BookRefused('time_taken');
    final f = await _today(tester, book: book);
    await _tap(tester, find.text(TodayLiveWords.findDoctor));
    await play(tester, 1);
    await _tap(tester, find.text('General medicine'));
    await play(tester, 1);
    await _tap(tester, find.text('Rao Clinic'));
    await play(tester, 1);
    await _tap(tester, find.text('Asha Rao'));
    await play(tester, 1);
    await _tap(tester, find.textContaining('· 10:15 am'));
    await _tap(tester, find.textContaining('Take token'));
    await play(tester, 1);
    await _tap(tester, find.text('Continue with Priya'));
    await play(tester, 1);
    await _tap(tester, find.textContaining('Get token'));
    expect(book.booked, isEmpty);
    expect(find.text(BookCopy.refused('time_taken')), findsOneWidget);
    expect(where(f), '/s/F7');
  });

  _journey('J-23 can’t reach the account while booking: Try again, never a sample place; no doctors yet: said so', (
    tester,
  ) async {
    final book = FakeBookService()..unreachable = true;
    final f = await _today(tester, book: book);
    await _tap(tester, find.text(TodayLiveWords.findDoctor));
    await play(tester, 1);
    expect(find.text(BookCopy.couldNotLoad), findsOneWidget);
    book.unreachable = false;
    await _tap(tester, find.text(BookCopy.tryAgain));
    await play(tester, 1);
    expect(find.text('General medicine'), findsOneWidget);

    book.doctors.clear();
    await _tap(tester, find.text('See all places near you'));
    expect(where(f), '/s/F1-list');
    await play(tester, 1);
    expect(find.text('No doctors here yet'), findsOneWidget);
    expect(find.text(BookCopy.nobodyYetWhy), findsOneWidget);
  });

  _journey('J-24 crisis words where you say what it’s about: the right numbers first, one tap to call', (tester) async {
    final f = await _today(tester);
    await _tap(tester, find.text(TodayLiveWords.findDoctor));
    await play(tester, 1);
    await tester.enterText(find.byType(TextField).first, 'I want to kill myself');
    await tester.pump();
    final call = find.text('Call 14416');
    expect(call, findsOneWidget);
    await _tap(tester, call);
    expect(f.opened.last, Uri(scheme: 'tel', path: '14416'));
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    _journey('J-21b the booking path at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%: '
        'nothing overflows', (tester) async {
      final f = await _today(tester, size: size, textScale: scale);
      await _tap(tester, find.text(TodayLiveWords.findDoctor));
      await play(tester, 1);
      await _tap(tester, find.text('General medicine'));
      await play(tester, 1);
      await _tap(tester, find.text('Rao Clinic'));
      await play(tester, 1);
      await _tap(tester, find.text('Asha Rao'));
      await play(tester, 1);
      await _tap(tester, find.textContaining('· 10:15 am'));
      await _tap(tester, find.textContaining('Take token'));
      await play(tester, 1);
      await _tap(tester, find.textContaining('Continue with'));
      await play(tester, 1);
      await _tap(tester, find.textContaining('Get token'));
      expect(where(f), '/s/F8');
      expect(tester.takeException(), isNull);
    });
  }
}
