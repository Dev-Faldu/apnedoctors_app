import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/backend/backend.dart';
import '../core/backend/online.dart';
import '../features/account/account.dart';
import '../features/get_started/door.dart';
import '../features/launch/launch_state.dart';
import '../features/launch/launch_store.dart';
import '../features/launch/requirements.dart';
import '../features/mind/mind.dart' show journalStoreProvider;
import '../features/parent/parent.dart';
import '../shared/indian_phone.dart';
import 'app.dart';

/// How the app reaches Welcome after signing out: never the full opening again, Welcome back if this phone remembers
/// the account, and the calm banner when the system signed them out (GI-10).
class WelcomeArrival {
  const WelcomeArrival({this.signedOutForSafety = false});
  final bool signedOutForSafety;
}

/// Where a setup step lives.
String stepLocation(OnboardingStep s) => switch (s) {
  OnboardingStep.basics => Routes.aboutYou,
  OnboardingStep.dataConsent => Routes.consent,
  // after your rules, the plan's own screens (deep 01): a parent's okay, then your health, medicines and who to call,
  // then your day and the rest of setup; the launch check resumes on the screen this phone reached (`liveResume`)
  OnboardingStep.parent => '/s/G11',
  OnboardingStep.space || OnboardingStep.health => '/s/G8',
  OnboardingStep.notifications => '/s/MD17',
  OnboardingStep.done => Routes.today,
};

/// The server's name for a step, read back ('data_consent' → dataConsent); unknown reads as your space, setup's next.
OnboardingStep stepFrom(String wire) => switch (wire) {
  'basics' => OnboardingStep.basics,
  'parent' => OnboardingStep.parent,
  'data_consent' => OnboardingStep.dataConsent,
  'health' => OnboardingStep.health,
  'notifications' => OnboardingStep.notifications,
  'done' => OnboardingStep.done,
  _ => OnboardingStep.space,
};

/// The places someone is still setting up in; the launch check moves them on if the account says setup moved on.
const setupLocations = {
  Routes.aboutYou,
  Routes.parent,
  Routes.consent,
  Routes.space,
  Routes.card,
  Routes.notify,
  Routes.opening,
};

/// The plan's live setup screens and the setup step each belongs to: the launch check moves someone on when the
/// account is further along (setup finished on another phone, a parent's okay came while the app was shut, GI-07),
/// and never moves them back.
const liveSetupSteps = {
  '/s/G11': OnboardingStep.parent,
  '/s/G8': OnboardingStep.space,
  '/s/G9': OnboardingStep.space,
  '/s/G9-read': OnboardingStep.space,
  '/s/G9-call': OnboardingStep.space,
  '/s/MD17': OnboardingStep.notifications,
  '/s/G13': OnboardingStep.notifications,
  '/s/HT': OnboardingStep.notifications,
  '/s/G15': OnboardingStep.notifications,
  '/s/AP': OnboardingStep.notifications,
  '/s/G16': OnboardingStep.notifications,
};

/// How far along a step is; your space and your health are one stretch of screens (G8, G9, who to call).
int _stage(OnboardingStep s) => s == OnboardingStep.health ? OnboardingStep.space.index : s.index;

/// Whether the account at [step] is further along than the live setup screen at [here].
bool accountAhead(String here, OnboardingStep step) {
  final at = liveSetupSteps[here];
  return at != null && _stage(step) > _stage(at);
}

/// Goes where the account says ([landingFor]). [clockAt] carries the code screen's clock into About you, so the toran
/// and the a stay still across the move.
Future<void> goLanding(BuildContext context, Landing landing, {double clockAt = 0}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  switch (landing) {
    case LandTooYoung(:final until):
      // GI-16: the account's own block; this phone waits as long, and nobody stays signed in
      final store = c.read(launchStoreProvider);
      await store.setUnder13Until(until);
      await c.read(accountServiceProvider).signOut();
      await clearPhone(store, c.read(journalStoreProvider));
      if (context.mounted) context.go('/', extra: const WelcomeArrival());
    case LandOnHold(:final reason):
      context.go(Routes.onHold, extra: OnHoldArrival(reason));
    case LandDeletion(:final on):
      context.go(Routes.deletion, extra: on);
    case LandStep(:final step):
      context.go(
        stepLocation(step),
        extra: switch (step) {
          OnboardingStep.basics => clockAt,
          _ => null,
        },
      );
    case LandToday(:final alreadyHad):
      c.read(alreadyHadProvider.notifier).set(alreadyHad);
      context.go(Routes.today, extra: TodayArrival(alreadyHad: alreadyHad));
  }
}

/// A reason the hold screen shows (the route's extra).
class OnHoldArrival {
  const OnHoldArrival(this.reason);
  final String? reason;
}

/// Brings this phone in step with the account and remembers it for Welcome back.
Future<void> takeAccount(ProviderContainer c, AccountView view) async {
  await applyAccount(c.read(launchStoreProvider), view);
  c.read(accountReachProvider.notifier).set(true);
  final national = view.national;
  if (national != null) {
    await c
        .read(rememberedProvider.notifier)
        .remember(Remembered(first: view.profile.firstName?.trim() ?? '', national: national));
  }
}

/// Right after the code (either door): a parent with a request waiting answers first (GS4); then the account decides
/// (GI-05, GI-33). If it can't be reached, Opening your account takes over with Try again (GI-114); never a guess.
Future<void> landAfterSignIn(BuildContext context, {required Door door, double clockAt = 0}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  List<ParentRequest>? asked;
  try {
    asked = await c.read(parentServiceProvider).pending().timeout(const Duration(seconds: 5), onTimeout: () => null);
  } catch (_) {
    asked = null; // never in the way of signing in
  }
  final load = await c.read(accountServiceProvider).load();
  if (!context.mounted) return;
  if (load is! AccountLoaded) {
    context.go(Routes.opening);
    return;
  }
  await takeAccount(c, load.view);
  if (!context.mounted) return;
  final landing = landingFor(load.view.profile, door: door, now: clock.now(), careAgreed: load.view.careAgreed);
  if (landing is LandTooYoung || landing is LandOnHold || landing is LandDeletion) {
    await goLanding(context, landing, clockAt: clockAt);
    return;
  }
  if (asked != null && asked.isNotEmpty) {
    context.go(
      Routes.parentAnswer,
      extra: ParentAnswerArrival(requests: asked, clockFrom: clockAt),
    );
    return;
  }
  // a partner: came by For doctors, chose a kind on this phone, or (a new phone) has an application and no patient
  // setup yet: the application, not the patient setup (PR-03, PR-18)
  final store = c.read(launchStoreProvider);
  final app = load.view.profile.proApplication;
  if (door == Door.partner ||
      store.proKind != null ||
      (app != null && load.view.profile.onboardingStep == OnboardingStep.basics)) {
    if (store.proKind == null && app != null) await store.setProKind(app.kind);
    if (!context.mounted) return;
    context.go(store.proKind == null ? Routes.partnersJoin : Routes.application);
    return;
  }
  // Sign in with a number that has no account yet: now that the code proved it's theirs, and only now, say so and
  // offer setup (G6, G6-01, G6-03)
  final national = load.view.national;
  if (door == Door.signIn && noSetupYet(load.view.profile) && national != null) {
    context.go(
      Routes.noAccount,
      extra: NoAccountArrival(phone: PhoneOk(national), clockAt: clockAt),
    );
    return;
  }
  await goLanding(context, landing, clockAt: clockAt);
}

/// G6's answer: the number the code just proved, and the code screen's clock for About you.
class NoAccountArrival {
  const NoAccountArrival({required this.phone, this.clockAt = 0});
  final PhoneOk phone;
  final double clockAt;
}

/// G6 "Use another number": the empty account stays on the server only until the sweep (G6-02); this phone signs out
/// of it, forgets the number and goes back to Sign in.
Future<void> useAnotherNumber(BuildContext context) async {
  final c = ProviderScope.containerOf(context, listen: false);
  await c.read(accountServiceProvider).signOut();
  await clearPhone(c.read(launchStoreProvider), c.read(journalStoreProvider));
  c.read(accountReachProvider.notifier).set(null);
  await c.read(rememberedProvider.notifier).forget();
  if (context.mounted) context.go(Routes.signIn);
}

/// Signs out on this phone (GI-50, GI-51): the session goes first, then everything personal this phone kept (GI-116);
/// [forget] also forgets the remembered account (GI-52). Then Welcome back, or Welcome.
Future<void> signOutHere(BuildContext context, {bool forget = false}) async {
  final c = ProviderScope.containerOf(context, listen: false);
  await c.read(accountServiceProvider).signOut();
  await clearPhone(c.read(launchStoreProvider), c.read(journalStoreProvider));
  c.read(accountReachProvider.notifier).set(null);
  if (forget) await c.read(rememberedProvider.notifier).forget();
  if (context.mounted) context.go('/', extra: const WelcomeArrival());
}

/// Sign-outs the person didn't ask for: the session expired, was revoked, or couldn't be recovered (GI-10).
final authExpiredProvider = Provider<Stream<void>>((ref) {
  try {
    return ref
        .read(supabaseProvider)
        .auth
        .onAuthStateChange
        .handleError((Object _) {})
        .where(
          (s) =>
              s.event == AuthChangeEvent.signedOut &&
              s.signOutReason != null &&
              s.signOutReason != SignOutReason.userInitiated,
        )
        .map((_) {});
  } catch (_) {
    return const Stream<void>.empty(); // the backend hasn't started (tests)
  }
});

/// Watches the session for the whole app:
/// - at launch, before anything about the account: what the server asks of every app (GI-15). This version too old to
///   be safe → X13, nothing else opens; the team paused ApneDoctors for planned work → X14 until its time. Can't be
///   read → the app opens as usual (never blocked for being offline);
/// - signed out by the system → this phone's personal copies cleared, Welcome back with the banner (GI-10);
/// - at launch, signed in: the app has already opened from what the phone saved (GI-04, GI-11); then the account is
///   asked once, quietly. On hold, set to be deleted, an under-13 block, or setup further along than this phone knew
///   → there (GI-13, GI-14, GI-16, GI-115). A session the server no longer takes → as above (GI-10). Can't reach it
///   → Today says so (GI-11).
class SessionWatch extends ConsumerStatefulWidget {
  const SessionWatch({super.key, required this.router, required this.child});
  final GoRouter? router;
  final Widget child;

  @override
  ConsumerState<SessionWatch> createState() => _SessionWatchState();
}

class _SessionWatchState extends ConsumerState<SessionWatch> {
  StreamSubscription<void>? _expired;

  @override
  void initState() {
    super.initState();
    _expired = ref.read(authExpiredProvider).listen((_) => _signedOutForSafety());
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_launchChecks()));
    // GI-51: a session signed out while offline is ended on the server once the phone is back online
    ref.listenManual(onlineProvider, (was, now) {
      if (now.value == true && was?.value != true) unawaited(ref.read(accountServiceProvider).revokePending());
    });
  }

  /// What the server asks first; then, signed in, the account (as before, a beat after the first frame).
  Future<void> _launchChecks() async {
    unawaited(ref.read(accountServiceProvider).revokePending());
    if (await checkRequirements(ref, widget.router)) return;
    if (!mounted) return;
    if (ref.read(signedInProvider)) Timer(const Duration(milliseconds: 400), _check);
  }

  @override
  void dispose() {
    _expired?.cancel();
    super.dispose();
  }

  String get _location {
    try {
      return widget.router?.state.matchedLocation ?? ''; // the page on top, pushed pages included
    } catch (_) {
      return '';
    }
  }

  Future<void> _check() async {
    final router = widget.router;
    if (!mounted || router == null || _location == Routes.opening) return;
    final load = await ref.read(accountServiceProvider).load();
    if (!mounted) return;
    switch (load) {
      case AccountUnreachable():
        ref.read(accountReachProvider.notifier).set(false);
      case AccountGone():
        await _signedOutForSafety();
      case AccountLoaded(:final view):
        await takeAccount(ProviderScope.containerOf(context, listen: false), view);
        if (!mounted) return;
        final here = _location;
        final landing = landingFor(view.profile, door: Door.signIn, now: clock.now(), careAgreed: view.careAgreed);
        switch (landing) {
          case LandTooYoung() || LandOnHold() || LandDeletion():
            final ctx = router.routerDelegate.navigatorKey.currentContext;
            if (ctx != null && ctx.mounted) await goLanding(ctx, landing);
          case LandStep(:final step):
            final there = stepLocation(step);
            final setup = setupLocations.contains(here) || here == Routes.today || here == '/';
            if (here != there && (setup || accountAhead(here, step))) router.go(there);
          case LandToday():
            if (setupLocations.contains(here) || liveSetupSteps.containsKey(here)) router.go(Routes.today);
        }
    }
  }

  Future<void> _signedOutForSafety() async {
    if (ref.read(requirementProvider) is! RequirementsMet) return; // X13 and X14 stay until they're over
    final router = widget.router;
    await ref.read(accountServiceProvider).signOut();
    await clearPhone(ref.read(launchStoreProvider), ref.read(journalStoreProvider));
    ref.read(accountReachProvider.notifier).set(null);
    router?.go('/', extra: const WelcomeArrival(signedOutForSafety: true));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Reads what the server asks of every app and goes to X13 (update needed) or X14 (paused) when it stops the app; true
/// when it did. Check again on those pages reads it again: met, the app opens as it does at launch, where this phone
/// was. Unreadable counts as met.
Future<bool> checkRequirements(WidgetRef ref, GoRouter? router, {bool again = false}) async {
  final read = await ref.read(requirementsReaderProvider)();
  final r = requirementFor(read, app: thisAppVersion, now: clock.now());
  ref.read(requirementProvider.notifier).set(r);
  if (router == null) return r is! RequirementsMet;
  switch (r) {
    case NeedsUpdate():
      router.go('/s/X13');
      return true;
    case PausedUntil():
      router.go('/s/X14');
      return true;
    case RequirementsMet():
      if (again) reopenWhereThisPhoneWas(router); // as at launch (`restoreOnLaunch`)
      return false;
  }
}
