import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart' show PzAboutCopy;
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart' show SendCopy;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_home_screen.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_art.dart';
import 'package:apnedoctors/features/space/space_screen.dart';
import 'package:apnedoctors/screens/atlas.dart' show atlasRoutes;
import 'package:apnedoctors/screens/patient/p1_your_health.dart' show YourHealth;

import '../support/about_driver.dart';
import '../support/consent_driver.dart' hide tapAndSettle;
import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/her_driver.dart';
import '../support/space_driver.dart';

/// What the space screen asked the server for (records holding lists don't compare equal, so field by field).
void expectOpened(FakeSpaceService s, SpaceKind kind, HerStage? stage, List<SpaceTopic> topics) {
  expect(s.opened, hasLength(1));
  final (k, st, t) = s.opened.single;
  expect([k, st], [kind, stage]);
  expect(t, topics);
}

void main() {
  setUpAll(loadAppFonts);

  group('her space', () {
    testWidgets('the lotus, "this space is yours.", three promises; where are you → saved → ready → setup goes on', (
      tester,
    ) async {
      final r = await pumpSpace(tester);
      expect(findParagraph(SpaceCopy.headline(SpaceKind.her)), findsOneWidget);
      expect(find.text(SpaceCopy.lede(SpaceKind.her, name: 'Priya', teen: false)), findsOneWidget);
      expect(find.text(SpaceCopy.about(SpaceKind.her)), findsOneWidget);
      expect(find.text(SpaceCopy.locked(teen: false)), findsOneWidget);
      expect(find.text(SpaceCopy.doctor(SpaceKind.her)), findsOneWidget);
      expect(SpaceCopy.doctor(SpaceKind.her), contains('woman doctor'));
      expect(find.byType(SpaceSymbol), findsWidgets);

      await tapAndSettle(tester, find.text(SpaceCopy.open));
      expect(findParagraph(SpaceCopy.whereHeadline), findsOneWidget);
      for (final s in HerStage.forAge(teen: false)) {
        expect(find.text(s.label), findsOneWidget);
      }
      await tapAndSettle(tester, find.text(HerStage.periods.label));
      await tapAndSettle(tester, find.text(SpaceCopy.next));
      expectOpened(r.service, SpaceKind.her, HerStage.periods, []);
      expect(r.store.onboardingStep, 'health');
      expect(findParagraph(SpaceCopy.readyHeadline), findsOneWidget);
      await tapAndSettle(tester, find.text(SpaceCopy.next));
      expect(r.done, ['health']);
    });

    testWidgets('a girl under 18: age-right choices only, hidden from her parent too', (tester) async {
      final r = await pumpSpace(tester, teen: true);
      expect(find.text(SpaceCopy.lede(SpaceKind.her, name: 'Meera', teen: true)), findsOneWidget);
      expect(SpaceCopy.lede(SpaceKind.her, name: 'Meera', teen: true), contains('first period'));
      expect(find.text(SpaceCopy.locked(teen: true)), findsOneWidget);
      expect(SpaceCopy.locked(teen: true), contains('Hidden from your parent too.'));
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      expect(find.text(HerStage.firstPeriodWaiting.label), findsOneWidget);
      for (final s in [HerStage.trying, HerStage.pregnant, HerStage.afterBirth, HerStage.changing]) {
        expect(find.text(s.label), findsNothing, reason: s.name);
      }
      await tapAndSettle(tester, find.text(HerStage.firstPeriodWaiting.label));
      await tapAndSettle(tester, find.text(SpaceCopy.next));
      expect(r.service.opened.single.$2, HerStage.firstPeriodWaiting);
    });

    testWidgets('Continue waits for a choice; Skip for now opens the space without one', (tester) async {
      final r = await pumpSpace(tester);
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      await tapAndSettle(tester, find.text(SpaceCopy.next));
      expect(r.service.opened, isEmpty);
      await tapAndSettle(tester, find.text(SpaceCopy.skip));
      expectOpened(r.service, SpaceKind.her, null, []);
      expect(findParagraph(SpaceCopy.readyHeadline), findsOneWidget);
    });

    testWidgets('Back from where you are returns to the welcome', (tester) async {
      await pumpSpace(tester);
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      await tapAndSettle(tester, find.bySemanticsLabel('Back to your space'));
      expect(findParagraph(SpaceCopy.headline(SpaceKind.her)), findsOneWidget);
    });

    testWidgets('Not now keeps nothing, and setup goes straight on', (tester) async {
      final r = await pumpSpace(tester);
      await tapAndSettle(tester, find.text(SpaceCopy.notNow));
      expect(r.service.skipped, 1);
      expect(r.service.opened, isEmpty);
      expect(r.done, ['health']);
      expect(findParagraph(SpaceCopy.readyHeadline), findsNothing);
    });

    testWidgets('a refusal or no network: said plainly, nothing moves on', (tester) async {
      final service = FakeSpaceService(result: const SpaceRefused('consent_needed'));
      final r = await pumpSpace(tester, service: service);
      await tapAndSettle(tester, find.text(SpaceCopy.notNow));
      expect(find.text(SpaceCopy.consentFirst), findsOneWidget);
      service.result = const SpaceFailed(SendCopy.unreachable);
      await tapAndSettle(tester, find.text(SpaceCopy.notNow));
      expect(find.text(SendCopy.unreachable), findsOneWidget);
      expect(r.done, isEmpty);
    });
  });

  group('only for women (Aadhaar offline, checked on the server)', () {
    Future<void> openHer(WidgetTester tester) async {
      await tapAndSettle(tester, find.text(SpaceCopy.open));
    }

    testWidgets('not confirmed yet: confirm once with UIDAI’s file and share code, then where you are', (tester) async {
      final service = FakeSpaceService(check: const GenderCheck(checked: false, woman: false));
      await pumpSpace(tester, service: service);
      expect(find.text(SpaceCopy.onlyWomen), findsOneWidget);
      await openHer(tester);
      expect(findParagraph(SpaceCopy.confirmHeadline), findsOneWidget);
      expect(find.text(SpaceCopy.confirmWhy), findsOneWidget);
      expect(SpaceCopy.confirmWhy, contains('never keep your Aadhaar number'));
      for (final step in SpaceCopy.confirmSteps) {
        expect(find.text(step), findsOneWidget);
      }
      // Confirm waits for the file and all four digits
      await tapAndSettle(tester, find.text(SpaceCopy.confirm));
      expect(service.confirms, isEmpty);
      await tapAndSettle(tester, find.bySemanticsLabel(SpaceCopy.chooseFile));
      expect(find.text('offlineaadhaar.zip'), findsOneWidget);
      await tester.enterText(find.byType(EditableText), '24a68');
      await tester.pump();
      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, '2468');
      await tapAndSettle(tester, find.text(SpaceCopy.confirm));
      expect(service.confirms.single, (1200, '2468'));
      expect(findParagraph(SpaceCopy.whereHeadline), findsOneWidget);
    });

    testWidgets('a man’s Aadhaar: her space stays closed, his own space opens instead', (tester) async {
      final service = FakeSpaceService(
        check: const GenderCheck(checked: false, woman: false),
        womanResult: WomanResult.notWoman,
      );
      await pumpSpace(tester, service: service);
      await openHer(tester);
      await tapAndSettle(tester, find.bySemanticsLabel(SpaceCopy.chooseFile));
      await tester.enterText(find.byType(EditableText), '1357');
      await tester.pump();
      await tapAndSettle(tester, find.text(SpaceCopy.confirm));
      expect(findParagraph(SpaceCopy.notWomanHeadline), findsOneWidget);
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      expectOpened(service, SpaceKind.his, null, []);
      expect(findParagraph(SpaceCopy.readyHeadline), findsOneWidget);
    });

    testWidgets('already checked and not a woman: straight to closed, never the form', (tester) async {
      await pumpSpace(tester, service: FakeSpaceService(check: const GenderCheck(checked: true, woman: false)));
      await openHer(tester);
      expect(findParagraph(SpaceCopy.notWomanHeadline), findsOneWidget);
    });

    for (final r in [
      WomanResult.identityInUse,
      WomanResult.notMatching,
      WomanResult.wrongCode,
      WomanResult.invalid,
      WomanResult.stale,
      WomanResult.failed,
    ]) {
      testWidgets('${r.name}: said plainly, and she stays to try again', (tester) async {
        final service = FakeSpaceService(check: const GenderCheck(checked: false, woman: false), womanResult: r);
        await pumpSpace(tester, service: service);
        await openHer(tester);
        await tapAndSettle(tester, find.bySemanticsLabel(SpaceCopy.chooseFile));
        await tester.enterText(find.byType(EditableText), '2468');
        await tester.pump();
        await tapAndSettle(tester, find.text(SpaceCopy.confirm));
        expect(find.text(SpaceCopy.womanProblem(r)), findsOneWidget);
        expect(findParagraph(SpaceCopy.confirmHeadline), findsOneWidget);
      });
    }

    testWidgets('can’t reach the server to check: said, nothing opens', (tester) async {
      await pumpSpace(tester, service: FakeSpaceService(check: null));
      await openHer(tester);
      expect(find.text(SpaceCopy.womanProblem(WomanResult.failed)), findsOneWidget);
      expect(findParagraph(SpaceCopy.headline(SpaceKind.her)), findsOneWidget);
    });

    test('the server’s words', () {
      expect(womanResultFor('woman'), WomanResult.woman);
      expect(womanResultFor('not_woman'), WomanResult.notWoman);
      expect(womanResultFor('identity_in_use'), WomanResult.identityInUse);
      expect(womanResultFor('not_matching'), WomanResult.notMatching);
      expect(womanResultFor('wrong_code'), WomanResult.wrongCode);
      expect(womanResultFor('invalid'), WomanResult.invalid);
      expect(womanResultFor('stale'), WomanResult.stale);
      expect(womanResultFor('not_ready'), WomanResult.failed);
      expect(womanResultFor(null), WomanResult.failed);
    });
  });

  group('his space and your space', () {
    testWidgets('his space: a feather, a male doctor; Open my space saves it and it is ready', (tester) async {
      final r = await pumpSpace(tester, kind: SpaceKind.his);
      expect(find.text(SpaceCopy.doctor(SpaceKind.his)), findsOneWidget);
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      expectOpened(r.service, SpaceKind.his, null, []);
      expect(findParagraph(SpaceCopy.readyHeadline), findsOneWidget);
    });

    testWidgets('your space: they pick its topics (teens never see pregnancy)', (tester) async {
      final r = await pumpSpace(tester, kind: SpaceKind.your);
      expect(findParagraph(SpaceCopy.headline(SpaceKind.your)), findsOneWidget);
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      expect(findParagraph(SpaceCopy.topicsHeadline), findsOneWidget);
      await tapAndSettle(tester, find.text(SpaceTopic.mind.label));
      await tapAndSettle(tester, find.text(SpaceTopic.periods.label));
      await tapAndSettle(tester, find.text(SpaceCopy.next));
      expectOpened(r.service, SpaceKind.your, null, [SpaceTopic.periods, SpaceTopic.mind]);
    });

    testWidgets('your space for a teen has no pregnancy topic', (tester) async {
      await pumpSpace(tester, kind: SpaceKind.your, teen: true);
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      expect(find.text(SpaceTopic.pregnancy.label), findsNothing);
      expect(find.text(SpaceTopic.periods.label), findsOneWidget);
    });
  });

  group('the gender step', () {
    for (final (g, note) in [
      (Gender.woman, 'A space just for you is waiting.'),
      (Gender.man, 'Got it. Everything in ApneDoctors is here for you.'),
      (Gender.another, 'You’ll choose what your space is about.'),
      (Gender.undisclosed, 'That’s okay. Your space is still yours.'),
    ]) {
      testWidgets('${g.name}: a warm word for every choice', (tester) async {
        await pumpAboutYou(
          tester,
          draft: const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 2002),
        );
        await confirmBirth(tester);
        expect(find.text(note), findsNothing);
        if (g == Gender.another || g == Gender.undisclosed) {
          // under "Other options" (founder, 2026-12-14)
          expect(find.text(g.label), findsNothing);
          await tester.tap(find.text(PzAboutCopy.otherGenders));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
        }
        await tester.tap(find.text(g.label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text(note), findsOneWidget);
        expect(SpaceCopy.genderNote(g.server), note);
      });
    }
  });

  group('getting here', () {
    testWidgets('your rules → your health (G8), the plan’s order; her space opens later, from Today', (tester) async {
      setPhone(tester, const Size(390, 844));
      final store = MemoryLaunchStore()..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false});
      final r = GoRouter(
        initialLocation: Routes.consent,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.consent, pageBuilder: consentPage),
          ...atlasRoutes(),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          reducedMotion: true,
          overrides: [
            launchStoreProvider.overrideWithValue(store),
            consentSaverProvider.overrideWithValue(FakeConsentSaver()),
            spaceServiceProvider.overrideWithValue(FakeSpaceService()),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(find.text(ConsentCopy.agree));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.tap(find.text(ConsentCopy.next));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.byType(YourHealth), findsOneWidget);
      expect(find.byType(SpaceScreen), findsNothing);
      expect(find.textContaining('Priya'), findsWidgets, reason: 'her medical ID carries the name she typed');
    });

    testWidgets('HS-39 her space is ready: Open my space opens the lotus, back returns, Later goes on', (tester) async {
      setPhone(tester, const Size(390, 844));
      final store = MemoryLaunchStore()..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false});
      final r = GoRouter(
        initialLocation: Routes.space,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.space, pageBuilder: spacePage),
          GoRoute(path: Routes.her, pageBuilder: herPage),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          reducedMotion: true,
          overrides: [
            launchStoreProvider.overrideWithValue(store),
            porcelainHomeProvider.overrideWithValue(false),
            spaceServiceProvider.overrideWithValue(FakeSpaceService()),
            herServiceProvider.overrideWithValue(FakeHerService()),
            herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tapAndSettle(tester, find.text(SpaceCopy.open));
      await tapAndSettle(tester, find.text(HerStage.periods.label));
      await tapAndSettle(tester, find.text(SpaceCopy.next));
      expect(findParagraph(SpaceCopy.readyHeadline), findsOneWidget);
      expect(find.text(SpaceCopy.later), findsOneWidget);
      await tapAndSettle(tester, find.text(SpaceCopy.open), const Duration(milliseconds: 2400));
      expect(find.byType(HerHomeScreen), findsOneWidget);
      expect(findParagraph('your rhythm.'), findsOneWidget);
      await tapAndSettle(tester, find.bySemanticsLabel('Back'));
      expect(find.byType(HerHomeScreen), findsNothing);
      expect(findParagraph(SpaceCopy.readyHeadline), findsOneWidget);
    });

    testWidgets('GI-05: reopened with the space step next, your health (G8) opens again', (tester) async {
      setPhone(tester, const Size(390, 844));
      resetLaunchRestore();
      final r = GoRouter(
        redirect: restoreOnLaunch,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          ...atlasRoutes(),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          reducedMotion: true,
          overrides: [
            signedInProvider.overrideWithValue(true),
            launchStoreProvider.overrideWithValue(
              MemoryLaunchStore()
                ..onboardingStep = 'space'
                ..savedBasics = jsonEncode({'first': 'Arjun', 'gender': 'man', 'teen': false}),
            ),
            spaceServiceProvider.overrideWithValue(FakeSpaceService()),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(YourHealth), findsOneWidget);
    });
  });

  group('rules', () {
    test('which space a gender opens first (a default, never a lock)', () {
      expect(SpaceKind.forGender('woman'), SpaceKind.her);
      expect(SpaceKind.forGender('man'), SpaceKind.his);
      expect(SpaceKind.forGender('another'), SpaceKind.your);
      expect(SpaceKind.forGender('undisclosed'), SpaceKind.your);
      expect(SpaceKind.forGender(null), SpaceKind.your);
    });

    test('the server’s reply', () {
      expect((spaceResultFromReply({'next_step': 'health'}) as SpaceSaved).nextStep, 'health');
      expect(spaceResultFromReply(null), isA<SpaceFailed>());
    });

    test('About you remembers who you are for the space', () {
      final who = savedWho(
        MemoryLaunchStore()..savedBasics = jsonEncode({'first': 'Meera', 'gender': 'woman', 'teen': true}),
      );
      expect([who.kind, who.teen, who.first], [SpaceKind.her, true, 'Meera']);
      expect(savedWho(MemoryLaunchStore()).kind, SpaceKind.your);
    });
  });
}
