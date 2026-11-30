import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/about_you/about_you_screen.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/consent_parts.dart';
import 'package:apnedoctors/features/consent/consent_screen.dart';
import 'package:apnedoctors/features/consent/notice_screen.dart';
import 'package:apnedoctors/features/get_started/get_started_a.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart' show SendCopy;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/shared/widgets/primary_button.dart';

import '../support/about_driver.dart';
import '../support/consent_driver.dart';
import '../support/fonts.dart';
import '../support/harness.dart';

Finder get improveSwitch => find.byType(KpSwitch).first;
Finder get researchSwitch => find.byType(KpSwitch).last;
bool on(WidgetTester tester, Finder f) => tester.widget<KpSwitch>(f).value;
GsMood mood(WidgetTester tester) => tester.widget<GetStartedA>(find.byType(GetStartedA)).mood;

Future<void> agree(WidgetTester tester) async {
  await tester.tap(find.text(ConsentCopy.agree));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1600));
}

void main() {
  setUpAll(loadAppFonts);

  group('your health, your rules', () {
    testWidgets('three promises in plain words; the optional uses are off until turned on', (tester) async {
      await pumpConsent(tester);
      expect(findParagraph(ConsentCopy.headline), findsOneWidget);
      for (final t in [ConsentCopy.keepTitle, ConsentCopy.seeTitle, ConsentCopy.controlTitle]) {
        expect(find.text(t), findsOneWidget);
      }
      expect(on(tester, improveSwitch), isFalse); // never pre-switched (DPDP)
      expect(on(tester, researchSwitch), isFalse);
      expect(find.text(ConsentCopy.sealWaiting), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('${ConsentCopy.improve}. ${ConsentCopy.improveSub}')),
        isSemantics(isToggled: false, hasToggledState: true),
      );
    });

    testWidgets('I agree saves care with the notice version and each switch as it stands, then the a seals it', (
      tester,
    ) async {
      final r = await pumpConsent(tester);
      await tester.tap(improveSwitch);
      await tester.pump();
      expect(on(tester, improveSwitch), isTrue);
      await agree(tester);
      expect(r.saver.calls.single, (version: Notice.version, improve: true, research: false));
      expect(find.byType(MoharSeal), findsOneWidget);
      expect(find.bySemanticsLabel('Sealed: your health, your rules'), findsOneWidget);
      expect(find.textContaining(ConsentCopy.saved), findsOneWidget);
      expect(r.store.onboardingStep, 'space'); // closing the app now doesn't ask again
      await tester.tap(find.text(ConsentCopy.next));
      expect(r.done, ['space']);
    });

    testWidgets('the seal lands with the a: it flies down, becomes the seal, and pops back happy', (tester) async {
      await pumpConsent(tester, reduced: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(ConsentCopy.agree));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(SealSpot), findsOneWidget); // still on its way
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(MoharSeal), findsOneWidget); // landed
      await tester.pump(const Duration(milliseconds: 1200));
      expect(mood(tester), GsMood.happy);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('after agreeing, a switch saves as it is flipped, and flips back if that fails', (tester) async {
      final r = await pumpConsent(tester);
      await agree(tester);
      await tester.tap(researchSwitch);
      await tester.pump();
      expect(r.saver.calls.last, (version: Notice.version, improve: false, research: true));
      r.saver.next = const ConsentFailed(SendCopy.unreachable);
      await tester.tap(improveSwitch);
      await tester.pump();
      await tester.pump();
      expect(on(tester, improveSwitch), isFalse);
      expect(find.text(SendCopy.unreachable), findsOneWidget);
    });

    testWidgets('Not now: an honest sheet; nothing is recorded; Go back returns', (tester) async {
      final r = await pumpConsent(tester);
      await tapAndSettle(tester, find.text(ConsentCopy.notNow));
      expect(find.text(ConsentCopy.sheetTitle), findsOneWidget);
      expect(find.text(ConsentCopy.sheetBody), findsOneWidget);
      expect(mood(tester), GsMood.worried);
      await tapAndSettle(tester, find.text(ConsentCopy.goBack));
      expect(find.text(ConsentCopy.sheetTitle), findsNothing);
      expect(r.saver.calls, isEmpty);
    });

    testWidgets('Read the full notice opens the notice', (tester) async {
      final r = await pumpConsent(tester);
      await tester.tap(find.text(ConsentCopy.readNotice));
      expect(r.events, ['notice']);
    });

    testWidgets('a teen whose parent hasn’t said yes is sent to the parent’s yes first', (tester) async {
      final r = await pumpConsent(tester, saver: FakeConsentSaver(next: const NeedsParent()));
      await agree(tester);
      expect(r.events, ['parent']);
      expect(find.text(ConsentCopy.parentFirst), findsOneWidget);
      expect(find.byType(MoharSeal), findsNothing);
    });

    testWidgets('GI-67: the server can’t be reached: say so, and I agree tries again', (tester) async {
      final saver = FakeConsentSaver(next: const ConsentFailed(SendCopy.unreachable));
      await pumpConsent(tester, saver: saver);
      await agree(tester);
      expect(find.text(SendCopy.unreachable), findsOneWidget);
      expect(find.text(ConsentCopy.agree), findsOneWidget);
      saver.next = null;
      await agree(tester);
      expect(find.byType(MoharSeal), findsOneWidget);
    });

    testWidgets('GI-66: a slow save says so after 10 s, and never runs twice', (tester) async {
      final saver = FakeConsentSaver(hold: true);
      await pumpConsent(tester, saver: saver);
      await tester.tap(find.text(ConsentCopy.agree));
      await tester.pump();
      expect(find.bySemanticsLabel(ConsentCopy.saving), findsOneWidget);
      expect(mood(tester), GsMood.thinking);
      await tester.tap(find.bySemanticsLabel(ConsentCopy.saving));
      await tester.pump(const Duration(seconds: 11));
      expect(find.text('This is taking longer than usual.'), findsOneWidget);
      expect(saver.calls, hasLength(1));
      saver.pending!.complete(const Agreed('health'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      expect(find.byType(MoharSeal), findsOneWidget);
    });

    testWidgets('GI-61: the page under the Not now sheet is hidden from screen readers', (tester) async {
      await pumpConsent(tester);
      await tapAndSettle(tester, find.text(ConsentCopy.notNow));
      final handle = tester.ensureSemantics();
      await tester.pump();
      expect(find.semantics.byLabel(ConsentCopy.agree), findsNothing);
      expect(find.semantics.byLabel(ConsentCopy.goBack), findsOne);
      handle.dispose();
    });
  });

  group('the privacy notice', () {
    testWidgets('every section, its version, and its blanks marked as blanks, never as real details', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(phone(const NoticeScreen(), reducedMotion: true));
      expect(find.text(Notice.meta), findsOneWidget);
      for (final s in Notice.sections.take(3)) {
        expect(find.text(s.heading), findsOneWidget);
      }
      expect(find.bySemanticsLabel(RegExp('to be filled: legal entity name')), findsOneWidget);
    });

    test('a blank is any text in square brackets, and the version is part of what is agreed to', () {
      final blanks = Notice.sections
          .expand((s) => [s.text, ...s.points])
          .expand((t) => RegExp(r'\[([^\]]+)\]').allMatches(t).map((m) => m.group(1)))
          .toSet();
      // days to erase was decided (30, 2026-11-29): version 3; the rest wait on the founder
      expect(blanks, {'LEGAL ENTITY NAME', 'CITY, STATE', 'NAME', 'EMAIL'});
      expect(Notice.version, startsWith('privacy-v3'));
    });
  });

  group('the server’s answers', () {
    test('in plain words', () {
      PostgrestException e(String m) => PostgrestException(message: m, code: '42501');
      expect(consentResultFor(e('parent_consent_needed')), isA<NeedsParent>());
      expect(consentResultFor(e('basics_first')), isA<NeedsBasics>());
      expect((consentResultFor(e('anything else')) as ConsentFailed).message, SendCopy.unreachable);
      expect(consentResultFromReply({'next_step': 'health', 'improve': true, 'research': false}), isA<Agreed>());
      expect(consentResultFromReply(null), isA<ConsentFailed>());
    });
  });

  group('getting here', () {
    testWidgets('from About you: Continue turns the saved card into the card of promises', (tester) async {
      setPhone(tester, const Size(390, 844));
      final store = MemoryLaunchStore()
        ..basicsDraft = const BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 2002).toJson();
      final r = GoRouter(
        initialLocation: Routes.aboutYou,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
          GoRoute(path: Routes.consent, pageBuilder: consentPage),
          GoRoute(path: Routes.notice, pageBuilder: noticePage),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          overrides: [
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            launchStoreProvider.overrideWithValue(store),
            basicsSaverProvider.overrideWithValue(FakeSaver()),
            consentSaverProvider.overrideWithValue(FakeConsentSaver()),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      Future<void> tapText(String t) async {
        await tester.tap(find.text(t));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));
      }

      await tapText(AboutCopy.next);
      await tapText(AboutCopy.yes);
      await tapText(Gender.woman.label);
      await tapText(AboutCopy.next);
      expect(store.onboardingStep, 'data_consent');
      await tester.tap(find.text(AboutCopy.next));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 20)); // mid-move
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(ConsentScreen), findsOneWidget);
      expect(tester.widget<ConsentScreen>(find.byType(ConsentScreen)).arrival.cardFrom, isNotNull);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AboutYouScreen), findsNothing);
      await tapText(ConsentCopy.readNotice);
      expect(find.byType(NoticeScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back to your rules'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(NoticeScreen), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('GI-05: signed in with the data consent next, the app opens on your rules', (tester) async {
      setPhone(tester, const Size(390, 844));
      resetLaunchRestore();
      final r = GoRouter(
        redirect: restoreOnLaunch,
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const SizedBox(key: ValueKey('home')),
          ),
          GoRoute(path: Routes.consent, pageBuilder: consentPage),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          reducedMotion: true,
          overrides: [
            signedInProvider.overrideWithValue(true),
            launchStoreProvider.overrideWithValue(MemoryLaunchStore()..onboardingStep = 'data_consent'),
            consentSaverProvider.overrideWithValue(FakeConsentSaver()),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(ConsentScreen), findsOneWidget);
    });
  });

  test('the sealed date reads like a person would say it', () {
    expect(ConsentCopy.sealedOn(DateTime(2026, 11, 28)), 'Sealed 28 November 2026.');
    expect(
      withClock(Clock.fixed(DateTime(2026, 1, 2)), () => ConsentCopy.sealedOn(clock.now())),
      'Sealed 2 January 2026.',
    );
  });

  testWidgets('the button stays the main action: I agree, then Continue in its place', (tester) async {
    await pumpConsent(tester);
    expect(
      tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, ConsentCopy.agree)).tone,
      ButtonTone.vermilion,
    );
    await agree(tester);
    expect(tester.widget<PrimaryButton>(find.widgetWithText(PrimaryButton, ConsentCopy.next)).tone, ButtonTone.ink);
  });
}
