import 'dart:convert';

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
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/you/you.dart' show YouCopy;
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/screens/live.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p1_parent_yes.dart' show ParentYes;
import 'package:apnedoctors/screens/patient/p1_sign_in.dart' show NoAccountWords;
import 'package:apnedoctors/screens/patient/p1_your_rules.dart';

import '../support/about_driver.dart' show nameInput;
import '../support/code_driver.dart' show codeInput;
import '../support/fonts.dart';
import '../support/journey_steps.dart';
import '../support/returning_driver.dart';

/// Whole journeys through the real app: the production route table, every real screen, one stand-in account on a
/// stand-in server that keeps the server's own setup order and refusals. Each test is a person getting in, start to
/// finish, in the plan's order (deep 01: the number, the code, About you, a parent's okay for a teen, your rules, your
/// health, medicines and who to call, your day, ABHA, your records, your apps, your assistant, notifications,
/// entering, the first Today), with the hand-offs between screens checked as they happen.
void main() {
  setUpAll(loadAppFonts);

  journey('J-01 a woman, first open to Today: every step saved on the server, in order, and the phone agrees', (
    tester,
  ) async {
    final server = JourneyServer();
    final meds = FakeMedsService();
    final f = await startApp(tester, server, meds: meds);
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

    await yourHealth(tester, f, blood: 'B positive');
    await yourMedicines(tester, f, strip: 'Amoxicillin', strength: '500 mg');
    await whoToCall(tester, name: 'Asha', phone: '98240 11223');
    // the medical ID reached the account, with her blood group and who to call, and moved setup on
    expect(server.card?.blood, BloodGroup.bPos);
    expect(server.card?.contacts.single.name, 'Asha');
    expect(server.card?.contacts.single.relation, Relation.mumma);
    expect(server.step, OnboardingStep.notifications);
    expect(f.store.emergencyCard, isNotNull, reason: 'the card works without internet (SOS)');
    expect(LiveSetup.decode(f.store.setupDraft).strips.single.name, 'Amoxicillin', reason: 'kept as printed');

    await yourDay(tester, f);
    expect(meds.days[null], isNotNull, reason: 'her day reached the account (medicine moments)');
    await restOfSetup(tester, f);
    expect(server.step, OnboardingStep.done);
    expect(server.osAllowed, isTrue);
    expect(f.store.onboardingStep, 'done');

    await enterToday(tester, f);
    expect(find.byType(TodayHome), findsOneWidget);
    expect(find.textContaining('Priya'), findsWidgets, reason: 'greeted by the name she gave');
    expect(find.textContaining('Asha'), findsWidgets, reason: 'her brief comes from who she said to call');
    for (final sample in ['Mumma Asha', 'Dr Mehta', 'Rohan', 'Ba ', 'Amoxicillin 500']) {
      expect(find.textContaining(sample), findsNothing, reason: 'no sample person or medicine on her Today');
    }

    expect(server.log.take(6), [
      'send 9876543210',
      'verify 482913',
      'load',
      'set_basics',
      'agree_to_care',
      'skip space',
    ], reason: '${server.log}');
    for (final once in ['set_basics', 'agree_to_care', 'save_emergency_card', 'save_notification_choices']) {
      expect(server.log.where((l) => l == once), hasLength(1), reason: '$once once: ${server.log}');
    }
    expect(server.log.indexOf('save_emergency_card'), lessThan(server.log.indexOf('save_notification_choices')));
    expect(
      server.log.where((l) => l.contains('woman') || l.contains('gender')),
      isEmpty,
      reason: 'getting in never asks for Aadhaar; her space opens later, behind its own check',
    );
    expect(f.memory.value?.first, 'Priya', reason: 'Welcome back will know her');
  });

  journey('J-02 a man: his blood group and Mumma on his medical ID, notifications not now, Today', (tester) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Arjun', gender: Gender.man, yearsAgo: 30);
    expect(find.text('ARJUN’S RULES'), findsOneWidget);
    await agreeToRules(tester);

    await yourHealth(tester, f, blood: 'B positive');
    await yourMedicines(tester, f);
    await whoToCall(tester, name: 'Asha', phone: '98765 43210');
    expect(server.card?.blood, BloodGroup.bPos);
    expect([for (final c in server.card!.contacts) '${c.name} ${c.phone}'], ['Asha 9876543210']);
    expect(EmergencyCard.decode(f.store.emergencyCard)?.blood, BloodGroup.bPos, reason: 'kept on the phone too');

    await yourDay(tester, f);
    await restOfSetup(tester, f, notifications: false);
    expect(server.osAllowed, isFalse, reason: 'never asked the phone');
    expect(server.step, OnboardingStep.done);
    await enterToday(tester, f);
    expect(find.textContaining('Arjun'), findsWidgets);
    expect(server.space, isNull, reason: 'his space opens from Today when he wants it, never asked on the way in');
  });

  journey('J-03 a teen: the slip carries their name and age, a parent says yes on their own phone, then the rules', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Aarav Shah', gender: Gender.man, yearsAgo: 15);
    expect(where(f), '/s/G11');
    expect(server.step, OnboardingStep.parent);
    expect(server.cared, isFalse);
    expect(find.byType(ParentYes), findsOneWidget);
    expect(find.textContaining('Aarav, 15'), findsWidgets, reason: 'their own name on the slip, never a sample');
    expect(find.textContaining('Rohan'), findsNothing);

    final reader = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel('Your parent’s mobile number'), findsOneWidget, reason: 'a screen reader names it');
    reader.dispose();
    await tester.enterText(
      find.descendant(of: find.byType(ParentYes), matching: find.byType(EditableText)),
      '98240 11223',
    );
    await tester.pump();
    await go(tester, find.text('Send on WhatsApp'), 1200);
    expect(server.parentPhone?.national, '9824011223');
    expect(f.opened.single.host, 'wa.me', reason: 'the message goes from their own phone');
    expect(find.textContaining('SENT AT'), findsOneWidget);
    expect(find.text('Your parent said okay'), findsNothing);

    // the parent signs in on their phone and says yes; this page checks by itself
    server.parentSaysYes();
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Your parent said okay'), findsOneWidget);
    await go(tester, find.text('Continue'), 1200);
    await play(tester, 2);
    expect(where(f), Routes.consent);
    expect(find.text('AARAV’S RULES'), findsOneWidget);
    await agreeToRules(tester);
    expect(server.cared, isTrue);
    expect(where(f), '/s/G8');
  });

  journey('J-04 under 13: only the birth month goes, nothing is kept, signed out; reopened, still See you at 13', (
    tester,
  ) async {
    final server = JourneyServer();
    final dialled = <String>[];
    final f = await startApp(tester, server, dialled: dialled);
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

  journey('J-05 closed at every step and opened again: back where they left off, phone and server agreeing', (
    tester,
  ) async {
    final server = JourneyServer();
    var f = await startApp(tester, server);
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
    await signRules(tester);
    await reopenAt('/s/G8'); // agreed, closed before Continue

    await yourHealth(tester, f, blood: 'O negative');
    await reopenAt('/s/G9'); // the screen this phone reached
    await yourMedicines(tester, f);
    await reopenAt('/s/G9-call');
    await whoToCall(tester, name: 'Asha', phone: '98240 11223');
    expect(server.card?.blood, BloodGroup.oNeg, reason: 'what G8 kept on the phone came through the reopenings');
    await reopenAt('/s/MD17');

    await yourDay(tester, f);
    await reopenAt('/s/G13');
    await go(tester, find.text('Later'));
    await go(tester, find.text('Continue'));
    await go(tester, find.text('Later'));
    await go(tester, find.text('Continue'), 1200);
    expect(where(f), '/s/G16');
    await reopenAt('/s/G16');
    await go(tester, find.text('Not now'), 1200);
    await play(tester, 2);
    expect(where(f), '/s/EN');
    await reopenAt('/s/EN'); // setup is done; the phone's own setup work runs again till Today

    await enterToday(tester, f);
    await reopenAt('/s/G17');
    expect(find.textContaining('Priya'), findsWidgets);
    expect(server.step, OnboardingStep.done);
    for (final once in ['set_basics', 'agree_to_care', 'save_emergency_card', 'save_notification_choices']) {
      expect(server.log.where((l) => l == once), hasLength(1), reason: 'nothing sent twice: ${server.log}');
    }
  });

  journey('J-06 the network drops at every server step: words that say what to do, nothing half-saved, and on', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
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

    // your health and medicines stay on the phone while the network is gone; nobody waits on it
    server.down = true;
    await yourHealth(tester, f, blood: 'B positive');
    await yourMedicines(tester, f);
    // the medical ID can't reach the account: said, kept on the phone for SOS, and Continue tries again (GI-85)
    await whoToCall(tester, name: 'Asha', phone: '98240 11223');
    expect(where(f), '/s/G9-call', reason: 'nothing half-saved');
    expect(find.text(SendCopy.unreachable), findsOneWidget);
    expect(server.card, isNull);
    expect(EmergencyCard.decode(f.store.emergencyCard)?.blood, BloodGroup.bPos, reason: 'SOS works without it');
    server.down = false;
    await go(tester, find.text('Continue'), 1200);
    await play(tester, 2);
    expect(where(f), '/s/MD17');
    expect(server.card?.blood, BloodGroup.bPos);

    // notifications can't be saved: said; Not now again goes on
    await yourDay(tester, f);
    await go(tester, find.text('Later'));
    await go(tester, find.text('Continue'));
    await go(tester, find.text('Later'));
    await go(tester, find.text('Continue'), 1200);
    server.down = true;
    await go(tester, find.text('Not now'), 1200);
    expect(where(f), '/s/G16');
    expect(find.text(NotifyCopy.notSaved), findsOneWidget);
    server.down = false;
    await go(tester, find.text('Not now'), 1200);
    await play(tester, 2);
    await enterToday(tester, f);
    expect(server.step, OnboardingStep.done);
  });

  journey('J-07 Back and Change between screens: the number travels, the code screen comes back, nothing breaks', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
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

    // in the plan's setup, Back goes one screen back with what was given still there
    await go(tester, find.text(PzAboutCopy.next), 700);
    await go(tester, find.text(PzAboutCopy.next), 700);
    await go(tester, find.text(PzAboutCopy.yes), 700);
    await go(tester, find.text(Gender.woman.label), 600);
    await go(tester, find.text(PzAboutCopy.next), 500);
    await play(tester, 3);
    await agreeToRules(tester);
    await yourHealth(tester, f, blood: 'A positive');
    await tester.binding.handlePopRoute();
    await play(tester, 2);
    expect(where(f), '/s/G8');
    await go(tester, find.text('Continue'));
    await play(tester, 2);
    expect(where(f), '/s/G9');
  });

  journey('J-08 Sign in with a number that has no account: the same code as anyone, then "No account on this number '
      'yet" and setup at the name (G6)', (tester) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
    await play(tester, 2);
    await go(tester, find.text(PzWelcomeCopy.signIn));
    await play(tester, 2);
    expect(where(f), Routes.signIn);
    await sendCode(tester, f, '98765 43210');
    expect(server.log, ['send 9876543210']);
    expect(find.textContaining('No account'), findsNothing, reason: 'nothing is said before the code (G6-01)');
    await typeCode(tester, server.code);
    expect(where(f), Routes.noAccount);
    expect(find.text(NoAccountWords.title), findsOneWidget);
    expect(find.text(NoAccountWords.later), findsOneWidget, reason: 'G6-02: forgotten after a day, and it says so');
    expect(server.exists, isTrue);
    await go(tester, find.text(NoAccountWords.setUp));
    await play(tester, 2);
    expect(where(f), Routes.aboutYou, reason: 'G6-03: the number and the code are done');
    await aboutYou(tester, name: 'Priya Sharma', gender: Gender.woman);
    expect(server.first, 'Priya');
  });

  journey('J-08b Sign in, no account, Use another number: signed out of the empty account, the number forgotten, back '
      'to Sign in (G6-02)', (tester) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
    await play(tester, 2);
    await go(tester, find.text(PzWelcomeCopy.signIn));
    await play(tester, 2);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    expect(where(f), Routes.noAccount);
    await go(tester, find.text(NoAccountWords.another));
    await play(tester, 2);
    expect(where(f), Routes.signIn);
    expect(server.signedIn, isFalse);
    expect(server.log.last, 'sign out');
    expect(f.store.onboardingStep, isNull, reason: 'nothing of that account is kept on this phone');
  });

  journey('J-09 a new phone, the account set up on another: Sign in lands on Today as her, with her card', (
    tester,
  ) async {
    final server = JourneyServer()
      ..exists = true
      ..first = 'Priya'
      ..gender = Gender.woman
      ..cared = true
      ..card = const EmergencyCard(blood: BloodGroup.oNeg)
      ..step = OnboardingStep.done;
    final f = await startApp(tester, server);
    await play(tester, 2);
    await go(tester, find.text(PzWelcomeCopy.signIn));
    await play(tester, 2);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    expect(where(f), '/s/TODAY');
    expect(find.byType(TodayHome), findsOneWidget);
    expect(find.textContaining('Priya'), findsWidgets);
    expect(EmergencyCard.decode(f.store.emergencyCard)?.blood, BloodGroup.oNeg);
    expect(f.store.onboardingStep, 'done');
  });

  journey('J-10 a new phone mid-setup: the next step, as him; then setup moves on elsewhere and this phone follows', (
    tester,
  ) async {
    final server = JourneyServer()
      ..exists = true
      ..first = 'Arjun'
      ..gender = Gender.man
      ..cared = true
      ..step = OnboardingStep.space;
    var f = await startApp(tester, server);
    await play(tester, 2);
    await go(tester, find.text(PzWelcomeCopy.signIn));
    await play(tester, 2);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    expect(where(f), '/s/G8');
    expect(find.textContaining('Arjun'), findsWidgets, reason: 'his medical ID carries his name');
    // he finishes the medical ID on his other phone; this one, opened again, goes on to where the account is (GI-07)
    server
      ..space = SpaceKind.his
      ..step = OnboardingStep.notifications;
    f = await reopen(tester, f, server, 1);
    await play(tester, 3);
    expect(where(f), '/s/MD17');
    expect(f.store.onboardingStep, 'notifications');
  });

  journey('J-11 signed out from Today, then back in: Welcome back by name, one code, Today again', (tester) async {
    final server = JourneyServer();
    var f = await startApp(tester, server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Priya', gender: Gender.woman);
    await agreeToRules(tester);
    await yourHealth(tester, f);
    await yourMedicines(tester, f);
    await go(tester, find.text('Skip for now'), 1200);
    await play(tester, 2);
    await yourDay(tester, f);
    await restOfSetup(tester, f, notifications: false);
    await enterToday(tester, f);

    // your photo → Profile → Switch account → Sign out
    await go(tester, find.bySemanticsLabel('You'));
    await play(tester, 2);
    expect(where(f), '/s/PF1');
    await go(tester, find.text('Switch account'));
    await play(tester, 2);
    expect(where(f), '/s/PS2');
    await go(tester, find.text(YouCopy.signOut));
    await play(tester, 3);
    expect(server.signedIn, isFalse);
    expect(f.store.onboardingStep, isNull, reason: 'nothing personal stays on the phone (GI-116)');
    expect(f.store.setupDraft, isNull, reason: 'what setup kept on the phone goes too');
    expect(find.textContaining('Priya'), findsWidgets, reason: 'Welcome back greets her by name');

    // closed and opened: Welcome back, Continue sends one code, Today
    f = await reopen(tester, f, server, 1);
    await play(tester, 2);
    expect(find.textContaining('Priya'), findsWidgets);
    final sends = server.log.where((l) => l.startsWith('send')).length;
    await go(tester, find.textContaining('Continue as'));
    await play(tester, 2);
    expect(server.log.where((l) => l.startsWith('send')).length, sends + 1);
    expect(server.log.last, 'send 9876543210', reason: 'Welcome back sends one code (GI-24)');
    await typeCode(tester, server.code);
    expect(where(f), '/s/TODAY');
  });

  journey('J-13 every button tapped twice fast: each thing reaches the server once and each page opens once', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
    await play(tester, 2);
    int depth() => f.router.routerDelegate.currentConfiguration.matches.length;
    Future<void> twice(Finder finder, [int ms = 900]) async {
      await tester.ensureVisible(finder.first);
      await tester.pump();
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.tap(finder.first, warnIfMissed: false);
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
    }

    /// Twice on [finder] in the plan's setup: one screen on, never two.
    Future<void> onceOn(Finder finder, String next, [int ms = 1200]) async {
      final before = depth();
      await twice(finder, ms);
      await play(tester, 2);
      expect(where(f), next);
      expect(depth(), before + 1, reason: '$next opened once');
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
    expect(where(f), '/s/G8');

    await onceOn(find.text('Continue'), '/s/G9');
    await onceOn(find.text('I don’t take any'), '/s/G9-call');
    await tester.enterText(field('Their name'), 'Asha');
    await tester.enterText(field('Their mobile number'), '98240 11223');
    await tester.pump();
    await go(tester, find.text('Mumma'), 400);
    await onceOn(find.text('Continue'), '/s/MD17');
    expect(server.log.where((l) => l == 'skip space'), hasLength(1), reason: '${server.log}');
    expect(server.log.where((l) => l == 'save_emergency_card'), hasLength(1), reason: '${server.log}');
    for (var i = 0; i < 3; i++) {
      await go(tester, find.text('Next'), 700);
    }
    await onceOn(find.text('Looks right'), '/s/G13');
    await onceOn(find.text('Later'), '/s/HT', 900);
    await onceOn(find.text('Continue'), '/s/G15', 900);
    await onceOn(find.text('Later'), '/s/AP', 900);
    await onceOn(find.text('Continue'), '/s/G16');
    await twice(find.text('Not now'), 1200);
    await play(tester, 2);
    expect(where(f), '/s/EN');
    expect(server.log.where((l) => l == 'save_notification_choices'), hasLength(1));
    await waitFor(tester, find.text('Open Today'), seconds: 25);
    await twice(find.text('Open Today'), 2000);
    await play(tester, 4);
    expect(where(f), '/s/G17');
    expect(find.byType(TodayHome), findsOneWidget);
    // one Today, and nothing under it to go back to
    expect(f.router.canPop(), isFalse);
  });

  journey('J-14 a teen closes the app while waiting; the parent says yes meanwhile; opened again, on to the rules', (
    tester,
  ) async {
    final server = JourneyServer();
    var f = await startApp(tester, server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Meera', gender: Gender.woman, yearsAgo: 16);
    await tester.enterText(
      find.descendant(of: find.byType(ParentYes), matching: find.byType(EditableText)),
      '98765 43210',
    );
    await tester.pump();
    await go(tester, find.text('Send as a text instead'), 1200);
    expect(f.opened.single.scheme, 'sms');

    // closed while waiting: opened again on the slip, where it stands
    f = await reopen(tester, f, server, 1);
    await play(tester, 3);
    expect(where(f), '/s/G11');
    expect(find.text('Waiting for their okay'), findsOneWidget);
    expect(find.textContaining('98765 43210'), findsWidgets);

    // closed again; the parent says yes while the app is shut
    server.parentSaysYes();
    f = await reopen(tester, f, server, 2);
    await play(tester, 4);
    expect(where(f), Routes.consent, reason: 'the account said the yes came; the phone follows (GI-07)');
    expect(find.text('MEERA’S RULES'), findsOneWidget);
    await agreeToRules(tester);
    expect(server.cared, isTrue);
    expect(where(f), '/s/G8');
  });

  journey('J-15 chose Woman: getting in never asks for Aadhaar; her space waits for her on Today, behind its check', (
    tester,
  ) async {
    final server = JourneyServer();
    final f = await startApp(tester, server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '9123456789');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Rahul', gender: Gender.woman);
    server.gender = Gender.man; // what an Aadhaar file would say; nothing on the way in depends on it
    await agreeToRules(tester);
    await yourHealth(tester, f);
    expect(server.log.where((l) => l == 'my_gender_check' || l == 'verify-woman'), isEmpty);
    expect(server.space, isNull, reason: 'no space chosen on the way in; her space has its own check when opened');
    await yourMedicines(tester, f);
    await go(tester, find.text('Skip for now'), 1200);
    await play(tester, 2);
    expect(where(f), '/s/MD17');
    expect(server.step, OnboardingStep.notifications);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    journey('J-12 the whole way in at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%, with '
        'motion: nothing overflows, every button is reachable', (tester) async {
      final server = JourneyServer();
      final f = await startApp(tester, server, size: size, textScale: scale, reduced: false);
      await play(tester, 6);
      await welcomeToNumber(tester, f);
      await sendCode(tester, f, '98765 43210');
      await typeCode(tester, server.code);
      await aboutYou(tester, name: 'Priya Sharma', gender: Gender.woman);
      expect(where(f), Routes.consent);
      await agreeToRules(tester);
      await yourHealth(tester, f, blood: 'B positive');
      await yourMedicines(tester, f, strip: 'Amoxicillin', strength: '500 mg');
      await whoToCall(tester, name: 'Asha', phone: '98240 11223');
      await yourDay(tester, f);
      await restOfSetup(tester, f);
      await enterToday(tester, f);
      await play(tester, 6);
      expect(server.step, OnboardingStep.done);
    });
  }

  journey('J-16 closed on a setup screen with things typed: they come back from the phone, nothing re-sent', (
    tester,
  ) async {
    final server = JourneyServer();
    var f = await startApp(tester, server);
    await play(tester, 2);
    await welcomeToNumber(tester, f);
    await sendCode(tester, f, '98765 43210');
    await typeCode(tester, server.code);
    await aboutYou(tester, name: 'Rahul Verma', gender: Gender.man);
    await agreeToRules(tester);
    await yourHealth(tester, f, blood: 'AB positive');
    await yourMedicines(tester, f, strip: 'Pantoprazole');

    f = await reopen(tester, f, server, 1);
    await play(tester, 3);
    expect(where(f), '/s/G9-call');
    final draft = LiveSetup.decode(f.store.setupDraft);
    expect(draft.strips.single.name, 'Pantoprazole', reason: 'what was typed stays on this phone');
    final saved = jsonDecode(f.store.savedBasics!) as Map;
    expect(saved['full'], 'Rahul Verma', reason: 'the whole name for the medical ID');
    await whoToCall(tester, name: 'Sunita', phone: '98240 11223');
    expect(server.card?.blood, BloodGroup.abPos);
    expect(server.log.where((l) => l == 'save_emergency_card'), hasLength(1));
  });
}
