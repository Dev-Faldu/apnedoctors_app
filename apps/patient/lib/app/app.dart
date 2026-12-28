import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show DefaultCupertinoLocalizations;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show DefaultMaterialLocalizations;

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend/backend.dart';
import '../core/porcelain/porcelain.dart';
import '../screens/atlas.dart';
import '../screens/live.dart' show LiveSetup;
import '../screens/patient/p1_sign_in.dart' show NoAccountYet;
import '../screens/patient/p1_your_rules.dart';
import '../screens/patient/p4_system_live.dart' show LiveWentWrong;
import '../features/account/account.dart';
import '../features/account/account_screens.dart';
import '../core/theme/tokens.dart';
import '../features/about_you/pz_about.dart';
import '../features/about_you/basics.dart';
import '../features/book/book.dart' show Department, DoctorProfile, Place, TokenTime, Visit, VisitDoctor;
import '../features/book/care_screen.dart';
import '../features/book/day_screen.dart';
import '../features/book/doctor_screen.dart';
import '../features/book/find_screens.dart';
import '../features/book/token_screens.dart';
import '../features/book/visit_screen.dart';
import '../features/meds/med_screens.dart';
import '../features/companion/companion.dart' show AutoKind;
import '../features/companion/companion_screens.dart';
import '../features/meds/meds.dart' show MedDay, Medicine;
import '../features/meds/meds_screens.dart';
import '../features/pad/care_now.dart';
import '../features/pad/pad_home.dart';
import '../features/pad/pad_screens.dart';
import '../features/pad/plan_screens.dart';
import '../features/pad/rx.dart' show Checkin, Prescription;
import '../features/consent/consent.dart';
import '../features/consent/consent_screen.dart';
import '../features/consent/notice_screen.dart';
import '../features/parent/parent.dart';
import '../features/parent/parent_answer_screen.dart';
import '../features/parent/parent_screen.dart';
import '../features/space/space.dart';
import '../features/space/space_screen.dart';
import '../features/card/card_screen.dart';
import '../features/card/card_view_screen.dart';
import '../features/her/her_home_screen.dart';
import '../features/her/her_deep.dart' show HerPart;
import '../features/her/her_deep_screens.dart';
import '../features/fam/fam.dart' show FamLink;
import '../features/fam/fam_screens.dart';
import '../features/mind/mind_screens.dart';
import '../features/records/records.dart' show PaperRecord;
import '../features/records/records_screens.dart';
import '../features/space/space_home_screen.dart';
import '../features/notify/notify_screen.dart';
import '../features/today/today_screen.dart';
import '../features/you/you_screen.dart';
import '../features/pro/application_screen.dart';
import '../features/pro/partner_screens.dart';
import '../features/pro/practice_screen.dart';
import '../features/pro/pro.dart';
import '../features/review/review.dart' show QueueItem;
import '../features/review/review_screens.dart';
import '../features/get_started/pz_code.dart';
import '../features/get_started/code_verifier.dart';
import '../features/get_started/pz_number.dart';
import '../features/launch/launch_gate.dart';
import '../features/launch/launch_state.dart' show OnboardingStep;
import '../features/launch/launch_store.dart';
import '../shared/indian_phone.dart';
import 'account_flow.dart';
import 'frame_meter.dart';
import 'live_host.dart';
import '../features/reminders/reminders.dart' show ReminderKeeper;
import '../features/reminders/reminders_screen.dart';

export 'account_flow.dart' show OnHoldArrival, WelcomeArrival, authExpiredProvider, stepFrom;

/// Routes. Welcome lives under the launch gate; each door opens its own path.
abstract final class Routes {
  static const getStarted = '/get-started';
  static const signIn = '/sign-in';
  static const noAccount = '/sign-in/no-account';
  static const opening = '/opening-account';
  static const onHold = '/on-hold';
  static const deletion = '/set-to-be-deleted';
  static const code = '/code';
  static const aboutYou = '/about-you';
  static const consent = '/your-rules';
  static const notice = '/privacy-notice';
  static const terms = '/terms';
  static const parent = '/a-parents-yes';
  static const parentAnswer = '/answer-a-request';
  static const space = '/your-space';
  static const her = '/her-space';
  static const card = '/your-card';
  static const notify = '/notifications';
  static const today = '/today';
  static const cardView = '/my-card';
  static const you = '/you';

  // For doctors and partners (PR0–PR5)
  static const partners = '/partners';
  static const partnersJoin = '/partners/join';
  static const partnersSignIn = '/partners/sign-in';
  static const application = '/partners/application';
  static const practice = '/partners/practice';

  // Reviewing partners (PR6–PR7, reviewers only; the server checks every call)
  static const review = '/review';
  static const reviewApplication = '/review/application';
  static const reviewPhoto = '/review/photo';

  // The care journey (docs/product/specs/book.md) and the doctor's Today (P5)
  static const find = '/find';
  static const places = '/find/places';
  static const place = '/find/place';
  static const doctor = '/find/doctor';
  static const who = '/find/who';
  static const confirm = '/find/confirm';
  static const token = '/find/token';
  static const visits = '/care';
  static const visit = '/care/visit';
  static const myDay = '/partners/today';

  // In the room and after (docs/product/specs/consult.md): the doctor's pad, the patient's plan
  static const brief = '/partners/brief';
  static const pad = '/partners/pad';
  static const padHome = '/partners/pad-home';
  static const templates = '/partners/templates';
  static const prescriptions = '/partners/prescriptions';
  static const plan = '/care/plan';
  static const chemist = '/care/chemist';
  static const checkin = '/care/checkin';

  // Medicines: your day on a sun arc (docs/product/specs/medicines.md)
  static const medicines = '/care/medicines';
  static const medicine = '/care/medicines/one';
  static const medDay = '/care/medicines/day';
  static const medAdd = '/care/medicines/add';
  static const medReport = '/care/medicines/report';
  static const medLarge = '/care/medicines/large';
  static const medDone = '/care/medicines/done';

  // the companion (docs/product/specs/companion.md)
  static const handled = '/handled';
  static const ai = '/you/ai';

  // reminders on this phone (docs/product/specs/reminders.md)
  static const reminders = '/you/reminders';
  static const mind = '/mind';
  static const records = '/care/records';
  static const recordsAdd = '/care/records/add';
  static const paper = '/care/records/paper';
  static const vaccines = '/care/records/vaccines';
  static const readings = '/care/records/readings';
  static const healthId = '/care/records/health-id';
  static const fam = '/fam';
  static const famAdd = '/fam/add';
  static const famJoin = '/fam/join';
  static const famMember = '/fam/member';
  static const famLooked = '/fam/looked';
  static const spaceHome = '/my-space';
  static const quit = '/my-space/quit';
}

final router = GoRouter(
  initialLocation: atlasOn ? '/atlas' : '/',
  redirect: restoreOnLaunch,
  routes: [...atlasRoutes(), ...appRoutes()],
  errorPageBuilder: appErrorPage,
);

/// A link to a page that doesn't exist (X15): that it didn't open, nothing changed, and the way back.
Page<void> appErrorPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, const PorcelainScope(mode: PorcelainMode.day, child: LiveWentWrong()));

/// Every page of the real app, by its route: the router above and the journey tests share this one list, so a test
/// walks exactly the paths people do.
List<RouteBase> appRoutes() => [
  GoRoute(
    path: '/',
    builder: (context, state) =>
        LaunchGate(arrival: state.extra is WelcomeArrival ? state.extra! as WelcomeArrival : null),
  ),
  GoRoute(path: Routes.getStarted, pageBuilder: getStartedPage),
  GoRoute(path: Routes.signIn, pageBuilder: signInPage),
  GoRoute(path: Routes.opening, pageBuilder: openingPage),
  GoRoute(path: Routes.onHold, pageBuilder: onHoldPage),
  GoRoute(path: Routes.noAccount, pageBuilder: noAccountPage),
  GoRoute(path: Routes.deletion, pageBuilder: deletionPage),
  GoRoute(path: Routes.code, pageBuilder: codePage),
  GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
  GoRoute(path: Routes.consent, pageBuilder: consentPage),
  GoRoute(path: Routes.notice, pageBuilder: noticePage),
  GoRoute(path: Routes.terms, pageBuilder: termsPage),
  GoRoute(path: Routes.parent, pageBuilder: parentPage),
  GoRoute(path: Routes.parentAnswer, pageBuilder: parentAnswerPage),
  GoRoute(path: Routes.space, pageBuilder: spacePage),
  // her space in Porcelain on the live service (founder, 2026-12-22); the older screens stay for the atlas build
  GoRoute(path: Routes.her, redirect: (context, state) => _famLive(context, '/s/H1'), pageBuilder: herPage),
  GoRoute(
    path: '${Routes.her}/:part',
    redirect: (context, state) => _famLive(context, '/s/${_herPlanId[state.pathParameters['part']] ?? 'H1'}'),
    pageBuilder: herPartPage,
  ),
  GoRoute(path: Routes.mind, pageBuilder: mindPage),
  GoRoute(path: '${Routes.mind}/:part', pageBuilder: mindPage),
  GoRoute(
    path: Routes.records,
    // the real app's records are Porcelain on the live services (Care's row, a vaccine reminder tapped)
    redirect: (context, state) =>
        atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : '/s/R1',
    pageBuilder: recordsPage,
  ),
  GoRoute(path: Routes.recordsAdd, pageBuilder: recordsAddPage),
  GoRoute(path: Routes.paper, pageBuilder: paperPage),
  GoRoute(
    path: Routes.vaccines,
    // a vaccine reminder tapped opens the Porcelain vaccines (yours: the reminders are only for your own)
    redirect: (context, state) =>
        atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : '/s/R5',
    pageBuilder: vaccinesPage,
  ),
  GoRoute(path: Routes.readings, pageBuilder: readingsPage),
  GoRoute(path: Routes.healthId, pageBuilder: healthIdPage),
  // the real app's fam is Porcelain on the live service (the Fam tab, a fam note tapped, a code sent to you)
  GoRoute(path: Routes.fam, redirect: (context, state) => _famLive(context, '/s/FAMHOME'), pageBuilder: famPage),
  GoRoute(path: Routes.famAdd, redirect: (context, state) => _famLive(context, '/s/ADDFAM'), pageBuilder: famAddPage),
  GoRoute(path: Routes.famJoin, redirect: (context, state) => _famLive(context, '/s/INVITE'), pageBuilder: famJoinPage),
  GoRoute(
    path: Routes.famMember,
    redirect: (context, state) => _famLive(context, '/s/FAMHOME'),
    pageBuilder: famMemberPage,
  ),
  GoRoute(
    path: Routes.famLooked,
    redirect: (context, state) => _famLive(context, '/s/FAMHOME'),
    pageBuilder: famLookedPage,
  ),
  GoRoute(path: Routes.spaceHome, pageBuilder: spaceHomePage),
  // quit tobacco is for anyone now (founder, 2026-12-27): the real app opens the Porcelain page
  GoRoute(path: Routes.quit, redirect: (context, state) => _famLive(context, '/s/QUIT'), pageBuilder: quitPage),
  GoRoute(path: Routes.card, pageBuilder: cardPage),
  GoRoute(path: Routes.notify, pageBuilder: notifyPage),
  // Today is the Porcelain TODAY on the account (the plan's home); the older Today stays only for the atlas build
  GoRoute(
    path: Routes.today,
    redirect: (context, state) =>
        atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : '/s/TODAY',
    pageBuilder: todayPage,
  ),
  GoRoute(path: '/soon/:id', pageBuilder: (context, state) => _fadePage(state, LiveSoon(state.pathParameters['id']!))),
  GoRoute(path: Routes.cardView, pageBuilder: cardViewPage),
  GoRoute(path: Routes.you, pageBuilder: youPage),
  GoRoute(path: Routes.partners, pageBuilder: partnersPage),
  GoRoute(
    path: Routes.partnersJoin,
    redirect: (context, state) => _partnersLive(context) ? '/s/PT1' : null,
    pageBuilder: partnersJoinPage,
  ),
  GoRoute(path: Routes.partnersSignIn, pageBuilder: partnersSignInPage),
  // a doctor's application is Pro's Porcelain screens on the live server (P3 → P4); pharmacies, labs and hospitals keep
  // the partners' application until theirs are drawn
  GoRoute(
    path: Routes.application,
    redirect: (context, state) => _proLive(context) || _partnersLive(context) ? '/s/P4' : null,
    pageBuilder: applicationPage,
  ),
  GoRoute(path: Routes.practice, pageBuilder: practicePage),
  GoRoute(path: Routes.review, pageBuilder: reviewPage),
  GoRoute(path: Routes.reviewApplication, pageBuilder: reviewApplicationPage),
  GoRoute(path: Routes.reviewPhoto, pageBuilder: reviewPhotoPage),
  ...careRoutes,
];

/// In the real app, a doctor's Pro is the Porcelain screens on the live services (founder, 2026-12-23).
bool _proLive(BuildContext context) {
  if (atlasOn) return false;
  final c = ProviderScope.containerOf(context, listen: false);
  return c.read(porcelainHomeProvider) && c.read(launchStoreProvider).proKind == ProKind.doctor.server;
}

/// The real app's partners (pharmacies, labs and every other kind) apply and work in Porcelain's Partners screens.
bool _partnersLive(BuildContext context) {
  if (atlasOn) return false;
  return ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider);
}

bool _restoreChecked = false;

/// Once, at launch, the app goes back to where someone left off:
/// - a code sent in the last 10 minutes and not yet entered: the code screen (GI-29);
/// - signed in with About you not yet saved: About you, with what they had typed (GI-05);
/// - signed in with About you saved and the data consent next: your rules (GI-05);
/// - signed in, a teen waiting for a parent's yes: the request, where it stands (GI-05, GI-06, GI-07);
/// - signed in with your space next: its welcome (GS6);
/// - a partner's kind chosen on this phone: their application if signed in, else "join as a partner." (PR-02, PR-18);
/// - signed in, with nothing known on this phone: Opening your account asks the account (GI-114, GI-115).
/// An under-13 lock on this phone wins over both (GI-16): the launch gate shows See you at 13.
String? restoreOnLaunch(BuildContext context, GoRouterState state) {
  if (_restoreChecked) return null;
  _restoreChecked = true;
  if (state.matchedLocation != '/') return null;
  final container = ProviderScope.containerOf(context, listen: false);
  final store = container.read(launchStoreProvider);
  final lock = store.under13Until;
  if (lock != null && lock.isAfter(clock.now())) return null;
  if (_pendingArrival(context) != null) return Routes.code;
  final partner = ProKind.from(store.proKind) != null;
  if (!container.read(signedInProvider)) return partner ? Routes.partnersJoin : null;
  if (partner) return Routes.application;
  if (store.basicsDraft != null) return Routes.aboutYou;
  if (store.onboardingStep == 'data_consent') return Routes.consent;
  // after your rules, setup follows the plan's screens and resumes where this phone got to (deep 01)
  if (const ['parent', 'space', 'health', 'notifications', 'done'].contains(store.onboardingStep)) {
    return liveResume(store.onboardingStep, LiveSetup.decode(store.setupDraft).at);
  }
  // signed in, and this phone knows nothing about the account yet (a new phone, or the account couldn't be read after
  // the code): ask it (GI-114, GI-115)
  if (store.onboardingStep == null || store.onboardingStep == 'basics') return Routes.opening;
  return null;
}

/// For tests: run the launch restore again.
@visibleForTesting
void resetLaunchRestore() => _restoreChecked = false;

/// Opens the app as it does at launch, where this phone was: after X13 or X14 stopped it and Check again found nothing
/// stopping it now.
void reopenWhereThisPhoneWas(GoRouter router) {
  _restoreChecked = false;
  router.go('/');
}

CodeArrival? _pendingArrival(BuildContext context) {
  final pending = ProviderScope.containerOf(context, listen: false).read(launchStoreProvider).pendingCode;
  if (pending == null || clock.now().difference(pending.sentAt) > CodeRules.pendingLife) return null;
  final phone = parseIndianPhone(pending.e164);
  if (phone is! PhoneOk) return null;
  return CodeArrival(phone: phone, sentAt: pending.sentAt, sends: pending.sends, door: Door.fromWire(pending.door));
}

/// Get started (G3, board SignNumber): the number, a Porcelain flow step. Its parts rise in as it fades in; Back fades
/// it out to Welcome.
Page<void> getStartedPage(BuildContext context, GoRouterState state) => _doorPage(context, state, Door.getStarted);

/// Sign in (SI1 · G6): the same screen, its own words; a number with no account is offered setup after the code (G6).
Page<void> signInPage(BuildContext context, GoRouterState state) => _doorPage(context, state, Door.signIn);

/// PR2: a partner's number, the same screen with its own line and no other door; after the code, the application
/// (`landAfterSignIn`).
Page<void> partnersSignInPage(BuildContext context, GoRouterState state) => _doorPage(context, state, Door.partner);

Page<void> _doorPage(BuildContext context, GoRouterState state, Door door) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: PorcelainTimes.glide,
  reverseTransitionDuration: PorcelainTimes.quick,
  child: Builder(
    builder: (context) => PorcelainScope(
      mode: PorcelainMode.day,
      child: PzNumberScreen(
        door: door,
        initialPhone: state.extra is String ? state.extra! as String : null,
        onPrivacy: () => context.push(Routes.notice),
        onTerms: () => context.push(Routes.terms),
        openCode: (arrival) => context.push<String>(Routes.code, extra: arrival),
        // signed in with Google: the account decides where to go, as after a code (GI-37)
        onGoogle: () => landAfterSignIn(context, door: door),
        // the other door, with the number typed so far (GI-117); it takes this one's place
        onOtherDoor: door == Door.partner
            ? null
            : (digits) =>
                  context.pushReplacement(door == Door.signIn ? Routes.getStarted : Routes.signIn, extra: digits),
      ),
    ),
  ),
  transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
    child: child,
  ),
);

/// The code screen (G4, Porcelain): it fades in while its parts rise in reading order (0.55 s; Back 0.25 s). Restored
/// after the app was closed (GI-29), it simply opens.
Page<void> codePage(BuildContext context, GoRouterState state) {
  final extra = state.extra;
  final arrival = extra is CodeArrival ? extra : _pendingArrival(context);
  if (arrival == null) return getStartedPage(context, state);
  final number = arrival.phone.national;
  final doorRoute = switch (arrival.door) {
    Door.signIn => Routes.signIn,
    Door.partner => Routes.partnersSignIn,
    Door.getStarted => Routes.getStarted,
  };
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: PorcelainTimes.glide,
    reverseTransitionDuration: PorcelainTimes.quick,
    child: PorcelainScope(
      mode: PorcelainMode.day,
      child: Builder(
        builder: (context) => PzCodeScreen(
          arrival: arrival,
          onBack: () => context.canPop() ? context.pop() : context.go(doorRoute, extra: number),
          onChange: () => context.canPop() ? context.pop('change') : context.go(doorRoute, extra: number),
          // signed in: the account decides where to go (GI-05, GI-33, GI-114)
          onVerified: () => landAfterSignIn(context, door: arrival.door),
        ),
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

/// About you (G7 name, BM born, GN gender; Porcelain): it fades in while its parts rise in reading order. Signed in,
/// the code screen and the doors before it are gone: there is no going back to them.
Page<void> aboutYouPage(BuildContext context, GoRouterState state) {
  final store = ProviderScope.containerOf(context, listen: false).read(launchStoreProvider);
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: PorcelainTimes.glide,
    reverseTransitionDuration: PorcelainTimes.quick,
    child: PorcelainScope(
      mode: PorcelainMode.day,
      child: Builder(
        builder: (context) => PzAboutScreen(
          draft: BasicsDraft.fromJson(store.basicsDraft),
          onDone: (saved, handOff) {
            // Welcome back will greet them by this name
            final c = ProviderScope.containerOf(context, listen: false);
            final r = c.read(rememberedProvider);
            if (r != null && handOff.firstName.trim().isNotEmpty) {
              c
                  .read(rememberedProvider.notifier)
                  .remember(Remembered(first: handOff.firstName.trim(), national: r.national));
            }
            // a teen's parent says yes first (GS4); an adult goes on to their rules (GS5)
            if (saved.teen) {
              context.go('/s/G11');
              return;
            }
            context.go(Routes.consent, extra: const ConsentArrival());
          },
        ),
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

class ApneDoctorsApp extends StatelessWidget {
  const ApneDoctorsApp({super.key, this.routerConfig});

  final RouterConfig<Object>? routerConfig;

  @override
  Widget build(BuildContext context) {
    return WidgetsApp.router(
      title: 'ApneDoctors',
      color: AdColors.vermilion,
      debugShowCheckedModeBanner: false,
      routerConfig: routerConfig ?? router,
      textStyle: AdType.lede(),
      // text fields use the platform's own paste and selection menus, which need these words
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultCupertinoLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        final go = (routerConfig ?? router) is GoRouter ? (routerConfig ?? router) as GoRouter : null;
        final page = ColoredBox(color: AdColors.paper, child: child);
        return SessionWatch(
          router: go,
          // the real person and their saves around every drawn screen; the atlas build keeps its sample world
          // the atlas build carries the frame meter (switched on from Every screen) to measure smoothness on a phone
          child: atlasOn ? FrameMeter(child: page) : LiveHost(router: go, child: page),
        );
      },
    );
  }
}

/// Your health, your rules (GS5). From About you the page changes around the still toran and a, and the card of what you
/// told us becomes the card of promises (0.8 s). Reopened at launch, it simply comes in.
Page<void> consentPage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: PorcelainTimes.glide,
  reverseTransitionDuration: PorcelainTimes.quick,
  child: PorcelainScope(mode: PorcelainMode.day, child: const _LiveRules()),
  transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
);

/// G10, live (ship mode): the Porcelain rules card with the short name About you saved; I agree records the yes on the
/// server (`agree_to_care`) before the name writes itself; Continue goes on where setup stands. A teen whose parent
/// hasn't said yes goes to the parent's yes first.
class _LiveRules extends ConsumerStatefulWidget {
  const _LiveRules();

  @override
  ConsumerState<_LiveRules> createState() => _LiveRulesState();
}

class _LiveRulesState extends ConsumerState<_LiveRules> {
  String? _next;

  @override
  Widget build(BuildContext context) {
    final store = ref.read(launchStoreProvider);
    final first = savedWho(store).first;
    return YourRules(
      name: first.isEmpty ? 'My' : first,
      onNotice: () => context.push(Routes.notice),
      onAgree: ({required improve, required research}) async {
        final r = await ref
            .read(consentSaverProvider)
            .agree(noticeVersion: Notice.version, improve: improve, research: research);
        switch (r) {
          case Agreed(:final nextStep):
            _next = nextStep;
            await store.setOnboardingStep(nextStep);
            return null;
          case NeedsParent():
            if (context.mounted) context.go('/s/G11');
            return ConsentCopy.parentFirst;
          case NeedsBasics():
            return ConsentCopy.basicsFirst;
          case ConsentFailed(:final message):
            return message;
        }
      },
      onContinue: () => context.go(stepLocation(stepFrom(_next ?? 'space'))),
    );
  }
}

/// Who About you saved, as this phone remembers it: which space welcomes them, and how (GS6).
({SpaceKind kind, bool teen, String first}) savedWho(LaunchStore store) {
  try {
    final j = jsonDecode(store.savedBasics ?? '{}');
    if (j is Map) {
      SpaceKind? opened;
      for (final k in SpaceKind.values) {
        if (k.server == j['space']) opened = k;
      }
      return (
        kind: opened ?? SpaceKind.forGender(j['gender'] is String ? j['gender'] as String : null),
        teen: j['teen'] == true,
        first: j['first'] is String ? j['first'] as String : '',
      );
    }
  } catch (_) {}
  return (kind: SpaceKind.your, teen: false, first: '');
}

/// Your space, after your rules: the page turns around the still toran (GS6).
Page<void> spacePage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 760),
    reverseTransitionDuration: const Duration(milliseconds: 500),
    child: SpaceScreen(
      kind: who.kind,
      teen: who.teen,
      firstName: who.first,
      onDone: (_) => context.go(Routes.card),
      onOpenHer: () => context.push(Routes.her),
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}

/// Your emergency card (GS7): the page turns around the still toran while the card rises and turns into place.
Page<void> cardPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 620),
    reverseTransitionDuration: const Duration(milliseconds: 420),
    child: Builder(
      builder: (context) => CardScreen(
        kind: who.kind,
        teen: who.teen,
        firstName: who.first,
        // in setup the card leads on to notifications; made or changed later (Today, You), it goes back (YOU-03)
        onDone: (next) {
          if (next == 'notifications' || !context.canPop()) {
            context.go(next == 'done' ? Routes.today : Routes.notify);
          } else {
            context.pop();
          }
        },
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}

/// Notifications (GS8), the last step of setup: the page turns around the still toran and the lock screen rises.
Page<void> notifyPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 620),
    reverseTransitionDuration: const Duration(milliseconds: 420),
    child: NotifyScreen(
      firstName: who.first,
      onDone: (_) => context.go(Routes.today, extra: const TodayArrival(doors: true)),
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}

/// How Today is reached: through the lotus of light at the end of setup, straight (a later launch), or just signed in
/// with a number that already had an account (GI-33).
class TodayArrival {
  const TodayArrival({this.doors = false, this.alreadyHad = false});
  final bool doors;
  final bool alreadyHad;
}

/// Today: through the temple doors from setup (the doors paint over the page), else a soft rise.
Page<void> todayPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  final arrival = state.extra is TodayArrival ? state.extra! as TodayArrival : const TodayArrival();
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: Duration(milliseconds: arrival.doors ? 1 : 520),
    reverseTransitionDuration: const Duration(milliseconds: 360),
    child: Builder(
      builder: (context) => ReminderKeeper(
        child: TodayScreen(
          kind: who.kind,
          firstName: who.first,
          doors: arrival.doors,
          teen: who.teen,
          alreadyHad: arrival.alreadyHad,
          onOpenYou: () => context.push(Routes.you),
          onOpenHer: () => context.push(Routes.her),
          onOpenSpace: () => context.push(Routes.spaceHome),
          onOpenMind: () => context.push(Routes.mind),
          onOpenCard: () => context.push(Routes.cardView),
          onMakeCard: () => context.push(Routes.card),
          onFindDoctor: () => context.push(Routes.find),
          onCare: () => context.push(Routes.visits),
          onFam: () => context.push(Routes.fam),
          okay: const FamOkayCard(),
          careNow: CareNowCard(
            onVisit: (v) => context.push<void>(Routes.visit, extra: v),
            onCheckin: (c) => context.push<void>(Routes.checkin, extra: c),
            onPlan: (v) => context.push<void>(Routes.plan, extra: v),
            onCare: () => context.push<void>(Routes.visits),
            onMedicines: () => context.push<void>(Routes.medicines),
          ),
          handled: HandledCard(onOpen: () => context.push<void>(Routes.handled)),
          onLink: (l) => context.push<void>(l.route, extra: l.extra),
        ),
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
  );
}

/// CO-02 · Handled for you: what the automations noticed and what the assistant did.
Page<void> handledPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => HandledScreen(
      onBack: () => _back(context, Routes.today),
      onSettings: () => context.push<void>(Routes.ai),
      onOpen: (m) => switch (m.kind) {
        AutoKind.visitTomorrow || AutoKind.checkinDue => context.push<void>(Routes.visits),
        AutoKind.newPlan ||
        AutoKind.stockLow ||
        AutoKind.doseMissed => context.push<void>(Routes.medicines, extra: m.personId),
        AutoKind.famJoined || AutoKind.okayMissing || AutoKind.famWeekly => context.push<void>(Routes.fam),
      },
    ),
  ),
);

/// RE-06 · You → Reminders on this phone.
Page<void> remindersPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, Builder(builder: (context) => RemindersScreen(onBack: () => _back(context, Routes.you))));

/// AI-01–AI-03, AU-01 · You → AI and automation.
Page<void> aiPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, Builder(builder: (context) => AiScreen(onBack: () => _back(context, Routes.you))));

/// Your card, to show: it slides up over Today and back down.
Page<void> cardViewPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 460),
    reverseTransitionDuration: const Duration(milliseconds: 340),
    child: CardViewScreen(kind: who.kind, firstName: who.first),
    transitionsBuilder: (context, animation, secondary, child) {
      if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
      final e = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(e),
        child: child,
      );
    },
  );
}

/// Her space, the lotus (HS1): it rises out of the paper with a soft bloom; back, it sinks into it again.
Page<void> herPage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 620),
  reverseTransitionDuration: const Duration(milliseconds: 420),
  child: Builder(builder: (context) => HerHomeScreen(onOpen: (p) => context.push('${Routes.her}/${p.path}'))),
  transitionsBuilder: (context, animation, secondary, child) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, .7, curve: Curves.easeOut),
    );
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: fade, child: child);
    final grow = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(grow), child: child),
    );
  },
);

/// ApneDoctors Mind (MN): the home at /mind, a part at /mind/:part.
Page<void> mindPage(BuildContext context, GoRouterState state) {
  final part = MindPart.of(state.pathParameters['part']);
  return _fadePage(
    state,
    Builder(
      builder: (context) => MindScreen(
        part: part,
        onBack: () => _back(context, part == MindPart.home ? Routes.today : Routes.mind),
        onOpen: (p) => context.push(p == MindPart.home ? Routes.mind : '${Routes.mind}/${p.path}'),
        onFind: () => context.push(Routes.places, extra: Department.mind),
      ),
    ),
  );
}

/// FM-01 · your fam.
Page<void> famPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => FamScreen(
      onBack: () => _back(context, Routes.today),
      onAdd: () => context.push<void>(Routes.famAdd),
      onJoin: () => context.push<void>(Routes.famJoin),
      onMember: (l) => context.push<void>(Routes.famMember, extra: l),
      onWhoLooked: () => context.push<void>(Routes.famLooked),
    ),
  ),
);

Page<void> famAddPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) =>
        AddFamScreen(onBack: () => _back(context, Routes.fam), onDone: () => _back(context, Routes.fam)),
  ),
);

/// Where an older fam route goes in the real app: its Porcelain screen (the older screens stay for their own tests).
/// The older her-space parts (`/her-space/<part>`) as the plan's screens: a reminder or link still lands in its place.
const _herPlanId = {
  'log': 'H3',
  'first-period': 'H4',
  'tell': 'H5',
  'tell-for-me': 'H5',
  'worth-a-look': 'H6',
  'where': 'H8',
  'trying': 'H9',
  'pregnant': 'H1',
  'after-birth': 'H10',
  'gentle': 'H11',
  'changes': 'H12',
  'private': 'H13',
};

String? _famLive(BuildContext context, String to) =>
    atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : to;

Page<void> famJoinPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, Builder(builder: (context) => JoinFamScreen(onBack: () => _back(context, Routes.fam))));

Page<void> famMemberPage(BuildContext context, GoRouterState state) {
  final link = state.extra is FamLink ? state.extra! as FamLink : null;
  if (link == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => FamMemberScreen(
        link: link,
        onBack: () => _back(context, Routes.fam),
        onStopped: () => _back(context, Routes.fam),
      ),
    ),
  );
}

Page<void> famLookedPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, Builder(builder: (context) => WhoLookedScreen(onBack: () => _back(context, Routes.fam))));

/// Whose records: yours (null), or a person you manage.
typedef RecordsFor = ({String? id, String? name});

RecordsFor _recordsFor(GoRouterState state) =>
    state.extra is RecordsFor ? state.extra! as RecordsFor : (id: null, name: null);

/// RC-01 · your records, one thread.
Page<void> recordsPage(BuildContext context, GoRouterState state) {
  final who = _recordsFor(state);
  return _fadePage(
    state,
    Builder(
      builder: (context) => RecordsScreen(
        personId: who.id,
        personName: who.name,
        onBack: () => _back(context, Routes.visits),
        onPaper: (p) => context.push<void>(Routes.paper, extra: p),
        onVisit: (v) => context.push(v.plan == 'signed' ? Routes.plan : Routes.visit, extra: v),
        onAdd: () => context.push<void>(Routes.recordsAdd, extra: who),
        onVaccines: () => context.push<void>(Routes.vaccines, extra: who),
        onReadings: () => context.push(Routes.readings, extra: who),
        onHealthId: () => context.push(Routes.healthId),
      ),
    ),
  );
}

Page<void> recordsAddPage(BuildContext context, GoRouterState state) {
  final who = _recordsFor(state);
  return _fadePage(
    state,
    Builder(
      builder: (context) => AddPaperScreen(
        personId: who.id,
        onBack: () => _back(context, Routes.records),
        onSaved: () => _back(context, Routes.records),
      ),
    ),
  );
}

Page<void> paperPage(BuildContext context, GoRouterState state) {
  final paper = state.extra is PaperRecord ? state.extra! as PaperRecord : null;
  if (paper == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => PaperScreen(
        paper: paper,
        onBack: () => _back(context, Routes.records),
        onAsk: () => context.push(Routes.find),
        onDeleted: () => _back(context, Routes.records),
      ),
    ),
  );
}

Page<void> vaccinesPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => VaccinesScreen(
      personId: _recordsFor(state).id,
      onBack: () => _back(context, Routes.records),
      onBook: () => context.push(Routes.find),
    ),
  ),
);

Page<void> readingsPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => ReadingsScreen(personId: _recordsFor(state).id, onBack: () => _back(context, Routes.records)),
  ),
);

Page<void> healthIdPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) =>
        HealthIdScreen(onBack: () => _back(context, Routes.records), onCard: () => context.push(Routes.card)),
  ),
);

/// Your space (HM-01), for Something else or I'd rather not say; his space is gone (founder, 2026-12-27).
Page<void> spaceHomePage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => SpaceHomeScreen(
      onBack: () => _back(context, Routes.today),
      onQuit: () => context.push(Routes.quit),
      onMind: (p) => context.push(p == MindPart.home ? Routes.mind : '${Routes.mind}/${p.path}'),
      onFind: (d) => d == null ? context.push(Routes.find) : context.push(Routes.places, extra: d),
    ),
  ),
);

/// Quitting tobacco (HM-04, HM-05).
Page<void> quitPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => QuitScreen(
      onBack: () => _back(context, Routes.spaceHome),
      onBreathe: () => context.push('${Routes.mind}/${MindPart.breathe.path}'),
    ),
  ),
);

/// Her space, in depth (HD): one part, over her home.
Page<void> herPartPage(BuildContext context, GoRouterState state) {
  final part = HerPart.of(state.pathParameters['part']) ?? HerPart.where;
  return _fadePage(
    state,
    Builder(
      builder: (context) => HerDeepScreen(
        part: part,
        onBack: () => _back(context, Routes.her),
        onOpen: (p) => context.push('${Routes.her}/${p.path}'),
        onSwitch: (p) => context.replace('${Routes.her}/${p.path}'),
        onFindWomen: () => context.push(Routes.places, extra: Department.women),
      ),
    ),
  );
}

/// The Terms of use, as the notice: from Welcome's and the number screen's Terms.
Page<void> termsPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, const PorcelainScope(mode: PorcelainMode.day, child: TermsScreen()));

/// The full privacy notice: slides in from the right over your rules, and back.
Page<void> noticePage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 420),
  reverseTransitionDuration: const Duration(milliseconds: 340),
  child: const NoticeScreen(),
  transitionsBuilder: (context, animation, secondary, child) {
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
    final e = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(e),
      child: child,
    );
  },
);

/// A parent's yes (GS4), the teen's side. From About you the page changes around the still toran and a; reopened, it
/// first asks the server where the request stands.
Page<void> parentPage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 760),
  reverseTransitionDuration: const Duration(milliseconds: 500),
  child: Builder(
    builder: (context) => ParentScreen(
      arrival: state.extra is ParentArrival ? state.extra! as ParentArrival : const ParentArrival(resume: true),
      onDone: () => context.go(Routes.consent),
    ),
  ),
  transitionsBuilder: (context, animation, secondary, child) => child,
);

/// What the code screen hands to a parent's answer: the requests waiting, and its clock.
class ParentAnswerArrival {
  const ParentAnswerArrival({required this.requests, this.clockFrom = 0});
  final List<ParentRequest> requests;
  final double clockFrom;
}

/// A parent's answer (GS4, the parent's side), straight after their code; then their own About you.
Page<void> parentAnswerPage(BuildContext context, GoRouterState state) {
  final a = state.extra is ParentAnswerArrival ? state.extra! as ParentAnswerArrival : null;
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 760),
    reverseTransitionDuration: const Duration(milliseconds: 500),
    child: Builder(
      builder: (context) => a == null || a.requests.isEmpty
          ? const SizedBox.shrink()
          : ParentAnswerScreen(
              requests: a.requests,
              clockFrom: a.clockFrom,
              // then the account decides where they go (their own setup, or Today)
              onFinished: () => context.go(Routes.opening),
            ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}

/// A calm page that simply fades in.
Page<void> _fadePage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 420),
  reverseTransitionDuration: const Duration(milliseconds: 300),
  child: child,
  transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
);

/// Opening your account: asks the account, then goes where it says (GI-114, GI-115).
Page<void> openingPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => OpeningAccountScreen(
      onLoaded: (view) async {
        await takeAccount(ProviderScope.containerOf(context, listen: false), view);
        if (!context.mounted) return;
        await goLanding(
          context,
          landingFor(view.profile, door: Door.signIn, now: clock.now(), careAgreed: view.careAgreed),
        );
      },
      onSignOut: () => signOutHere(context),
    ),
  ),
);

/// Account on hold (GI-14).
Page<void> onHoldPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => OnHoldScreen(
      reason: state.extra is OnHoldArrival ? (state.extra! as OnHoldArrival).reason : null,
      onSignOut: () => signOutHere(context),
    ),
  ),
);

/// G6, Sign in with a number that has no account yet: your pass already started. Set one up goes on to your name (the
/// number and the code are done, G6-03); Use another number signs out of the empty account and goes back (G6-02). Opened
/// without its number (a link), the account decides.
Page<void> noAccountPage(BuildContext context, GoRouterState state) {
  final arrival = state.extra;
  if (arrival is! NoAccountArrival) return openingPage(context, state);
  return _fadePage(
    state,
    PorcelainScope(
      mode: PorcelainMode.day,
      child: Builder(
        builder: (context) => NoAccountYet(
          phone: arrival.phone,
          onSetUp: () => goLanding(context, const LandStep(OnboardingStep.basics), clockAt: arrival.clockAt),
          onAnother: () => useAnotherNumber(context),
        ),
      ),
    ),
  );
}

/// Set to be deleted (GI-13). Kept: the account decides where to go next.
Page<void> deletionPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => state.extra is DateTime
        ? DeletionScreen(
            on: state.extra! as DateTime,
            onKept: () => context.go(Routes.opening),
            onContinue: () => signOutHere(context),
          )
        : OpeningAccountScreen(
            onLoaded: (view) => goLanding(
              context,
              landingFor(view.profile, door: Door.signIn, now: clock.now(), careAgreed: view.careAgreed),
            ),
            onSignOut: () => signOutHere(context),
          ),
  ),
);

/// You (docs/product/specs/you.md): it slides up over Today and back down.
Page<void> youPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 460),
    reverseTransitionDuration: const Duration(milliseconds: 340),
    child: Builder(
      builder: (context) => YouScreen(
        kind: who.kind,
        firstName: who.first,
        teen: who.teen,
        onBack: () => context.canPop() ? context.pop() : context.go(Routes.today),
        onShowCard: () => context.push(Routes.cardView),
        onEditCard: () => context.push(Routes.card),
        onOpenHer: () => context.push(Routes.her),
        onReadNotice: () => context.push(Routes.notice),
        onReview: () => context.push(Routes.review),
        onAi: () => context.push(Routes.ai),
        onReminders: () => context.push(Routes.reminders),
        onSignOut: (forget) => signOutHere(context, forget: forget),
        // asked to be deleted: signed out, and this phone forgets the account (YOU-24)
        onDeleted: () => signOutHere(context, forget: true),
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) {
      if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
      final e = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(e),
        child: child,
      );
    },
  );
}

/// PR0 · P1 Partner welcome, from Welcome's "For doctors": Welcome walks you through its doorway while the page
/// settles into ink around the a with its stethoscope.
Page<void> partnersPage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 760),
  reverseTransitionDuration: const Duration(milliseconds: 520),
  child: Builder(
    builder: (context) => PartnerWelcomeScreen(
      onJoin: () => context.push(Routes.partnersJoin),
      onBack: () => context.canPop() ? context.pop() : context.go('/', extra: const WelcomeArrival()),
    ),
  ),
  transitionsBuilder: (context, animation, secondary, child) {
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(.25, .85, curve: Curves.easeOut),
    );
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
    final grow = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(scale: Tween(begin: 1.04, end: 1.0).animate(grow), child: child),
    );
  },
);

/// A partner page that slides in from the right and back.
Page<void> _sidePage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 420),
  reverseTransitionDuration: const Duration(milliseconds: 340),
  child: child,
  transitionsBuilder: (context, animation, secondary, child) {
    if (MediaQuery.disableAnimationsOf(context)) return FadeTransition(opacity: animation, child: child);
    final e = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: e,
      child: SlideTransition(
        position: Tween(begin: const Offset(.18, 0), end: Offset.zero).animate(e),
        child: child,
      ),
    );
  },
);

/// PR1 · P2 "join as a partner.": the choice is kept on this phone (PR-02); signed in, straight to the application;
/// else their number (PR2).
Page<void> partnersJoinPage(BuildContext context, GoRouterState state) {
  final c = ProviderScope.containerOf(context, listen: false);
  return _sidePage(
    state,
    Builder(
      builder: (context) => PartnerJoinScreen(
        initial: ProKind.from(c.read(launchStoreProvider).proKind),
        onChosen: (kind) async {
          await c.read(launchStoreProvider).setProKind(kind.server);
          if (!context.mounted) return;
          c.read(signedInProvider) ? context.go(Routes.application) : context.push(Routes.partnersSignIn);
        },
        onBack: () async {
          if (context.canPop()) {
            context.pop();
            return;
          }
          // reopened here: back means the patient path after all
          await c.read(launchStoreProvider).setProKind(null);
          if (context.mounted) context.go(c.read(signedInProvider) ? Routes.opening : '/');
        },
      ),
    ),
  );
}

/// PR3–PR5: the application of the kind chosen on this phone, from the server.
Page<void> applicationPage(BuildContext context, GoRouterState state) {
  final c = ProviderScope.containerOf(context, listen: false);
  final kind = ProKind.from(c.read(launchStoreProvider).proKind);
  return _fadePage(
    state,
    Builder(
      builder: (context) => kind == null
          ? PartnerJoinScreen(
              onChosen: (k) async {
                await c.read(launchStoreProvider).setProKind(k.server);
                if (context.mounted) context.go(Routes.application);
              },
              onBack: () => context.go(Routes.opening),
            )
          : ApplicationScreen(
              kind: kind,
              onChangeKind: () => context.go(Routes.partnersJoin),
              onPractice: () => context.push<void>(Routes.practice),
              onToday: () => context.push<void>(Routes.myDay),
              onPad: () => context.push<void>(Routes.padHome),
              // PR-17: the patient path, where it stands (setup, or Today); the application stays on the server
              onPatient: () async {
                await c.read(launchStoreProvider).setProKind(null);
                if (context.mounted) context.go(Routes.opening);
              },
            ),
    ),
  );
}

/// PR6 · partners waiting (You → For the team). Each application opens over it; deciding comes back with a line.
Page<void> reviewPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => ReviewQueueScreen(
      onBack: () => context.canPop() ? context.pop() : context.go(Routes.you),
      onOpen: (QueueItem item) => context.push<String>(Routes.reviewApplication, extra: item.id),
    ),
  ),
);

/// PR7 · one application, opened for checking.
Page<void> reviewApplicationPage(BuildContext context, GoRouterState state) {
  final id = state.extra is String ? state.extra as String : '';
  return _fadePage(
    state,
    Builder(
      builder: (context) => ReviewApplicationScreen(
        id: id,
        onBack: () => context.canPop() ? context.pop() : context.go(Routes.review),
        onDecided: (line) => context.canPop() ? context.pop(line) : context.go(Routes.review),
        onViewPhoto: (title, link) => context.push(Routes.reviewPhoto, extra: (title, link)),
      ),
    ),
  );
}

/// A photo document, shown inside the app (nothing kept on the phone).
Page<void> reviewPhotoPage(BuildContext context, GoRouterState state) {
  final (title, link) = state.extra is (String, Uri) ? state.extra as (String, Uri) : ('', Uri());
  return _fadePage(
    state,
    Builder(
      builder: (context) => DocPhotoScreen(
        title: title,
        link: link,
        onBack: () => context.canPop() ? context.pop() : context.go(Routes.review),
      ),
    ),
  );
}

/// PR9 · a verified doctor's practice, then hours; done, back to their home (which shows what changed).
Page<void> practicePage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => PracticeScreen(
      onBack: () => context.canPop() ? context.pop() : context.go(Routes.application),
      onDone: () => context.canPop() ? context.pop() : context.go(Routes.application),
    ),
  ),
);

/// Every page of the care journey, for the app's router and the tests' own.
final careRoutes = [
  GoRoute(path: Routes.handled, pageBuilder: handledPage),
  GoRoute(path: Routes.ai, pageBuilder: aiPage),
  GoRoute(path: Routes.reminders, pageBuilder: remindersPage),
  // finding care is the Porcelain F3 on the account (the plan's booking, on the live service); the older one stays for
  // the atlas build and the older screens' own tests
  GoRoute(
    path: Routes.find,
    redirect: (context, state) =>
        atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : '/s/F3',
    pageBuilder: findPage,
  ),
  GoRoute(path: Routes.places, pageBuilder: placesPage),
  GoRoute(path: Routes.place, pageBuilder: placePage),
  GoRoute(path: Routes.doctor, pageBuilder: doctorPage),
  GoRoute(path: Routes.who, pageBuilder: whoPage),
  GoRoute(path: Routes.confirm, pageBuilder: confirmPage),
  GoRoute(path: Routes.token, pageBuilder: tokenPage),
  GoRoute(
    path: Routes.visits,
    // the real app's Care is Porcelain on the live services (a reminder tapped, the old Care rows)
    redirect: (context, state) =>
        atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : '/s/CARE',
    pageBuilder: carePage,
  ),
  GoRoute(path: Routes.visit, pageBuilder: visitPage),
  GoRoute(path: Routes.myDay, redirect: (context, state) => _proLive(context) ? '/s/P5' : null, pageBuilder: myDayPage),
  GoRoute(path: Routes.brief, pageBuilder: briefPage),
  GoRoute(path: Routes.pad, pageBuilder: padPage),
  GoRoute(path: Routes.padHome, pageBuilder: padHomePage),
  GoRoute(path: Routes.templates, pageBuilder: templatesPage),
  GoRoute(path: Routes.prescriptions, pageBuilder: prescriptionsPage),
  GoRoute(path: Routes.plan, pageBuilder: planPage),
  GoRoute(path: Routes.chemist, pageBuilder: chemistPage),
  GoRoute(path: Routes.checkin, pageBuilder: checkinPage),
  GoRoute(
    path: Routes.medicines,
    // the real app's medicines are Porcelain on the live service (a reminder tapped, an inbox note)
    redirect: (context, state) =>
        atlasOn || !ProviderScope.containerOf(context, listen: false).read(porcelainHomeProvider) ? null : '/s/MD1',
    pageBuilder: medicinesPage,
  ),
  GoRoute(path: Routes.medicine, pageBuilder: medicinePage),
  GoRoute(path: Routes.medDay, pageBuilder: medDayPage),
  GoRoute(path: Routes.medAdd, pageBuilder: medAddPage),
  GoRoute(path: Routes.medReport, pageBuilder: medReportPage),
  GoRoute(path: Routes.medLarge, pageBuilder: medLargePage),
  GoRoute(path: Routes.medDone, pageBuilder: medDonePage),
];

/// What the doctor's page needs: whose page, the day to open on, and the visit being moved (if any).
class DoctorArgs {
  const DoctorArgs(this.id, {this.firstDay, this.moving});
  final String id;
  final DateTime? firstDay;
  final Visit? moving;
}

/// A token on its way to being booked: the doctor, the token, and who it's for once chosen.
class Draft {
  const Draft(this.doctor, this.token, {this.who});
  final DoctorProfile doctor;
  final TokenTime token;
  final Who? who;
}

void _back(BuildContext context, String fallback) => context.canPop() ? context.pop() : context.go(fallback);

/// FC-01 · which kind of doctor.
Page<void> findPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => WhereToStartScreen(
      onBack: () => _back(context, Routes.today),
      onPick: (Department? d) => context.push(Routes.places, extra: d),
    ),
  ),
);

/// FC-02 · places near you.
Page<void> placesPage(BuildContext context, GoRouterState state) {
  final kind = state.extra is Department ? state.extra! as Department : null;
  return _fadePage(
    state,
    Builder(
      builder: (context) => PlacesScreen(
        department: kind,
        onBack: () => _back(context, Routes.find),
        onOpen: (Place p) => context.push(Routes.place, extra: (p.info.id, kind)),
      ),
    ),
  );
}

/// BK-01 · the place.
Page<void> placePage(BuildContext context, GoRouterState state) {
  final (id, kind) = state.extra is (String, Department?) ? state.extra! as (String, Department?) : ('', null);
  return _fadePage(
    state,
    Builder(
      builder: (context) => PlaceScreen(
        id: id,
        department: kind,
        onBack: () => _back(context, Routes.places),
        onDoctor: (d) => context.push(Routes.doctor, extra: DoctorArgs(d.id, firstDay: d.nextFree?.at)),
      ),
    ),
  );
}

/// BK-02 · the doctor; with a token to move, it moves it and goes back with the moved visit (CR-02).
Page<void> doctorPage(BuildContext context, GoRouterState state) {
  final args = state.extra is DoctorArgs ? state.extra! as DoctorArgs : const DoctorArgs('');
  return _fadePage(
    state,
    Builder(
      builder: (context) => DoctorScreen(
        id: args.id,
        firstDay: args.firstDay,
        moving: args.moving,
        onBack: () => _back(context, Routes.find),
        onPick: (DoctorProfile d, TokenTime t) => context.push(Routes.who, extra: Draft(d, t)),
        onMoved: (Visit v) => context.canPop() ? context.pop(v) : context.go(Routes.visits),
      ),
    ),
  );
}

/// BK-04 · who it's for.
Page<void> whoPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  final draft = state.extra is Draft ? state.extra! as Draft : null;
  if (draft == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => WhoScreen(
        doctor: draft.doctor,
        token: draft.token,
        firstName: who.first,
        teen: who.teen,
        onBack: () => _back(context, Routes.find),
        onChoose: (w) => context.push(Routes.confirm, extra: Draft(draft.doctor, draft.token, who: w)),
      ),
    ),
  );
}

/// BK-05 · confirm.
Page<void> confirmPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  final draft = state.extra is Draft ? state.extra! as Draft : null;
  if (draft == null || draft.who == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => ConfirmScreen(
        doctor: draft.doctor,
        token: draft.token,
        who: draft.who!,
        teen: who.teen,
        onBack: () => _back(context, Routes.find),
        // booked: the ticket, with nothing to go back to (the token is taken)
        onBooked: (Visit v) => context.go(Routes.token, extra: v),
        // the token went to someone else: back to the doctor's tokens (they're read again there)
        onPickAnother: () {
          context.pop();
          context.pop();
        },
      ),
    ),
  );
}

/// BK-06 · your token.
Page<void> tokenPage(BuildContext context, GoRouterState state) {
  final visit = state.extra is Visit ? state.extra! as Visit : null;
  if (visit == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => TokenScreen(
        visit: visit,
        onFollow: () => context.go(Routes.visit, extra: visit),
        onDone: () => context.go(Routes.today),
      ),
    ),
  );
}

/// CR-01 · your care.
Page<void> carePage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => CareScreen(
      onBack: () => _back(context, Routes.today),
      onOpen: (Visit v) => context.push(Routes.visit, extra: v),
      onFind: () => context.push(Routes.find),
      onDoctor: (VisitDoctor d) => context.push(Routes.doctor, extra: DoctorArgs(d.id)),
      onMedicines: () => context.push(Routes.medicines),
      onRecords: () => context.push(Routes.records),
    ),
  ),
);

/// VD · one token, as it stands: live today, your turn, seen; move it (the doctor's tokens) or cancel.
Page<void> visitPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  final visit = state.extra is Visit ? state.extra! as Visit : null;
  if (visit == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => VisitScreen(
        visit: visit,
        firstName: who.first,
        onBack: () => _back(context, Routes.visits),
        onMove: (Visit v) => context.push<Visit>(
          Routes.doctor,
          extra: DoctorArgs(v.doctor.id, firstDay: v.startsAt, moving: v),
        ),
        onBookAgain: (Visit v) => context.push(Routes.doctor, extra: DoctorArgs(v.doctor.id)),
        onPlan: (Visit v) => context.push(Routes.plan, extra: v),
      ),
    ),
  );
}

/// P5 · the doctor's Today, with each token's brief and pad.
Page<void> myDayPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => DayScreen(
      onBack: () => _back(context, Routes.application),
      onBrief: (id) => context.push<void>(Routes.brief, extra: id),
      onPad: (id) => context.push<void>(Routes.pad, extra: id),
    ),
  ),
);

/// P15 · the brief; Write opens the pad in its place.
Page<void> briefPage(BuildContext context, GoRouterState state) {
  final id = state.extra is String ? state.extra! as String : '';
  return _fadePage(
    state,
    Builder(
      builder: (context) => BriefScreen(
        visitId: id,
        onBack: () => _back(context, Routes.myDay),
        onWrite: () => context.pushReplacement(Routes.pad, extra: id),
      ),
    ),
  );
}

/// P16–P23 · the pad for one visit; sent and seen, back to Today.
Page<void> padPage(BuildContext context, GoRouterState state) {
  final id = state.extra is String ? state.extra! as String : '';
  return _fadePage(
    state,
    Builder(
      builder: (context) => PadScreen(
        visitId: id,
        onBack: () => _back(context, Routes.myDay),
        onDone: (_) => _back(context, Routes.myDay),
      ),
    ),
  );
}

/// P12 · the pad from the doctor's home.
Page<void> padHomePage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => PadHome(
      onBack: () => _back(context, Routes.application),
      onBrief: (id) => context.push<void>(Routes.brief, extra: id),
      onPad: (id) => context.push<void>(Routes.pad, extra: id),
      onTemplates: () => context.push<void>(Routes.templates),
      onHistory: () => context.push<void>(Routes.prescriptions),
    ),
  ),
);

/// P24 · your templates.
Page<void> templatesPage(BuildContext context, GoRouterState state) =>
    _fadePage(state, Builder(builder: (context) => TemplatesScreen(onBack: () => _back(context, Routes.padHome))));

/// P25 · every prescription you signed.
Page<void> prescriptionsPage(BuildContext context, GoRouterState state) => _fadePage(
  state,
  Builder(
    builder: (context) => HistoryScreen(
      onBack: () => _back(context, Routes.padHome),
      onOpen: (id) => context.push<void>(Routes.pad, extra: id),
    ),
  ),
);

/// V13–V20 · your plan, for a visit.
Page<void> planPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  final visit = state.extra is Visit ? state.extra! as Visit : null;
  if (visit == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => PlanScreen(
        visit: visit,
        firstName: who.first,
        onBack: () => _back(context, Routes.visits),
        onChemist: (rx) => context.push<void>(Routes.chemist, extra: rx),
        onFollowUp: (DateTime day) => context.push(Routes.doctor, extra: DoctorArgs(visit.doctor.id, firstDay: day)),
        onMedicines: () => context.push(Routes.medicines, extra: visit.forSelf ? null : visit.personId),
      ),
    ),
  );
}

/// Show at the chemist: the signed prescription, big.
Page<void> chemistPage(BuildContext context, GoRouterState state) {
  final rx = state.extra is Prescription ? state.extra! as Prescription : null;
  if (rx == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => ChemistScreen(rx: rx, onBack: () => _back(context, Routes.visits)),
    ),
  );
}

/// V21 · the next morning's check-in.
Page<void> checkinPage(BuildContext context, GoRouterState state) {
  final who = savedWho(ProviderScope.containerOf(context, listen: false).read(launchStoreProvider));
  final c = state.extra is Checkin ? state.extra! as Checkin : null;
  if (c == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) => CheckinScreen(
        checkin: c,
        firstName: who.first,
        onBack: () => _back(context, Routes.today),
        onBookEarlier: (String doctorId) => context.push(Routes.doctor, extra: DoctorArgs(doctorId)),
      ),
    ),
  );
}

/// MD1 · your medicines today (for me, or a person I manage).
Page<void> medicinesPage(BuildContext context, GoRouterState state) {
  final person = state.extra is String ? state.extra! as String : null;
  return _fadePage(
    state,
    Builder(
      builder: (context) => MedsScreen(
        personId: person,
        links: MedsLinks(
          onBack: () => _back(context, Routes.visits),
          onMedicine: (key, p) => context.push<void>(Routes.medicine, extra: (key, p)),
          onDay: (p, d) => context.push<void>(Routes.medDay, extra: (p, d)),
          onAdd: (p) => context.push<void>(Routes.medAdd, extra: p),
          onReport: (p) => context.push<void>(Routes.medReport, extra: p),
          onLarge: (p) => context.push<void>(Routes.medLarge, extra: p),
          onDone: (m, t) => context.push<void>(Routes.medDone, extra: (m, t)),
        ),
      ),
    ),
  );
}

/// MD5 · one medicine.
Page<void> medicinePage(BuildContext context, GoRouterState state) {
  final (key, person) = state.extra is (String, String?) ? state.extra! as (String, String?) : ('', null);
  return _fadePage(
    state,
    Builder(
      builder: (context) => MedicineScreen(
        medKey: key,
        personId: person,
        onBack: () => _back(context, Routes.medicines),
        onBookDoctor: (doctorId) => context.push(Routes.doctor, extra: DoctorArgs(doctorId)),
      ),
    ),
  );
}

/// MD17 · your day.
Page<void> medDayPage(BuildContext context, GoRouterState state) {
  final (person, day) = state.extra is (String?, MedDay?) ? state.extra! as (String?, MedDay?) : (null, null);
  return _fadePage(
    state,
    Builder(
      builder: (context) => MedDayScreen(
        personId: person,
        day: day,
        onBack: () => _back(context, Routes.medicines),
        onSaved: () => _back(context, Routes.medicines),
      ),
    ),
  );
}

/// MD9 · a medicine you take, in your doctor's words.
Page<void> medAddPage(BuildContext context, GoRouterState state) {
  final person = state.extra is String ? state.extra! as String : null;
  return _fadePage(
    state,
    Builder(
      builder: (context) => AddMedScreen(
        personId: person,
        onBack: () => _back(context, Routes.medicines),
        onAdded: () => _back(context, Routes.medicines),
      ),
    ),
  );
}

/// MD15 · two weeks, for your doctors.
Page<void> medReportPage(BuildContext context, GoRouterState state) {
  final person = state.extra is String ? state.extra! as String : null;
  return _fadePage(
    state,
    Builder(
      builder: (context) => MedReportScreen(personId: person, onBack: () => _back(context, Routes.medicines)),
    ),
  );
}

/// MD13 · large type.
Page<void> medLargePage(BuildContext context, GoRouterState state) {
  final person = state.extra is String ? state.extra! as String : null;
  return _fadePage(
    state,
    Builder(
      builder: (context) => LargeMedsScreen(personId: person, onBack: () => _back(context, Routes.medicines)),
    ),
  );
}

/// MD16 · course done.
Page<void> medDonePage(BuildContext context, GoRouterState state) {
  final args = state.extra is (Medicine, (int, int, int)) ? state.extra! as (Medicine, (int, int, int)) : null;
  if (args == null) return _fadePage(state, const SizedBox.shrink());
  return _fadePage(
    state,
    Builder(
      builder: (context) =>
          CourseDoneScreen(medicine: args.$1, tally: args.$2, onDone: () => _back(context, Routes.medicines)),
    ),
  );
}
