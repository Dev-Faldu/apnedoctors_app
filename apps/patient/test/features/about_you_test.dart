import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/scaffolds.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart';
import 'package:apnedoctors/features/about_you/short_name.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/launch/launch_gate.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart' show SpaceCopy;
import 'package:apnedoctors/features/welcome/doctors_online.dart';
import 'package:apnedoctors/shared/safety_screen.dart';

import '../support/about_driver.dart';
import '../support/account_driver.dart';
import '../support/code_driver.dart';
import '../support/fonts.dart';
import '../support/get_started_driver.dart';
import '../support/harness.dart';

DateTime get today => istToday(clock.now());

bool nextOn(WidgetTester tester) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, PzAboutCopy.next)).onPressed != null;

String greeting(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('greeting'))).data!;

Future<void> typeName(WidgetTester tester, String name) async {
  await tester.enterText(nameInput, name);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// From a draft on the born step: Next, Yes, a gender, Next.
Future<void> saveFrom(WidgetTester tester, {Gender gender = Gender.woman}) async {
  await confirmBirth(tester);
  await tapText(tester, gender.label);
  await tester.tap(find.text(PzAboutCopy.next));
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);

  group('your name (G7)', () {
    testWidgets('Today’s greeting follows the name as it is typed; one word is used as it is', (tester) async {
      await pumpAboutYou(tester);
      expect(find.text(PzAboutCopy.nameQuestion), findsOneWidget);
      expect(find.bySemanticsLabel('Back'), findsNothing, reason: 'signed in: no way back to the code');
      expect(greeting(tester), PzAboutCopy.goodMorning);
      expect(nextOn(tester), isFalse);
      await typeName(tester, 'priya');
      expect(greeting(tester), 'Good morning, Priya');
      expect(find.text(PzAboutCopy.change), findsNothing, reason: 'nothing was shortened');
      expect(nextOn(tester), isTrue);
    });

    testWidgets('“Priya Sharma” is called Priya, and Change offers the whole name', (tester) async {
      final r = await pumpAboutYou(tester, draft: const BasicsDraft(month: 3, year: 1996));
      await typeName(tester, 'Dr. Priya Sharma');
      expect(greeting(tester), 'Good morning, Priya');
      expect(find.text(PzAboutCopy.callYou('Priya')), findsOneWidget);
      await tapText(tester, PzAboutCopy.change);
      expect(find.widgetWithText(ChoiceCapsule, 'Priya'), findsOneWidget);
      await tapText(tester, 'Priya Sharma');
      expect(greeting(tester), 'Good morning, Priya Sharma');
      await tapNext(tester);
      await saveFrom(tester);
      final b = r.saver.saved.single;
      expect([b.firstName, b.lastName], ['Priya Sharma', '']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('“Mary Ann Joseph” asks “Mary or Mary Ann?”, and Next waits for the answer', (tester) async {
      await pumpAboutYou(tester);
      await typeName(tester, 'Mary Ann Joseph');
      expect(find.text(PzAboutCopy.whichOne('Mary', 'Mary Ann')), findsOneWidget);
      expect(greeting(tester), PzAboutCopy.goodMorning);
      expect(nextOn(tester), isFalse);
      await tapText(tester, 'Mary Ann');
      expect(greeting(tester), 'Good morning, Mary Ann');
      expect(nextOn(tester), isTrue);
    });

    testWidgets('G7-01: a name in Devanagari or Gujarati is kept and greeted exactly', (tester) async {
      await pumpAboutYou(tester);
      await typeName(tester, 'प्रिया शर्मा');
      expect(greeting(tester), 'Good morning, प्रिया');
      await typeName(tester, 'પ્રિયા');
      expect(greeting(tester), 'Good morning, પ્રિયા');
      expect(nextOn(tester), isTrue);
    });

    testWidgets('G7-02: digits or an emoji: “Use letters for your name”, and Next waits', (tester) async {
      await pumpAboutYou(tester);
      for (final bad in ['Priya2', 'Priya 🙂']) {
        await typeName(tester, bad);
        expect(find.text(PzAboutCopy.notLetters), findsOneWidget, reason: bad);
        expect(greeting(tester), PzAboutCopy.goodMorning, reason: 'never greets with what isn’t a name');
        expect(nextOn(tester), isFalse);
      }
    });

    testWidgets('G7-03: longer than we can keep says so', (tester) async {
      await pumpAboutYou(tester);
      await typeName(tester, 'Priya ${'Venkatalakshmi' * 4}');
      expect(find.text(PzAboutCopy.tooLong), findsOneWidget);
      expect(nextOn(tester), isFalse);
    });

    testWidgets('G7-05: a stand-in name or an abuse word asks for your real name, and is never greeted', (
      tester,
    ) async {
      await pumpAboutYou(tester);
      for (final bad in ['Test User', 'dummy', 'asdf', 'My Name', 'Aaaa', 'Chutiya Kumar']) {
        await typeName(tester, bad);
        expect(find.text(PzAboutCopy.notReal), findsOneWidget, reason: bad);
        expect(greeting(tester), PzAboutCopy.goodMorning, reason: 'never greets with what isn’t a name');
        expect(nextOn(tester), isFalse, reason: bad);
      }
      await typeName(tester, 'Priya Sharma');
      expect(find.text(PzAboutCopy.notReal), findsNothing);
      expect(nextOn(tester), isTrue);
    });

    testWidgets('G7-04: a cry for help typed as a name gets real help, and it is never shown back', (tester) async {
      final r = await pumpAboutYou(tester);
      await typeName(tester, 'i want to die');
      final help = screenText('i want to die')!;
      expect(find.text(help.reply), findsOneWidget);
      expect(find.text(PzAboutCopy.screened), findsOneWidget);
      expect(find.byKey(const ValueKey('greeting')), findsNothing);
      // drawn words only: the field paints its own text, without a Text or RichText
      final shown = find.byWidgetPredicate(
        (w) =>
            (w is Text && (w.data ?? w.textSpan?.toPlainText() ?? '').contains('want to die')) ||
            (w is RichText && w.text.toPlainText().contains('want to die')),
      );
      expect(shown, findsNothing, reason: 'only the field holds it');
      expect(nextOn(tester), isFalse);
      await tapText(tester, PzAboutCopy.call('14416'));
      expect(r.calls, ['14416']);
    });

    testWidgets('GI-61: the field is labelled', (tester) async {
      await pumpAboutYou(tester);
      expect(find.bySemanticsLabel(RegExp('^${PzAboutCopy.nameField}')), findsWidgets);
    });

    testWidgets('GI-63: with the keyboard open on a small phone, Next stays above it', (tester) async {
      await pumpAboutYou(tester, size: const Size(360, 640));
      await typeName(tester, 'Priya');
      await tester.showKeyboard(nameInput);
      await setKeyboard(tester, 298);
      await tester.pump(const Duration(milliseconds: 500));
      final button = tester.getRect(find.widgetWithText(CapsuleButton, PzAboutCopy.next));
      expect(button.bottom, lessThanOrEqualTo(640 - 298));
      expect(tester.getRect(nameInput).bottom, lessThan(button.top));
      expect(tester.takeException(), isNull);
    });
  });

  group('born (BM)', () {
    testWidgets('GI-61: the wheels are two adjustable controls; turning one changes the date', (tester) async {
      final r = await pumpAboutYou(
        tester,
        draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 2004),
      );
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
      expect(find.text(PzAboutCopy.thirteen), findsOneWidget);
      final month = tester.getSemantics(find.bySemanticsLabel(PzAboutCopy.month));
      expect(month.value, 'March');
      expect(tester.getSemantics(find.bySemanticsLabel(PzAboutCopy.year)).value, '2004');
      final wheel = find.byType(ListWheelScrollView).first;
      await tester.drag(wheel, const Offset(0, -44));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getSemantics(find.bySemanticsLabel(PzAboutCopy.month)).value, 'April');
      expect(BasicsDraft.fromJson(r.store.basicsDraft)!.month, 4);
    });

    testWidgets('GI-40: this year, or a month still to come, is turned down kindly', (tester) async {
      await pumpAboutYou(
        tester,
        draft: BasicsDraft(step: 'birth', first: 'Priya', month: 1, year: today.year),
      );
      expect(find.text(today.month == 1 ? PzAboutCopy.thisYear : PzAboutCopy.thisYear), findsOneWidget);
      expect(nextOn(tester), isFalse);
      await pumpAboutYou(
        tester,
        key: UniqueKey(),
        draft: BasicsDraft(step: 'birth', first: 'Priya', month: 12, year: today.year),
      );
      expect(find.text(today.month == 12 ? PzAboutCopy.thisYear : PzAboutCopy.future), findsOneWidget);
    });

    testWidgets('GI-42: Next asks “Born in March 1996?” first; BM-03: Change it saves nothing', (tester) async {
      final r = await pumpAboutYou(
        tester,
        draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 1996),
      );
      await tapNext(tester);
      expect(find.text(PzAboutCopy.confirmBirth(3, 1996)), findsOneWidget);
      expect(find.text(PzAboutCopy.makesYou(ageFrom(const BirthMonth(1996, 3), today))), findsOneWidget);
      expect(find.text(PzAboutCopy.confirmWhy), findsOneWidget);
      await tapText(tester, PzAboutCopy.changeIt);
      expect(find.text(PzAboutCopy.confirmBirth(3, 1996)), findsNothing);
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
      expect(r.saver.saved, isEmpty);
    });

    testWidgets('GI-64: back keeps your name', (tester) async {
      await pumpAboutYou(tester);
      await typeName(tester, 'Priya Shah');
      await tapNext(tester);
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.widget<EditableText>(nameInput).controller.text, 'Priya Shah');
    });

    testWidgets('BM-02: over 100 asks once more, and the second yes is sent', (tester) async {
      final r = await pumpAboutYou(
        tester,
        draft: BasicsDraft(step: 'birth', first: 'Ba', month: 1, year: today.year - 104),
      );
      await tapNext(tester);
      expect(find.text(PzAboutCopy.over100), findsOneWidget);
      await tapText(tester, PzAboutCopy.yes);
      await tapText(tester, Gender.woman.label);
      await tester.tap(find.text(PzAboutCopy.next));
      await tester.pump();
      expect(r.saver.saved.single.confirmOver100, isTrue);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('BM-01: 13 from the 1st of the birthday month, as the server counts it', (tester) async {
      // founder, 2026-12-27; the server's private.age_from counts the same (20261227150000_age_from_birthday_month)
      final t = DateTime.utc(2026, 12, 1);
      expect(ageFrom(const BirthMonth(2013, 12), t), 13, reason: 'their birthday month began today');
      expect(ageFrom(const BirthMonth(2013, 11), t), 13);
      expect(ageFrom(const BirthMonth(2014, 1), DateTime.utc(2026, 12, 31)), 12, reason: 'next month: not yet');
    });
  });

  group('only your age (GI-46)', () {
    testWidgets('an age on its own is shown as an estimate, and under 18 goes back to the month and year', (
      tester,
    ) async {
      final r = await pumpAboutYou(
        tester,
        draft: const BasicsDraft(step: 'birth', first: 'Ba', month: 3, year: 1974),
      );
      await tapText(tester, PzAboutCopy.onlyAge);
      expect(find.text(PzAboutCopy.ageQuestion), findsOneWidget);
      expect(find.text(PzAboutCopy.estimate(30)), findsOneWidget);
      expect(tester.getSemantics(find.bySemanticsLabel(PzAboutCopy.ageWheel)).value, '30');
      await tapNext(tester);
      expect(find.text(PzAboutCopy.confirmAge(30)), findsOneWidget);
      await tapText(tester, PzAboutCopy.yes);
      await tapText(tester, Gender.woman.label);
      await tester.tap(find.text(PzAboutCopy.next));
      await tester.pump();
      expect(r.saver.saved.single.birth, const AgeOnly(30));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('“Under 18? Use your birth month and year” goes back to the wheels', (tester) async {
      await pumpAboutYou(
        tester,
        draft: const BasicsDraft(step: 'age', first: 'Ba', ageOnly: true, age: 52),
      );
      expect(find.text(PzAboutCopy.estimate(52)), findsOneWidget);
      await tapText(tester, PzAboutCopy.useMonth);
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
    });
  });

  group('gender (GN)', () {
    testWidgets('Woman and Man first, the others under “Other options”; one chosen at a time, a warm line for each', (
      tester,
    ) async {
      await pumpAboutYou(
        tester,
        draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 2002),
      );
      await confirmBirth(tester);
      expect(find.text(PzAboutCopy.genderQuestion), findsOneWidget);
      expect(find.text(PzAboutCopy.genderLine), findsOneWidget);
      expect(nextOn(tester), isFalse);
      // founder, 2026-12-14: two main choices; nobody is turned away
      expect(find.text(Gender.another.label), findsNothing);
      expect(find.text(Gender.undisclosed.label), findsNothing);
      for (final g in Gender.values) {
        if (g == Gender.another) await tapText(tester, PzAboutCopy.otherGenders);
        await tapText(tester, g.label);
        expect(find.text(SpaceCopy.genderNote(g.server)), findsOneWidget);
        final chosen = tester.widgetList<ChoiceCapsule>(find.byType(ChoiceCapsule)).where((c) => c.selected);
        expect(chosen.single.label, g.label);
      }
      expect(nextOn(tester), isTrue);
    });
  });

  group('saving', () {
    testWidgets('sent once: the short name, the rest, the birth, the gender; then on, with the name and age', (
      tester,
    ) async {
      final r = await pumpAboutYou(tester, draft: const BasicsDraft(month: 3, year: 1996));
      await typeName(tester, 'smt. priya k. sharma');
      await tapNext(tester);
      await saveFrom(tester);
      final b = r.saver.saved.single;
      expect(
        [b.firstName, b.lastName, b.gender, b.birth],
        ['Priya', 'K. Sharma', Gender.woman, const BirthMonth(1996, 3)],
      );
      expect(find.text(PzAboutCopy.saved), findsOneWidget);
      expect(r.done, isEmpty, reason: 'a beat of Saved first');
      await tester.pump(const Duration(milliseconds: 500));
      expect(r.done.single.$1.nextStep, 'data_consent');
      expect(r.done.single.$2.firstName, 'Priya');
      expect(r.store.onboardingStep, 'data_consent');
      expect(r.store.basicsDraft, isNull);
      // who they are, kept for the setup screens and Today: the short name, the whole name for the card, the birth
      // month and the age it makes on the day it was saved
      expect(jsonDecode(r.store.savedBasics!), {
        'first': 'Priya',
        'full': 'Priya K. Sharma',
        'gender': 'woman',
        'teen': false,
        'birth': '1996-03',
        'age': ageFrom(const BirthMonth(1996, 3), today),
      });
    });

    testWidgets('a teen: the hand-off carries the age for the parent’s message', (tester) async {
      final r = await pumpAboutYou(
        tester,
        draft: BasicsDraft(step: 'birth', first: 'Aarav', month: 1, year: today.year - 15 - (today.month == 1 ? 1 : 0)),
      );
      await saveFrom(tester, gender: Gender.man);
      await tester.pump(const Duration(milliseconds: 500));
      final (saved, handOff) = r.done.single;
      expect([saved.teen, saved.nextStep, handOff.firstName, handOff.age], [true, 'parent', 'Aarav', 15]);
    });

    testWidgets('GI-67: the server can’t be reached: say so, and Next tries again', (tester) async {
      final saver = FakeSaver(next: const SaveFailed(SendCopy.unreachable));
      final r = await pumpAboutYou(
        tester,
        saver: saver,
        draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 1996),
      );
      await saveFrom(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(SendCopy.unreachable), findsOneWidget);
      expect(find.text(PzAboutCopy.genderQuestion), findsOneWidget);
      saver.next = null;
      await tester.tap(find.text(PzAboutCopy.next));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(saver.saved, hasLength(2));
      expect(r.done, hasLength(1));
    });

    testWidgets('GI-66: a slow save says so after 10 s, and never runs twice', (tester) async {
      final saver = FakeSaver(hold: true);
      await pumpAboutYou(
        tester,
        saver: saver,
        draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 1996),
      );
      await saveFrom(tester);
      expect(find.text(PzAboutCopy.saving), findsOneWidget);
      await tester.tap(find.text(PzAboutCopy.saving));
      await tester.pump(const Duration(seconds: 11));
      expect(find.text(PzAboutCopy.slow), findsOneWidget);
      expect(saver.saved, hasLength(1));
      saver.pending!.complete(const Saved(nextStep: 'data_consent', teen: false));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(PzAboutCopy.slow), findsNothing);
    });

    testWidgets('GI-42: a birth date saved before can’t change here', (tester) async {
      final saver = FakeSaver(next: const SaveRefused(Refusal.birthLocked));
      await pumpAboutYou(
        tester,
        saver: saver,
        draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 1996),
      );
      await saveFrom(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
      expect(find.text(PzAboutCopy.locked), findsOneWidget);
    });

    testWidgets('GI-46: the server turning down an estimate under 18 goes back to month and year', (tester) async {
      final saver = FakeSaver(next: const SaveRefused(Refusal.exactBirthNeeded));
      await pumpAboutYou(
        tester,
        saver: saver,
        draft: const BasicsDraft(step: 'age', first: 'Ba', ageOnly: true, age: 40),
      );
      await saveFrom(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
      expect(find.text(PzAboutCopy.under18), findsOneWidget);
    });
  });

  group('under 13 (G12, GI-41)', () {
    testWidgets('only the birth date is checked; See you at 13 with Childline; this phone waits 7 days', (
      tester,
    ) async {
      final r = await pumpAboutYou(
        tester,
        draft: BasicsDraft(step: 'birth', first: 'Riya', month: 1, year: today.year - 10),
      );
      await confirmBirth(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(PzSeeYouAt13), findsOneWidget);
      expect(find.text(PzAboutCopy.seeYou), findsOneWidget);
      expect(find.text('Riya'), findsNothing);
      final sent = r.saver.saved.single;
      expect([sent.firstName, sent.gender], [null, null]);
      expect(r.saver.signOuts, 1);
      expect(r.store.basicsDraft, isNull);
      expect(r.store.under13Until!.difference(clock.now()).inDays, 6);
      await tester.tap(find.bySemanticsLabel(RegExp('Childline')));
      await tester.pump();
      expect(r.calls, ['1098']);
      await tapText(tester, PzAboutCopy.showGrownUp);
      expect(find.text(PzAboutCopy.grownUpLine), findsOneWidget);
    });

    testWidgets('no network: this phone stops here all the same', (tester) async {
      await pumpAboutYou(
        tester,
        saver: FakeSaver(next: const SaveFailed(SendCopy.unreachable)),
        draft: BasicsDraft(step: 'birth', first: 'Riya', month: 1, year: today.year - 10),
      );
      await confirmBirth(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(PzSeeYouAt13), findsOneWidget);
    });

    testWidgets('GI-54: the server counts 13 or more (this phone’s clock is off): carry on', (tester) async {
      await pumpAboutYou(
        tester,
        saver: FakeSaver(next: const SaveRefused(Refusal.nameNeeded)),
        draft: BasicsDraft(step: 'birth', first: 'Riya', month: 1, year: today.year - 10),
      );
      await confirmBirth(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(PzAboutCopy.genderQuestion), findsOneWidget);
    });

    testWidgets('GI-16: at launch, the lock shows See you at 13 until it has passed', (tester) async {
      setPhone(tester, const Size(390, 844));
      final store = MemoryLaunchStore(openedBefore: true)..under13Until = clock.now().add(const Duration(days: 3));
      await tester.pumpWidget(
        phone(
          const LaunchGate(),
          reducedMotion: true,
          overrides: [
            launchKindProvider.overrideWithValue(LaunchKind.returning),
            launchStoreProvider.overrideWithValue(store),
            porcelainHomeProvider.overrideWithValue(false),
            doctorsOnlineProvider.overrideWith((ref) => Stream.value(null)),
          ],
        ),
      );
      await tester.pump();
      expect(find.byType(PzSeeYouAt13), findsOneWidget);
      expect(find.byType(FullMoment), findsOneWidget);
    });
  });

  group('closing the app (GI-05)', () {
    testWidgets('what you type and pick is kept on the phone, and comes back', (tester) async {
      final r = await pumpAboutYou(tester);
      await typeName(tester, 'Mary Ann Joseph');
      await tapText(tester, 'Mary Ann');
      await tapNext(tester);
      await tester.pump(const Duration(milliseconds: 300));
      final draft = BasicsDraft.fromJson(r.store.basicsDraft)!;
      expect([draft.step, draft.first, draft.called], ['birth', 'Mary Ann Joseph', 'Mary Ann']);
      await pumpAboutYou(tester, draft: draft, key: UniqueKey());
      expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(greeting(tester), 'Good morning, Mary Ann');
    });

    testWidgets('a draft from before (first and last apart) comes back as one name', (tester) async {
      await pumpAboutYou(
        tester,
        draft: const BasicsDraft(first: 'Priya', last: 'Shah'),
      );
      expect(tester.widget<EditableText>(nameInput).controller.text, 'Priya Shah');
    });

    testWidgets('signed in with About you unsaved, the app opens there; a code waiting wins; the lock wins over both', (
      tester,
    ) async {
      setPhone(tester, const Size(390, 844));
      Future<void> launch(MemoryLaunchStore store) async {
        resetLaunchRestore();
        final r = GoRouter(
          redirect: restoreOnLaunch,
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const SizedBox(key: ValueKey('home')),
            ),
            GoRoute(path: Routes.code, pageBuilder: codePage),
            GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
            GoRoute(path: Routes.getStarted, builder: (context, state) => const SizedBox()),
          ],
        );
        await tester.pumpWidget(
          KeyedSubtree(
            key: UniqueKey(),
            child: phone(
              ApneDoctorsApp(routerConfig: r),
              reducedMotion: true,
              overrides: [
                signedInProvider.overrideWithValue(true),
                launchStoreProvider.overrideWithValue(store),
                porcelainHomeProvider.overrideWithValue(false),
                basicsSaverProvider.overrideWithValue(FakeSaver()),
                codeVerifierProvider.overrideWithValue(FakeVerifier()),
                onlineProvider.overrideWith((ref) => Stream.value(true)),
              ],
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));
      }

      await launch(MemoryLaunchStore()..basicsDraft = const BasicsDraft(first: 'Priya').toJson());
      expect(find.byType(PzAboutScreen), findsOneWidget);
      expect(tester.widget<EditableText>(nameInput).controller.text, 'Priya');

      await launch(
        MemoryLaunchStore()
          ..basicsDraft = const BasicsDraft().toJson()
          ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now()),
      );
      expect(find.byType(PzCodeScreen), findsOneWidget);

      await launch(
        MemoryLaunchStore()
          ..basicsDraft = const BasicsDraft().toJson()
          ..under13Until = clock.now().add(const Duration(days: 1)),
      );
      expect(find.byKey(const ValueKey('home')), findsOneWidget);
    });
  });

  group('from the code screen', () {
    testWidgets('verified: “Verified” plays, then About you fades in; no way back to the code', (tester) async {
      setPhone(tester, const Size(390, 844));
      final store = MemoryLaunchStore();
      final r = GoRouter(
        initialLocation: Routes.code,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.getStarted, builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.code, pageBuilder: codePage),
          GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
        ],
      );
      store.pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now());
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          overrides: [
            launchStoreProvider.overrideWithValue(store),
            porcelainHomeProvider.overrideWithValue(false),
            codeVerifierProvider.overrideWithValue(FakeVerifier()),
            phoneCodeSenderProvider.overrideWithValue(FakeSender(next: const CodeSent())),
            basicsSaverProvider.overrideWithValue(FakeSaver()),
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            // a new account: setup starts at About you (GI-05)
            accountServiceProvider.overrideWithValue(FakeAccountService()),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.enterText(codeInput, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(PzAboutScreen), findsNothing, reason: 'Verified is still playing');
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.byType(PzAboutScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.byType(PzCodeScreen), findsNothing);
      expect(store.pendingCode, isNull);
      expect(r.canPop(), isFalse);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('the short name, on its own (G7)', () {
    ShortName of(String raw, {String? picked}) => ShortNames.of(raw, picked: picked);
    List<String> split(String raw, {String? picked}) => [of(raw, picked: picked).called, of(raw, picked: picked).rest];

    test('one word is used as it is; a whole name gives the first name and keeps the rest', () {
      expect(split('Priya'), ['Priya', '']);
      expect(split('priya sharma'), ['Priya', 'Sharma']);
      expect(of('Priya Sharma').choices, ['Priya', 'Priya Sharma']);
      expect(of('Priya').shortened, isFalse);
      expect(of('Priya Sharma').shortened, isTrue);
    });

    test('titles at the start are dropped, never a name that only looks like one', () {
      for (final t in ['Dr', 'Dr.', 'dr', 'Mr', 'Mrs.', 'Ms', 'Shri', 'SMT.', 'Kumari', 'Sardar']) {
        expect(split('$t Priya Sharma'), ['Priya', 'Sharma'], reason: t);
      }
      expect(split('Dr. Mrs. Priya'), ['Priya', '']);
      expect(split('Priya Kumari'), ['Priya', 'Kumari'], reason: 'a surname, not a title');
      expect(split('Kumari'), ['Kumari', ''], reason: 'her name, not a title');
    });

    test('a single letter is an initial: K. Priya, K Priya, Priya K and K.Priya give Priya', () {
      expect(split('K. Priya'), ['Priya', 'K.']);
      expect(split('K Priya'), ['Priya', 'K']);
      expect(split('Priya K'), ['Priya', 'K']);
      expect(split('K.Priya'), ['Priya', 'K.']);
      expect(split('A.R. Rahman'), ['Rahman', 'A.R.']);
      expect(split('A. R.'), ['A. R.', ''], reason: 'only initials: kept as typed');
      expect(ShortNames.isInitial('K.'), isTrue);
      expect(ShortNames.isInitial('A.R.'), isTrue);
      expect(ShortNames.isInitial('Ma'), isFalse);
    });

    test('“Mary Ann Joseph” asks, and the pick decides', () {
      final m = of('Mary Ann Joseph');
      expect(
        [m.asks, m.called, m.choices],
        [
          true,
          '',
          ['Mary', 'Mary Ann', 'Mary Ann Joseph'],
        ],
      );
      expect(split('Mary Ann Joseph', picked: 'Mary Ann'), ['Mary Ann', 'Joseph']);
      expect(split('Mary Ann Joseph', picked: 'Mary'), ['Mary', 'Ann Joseph']);
      expect(split('Mary Ann Joseph', picked: 'Someone else'), ['', ''], reason: 'an old pick that no longer fits');
      expect(of('K. Priya Sharma').asks, isFalse, reason: 'one name after the first');
      expect(of('Priya K. Sharma').asks, isFalse, reason: 'an initial right after the first name');
    });

    test('bhai and ben stay: they are how people want to be called', () {
      expect(split('Rameshbhai Patel'), ['Rameshbhai', 'Patel']);
      expect(split('Priyaben'), ['Priyaben', '']);
      expect(split('Ramesh bhai Patel'), ['Ramesh bhai', 'Patel']);
      expect(split('Priya Ben Shah'), ['Priya Ben', 'Shah']);
    });

    test('G7-01: scripts are kept exactly', () {
      expect(split('प्रिया शर्मा'), ['प्रिया', 'शर्मा']);
      expect(split('પ્રિયા'), ['પ્રિયા', '']);
    });

    test('G7-05: only sure cases are turned away; real names that look unusual are kept', () {
      for (final bad in [
        'test',
        'Test User',
        'DUMMY',
        'fake name',
        'qwerty',
        'abc xyz',
        'Xxx',
        'Kkkk Patel',
        'Bitch',
      ]) {
        expect(NameRules.notReal(bad), isTrue, reason: bad);
      }
      for (final ok in [
        'Priya',
        'Mary Ann Joseph',
        'K. Priya',
        'Rameshbhai Patel',
        'Bar',
        'Dick Fernandes',
        'Randi',
        'Niki Lauda',
        'Aa',
        'Ali',
        'Bo',
        'Testa',
        'प्रिया शर्मा',
        'O’Brien',
        'Jean-Luc',
      ]) {
        expect(NameRules.notReal(ok), isFalse, reason: ok);
      }
    });

    test('G7-03: each part fits what the server keeps (40)', () {
      expect(of('Priya ${'x' * 40}').fits, isTrue);
      expect(of('Priya ${'x' * 41}').fits, isFalse);
      expect(of('x' * 41).fits, isFalse);
    });
  });

  group('the rules, on their own', () {
    test('ages are counted as the server counts them: a birthday counts from the 1st of its month (BM-01)', () {
      final t = DateTime.utc(2026, 11, 27);
      expect(ageFrom(const BirthMonth(2004, 3), t), 22);
      expect(ageFrom(const BirthMonth(2004, 11), t), 22);
      expect(ageFrom(const BirthMonth(2004, 12), t), 21);
      expect(ageFrom(const AgeOnly(52), t), 52);
    });

    test('today is India’s date (IST)', () {
      expect(istToday(DateTime.utc(2026, 11, 30, 19)), DateTime.utc(2026, 12, 1));
      expect(istToday(DateTime.utc(2026, 11, 30, 18, 29)), DateTime.utc(2026, 11, 30));
    });

    test('GI-40: future dates and this year are caught before anything is sent', () {
      final t = DateTime.utc(2026, 11, 27);
      expect(checkBirth(const BirthMonth(2026, 12), t), BirthCheck.future);
      expect(checkBirth(const BirthMonth(2027, 1), t), BirthCheck.future);
      expect(checkBirth(const BirthMonth(2026, 3), t), BirthCheck.thisYear);
      expect(checkBirth(const BirthMonth(2025, 12), t), BirthCheck.ok);
    });

    test('names: any script, with the marks names use; not digits or symbols', () {
      for (final ok in ['Priya', 'प्रिया', 'ਪ੍ਰਿਯਾ', 'Mary-Ann', 'D’Souza', "O'Brien", 'K. Ramesh', 'Ánh']) {
        expect(NameRules.ok(ok), isTrue, reason: ok);
        expect(NameRules.letters(ok), isTrue, reason: ok);
      }
      for (final bad in ['Priya2', 'p@riya', '-Priya', '.', 'Priya 🙂', 'a' * 41]) {
        expect(NameRules.ok(bad), isFalse, reason: bad);
      }
      expect(NameRules.letters('a' * 60), isTrue, reason: 'length is checked per part');
      expect(NameRules.bad(''), isFalse); // empty is not a mistake, just not done yet
      expect(NameRules.tidy('  priya   shah '), 'Priya Shah');
      expect(NameRules.tidy('van der Berg'), 'van der Berg'); // typed with care: kept exactly
    });

    test('what is sent: names tidied, an empty last name as nothing, an estimate as an age', () {
      final p = const Basics(
        firstName: ' priya ',
        lastName: '  ',
        gender: Gender.another,
        birth: AgeOnly(40),
      ).toParams();
      expect(p, {
        'first_name': 'Priya',
        'last_name': null,
        'gender': 'another',
        'birth_year': null,
        'birth_month': null,
        'age': 40,
        'confirm_over_100': false,
      });
      expect(const Basics.birthOnly(BirthMonth(2017, 4)).toParams()['first_name'], isNull);
    });

    test('the server’s answers, in plain words', () {
      PostgrestException e(String m) => PostgrestException(message: m, code: '22023');
      expect(saveResultFor(e('age_blocked')), isA<TooYoung>());
      expect((saveResultFor(e('exact_birth_needed')) as SaveRefused).kind, Refusal.exactBirthNeeded);
      expect((saveResultFor(e('birth_date_locked')) as SaveRefused).kind, Refusal.birthLocked);
      expect((saveResultFor(e('confirm_age')) as SaveRefused).kind, Refusal.confirmAge);
      expect((saveResultFor(e('birth_invalid')) as SaveRefused).kind, Refusal.birthInvalid);
      expect((saveResultFor(e('name_needed')) as SaveRefused).kind, Refusal.nameNeeded);
      // not there yet (not deployed), signed out, anything else: try again
      final missing = saveResultFor(const PostgrestException(message: 'Could not find the function', code: 'PGRST202'));
      expect((missing as SaveFailed).message, SendCopy.unreachable);
      expect(saveResultFromReply({'result': 'under_13'}), isA<TooYoung>());
      final ok = saveResultFromReply({'result': 'ok', 'next_step': 'parent', 'age_band': '13-17'}) as Saved;
      expect([ok.nextStep, ok.teen], ['parent', true]);
    });

    test('a draft survives the round trip, with the short name picked', () {
      const d = BasicsDraft(
        step: 'gender',
        first: 'Mary Ann Joseph',
        month: 3,
        year: 2004,
        gender: Gender.undisclosed,
        called: 'Mary Ann',
      );
      final back = BasicsDraft.fromJson(d.toJson())!;
      expect(
        [back.step, back.first, back.month, back.year, back.gender, back.called],
        ['gender', 'Mary Ann Joseph', 3, 2004, Gender.undisclosed, 'Mary Ann'],
      );
      expect(BasicsDraft.fromJson('not json'), isNull);
    });
  });
}
