import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/card/card_screen.dart';
import 'package:apnedoctors/features/card/card_view_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/notify/notify_screen.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/today/today_screen.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/features/you/you_screen.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../support/card_driver.dart' show fullCard, pumpCard, FakeCardReader, FakeCardService;
import '../support/fonts.dart';
import '../support/returning_driver.dart';

const priya = Remembered(first: 'Priya', national: '9876543210');

MemoryLaunchStore doneStore({EmergencyCard? card = fullCard}) => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'})
  ..emergencyCard = card?.encode();

final loaded = YouData(
  lastName: 'Shah',
  since: DateTime.utc(2026, 11, 29, 6),
  careSince: DateTime.utc(2026, 11, 29, 6),
  notify: const NotifyChoices(),
  osAllowed: true,
);

Future<AppFlow> openYou(
  WidgetTester tester, {
  FakeYouService? you,
  MemoryLaunchStore? store,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool shareWorks = true,
  Key? key,
  FakeCardService? card,
}) async {
  final f = await pumpFlow(
    tester,
    initial: Routes.today,
    store: store ?? doneStore(),
    remembered: priya,
    you: you ?? FakeYouService(data: loaded),
    size: size,
    textScale: textScale,
    shareWorks: shareWorks,
    key: key,
    card: card,
  );
  await play(tester, 2);
  await tester.tap(find.bySemanticsLabel(TodayCopy.you));
  await play(tester, 2);
  return f;
}

Future<void> tapYou(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

/// You (docs/product/specs/you.md, YOU-01–YOU-15).
void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('YOU-02 the account read carefully: what is known, nothing guessed', () {
      final d = youDataFrom(
        profile: {
          'last_name': '  ',
          'created_at': '2026-11-29T06:00:00Z',
          'age_band': '13-17',
          'parent_consent': 'pending',
        },
        consents: [
          {'purpose': 'care', 'granted_at': '2026-11-29T06:10:00Z', 'withdrawn_at': null},
          {'purpose': 'improve', 'granted_at': '2026-11-29T06:10:00Z', 'withdrawn_at': '2026-11-29T07:00:00Z'},
          {'purpose': 'research', 'granted_at': '2026-11-29T06:10:00Z', 'withdrawn_at': null},
        ],
        notify: {
          'visits': false,
          'medicines': true,
          'family': true,
          'handled': true,
          'quiet_nights': false,
          'os_allowed': true,
        },
      );
      expect(d.lastName, isNull);
      expect(d.since, DateTime.utc(2026, 11, 29, 6));
      expect(d.careSince, DateTime.utc(2026, 11, 29, 6, 10));
      expect([d.improve, d.research], [false, true], reason: 'a withdrawn yes is no');
      expect([d.notify!.visits, d.notify!.quietNights, d.osAllowed], [false, false, true]);
      expect(d.teenWaiting, isTrue);
      final empty = youDataFrom();
      expect([empty.since, empty.careSince, empty.notify], [null, null, null]);
    });

    test(
      'YOU-10 YOU-11 the download: everything readable, labelled, and what isn\'t in it; named by India\'s date',
      () {
        final doc = exportDocument(
          now: DateTime.utc(2026, 11, 29, 20),
          phone: '919876543210',
          profile: {'first_name': 'Priya'},
          consents: const [],
          space: {'kind': 'her'},
          card: fullCard.toJson(),
          notifications: null,
        );
        expect(doc['profile'], {'first_name': 'Priya'});
        expect(doc.containsKey('her_space'), isFalse, reason: 'a part that doesn\'t apply is left out');
        expect((doc['not_in_this_file']! as List).first, contains('assistant log'));
        expect(
          (doc['not_in_this_file']! as List).last,
          contains('journal'),
          reason: 'MN-08: it never leaves the phone',
        );
        expect(jsonDecode(utf8.decode(exportBytes(doc)))['emergency_card']['blood_group'], 'B+');
        expect(exportFileName(DateTime.utc(2026, 11, 29, 20)), 'apnedoctors-my-data-2026-11-30.json');
      },
    );

    test('YOU-09 what You says about the assistant is true of the code', () {
      final assistant = File('../../supabase/functions/ask/assistant.ts').readAsStringSync();
      // it reads only the first name and whether they're a teen
      final person = RegExp(r'Person: \$\{([^`]*)`').firstMatch(assistant)!.group(1)!;
      expect(RegExp(r'who\.(\w+)').allMatches(person).map((m) => m.group(1)).toSet(), {'first', 'teen'});
      // the log has no column that could hold words
      final log = File('../../supabase/migrations/20261129230000_assistant_log.sql').readAsStringSync();
      final table = RegExp(r'create table public\.assistant_log \(([\s\S]*?)\);').firstMatch(log)!.group(1)!;
      final columns = RegExp(r'^\s*(\w+)\s', multiLine: true).allMatches(table).map((m) => m.group(1)).toSet();
      expect(columns.intersection({'text', 'words', 'content', 'message', 'reply', 'question'}), isEmpty);
      // the model is Claude through Anthropic's own SDK, as You says (AI-22), each plan's from the server's config
      final ask = File('../../supabase/functions/ask/index.ts').readAsStringSync();
      expect(ask, contains('npm:@anthropic-ai/sdk@'));
      final plans = File('../../supabase/migrations/20261227120000_ai_plans.sql').readAsStringSync();
      expect(RegExp(r'"model": "claude-[a-z0-9-]+"').allMatches(plans).length, 3);
      expect(YouCopy.runsOn, contains('Claude'));
    });
  });

  testWidgets('YOU-01 YOU-02 your photo opens You: name, masked number, your space, since when; Back returns', (
    tester,
  ) async {
    final f = await openYou(tester);
    expect(where(f), Routes.you);
    expect(find.text('Priya Shah'), findsOneWidget);
    expect(find.text('+91 98•••••210'), findsOneWidget);
    expect(find.text('her space'), findsOneWidget);
    expect(find.text('Here since November 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(YouCopy.back));
    await play(tester, 2);
    expect(where(f), Routes.today);
  });

  testWidgets('YOU-02 nothing known yet: left out', (tester) async {
    await openYou(tester, you: FakeYouService(data: const YouData()));
    expect(find.text('Priya'), findsWidgets);
    expect(find.textContaining('Here since'), findsNothing);
    expect(find.text(YouCopy.careUnknown), findsOneWidget);
  });

  testWidgets('YOU-03 your card: Show it opens it; Change it, saved, comes back to You (not to notifications)', (
    tester,
  ) async {
    // the account is set up: saving a card, the server says done
    final f = await openYou(tester, card: FakeCardService(result: const CardSaved('done')));
    await tapYou(tester, find.bySemanticsLabel(YouCopy.showCard));
    expect(find.byType(CardViewScreen), findsOneWidget);
    f.router.pop();
    await play(tester, 2);
    await tapYou(tester, find.bySemanticsLabel(YouCopy.changeCard));
    expect(find.byType(CardScreen), findsOneWidget);
    // straight to the end: make it yours, save (the account is set up: the server says done)
    final state = tester.state(find.byType(CardScreen));
    expect(state, isNotNull);
    for (final label in [CardCopy.next, CardCopy.next, CardCopy.next, CardCopy.next]) {
      await tester.ensureVisible(find.text(label).last);
      await tester.tap(find.text(label).last);
      await play(tester, 1);
    }
    await tester.ensureVisible(find.text(CardCopy.save));
    await tester.tap(find.text(CardCopy.save));
    await play(tester, 2);
    await tester.tap(find.text(CardCopy.next).last);
    await play(tester, 3);
    expect(find.byType(NotifyScreen), findsNothing);
    expect(where(f), Routes.you);
  });

  testWidgets('YOU-03 no card yet: Make your emergency card', (tester) async {
    await openYou(tester, store: doneStore(card: null));
    expect(find.bySemanticsLabel(YouCopy.makeCard), findsOneWidget);
    expect(find.bySemanticsLabel(YouCopy.showCard), findsNothing);
  });

  testWidgets('YOU-04 an optional use turns on and saves; if it can\'t, it goes back with a note', (tester) async {
    final you = FakeYouService(data: loaded);
    await openYou(tester, you: you);
    await tapYou(tester, find.bySemanticsLabel('${YouCopy.improve}. ${YouCopy.improveSub}'));
    expect(you.uses, [('improve', true)]);
    you.save = YouSave.failed;
    await tapYou(tester, find.bySemanticsLabel('${YouCopy.research}. ${YouCopy.researchSub}'));
    expect(you.uses.last, ('research', true));
    expect(find.text(YouCopy.notSaved), findsOneWidget);
    final sw = tester.widget<Semantics>(find.bySemanticsLabel('${YouCopy.research}. ${YouCopy.researchSub}'));
    expect(sw.properties.toggled, isFalse, reason: 'back as it was');
  });

  testWidgets('YOU-05 a teen without a parent\'s yes: a parent says yes first', (tester) async {
    final you = FakeYouService(data: const YouData(teenWaiting: true, notify: NotifyChoices()));
    await openYou(tester, you: you);
    await tapYou(tester, find.bySemanticsLabel('${YouCopy.improve}. ${YouCopy.improveSub}'));
    expect(you.uses, isEmpty);
    expect(find.text(YouCopy.parentFirst), findsOneWidget);
  });

  testWidgets('YOU-06 a notification choice saves at once, keeping what the phone allowed', (tester) async {
    final you = FakeYouService(data: loaded);
    await openYou(tester, you: you);
    await tapYou(tester, find.bySemanticsLabel(NotifyKind.family.label));
    expect(you.notifies.single.$1.family, isFalse);
    expect(you.notifies.single.$2, isTrue, reason: 'the phone\'s permission kept as it was');
  });

  testWidgets('YOU-07 the account can\'t be reached: each part says so, with Try again; nothing made up', (
    tester,
  ) async {
    final you = FakeYouService(data: null);
    await openYou(tester, you: you);
    expect(find.text(YouCopy.couldNotLoad), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('^${YouCopy.improve}')), findsNothing);
    you.data = loaded;
    await tapYou(tester, find.bySemanticsLabel(YouCopy.tryAgain).first);
    expect(you.loads, 2);
    expect(find.text(YouCopy.couldNotLoad), findsNothing);
  });

  testWidgets('YOU-08 the assistant turned off: Ask says so with Turn it on; on again, Ask opens', (tester) async {
    final f = await openYou(tester);
    await tapYou(tester, find.bySemanticsLabel('${YouCopy.useIt}. ${YouCopy.useItWhy}'));
    expect(f.store.assistantOff, isTrue);
    await tapYou(tester, find.bySemanticsLabel(YouCopy.back));
    await tester.tap(find.bySemanticsLabel('Ask ApneDoctors'));
    await play(tester, 1);
    expect(find.text(TodayCopy.offTitle), findsOneWidget);
    await tester.tap(find.text(TodayCopy.turnOn));
    await play(tester, 1);
    expect(f.store.assistantOff, isFalse);
    expect(find.text(TodayCopy.askTitle), findsOneWidget);
  });

  testWidgets('YOU-08 off: the card\'s "Say it in your words" is hidden', (tester) async {
    await pumpCard(tester, store: MemoryLaunchStore()..assistantOff = true, reader: FakeCardReader());
    expect(find.bySemanticsLabel(RegExp('^${WordsCopy.pill}')), findsNothing);
  });

  testWidgets('YOU-10 Download it all: one file, today\'s name, through the phone\'s share sheet only', (tester) async {
    final you = FakeYouService(
      data: loaded,
      doc: {
        'about': 'mine',
        'profile': {'first_name': 'Priya'},
      },
    );
    final f = await openYou(tester, you: you);
    await tapYou(tester, find.text(YouCopy.download));
    expect(you.exports, 1);
    final (name, bytes) = f.shared.single;
    expect(name, 'apnedoctors-my-data-2026-11-29.json');
    expect(jsonDecode(utf8.decode(bytes))['profile']['first_name'], 'Priya');
  });

  testWidgets('YOU-10 the file couldn\'t be made, or the share sheet failed: says so', (tester) async {
    await openYou(tester, you: FakeYouService(data: loaded, doc: null));
    await tapYou(tester, find.text(YouCopy.download));
    expect(find.text(YouCopy.downloadFailed), findsOneWidget);
    await openYou(tester, shareWorks: false);
    await tapYou(tester, find.text(YouCopy.download));
    expect(find.text(YouCopy.downloadFailed), findsOneWidget);
  });

  testWidgets('YOU-12 a switch tapped twice quickly saves once', (tester) async {
    final you = FakeYouService(data: loaded, holdSave: true);
    await openYou(tester, you: you);
    final sw = find.bySemanticsLabel('${YouCopy.improve}. ${YouCopy.improveSub}');
    await tester.ensureVisible(sw);
    await tester.pump();
    await tester.tap(sw);
    await tester.pump();
    await tester.tap(sw);
    await tester.pump();
    expect(you.uses.length, 1);
    you.pending!.complete(YouSave.saved);
    await play(tester, 1);
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('YOU-13 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await openYou(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text(YouCopy.emergency));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('YOU-14 reduced motion: You is still, nothing keeps ticking', (tester) async {
    await openYou(tester);
    expect(find.byType(YouScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('YOU-15 every switch says what it does', (tester) async {
    await openYou(tester);
    for (final label in [
      '${YouCopy.improve}. ${YouCopy.improveSub}',
      '${YouCopy.research}. ${YouCopy.researchSub}',
      for (final k in NotifyKind.values) k.label,
      '${YouCopy.quiet}. ${YouCopy.quietWhy}',
      '${YouCopy.useIt}. ${YouCopy.useItWhy}',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    expect(find.byType(TodayScreen), findsNothing);
  });

  group('deleting your account', () {
    test('YOU-24 YOU-27 the server\'s answers read carefully', () {
      expect(
        (deletionFrom({'deletion_scheduled_for': '2026-12-29T18:00:00Z'}) as DeletionSet).on,
        DateTime.utc(2026, 12, 29, 18),
      );
      expect((deletionFrom('nope') as DeletionRefused).word, 'failed');
      expect(
        (deletionRefusalFor(const PostgrestException(message: 'not found', code: 'PGRST202')) as DeletionRefused).word,
        'not_ready',
      );
      expect(
        (deletionRefusalFor(
          const PostgrestException(message: 'account_on_hold', code: '42501'),
        ) as DeletionRefused).word,
        'on_hold',
      );
      expect(
        (deletionRefusalFor(const PostgrestException(message: 'boom', code: 'XX000')) as DeletionRefused).word,
        'failed',
      );
    });

    testWidgets('YOU-23 Delete my account says what happens first; Keep it asks nothing', (tester) async {
      final you = FakeYouService(data: loaded);
      await openYou(tester, you: you);
      await tapYou(tester, find.bySemanticsLabel(YouCopy.deleteAccount));
      expect(find.text(YouCopy.deleteTitle), findsOneWidget);
      expect(find.text(YouCopy.lockedNow), findsOneWidget);
      expect(find.text(YouCopy.erasedIn30), findsOneWidget);
      await tapYou(tester, find.bySemanticsLabel(YouCopy.keepIt));
      expect(find.text(YouCopy.deleteTitle), findsNothing);
      expect(you.deletions, 0);
    });

    testWidgets('YOU-24 asked: the day it will be erased, then signed out and forgotten on this phone', (tester) async {
      final you = FakeYouService(data: loaded);
      final f = await openYou(tester, you: you);
      await tapYou(tester, find.bySemanticsLabel(YouCopy.deleteAccount));
      await tapYou(tester, find.text(YouCopy.confirmDelete).last);
      expect(you.deletions, 1);
      expect(find.text(YouCopy.deletedOn(DateTime.utc(2026, 12, 29, 18))), findsOneWidget);
      // India's date: 18:00 UTC is 23:30 in India, still the 29th; 19:00 UTC is already the 30th
      expect(YouCopy.deletedOn(DateTime.utc(2026, 12, 29, 18)), contains('29 December 2026'));
      expect(YouCopy.deletedOn(DateTime.utc(2026, 12, 29, 19)), contains('30 December 2026'));
      await tapYou(tester, find.text(YouCopy.okay));
      await play(tester, 2);
      expect(f.account.signedOut, 1);
      expect(f.memory.value, isNull);
      expect(f.store.onboardingStep, isNull);
      expect(find.byType(PzWelcome), findsOneWidget);
    });

    testWidgets('YOU-25 taking back the yes to care: the same, said as what it is', (tester) async {
      final you = FakeYouService(data: loaded);
      await openYou(tester, you: you);
      await tapYou(tester, find.bySemanticsLabel(YouCopy.takeBackCare));
      expect(find.text(YouCopy.careTitle), findsOneWidget);
      expect(find.text(YouCopy.careWhy), findsOneWidget);
      await tapYou(tester, find.text(YouCopy.confirmCare));
      expect(you.deletions, 1);
      expect(find.text(YouCopy.deletedTitle), findsOneWidget);
    });

    for (final (word, line) in [
      ('not_ready', YouCopy.deleteNotReady),
      ('on_hold', YouCopy.deleteOnHold),
      ('failed', YouCopy.notSaved),
    ]) {
      testWidgets('YOU-27 when it can\'t be asked ($word): said plainly, nothing changes', (tester) async {
        final f = await openYou(
          tester,
          you: FakeYouService(data: loaded, deletion: DeletionRefused(word)),
        );
        await tapYou(tester, find.bySemanticsLabel(YouCopy.deleteAccount));
        await tapYou(tester, find.text(YouCopy.confirmDelete).last);
        expect(find.text(line), findsOneWidget);
        expect(f.account.signedOut, 0);
      });
    }
  });
}
