import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/core/backend/backend.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/consent_screen.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/get_started_a.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/parent/parent_answer_screen.dart';
import 'package:apnedoctors/features/parent/parent_parts.dart';
import 'package:apnedoctors/shared/indian_phone.dart';
import 'package:apnedoctors/screens/atlas.dart' show atlasRoutes;
import 'package:apnedoctors/screens/patient/p1_parent_yes.dart' show ParentYes;

import '../support/account_driver.dart';
import '../support/about_driver.dart';
import '../support/code_driver.dart';
import '../support/consent_driver.dart';
import '../support/fonts.dart';
import '../support/get_started_driver.dart';
import '../support/harness.dart';
import '../support/parent_driver.dart';

int beads(WidgetTester tester) => tester.widget<MarigoldThread>(find.byType(MarigoldThread)).done;
GsMood mood(WidgetTester tester) => tester.widget<GetStartedA>(find.byType(GetStartedA)).mood;

Future<void> askFor(WidgetTester tester, String number) async {
  await tester.enterText(phoneInput, number);
  await tester.pump();
  await tester.tap(find.text(ParentCopy.ask));
  await settle(tester);
}

void main() {
  setUpAll(loadAppFonts);

  group('asking (the teen)', () {
    testWidgets('the parent’s number, then the message opens in WhatsApp, ready to send', (tester) async {
      final r = await pumpParent(tester);
      expect(findParagraph(ParentCopy.askHeadline), findsOneWidget);
      expect(find.text(ParentCopy.askWhy(15)), findsOneWidget);
      expect(
        ParentCopy.askWhy(15),
        'You’re 15, so a parent or guardian says yes before you chat with doctors, post or order medicines.',
      );
      expect(beads(tester), 0);
      await askFor(tester, '98765 43210');
      expect(r.service.asked, ['+919876543210']);
      expect(findParagraph(ParentCopy.sendHeadline), findsOneWidget);
      expect(beads(tester), 1);
      final msg = ParentCopy.message(firstName: 'Aarav', parent: parentPhone);
      expect(find.text(msg), findsOneWidget);
      expect(msg, contains('+91 98765 43210'));
      expect(msg, endsWith('– Aarav'));
      await tester.tap(find.text(ParentCopy.whatsapp));
      await tester.pump();
      expect(r.opened.single, whatsappLink(parentPhone, msg));
      expect(r.opened.single.host, 'wa.me');
      expect(r.opened.single.path, '/919876543210');
      expect(r.opened.single.queryParameters['text'], msg);
    });

    testWidgets('or as a text message, from the teen’s own phone (free)', (tester) async {
      final r = await pumpParent(tester);
      await askFor(tester, '9876543210');
      await tester.tap(find.text(ParentCopy.text));
      await tester.pump();
      expect(r.opened.single.scheme, 'sms');
      expect(r.opened.single.path, '+919876543210');
    });

    testWidgets('no WhatsApp on this phone: says so, and offers the text', (tester) async {
      await pumpParent(tester, opens: false);
      await askFor(tester, '9876543210');
      await tester.tap(find.text(ParentCopy.whatsapp));
      await tester.pump();
      await tester.pump();
      expect(find.text(ParentCopy.noWhatsapp), findsOneWidget);
    });

    testWidgets('GI-43: the parent’s number can’t be the teen’s own', (tester) async {
      await pumpParent(tester, service: FakeParentService(askResult: const AskRefused(AskRefusal.ownNumber)));
      await askFor(tester, '9876543210');
      expect(findParagraph(ParentCopy.ownNumber), findsOneWidget);
      expect(findParagraph(ParentCopy.askHeadline), findsOneWidget);
    });

    testWidgets('asking again within a minute: the server’s own wait', (tester) async {
      await pumpParent(tester, service: FakeParentService(askResult: const AskWait(42)));
      await askFor(tester, '9876543210');
      expect(find.text(ParentCopy.wait(42)), findsOneWidget);
    });

    testWidgets('GI-67: no network: say so', (tester) async {
      await pumpParent(tester, service: FakeParentService(askResult: const AskFailed(SendCopy.unreachable)));
      await askFor(tester, '9876543210');
      expect(find.text(SendCopy.unreachable), findsOneWidget);
    });
  });

  group('waiting (the teen)', () {
    testWidgets('the page checks by itself; when the parent says yes, the last marigold blooms', (tester) async {
      final service = FakeParentService(
        statuses: [
          ParentStatus(state: ParentState.pending, parent: parentPhone),
          ParentStatus(state: ParentState.granted, parent: parentPhone),
        ],
      );
      final r = await pumpParent(tester, service: service);
      await askFor(tester, '9876543210');
      await tester.tap(find.text(ParentCopy.sent));
      await settle(tester);
      expect(findParagraph(ParentCopy.waitHeadline), findsOneWidget);
      expect(beads(tester), 2);
      // G11: while they wait, booking with the parent, records and the emergency card already work
      for (final line in ParentCopy.already) {
        expect(find.text(line), findsOneWidget);
      }
      expect(find.text(ParentCopy.theySee), findsOneWidget);
      expect(find.text(ParentCopy.askedLine(parentPhone)), findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await settle(tester);
      expect(findParagraph(ParentCopy.waitHeadline), findsOneWidget); // still pending
      await tester.pump(const Duration(seconds: 8));
      await settle(tester);
      expect(findParagraph(ParentCopy.yesHeadline), findsOneWidget);
      expect(beads(tester), 3);
      expect(mood(tester), GsMood.celebrating);
      expect(r.store.onboardingStep, 'data_consent');
      await tester.tap(find.text(ParentCopy.next));
      expect(r.done, ['consent']);
    });

    testWidgets('Send it again reopens the message; Change the number goes back to it', (tester) async {
      await pumpParent(tester);
      await askFor(tester, '9876543210');
      await tester.tap(find.text(ParentCopy.sent));
      await settle(tester);
      await tester.tap(find.text(ParentCopy.sendAgain));
      await settle(tester);
      expect(findParagraph(ParentCopy.sendHeadline), findsOneWidget);
      await tester.tap(find.text(ParentCopy.sent));
      await settle(tester);
      await tester.tap(find.text(ParentCopy.change));
      await settle(tester);
      expect(findParagraph(ParentCopy.askHeadline), findsOneWidget);
      expect(tester.widget<EditableText>(phoneInput).controller.text, '98765 43210'); // kept
    });

    for (final (state, headline) in [
      (ParentState.declined, ParentCopy.noHeadline),
      (ParentState.expired, ParentCopy.expiredHeadline),
    ]) {
      testWidgets('GI-44: ${state.name}: said kindly, with a way to ask again', (tester) async {
        await pumpParent(
          tester,
          resume: true,
          service: FakeParentService(statuses: [ParentStatus(state: state)]),
        );
        await settle(tester);
        expect(findParagraph(headline), findsOneWidget);
        expect(mood(tester), GsMood.worried);
        await tester.tap(find.text(ParentCopy.askAgain));
        await settle(tester);
        expect(findParagraph(ParentCopy.askHeadline), findsOneWidget);
      });
    }

    testWidgets('GI-45: turned 18 while waiting: no yes needed any more', (tester) async {
      final r = await pumpParent(
        tester,
        resume: true,
        service: FakeParentService(statuses: [const ParentStatus(state: ParentState.notNeeded)]),
      );
      await settle(tester);
      expect(findParagraph(ParentCopy.eighteenHeadline), findsOneWidget);
      await tester.tap(find.text(ParentCopy.next));
      expect(r.done, ['consent']);
    });

    testWidgets('reopened while a request is out: straight back to waiting, with the number', (tester) async {
      await pumpParent(
        tester,
        resume: true,
        service: FakeParentService(
          statuses: [ParentStatus(state: ParentState.pending, parent: parentPhone)],
        ),
      );
      await settle(tester);
      expect(findParagraph(ParentCopy.waitHeadline), findsOneWidget);
      expect(find.text(ParentCopy.askedLine(parentPhone)), findsOneWidget);
    });

    testWidgets('GI-61: where the request stands, in words', (tester) async {
      await pumpParent(tester);
      expect(find.bySemanticsLabel('Asked: waiting, Sent: next, Their yes: next'), findsOneWidget);
    });
  });

  group('answering (the parent)', () {
    testWidgets('who is asking (a first name and age), what a yes means; yes, thank you, then their own setup', (
      tester,
    ) async {
      final r = await pumpAnswer(tester);
      expect(findParagraph(AnswerCopy.headline('Aarav')), findsOneWidget);
      expect(find.text(AnswerCopy.who('Aarav', 15)), findsOneWidget);
      // what a yes allows, what the parent sees, when it ends (canvas Y5): chat, posts and medicines wait for it
      expect(find.text(AnswerCopy.lets('Aarav')), findsOneWidget);
      expect(AnswerCopy.lets('Aarav'), contains('chat with doctors, post and order medicines'));
      expect(find.text(AnswerCopy.sees('Aarav')), findsOneWidget);
      expect(find.text(AnswerCopy.ends('Aarav')), findsOneWidget);
      await tester.tap(find.text(AnswerCopy.yes));
      await settle(tester);
      expect(r.service.answers, [('r1', true)]);
      expect(find.text(AnswerCopy.thanks('Aarav')), findsOneWidget);
      await tester.tap(find.text(AnswerCopy.setUp));
      expect(r.done, ['about']);
    });

    testWidgets('a no is kept too, and said plainly', (tester) async {
      final r = await pumpAnswer(tester);
      await tester.tap(find.text(AnswerCopy.no));
      await settle(tester);
      expect(r.service.answers, [('r1', false)]);
      expect(find.text(AnswerCopy.okay('Aarav')), findsOneWidget);
    });

    testWidgets('two children asking: one after the other', (tester) async {
      final r = await pumpAnswer(
        tester,
        requests: const [
          ParentRequest(id: 'a', firstName: 'Aarav', age: 15),
          ParentRequest(id: 'b', firstName: 'Mira', age: 13),
        ],
      );
      await tester.tap(find.text(AnswerCopy.yes));
      await settle(tester);
      await tester.tap(find.text('Next'));
      await settle(tester);
      expect(findParagraph(AnswerCopy.headline('Mira')), findsOneWidget);
      await tester.tap(find.text(AnswerCopy.yes));
      await settle(tester);
      expect(r.service.answers, [('a', true), ('b', true)]);
    });

    testWidgets('answered already, or run out: said plainly', (tester) async {
      await pumpAnswer(tester, service: FakeParentService(answerResult: const AnswerClosed()));
      await tester.tap(find.text(AnswerCopy.yes));
      await settle(tester);
      expect(find.text(AnswerCopy.notOpen), findsOneWidget);
    });
  });

  group('getting here', () {
    testWidgets('a teen: About you saved → their okay slip (G11), with their first name and age', (tester) async {
      setPhone(tester, const Size(390, 844));
      final y = istToday(DateTime.now()).year - 15;
      final store = MemoryLaunchStore()
        ..basicsDraft = BasicsDraft(step: 'birth', first: 'aarav', month: 1, year: y).toJson();
      final r = GoRouter(
        initialLocation: Routes.aboutYou,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
          GoRoute(path: Routes.parent, pageBuilder: parentPage),
          GoRoute(path: Routes.consent, pageBuilder: consentPage),
          ...atlasRoutes(),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          overrides: [
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            launchStoreProvider.overrideWithValue(store),
            porcelainHomeProvider.overrideWithValue(false),
            basicsSaverProvider.overrideWithValue(FakeSaver()),
            parentServiceProvider.overrideWithValue(FakeParentService()),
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

      await tapText(PzAboutCopy.next);
      await tapText(PzAboutCopy.yes);
      await tapText(Gender.man.label);
      await tapText(PzAboutCopy.next);
      expect(store.onboardingStep, 'parent');
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(ParentYes), findsOneWidget, reason: 'the plan’s G11: their own okay slip');
      expect(find.textContaining('Aarav, 15'), findsWidgets);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('a parent signing in with the number their teen gave answers first', (tester) async {
      setPhone(tester, const Size(390, 844));
      final store = MemoryLaunchStore()..pendingCode = PendingCode(e164: '+919876543210', sentAt: DateTime.now());
      final r = GoRouter(
        initialLocation: Routes.code,
        routes: [
          GoRoute(path: '/', builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.getStarted, builder: (context, state) => const SizedBox()),
          GoRoute(path: Routes.code, pageBuilder: codePage),
          GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
          GoRoute(path: Routes.parentAnswer, pageBuilder: parentAnswerPage),
          GoRoute(path: Routes.opening, pageBuilder: openingPage),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: r),
          overrides: [
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            launchStoreProvider.overrideWithValue(store),
            porcelainHomeProvider.overrideWithValue(false),
            accountServiceProvider.overrideWithValue(FakeAccountService()),
            codeVerifierProvider.overrideWithValue(FakeVerifier()),
            phoneCodeSenderProvider.overrideWithValue(FakeSender(next: const CodeSent())),
            basicsSaverProvider.overrideWithValue(FakeSaver()),
            parentServiceProvider.overrideWithValue(
              FakeParentService(
                requests: const [ParentRequest(id: 'r1', firstName: 'Aarav', age: 15)],
              ),
            ),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.enterText(codeInput, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(ParentAnswerScreen), findsOneWidget);
      expect(find.byType(PzCodeScreen), findsNothing);
      await tester.tap(find.text(AnswerCopy.yes));
      await settle(tester);
      await tester.tap(find.text(AnswerCopy.setUp));
      // then the account decides: a new account sets up from About you
      await settle(tester, const Duration(milliseconds: 900));
      await settle(tester, const Duration(milliseconds: 900));
      expect(find.byType(PzAboutScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('GI-05: a teen waiting for a parent reopens on their slip, waiting (G11)', (tester) async {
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
                ..onboardingStep = 'parent'
                ..savedBasics = jsonEncode({'first': 'Aarav', 'gender': 'man', 'teen': true, 'age': 15}),
            ),
            parentServiceProvider.overrideWithValue(
              FakeParentService(
                statuses: [ParentStatus(state: ParentState.pending, parent: parentPhone)],
              ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(ParentYes), findsOneWidget);
      expect(find.text('Waiting for their okay'), findsOneWidget);
      expect(find.textContaining('Aarav, 15'), findsWidgets);
    });

    testWidgets('your rules sends a teen without a parent’s yes to their slip first (G11)', (tester) async {
      setPhone(tester, const Size(390, 844));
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
            launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
            consentSaverProvider.overrideWithValue(FakeConsentSaver(next: const NeedsParent())),
            parentServiceProvider.overrideWithValue(FakeParentService()),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(find.text(ConsentCopy.agree));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(ParentYes), findsOneWidget);
      expect(find.byType(ConsentScreen), findsNothing);
    });
  });

  group('the server’s answers', () {
    test('in plain words', () {
      PostgrestException e(String m, [String? details]) =>
          PostgrestException(message: m, code: '22023', details: details);
      expect((askResultFor(e('own_number')) as AskRefused).kind, AskRefusal.ownNumber);
      expect((askResultFor(e('phone_invalid')) as AskRefused).kind, AskRefusal.invalid);
      expect((askResultFor(e('not_a_teen')) as AskRefused).kind, AskRefusal.notTeen);
      expect((askResultFor(e('already_granted')) as AskRefused).kind, AskRefusal.alreadyGranted);
      expect((askResultFor(e('wait', '37')) as AskWait).seconds, 37);
      expect(askResultFor(e('anything')), isA<AskFailed>());
    });

    test('where a request stands, read from the server', () {
      final s = ParentStatus.fromJson({
        'consent': 'pending',
        'age_band': '13-17',
        'request': {'status': 'pending', 'parent_phone': '919876543210'},
      });
      expect(s.state, ParentState.pending);
      expect(s.parent?.e164, '+919876543210');
      expect(
        ParentStatus.fromJson({'consent': 'not_needed', 'age_band': '18+', 'request': null}).state,
        ParentState.notNeeded,
      );
      expect(ParentStatus.fromJson({'consent': 'needed', 'age_band': '13-17'}).state, ParentState.needed);
      expect(ParentRequest.fromJson({'request_id': 'x', 'first_name': 'Aarav', 'age': 15})?.age, 15);
      expect(ParentRequest.fromJson({'oops': 1}), isNull);
    });

    test('the links open the right app at the right number', () {
      final p = parseIndianPhone('98765 43210') as PhoneOk;
      expect(whatsappLink(p, 'hi there').toString(), 'https://wa.me/919876543210?text=hi+there');
      expect(textLink(p, 'hi').toString(), 'sms:+919876543210?body=hi');
    });
  });
}
