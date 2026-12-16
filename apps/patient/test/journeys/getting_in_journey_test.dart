import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart' show SendCopy;
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/today/today.dart' show TodayCopy;
import 'package:apnedoctors/features/today/today_screen.dart';
import 'package:apnedoctors/features/you/you.dart' show YouCopy;
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/screens/patient/p1_your_rules.dart';

import '../support/about_driver.dart' show nameInput;
import '../support/code_driver.dart' show codeInput;
import '../support/fonts.dart';
import '../support/returning_driver.dart';

/// Whole journeys through the real app: the production route table, every real screen, one stand-in account on a
/// stand-in server that keeps the server's own setup order and refusals. Each test is a person getting in, start to
/// finish, with the hand-offs between screens checked as they happen (docs/product/specs/getting-in.md).
void main() {
  setUpAll(loadAppFonts);

  testWidgets('J-01 a woman, first open to Today: every step saved on the server, in order, and the phone agrees', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server, store: MemoryLaunchStore()..openedBefore = true);
    await play(tester, 2);

    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '98765 43210');
    expect(server.log, ['send 9876543210']);
    expect(f.store.pendingCode, isNotNull, reason: 'a code waiting survives closing the app (GI-29)');

    await typeCode(tester, server.code);
    expect(where(f), Routes.aboutYou);
    expect(f.store.pendingCode, isNull);
    expect(f.store.onboardingStep, 'basics');

    await aboutYou(tester, name: 'Priya Sharma', gender: Gender.woman);
    expect(where(f), Routes.consent);
    expect(
      [server.first, server.last, server.gender, server.step],
      ['Priya', 'Sharma', Gender.woman, OnboardingStep.dataConsent],
    );
    expect(f.store.onboardingStep, 'data_consent');
    expect(find.text('PRIYA’S RULES'), findsOneWidget, reason: 'the name About you saved, on her card');

    await agreeToRules(tester);
    expect(server.cared, isTrue);
    expect(server.uses, (improve: false, research: false), reason: 'the optional uses stay off unless turned on');
    expect(where(f), Routes.space);

    // her space: confirmed once with Aadhaar, then where she is, then on
    await go(tester, find.text(SpaceCopy.open));
    expect(find.text(SpaceCopy.chooseFile), findsOneWidget);
    await go(tester, find.text(SpaceCopy.chooseFile));
    await tester.enterText(find.byType(EditableText).last, '1234');
    await tester.pump();
    await go(tester, find.text(SpaceCopy.confirm));
    await go(tester, find.text(HerStage.periods.label));
    await go(tester, find.text(SpaceCopy.next));
    expect(server.space, SpaceKind.her);
    await go(tester, find.text(SpaceCopy.later), 1400);
    expect(where(f), Routes.card);

    await emptyCard(tester);
    expect(server.card, isNotNull);
    expect(where(f), Routes.notify);

    await go(tester, find.text(NotifyCopy.turnOn), 1500);
    await go(tester, find.text(NotifyCopy.next), 1500);
    await play(tester, 4);
    expect(where(f), Routes.today);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(tester.widget<TodayScreen>(find.byType(TodayScreen)).firstName, 'Priya');

    expect(server.step, OnboardingStep.done);
    expect(server.osAllowed, isTrue);
    expect(f.store.onboardingStep, 'done');
    expect(server.log, [
      'send 9876543210',
      'verify 482913',
      'load',
      'set_basics',
      'agree_to_care',
      'my_gender_check',
      'verify-woman',
      'set_my_space her',
      'save_emergency_card',
      'save_notification_choices',
    ]);
    expect(f.memory.value?.first, 'Priya', reason: 'Welcome back will know her');
  });

  testWidgets('J-02 a man: his space, a card with his blood group and Mumma on it, notifications not now', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Arjun', gender: Gender.man, yearsAgo: 30);
    expect(find.text('ARJUN’S RULES'), findsOneWidget);
    await agreeToRules(tester);
    expect(where(f), Routes.space);
    await go(tester, find.text(SpaceCopy.open), 1400);
    expect(server.space, SpaceKind.his);
    await go(tester, find.text(SpaceCopy.next), 1400);
    expect(where(f), Routes.card);

    await go(tester, find.bySemanticsLabel(BloodGroup.bPos.spoken));
    await go(tester, find.text(CardCopy.next));
    await go(tester, find.text(CardCopy.skipList));
    await go(tester, find.text(CardCopy.skipList));
    await go(tester, find.bySemanticsLabel(Relation.mumma.label), 300);
    await tester.enterText(find.byType(EditableText).at(0), 'Asha');
    await tester.enterText(find.byType(EditableText).at(1), '98765 43210');
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, find.text(CardCopy.addContact));
    await go(tester, find.text(CardCopy.next));
    await go(tester, find.text(CardCopy.save), 1500);
    expect(server.card?.blood, BloodGroup.bPos);
    expect([for (final c in server.card!.contacts) '${c.name} ${c.phone}'], ['Asha 9876543210']);
    expect(EmergencyCard.decode(f.store.emergencyCard)?.blood, BloodGroup.bPos, reason: 'kept on the phone too');
    await go(tester, find.text(CardCopy.next));
    await play(tester, 2);

    expect(where(f), Routes.notify);
    await go(tester, find.text(NotifyCopy.notNow), 1500);
    await go(tester, find.text(NotifyCopy.next), 1500);
    await play(tester, 4);
    expect(where(f), Routes.today);
    expect(tester.widget<TodayScreen>(find.byType(TodayScreen)).kind, SpaceKind.his);
    expect(server.step, OnboardingStep.done);
  });

  testWidgets('J-03 a teen: About you, a parent says yes on their own phone, then the rules and on', (tester) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Aarav', gender: Gender.man, yearsAgo: 15);
    expect(where(f), Routes.parent);
    expect(server.step, OnboardingStep.parent);
    expect(server.cared, isFalse);

    await tester.enterText(find.byType(EditableText).first, '98765 43210');
    await tester.pump();
    await go(tester, find.text(ParentCopy.ask));
    await play(tester, 2);
    expect(server.parentConsent, ParentConsent.pending);
    await go(tester, find.text(ParentCopy.sent));
    await play(tester, 2);
    expect(find.text(ParentCopy.askedLine(server.parentPhone!)), findsOneWidget);

    // the parent signs in on their phone and says yes; this page checks by itself
    server.parentSaysYes();
    await tester.pump(const Duration(seconds: 9));
    await play(tester, 2);
    await tester.pump(const Duration(seconds: 9));
    await play(tester, 2);
    await go(tester, find.text(ParentCopy.next));
    await play(tester, 2);
    expect(where(f), Routes.consent);
    expect(find.text('AARAV’S RULES'), findsOneWidget);
    await agreeToRules(tester);
    expect(server.cared, isTrue);
    expect(where(f), Routes.space);
  });

  testWidgets('J-04 under 13: only the birth month goes, nothing is kept, signed out; reopened, still See you at 13', (
    tester,
  ) async {
    final server = JourneyServer();
    final dialled = <String>[];
    final f = await pumpFlow(tester, server: server, dialled: dialled);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await tester.enterText(nameInput, 'Riya');
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, find.text(PzAboutCopy.next), 700);
    await rollYearTo(tester, clock.now().year - 10);
    await go(tester, find.text(PzAboutCopy.next), 700);
    await go(tester, find.text(PzAboutCopy.yes), 700);
    await play(tester, 2);
    expect(find.text(PzAboutCopy.seeYou), findsOneWidget);
    expect(find.text('Riya'), findsNothing);
    expect([server.first, server.gender, server.signedIn], [null, null, false]);
    expect(server.blockedUntil, isNotNull);
    expect(f.store.basicsDraft, isNull);
    expect(f.store.under13Until, isNotNull);
    await go(tester, find.bySemanticsLabel(RegExp('Childline')));
    expect(dialled, ['1098']);

    // closed and opened again: the lock holds; nothing else opens
    final again = await reopen(tester, f, server, 1);
    await play(tester, 2);
    expect(find.text(PzAboutCopy.seeYou), findsOneWidget);
    expect(find.text(PzWelcomeCopy.getStarted), findsNothing);
    expect(where(again), '/');
  });

  testWidgets('J-05 closed at every step and opened again: back where they left off, phone and server agreeing', (
    tester,
  ) async {
    final server = JourneyServer();
    var f = await pumpFlow(tester, server: server);
    var n = 0;
    Future<void> reopenAt(String route) async {
      f = await reopen(tester, f, server, ++n);
      await play(tester, 3); // the launch check asks the account after 400 ms; nothing may move
      expect(where(f), route, reason: 'reopened #$n');
    }

    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '98765 43210');
    await reopenAt(Routes.code); // GI-29: the code waiting
    await typeCode(tester, server.code);
    expect(where(f), Routes.aboutYou);

    await tester.enterText(nameInput, 'Priya');
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, find.text(PzAboutCopy.next), 700);
    await reopenAt(Routes.aboutYou); // GI-05: what was typed comes back
    expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget, reason: 'on the step they were on');
    await rollYearTo(tester, clock.now().year - 22);
    await go(tester, find.text(PzAboutCopy.next), 700);
    await go(tester, find.text(PzAboutCopy.yes), 700);
    await go(tester, find.text(Gender.woman.label), 600);
    await go(tester, find.text(PzAboutCopy.next), 500);
    await play(tester, 3);
    expect(server.first, 'Priya');

    await reopenAt(Routes.consent);
    expect(find.text('PRIYA’S RULES'), findsOneWidget);
    await tester.drag(find.byType(YourRules), const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 900));
    await go(tester, find.text('I agree'));
    await play(tester, 2);
    await reopenAt(Routes.space); // agreed, closed before Continue

    await go(tester, find.text(SpaceCopy.notNow), 1400);
    expect(where(f), Routes.card);
    await reopenAt(Routes.card);

    await emptyCard(tester);
    expect(where(f), Routes.notify);
    await reopenAt(Routes.notify);

    await go(tester, find.text(NotifyCopy.notNow), 1500);
    await go(tester, find.text(NotifyCopy.next), 1500);
    await play(tester, 4);
    await reopenAt(Routes.today);
    expect(tester.widget<TodayScreen>(find.byType(TodayScreen)).firstName, 'Priya');
    expect(server.step, OnboardingStep.done);
    expect(server.log.where((l) => l == 'set_basics' || l == 'agree_to_care'), [
      'set_basics',
      'agree_to_care',
    ], reason: 'nothing was sent twice');
  });

  testWidgets('J-06 the network drops at every server step: words that say what to do, nothing half-saved, and on', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);

    // the code can't be sent
    server.down = true;
    await sendCode(tester, f, '98765 43210');
    expect(where(f), Routes.getStarted);
    expect(find.text(SendCopy.unreachable), findsOneWidget);
    server.down = false;
    await go(tester, find.text(PzNumberCopy.send));
    await play(tester, 2);
    expect(where(f), Routes.code);

    // the account can't be read just after the code: never a guess (GI-114)
    server.down = true;
    final verifyDown = server.log.length;
    await typeCode(tester, server.code);
    expect(server.log.sublist(verifyDown), ['verify 482913']);
    expect(find.text(SendCopy.unreachable), findsOneWidget, reason: 'the code check itself failed');
    server.down = false;
    await tester.enterText(codeInput, '');
    await tester.pump();
    await typeCode(tester, server.code);
    expect(where(f), Routes.aboutYou);

    // About you can't save: said, and Next tries again
    server.down = true;
    await aboutYou(tester, name: 'Priya', gender: Gender.woman);
    expect(where(f), Routes.aboutYou);
    expect(find.text(SendCopy.unreachable), findsOneWidget);
    expect(server.first, isNull);
    server.down = false;
    await go(tester, find.text(PzAboutCopy.next), 500);
    await play(tester, 3);
    expect(where(f), Routes.consent);

    // the rules can't be recorded: nothing signs
    server.down = true;
    await tester.drag(find.byType(YourRules), const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 900));
    await go(tester, find.text('I agree'));
    expect(find.text(SendCopy.unreachable), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    expect([server.cared, f.store.onboardingStep], [false, 'data_consent']);
    server.down = false;
    await go(tester, find.text('I agree'));
    await play(tester, 2);
    await go(tester, find.text('Continue'));
    await play(tester, 2);
    expect(where(f), Routes.space);

    // the space can't be saved
    server.down = true;
    await go(tester, find.text(SpaceCopy.notNow), 1400);
    expect(where(f), Routes.space);
    expect(find.text(SendCopy.unreachable), findsOneWidget);
    server.down = false;
    await go(tester, find.text(SpaceCopy.notNow), 1400);
    expect(where(f), Routes.card);

    // the card can't be saved: kept on the phone, said so
    server.down = true;
    await go(tester, find.text(CardCopy.skipBlood));
    await go(tester, find.text(CardCopy.skipList));
    await go(tester, find.text(CardCopy.skipList));
    await go(tester, find.text(CardCopy.skipContacts));
    await go(tester, find.text(CardCopy.save), 1500);
    expect(find.text(CardCopy.notSaved), findsOneWidget);
    expect(f.store.emergencyCard, isNotNull);
    expect(server.card, isNull);
    server.down = false;
    await go(tester, find.text(CardCopy.save), 1500);
    await go(tester, find.text(CardCopy.next));
    await play(tester, 2);
    expect(where(f), Routes.notify);

    // notifications can't be saved
    server.down = true;
    await go(tester, find.text(NotifyCopy.notNow), 1500);
    expect(find.text(NotifyCopy.notSaved), findsOneWidget);
    server.down = false;
    await go(tester, find.text(NotifyCopy.notNow), 1500);
    await go(tester, find.text(NotifyCopy.next), 1500);
    await play(tester, 4);
    expect(where(f), Routes.today);
    expect(server.step, OnboardingStep.done);
  });

  testWidgets('J-07 Back and Change between screens: the number travels, the code screen comes back, nothing breaks', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await go(tester, find.bySemanticsLabel('Back'));
    await play(tester, 2);
    expect(where(f), '/');
    expect(find.text(PzWelcomeCopy.getStarted), findsOneWidget);

    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '98765 43210');
    expect(where(f), Routes.code);
    // the wrong number: Change goes back to it, still typed
    await go(tester, find.text('Change'));
    await play(tester, 2);
    expect(where(f), Routes.getStarted);
    expect(find.text('98765 43210'), findsWidgets);
    await tester.enterText(find.byType(EditableText).first, '91234 56789');
    await tester.pump();
    await go(tester, find.text(PzNumberCopy.send));
    await play(tester, 2);
    expect(where(f), Routes.code);
    expect(server.phone, '9123456789');

    // the phone's own back on the code screen: the number again, never a blank page
    await tester.binding.handlePopRoute();
    await play(tester, 2);
    expect(where(f), Routes.getStarted);
    await go(tester, find.text(PzNumberCopy.send));
    await play(tester, 2);
    await typeCode(tester, server.code);
    expect(where(f), Routes.aboutYou);

    // signed in, the code is behind them: the phone's back never returns to it
    await tester.binding.handlePopRoute();
    await play(tester, 2);
    expect(where(f), Routes.aboutYou);
    // About you's own back, from born: the name is still there
    await tester.enterText(nameInput, 'Priya');
    await tester.pump(const Duration(milliseconds: 300));
    await go(tester, find.text(PzAboutCopy.next), 700);
    await go(tester, find.bySemanticsLabel('Back'), 700);
    expect(find.text(PzAboutCopy.nameQuestion), findsOneWidget);
    expect(find.text('Priya'), findsWidgets);
  });

  testWidgets('J-08 Sign in with a number that has no account: nothing made, nothing said; Create an account goes on', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await go(tester, find.text(PzWelcomeCopy.signIn));
    await play(tester, 2);
    expect(where(f), Routes.signIn);
    await sendCode(tester, f, '98765 43210');
    expect(server.log, ['send 9876543210 (sign in)']);
    await typeCode(tester, server.code);
    expect(where(f), Routes.code, reason: 'no account: the code can never match (GI-34)');
    expect(server.exists, isFalse);
    await go(tester, find.bySemanticsLabel('New here? Create an account'));
    await play(tester, 2);
    expect(where(f), Routes.getStarted);
    expect(find.text('98765 43210'), findsWidgets, reason: 'the number came along (GI-117)');
    await go(tester, find.text(PzNumberCopy.send));
    await play(tester, 2);
    await typeCode(tester, server.code);
    expect(where(f), Routes.aboutYou);
    expect(server.exists, isTrue);
  });

  testWidgets('J-09 a new phone, the account set up on another: Sign in lands on Today as her, with her card', (
    tester,
  ) async {
    final server = JourneyServer()
      ..exists = true
      ..first = 'Priya'
      ..gender = Gender.woman
      ..space = SpaceKind.her
      ..cared = true
      ..card = const EmergencyCard(blood: BloodGroup.oNeg)
      ..step = OnboardingStep.done;
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await go(tester, find.text(PzWelcomeCopy.signIn));
    await play(tester, 2);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    expect(where(f), Routes.today);
    final today = tester.widget<TodayScreen>(find.byType(TodayScreen));
    expect([today.firstName, today.kind], ['Priya', SpaceKind.her]);
    expect(EmergencyCard.decode(f.store.emergencyCard)?.blood, BloodGroup.oNeg);
    expect(f.store.onboardingStep, 'done');
  });

  testWidgets(
    'J-10 a new phone mid-setup: the next step, as him; then setup moves on elsewhere and this phone follows',
    (tester) async {
      final server = JourneyServer()
        ..exists = true
        ..first = 'Arjun'
        ..gender = Gender.man
        ..cared = true
        ..step = OnboardingStep.space;
      var f = await pumpFlow(tester, server: server);
      await play(tester, 2);
      await go(tester, find.text(PzWelcomeCopy.signIn));
      await play(tester, 2);
      await sendCode(tester, f, '98765 43210');
      await typeCode(tester, server.code);
      expect(where(f), Routes.space);
      expect(find.text(SpaceCopy.open), findsOneWidget);
      // he finishes the card on his other phone; this one, opened again, goes on to where the account is
      server
        ..space = SpaceKind.his
        ..step = OnboardingStep.notifications;
      f = await reopen(tester, f, server, 1);
      await play(tester, 3);
      expect(where(f), Routes.notify);
      expect(f.store.onboardingStep, 'notifications');
    },
  );

  testWidgets('J-11 signed out from Today, then back in: Welcome back by name, one code, Today again', (tester) async {
    final server = JourneyServer();
    var f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Priya', gender: Gender.woman);
    await agreeToRules(tester);
    await go(tester, find.text(SpaceCopy.notNow), 1400);
    await emptyCard(tester);
    await go(tester, find.text(NotifyCopy.notNow), 1500);
    await go(tester, find.text(NotifyCopy.next), 1500);
    await play(tester, 4);
    expect(where(f), Routes.today);

    // your photo → You → Sign out
    await go(tester, find.bySemanticsLabel(TodayCopy.you));
    await play(tester, 2);
    expect(where(f), Routes.you);
    await go(tester, find.text(YouCopy.signOut));
    await play(tester, 3);
    expect(server.signedIn, isFalse);
    expect(f.store.onboardingStep, isNull, reason: 'nothing personal stays on the phone (GI-116)');
    expect(find.textContaining('Priya'), findsWidgets, reason: 'Welcome back greets her by name');

    // closed and opened: Welcome back, Continue sends one code, Today
    f = await reopen(tester, f, server, 1);
    await play(tester, 2);
    expect(find.textContaining('Priya'), findsWidgets);
    final sends = server.log.where((l) => l.startsWith('send')).length;
    await go(tester, find.textContaining('Continue as'));
    await play(tester, 2);
    expect(server.log.where((l) => l.startsWith('send')).length, sends + 1);
    expect(server.log.last, 'send 9876543210 (sign in)', reason: 'Welcome back never makes an account (GI-24)');
    await typeCode(tester, server.code);
    expect(where(f), Routes.today);
  });

  testWidgets('J-13 every button tapped twice fast: each thing reaches the server once and each page opens once', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    Future<void> twice(Finder finder, [int ms = 900]) async {
      await tester.ensureVisible(finder.first);
      await tester.pump();
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
    }

    await twice(find.text(PzWelcomeCopy.getStarted));
    await play(tester, 2);
    expect(where(f), Routes.getStarted);
    await tester.enterText(find.byType(EditableText).first, '98765 43210');
    await tester.pump();
    await twice(find.text(PzNumberCopy.send));
    await play(tester, 2);
    expect(server.log.where((l) => l.startsWith('send')), hasLength(1));
    await typeCode(tester, server.code);
    expect(server.log.where((l) => l.startsWith('verify')), hasLength(1));
    expect(where(f), Routes.aboutYou);

    await tester.enterText(nameInput, 'Priya');
    await tester.pump(const Duration(milliseconds: 300));
    await twice(find.text(PzAboutCopy.next), 700);
    expect(find.text(PzAboutCopy.birthQuestion), findsOneWidget, reason: 'one step on, not two');
    expect(find.text(PzAboutCopy.yes), findsNothing, reason: 'the second tap never asks about a birth not chosen');
    await rollYearTo(tester, clock.now().year - 22);
    await twice(find.text(PzAboutCopy.next), 700);
    await twice(find.text(PzAboutCopy.yes), 700);
    await go(tester, find.text(Gender.woman.label), 600);
    await twice(find.text(PzAboutCopy.next), 500);
    await play(tester, 3);
    expect(server.log.where((l) => l == 'set_basics'), hasLength(1));
    expect(where(f), Routes.consent);

    await tester.drag(find.byType(YourRules), const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 900));
    await twice(find.text('I agree'));
    await waitFor(tester, find.text('Continue'));
    expect(server.log.where((l) => l == 'agree_to_care'), hasLength(1));
    await twice(find.text('Continue'));
    await play(tester, 2);
    expect(where(f), Routes.space);

    await twice(find.text(SpaceCopy.notNow), 1400);
    expect(server.log.where((l) => l == 'skip space'), hasLength(1), reason: '${server.log}');
    expect(where(f), Routes.card);
    await go(tester, find.text(CardCopy.skipBlood));
    await go(tester, find.text(CardCopy.skipList));
    await go(tester, find.text(CardCopy.skipList));
    await go(tester, find.text(CardCopy.skipContacts));
    await twice(find.text(CardCopy.save), 1500);
    expect(server.log.where((l) => l == 'save_emergency_card'), hasLength(1));
    await twice(find.text(CardCopy.next));
    await play(tester, 2);
    expect(where(f), Routes.notify);
    await twice(find.text(NotifyCopy.notNow), 1500);
    expect(server.log.where((l) => l == 'save_notification_choices'), hasLength(1));
    await twice(find.text(NotifyCopy.next), 1500);
    await play(tester, 4);
    expect(where(f), Routes.today);
    expect(find.byType(TodayScreen), findsOneWidget);
    // one Today, and nothing under it to go back to
    expect(f.router.canPop(), isFalse);
  });

  testWidgets(
    'J-14 a teen closes the app while waiting; the parent says yes meanwhile; opened again, on to the rules',
    (tester) async {
      final server = JourneyServer();
      var f = await pumpFlow(tester, server: server);
      await play(tester, 2);
      await welcomeToNumber(tester, f);
      await sendCode(tester, f, '9123456789');
      await typeCode(tester, server.code);
      await aboutYou(tester, name: 'Meera', gender: Gender.woman, yearsAgo: 16);
      await tester.enterText(find.byType(EditableText).first, '98765 43210');
      await tester.pump();
      await go(tester, find.text(ParentCopy.ask));
      await play(tester, 2);
      await go(tester, find.text(ParentCopy.sent));
      await play(tester, 2);

      // closed while waiting: opened again on the request, where it stands
      f = await reopen(tester, f, server, 1);
      await play(tester, 3);
      expect(where(f), Routes.parent);
      expect(find.text(ParentCopy.askedLine(server.parentPhone!)), findsOneWidget);

      // closed again; the parent says yes while the app is shut
      server.parentSaysYes();
      f = await reopen(tester, f, server, 2);
      await play(tester, 4);
      expect(where(f), Routes.consent, reason: 'the account said the yes came; the phone follows (GI-07)');
      expect(find.text('MEERA’S RULES'), findsOneWidget);
      await agreeToRules(tester);
      expect(server.cared, isTrue);
      expect(where(f), Routes.space);
    },
  );

  testWidgets('J-15 chose Woman, Aadhaar says otherwise: her space stays closed, his space opens, setup goes on', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await pumpFlow(tester, server: server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Rahul', gender: Gender.woman);
    server.gender = Gender.man; // what the Aadhaar file says, which the server trusts
    await agreeToRules(tester);
    await go(tester, find.text(SpaceCopy.open));
    await go(tester, find.text(SpaceCopy.chooseFile));
    await tester.enterText(find.byType(EditableText).last, '1234');
    await tester.pump();
    await go(tester, find.text(SpaceCopy.confirm));
    expect(server.space, isNull, reason: 'her space never opened');
    await go(tester, find.text(SpaceCopy.open), 1400);
    expect(server.space, SpaceKind.his);
    await go(tester, find.text(SpaceCopy.next), 1400);
    expect(where(f), Routes.card);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    testWidgets('J-12 the whole way in at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%, with '
        'motion: nothing overflows, every button is reachable', (tester) async {
      final server = JourneyServer();
      final f = await pumpFlow(tester, server: server, size: size, textScale: scale, reduced: false);
      await play(tester, 6);
      await welcomeToNumber(tester, f);
      await sendCode(tester, f, '98765 43210');
      await typeCode(tester, server.code);
      await aboutYou(tester, name: 'Priya Sharma', gender: Gender.woman);
      expect(where(f), Routes.consent);
      await agreeToRules(tester);
      expect(where(f), Routes.space);
      await go(tester, find.text(SpaceCopy.notNow), 1400);
      await emptyCard(tester);
      expect(where(f), Routes.notify);
      await go(tester, find.text(NotifyCopy.turnOn), 1500);
      await go(tester, find.text(NotifyCopy.next), 1500);
      await play(tester, 6);
      expect(where(f), Routes.today);
      expect(server.step, OnboardingStep.done);
    });
  }
}

/// Closes the app and opens it again: the same phone (its store and remembered account), the same server.
Future<AppFlow> reopen(WidgetTester tester, AppFlow before, JourneyServer server, int n) => pumpFlow(
  tester,
  server: server,
  store: before.store,
  remembered: before.memory.value,
  signedIn: server.signedIn,
  restore: true,
  key: ValueKey('launch $n'),
);

// ---- the steps a person takes ------------------------------------------------------------------------------------

/// Taps what [f] finds (scrolled into view first) and lets the move play.
Future<void> go(WidgetTester tester, Finder f, [int ms = 900]) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> welcomeToNumber(WidgetTester tester, AppFlow f) async {
  await go(tester, find.text(PzWelcomeCopy.getStarted));
  await play(tester, 2);
  expect(where(f), Routes.getStarted);
}

Future<void> sendCode(WidgetTester tester, AppFlow f, String number) async {
  await tester.enterText(find.byType(EditableText).first, number);
  await tester.pump();
  await go(tester, find.text(PzNumberCopy.send));
  await play(tester, 2);
}

Future<void> typeCode(WidgetTester tester, String code) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.enterText(codeInput, code);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1700));
  await play(tester, 4);
}

/// About you: the name, the born wheels rolled to [yearsAgo] (March), Yes on the sheet, the gender, saved.
Future<void> aboutYou(WidgetTester tester, {required String name, required Gender gender, int yearsAgo = 22}) async {
  await tester.enterText(nameInput, name);
  await tester.pump(const Duration(milliseconds: 300));
  await go(tester, find.text(PzAboutCopy.next), 700);
  await rollYearTo(tester, clock.now().year - yearsAgo);
  await go(tester, find.text(PzAboutCopy.next), 700);
  await go(tester, find.text(PzAboutCopy.yes), 700);
  if (gender == Gender.another || gender == Gender.undisclosed) {
    await go(tester, find.text(PzAboutCopy.otherGenders), 700);
  }
  await go(tester, find.text(gender.label), 600);
  await go(tester, find.text(PzAboutCopy.next), 500);
  await play(tester, 3);
}

/// Rolls the year wheel one row at a time until it reads [year].
Future<void> rollYearTo(WidgetTester tester, int year) async {
  for (var i = 0; i < 6 && find.bySemanticsLabel(PzAboutCopy.year).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
  int now() => int.parse(tester.getSemantics(find.bySemanticsLabel(PzAboutCopy.year)).value);
  final wheel = find.byType(ListWheelScrollView).last;
  for (var i = 0; i < 120 && now() != year; i++) {
    await tester.drag(wheel, Offset(0, now() < year ? -44 : 44));
    await tester.pumpAndSettle();
  }
  expect(now(), year);
}

/// Your rules: I agree, the name signs, Continue.
Future<void> agreeToRules(WidgetTester tester) async {
  await tester.drag(find.byType(YourRules), const Offset(0, -900));
  await tester.pump(const Duration(milliseconds: 900));
  await go(tester, find.text('I agree'));
  await waitFor(tester, find.text('Continue')); // the name signs, then each number ticks
  await go(tester, find.text('Continue'));
  await play(tester, 2);
}

/// Pumps until [f] finds something (at most [seconds]); fails if it never does.
Future<void> waitFor(WidgetTester tester, Finder f, {int seconds = 6}) async {
  for (var i = 0; i < seconds * 4 && f.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(f, findsWidgets);
}

/// The emergency card with nothing known yet: every step skipped, then saved.
Future<void> emptyCard(WidgetTester tester) async {
  await go(tester, find.text(CardCopy.skipBlood));
  await go(tester, find.text(CardCopy.skipList));
  await go(tester, find.text(CardCopy.skipList));
  await go(tester, find.text(CardCopy.skipContacts));
  await go(tester, find.text(CardCopy.save), 1500);
  await go(tester, find.text(CardCopy.next));
  await play(tester, 2);
}
