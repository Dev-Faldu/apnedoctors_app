import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../card/card.dart';
import '../card/card_art.dart';
import '../get_started/get_started_a.dart';
import '../her/her.dart';
import '../her/her_art.dart';
import '../launch/launch_store.dart';
import '../space/space.dart' show SpaceKind;
import '../space/space_art.dart';
import 'ask_sheet.dart';
import 'today.dart';
import 'today_art.dart';

/// Today: the home everything lives in. India's sky right now across the top, the greeting as the hero, the a on the
/// horizon; ask anything; a bento of what's yours (her lotus with today's day, your emergency card as a collectible);
/// the Ask orb in the middle of the bar. Setup arrives here through the temple doors ([doors]).
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({
    super.key,
    required this.kind,
    this.firstName = '',
    this.doors = false,
    this.onOpenHer,
    this.onOpenCard,
    this.onMakeCard,
  });

  final SpaceKind kind;
  final String firstName;

  /// Arriving from setup: the temple doors open onto Today.
  final bool doors;
  final VoidCallback? onOpenHer;
  final VoidCallback? onOpenCard;
  final VoidCallback? onMakeCard;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

enum _Sheet { none, ask, soon }

class _TodayScreenState extends ConsumerState<TodayScreen> with TickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);
  late final _doors = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _sheet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 280),
  );
  _Sheet _open = _Sheet.none;
  String _soonTab = 'Discover';
  String? _firstAsk;
  HerRhythm? _her;

  @override
  void initState() {
    super.initState();
    Timer(Duration.zero, () {
      if (!mounted) return;
      if (_reduced) {
        _doors.value = 1;
        _rise.value = 1;
        return;
      }
      if (widget.doors) {
        // a beat with the doors shut, then they swing open and the page rises behind them
        Timer(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          _doors.forward();
          HapticFeedback.mediumImpact();
          Timer(const Duration(milliseconds: 420), () {
            if (mounted) _rise.forward();
          });
        });
      } else {
        _doors.value = 1;
        _rise.forward();
      }
    });
    if (widget.kind == SpaceKind.her) _loadHer();
  }

  Future<void> _loadHer() async {
    final d = await ref.read(herServiceProvider).load();
    if (!mounted || d == null) return;
    setState(() => _her = HerRhythm.of(d));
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
    _ticker.dispose();
    _doors.dispose();
    _rise.dispose();
    _sheet.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _show(_Sheet s, {String? ask, String tab = 'Discover'}) {
    HapticFeedback.selectionClick();
    setState(() {
      _open = s;
      _firstAsk = ask;
      _soonTab = tab;
    });
    _reduced ? _sheet.value = 1 : _sheet.forward(from: 0);
  }

  Future<void> _hide() async {
    FocusManager.instance.primaryFocus?.unfocus();
    _reduced ? _sheet.value = 0 : await _sheet.reverse();
    if (mounted) setState(() => _open = _Sheet.none);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final height = mq.size.height;
    final safeTop = mq.padding.top;
    final short = height < 700;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final room = width - 2 * AdSpace.side;
    final now = indiaNow(ref.read(todayClockProvider)());
    final hour = now.hour + now.minute / 60;
    final phase = DayPhase.at(now.hour);
    final dark = phase == DayPhase.night || phase == DayPhase.dusk;
    final skyH = (short ? 250.0 : 300.0) + safeTop + (bigText ? 150 : 0); // large text: a taller sky for the greeting
    final card = EmergencyCard.decode(ref.read(launchStoreProvider).emergencyCard);
    final greetingText = TodayCopy.greeting(now.hour, widget.firstName);
    final greet = HeadlineFit.fittedAll(KpType.greeting, greetingText.split('\n'), room - 70);

    Widget rise(Widget child, double from) => AnimatedBuilder(
      animation: _rise,
      builder: (context, c) {
        final e = Curves.easeOutCubic.transform(((_rise.value - from) / (1 - from)).clamp(0.0, 1.0));
        return Opacity(
          opacity: e,
          child: Transform.translate(offset: Offset(0, (1 - e) * 28), child: c),
        );
      },
      child: child,
    );

    final sky = SizedBox(
      height: skyH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Sky(phase: phase, hour: hour, time: _clock, reduced: reduced),
          ),
          Positioned(
            left: AdSpace.side,
            right: AdSpace.side + 70,
            bottom: 52,
            child: rise(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    TodayCopy.date(now),
                    style: KpType.todayDate.copyWith(
                      color: dark ? AdColors.white.withValues(alpha: .85) : AdColors.body,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Semantics(
                    header: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: HeadlineFit.grow(greet, HeadlineFit.longestWord(greet, greetingText), room - 70),
                      child: Text(
                        bigText ? HeadlineFit.flow(greetingText) : greetingText,
                        style: greet.copyWith(color: dark ? AdColors.white : AdColors.ink),
                      ),
                    ),
                  ),
                ],
              ),
              .1,
            ),
          ),
        ],
      ),
    );

    final askBar = Semantics(
      button: true,
      label: TodayCopy.askHint,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _show(_Sheet.ask),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.fromLTRB(8, 6, 18, 6),
          decoration: BoxDecoration(
            color: AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(30)),
            border: Border.all(color: AdColors.ink, width: 2),
            boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 10, offset: Offset(0, 4))],
          ),
          child: Row(
            children: [
              AskOrb(time: _clock, size: 46, reduced: reduced),
              const SizedBox(width: 10),
              Expanded(child: Text(TodayCopy.askHint, style: KpType.askHint)),
            ],
          ),
        ),
      ),
    );

    final suggestions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in TodayCopy.suggestions)
          Semantics(
            button: true,
            label: s,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _show(_Sheet.ask, ask: s),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: AdColors.noteFill,
                  borderRadius: const BorderRadius.all(Radius.circular(22)),
                  border: Border.all(color: AdColors.white, width: 2.5),
                  boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 4, offset: Offset(0, 2))],
                ),
                child: Text(s, style: KpType.suggestion),
              ),
            ),
          ),
      ],
    );

    final herTile = widget.kind == SpaceKind.her
        ? _Tile(
            label: TodayCopy.herSpace,
            colour: AdColors.herBlush,
            onTap: widget.onOpenHer,
            title: TodayCopy.herSpace,
            sub: _her == null
                ? 'Only you can open it.'
                : switch (_her!.mode) {
                    HerMode.onPeriod => 'Day ${_her!.day}. Be gentle.',
                    HerMode.between when _her!.strongDays => 'Day ${_her!.day}. Your strong days.',
                    HerMode.between => 'Day ${_her!.day}.',
                    _ => 'Your lotus is waiting.',
                  },
            art: SizedBox.square(
              dimension: 116,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_her != null)
                    CycleRing(rhythm: _her!, open: kAlwaysCompleteAnimation, time: _clock, size: 116, reduced: reduced),
                  SpaceSymbol(
                    kind: SpaceKind.her,
                    open: kAlwaysCompleteAnimation,
                    time: _clock,
                    size: 64,
                    reduced: reduced,
                    ring: false,
                  ),
                ],
              ),
            ),
          )
        : null;

    final cardTile = _Tile(
      label: TodayCopy.yourCard,
      colour: AdColors.white,
      onTap: card == null ? widget.onMakeCard : widget.onOpenCard,
      title: TodayCopy.yourCard,
      sub: card == null ? TodayCopy.cardEmpty : 'Tap to see it. Works offline.',
      art: card == null
          ? const SizedBox(width: 120, height: 80)
          : Transform.rotate(
              angle: -.08,
              child: IgnorePointer(
                child: CardStage(
                  card: card,
                  name: widget.firstName,
                  kind: widget.kind,
                  time: _clock,
                  width: 132,
                  flipped: false,
                  enter: kAlwaysCompleteAnimation,
                  reduced: true,
                ),
              ),
            ),
    );

    final body = Container(
      decoration: const BoxDecoration(
        color: AdColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: const EdgeInsets.fromLTRB(AdSpace.side, 26, AdSpace.side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          rise(askBar, .25),
          const SizedBox(height: 12),
          rise(suggestions, .32),
          SizedBox(height: short ? 18 : 24),
          if (herTile != null) ...[rise(herTile, .4), const SizedBox(height: 12)],
          rise(cardTile, .48),
        ],
      ),
    );

    final bar = _Bar(
      time: _clock,
      reduced: reduced,
      bottomPad: math.max(10, mq.padding.bottom),
      onAsk: () => _show(_Sheet.ask),
      onTab: (i) => _show(_Sheet.soon, tab: TodayCopy.tabs[i]),
    );

    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: AdColors.paper)),
        SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              sky,
              Transform.translate(
                offset: const Offset(0, -30),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    body,
                    // the a sits on the horizon, at the sheet's edge
                    Positioned(
                      right: AdSpace.side - 4,
                      top: -GetStartedA.size.height * .62 + 4,
                      child: IgnorePointer(
                        child: rise(
                          Transform.scale(
                            scale: .62,
                            alignment: Alignment.topRight,
                            child: SizedBox.fromSize(
                              size: GetStartedA.size,
                              child: GetStartedA(time: _clock, mood: GsMood.happy, reduced: reduced),
                            ),
                          ),
                          .05,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 110 + mq.padding.bottom),
            ],
          ),
        ),
        Positioned(left: 0, right: 0, bottom: 0, child: bar),
        if (_open != _Sheet.none) ...[
          Positioned.fill(
            child: FadeTransition(
              opacity: _sheet,
              child: GestureDetector(
                onTap: _hide,
                child: const ColoredBox(color: AdColors.scrim),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
                CurvedAnimation(parent: _sheet, curve: const Cubic(.2, 1, .3, 1), reverseCurve: Curves.easeInCubic),
              ),
              child: _open == _Sheet.ask
                  ? AskSheet(time: _clock, firstAsk: _firstAsk, onClose: _hide)
                  : _SoonSheet(tab: _soonTab, bottomPad: math.max(20, mq.padding.bottom), onClose: _hide),
            ),
          ),
        ],
        Positioned.fill(child: TempleDoors(open: _doors)),
      ],
    );
  }
}

/// A bento tile: a soft colour, a title and a line on the left, a painting on the right; one tap opens it.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.colour,
    required this.title,
    required this.sub,
    required this.art,
    this.onTap,
  });
  final String label;
  final Color colour;
  final String title;
  final String sub;
  final Widget art;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$title. $sub',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: 140),
        padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
        decoration: BoxDecoration(
          color: colour,
          borderRadius: const BorderRadius.all(Radius.circular(26)),
          border: Border.all(color: AdColors.line, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: KpType.tileTitle),
                  const SizedBox(height: 6),
                  Text(sub, style: KpType.tileSub),
                ],
              ),
            ),
            const SizedBox(width: 10),
            art,
          ],
        ),
      ),
    ),
  );
}

/// The bar: Today, Discover, the Ask orb raised in the middle, Fam, Care.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.time,
    required this.reduced,
    required this.bottomPad,
    required this.onAsk,
    required this.onTab,
  });
  final ValueListenable<double> time;
  final bool reduced;
  final double bottomPad;
  final VoidCallback onAsk;
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    Widget tab(int i) => Expanded(
      child: Semantics(
        button: true,
        selected: i == 0,
        label: TodayCopy.tabs[i],
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: i == 0 ? null : () => onTab(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TabMark(index: i, on: i == 0),
                const SizedBox(height: 4),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Text(
                    TodayCopy.tabs[i],
                    style: KpType.tab.copyWith(color: i == 0 ? AdColors.ink : AdColors.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SizedBox(
      height: 76 + bottomPad + 18,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 76 + bottomPad,
            child: Container(
              padding: EdgeInsets.only(bottom: bottomPad),
              decoration: const BoxDecoration(
                color: AdColors.white,
                border: Border(top: BorderSide(color: AdColors.line, width: 1.5)),
              ),
              child: Row(
                children: [
                  tab(0),
                  tab(1),
                  const Expanded(child: SizedBox()),
                  tab(3),
                  tab(4),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Center(
              child: Semantics(
                button: true,
                label: 'Ask ApneDoctors',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAsk,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: AdColors.white, shape: BoxShape.circle),
                    child: AskOrb(time: time, size: 66, reduced: reduced),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A place that opens later: what it will hold, said honestly.
class _SoonSheet extends StatelessWidget {
  const _SoonSheet({required this.tab, required this.bottomPad, required this.onClose});
  final String tab;
  final double bottomPad;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(AdSpace.side, 20, AdSpace.side, bottomPad),
    decoration: const BoxDecoration(
      color: AdColors.paper,
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(TodayCopy.soonTitle(tab), style: KpType.sheetTitle)),
        const SizedBox(height: 10),
        Text(TodayCopy.soonWhy(tab), style: KpType.why),
        const SizedBox(height: 8),
        Center(
          child: TextLinkButton(label: TodayCopy.close, onTap: onClose),
        ),
      ],
    ),
  );
}
