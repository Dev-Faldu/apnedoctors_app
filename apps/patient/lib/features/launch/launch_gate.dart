import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app.dart' show Routes, WelcomeArrival;

import 'package:clock/clock.dart';

import '../about_you/pz_about.dart';
import '../account/account.dart';
import '../account/welcome_back_screen.dart';
import '../welcome/doctors_online.dart';
import '../welcome/pz_welcome.dart';
import '../../core/porcelain/porcelain.dart';
import '../../screens/patient/p4_system_live.dart' show LiveSignedOut;
import 'launch_store.dart';

/// Picks what the person sees when the app opens.
///
/// Welcome is Porcelain's (board WelcomeD, `PzWelcome`), always by day: its porcelain is drawn for a white page.
///
/// - First open ever: the full opening (the a on its disc, gliding into the lockup) into Welcome; `openedBefore` is
///   set once Welcome is shown (GI-01).
/// - Opened before (signed out): Welcome's own entrance, the lockup already in place (GI-03).
/// - Reduced motion: Welcome's settled frame, no opening (GI-62); Welcome is shown at once, so it counts.
/// - Under 13 on this phone (GI-16): See you at 13 until the lock has passed.
/// - Signed out by the system (GI-10): X12 in Porcelain, why in one line and Sign in with the number this phone
///   remembers (or any number when it remembers none).
/// - Signed out, an account remembered (GI-02): Welcome back, {name}. Nothing remembered (GI-03): Welcome.
/// - Reached after signing out ([arrival]): never the full opening again.
class LaunchGate extends ConsumerWidget {
  const LaunchGate({super.key, this.arrival});

  final WelcomeArrival? arrival;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kind = ref.watch(launchKindProvider);
    final online = ref.watch(doctorsOnlineProvider).value;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final store = ref.read(launchStoreProvider);
    final lock = store.under13Until;
    if (lock != null && lock.isAfter(clock.now())) {
      return const PorcelainScope(mode: PorcelainMode.day, child: PzSeeYouAt13());
    }
    void getStarted() => context.push(Routes.getStarted);
    void signIn() => context.push(Routes.signIn);
    void forDoctors() => context.push(Routes.partners);
    void privacy() => context.push(Routes.notice);
    void terms() => context.push(Routes.terms);
    if (arrival?.signedOutForSafety ?? false) {
      return const PorcelainScope(mode: PorcelainMode.day, child: LiveSignedOut());
    }
    final remembered = ref.watch(rememberedProvider);
    if (remembered != null && (store.openedBefore || arrival != null)) {
      return WelcomeBackScreen(
        account: remembered,
        openCode: (a) => context.push<String>(Routes.code, extra: a),
        onAnother: () => context.push(Routes.signIn),
        onGetStarted: () => context.push(Routes.getStarted),
      );
    }
    final start = reduced
        ? PzWelcomeStart.settled
        : (arrival != null || kind == LaunchKind.returning ? PzWelcomeStart.returning : PzWelcomeStart.full);
    if (start != PzWelcomeStart.full && !store.openedBefore) store.markOpened();
    return PorcelainScope(
      mode: PorcelainMode.day,
      child: PzWelcome(
        start: start,
        doctorsOnline: online,
        onGetStarted: getStarted,
        onSignIn: signIn,
        onForDoctors: forDoctors,
        onPrivacy: privacy,
        onTerms: terms,
        onSettled: store.openedBefore ? null : store.markOpened,
      ),
    );
  }
}
