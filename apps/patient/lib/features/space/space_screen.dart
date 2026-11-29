import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/docked_action.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/kp_icons.dart';
import '../../shared/widgets/page_moves.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/seat_flight.dart';
import '../about_you/about_you_parts.dart' show ChoiceList, TextLinkButton;
import '../get_started/get_started_a.dart';
import '../get_started/petals.dart';
import '../get_started/toran.dart';
import '../launch/launch_store.dart';
import 'space.dart';
import 'space_art.dart';

enum SpaceStep { welcome, where, topics, ready }

/// GS6 your space, the welcome (after your rules). Her space for girls and women: the lotus opens petal by petal and
/// the a hops into its heart; "this space is yours."; three promises; Open my space → where are you right now? (age-
/// right choices) → your space is ready. His space (a peacock feather) and your space (a diya; topics they pick) share
/// the frame. Not now skips it, keeping nothing.
class SpaceScreen extends ConsumerStatefulWidget {
  const SpaceScreen({
    super.key,
    required this.kind,
    this.teen = false,
    this.firstName = '',
    this.clockFrom = 0,
    this.onDone,
  });

  final SpaceKind kind;
  final bool teen;
  final String firstName;
  final double clockFrom;

  /// Setup goes on, to the step the server named ('health': the emergency card).
  final ValueChanged<String>? onDone;

  @override
  ConsumerState<SpaceScreen> createState() => _SpaceScreenState();
}

class _SpaceScreenState extends ConsumerState<SpaceScreen> with TickerProviderStateMixin {
  late final _clock = ValueNotifier<double>(widget.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.clockFrom + e.inMicroseconds / 1e6);
  final _scroll = ScrollController();
  late final Listenable _repaint = Listenable.merge([_clock, _scroll]);
  final _seatKey = GlobalKey();
  final _heroAKey = GlobalKey();
  final _dockKey = GlobalKey();

  /// The symbol opening (1.6 s), and the a's flight from its seat into the symbol (0.9 s).
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final _toHero = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _flight = CurvedAnimation(parent: _toHero, curve: Curves.easeInOutCubic);
  Timer? _start;

  SpaceStep _step = SpaceStep.welcome;
  HerStage? _stage;
  final _topics = <SpaceTopic>{};
  bool _busy = false;
  String? _note;
  double? _petalsAt;
  String _next = 'health';
  double _dockHeight = 150;

  @override
  void initState() {
    super.initState();
    // after the page has turned: the symbol opens and the a hops in
    _start = Timer(const Duration(milliseconds: 380), () {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        // nothing ticks with reduced motion: say so, so the a is drawn in its place
        setState(() {
          _open.value = 1;
          _toHero.value = 1;
        });
      } else {
        _open.forward();
        Timer(const Duration(milliseconds: 520), () {
          if (mounted) _toHero.forward();
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _start?.cancel();
    _ticker.dispose();
    _open.dispose();
    _toHero.dispose();
    _clock.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _go(SpaceStep step) {
    final hero = step == SpaceStep.welcome || step == SpaceStep.ready;
    if (_reduced) {
      _toHero.value = hero ? 1 : 0;
    } else if (hero) {
      _toHero.forward();
    } else {
      _toHero.reverse();
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _step = step;
      _note = null;
    });
  }

  // ---- talking to the server --------------------------------------------------------------------------

  Future<void> _save(Future<SpaceResult> Function(SpaceService s) call, {bool toReady = true}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await call(ref.read(spaceServiceProvider));
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case SpaceSaved(:final nextStep):
        _next = nextStep;
        await ref.read(launchStoreProvider).setOnboardingStep(nextStep);
        if (!mounted) return;
        if (!toReady) {
          widget.onDone?.call(nextStep);
          return;
        }
        HapticFeedback.mediumImpact();
        _petalsAt = _clock.value + .3;
        if (_reduced) {
          _open.value = 1;
        } else {
          _open.forward(from: .35);
        }
        _go(SpaceStep.ready);
      case SpaceRefused(:final word):
        setState(() => _note = word == 'consent_needed' ? SpaceCopy.consentFirst : SpaceCopy.notSaved);
      case SpaceFailed(:final message):
        setState(() => _note = message);
    }
  }

  void _openSpace() {
    switch (widget.kind) {
      case SpaceKind.her:
        _go(SpaceStep.where);
      case SpaceKind.his:
        _save((s) => s.open(SpaceKind.his));
      case SpaceKind.your:
        _go(SpaceStep.topics);
    }
  }

  // ---- drawing ----------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final height = mq.size.height;
    final safeTop = mq.padding.top;
    final short = height < 700;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final away = ModalRoute.of(context)?.secondaryAnimation ?? kAlwaysDismissedAnimation;
    final move = reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 520);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
      if (mounted && dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
        setState(() => _dockHeight = dock.size.height);
      }
    });

    final kind = widget.kind;
    final hero = _step == SpaceStep.welcome || _step == SpaceStep.ready;
    final symbol = math.min(short ? 176.0 : 236.0, width * .6);
    final beside = width - 2 * AdSpace.side - (bigText ? 0 : 102);
    final h1 = HeadlineFit.fittedAll(HeadlineFit.fitted(KpType.h1(), 'old are you?', width - 2 * AdSpace.side - 102), [
      for (final t in [
        SpaceCopy.headline(kind),
        SpaceCopy.whereHeadline,
        SpaceCopy.topicsHeadline,
        SpaceCopy.readyHeadline,
      ])
        ...t.split('\n'),
    ], width - 2 * AdSpace.side - 102);
    Widget headline(String text, double room) => Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1, HeadlineFit.longestWord(h1, text), room),
        child: CssParagraph(bigText ? HeadlineFit.flow(text) : text, style: h1),
      ),
    );

    // the symbol, with the a's place in it: in the lotus's heart; beside the feather or the diya
    final aSpot = switch (kind) {
      SpaceKind.her => Positioned(
        left: symbol / 2 - 26,
        top: symbol / 2 - 25,
        child: SizedBox(key: _heroAKey, width: 52, height: 46),
      ),
      SpaceKind.his || SpaceKind.your => Positioned(
        left: -symbol * .08,
        bottom: 0,
        child: SizedBox(key: _heroAKey, width: 62, height: 55),
      ),
    };
    final heroBox = AnimatedContainer(
      duration: move,
      curve: Curves.easeInOutCubic,
      height: hero ? symbol + 8 : 0,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: symbol + 8,
          child: AnimatedOpacity(
            duration: move,
            opacity: hero ? 1 : 0,
            child: Center(
              child: SizedBox.square(
                dimension: symbol,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    SpaceSymbol(kind: kind, open: _open, time: _clock, size: symbol, reduced: reduced),
                    aSpot,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Widget promise(PromiseMark mark, String text) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SpacePromiseIcon(mark: mark, kind: kind, time: _clock, reduced: reduced),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text, style: KpType.why.copyWith(color: AdColors.ink)),
          ),
        ],
      ),
    );

    final body = switch (_step) {
      SpaceStep.welcome || SpaceStep.ready => Column(
        key: ValueKey(_step),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: short ? 4 : 10),
          headline(_step == SpaceStep.ready ? SpaceCopy.readyHeadline : SpaceCopy.headline(kind), width),
          const SizedBox(height: 12),
          Text(
            _step == SpaceStep.ready
                ? SpaceCopy.readyWhy
                : SpaceCopy.lede(kind, name: widget.firstName, teen: widget.teen),
            style: KpType.why,
          ),
          if (_step == SpaceStep.welcome) ...[
            const SizedBox(height: 16),
            PaperCard(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  promise(PromiseMark.symbol, SpaceCopy.about(kind)),
                  promise(PromiseMark.lock, SpaceCopy.locked(teen: widget.teen)),
                  promise(PromiseMark.doctor, SpaceCopy.doctor(kind)),
                ],
              ),
            ),
          ],
        ],
      ),
      SpaceStep.where => Column(
        key: const ValueKey(SpaceStep.where),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: headline(SpaceCopy.whereHeadline, beside)),
              if (!bigText) const SizedBox(width: 102, height: 92),
            ],
          ),
          const SizedBox(height: 12),
          Text(SpaceCopy.whereWhy, style: KpType.why),
          SizedBox(height: short ? 14 : 20),
          ChoiceList<HerStage>(
            label: 'Where you are right now',
            choices: [for (final s in HerStage.forAge(teen: widget.teen)) (s, s.label)],
            selected: _stage,
            compact: short,
            onSelect: (s) => setState(() => _stage = s),
          ),
        ],
      ),
      SpaceStep.topics => Column(
        key: const ValueKey(SpaceStep.topics),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: headline(SpaceCopy.topicsHeadline, beside)),
              if (!bigText) const SizedBox(width: 102, height: 92),
            ],
          ),
          const SizedBox(height: 12),
          Text(SpaceCopy.topicsWhy, style: KpType.why),
          SizedBox(height: short ? 14 : 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final t in SpaceTopic.forAge(teen: widget.teen))
                _TopicChip(
                  label: t.label,
                  on: _topics.contains(t),
                  onTap: () => setState(() => _topics.contains(t) ? _topics.remove(t) : _topics.add(t)),
                ),
            ],
          ),
        ],
      ),
    };

    final aScale = bigText ? .56 : 1.0;
    final aLeft = bigText ? width - AdSpace.side - 100 * aScale + 4 : width - AdSpace.side - 100 + 6;
    final aTop = bigText
        ? safeTop + 40 + 3
        : safeTop + 40 + (_step == SpaceStep.where || _step == SpaceStep.topics ? 64 : 24);
    final topH = bigText ? 40.0 + 56 : 40.0;
    final picking = _step == SpaceStep.where || _step == SpaceStep.topics;

    final action = switch (_step) {
      SpaceStep.welcome => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(label: SpaceCopy.open, busyLabel: SpaceCopy.opening, loading: _busy, onPressed: _openSpace),
          const SizedBox(height: 4),
          Center(
            child: TextLinkButton(label: SpaceCopy.notNow, onTap: () => _save((s) => s.skip(), toReady: false)),
          ),
        ],
      ),
      SpaceStep.where || SpaceStep.topics => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(
            label: SpaceCopy.next,
            busyLabel: SpaceCopy.opening,
            loading: _busy,
            onPressed: (_step == SpaceStep.where ? _stage != null : _topics.isNotEmpty)
                ? () => _save(
                    (s) => _step == SpaceStep.where
                        ? s.open(SpaceKind.her, stage: _stage)
                        : s.open(
                            SpaceKind.your,
                            topics: [
                              for (final t in SpaceTopic.values)
                                if (_topics.contains(t)) t,
                            ],
                          ),
                  )
                : null,
          ),
          const SizedBox(height: 4),
          Center(
            child: TextLinkButton(label: SpaceCopy.skip, onTap: () => _save((s) => s.open(kind))),
          ),
        ],
      ),
      SpaceStep.ready => PrimaryButton(label: SpaceCopy.next, onPressed: () => widget.onDone?.call(_next)),
    };

    return Stack(
      children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: route, curve: const Interval(.9, 1)),
            child: const ColoredBox(color: AdColors.paper),
          ),
        ),
        SingleChildScrollView(
          controller: _scroll,
          child: Stack(
            children: [
              Positioned(
                top: safeTop,
                left: 0,
                right: 0,
                child: HideWhile(
                  away: away,
                  child: Toran(time: _clock, reduced: reduced),
                ),
              ),
              FillColumn(
                minHeight: height,
                top: Padding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop + topH, AdSpace.side, 0),
                  child: StepLeft(
                    away: away,
                    reduced: reduced,
                    child: SlideIn(
                      route: route,
                      start: .2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (picking)
                            Transform.translate(
                              offset: const Offset(-12, 0),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: KpBackButton(onTap: () => _go(SpaceStep.welcome), label: 'Back to your space'),
                              ),
                            ),
                          heroBox,
                          AnimatedSwitcher(
                            duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 420),
                            switchInCurve: const Interval(.25, 1, curve: Curves.easeOutCubic),
                            switchOutCurve: const Interval(.6, 1),
                            layoutBuilder: (current, previous) =>
                                Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                            child: body,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                bottom: SizedBox(height: _dockHeight + 8),
              ),
              Positioned(
                left: aLeft,
                top: aTop,
                child: Transform.scale(
                  scale: aScale,
                  alignment: Alignment.topLeft,
                  child: KeyedSubtree(
                    key: _seatKey,
                    child: SizedBox.fromSize(size: GetStartedA.size),
                  ),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: StepLeft(
            away: away,
            reduced: reduced,
            child: DockedAction(
              key: _dockKey,
              route: route,
              reduced: reduced,
              hidden: false,
              bottomPad: math.max(20, mq.padding.bottom),
              note: _note,
              child: AnimatedSwitcher(
                duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 360),
                switchInCurve: const Interval(.4, 1, curve: Curves.easeOutCubic),
                switchOutCurve: const Interval(.6, 1),
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: SizedBox(width: double.infinity, child: action),
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: HideWhile(
              away: away,
              child: SeatFlight(
                seatKey: _seatKey,
                toKey: _heroAKey,
                progress: _flight,
                repaint: _repaint,
                size: GetStartedA.size,
                child: GetStartedA(
                  time: _clock,
                  mood: _busy
                      ? GsMood.thinking
                      : switch (_step) {
                          SpaceStep.ready => GsMood.celebrating,
                          SpaceStep.welcome => GsMood.happy,
                          _ => GsMood.listening,
                        },
                  digits: 2,
                  reduced: reduced,
                ),
              ),
            ),
          ),
        ),
        if (_petalsAt != null && !reduced)
          Positioned.fill(
            child: IgnorePointer(
              child: PetalBurst(
                time: _clock,
                firedAt: _petalsAt,
                origin: Offset(width / 2, safeTop + topH + symbol / 2),
              ),
            ),
          ),
      ],
    );
  }
}

/// A topic for your space: a pill that turns ink, with a tick, when picked.
class _TopicChip extends StatelessWidget {
  const _TopicChip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quick = MediaQuery.disableAnimationsOf(context)
        ? const Duration(microseconds: 1)
        : const Duration(milliseconds: 180);
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: quick,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: on ? AdColors.ink : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            border: Border.all(color: on ? AdColors.ink : AdColors.fieldBorder, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (on) ...[const TickMark(size: 18), const SizedBox(width: 8)],
              Flexible(
                child: Text(label, style: KpType.choice.copyWith(color: on ? AdColors.paper : AdColors.ink)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
