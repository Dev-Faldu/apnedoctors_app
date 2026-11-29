import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/headline_fit.dart';
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../account/account.dart' show accountReachProvider, rememberedProvider;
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
    this.onSignOut,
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

  /// Sign out on this phone; true also forgets the account here (GI-50, GI-52).
  final ValueChanged<bool>? onSignOut;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

enum _Sheet { none, ask, soon, sos, you }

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
    final dark = darkAura(phase);
    final onAura = dark ? AdColors.white : AdColors.ink;
    final card = EmergencyCard.decode(ref.read(launchStoreProvider).emergencyCard);
    final nameLine = TodayCopy.nameLine(now.hour, widget.firstName);
    final nameStyle = HeadlineFit.fitted(KpType.helloName, nameLine, room - (bigText ? 0 : 80));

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
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              container: true,
              label: TodayCopy.date(now),
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                decoration: BoxDecoration(
                  color: AdColors.white.withValues(alpha: dark ? .14 : .62),
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                  border: Border.all(color: AdColors.white.withValues(alpha: dark ? .22 : .9)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PhaseMark(phase: phase, colour: dark ? AdColors.zari : AdColors.vermilion),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        TodayCopy.shortDate(now),
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: KpType.chipText.copyWith(color: onAura),
                      ),
                    ),
                  ],
                ),
              ),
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
            onTap: () => _show(_Sheet.you),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AdColors.vermilion,
                shape: BoxShape.circle,
                border: Border.all(color: AdColors.white, width: 2.5),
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

    final greeting = Semantics(
      container: true,
      header: true,
      label: '${TodayCopy.hello(now.hour)}, ${nameLine.replaceAll(RegExp(r'[.?]$'), '')}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(TodayCopy.hello(now.hour), style: KpType.helloThin.copyWith(color: onAura)),
                const SizedBox(height: 2),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: Sparkles(
                        time: _clock,
                        colour: dark ? AdColors.zari : AdColors.vermilion,
                        reduced: reduced,
                      ),
                    ),
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: HeadlineFit.grow(nameStyle, nameLine, room),
                      child: Text(nameLine, style: nameStyle.copyWith(color: onAura)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!bigText)
            IgnorePointer(
              child: _ASticker(time: _clock, reduced: reduced),
            ),
        ],
      ),
    );

    final ask = _AskWidget(
      time: _clock,
      reduced: reduced,
      onOpen: () => _show(_Sheet.ask),
      onSuggest: (s) => _show(_Sheet.ask, ask: s),
    );

    final her = widget.kind == SpaceKind.her;
    final cardWidget = _CardWidget(
      card: card,
      name: widget.firstName,
      kind: widget.kind,
      time: _clock,
      tall: !her,
      onTap: card == null ? widget.onMakeCard : widget.onOpenCard,
    );
    final sos = _SosWidget(time: _clock, reduced: reduced, onTap: () => _show(_Sheet.sos));
    final tall = her ? _HerWidget(rhythm: _her, time: _clock, reduced: reduced, onTap: widget.onOpenHer) : cardWidget;
    final small1 = her ? cardWidget : sos;
    final small2 = her ? sos : _ReportWidget(onTap: () => _show(_Sheet.ask, ask: TodayCopy.suggestions[2]));

    final bentoH = short ? 228.0 : 252.0;
    final bento = bigText
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: bentoH, child: tall),
              const SizedBox(height: 12),
              SizedBox(height: 150, child: small1),
              const SizedBox(height: 12),
              SizedBox(height: 150, child: small2),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 11, child: tall),
              const SizedBox(width: 12),
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: small1),
                    const SizedBox(height: 12),
                    Expanded(child: small2),
                  ],
                ),
              ),
            ],
          );

    return Stack(
      children: [
        Positioned.fill(
          child: AuraField(phase: phase, time: _clock, reduced: reduced),
        ),
        // the bento grows into the room left above the bar (up to a point), so a tall phone has no empty band
        CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(AdSpace.side, mq.padding.top + 12, AdSpace.side, 0),
              sliver: SliverList.list(
                children: [
                  rise(top, 0),
                  _Notes(dark: dark, alreadyHad: widget.alreadyHad, offline: ref.watch(accountReachProvider) == false),
                  SizedBox(height: short ? 26 : 44),
                  rise(greeting, .08),
                  SizedBox(height: short ? 22 : 30),
                  rise(ask, .2),
                  const SizedBox(height: 14),
                ],
              ),
            ),
            // what's left of the screen above the bar, whatever the text size made of the parts above
            SliverLayoutBuilder(
              builder: (context, c) {
                final bottom = 112.0 + math.max(12.0, mq.padding.bottom);
                final room = c.viewportMainAxisExtent - c.precedingScrollExtent - bottom;
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, 0, AdSpace.side, bottom),
                  sliver: SliverToBoxAdapter(
                    child: bigText
                        ? rise(bento, .32)
                        : SizedBox(height: room.clamp(bentoH, 320.0).toDouble(), child: rise(bento, .32)),
                  ),
                );
              },
            ),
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
              onAsk: () => _show(_Sheet.ask),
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
                _Sheet.you => _YouSheet(
                  firstName: widget.firstName,
                  masked: ref.read(rememberedProvider)?.masked,
                  bottomPad: math.max(20, mq.padding.bottom),
                  onSignOut: widget.onSignOut == null
                      ? null
                      : (forget) {
                          HapticFeedback.mediumImpact();
                          widget.onSignOut!(forget);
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
          borderRadius: const BorderRadius.all(Radius.circular(30)),
          boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: child,
      ),
    ),
  );
}

/// Ask: a card of dark glass over the aura. The orb, what people really ask typing itself out (and a round arrow to
/// start), then three suggestions as chips, each with its own folk-colour dot.
class _AskWidget extends StatelessWidget {
  const _AskWidget({required this.time, required this.reduced, required this.onOpen, required this.onSuggest});
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback onOpen;
  final ValueChanged<String> onSuggest;

  static const _dots = [AdColors.rani, AdColors.haldi, AdColors.green];

  Widget _chip(int i, String s) => Semantics(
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
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AdColors.white.withValues(alpha: .08),
          borderRadius: const BorderRadius.all(Radius.circular(24)),
          border: Border.all(color: AdColors.white.withValues(alpha: .16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: _dots[i % 3], shape: BoxShape.circle),
                  child: const SizedBox.square(dimension: 8),
                ),
                const SizedBox(width: 8),
                Text(s, style: KpType.chipText.copyWith(color: AdColors.paper)),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GlowEdge(time: time, reduced: reduced),
    child: ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(30)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          decoration: const BoxDecoration(
            color: AdColors.glassInk,
            borderRadius: BorderRadius.all(Radius.circular(30)),
          ),
          child: Column(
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
                  child: Row(
                    children: [
                      AuraOrb(time: time, size: 56, reduced: reduced),
                      const SizedBox(width: 12),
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
                                style: KpType.widgetLabel.copyWith(color: AdColors.zari),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _Typing(time: time, reduced: reduced),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const _GoMark(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // the suggestions on one line; swipe for more
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (final (i, s) in TodayCopy.suggestions.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      _chip(i, s),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The AI's light round the Ask card: an edge of folk colours (vermilion, rani, jamun, haldi) that slowly travels
/// round, with a soft glow spilling outwards onto the aura. Still with reduced motion.
class _GlowEdge extends CustomPainter {
  _GlowEdge({required this.time, required this.reduced}) : super(repaint: reduced ? null : time);
  final ValueListenable<double> time;
  final bool reduced;

  @override
  void paint(Canvas canvas, Size size) {
    final t = reduced ? 0.0 : time.value;
    final rect = Offset.zero & size;
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(30));
    final shader = SweepGradient(
      colors: const [AdColors.vermilion, AdColors.rani, AdColors.cardIndigo, AdColors.haldi, AdColors.vermilion],
      transform: GradientRotation(t * .7),
    ).createShader(rect);
    canvas.drawRRect(
      r.shift(const Offset(0, 8)),
      Paint()
        ..color = AdColors.stickerShadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawRRect(
      r.inflate(2),
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(
      r.deflate(.75),
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_GlowEdge old) => old.reduced != reduced;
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
                      style: TextStyle(color: AdColors.zari.withValues(alpha: caret ? 1 : 0)),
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

/// A round paper button with an arrow up and to the right: tap to start asking.
class _GoMark extends StatelessWidget {
  const _GoMark();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: AdColors.paper, shape: BoxShape.circle),
    child: SizedBox.square(dimension: 44, child: CustomPaint(painter: _ArrowPainter(AdColors.ink))),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(c + const Offset(-6, 6), c + const Offset(6, -6), paint);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 4, c.dy - 6)
        ..lineTo(c.dx + 6, c.dy - 6)
        ..lineTo(c.dx + 6, c.dy + 4),
      paint,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.colour != colour;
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
      colour: AdColors.herBlush,
      onTap: onTap,
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [AdColors.rani.withValues(alpha: .38), AdColors.rani.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          Positioned(
            right: 4,
            top: 4,
            child: SizedBox.square(
              dimension: 112,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (r != null)
                    CycleRing(rhythm: r, open: kAlwaysCompleteAnimation, time: time, size: 112, reduced: reduced),
                  SpaceSymbol(
                    kind: SpaceKind.her,
                    open: kAlwaysCompleteAnimation,
                    time: time,
                    size: 60,
                    reduced: reduced,
                    ring: false,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 14,
            bottom: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('HER SPACE', style: KpType.widgetLabel.copyWith(color: AdColors.errorText)),
                if (day != null)
                  MediaQuery.withNoTextScaling(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$day', style: KpType.widgetNumber),
                        const SizedBox(width: 6),
                        Text('DAY', style: KpType.widgetLabel),
                      ],
                    ),
                  )
                else
                  const SizedBox(height: 8),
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
              Positioned(
                left: 16,
                top: 16,
                right: 16,
                child: Text('YOUR CARD', style: KpType.widgetLabel.copyWith(color: AdColors.muted)),
              ),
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

/// SOS as a widget: vermilion, the word big, a pulse ring breathing out from its corner.
class _SosWidget extends StatelessWidget {
  const _SosWidget({required this.time, required this.reduced, required this.onTap});
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Widget(
    label: '${TodayCopy.sos}. ${TodayCopy.sosLine}',
    colour: AdColors.vermilion,
    onTap: onTap,
    child: Stack(
      children: [
        Positioned(
          right: -24,
          top: -24,
          child: AnimatedBuilder(
            animation: time,
            builder: (context, _) {
              final k = reduced ? .5 : (time.value / 1.8) % 1;
              return Container(
                width: 70 + 34 * k,
                height: 70 + 34 * k,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AdColors.white.withValues(alpha: .55 * (1 - k)), width: 3),
                ),
              );
            },
          ),
        ),
        Positioned(
          left: 14,
          bottom: 12,
          right: 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(TodayCopy.sos, style: KpType.helloName.copyWith(fontSize: 38, color: AdColors.white)),
              ),
              Text(TodayCopy.sosLine, style: KpType.chipText.copyWith(color: AdColors.white)),
            ],
          ),
        ),
      ],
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
    colour: AdColors.haldi,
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

/// The a as a die-cut sticker beside her name: paper, a thick white edge, a soft shadow, a little tilt. It reads on
/// every aura, morning or night, and the a inside is alive.
class _ASticker extends StatelessWidget {
  const _ASticker({required this.time, required this.reduced});
  final ValueListenable<double> time;
  final bool reduced;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.14,
    child: Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: AdColors.paper,
        shape: BoxShape.circle,
        border: Border.all(color: AdColors.white, width: 4),
        boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: ClipOval(
        child: OverflowBox(
          maxWidth: GetStartedA.size.width,
          maxHeight: GetStartedA.size.height,
          child: Transform.scale(
            scale: .52,
            child: GetStartedA(time: time, mood: GsMood.happy, reduced: reduced),
          ),
        ),
      ),
    ),
  );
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
                  colorFilter: ColorFilter.mode(i == 0 ? AdColors.zari : AdColors.paper, BlendMode.srcIn),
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
                      style: KpType.tab.copyWith(color: i == 0 ? AdColors.zari : AdColors.paper.withValues(alpha: .75)),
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
              decoration: BoxDecoration(
                color: AdColors.glassInk,
                borderRadius: const BorderRadius.all(Radius.circular(34)),
                border: Border.all(color: AdColors.white.withValues(alpha: .12)),
                boxShadow: const [BoxShadow(color: AdColors.cardShade, blurRadius: 24, offset: Offset(0, 10))],
              ),
              child: Row(children: [tab(0), tab(1), const SizedBox(width: 84), tab(3), tab(4)]),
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
                  child: AuraOrb(time: time, size: 80, reduced: reduced),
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

/// You: who is signed in on this phone (the initial, the name, the masked number), what You will hold, and signing
/// out (GI-50) or signing out and forgetting this account here (GI-52).
class _YouSheet extends StatelessWidget {
  const _YouSheet({
    required this.firstName,
    required this.masked,
    required this.bottomPad,
    required this.onSignOut,
    required this.onClose,
  });
  final String firstName;
  final String? masked;
  final double bottomPad;
  final ValueChanged<bool>? onSignOut;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final first = firstName.trim();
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
            Semantics(header: true, child: Text(TodayCopy.youTitle, style: KpType.sheetTitle)),
            const SizedBox(height: 14),
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AdColors.vermilion,
                    shape: BoxShape.circle,
                    border: Border.all(color: AdColors.white, width: 2.5),
                  ),
                  child: SizedBox.square(
                    dimension: 52,
                    child: Center(
                      child: MediaQuery.withNoTextScaling(
                        child: Text(
                          (first.isEmpty ? 'a' : first[0]).toUpperCase(),
                          style: KpType.tileTitle.copyWith(color: AdColors.white),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (first.isNotEmpty) Text(first, style: KpType.cardTitle),
                      if (masked != null) Text(masked!, style: KpType.rowTitle.copyWith(color: AdColors.body)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(TodayCopy.youLater, style: KpType.why),
            const SizedBox(height: 18),
            if (onSignOut != null) ...[
              PrimaryButton(label: TodayCopy.signOut, tone: ButtonTone.ink, onPressed: () => onSignOut!(false)),
              const SizedBox(height: 8),
              Text(TodayCopy.signOutWhy, style: KpType.help, textAlign: TextAlign.center),
              Center(
                child: TextLinkButton(label: TodayCopy.signOutForget, onTap: () => onSignOut!(true)),
              ),
            ],
            Center(
              child: TextLinkButton(label: TodayCopy.close, onTap: onClose),
            ),
          ],
        ),
      ),
    );
  }
}
