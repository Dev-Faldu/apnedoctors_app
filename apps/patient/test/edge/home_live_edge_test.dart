// Edge cases on Home's live pages (deep 02): T3-02 a thread about something removed is kept and says "This was
// removed", never an empty page; T4-03 a teen's search only ever finds kinds of doctor, places and their own records
// (nothing adult is searched); W6-01 nothing today says so once, and calling family stays; W6-02 a dose not marked is
// said kindly, with the doctor's own missed-dose note only (or the pharmacist line).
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
import 'package:apnedoctors/features/pad/rx.dart' show RxItem;
import 'package:apnedoctors/screens/patient/p1_home_live.dart' show HomeCopy;

import '../support/companion_driver.dart';
import '../support/returning_driver.dart';

Clock _from(DateTime at) {
  final fake = clock;
  final start = fake.now();
  return Clock(() => at.add(fake.now().difference(start)));
}

void _case(String name, Future<void> Function(WidgetTester tester) body, {DateTime? at}) =>
    testWidgets(name, (tester) => withClock(_from(at ?? bookNow), () => body(tester)));

const _card = EmergencyCard(
  contacts: [CardContact(name: 'Asha', relation: Relation.mumma, phone: '9876543210')],
);

Future<AppFlow> _open(
  WidgetTester tester, {
  FakeMedsService? meds,
  FakeCompanionService? companion,
  bool teen = false,
}) async {
  final store = MemoryLaunchStore()
    ..openedBefore = true
    ..onboardingStep = 'done'
    ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': teen})
    ..emergencyCard = _card.encode();
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: store,
    porcelainHome: true,
    book: FakeBookService(),
    meds: meds ?? FakeMedsService(),
    companion: companion ?? FakeCompanionService(),
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya', teen: teen)),
    ),
  );
  await play(tester, 2);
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

/// A morning medicine with the doctor's own note for a missed dose.
const _morning = RxItem(
  id: 'i-am',
  name: 'Vitamin D3 1000 IU',
  morning: true,
  days: 10,
  missedNote: 'Take it when you remember, the same day.',
);

void main() {
  _case('T3-02 a thread about a removed visit stays, says so, and opens nothing', (tester) async {
    final companion = FakeCompanionService(
      moments: [
        InboxMoment(
          id: 'm1',
          kind: AutoKind.visitTomorrow,
          title: 'Tomorrow: token 4 with Asha Rao.',
          data: const {'visit_id': 'gone'},
          at: bookNow.subtract(const Duration(hours: 1)),
        ),
      ],
    );
    final f = await _open(tester, companion: companion);
    f.router.push('/s/T3');
    await play(tester, 2);
    await _tap(tester, find.text('Tomorrow: token 4 with Asha Rao.'));
    await play(tester, 1);
    expect(where(f), '/s/T3', reason: 'never an empty page');
    expect(find.textContaining(HomeCopy.removed), findsOneWidget);
    expect(find.text('Tomorrow: token 4 with Asha Rao.'), findsOneWidget, reason: 'the thread is kept');
  });

  _case('T4-03 a teen’s search finds only kinds of doctor, places and their own records', (tester) async {
    final f = await _open(tester, teen: true);
    f.router.push('/s/T4');
    await play(tester, 2);
    await tester.enterText(find.byType(TextField).first, 'sex pregnancy');
    await tester.pump(const Duration(milliseconds: 500));
    await play(tester, 2);
    // the only sections a search ever has: our kinds of doctor, places, your own records
    for (final s in [HomeCopy.kinds, HomeCopy.places, HomeCopy.yours]) {
      expect(find.text(s).evaluate().length, lessThanOrEqualTo(1));
    }
    expect(find.textContaining('Discover'), findsNothing);
    expect(find.textContaining('anonymous'), findsNothing);
  });

  _case('W6-01 nothing today: said once, and calling family stays', (tester) async {
    final f = await _open(tester);
    f.router.push('/s/W6');
    await play(tester, 3);
    expect(find.text(HomeCopy.nothingToday), findsOneWidget);
    expect(find.text(HomeCopy.call('Asha')), findsOneWidget);
  });

  _case(
    'W6-02 a dose not marked: kindly, with the doctor’s own note only',
    at: bookNow.add(const Duration(hours: 13, minutes: 45)),
    (tester) async {
      final f = await _open(tester, meds: FakeMedsService(medicines: [docMed(_morning)]));
      f.router.push('/s/W6');
      await play(tester, 3);
      // 11:45 pm, past bedtime: breakfast's dose was never marked (a dose stays open until then)
      expect(find.textContaining('That’s okay.'), findsOneWidget);
      expect(find.textContaining(_morning.missedNote!), findsOneWidget);
      expect(find.textContaining(HomeCopy.missedHelp), findsNothing, reason: 'the doctor’s note, not ours');
    },
  );

  _case(
    'W6-02 without a note from the doctor, the pharmacist line',
    at: bookNow.add(const Duration(hours: 13, minutes: 45)),
    (tester) async {
      const plain = RxItem(id: 'i-am2', name: 'Vitamin D3 1000 IU', morning: true, days: 10);
      final f = await _open(tester, meds: FakeMedsService(medicines: [docMed(plain)]));
      f.router.push('/s/W6');
      await play(tester, 3);
      expect(find.textContaining(HomeCopy.missedHelp), findsOneWidget);
    },
  );
}
