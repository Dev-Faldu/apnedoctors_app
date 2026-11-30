import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand/living_a.dart' show AShape;
import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/kp_icons.dart' show ChevronMark;
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../account/account.dart' show accountReachProvider;
import '../card/card.dart';
import '../card/card_art.dart';
import '../get_started/get_started_a.dart';
import '../her/her.dart';
import '../her/her_art.dart';
import '../launch/launch_store.dart';
import '../parent/parent.dart' show openerProvider;
import '../space/space.dart' show SpaceKind;
import '../space/space_art.dart';
import 'ask_sheet.dart';
import 'aura.dart';
import 'today.dart';
import 'today_art.dart' show TabMark;

/// Today: the home everything lives in. The whole screen is her aura: big soft glows in India's colours for this part
/// of the day, drifting, with film grain and mirror-work sparkles. The greeting is the hero, thin "good evening" over a
/// huge "priya." with sparkles; the a beside it. Then home-screen widgets: Ask (the orb and a suggestion typing itself
/// out), her space (the day as a big number in its lotus), your card (a collectible), SOS. A floating ink bar holds the
/// places, the Ask orb raised in the middle. From setup, Today arrives through a rangoli drawn in light ([doors]).
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({
    super.key,
    required this.kind,
    this.firstName = '',
    this.teen = false,
    this.doors = false,
    this.alreadyHad = false,
    this.onOpenHer,
    this.onOpenCard,
    this.onMakeCard,
    this.onOpenYou,
  });

  final SpaceKind kind;
  final String firstName;
  final bool teen;

  /// Arriving from setup: the rangoli of light, then Today.
  final bool doors;

  /// Just signed in from Get started with a number that already had an account (GI-33): Today says so, once.
  final bool alreadyHad;
  final VoidCallback? onOpenHer;
  final VoidCallback? onOpenCard;
  final VoidCallback? onMakeCard;

  /// Your photo opens You (docs/product/specs/you.md).
  final VoidCallback? onOpenYou;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

enum _Sheet { none, ask, soon, sos, off }

class _TodayScreenState extends ConsumerState<TodayScreen> with TickerProviderStateMixin {
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((e) => _clock.value = e.inMicroseconds / 1e6);
  late final _entrance = AnimationController(vsync: this, duration: const Duration(milliseconds: 2900));
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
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
    // without the welcome in, the veil is never drawn, not even for a frame
    if (!widget.doors) _entrance.value = 1;
    _entrance.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() {});
    });
    Timer(Duration.zero, () {
      if (!mounted) return;
      if (_reduced) {
        _entrance.value = 1;
        _rise.value = 1;
        return;
      }
      if (widget.doors) {
        _entrance.forward();
        // the page rises inside the portal as it opens
        Timer(Duration(milliseconds: (AuraEntrance.opens * 2900).round() + 80), () {
          if (mounted) _rise.forward();
        });
        // a soft thump as the lotus's heart opens
        Timer(Duration(milliseconds: (AuraEntrance.opens * 2900).round()), () {
          if (mounted) HapticFeedback.mediumImpact();
        });
      } else {
        _entrance.value = 1;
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
    _entrance.dispose();
    _rise.dispose();
    _sheet.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _skipEntrance() {
    _entrance.value = 1;
    _rise.forward();
  }

  void _show(_Sheet s, {String? ask, String tab = 'Discover'}) {
    HapticFeedback.selectionClick();
    setState(() {
      _open = s;
      _firstAsk = ask;
      _soonTab = tab;
    });
    _reduced ? _sheet.value = 1 : _sheet.forward(from: 0);
  }

  /// Ask, unless the assistant is turned off in You: then a sheet says so, with Turn it on (YOU-08).
  void _ask([String? first]) {
    if (ref.read(launchStoreProvider).assistantOff) {
      _show(_Sheet.off, ask: first);
    } else {
      _show(_Sheet.ask, ask: first);
    }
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
    final short = mq.size.height < 700;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final room = width - 2 * AdSpace.side;
    final now = indiaNow(ref.read(todayClockProvider)());
    final phase = DayPhase.at(now.hour);
    final card = EmergencyCard.decode(ref.read(launchStoreProvider).emergencyCard);
    final nameLine = TodayCopy.nameLine(now.hour, widget.firstName);

    // each block rises in turn, a little later than the one before
    Widget rise(Widget child, double from) => AnimatedBuilder(
      animation: _rise,
      builder: (context, c) {
        final e = Curves.easeOutCubic.transform(((_rise.value - from) / (1 - from)).clamp(0.0, 1.0));
        return Opacity(
          opacity: e,
          child: Transform.translate(offset: Offset(0, (1 - e) * 34), child: c),
        );
      },
      child: child,
    );

    final top = Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            label: TodayCopy.date(now),
            excludeSemantics: true,
            child: Row(
              children: [
                _PhaseMark(phase: phase, colour: AdColors.marigold),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    TodayCopy.shortDate(now).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: KpType.sectionLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          container: true,
          button: true,
          label: TodayCopy.you,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onOpenYou == null ? _show(_Sheet.soon, tab: 'You') : widget.onOpenYou!(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AdColors.vermilion,
                shape: BoxShape.circle,
                border: Border.all(color: AdColors.white, width: 3),
                boxShadow: AdShadow.lift,
              ),
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: MediaQuery.withNoTextScaling(
                    child: Text(
                      (widget.firstName.trim().isEmpty ? 'a' : widget.firstName.trim()[0]).toUpperCase(),
                      style: KpType.tileTitle.copyWith(color: AdColors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    // one headline, like every page: the greeting, with the a in its seat beside it
    final helloLine = '${TodayCopy.hello(now.hour)},\n$nameLine';
    final h1 = HeadlineFit.fitted(KpType.h1(compact: short), helloLine, room - (bigText ? 0 : 92));
    final greeting = Semantics(
      container: true,
      header: true,
      label: '${TodayCopy.hello(now.hour)}, ${nameLine.replaceAll(RegExp(r'[.?]$'), '')}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: HeadlineFit.grow(h1, helloLine, room - (bigText ? 0 : 92)),
              child: CssParagraph(helloLine, style: h1),
            ),
          ),
          if (!bigText) ...[
            const SizedBox(width: 8),
            IgnorePointer(
              child: SizedBox(
                width: 84,
                height: 84 * GetStartedA.size.height / GetStartedA.size.width,
                child: FittedBox(
                  child: GetStartedA(time: _clock, mood: GsMood.happy, reduced: reduced),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final ask = _AskWidget(time: _clock, reduced: reduced, onOpen: () => _ask(), onSuggest: (s) => _ask(s));

    final her = widget.kind == SpaceKind.her;
    final cardWidget = _CardWidget(
      card: card,
      name: widget.firstName,
      kind: widget.kind,
      time: _clock,
      tall: false,
      onTap: card == null ? widget.onMakeCard : widget.onOpenCard,
    );
    final first = her ? _HerWidget(rhythm: _her, time: _clock, reduced: reduced, onTap: widget.onOpenHer) : cardWidget;
    final second = her ? cardWidget : _ReportWidget(onTap: () => _ask(TodayCopy.suggestions[2]));
    final tileH = short ? 160.0 : 178.0;
    final pair = bigText
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: tileH, child: first),
              const SizedBox(height: 12),
              SizedBox(height: tileH, child: second),
            ],
          )
        : SizedBox(
            height: tileH,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: first),
                const SizedBox(width: 12),
                Expanded(child: second),
              ],
            ),
          );
    final forYou = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(child: Text(TodayCopy.forYou, style: KpType.sectionLabel)),
        const SizedBox(height: 10),
        pair,
        const SizedBox(height: 12),
        _SosWidget(onTap: () => _show(_Sheet.sos)),
      ],
    );

    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: AdColors.paper)),
        ListView(
          padding: EdgeInsets.fromLTRB(
            AdSpace.side,
            mq.padding.top + 12,
            AdSpace.side,
            112 + math.max(12.0, mq.padding.bottom),
          ),
          children: [
            rise(top, 0),
            _Notes(dark: false, alreadyHad: widget.alreadyHad, offline: ref.watch(accountReachProvider) == false),
            SizedBox(height: short ? 14 : 22),
            rise(greeting, .08),
            SizedBox(height: short ? 16 : 22),
            rise(ask, .2),
            SizedBox(height: short ? 18 : 24),
            rise(forYou, .32),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: math.max(12, mq.padding.bottom),
          child: rise(
            _Bar(
              time: _clock,
              reduced: reduced,
              onAsk: () => _ask(),
              onTab: (i) => _show(_Sheet.soon, tab: TodayCopy.tabs[i]),
            ),
            .4,
          ),
        ),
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
              child: switch (_open) {
                _Sheet.ask => AskSheet(time: _clock, firstAsk: _firstAsk, onClose: _hide),
                _Sheet.sos => _SosSheet(
                  teen: widget.teen,
                  bottomPad: math.max(20, mq.padding.bottom),
                  onCall: (n) => ref.read(openerProvider)(Uri(scheme: 'tel', path: n)),
                  onCard: card == null
                      ? null
                      : () {
                          _hide();
                          widget.onOpenCard?.call();
                        },
                  onClose: _hide,
                ),
                _Sheet.off => _OffSheet(
                  bottomPad: math.max(20, mq.padding.bottom),
                  onTurnOn: () async {
                    await ref.read(launchStoreProvider).setAssistantOff(false);
                    if (mounted) _show(_Sheet.ask, ask: _firstAsk);
                  },
                  onClose: _hide,
                ),
                _ => _SoonSheet(tab: _soonTab, bottomPad: math.max(20, mq.padding.bottom), onClose: _hide),
              },
            ),
          ),
        ],
        if (widget.doors && !reduced && !_entrance.isCompleted)
          Positioned.fill(
            child: AuraEntrance(progress: _entrance, phase: phase, onSkip: _skipEntrance),
          ),
      ],
    );
  }
}

/// A home-screen widget: rounded, its own colour, one tap opens it.
class _Widget extends StatelessWidget {
  const _Widget({required this.label, required this.colour, required this.child, this.onTap});

  /// What a screen reader says for the whole tile; null when the tile holds buttons of its own.
  final String? label;
  final Color colour;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: label != null,
    label: label,
    excludeSemantics: label != null,
    container: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colour,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
        ),
        child: child,
      ),
    ),
  );
}

/// Ask: the one ink object on the page. What people really ask typing itself out, a line that SOS always works, and
/// the vermilion Ask button with the a; under it, three suggestions as white chips, swipe for more.
class _AskWidget extends StatelessWidget {
  const _AskWidget({required this.time, required this.reduced, required this.onOpen, required this.onSuggest});
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback onOpen;
  final ValueChanged<String> onSuggest;

  Widget _chip(String s) => Semantics(
    button: true,
    label: s,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onSuggest(s);
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          border: Border.all(color: AdColors.line),
          boxShadow: AdShadow.lift,
        ),
        child: Center(widthFactor: 1, child: Text(s, style: KpType.chipText.copyWith(fontSize: 15))),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        button: true,
        label: TodayCopy.askHint,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            HapticFeedback.selectionClick();
            onOpen();
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
            decoration: const BoxDecoration(
              color: AdColors.ink,
              borderRadius: BorderRadius.all(Radius.circular(26)),
              boxShadow: AdShadow.deep,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          TodayCopy.askLabel,
                          maxLines: 1,
                          style: KpType.sectionLabel.copyWith(color: AdColors.haldi),
                        ),
                      ),
                      const SizedBox(height: 6),
                      _Typing(time: time, reduced: reduced),
                      const SizedBox(height: 4),
                      Text(TodayCopy.askHelp, style: KpType.help.copyWith(fontSize: 15, color: AdColors.paperDim)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const _AskButton(size: 56),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      // the suggestions on one line; swipe for more
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (final (i, s) in TodayCopy.suggestions.indexed) ...[if (i > 0) const SizedBox(width: 8), _chip(s)],
          ],
        ),
      ),
    ],
  );
}

/// The Ask button: vermilion, the a in paper inside it. In the bar it wears a paper ring and rises above it.
class _AskButton extends StatelessWidget {
  const _AskButton({required this.size, this.ring = false});
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AdColors.vermilion,
      shape: BoxShape.circle,
      border: ring ? Border.all(color: AdColors.paper, width: 4) : null,
      boxShadow: ring ? AdShadow.lift : null,
    ),
    alignment: Alignment.center,
    child: CustomPaint(
      size: Size(size * .5, size * .5 * AShape.bounds.height / AShape.bounds.width),
      painter: _PaperA(),
    ),
  );
}

class _PaperA extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / AShape.bounds.width;
    canvas
      ..scale(k)
      ..translate(-AShape.bounds.left, -AShape.bounds.top);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AShape.stroke
      ..strokeCap = StrokeCap.round
      ..color = AdColors.paper;
    canvas
      ..drawCircle(Offset.zero, AShape.bowlRadius, stroke)
      ..drawPath(AShape.stem, stroke)
      ..drawCircle(const Offset(-AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.paper)
      ..drawCircle(const Offset(AShape.eyeDx, AShape.eyeY), AShape.eyeRadius, Paint()..color = AdColors.paper);
  }

  @override
  bool shouldRepaint(_PaperA old) => false;
}

/// What people really ask, typing itself out with a caret, holding, then the next. Two lines are kept for it, so
/// nothing below ever moves.
class _Typing extends StatelessWidget {
  const _Typing({required this.time, required this.reduced});
  final ValueListenable<double> time;
  final bool reduced;

  static const _each = 4.6;

  @override
  Widget build(BuildContext context) {
    final style = KpType.typed.copyWith(color: AdColors.paper);
    // an example, said again in the button's label, so it grows only a little with large text and never breaks a word
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Stack(
        children: [
          Opacity(opacity: 0, child: Text('M\nM', maxLines: 2, style: style)),
          AnimatedBuilder(
            animation: time,
            builder: (context, _) {
              final all = TodayCopy.typedExamples;
              final t = reduced ? 0.0 : time.value;
              final text = all[(t / _each).floor() % all.length];
              final shown = reduced ? text.length : ((t % _each) * 20).floor().clamp(0, text.length);
              final caret = !reduced && (t * 2.2).floor().isEven;
              return Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: text.substring(0, shown)),
                    TextSpan(
                      text: '|',
                      style: TextStyle(color: AdColors.haldi.withValues(alpha: caret ? 1 : 0)),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.clip,
                style: style,
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Her space as a widget: her day as a big number, her lotus in its alpana ring, on a blush glow.
class _HerWidget extends StatelessWidget {
  const _HerWidget({required this.rhythm, required this.time, required this.reduced, this.onTap});
  final HerRhythm? rhythm;
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = rhythm;
    final line = r == null
        ? 'Only you can open it.'
        : switch (r.mode) {
            HerMode.onPeriod => 'Be gentle.',
            HerMode.between when r.strongDays => 'Your strong days.',
            HerMode.between => 'Your rhythm.',
            _ => 'Your lotus is waiting.',
          };
    final day = r?.day;
    return _Widget(
      label: day == null ? 'her space. $line' : 'her space. Day $day. $line',
      colour: AdColors.white,
      onTap: onTap,
      child: Stack(
        children: [
          Positioned(
            left: 16,
            top: 16,
            child: Text('HER SPACE', style: KpType.sectionLabel.copyWith(color: AdColors.raniText)),
          ),
          Positioned(
            right: 6,
            top: 28,
            child: SizedBox.square(
              dimension: 78,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (r != null)
                    CycleRing(rhythm: r, open: kAlwaysCompleteAnimation, time: time, size: 78, reduced: reduced),
                  SpaceSymbol(
                    kind: SpaceKind.her,
                    open: kAlwaysCompleteAnimation,
                    time: time,
                    size: 40,
                    reduced: reduced,
                    ring: false,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 14,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (day != null)
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text('day $day', style: KpType.tileTitle.copyWith(fontSize: 32, letterSpacing: -1)),
                  ),
                Text(line, style: KpType.widgetLine, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Your card as a widget: the collectible itself, whole and tilted, its foil catching the light. In a tall tile its
/// back peeks out behind it, like a card just pulled from a pack.
class _CardWidget extends StatelessWidget {
  const _CardWidget({
    required this.card,
    required this.name,
    required this.kind,
    required this.time,
    required this.tall,
    this.onTap,
  });
  final EmergencyCard? card;
  final String name;
  final SpaceKind kind;
  final ValueListenable<double> time;
  final bool tall;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = card;
    return _Widget(
      label: c == null ? 'your card. ${TodayCopy.cardEmpty}' : 'your card. Tap to see it. Works offline.',
      colour: AdColors.white,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) {
          final room = box.maxHeight - (tall ? 64 : 48);
          final w = math.min(box.maxWidth * (tall ? .84 : .78), room * (tall ? 1.25 : 1.5));
          final h = CardStage.heightFor(w);
          // the pair of cards (back above, front below) sits in the middle of the room under the label
          final stackTop = math.max(44.0, 36 + (box.maxHeight - 36 - h * 1.5) / 2);
          Widget face({required bool back, required double angle}) => Transform.rotate(
            angle: angle,
            child: IgnorePointer(
              child: CardStage(
                card: c!,
                name: name,
                kind: kind,
                time: time,
                width: w,
                flipped: back,
                enter: kAlwaysCompleteAnimation,
                reduced: true,
              ),
            ),
          );
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(left: 16, top: 16, right: 16, child: Text('YOUR CARD', style: KpType.sectionLabel)),
              if (c == null)
                Positioned(left: 16, right: 16, bottom: 16, child: Text(TodayCopy.cardEmpty, style: KpType.widgetLine))
              else ...[
                if (tall)
                  Positioned(left: (box.maxWidth - w) / 2 + 10, top: stackTop, child: face(back: true, angle: .14)),
                Positioned(
                  left: (box.maxWidth - w) / 2 - (tall ? 4 : 0),
                  top: tall ? stackTop + h * .5 : box.maxHeight - h - 8,
                  child: face(back: false, angle: tall ? -.1 : -.12),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// SOS: a vermilion card across the page, the word big, the numbers beside it. Always there.
class _SosWidget extends StatelessWidget {
  const _SosWidget({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Widget(
    label: '${TodayCopy.sos}. ${TodayCopy.sosLine}',
    colour: AdColors.vermilion,
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 18, 12),
        child: Row(
          children: [
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(TodayCopy.sos, style: KpType.tileTitle.copyWith(fontSize: 30, color: AdColors.white)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                '${TodayCopy.sosLine}\n${TodayCopy.sosNumbers}',
                style: KpType.widgetLine.copyWith(fontWeight: FontWeight.w500, color: AdColors.white),
              ),
            ),
            const ChevronMark(color: AdColors.white),
          ],
        ),
      ),
    ),
  );
}

/// Explain a report, as a widget (his Today): a painted report with a sparkle, ask what it means.
class _ReportWidget extends StatelessWidget {
  const _ReportWidget({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Widget(
    label: '${TodayCopy.report}. ${TodayCopy.reportLine}',
    colour: AdColors.white,
    onTap: onTap,
    child: Stack(
      children: [
        const Positioned(
          right: 12,
          top: 12,
          child: SizedBox(width: 44, height: 52, child: CustomPaint(painter: _ReportPainter())),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('REPORT', style: KpType.widgetLabel),
              Text(TodayCopy.reportLine, style: KpType.widgetLine),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A report sheet: paper with an ink outline heavier on one side, a few lines, and a sparkle on its corner.
class _ReportPainter extends CustomPainter {
  const _ReportPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(2, 6, size.width - 12, size.height - 8), const Radius.circular(6));
    canvas.drawRRect(r.shift(const Offset(3, 3)), Paint()..color = AdColors.ink);
    canvas.drawRRect(r, Paint()..color = AdColors.paper);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AdColors.ink,
    );
    final line = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = AdColors.ink;
    for (final (y, w) in [(16.0, .7), (24.0, .5), (32.0, .62)]) {
      canvas.drawLine(Offset(9, y), Offset(9 + (size.width - 26) * w, y), line);
    }
    canvas.drawLine(const Offset(9, 40), Offset(size.width * .42, 40), line..color = AdColors.vermilion);
    paintSparkle(canvas, Offset(size.width - 8, 8), 7, AdColors.vermilion);
  }

  @override
  bool shouldRepaint(_ReportPainter old) => false;
}

/// The part of the day as a tiny drawn mark in the date chip: a rising sun, the sun, a setting sun, the moon.
class _PhaseMark extends StatelessWidget {
  const _PhaseMark({required this.phase, required this.colour});
  final DayPhase phase;
  final Color colour;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: 18, child: CustomPaint(painter: _PhasePainter(phase, colour)));
}

class _PhasePainter extends CustomPainter {
  const _PhasePainter(this.phase, this.colour);
  final DayPhase phase;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final fill = Paint()..color = colour;
    if (phase == DayPhase.night) {
      final moon = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: 7)),
        Path()..addOval(Rect.fromCircle(center: c + const Offset(4, -3), radius: 6)),
      );
      canvas.drawPath(moon, fill);
      return;
    }
    final low = phase != DayPhase.day;
    final sun = low ? c + const Offset(0, 3) : c;
    canvas.drawCircle(sun, 4.2, fill);
    final ray = Paint()
      ..color = colour
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      if (low && math.sin(a) > .1) continue;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(sun + d * 6.4, sun + d * 8.4, ray);
    }
    if (low) canvas.drawLine(Offset(1, sun.dy + 1), Offset(size.width - 1, sun.dy + 1), ray);
  }

  @override
  bool shouldRepaint(_PhasePainter old) => old.phase != phase || old.colour != colour;
}

/// The floating bar: an ink pill with the places, the Ask orb raised in the middle.
class _Bar extends StatelessWidget {
  const _Bar({required this.time, required this.reduced, required this.onAsk, required this.onTab});
  final ValueListenable<double> time;
  final bool reduced;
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
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ColorFiltered(
                  colorFilter: ColorFilter.mode(i == 0 ? AdColors.haldi : AdColors.paperDim, BlendMode.srcIn),
                  child: TabMark(index: i, on: i == 0),
                ),
                const SizedBox(height: 3),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  // a word never breaks: on a narrow phone at large text it shrinks a little instead
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      TodayCopy.tabs[i],
                      maxLines: 1,
                      style: KpType.tab.copyWith(color: i == 0 ? AdColors.haldi : AdColors.paperDim),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SizedBox(
      height: 88,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 68,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(
                color: AdColors.ink,
                borderRadius: BorderRadius.all(Radius.circular(34)),
                boxShadow: AdShadow.deep,
              ),
              child: Row(children: [tab(0), tab(1), const SizedBox(width: 76), tab(3), tab(4)]),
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
                  child: const Padding(padding: EdgeInsets.only(top: 6), child: _AskButton(size: 66, ring: true)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// SOS: the numbers that help right now, one tap each; her card to show a helper.
class _SosSheet extends StatelessWidget {
  const _SosSheet({
    required this.teen,
    required this.bottomPad,
    required this.onCall,
    required this.onClose,
    this.onCard,
  });
  final bool teen;
  final double bottomPad;
  final ValueChanged<String> onCall;
  final VoidCallback? onCard;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final lines = [
      ('112', 'Emergency', 'Police, ambulance, fire.'),
      ('108', 'Ambulance', 'Free, in most states.'),
      if (teen) ('1098', 'Childline', 'If anyone hurts or scares you.'),
      ('14416', 'Tele-MANAS', 'Someone to talk to when it’s too much.'),
    ];
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
      decoration: const BoxDecoration(
        color: AdColors.paper,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AdSpace.side, 22, AdSpace.side, bottomPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(TodayCopy.sosTitle, style: KpType.sheetTitle)),
            const SizedBox(height: 8),
            Text(TodayCopy.sosWhy, style: KpType.why),
            const SizedBox(height: 14),
            for (final (n, name, why) in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  button: true,
                  label: 'Call $name, ${n.split('').join(' ')}. $why',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.heavyImpact();
                      onCall(n);
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
                      decoration: BoxDecoration(
                        color: n == '112' ? AdColors.vermilion : AdColors.white,
                        borderRadius: const BorderRadius.all(Radius.circular(22)),
                        border: Border.all(color: n == '112' ? AdColors.vermilion : AdColors.line, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n,
                                  style: KpType.helpline.copyWith(
                                    color: n == '112' ? AdColors.white : AdColors.vermilion,
                                  ),
                                ),
                                Text(
                                  '$name · $why',
                                  style: KpType.help.copyWith(color: n == '112' ? AdColors.white : AdColors.muted),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: n == '112' ? AdColors.white : AdColors.vermilion,
                              shape: BoxShape.circle,
                            ),
                            child: CallMark(color: n == '112' ? AdColors.vermilion : AdColors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (onCard != null)
              Center(
                child: TextLinkButton(label: TodayCopy.showCard, onTap: onCard!),
              ),
            Center(
              child: TextLinkButton(label: TodayCopy.close, onTap: onClose),
            ),
          ],
        ),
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
    padding: EdgeInsets.fromLTRB(AdSpace.side, 22, AdSpace.side, bottomPad),
    decoration: const BoxDecoration(
      color: AdColors.paper,
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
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

/// Lines under the date on Today: "You already had an account, so we signed you in." for a few seconds after
/// signing in that way (GI-33), and, while the account can't be reached, that Today shows what this phone saved
/// (GI-11). Glass pills on the aura; screen readers hear each once.
class _Notes extends StatefulWidget {
  const _Notes({required this.dark, required this.alreadyHad, required this.offline});
  final bool dark;
  final bool alreadyHad;
  final bool offline;

  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  late bool _hello = widget.alreadyHad;
  Timer? _bye;

  @override
  void initState() {
    super.initState();
    if (_hello) {
      _bye = Timer(const Duration(milliseconds: 5200), () {
        if (mounted) setState(() => _hello = false);
      });
    }
  }

  @override
  void dispose() {
    _bye?.cancel();
    super.dispose();
  }

  Widget _pill(String text, Widget mark) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
        decoration: BoxDecoration(
          color: widget.dark ? AdColors.white.withValues(alpha: .14) : AdColors.white.withValues(alpha: .72),
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          border: Border.all(color: AdColors.white.withValues(alpha: widget.dark ? .22 : .9)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: mark),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: KpType.help.copyWith(color: widget.dark ? AdColors.white : AdColors.ink)),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colour = widget.dark ? AdColors.zari : AdColors.vermilion;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hello)
          _pill(
            TodayCopy.alreadyHad,
            SizedBox.square(dimension: 18, child: CustomPaint(painter: _TickPainter(colour))),
          ),
        if (widget.offline)
          _pill(TodayCopy.offline, SizedBox.square(dimension: 18, child: CustomPaint(painter: _CloudPainter(colour)))),
      ],
    );
    // reduced motion: the lines are simply there or not (an AnimatedSize of zero length can't settle mid-layout)
    if (reduced) return column;
    return AnimatedSize(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: column,
    );
  }
}

/// A drawn tick.
class _TickPainter extends CustomPainter {
  const _TickPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width * .18, size.height * .52)
        ..lineTo(size.width * .42, size.height * .76)
        ..lineTo(size.width * .84, size.height * .28),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = colour,
    );
  }

  @override
  bool shouldRepaint(_TickPainter old) => old.colour != colour;
}

/// A drawn cloud with a slash: no connection.
class _CloudPainter extends CustomPainter {
  const _CloudPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colour;
    canvas
      ..drawPath(
        Path()
          ..moveTo(w * .26, h * .74)
          ..quadraticBezierTo(w * .02, h * .72, w * .1, h * .5)
          ..quadraticBezierTo(w * .16, h * .32, w * .36, h * .36)
          ..quadraticBezierTo(w * .46, h * .12, w * .66, h * .24)
          ..quadraticBezierTo(w * .8, h * .3, w * .8, h * .44)
          ..quadraticBezierTo(w * .98, h * .5, w * .9, h * .68)
          ..quadraticBezierTo(w * .84, h * .76, w * .74, h * .74),
        stroke,
      )
      ..drawLine(Offset(w * .2, h * .9), Offset(w * .82, h * .1), stroke);
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.colour != colour;
}

/// The assistant is off (turned off in You): it says so plainly, with Turn it on. SOS works either way (YOU-08).
class _OffSheet extends StatelessWidget {
  const _OffSheet({required this.bottomPad, required this.onTurnOn, required this.onClose});
  final double bottomPad;
  final VoidCallback onTurnOn;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(AdSpace.side, 22, AdSpace.side, bottomPad),
    decoration: const BoxDecoration(
      color: AdColors.paper,
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(TodayCopy.offTitle, style: KpType.sheetTitle)),
        const SizedBox(height: 10),
        Text(TodayCopy.offWhy, style: KpType.why),
        const SizedBox(height: 16),
        PrimaryButton(label: TodayCopy.turnOn, onPressed: onTurnOn),
        TextLinkButton(label: TodayCopy.close, onTap: onClose),
      ],
    ),
  );
}
