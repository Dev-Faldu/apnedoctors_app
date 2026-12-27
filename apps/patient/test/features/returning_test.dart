import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException, PostgrestException;

import 'package:apnedoctors/screens/patient/p1_welcome_back.dart' show WbWords;
import 'package:apnedoctors/screens/patient/p4_system_live.dart';
import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/theme/css_paragraph.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/account/account_screens.dart';
import 'package:apnedoctors/features/account/welcome_back_screen.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/today/today_screen.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p1_your_health.dart' show YourHealth;

import '../support/card_driver.dart' show fullCard;
import '../support/code_driver.dart';
import '../support/fonts.dart';
import '../support/get_started_driver.dart';
import '../support/returning_driver.dart';

const priya = Remembered(first: 'Priya', national: '9876543210');

Finder css(String text) => find.byWidgetPredicate((w) => w is CssParagraph && w.text == text);

/// The returning person: Sign in, its code, after the code, Welcome back, signing out, launch checks
/// (docs/product/specs/getting-in.md, sections 4 and 5).
void main() {
  setUpAll(loadAppFonts);

  group('rules', () {
    test('GI-34 GI-113 signing in, "no account" looks exactly like a sent code; Get started still says so', () {
      const noAccount = AuthApiException('Signups not allowed for otp', statusCode: '422', code: 'otp_disabled');
      expect(sendResultFor(noAccount, create: false), isA<CodeSent>());
      expect(sendResultFor(noAccount), isNot(isA<CodeSent>()));
      const tooMany = AuthApiException('only request this after 40 seconds', statusCode: '429');
      expect((sendResultFor(tooMany, create: false) as SendWait).wait, const Duration(seconds: 40));
    });

    test('GI-05 GI-13 GI-14 GI-16 GI-33 where the account says to go', () {
      final now = DateTime.utc(2026, 11, 29, 12);
      Landing land(LaunchProfile p, [Door door = Door.signIn]) => landingFor(p, door: door, now: now);
      expect(land(LaunchProfile(blockedUntil: now.add(const Duration(hours: 3)))), isA<LandTooYoung>());
      expect(
        (land(
          const LaunchProfile(accountStatus: AccountStatus.suspended, suspendedReason: 'Reported'),
        ) as LandOnHold).reason,
        'Reported',
      );
      final on = now.add(const Duration(days: 10));
      expect(
        (land(
          LaunchProfile(accountStatus: AccountStatus.deletionScheduled, deletionScheduledFor: on),
        ) as LandDeletion).on,
        on,
      );
      // a deletion date that has passed is not shown as "set to be deleted"
      expect(
        land(
          LaunchProfile(
            accountStatus: AccountStatus.deletionScheduled,
            deletionScheduledFor: now.subtract(const Duration(days: 1)),
            onboardingStep: OnboardingStep.done,
          ),
        ),
        isA<LandToday>(),
      );
      expect((land(const LaunchProfile(onboardingStep: OnboardingStep.space)) as LandStep).step, OnboardingStep.space);
      expect((land(const LaunchProfile()) as LandStep).step, OnboardingStep.basics);
      const done = LaunchProfile(onboardingStep: OnboardingStep.done);
      expect((land(done, Door.getStarted) as LandToday).alreadyHad, isTrue);
      expect((land(done) as LandToday).alreadyHad, isFalse);
      // an old block no longer counts
      expect(land(LaunchProfile(blockedUntil: now.subtract(const Duration(hours: 1)))), isA<LandStep>());
    });

    test('GI-115 the account read from what the server answers', () {
      final fresh = accountViewFrom();
      expect(
        [fresh.profile.onboardingStep, fresh.gender, fresh.space, fresh.card],
        [OnboardingStep.basics, null, null, null],
      );
      final v = accountViewFrom(
        launch: {'first_name': 'Priya', 'onboarding_step': 'done', 'age_band': '13-17', 'account_status': 'active'},
        profileRow: {'gender': 'woman'},
        space: {'kind': 'her', 'stage': null, 'topics': []},
        card: fullCard.toJson(),
        phone: '919876543210',
      );
      expect(
        [v.profile.firstName, v.profile.onboardingStep, v.profile.teen, v.gender, v.space, v.national],
        ['Priya', OnboardingStep.done, true, 'woman', SpaceKind.her, '9876543210'],
      );
      expect(v.card?.blood, fullCard.blood);
      expect(accountViewFrom(phone: '+15551234567').national, isNull, reason: 'only Indian mobiles are remembered');
    });

    test('GI-10 GI-11 a refusal from the database: signed out only when the session is the problem', () {
      expect(accountLoadFor(const PostgrestException(message: 'Sign in first.', code: '42501')), isA<AccountGone>());
      expect(accountLoadFor(const PostgrestException(message: 'JWT expired', code: 'PGRST301')), isA<AccountGone>());
      expect(accountLoadFor(const PostgrestException(message: 'timeout', code: '57014')), isA<AccountUnreachable>());
    });

    test('GI-115 this phone follows the account; a card made here stays when the account has none', () async {
      final store = MemoryLaunchStore()
        ..pendingCode = PendingCode(e164: '+919876543210', sentAt: DateTime(2026))
        ..basicsDraft = '{"first":"pri"}';
      await applyAccount(store, doneAccount(card: fullCard));
      expect(store.onboardingStep, 'done');
      expect(store.basicsDraft, isNull);
      expect(store.pendingCode, isNull);
      expect(jsonDecode(store.savedBasics!), {'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});
      expect(EmergencyCard.decode(store.emergencyCard)?.blood, fullCard.blood);
      // the account has no card: the one on this phone stays
      await applyAccount(store, doneAccount());
      expect(store.emergencyCard, isNotNull);
      // a new account: About you resumes, with whatever was typed
      final fresh = MemoryLaunchStore()..basicsDraft = '{"first":"pri"}';
      await applyAccount(fresh, account());
      expect([fresh.onboardingStep, fresh.basicsDraft], ['basics', '{"first":"pri"}']);
      final empty = MemoryLaunchStore();
      await applyAccount(empty, account());
      expect(empty.basicsDraft, '{}');
    });

    test('GI-50 GI-116 signing out leaves nothing personal on the phone; its own flags stay', () async {
      final lock = DateTime(2030);
      final store = MemoryLaunchStore()
        ..openedBefore = true
        ..under13Until = lock
        ..onboardingStep = 'done'
        ..savedBasics = '{"first":"Priya"}'
        ..emergencyCard = fullCard.encode()
        ..basicsDraft = '{}'
        ..pendingCode = PendingCode(e164: '+919876543210', sentAt: DateTime(2026));
      await clearPhone(store);
      expect([
        store.onboardingStep,
        store.savedBasics,
        store.emergencyCard,
        store.basicsDraft,
        store.pendingCode,
      ], everyElement(isNull));
      expect([store.openedBefore, store.under13Until], [true, lock]);
    });

    test('GI-118 the remembered account: kept whole, shown masked, nonsense ignored', () {
      expect(Remembered.decode(priya.encode()), priya);
      expect(priya.masked, '+91 98•••••210');
      expect(Remembered.decode('{"first":"x","national":"12345"}'), isNull);
      expect(Remembered.decode('not json'), isNull);
      expect(Remembered.decode(null), isNull);
    });

    test('GI-29 a code asked for by Sign in comes back with Sign in\'s door', () {
      final p = PendingCode(e164: '+919876543210', sentAt: DateTime(2026), door: 'sign_in');
      expect(PendingCode.fromJson(jsonEncode(p.toJson()))?.signIn, isTrue);
      expect(
        PendingCode.fromJson(jsonEncode(PendingCode(e164: '+919876543210', sentAt: DateTime(2026)).toJson()))?.signIn,
        isFalse,
      );
    });

    test('GS6 the space they opened wins over gender', () {
      final store = MemoryLaunchStore()..savedBasics = jsonEncode({'first': 'Sam', 'gender': 'woman', 'space': 'your'});
      expect(savedWho(store).kind, SpaceKind.your);
    });
  });

  group('SI1 · G6 Sign in', () {
    testWidgets('G6 its own words; a code is sent to any number, which may make an account (G6-01)', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      final opened = <CodeArrival>[];
      await pumpGetStarted(
        tester,
        door: Door.signIn,
        sender: sender,
        openCode: (a) async {
          opened.add(a);
          return null;
        },
      );
      expect(find.text(PzNumberCopy.signInQuestion), findsOneWidget);
      expect(find.text(PzNumberCopy.signInLine), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '9876543210');
      await tester.pump();
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(sender.creates, [true]);
      expect(opened.single.door, Door.signIn);
    });

    testWidgets('GI-117 New here? Get started takes the number along; and back the other way', (tester) async {
      final went = <String>[];
      await pumpGetStarted(tester, door: Door.signIn, onOtherDoor: went.add);
      await tester.enterText(find.byType(EditableText), '98765 43');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('New here? Get started'));
      expect(went, ['9876543']);
      await pumpGetStarted(tester, onOtherDoor: went.add);
      await tester.enterText(find.byType(EditableText), '+91 98765 43210');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Already have an account? Sign in'));
      expect(went.last, '9876543210');
    });
  });

  group('SI2 · G4 the code, signing in', () {
    testWidgets('G6-01 it says the same to every number, account or not; nothing asks to make one', (tester) async {
      await pumpCodeScreen(tester, door: Door.signIn);
      expect(find.text(PzCodeCopy.question), findsOneWidget);
      expect(find.text(PzCodeCopy.sentTo(testPhone)), findsOneWidget);
      expect(find.textContaining('account'), findsNothing);
    });

    testWidgets('GI-113 a new code from Sign in is sent as the first was (G6)', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      final store = await pumpCodeScreen(
        tester,
        door: Door.signIn,
        sender: sender,
        sentAt: clock.now().subtract(const Duration(minutes: 5)),
      );
      await tester.pump(const Duration(seconds: 1));
      // the wait between codes is over: Send a new code
      await tester.tap(find.bySemanticsLabel(PzCodeCopy.resend));
      await tester.pump();
      expect(sender.creates, [true]);
      expect(store.pendingCode?.signIn, isTrue);
    });

    testWidgets('G6 no door\'s code has "Create an account": the code works for any number', (tester) async {
      for (final door in Door.values) {
        await pumpCodeScreen(tester, door: door);
        expect(find.bySemanticsLabel('New here? Create an account'), findsNothing);
        expect(find.text(PzCodeCopy.sentTo(testPhone)), findsOneWidget);
      }
    });
  });

  group('after the code', () {
    Future<AppFlow> signIn(
      WidgetTester tester, {
      required FakeAccountService account,
      Door door = Door.signIn,
      bool porcelainHome = true,
    }) async {
      final store = MemoryLaunchStore()
        ..openedBefore = true
        ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), door: door.wire);
      final f = await pumpFlow(
        tester,
        initial: Routes.code,
        store: store,
        account: account,
        porcelainHome: porcelainHome,
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(codeInput, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1700));
      await play(tester, 5);
      return f;
    }

    testWidgets('GI-33 G3-07 Get started with an account that is all set up: signed in, told so, Today', (
      tester,
    ) async {
      final f = await signIn(
        tester,
        account: FakeAccountService(answer: AccountLoaded(doneAccount())),
        door: Door.getStarted,
      );
      expect(where(f), '/s/TODAY');
      expect(find.byType(TodayHome), findsOneWidget);
      expect(find.text(TodayCopy.alreadyHad), findsOneWidget);
      expect(f.store.onboardingStep, 'done');
      expect(f.memory.value, priya, reason: 'remembered for Welcome back (GI-118)');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(TodayCopy.alreadyHad), findsNothing, reason: 'said once, then it goes');
      f.router.go(Routes.you);
      await play(tester, 2);
      f.router.go(Routes.today);
      await play(tester, 2);
      expect(find.byType(TodayHome), findsOneWidget);
      expect(find.text(TodayCopy.alreadyHad), findsNothing, reason: 'never said again');
    });

    testWidgets('Sign in with an account all set up: Today, nothing to say', (tester) async {
      final f = await signIn(tester, account: FakeAccountService(answer: AccountLoaded(doneAccount())));
      expect(where(f), '/s/TODAY');
      expect(find.byType(TodayHome), findsOneWidget);
      expect(find.text(TodayCopy.alreadyHad), findsNothing);
    });

    testWidgets('GI-05 GI-115 a new phone with setup unfinished: its next step, with who they are', (tester) async {
      final f = await signIn(
        tester,
        account: FakeAccountService(
          answer: AccountLoaded(account(step: OnboardingStep.space, first: 'Priya', gender: 'woman')),
        ),
      );
      expect(where(f), '/s/G8', reason: 'the plan\'s next step: your health');
      expect(find.byType(YourHealth), findsOneWidget);
      expect(jsonDecode(f.store.savedBasics!)['gender'], 'woman', reason: 'who they are came with them');
      expect(find.textContaining('Priya'), findsWidgets);
      expect(f.store.onboardingStep, 'space');
    });

    testWidgets('GI-114 the account can\'t be reached: Try again, then where it says; never About you by guess', (
      tester,
    ) async {
      final account = FakeAccountService(
        answers: [const AccountUnreachable(), const AccountUnreachable()],
        answer: AccountLoaded(doneAccount()),
      );
      final f = await signIn(tester, account: account);
      expect(where(f), Routes.opening);
      expect(css(AccountCopy.couldNot), findsOneWidget);
      await tester.tap(find.text(AccountCopy.tryAgain));
      await play(tester);
      expect(where(f), '/s/TODAY');
    });

    testWidgets('GI-14 on hold: the reason, how to ask, 112; Sign out clears the phone', (tester) async {
      final f = await signIn(
        tester,
        account: FakeAccountService(
          answer: AccountLoaded(account(status: AccountStatus.suspended, holdReason: 'Several reports to check.')),
        ),
      );
      expect(where(f), Routes.onHold);
      expect(find.text(AccountCopy.holdWhy('Several reports to check.')), findsOneWidget);
      expect(find.text(AccountCopy.emergency), findsOneWidget);
      expect(find.textContaining('[EMAIL]'), findsOneWidget, reason: 'a marked legal blank, never a made-up contact');
      await tester.tap(find.text(AccountCopy.signOut));
      await play(tester);
      expect(f.account.signedOut, 1);
      expect(f.store.onboardingStep, isNull);
      expect(find.byType(WelcomeBackScreen), findsOneWidget);
    });

    testWidgets('GI-13 set to be deleted: the date in India; Keep my account keeps it and goes on', (tester) async {
      final on = DateTime.utc(2036, 12, 12, 6);
      final svc = FakeAccountService(
        answers: [
          AccountLoaded(account(status: AccountStatus.deletionScheduled, deletionOn: on, step: OnboardingStep.done)),
        ],
        answer: AccountLoaded(doneAccount()),
      );
      final f = await signIn(tester, account: svc);
      expect(where(f), Routes.deletion);
      expect(find.text(AccountCopy.deletionOn(on)), findsOneWidget);
      expect(AccountCopy.deletionOn(on), contains('12 December 2036'));
      await tester.tap(find.text(AccountCopy.keep));
      await play(tester);
      expect(f.account.kept, 1);
      expect(where(f), '/s/TODAY');
    });

    testWidgets('GI-13 Continue deletion signs out', (tester) async {
      final f = await signIn(
        tester,
        account: FakeAccountService(
          answer: AccountLoaded(
            account(status: AccountStatus.deletionScheduled, deletionOn: DateTime.utc(2036, 12, 12)),
          ),
        ),
      );
      await tester.tap(find.text(AccountCopy.continueDeletion));
      await play(tester);
      expect(f.account.signedOut, 1);
      expect(where(f), '/');
    });

    testWidgets('GI-16 an under-13 block on the account: See you at 13, signed out, this phone waits', (tester) async {
      final until = clock.now().add(const Duration(hours: 20));
      final f = await signIn(
        tester,
        account: FakeAccountService(answer: AccountLoaded(account(blockedUntil: until))),
      );
      expect(f.account.signedOut, 1);
      expect(f.store.under13Until, until);
      expect(where(f), '/');
    });
  });

  group('WB1 · G5 Welcome back', () {
    testWidgets('GI-02 remembered, signed out: welcome back, by name, with the pass', (tester) async {
      await pumpFlow(tester, remembered: priya);
      await play(tester, 2);
      expect(find.byType(WelcomeBackScreen), findsOneWidget);
      expect(find.bySemanticsLabel('welcome back, priya.'), findsOneWidget);
      expect(find.text('+91 98•••••210'), findsOneWidget);
      expect(find.text('9876543210'), findsNothing, reason: 'only ever masked (GI-118)');
    });

    testWidgets('GI-03 nothing remembered: Welcome', (tester) async {
      await pumpFlow(tester);
      await play(tester, 2);
      expect(find.byType(WelcomeBackScreen), findsNothing);
      expect(find.byType(PzWelcome), findsOneWidget);
    });

    testWidgets('GI-24 Continue sends one code and opens Sign in\'s code', (tester) async {
      final sender = FakeSender();
      final f = await pumpFlow(tester, remembered: priya, sender: sender);
      await play(tester, 2);
      await tester.tap(find.text(WbCopy.cont(priya.masked)));
      await tester.pump();
      await tester.tap(find.byType(WelcomeBackScreen));
      await tester.pump();
      expect(sender.calls.length, 1);
      expect(sender.creates, [true]);
      sender.pending!.complete(const CodeSent());
      await play(tester, 2);
      expect(where(f), Routes.code);
      expect(find.text(PzCodeCopy.sentTo(priya.phone)), findsOneWidget);
      expect(f.store.pendingCode?.signIn, isTrue);
    });

    testWidgets('GI-12 offline: Continue says so, nothing is sent', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      await pumpFlow(tester, remembered: priya, sender: sender, online: false);
      await play(tester, 2);
      await tester.tap(find.text(WbCopy.cont(priya.masked)));
      await tester.pump();
      expect(find.text(WbCopy.offline), findsOneWidget);
      expect(sender.calls, isEmpty);
    });

    testWidgets('GI-26 too many codes: the real wait', (tester) async {
      await pumpFlow(
        tester,
        remembered: priya,
        sender: FakeSender(next: const SendWait(Duration(seconds: 40))),
      );
      await play(tester, 2);
      await tester.tap(find.text(WbCopy.cont(priya.masked)));
      await tester.pump();
      expect(find.text(SendCopy.tooMany(const Duration(seconds: 40))), findsOneWidget);
    });

    testWidgets('GI-52 Not you? Remove forgets the account here; Welcome', (tester) async {
      final f = await pumpFlow(tester, remembered: priya);
      await play(tester, 2);
      await tester.tap(find.bySemanticsLabel('Not you? Remove'));
      await play(tester, 2);
      expect(f.memory.value, isNull);
      expect(find.byType(WelcomeBackScreen), findsNothing);
      expect(find.byType(PzWelcome), findsOneWidget);
    });

    testWidgets('Use another account opens Sign in', (tester) async {
      final f = await pumpFlow(tester, remembered: priya);
      await play(tester, 2);
      await tester.tap(find.bySemanticsLabel(WbCopy.another));
      await play(tester, 2);
      expect(where(f), Routes.signIn);
      expect(find.text(PzNumberCopy.signInQuestion), findsOneWidget);
    });

    testWidgets('GI-10 signed out by the system: X12 says why, with the number this phone remembers', (tester) async {
      await pumpFlow(tester, remembered: priya, extra: const WelcomeArrival(signedOutForSafety: true));
      await play(tester, 2);
      expect(find.byType(LiveSignedOut), findsOneWidget);
      expect(find.text(WbWords.ended), findsOneWidget);
      expect(find.text(WbWords.title('Priya')), findsOneWidget);
      expect(find.text(priya.masked), findsOneWidget);
    });
  });

  group('signing out (You)', () {
    Future<AppFlow> atToday(WidgetTester tester) async {
      final store = MemoryLaunchStore()
        ..openedBefore = true
        ..onboardingStep = 'done'
        ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'})
        ..emergencyCard = fullCard.encode();
      final f = await pumpFlow(
        tester,
        initial: Routes.today,
        store: store,
        remembered: priya,
        account: FakeAccountService(answer: AccountLoaded(doneAccount())),
      );
      await play(tester, 2);
      await tester.tap(find.bySemanticsLabel(TodayCopy.you));
      await play(tester, 1);
      return f;
    }

    testWidgets('GI-50 GI-116 Sign out: the session and this phone\'s copies go; Welcome back remembers', (
      tester,
    ) async {
      final f = await atToday(tester);
      expect(find.text('+91 98•••••210'), findsOneWidget);
      await tester.ensureVisible(find.text(YouCopy.signOut));
      await tester.pump();
      await tester.tap(find.text(YouCopy.signOut));
      await play(tester, 3);
      expect(f.account.signedOut, 1);
      expect([f.store.onboardingStep, f.store.savedBasics, f.store.emergencyCard], everyElement(isNull));
      expect(f.memory.value, priya);
      expect(find.byType(WelcomeBackScreen), findsOneWidget);
    });

    testWidgets('GI-52 Sign out and forget me: Welcome, nothing remembered', (tester) async {
      final f = await atToday(tester);
      await tester.ensureVisible(find.bySemanticsLabel(YouCopy.signOutForget));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(YouCopy.signOutForget));
      await play(tester, 3);
      expect(f.memory.value, isNull);
      expect(find.byType(PzWelcome), findsOneWidget);
    });
  });

  group('launch checks', () {
    MemoryLaunchStore doneStore() => MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});

    testWidgets('GI-04 GI-11 OP0-01 signed in: Today at once from the phone; can\'t reach the account, Today says so', (
      tester,
    ) async {
      final f = await pumpFlow(
        tester,
        restore: true,
        signedIn: true,
        store: doneStore(),
        porcelainHome: true,
        account: FakeAccountService(answer: const AccountUnreachable()),
      );
      await tester.pump();
      expect(where(f), '/s/TODAY', reason: 'no waiting on the network');
      expect(find.text(TodayCopy.offline), findsNothing, reason: 'not said before the check has answered');
      await play(tester, 2);
      expect(find.byType(TodayHome), findsOneWidget);
      expect(find.text(TodayCopy.offline), findsOneWidget);
      expect(where(f), '/s/TODAY', reason: 'never signed out for being offline');
    });

    testWidgets('GI-14 at launch, the account turns out to be on hold', (tester) async {
      final f = await pumpFlow(
        tester,
        restore: true,
        signedIn: true,
        store: doneStore(),
        account: FakeAccountService(answer: AccountLoaded(account(status: AccountStatus.suspended))),
      );
      await play(tester, 3);
      expect(where(f), Routes.onHold);
      expect(find.byType(OnHoldScreen), findsOneWidget);
    });

    testWidgets('GI-115 setup finished on another phone: on to Today', (tester) async {
      final store = doneStore()..onboardingStep = 'health';
      final f = await pumpFlow(
        tester,
        restore: true,
        signedIn: true,
        store: store,
        porcelainHome: true,
        account: FakeAccountService(answer: AccountLoaded(doneAccount())),
      );
      await tester.pump();
      expect(where(f), '/s/G8', reason: 'where this phone was: your health');
      await play(tester, 3);
      expect(where(f), '/s/TODAY');
      expect(find.byType(TodayHome), findsOneWidget);
      expect(store.onboardingStep, 'done');
    });

    testWidgets('GI-114 GI-115 signed in, nothing on this phone: the account is asked first', (tester) async {
      final f = await pumpFlow(
        tester,
        restore: true,
        signedIn: true,
        store: MemoryLaunchStore()..openedBefore = true,
        account: FakeAccountService(answer: AccountLoaded(doneAccount(card: fullCard))),
      );
      await tester.pump();
      expect(where(f), Routes.opening);
      await play(tester, 3);
      expect(where(f), Routes.today);
      expect(EmergencyCard.decode(f.store.emergencyCard), isNotNull, reason: 'the card came back (GI-115)');
      expect(tester.widget<TodayScreen>(find.byType(TodayScreen)).firstName, 'Priya');
    });

    testWidgets('GI-10 the session expired: this phone is cleared, Welcome back with the banner', (tester) async {
      final expired = StreamController<void>();
      final f = await pumpFlow(
        tester,
        initial: Routes.today,
        store: doneStore(),
        remembered: priya,
        expired: expired.stream,
      );
      await play(tester, 2);
      expired.add(null);
      await play(tester, 3);
      expect(f.store.onboardingStep, isNull);
      expect(find.byType(LiveSignedOut), findsOneWidget);
      expect(find.text(WbWords.ended), findsOneWidget);
      await expired.close();
    });

    testWidgets('GI-10 the server no longer takes the session at launch: the same', (tester) async {
      final f = await pumpFlow(
        tester,
        restore: true,
        signedIn: true,
        store: doneStore(),
        remembered: priya,
        account: FakeAccountService(answer: const AccountGone()),
      );
      await play(tester, 3);
      expect(f.account.signedOut, 1);
      expect(find.text(WbWords.ended), findsOneWidget);
    });
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('GI-119 nothing overflows at ${size.width.toInt()}x${size.height.toInt()}, text ${scale * 100}%', (
        tester,
      ) async {
        await pumpFlow(tester, remembered: priya, size: size, textScale: scale);
        await play(tester, 2);
        expect(tester.takeException(), isNull);
        await pumpFlow(
          tester,
          initial: Routes.onHold,
          extra: const OnHoldArrival('Several reports to check, so a person is looking at them.'),
          size: size,
          textScale: scale,
        );
        await play(tester, 1);
        expect(tester.takeException(), isNull);
        await pumpFlow(
          tester,
          initial: Routes.deletion,
          extra: DateTime.utc(2026, 12, 12),
          size: size,
          textScale: scale,
        );
        await play(tester, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('GI-120 reduced motion: Welcome back is simply there, nothing keeps ticking', (tester) async {
    await pumpFlow(tester, remembered: priya);
    await play(tester, 2);
    expect(find.text(WbCopy.cont(priya.masked)), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  test('GI-53 nothing in the app signs other phones out: every sign-out is this phone\'s own', () {
    final code = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart')) f.readAsStringSync(),
    ].join('\n');
    expect(code, isNot(contains('SignOutScope.global')));
    expect(code, isNot(contains('SignOutScope.others')));
    expect(code, contains('SignOutScope.local'));
  });

  test('G6 an account with nothing set up is one Sign in offers setup for; anything started is not', () {
    expect(noSetupYet(const LaunchProfile()), isTrue, reason: 'the code just made it');
    expect(noSetupYet(const LaunchProfile(firstName: 'Priya')), isFalse);
    expect(noSetupYet(const LaunchProfile(onboardingStep: OnboardingStep.parent)), isFalse);
    expect(
      noSetupYet(
        const LaunchProfile(
          proApplication: ProApplicationState(kind: 'doctor', status: ProStatus.draft),
        ),
      ),
      isFalse,
      reason: 'a partner\'s application is theirs',
    );
    expect(noSetupYet(const LaunchProfile(accountStatus: AccountStatus.suspended)), isFalse);
  });

  test('YOU-26 the care consent taken back and the account kept: rules first, then where setup stands', () {
    final now = DateTime.utc(2026, 12, 1);
    const done = LaunchProfile(onboardingStep: OnboardingStep.done);
    expect(
      (landingFor(done, door: Door.signIn, now: now, careAgreed: false) as LandStep).step,
      OnboardingStep.dataConsent,
    );
    // before your rules in setup, nothing changes
    expect(
      (landingFor(const LaunchProfile(), door: Door.signIn, now: now, careAgreed: false) as LandStep).step,
      OnboardingStep.basics,
    );
    expect(stepFrom('done'), OnboardingStep.done);
    expect(stepFrom('space'), OnboardingStep.space);
    expect(accountViewFrom(careConsent: const []).careAgreed, isFalse);
    expect(
      accountViewFrom(
        careConsent: [
          {'purpose': 'care'},
        ],
      ).careAgreed,
      isTrue,
    );
  });

  testWidgets('YOU-26 signing in after keeping the account: your rules again', (tester) async {
    final store = MemoryLaunchStore()
      ..openedBefore = true
      ..pendingCode = PendingCode(e164: '+919876543210', sentAt: clock.now(), door: 'sign_in');
    final kept = AccountView(
      profile: const LaunchProfile(firstName: 'Priya', onboardingStep: OnboardingStep.done),
      careAgreed: false,
      national: '9876543210',
    );
    final f = await pumpFlow(
      tester,
      initial: Routes.code,
      store: store,
      account: FakeAccountService(answer: AccountLoaded(kept)),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(codeInput, '482913');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1700));
    await play(tester, 5);
    expect(where(f), Routes.consent);
  });
}
