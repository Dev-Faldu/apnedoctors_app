// Journeys J-172 … J-175: Home and Ask on the account, through the production routes, against stand-ins that keep the
// server's rules. Today's search pill opens one search (T4: kinds of doctor in our own words, places, your records;
// crisis words first, T4-02; nothing found offers Find care, T4-01). The inbox opens as threads (T3), seen when opened.
// Simple home (W6) from Appearance: three big cards from the account, Taken all or none, call the first person on your
// card, never under 150% text.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/screens/patient/p1_home_live.dart' show HomeCopy;

import '../support/companion_driver.dart';
import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(_tuesday(), () => body(tester)));

const _card = EmergencyCard(
  contacts: [CardContact(name: 'Asha', relation: Relation.mumma, phone: '9876543210')],
);

Future<AppFlow> _today(
  WidgetTester tester, {
  FakeBookService? book,
  FakeMedsService? meds,
  FakeCompanionService? companion,
  bool card = true,
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final store = MemoryLaunchStore()
    ..openedBefore = true
    ..onboardingStep = 'done'
    ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});
  if (card) store.emergencyCard = _card.encode();
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: store,
    porcelainHome: true,
    size: size,
    textScale: text,
    book: book ?? FakeBookService(),
    meds: meds ?? FakeMedsService(),
    companion: companion,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(TextField), words);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  _journey('J-172 Today’s search: a kind of doctor in our words, a place by name, then their pages', (tester) async {
    final f = await _today(tester);
    f.router.push('/s/T4');
    await play(tester, 2);
    expect(find.text(HomeCopy.searchLine), findsOneWidget);
    await _type(tester, 'skin');
    expect(find.text(HomeCopy.kinds), findsOneWidget);
    expect(find.text('Skin'), findsWidgets);
    await _type(tester, 'rao');
    expect(find.text('Rao Clinic'), findsOneWidget);
    await _tap(tester, find.text('Rao Clinic'));
    expect(where(f), '/s/F2');
    await play(tester, 2);
    expect(find.textContaining('Asha Rao'), findsWidgets);
  });

  _journey('J-173 crisis words get the numbers first; nothing found says so and offers Find care', (tester) async {
    final f = await _today(tester);
    f.router.push('/s/T4');
    await play(tester, 2);
    await _type(tester, 'I want to end my life');
    expect(find.text('Call 14416'), findsOneWidget);
    expect(find.text(HomeCopy.kinds), findsNothing);
    await _tap(tester, find.text('Call 14416'));
    expect(f.opened.last, Uri(scheme: 'tel', path: '14416'));
    await _type(tester, 'zzqqxx');
    expect(find.text(HomeCopy.nothingFound('zzqqxx')), findsOneWidget);
    await _tap(tester, find.text(HomeCopy.findCare));
    expect(where(f), '/s/F3');
  });

  _journey('J-174 updates as threads: one visit once, a medicine opens your day, seen when opened', (tester) async {
    final now = bookNow;
    final companion = FakeCompanionService(
      moments: [
        InboxMoment(
          id: 'm1',
          kind: AutoKind.visitTomorrow,
          title: 'Tomorrow: token 4 with Asha Rao.',
          data: const {'visit_id': 'v1'},
          at: now.subtract(const Duration(hours: 3)),
        ),
        InboxMoment(
          id: 'm2',
          kind: AutoKind.checkinDue,
          title: 'How are you feeling today?',
          data: const {'visit_id': 'v1'},
          at: now.subtract(const Duration(hours: 1)),
        ),
        InboxMoment(
          id: 'm3',
          kind: AutoKind.stockLow,
          title: 'ORS sachet: 2 left.',
          body: 'Time to get more.',
          data: const {'key': 'rx:i-ors'},
          at: now.subtract(const Duration(minutes: 20)),
        ),
      ],
    );
    final f = await _today(
      tester,
      companion: companion,
      meds: FakeMedsService(medicines: [docMed(orsItem)]),
    );
    f.router.push('/s/T3');
    await play(tester, 2);
    expect(find.text('How are you feeling today?'), findsOneWidget);
    expect(find.text('Tomorrow: token 4 with Asha Rao.'), findsNothing, reason: 'the same visit is one thread');
    expect(find.textContaining(HomeCopy.updatesCount(2)), findsOneWidget);
    expect(companion.seenCalls, 1);
    await _tap(tester, find.text('ORS sachet: 2 left.'));
    expect(where(f), '/s/MD1');
  });

  _journey('J-175 simple home from Appearance: Taken for the moment, the next visit, call Mumma; 200% on both sizes', (
    tester,
  ) async {
    final meds = FakeMedsService(medicines: [docMed(orsItem)]);
    final f = await _today(tester, meds: meds);
    f.router.push('/s/PF5');
    await play(tester, 2);
    await _tap(tester, find.text('Simple home'));
    expect(where(f), '/s/W6');
    await play(tester, 2);
    expect(find.text(HomeCopy.nextDose), findsOneWidget);
    expect(find.text(MedCopy.time(510)), findsOneWidget, reason: 'breakfast at 8:30, still open at 10');
    await _tap(tester, find.text(HomeCopy.tookIt));
    await play(tester, 2);
    expect(meds.doses.where((d) => d.status == DoseStatus.taken), hasLength(1));
    expect(find.text(MedCopy.time(510)), findsNothing, reason: 'the next one now');
    await _tap(tester, find.text(HomeCopy.call('Asha')));
    expect(f.opened.last, Uri(scheme: 'tel', path: '9876543210'));
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      final g = await _today(
        tester,
        meds: FakeMedsService(medicines: [docMed(orsItem)]),
        size: size,
        text: 2,
      );
      g.router.push('/s/W6');
      await play(tester, 2);
      expect(find.text(HomeCopy.nextDose), findsOneWidget);
      // below the fold on a small phone at large text: scrolled to, as a person would
      await tester.scrollUntilVisible(find.text(HomeCopy.call('Asha')), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(HomeCopy.call('Asha')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
