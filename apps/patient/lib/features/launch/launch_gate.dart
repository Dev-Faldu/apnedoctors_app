import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app.dart' show Routes, WelcomeArrival;

import 'package:clock/clock.dart';

import '../about_you/about_you_screen.dart';
import '../account/account.dart';
import '../account/welcome_back_screen.dart';
import '../opening/opening_screen.dart';
import '../welcome/doctors_online.dart';
import '../welcome/welcome_host.dart';
import '../welcome/doorway_hand_off.dart';
import 'launch_store.dart';

/// Picks what the person sees when the app opens.
///
/// - First open ever: the full opening into Welcome; `openedBefore` is set once Welcome is shown (GI-01).
/// - Opened before (signed out): Welcome's own entrance (GI-03).
/// - Reduced motion: Welcome's settled frame, no opening (GI-62); Welcome is shown at once, so it counts.
/// - Under 13 on this phone (GI-16): See you at 13 until the lock has passed.
/// - Signed out, an account remembered (GI-02): Welcome back, {name}; with the banner after the system signed them
///   out (GI-10). Nothing remembered (GI-03): Welcome.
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
    if (lock != null && lock.isAfter(clock.now())) return const AboutYouScreen(start: AboutStep.tooYoung);
    void getStarted() => context.push(Routes.getStarted, extra: DoorwayHandOff.take());
    void signIn() => context.push(Routes.signIn, extra: DoorwayHandOff.take());
    void forDoctors() => context.push(Routes.partners);
    final remembered = ref.watch(rememberedProvider);
    if (remembered != null && (store.openedBefore || arrival != null)) {
      return WelcomeBackScreen(
        account: remembered,
        signedOutForSafety: arrival?.signedOutForSafety ?? false,
        openCode: (a) => context.push<String>(Routes.code, extra: a),
        onAnother: () => context.push(Routes.signIn),
        onGetStarted: () => context.push(Routes.getStarted),
      );
    }
    if (reduced) {
      if (!store.openedBefore) store.markOpened();
      return WelcomeHost(
        reduced: true,
        doctorsOnline: online,
        onGetStarted: getStarted,
        onSignIn: signIn,
        onForDoctors: forDoctors,
      );
    }
    if (arrival != null) {
      return WelcomeHost(doctorsOnline: online, onGetStarted: getStarted, onSignIn: signIn, onForDoctors: forDoctors);
    }
    return switch (kind) {
      LaunchKind.firstOpen => OpeningScreen(
        doctorsOnline: online,
        onSettled: store.markOpened,
        onGetStarted: getStarted,
        onSignIn: signIn,
        onForDoctors: forDoctors,
      ),
      LaunchKind.returning => WelcomeHost(
        doctorsOnline: online,
        onGetStarted: getStarted,
        onSignIn: signIn,
        onForDoctors: forDoctors,
      ),
    };
  }
}
