// System in the real app (plan Part 4, deep 10 X12–X15 and OFF, look 6d): what to do next, never a code alone, and
// help in an emergency on every one. Each says only what's true of this app today:
// - X12 signed out by the system (GI-10): opened by the launch gate after the session ended; Sign in brings the number
//   this phone remembers.
// - X13 update needed (GI-15): `app_requirements()` names a newer oldest-safe version than this one; nothing else
//   opens. There's no store listing to send them to yet beyond Google Play's page for the app, so it says where.
// - X14 paused for planned work: the team's pause from `app_requirements()`, back by its time in India.
// - X15 a page that didn't open: the router's own error page (a link to somewhere that doesn't exist).
// - OFF from Today's offline line: what works on this phone without the internet, and that nothing waits to sync.
// Check again reads the server again and opens the app where it was once nothing stops it.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/account_flow.dart' show checkRequirements;
import '../../app/app.dart' show Routes;
import '../../core/backend/backend.dart' show signedInProvider;
import '../../core/backend/online.dart';
import '../../features/about_you/helpline.dart';
import '../../features/account/account.dart';
import '../../features/book/book.dart' show BookCopy;
import '../../features/launch/requirements.dart';
import '../kit.dart';

abstract final class SystemWords {
  // X12
  static String welcomeBack(String? first) => first == null ? 'Welcome back' : 'Welcome back, $first';
  static const signedOutWhy = 'You were signed out for your safety. Sign in again with your number.';
  static const signIn = 'Sign in';
  static const another = 'Use another number';
  static String yourNumber(String masked) => 'Your number: $masked';

  // X13
  static const updateTitle = 'Update ApneDoctors';
  static String updateWhy(String min) => 'This version is too old to use safely. Version $min or newer is needed.';
  static const whereAndroid = 'Get the newest ApneDoctors from Google Play, or from wherever you installed it.';
  static const whereIos = 'Get the newest ApneDoctors from the App Store, or from wherever you installed it.';
  static const openPlay = 'Open Google Play';
  static const playPage = 'https://play.google.com/store/apps/details?id=app.apnedoctors';

  // X14
  static String backBy(DateTime until, DateTime now) {
    final day = BookCopy.dayInLine(until, now);
    return day == 'today' ? 'Back by ${BookCopy.time(until)}' : 'Back $day by ${BookCopy.time(until)}';
  }

  static const pausedWhy = 'We’re working on ApneDoctors. Your medicine reminders on this phone still ring.';

  // X15
  static const wrongTitle = 'That didn’t open';
  static const wrongWhy = 'This page couldn’t open. Nothing you saved has changed.';
  static const toToday = 'Go to Today';
  static const toStart = 'Go to the start';

  // OFF
  static const offTitle = 'Offline';
  static const offNow = 'Can’t reach ApneDoctors right now';
  static const backOnline = 'You’re back online';
  static const stillWorks = 'These work on this phone without the internet:';
  static const calls = 'Calling 112, 108 and the helplines';
  static const card = 'Your medical ID, kept on this phone';
  static const reminders = 'Medicine reminders already set on this phone';
  static const opened = 'What you opened since the app started, as it was read last';
  static const needsNet =
      'Marking a dose, booking or sending a message needs the internet. Until it’s back nothing changes, and each '
      'page says so.';

  // every system page
  static const check = 'Check again';
  static const call112 = 'Call 112';
  static const emergency = 'In an emergency, call 112. It works without the internet.';
}

/// Help in an emergency on every system page: 112 by the phone's own dialler.
class _Call112 extends ConsumerWidget {
  const _Call112();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CapsuleButton(
        label: SystemWords.call112,
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => unawaited(ref.read(diallerProvider)('112')),
      ),
      const SizedBox(height: 10),
      const Txt.caption(SystemWords.emergency, center: true),
    ],
  );
}

Widget _hero(BuildContext context, RisoGlyph glyph) {
  final p = Porcelain.of(context);
  return Container(
    width: 96,
    height: 96,
    decoration: BoxDecoration(color: p.colors.card, shape: BoxShape.circle, boxShadow: p.shadows.floatCard),
    alignment: Alignment.center,
    child: RisoIcon(glyph, size: 40),
  );
}

// -------------------------------------------------------------------------------------------------------------- X12

/// Signed out by the system (GI-10): why, in one line, and Sign in with the number this phone remembers.
class LiveSignedOut extends ConsumerWidget {
  const LiveSignedOut({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(rememberedProvider);
    return FullMoment(
      hero: _hero(context, RisoGlyph.lock),
      title: SystemWords.welcomeBack(r?.first),
      line: SystemWords.signedOutWhy,
      actions: [
        if (r != null) ...[
          Txt.sub(SystemWords.yourNumber(r.masked), muted: true, center: true),
          const SizedBox(height: 12),
        ],
        CapsuleButton(
          label: SystemWords.signIn,
          large: true,
          expand: true,
          onPressed: () => context.push(Routes.signIn, extra: r?.national),
        ),
        if (r != null) ...[
          const SizedBox(height: 10),
          CapsuleButton(
            label: SystemWords.another,
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            onPressed: () => context.push(Routes.signIn),
          ),
        ],
        const SizedBox(height: 18),
        const _Call112(),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------- X13 and X14

/// Update needed (X13) or paused for planned work (X14), from what the server asked at launch; Check again reads it
/// again and opens the app once nothing stops it.
class LiveRequirementPage extends ConsumerStatefulWidget {
  const LiveRequirementPage({super.key, required this.paused});

  /// X14 when true, else X13.
  final bool paused;

  @override
  ConsumerState<LiveRequirementPage> createState() => _LiveRequirementPageState();
}

class _LiveRequirementPageState extends ConsumerState<LiveRequirementPage> {
  bool _busy = false;

  Future<void> _again() async {
    if (_busy) return;
    setState(() => _busy = true);
    await checkRequirements(ref, GoRouter.maybeOf(context), again: true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(requirementProvider);
    final android = defaultTargetPlatform != TargetPlatform.iOS;
    final check = CapsuleButton(
      label: SystemWords.check,
      tone: widget.paused ? CapsuleTone.ink : CapsuleTone.white,
      large: true,
      expand: true,
      busy: _busy,
      onPressed: _again,
    );
    if (widget.paused) {
      final until = r is PausedUntil ? r.until : null;
      return FullMoment(
        hero: _hero(context, RisoGlyph.moon),
        title: until == null ? SystemWords.check : SystemWords.backBy(until, clock.now()),
        line: SystemWords.pausedWhy,
        actions: [check, const SizedBox(height: 18), const _Call112()],
      );
    }
    final min = r is NeedsUpdate ? r.min.toString() : null;
    return FullMoment(
      hero: _hero(context, RisoGlyph.mobile),
      title: SystemWords.updateTitle,
      line: min == null ? null : SystemWords.updateWhy(min),
      actions: [
        Txt.sub(android ? SystemWords.whereAndroid : SystemWords.whereIos, muted: true, center: true),
        const SizedBox(height: 12),
        if (android) ...[
          CapsuleButton(
            label: SystemWords.openPlay,
            large: true,
            expand: true,
            onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri.parse(SystemWords.playPage))),
          ),
          const SizedBox(height: 10),
        ],
        check,
        const SizedBox(height: 18),
        const _Call112(),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- X15

/// A page that didn't open (the router's error page): nothing changed, and the way back.
class LiveWentWrong extends ConsumerWidget {
  const LiveWentWrong({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.read(signedInProvider);
    return FullMoment(
      hero: _hero(context, RisoGlyph.back),
      title: SystemWords.wrongTitle,
      line: SystemWords.wrongWhy,
      actions: [
        CapsuleButton(
          label: signedIn ? SystemWords.toToday : SystemWords.toStart,
          large: true,
          expand: true,
          onPressed: () => context.go(signedIn ? Routes.today : '/'),
        ),
        const SizedBox(height: 18),
        const _Call112(),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- OFF

/// Offline, from Today's line: what works on this phone without the internet, and that nothing waits to sync.
class LiveOfflinePage extends ConsumerWidget {
  const LiveOfflinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(onlineProvider).value ?? false;
    final reached = ref.watch(accountReachProvider) != false;
    final back = online && reached;
    return DetailScaffold(
      title: SystemWords.offTitle,
      hero: OfflinePill(label: back ? SystemWords.backOnline : SystemWords.offNow),
      sections: [
        const Txt.sub(SystemWords.stillWorks, muted: true),
        ListCard(
          children: [
            ListRow(title: SystemWords.calls, onTap: () => to(context, 'SOS1')),
            ListRow(title: SystemWords.card, onTap: () => to(context, 'PF7')),
            const ListRow(title: SystemWords.reminders, chevron: false),
            const ListRow(title: SystemWords.opened, chevron: false),
          ],
        ),
        const Txt.sub(SystemWords.needsNet, muted: true),
      ],
      action: dock(SystemWords.toToday, () => context.go(Routes.today)),
    );
  }
}
