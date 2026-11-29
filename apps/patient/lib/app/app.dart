import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show DefaultCupertinoLocalizations;
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show DefaultMaterialLocalizations;

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/backend/backend.dart';
import '../core/theme/tokens.dart';
import '../features/about_you/about_you_screen.dart';
import '../features/about_you/basics.dart';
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
import '../features/notify/notify_screen.dart';
import '../features/today/today_screen.dart';
import '../features/get_started/code_screen.dart';
import '../features/get_started/code_verifier.dart';
import '../features/get_started/get_started_screen.dart';
import '../features/launch/launch_gate.dart';
import '../features/launch/launch_store.dart';
import '../features/welcome/doorway_hand_off.dart';
import '../shared/indian_phone.dart';

/// Routes. Welcome lives under the launch gate; each door opens its own path.
abstract final class Routes {
  static const getStarted = '/get-started';
  static const code = '/code';
  static const aboutYou = '/about-you';
  static const consent = '/your-rules';
  static const notice = '/privacy-notice';
  static const parent = '/a-parents-yes';
  static const parentAnswer = '/answer-a-request';
  static const space = '/your-space';
  static const her = '/her-space';
  static const card = '/your-card';
  static const notify = '/notifications';
  static const today = '/today';
  static const cardView = '/my-card';
}

final router = GoRouter(
  redirect: restoreOnLaunch,
  routes: [
    GoRoute(path: '/', builder: (context, state) => const LaunchGate()),
    GoRoute(path: Routes.getStarted, pageBuilder: getStartedPage),
    GoRoute(path: Routes.code, pageBuilder: codePage),
    GoRoute(path: Routes.aboutYou, pageBuilder: aboutYouPage),
    GoRoute(path: Routes.consent, pageBuilder: consentPage),
    GoRoute(path: Routes.notice, pageBuilder: noticePage),
    GoRoute(path: Routes.parent, pageBuilder: parentPage),
    GoRoute(path: Routes.parentAnswer, pageBuilder: parentAnswerPage),
    GoRoute(path: Routes.space, pageBuilder: spacePage),
    GoRoute(path: Routes.her, pageBuilder: herPage),
    GoRoute(path: Routes.card, pageBuilder: cardPage),
    GoRoute(path: Routes.notify, pageBuilder: notifyPage),
    GoRoute(path: Routes.today, pageBuilder: todayPage),
    GoRoute(path: Routes.cardView, pageBuilder: cardViewPage),
  ],
);

bool _restoreChecked = false;

/// Once, at launch, the app goes back to where someone left off:
/// - a code sent in the last 10 minutes and not yet entered: the code screen (GI-29);
/// - signed in with About you not yet saved: About you, with what they had typed (GI-05);
/// - signed in with About you saved and the data consent next: your rules (GI-05);
/// - signed in, a teen waiting for a parent's yes: the request, where it stands (GI-05, GI-06, GI-07);
/// - signed in with your space next: its welcome (GS6).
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
  if (!container.read(signedInProvider)) return null;
  if (store.basicsDraft != null) return Routes.aboutYou;
  if (store.onboardingStep == 'data_consent') return Routes.consent;
  if (store.onboardingStep == 'parent') return Routes.parent;
  if (store.onboardingStep == 'space') return Routes.space;
  if (store.onboardingStep == 'health') return Routes.card;
  if (store.onboardingStep == 'notifications') return Routes.notify;
  if (store.onboardingStep == 'done') return Routes.today;
  return null;
}

/// For tests: run the launch restore again.
@visibleForTesting
void resetLaunchRestore() => _restoreChecked = false;

CodeArrival? _pendingArrival(BuildContext context) {
  final pending = ProviderScope.containerOf(context, listen: false).read(launchStoreProvider).pendingCode;
  if (pending == null || clock.now().difference(pending.sentAt) > CodeRules.pendingLife) return null;
  final phone = parseIndianPhone(pending.e164);
  if (phone is! PhoneOk) return null;
  return CodeArrival(phone: phone, sentAt: pending.sentAt, sends: pending.sends);
}

/// Get started, reached by walking through Welcome's doorway: Welcome grows its doorway past you (its secondary
/// animation), Get started carries the a on and brings its own paper and toran in (its animation). Back reverses it.
Page<void> getStartedPage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 900),
  reverseTransitionDuration: const Duration(milliseconds: 700),
  child: Builder(
    builder: (context) => GetStartedScreen(
      flightFrom: state.extra is AFlightStart ? state.extra! as AFlightStart : null,
      initialPhone: state.extra is String ? state.extra! as String : null,
      openCode: (arrival) => context.push<String>(Routes.code, extra: arrival),
    ),
  ),
  transitionsBuilder: (context, animation, secondary, child) => child,
);

/// The code screen (GS2). From the phone screen the page changes around a still toran and a, and the number flies up
/// (0.7 s; Back 0.56 s). Restored after the app was closed (GI-29), it simply opens.
Page<void> codePage(BuildContext context, GoRouterState state) {
  final extra = state.extra;
  final arrival = extra is CodeArrival ? extra : _pendingArrival(context);
  if (arrival == null) return getStartedPage(context, state);
  final number = arrival.phone.e164;
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 700),
    reverseTransitionDuration: const Duration(milliseconds: 560),
    child: Builder(
      builder: (context) => CodeScreen(
        arrival: arrival,
        onBack: () => context.canPop() ? context.pop() : context.go(Routes.getStarted, extra: number),
        onChange: () => context.canPop() ? context.pop('change') : context.go(Routes.getStarted, extra: number),
        onVerified: (clockAt) async {
          final container = ProviderScope.containerOf(context, listen: false);
          final store = container.read(launchStoreProvider);
          // from here on, closing the app comes back to About you (GI-05)
          await store.setBasicsDraft(store.basicsDraft ?? const BasicsDraft().toJson());
          // a parent signing in with the number their teen gave answers first (GS4); no answer in time: carry on
          List<ParentRequest>? asked;
          try {
            asked = await container
                .read(parentServiceProvider)
                .pending()
                .timeout(const Duration(seconds: 5), onTimeout: () => null);
          } catch (_) {
            asked = null; // never in the way of signing in
          }
          if (!context.mounted) return;
          if (asked != null && asked.isNotEmpty) {
            context.go(
              Routes.parentAnswer,
              extra: ParentAnswerArrival(requests: asked, clockFrom: clockAt),
            );
          } else {
            context.go(Routes.aboutYou, extra: clockAt);
          }
        },
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}

/// About you (GS3). From the code screen the page changes around the still toran and a (0.76 s): the code page steps
/// aside, the a greets you. Signed in, the code screen and the doors before it are gone: there is no going back to them.
Page<void> aboutYouPage(BuildContext context, GoRouterState state) {
  final store = ProviderScope.containerOf(context, listen: false).read(launchStoreProvider);
  return CustomTransitionPage(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 760),
    reverseTransitionDuration: const Duration(milliseconds: 500),
    child: AboutYouScreen(
      clockFrom: state.extra is double ? state.extra! as double : 0,
      draft: BasicsDraft.fromJson(store.basicsDraft),
      onDone: (saved, handOff) {
        // a teen's parent says yes first (GS4); an adult goes on to their rules (GS5)
        if (saved.teen) {
          context.go(
            Routes.parent,
            extra: ParentArrival(clockFrom: handOff.clock, firstName: handOff.firstName, age: handOff.age),
          );
          return;
        }
        context.go(
          Routes.consent,
          extra: ConsentArrival(clockFrom: handOff.clock, cardFrom: handOff.card),
        );
      },
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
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
      builder: (context, child) => ColoredBox(color: AdColors.paper, child: child),
    );
  }
}

/// Your health, your rules (GS5). From About you the page changes around the still toran and a, and the card of what you
/// told us becomes the card of promises (0.8 s). Reopened at launch, it simply comes in.
Page<void> consentPage(BuildContext context, GoRouterState state) => CustomTransitionPage(
  key: state.pageKey,
  transitionDuration: const Duration(milliseconds: 800),
  reverseTransitionDuration: const Duration(milliseconds: 500),
  child: Builder(
    builder: (context) => ConsentScreen(
      arrival: state.extra is ConsentArrival ? state.extra! as ConsentArrival : const ConsentArrival(),
      // your space comes next (the whole app, decided)
      onDone: (_) => context.go(Routes.space),
      onReadNotice: () => context.push(Routes.notice),
      onNeedsParent: () => context.go(Routes.parent, extra: const ParentArrival(resume: true)),
    ),
  ),
  transitionsBuilder: (context, animation, secondary, child) => child,
);

/// Who About you saved, as this phone remembers it: which space welcomes them, and how (GS6).
({SpaceKind kind, bool teen, String first}) savedWho(LaunchStore store) {
  try {
    final j = jsonDecode(store.savedBasics ?? '{}');
    if (j is Map) {
      return (
        kind: SpaceKind.forGender(j['gender'] is String ? j['gender'] as String : null),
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
    child: CardScreen(kind: who.kind, teen: who.teen, firstName: who.first, onDone: (_) => context.go(Routes.notify)),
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

/// How Today is reached: through the temple doors at the end of setup, or straight (a later launch).
class TodayArrival {
  const TodayArrival({this.doors = false});
  final bool doors;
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
      builder: (context) => TodayScreen(
        kind: who.kind,
        firstName: who.first,
        doors: arrival.doors,
        onOpenHer: () => context.push(Routes.her),
        onOpenCard: () => context.push(Routes.cardView),
        onMakeCard: () => context.push(Routes.card),
      ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => FadeTransition(opacity: animation, child: child),
  );
}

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
  child: const HerHomeScreen(),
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
              onFinished: () => context.go(Routes.aboutYou),
            ),
    ),
    transitionsBuilder: (context, animation, secondary, child) => child,
  );
}
