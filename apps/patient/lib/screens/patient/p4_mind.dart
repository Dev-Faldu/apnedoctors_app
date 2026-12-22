// Care for your mind, coming soon (MN1). The founder, 2026-12-16: "apnedoctors mind … we will do in future, coming soon
// … not now, cause i need to focus more on this"; 2026-12-22: "its not ApneMind what the heck is that name", so it has
// no name of its own and isn't linked from the real app for launch. One screen for now: the a asleep in its white disc
// inside lavender rings that breathe slowly in and out, "Care for your mind is on its way", and one tap to be told when
// it opens (once, nothing else). Help in a hard moment is never coming soon: Tele-MANAS 14416 and 112 are on this screen, one tap each,
// as they are in SOS and behind every crisis screen (MN3's promise). Nothing here names a condition.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../../shared/widgets/living_a.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Mind (coming soon)';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> mindScreens = [
  _e('MN1', 'Care for your mind, coming soon', (c) => const MindSoon()),
  _e('MN1-joined', 'Care for your mind, coming soon: on the list', (c) => const MindSoon(joined: true)),
];

abstract final class MindWords {
  static const soon = 'Coming soon';
  static const title = 'Care for your mind is on its way';
  static const line = 'A calm place for your mind, with verified psychologists. We’re taking the time to get it right.';
  static const tell = 'Tell me when it opens';
  static const onList = 'You’re on the list';
  static const once = 'We’ll tell you once, when it opens. Nothing else.';
  static const now = 'Need someone now?';
  static const never = 'Help in a hard moment is never coming soon.';
  static const manas = 'Tele-MANAS 14416';
  static const manasSub = 'Free, any time, in your language';
  static const danger = 'In danger right now? 112';
}

class MindSoon extends ConsumerStatefulWidget {
  const MindSoon({super.key, this.joined = false});

  /// The atlas's held moment: already on the list.
  final bool joined;

  @override
  ConsumerState<MindSoon> createState() => _MindSoonState();
}

class _MindSoonState extends ConsumerState<MindSoon> {
  late var _joined = widget.joined;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mind = PorcelainRole.mind.palette(c);
    final call = ref.read(diallerProvider);
    final mq = MediaQuery.of(context);
    return PorcelainPage(
      body: Stack(
        children: [
          Positioned.fill(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, mq.padding.top + 64, PorcelainSpace.s5, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Entrance(
                    index: 0,
                    child: Center(
                      child: _Breathing(fill: mind.fill, print: mind.print),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Entrance(
                    index: 1,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: ShapeDecoration(shape: const StadiumBorder(), color: mind.fill),
                        child: Text(MindWords.soon, style: PorcelainText.label.copyWith(color: mind.deep)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Entrance(
                    index: 1,
                    child: Semantics(
                      header: true,
                      child: Text(
                        MindWords.title,
                        textAlign: TextAlign.center,
                        style: PorcelainText.greeting.copyWith(color: c.ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Entrance(
                    index: 2,
                    child: Text(
                      MindWords.line,
                      textAlign: TextAlign.center,
                      style: PorcelainText.body.copyWith(color: c.muted),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Entrance(
                    index: 3,
                    child: AnimatedSwitcher(
                      duration: PorcelainTimes.glide,
                      switchInCurve: PorcelainCurves.easeOutSoft,
                      child: _joined
                          ? Column(
                              key: const ValueKey('joined'),
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    RisoIcon(RisoGlyph.check, size: 26, print: mind.print),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Semantics(
                                        liveRegion: true,
                                        child: Text(
                                          MindWords.onList,
                                          style: PorcelainText.title.copyWith(color: c.ink),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  MindWords.once,
                                  textAlign: TextAlign.center,
                                  style: PorcelainText.sub.copyWith(color: c.muted),
                                ),
                              ],
                            )
                          : CapsuleButton(
                              key: const ValueKey('tell'),
                              label: MindWords.tell,
                              icon: RisoGlyph.bell,
                              large: true,
                              expand: true,
                              onPressed: () => setState(() => _joined = true),
                            ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Entrance(
                    index: 4,
                    child: PorcelainCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(MindWords.now, style: PorcelainText.headline.copyWith(color: c.ink)),
                          const SizedBox(height: 4),
                          Text(MindWords.never, style: PorcelainText.sub.copyWith(color: c.muted)),
                          const SizedBox(height: 14),
                          ListRow(
                            title: MindWords.manas,
                            subtitle: MindWords.manasSub,
                            leading: RisoIcon(RisoGlyph.phone, size: 28, print: mind.print),
                            onTap: () => call('14416'),
                          ),
                          const SizedBox(height: 4),
                          TextLink(label: MindWords.danger, onPressed: () => call('112')),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: math.max(mq.padding.top, 16) + 4,
            left: PorcelainSpace.s5,
            child: BackCircle(onPressed: () => back(context)),
          ),
        ],
      ),
    );
  }
}

/// The a asleep in its white disc, inside three lavender rings that breathe in and out, slowly (four seconds each
/// way). Still with reduced motion.
class _Breathing extends StatefulWidget {
  const _Breathing({required this.fill, required this.print});

  final Color fill;
  final Color print;

  @override
  State<_Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<_Breathing> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(seconds: 8));
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (!_started) _breath.repeat();
      _started = true;
    } else {
      _breath
        ..stop()
        ..value = .5;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 200,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _breath,
            builder: (context, _) {
              // In for four seconds, out for four: a soft sine, never a snap.
              final b = (1 - math.cos(_breath.value * 2 * math.pi)) / 2;
              return Stack(
                alignment: Alignment.center,
                children: [
                  for (final (i, r) in const [96.0, 78.0, 60.0].indexed)
                    Transform.translate(
                      // The riso print: each ring's lilac a touch off the fill.
                      offset: Offset(1.5 * (i + 1) * b, 1.5 * (i + 1) * b),
                      child: Transform.scale(
                        scale: .84 + .16 * b * (1 - i * .18),
                        child: Container(
                          width: r * 2,
                          height: r * 2,
                          decoration: ShapeDecoration(
                            shape: CircleBorder(side: BorderSide(color: widget.print.withValues(alpha: .5))),
                            color: widget.fill.withValues(alpha: .35 + i * .2),
                          ),
                        ),
                      ),
                    ),
                  Container(
                    width: 84,
                    height: 84,
                    decoration: ShapeDecoration(
                      shape: const CircleBorder(),
                      color: c.card,
                      shadows: p.shadows.floatOrb,
                    ),
                    alignment: Alignment.center,
                    child: LivingA(mood: AMood.asleep, size: 42, eyes: c.brandEyes),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
