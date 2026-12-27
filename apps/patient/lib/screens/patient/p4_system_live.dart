// System in the real app (plan Part 4, deep 10 X12–X15 and OFF, look 6d): what to do next, never a code alone, and
// help in an emergency on every one. Each says only what's true of this app today, in 6d's look:
// - X12 signed out by the system (GI-10): Welcome back (G5) with its calm banner, for the person this phone remembers;
//   Send me a code brings the number to Sign in.
// - X13 update needed (GI-15): `app_requirements()` names a newer oldest-safe version than this one; nothing else
//   opens. A full moment: the a in its white disc, "A new version is ready", Update, then SOS and the medical ID.
//   There's no store listing yet beyond Google Play's page for the app, so it says where.
// - X14 paused for planned work: the team's pause from `app_requirements()`. The a asleep, back by its time in India,
//   and what still works as rows.
// - X15 a page that didn't open: the router's own error page (a link to somewhere that doesn't exist). The a looks
//   down; the way back.
// - OFF from Today's offline capsule (tapped): what works on this phone without the internet, and that nothing waits
//   to sync.
// Check again reads the server again and opens the app where it was once nothing stops it.

import 'dart:async';
import 'dart:math' as math;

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
import '../../shared/widgets/living_a.dart';
import '../kit.dart';
import 'p1_welcome_back.dart';

abstract final class SystemWords {
  // X13
  static const updateTitle = 'A new version is ready';
  static const updateWhyAndroid =
      'This version of ApneDoctors is too old to use safely. Update it from Google Play. Your account stays as it is.';
  static const updateWhyIos =
      'This version of ApneDoctors is too old to use safely. Update it from wherever you installed it. Your account '
      'stays as it is.';
  static String needs(String min) => 'Version $min or newer';
  static const update = 'Update';
  static const playPage = 'https://play.google.com/store/apps/details?id=app.apnedoctors';
  static const sos = 'SOS';
  static const medicalId = 'Medical ID';

  // X14
  static String backBy(DateTime until, DateTime now) {
    final day = BookCopy.dayInLine(until, now);
    return day == 'today' ? 'Back by ${BookCopy.time(until)}' : 'Back $day by ${BookCopy.time(until)}';
  }

  static const backSoon = 'Back soon';
  static const pausedWhy = 'We’re working on ApneDoctors. Nothing you saved changes.';
  static const stillWorks = 'Still works';

  // X15
  static const wrongTitle = 'That didn’t open';
  static const wrongWhy = 'Nothing you saved has changed.';
  static const toToday = 'Go to Today';
  static const toStart = 'Go to the start';
  static const back = 'Go back';

  // OFF
  static const offTitle = 'What works offline';
  static const offNow = 'Can’t reach ApneDoctors right now';
  static const backOnline = 'You’re back online';
  static const calls = 'Calling 112, 108 and the helplines';
  static const callsSub = 'Straight from your phone';
  static const card = 'Your medical ID';
  static const cardSub = 'Kept on this phone';
  static const reminders = 'Medicine reminders';
  static const remindersSub = 'Already set on this phone';
  static const opened = 'What you opened';
  static const openedSub = 'As it was read last';
  static const needsNet =
      'Marking a dose, booking or sending a message needs the internet. Until it’s back nothing changes, and each '
      'page says so.';

  // every system page
  static const check = 'Check again';
  static const call112 = 'In an emergency, call 112';
}

// ----------------------------------------------------------------------------------------------- the shared moment

/// The a in its white disc, inside three soft rings in one pastel with their riso print a touch off (drawn once).
class _ADisc extends StatelessWidget {
  const _ADisc({required this.mood, required this.kind, required this.label});

  final AMood mood;
  final PorcelainKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pal = kind.palette(c);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final d = big ? 150.0 : 184.0;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: d,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Rings(fill: pal.fill, print: pal.print),
                ),
              ),
            ),
            Container(
              width: d * .5,
              height: d * .5,
              decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatOrb),
              alignment: Alignment.center,
              child: LivingA(mood: mood, size: d * .25, eyes: c.brandEyes),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rings extends CustomPainter {
  const _Rings({required this.fill, required this.print});

  final Color fill;
  final Color print;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    for (final (i, f) in const [1.0, .8, .62].indexed) {
      canvas.drawCircle(o, r * f, Paint()..color = fill.withValues(alpha: .28 + i * .2));
      // the riso print: each ring's line a touch off its fill
      canvas.drawCircle(
        o + Offset(1.5 * (i + 1), 1.5 * (i + 1)),
        r * f - .5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = print.withValues(alpha: .45),
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.fill != fill || old.print != print;
}

/// A system full moment (6d): the disc, the words and anything under them in the middle of what's left above the
/// actions, which dock at the foot with 112 one tap under them. At large text it all scrolls as one page.
class _SystemMoment extends ConsumerWidget {
  const _SystemMoment({
    required this.disc,
    required this.title,
    this.line,
    this.under,
    required this.actions,
    this.call = true,
  });

  final Widget disc;
  final String title;
  final String? line;
  final Widget? under;
  final Widget actions;

  /// "In an emergency, call 112" under the actions (by the phone's own dialler).
  final bool call;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final l = line;
    final u = under;
    final content = Column(
      children: [
        Entrance(index: 0, child: disc),
        const SizedBox(height: 24),
        Entrance(
          index: 1,
          child: Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: PorcelainText.greeting.copyWith(color: c.ink),
            ),
          ),
        ),
        if (l != null) ...[
          const SizedBox(height: 10),
          Entrance(
            index: 2,
            child: Text(
              l,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
          ),
        ],
        if (u != null) ...[const SizedBox(height: 22), Entrance(index: 3, child: u)],
      ],
    );
    final dock = Entrance(
      index: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          actions,
          if (call) ...[
            const SizedBox(height: 6),
            Center(
              child: TextLink(label: SystemWords.call112, onPressed: () => unawaited(ref.read(diallerProvider)('112'))),
            ),
          ],
        ],
      ),
    );
    final top = math.max(mq.padding.top, 16.0) + 16;
    final bottom = math.max(mq.padding.bottom, 12.0);
    if (big) {
      return PorcelainPage(
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, top, PorcelainSpace.s5, bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [content, const SizedBox(height: 28), dock],
          ),
        ),
      );
    }
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final pad = EdgeInsets.fromLTRB(PorcelainSpace.s5, top, PorcelainSpace.s5, 12);
                return SingleChildScrollView(
                  padding: pad,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: math.max(0.0, box.maxHeight - pad.vertical)),
                    child: Center(child: content),
                  ),
                );
              },
            ),
          ),
          Padding(padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, bottom), child: dock),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- X12

/// Signed out by the system (GI-10): Welcome back (G5) with its calm banner, for the person this phone remembers.
/// Send me a code brings the remembered number to Sign in; Not you? forgets it on this phone.
class LiveSignedOut extends ConsumerWidget {
  const LiveSignedOut({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(rememberedProvider);
    final n = r?.national ?? '';
    return WelcomeBack(
      at: WbAt.ended,
      who: WbWho(
        first: r?.first ?? '',
        masked: r?.masked ?? '',
        ending: n.length >= 3 ? n.substring(n.length - 3) : '',
        onCode: () => context.push(Routes.signIn, extra: r?.national),
        onAnother: () => context.push(Routes.signIn),
        onRemove: () async {
          await ref.read(rememberedProvider.notifier).forget();
          if (context.mounted) context.go('/');
        },
      ),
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

  /// OP0-05: a pause asks again by itself once its time has come (or every few minutes when no time is known), so the
  /// app moves on without anyone tapping.
  Timer? _wake;

  /// How often a pause with no time known asks again.
  static const every = Duration(minutes: 3);

  @override
  void dispose() {
    _wake?.cancel();
    super.dispose();
  }

  void _schedule(DateTime? until) {
    if (_wake != null) return;
    final left = until == null ? every : until.difference(clock.now()) + const Duration(seconds: 5);
    _wake = Timer(left < const Duration(seconds: 30) ? const Duration(seconds: 30) : left, () {
      _wake = null;
      if (mounted) unawaited(_again());
    });
  }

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
    if (widget.paused) {
      final until = r is PausedUntil ? r.until : null;
      _schedule(until);
      return _SystemMoment(
        disc: const _ADisc(mood: AMood.asleep, kind: PorcelainKind.later, label: 'ApneDoctors, asleep for now'),
        title: until == null ? SystemWords.backSoon : SystemWords.backBy(until, clock.now()),
        line: SystemWords.pausedWhy,
        under: const _StillWorks(),
        actions: dock(SystemWords.check, _again, busy: _busy),
      );
    }
    final min = r is NeedsUpdate ? r.min.toString() : null;
    return _SystemMoment(
      disc: const _ADisc(mood: AMood.breathing, kind: PorcelainKind.visit, label: 'ApneDoctors'),
      title: SystemWords.updateTitle,
      line: android ? SystemWords.updateWhyAndroid : SystemWords.updateWhyIos,
      under: min == null
          ? null
          : KindPill(label: SystemWords.needs(min), palette: PorcelainKind.visit.palette(Porcelain.of(context).colors)),
      call: false,
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (android)
            dock(SystemWords.update, () => LiveWorld.read(context)?.save(OpenLink(Uri.parse(SystemWords.playPage))))
          else
            dock(SystemWords.check, _again, busy: _busy),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CapsuleButton(
                  label: SystemWords.sos,
                  tone: CapsuleTone.white,
                  large: true,
                  expand: true,
                  onPressed: () => to(context, 'SOS1'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CapsuleButton(
                  label: SystemWords.medicalId,
                  tone: CapsuleTone.white,
                  large: true,
                  expand: true,
                  onPressed: () => to(context, 'PF7'),
                ),
              ),
            ],
          ),
          if (android) ...[
            const SizedBox(height: 6),
            Center(
              child: TextLink(label: SystemWords.check, onPressed: _busy ? null : _again),
            ),
          ],
        ],
      ),
    );
  }
}

/// What still works while ApneDoctors is paused (X14), as rows.
class _StillWorks extends StatelessWidget {
  const _StillWorks();

  @override
  Widget build(BuildContext context) => ListCard(
    children: [
      ListRow(
        leading: const IconCircle(glyph: RisoGlyph.phone, kind: PorcelainKind.now),
        title: SystemWords.calls,
        onTap: () => to(context, 'SOS1'),
      ),
      ListRow(
        leading: const IconCircle(glyph: RisoGlyph.idcard, kind: PorcelainKind.fam),
        title: SystemWords.card,
        subtitle: SystemWords.cardSub,
        onTap: () => to(context, 'PF7'),
      ),
      const ListRow(
        leading: IconCircle(glyph: RisoGlyph.bell, kind: PorcelainKind.later),
        title: SystemWords.reminders,
        subtitle: SystemWords.remindersSub,
      ),
    ],
  );
}

// -------------------------------------------------------------------------------------------------------------- X15

/// A page that didn't open (the router's error page): nothing changed, and the way back.
class LiveWentWrong extends ConsumerWidget {
  const LiveWentWrong({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.read(signedInProvider);
    final back = GoRouter.maybeOf(context)?.canPop() ?? false;
    final home = signedIn ? SystemWords.toToday : SystemWords.toStart;
    void goHome() => context.go(signedIn ? Routes.today : '/');
    return _SystemMoment(
      disc: const _ADisc(mood: AMood.worried, kind: PorcelainKind.now, label: 'ApneDoctors, looking down'),
      title: SystemWords.wrongTitle,
      line: SystemWords.wrongWhy,
      actions: back ? dock2(home, goHome, SystemWords.back, () => context.pop()) : dock(home, goHome),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- OFF

/// Offline, from Today's offline capsule: what works on this phone without the internet, and that nothing waits to
/// sync.
class LiveOfflinePage extends ConsumerWidget {
  const LiveOfflinePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Porcelain.of(context).colors;
    final online = ref.watch(onlineProvider).value ?? false;
    final reached = ref.watch(accountReachProvider) != false;
    final back = online && reached;
    return DetailScaffold(
      title: SystemWords.offTitle,
      hero: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: back ? c.mintDeep : c.faint, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                back ? SystemWords.backOnline : SystemWords.offNow,
                style: PorcelainText.row.copyWith(color: c.ink),
              ),
            ),
          ),
        ],
      ),
      sections: [
        ListCard(
          children: [
            ListRow(
              leading: const IconCircle(glyph: RisoGlyph.phone, kind: PorcelainKind.now),
              title: SystemWords.calls,
              subtitle: SystemWords.callsSub,
              onTap: () => to(context, 'SOS1'),
            ),
            ListRow(
              leading: const IconCircle(glyph: RisoGlyph.idcard, kind: PorcelainKind.fam),
              title: SystemWords.card,
              subtitle: SystemWords.cardSub,
              onTap: () => to(context, 'PF7'),
            ),
            const ListRow(
              leading: IconCircle(glyph: RisoGlyph.bell, kind: PorcelainKind.later),
              title: SystemWords.reminders,
              subtitle: SystemWords.remindersSub,
            ),
            const ListRow(
              leading: IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
              title: SystemWords.opened,
              subtitle: SystemWords.openedSub,
            ),
          ],
        ),
        const Txt.sub(SystemWords.needsNet, muted: true),
      ],
      action: dock(SystemWords.toToday, () => context.go(Routes.today)),
    );
  }
}
