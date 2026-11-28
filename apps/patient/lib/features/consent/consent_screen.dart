import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/rendering.dart';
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
import '../get_started/get_started_a.dart';
import '../get_started/toran.dart';
import '../launch/launch_store.dart';
import 'consent.dart';
import 'consent_parts.dart';

/// What About you hands over: its clock (so the a and toran carry on) and where its card was (it becomes this card).
class ConsentArrival {
  const ConsentArrival({this.clockFrom = 0, this.cardFrom});
  final double clockFrom;

  /// The "nice to meet you" card's place on the screen, in global coordinates.
  final Rect? cardFrom;
}

/// GS5 · G10 "your health, your rules.": the data consent India's DPDP Act asks for, separate from the Terms.
///
/// You arrive from About you without a cut: the card of what you told us lifts and becomes our card of promises, while
/// the a and the toran stay. Three promises in plain words, each with a small living icon (the heart beats, the eye
/// blinks, the clock goes round). Where the seal will go, a dashed circle waits: "Sealed when you agree". Two optional
/// uses, off unless you turn them on (never pre-switched).
///
/// - I agree: saved first (`public.agree_to_care`, care and each switch as it stands, with the notice version). Then the
///   a hops into the waiting circle and becomes the seal (mohar): a thump you can feel, a ring of ink, the dots glint
///   round the card, and the a pops back to its seat, happy. The button becomes Continue, in the same place.
/// - Not now: an honest sheet (nothing is recorded; you can agree whenever you're ready).
/// - Read the full notice: the versioned notice, its legal blanks marked until they're filled.
/// - A teen whose parent hasn't said yes is sent to the parent's yes first.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({
    super.key,
    this.arrival = const ConsentArrival(),
    this.onDone,
    this.onNeedsParent,
    this.onReadNotice,
  });

  final ConsentArrival arrival;

  /// Saved; [nextStep] follows (Health).
  final ValueChanged<String>? onDone;
  final VoidCallback? onNeedsParent;
  final VoidCallback? onReadNotice;

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> with TickerProviderStateMixin {
  late final _clock = ValueNotifier<double>(widget.arrival.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.arrival.clockFrom + e.inMicroseconds / 1e6);
  late final _stamp = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _glint = CurvedAnimation(parent: _stamp, curve: const Interval(.34, .82));
  late final _sheet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    reverseDuration: const Duration(milliseconds: 300),
  );
  final _scroll = ScrollController();
  late final Listenable _stageRepaint = Listenable.merge([_clock, _scroll, _sheet, _stamp]);
  final _seatKey = GlobalKey();
  final _sealKey = GlobalKey();
  final _slotKey = GlobalKey();
  final _cardKey = GlobalKey();
  final _dockKey = GlobalKey();

  bool _improve = false;
  bool _research = false;
  bool _agreeing = false;
  bool _agreed = false;
  bool _slow = false;
  String? _note;
  String _next = 'health';
  DateTime? _sealedAt;
  bool _sheetOpen = false;
  bool _cheer = true; // arriving happy from About you
  bool _thudDone = false;
  double _dockHeight = 150;

  Timer? _settle;
  Timer? _slowTimer;
  Timer? _cheerTimer;

  @override
  void initState() {
    super.initState();
    _settle = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _cheer = false);
    });
    _stamp.addListener(_onStamp);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
    final quick = reduced ? const Duration(microseconds: 1) : null;
    _stamp.duration = quick ?? const Duration(milliseconds: 1500);
    _sheet.duration = quick ?? const Duration(milliseconds: 460);
    _sheet.reverseDuration = quick ?? const Duration(milliseconds: 300);
  }

  @override
  void dispose() {
    _settle?.cancel();
    _slowTimer?.cancel();
    _cheerTimer?.cancel();
    _stamp.removeListener(_onStamp);
    _glint.dispose();
    _stamp.dispose();
    _sheet.dispose();
    _ticker.dispose();
    _clock.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---- the seal -------------------------------------------------------------------------------------

  /// The moment the a lands as the seal: a thump you can feel.
  void _onStamp() {
    if (!_thudDone && _stamp.value >= .3) {
      _thudDone = true;
      HapticFeedback.mediumImpact();
    }
  }

  // ---- agreeing -------------------------------------------------------------------------------------

  Future<void> _agree({bool quiet = false}) async {
    if (_agreeing) return;
    setState(() {
      _agreeing = !quiet;
      _note = null;
    });
    _slowTimer?.cancel();
    if (!quiet) {
      _slowTimer = Timer(const Duration(seconds: 10), () {
        if (mounted && _agreeing) setState(() => _slow = true);
      });
    }
    final r = await ref
        .read(consentSaverProvider)
        .agree(noticeVersion: Notice.version, improve: _improve, research: _research);
    _slowTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _agreeing = false;
      _slow = false;
    });
    switch (r) {
      case Agreed(:final nextStep):
        if (quiet) return;
        unawaited(ref.read(launchStoreProvider).setOnboardingStep(nextStep));
        setState(() {
          _agreed = true;
          _next = nextStep;
          _sealedAt = clock.now();
          _thudDone = false;
        });
        _stamp.forward(from: 0).whenCompleteOrCancel(() {
          if (!mounted) return;
          _cheerTimer?.cancel();
          setState(() => _cheer = true);
          _cheerTimer = Timer(const Duration(milliseconds: 1200), () {
            if (mounted) setState(() => _cheer = false);
          });
        });
      case NeedsParent():
        setState(() => _note = ConsentCopy.parentFirst);
        widget.onNeedsParent?.call();
      case NeedsBasics():
        setState(() => _note = ConsentCopy.basicsFirst);
      case ConsentFailed(:final message):
        setState(() => _note = message);
    }
  }

  /// After agreeing, a switch saves as it's flipped; if that fails it flips back and says so.
  Future<void> _flip({bool? improve, bool? research}) async {
    final before = (_improve, _research);
    setState(() {
      _improve = improve ?? _improve;
      _research = research ?? _research;
    });
    if (!_agreed) return;
    final r = await ref
        .read(consentSaverProvider)
        .agree(noticeVersion: Notice.version, improve: _improve, research: _research);
    if (!mounted) return;
    if (r is! Agreed) {
      setState(() {
        _improve = before.$1;
        _research = before.$2;
        _note = r is ConsentFailed ? r.message : ConsentCopy.parentFirst;
      });
    }
  }

  // ---- not now ----------------------------------------------------------------------------------------

  void _openSheet() {
    setState(() => _sheetOpen = true);
    _sheet.forward();
  }

  void _closeSheet() {
    _sheet.reverse().whenCompleteOrCancel(() {
      if (mounted && _sheet.isDismissed) setState(() => _sheetOpen = false);
    });
  }

  GsMood get _mood {
    if (_agreeing) return GsMood.thinking;
    if (_sheetOpen) return GsMood.worried;
    if (_cheer) return GsMood.happy;
    return GsMood.listening;
  }

  void _afterLayout() {
    final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
    if (dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
      setState(() => _dockHeight = dock.size.height);
    }
  }

  // ---- layout -----------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final height = mq.size.height;
    final safeTop = mq.padding.top;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final from = widget.arrival.cardFrom;
    final morph = from != null && !reduced;
    final move = reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 320);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _afterLayout();
    });

    Widget slideIn(double start, Widget child) =>
        reduced ? FadeTransition(opacity: route, child: child) : SlideIn(route: route, start: start, child: child);

    // the same headline size as About you: as big as fits beside the a
    final heroWidth = width - 2 * AdSpace.side - (bigText ? 0 : 102);
    final h1 = HeadlineFit.fitted(KpType.h1(), 'old are you?', width - 2 * AdSpace.side - 102);
    final grow = HeadlineFit.grow(h1, HeadlineFit.longestWord(h1, ConsentCopy.headline), heroWidth);

    final topH = bigText ? 40.0 + 56 : 40.0;
    const heroTop = 24.0;

    // ---- the card of promises ----
    Widget promise(Promise p, String title, String text, {bool first = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: first
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: AdColors.softLine, width: 1.5)),
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PromiseIcon(promise: p, time: _clock, reduced: reduced),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KpType.promiseTitle),
                const SizedBox(height: 2),
                Text(text, style: KpType.why),
              ],
            ),
          ),
        ],
      ),
    );

    const sealSize = 92.0;
    Widget cardContent(double p) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        promise(Promise.keep, ConsentCopy.keepTitle, ConsentCopy.keepText, first: true),
        promise(Promise.see, ConsentCopy.seeTitle, ConsentCopy.seeText),
        promise(Promise.control, ConsentCopy.controlTitle, ConsentCopy.controlText),
      ],
    );

    final card = AnimatedBuilder(
      animation: Listenable.merge([route, _stamp]),
      builder: (context, _) {
        final p = _stamp.value;
        // the card gives a little under the seal's weight
        final thud = p > .3 && p < .42 ? 3 * math.sin((p - .3) / .12 * math.pi) : 0.0;
        final framed = !morph || route.value >= 1;
        final contentIn = morph ? const Interval(.42, .92, curve: Curves.easeOut).transform(route.value) : 1.0;
        return Transform.translate(
          offset: Offset(0, thud),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              KeyedSubtree(
                key: _cardKey,
                child: PaperCard(
                  frame: framed,
                  glint: _glint,
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                  child: Opacity(opacity: contentIn, child: cardContent(p)),
                ),
              ),
              // the seal's place, over the card's top right corner, clear of the a above and the words below
              Positioned(
                right: -10,
                top: -56,
                child: KeyedSubtree(
                  key: _sealKey,
                  child: SizedBox.square(dimension: sealSize, child: _sealLayer(p, reduced, contentIn)),
                ),
              ),
            ],
          ),
        );
      },
    );

    Widget toggle(String title, String sub, bool value, ValueChanged<bool> onChanged) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: KpType.toggleTitle),
                Text(sub, style: KpType.toggleSub),
              ],
            ),
          ),
          const SizedBox(width: 12),
          KpSwitch(value: value, onChanged: _agreeing ? null : onChanged, label: '$title. $sub'),
        ],
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: topH),
        Padding(
          padding: EdgeInsets.only(top: bigText ? 16 : heroTop),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: slideIn(
                  .2,
                  Semantics(
                    header: true,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: grow,
                      child: CssParagraph(ConsentCopy.headline, style: h1),
                    ),
                  ),
                ),
              ),
              if (!bigText) const SizedBox(width: 102, height: 92),
            ],
          ),
        ),
        const SizedBox(height: 14),
        slideIn(
          .28,
          Padding(
            // the seal sits just below this line's end
            padding: const EdgeInsets.only(right: 56),
            child: Text(ConsentCopy.lede, style: AdType.lede()),
          ),
        ),
        const SizedBox(height: 22),
        card,
        const SizedBox(height: 22),
        slideIn(.46, Text(ConsentCopy.optional, style: KpType.label)),
        const SizedBox(height: 4),
        slideIn(.5, toggle(ConsentCopy.improve, ConsentCopy.improveSub, _improve, (v) => _flip(improve: v))),
        slideIn(.54, toggle(ConsentCopy.research, ConsentCopy.researchSub, _research, (v) => _flip(research: v))),
      ],
    );

    // the a's seat: beside the headline, or up in the top band with large text (GI-60)
    final aScale = bigText ? .56 : 1.0;
    final aLeft = bigText ? width - AdSpace.side - 100 * aScale + 4 : width - AdSpace.side - 100 + 6;
    final aTop = bigText ? safeTop + 40 + 3 : safeTop + topH + heroTop;
    final seat = AnimatedPositioned(
      duration: move,
      curve: Curves.easeInOutCubic,
      left: aLeft,
      top: aTop,
      child: AnimatedScale(
        duration: move,
        curve: Curves.easeInOutCubic,
        alignment: Alignment.topLeft,
        scale: aScale,
        child: KeyedSubtree(
          key: _seatKey,
          child: SizedBox.fromSize(size: GetStartedA.size),
        ),
      ),
    );

    final page = Stack(
      children: [
        Positioned(
          top: safeTop,
          left: 0,
          right: 0,
          child: Toran(time: _clock, reduced: reduced),
        ),
        FillColumn(
          minHeight: height,
          top: Padding(padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop, AdSpace.side, 0), child: content),
          bottom: SizedBox(height: _dockHeight + 8),
        ),
        seat,
      ],
    );

    // ---- the docked action ----
    final dockChild = _agreed
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(label: ConsentCopy.next, tone: ButtonTone.ink, onPressed: () => widget.onDone?.call(_next)),
              _SavedLine(day: _sealedAt ?? clock.now()),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: ConsentCopy.agree,
                busyLabel: ConsentCopy.saving,
                loading: _agreeing,
                onPressed: _agree,
                shine: reduced ? null : ShineTiming(time: _clock, delay: widget.arrival.clockFrom + 1.6),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 22,
                children: [
                  _LinkButton(label: ConsentCopy.readNotice, onTap: _agreeing ? null : widget.onReadNotice),
                  _LinkButton(label: ConsentCopy.notNow, onTap: _agreeing ? null : _openSheet),
                ],
              ),
            ],
          );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _sheetOpen) _closeSheet();
      },
      child: Stack(
        children: [
          // About you's paper shows through while the page changes; this one takes over at the end
          Positioned.fill(
            child: FadeTransition(
              opacity: CurvedAnimation(parent: route, curve: const Interval(.9, 1)),
              child: const ColoredBox(color: AdColors.paper),
            ),
          ),
          if (morph)
            Positioned.fill(
              child: IgnorePointer(
                child: _CardMorph(route: route, from: from, cardKey: _cardKey),
              ),
            ),
          ExcludeSemantics(
            excluding: _sheetOpen,
            child: SingleChildScrollView(controller: _scroll, child: page),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DockedAction(
              key: _dockKey,
              route: route,
              reduced: reduced,
              hidden: false,
              excluded: _sheetOpen,
              bottomPad: math.max(20, mq.padding.bottom),
              note: _slow ? 'This is taking longer than usual.' : _note,
              child: AnimatedSwitcher(
                duration: move,
                child: KeyedSubtree(key: ValueKey(_agreed), child: dockChild),
              ),
            ),
          ),
          if (_sheetOpen) ...[
            Positioned.fill(
              child: FadeTransition(
                opacity: _sheet,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _closeSheet,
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
                child: _NotNowSheet(slotKey: _slotKey, bottomPad: math.max(20, mq.padding.bottom), onBack: _closeSheet),
              ),
            ),
          ],
          // the a: in its seat, hopping onto the Not now sheet, or becoming the seal
          Positioned.fill(
            child: IgnorePointer(
              child: _AStage(
                seatKey: _seatKey,
                slotKey: _slotKey,
                sealKey: _sealKey,
                sheet: _sheet,
                stamp: _stamp,
                repaint: _stageRepaint,
                child: GetStartedA(time: _clock, mood: _mood, digits: 2, reduced: reduced),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The seal's place: a dashed circle waiting; then the seal, landing ([p] is the stamp's progress) with its ring of
  /// ink; then the seal at rest, tilted like a hand-pressed mohar.
  Widget _sealLayer(double p, bool reduced, double fadeIn) {
    if (!_agreed || (!reduced && p < .3)) {
      return Opacity(
        opacity: fadeIn,
        child: const SealSpot(size: 92, text: ConsentCopy.sealWaiting),
      );
    }
    if (reduced || p >= .62) {
      return Transform.rotate(angle: -14 * math.pi / 180, child: const MoharSeal(size: 92));
    }
    // landing: big and tilted, pressed down past its size, settling (the board's gsStamp keyframes)
    final q = ((p - .3) / .32).clamp(0.0, 1.0);
    double lerp(List<(double, double)> k) {
      for (var i = 1; i < k.length; i++) {
        if (q <= k[i].$1) {
          final f = (q - k[i - 1].$1) / (k[i].$1 - k[i - 1].$1);
          return k[i - 1].$2 + (k[i].$2 - k[i - 1].$2) * Curves.easeOut.transform(f);
        }
      }
      return k.last.$2;
    }

    final scale = lerp(const [(0, 1.5), (.45, .9), (.72, 1.05), (1, 1)]);
    final angle = lerp(const [(0, -24), (.45, -12), (.72, -15), (1, -14)]);
    return CustomPaint(
      foregroundPainter: InkRipple(q),
      child: Opacity(
        opacity: (q * 5).clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: angle * math.pi / 180,
          child: Transform.scale(scale: scale, child: const MoharSeal(size: 92)),
        ),
      ),
    );
  }
}

/// "✓ Sealed 28 November 2026. Change it any time in Settings, Privacy." The tick sits with the words.
class _SavedLine extends StatelessWidget {
  const _SavedLine({required this.day});
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text.rich(
          TextSpan(
            children: [
              const WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(padding: EdgeInsets.only(right: 6), child: TickMark(size: 18)),
              ),
              TextSpan(text: '${ConsentCopy.sealedOn(day)} ', style: KpType.helpGood),
              TextSpan(text: ConsentCopy.saved, style: KpType.help),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// An underlined text button with a 48 px touch area.
class _LinkButton extends StatelessWidget {
  const _LinkButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(widthFactor: 1, child: Text(label, style: KpType.textLink)),
        ),
      ),
    );
  }
}

/// Not now: honest about what changes, and nothing is recorded.
class _NotNowSheet extends StatelessWidget {
  const _NotNowSheet({required this.slotKey, required this.bottomPad, required this.onBack});
  final GlobalKey slotKey;
  final double bottomPad;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final title = HeadlineFit.longestWord(KpType.sheetTitle, ConsentCopy.sheetTitle);
    return BlockSemantics(
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: ConsentCopy.sheetTitle,
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
          decoration: const BoxDecoration(
            color: AdColors.paper,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [BoxShadow(color: Color(0x261A1410), blurRadius: 30, offset: Offset(0, -6))],
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AdSpace.side, 12, AdSpace.side, bottomPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: AdColors.line,
                      borderRadius: BorderRadius.all(Radius.circular(3)),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: HeadlineFit.grow(KpType.sheetTitle, title, width - 2 * AdSpace.side - 74),
                          child: Text(ConsentCopy.sheetTitle, style: KpType.sheetTitle),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    KeyedSubtree(key: slotKey, child: const SizedBox(width: 62, height: 54.56)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(ConsentCopy.sheetBody, style: KpType.why),
                const SizedBox(height: 22),
                PrimaryButton(label: ConsentCopy.goBack, onPressed: onBack),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---- the card becoming the card ------------------------------------------------------------------------------

/// While the page changes, paints the card's paper (shadow, dots) moving from where About you's card was to where
/// this card sits, so one card seems to turn into the other.
class _CardMorph extends LeafRenderObjectWidget {
  const _CardMorph({required this.route, required this.from, required this.cardKey});
  final Animation<double> route;
  final Rect from;
  final GlobalKey cardKey;

  @override
  _RenderCardMorph createRenderObject(BuildContext context) => _RenderCardMorph(route, from, cardKey);

  @override
  void updateRenderObject(BuildContext context, _RenderCardMorph r) {
    r
      ..route = route
      ..from = from
      ..cardKey = cardKey;
  }
}

class _RenderCardMorph extends RenderBox {
  _RenderCardMorph(this._route, this.from, this.cardKey);
  Animation<double> _route;
  set route(Animation<double> v) {
    if (v == _route) return;
    if (attached) {
      _route.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _route = v;
  }

  Rect from;
  GlobalKey cardKey;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _route.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _route.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final v = _route.value;
    final box = cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (v >= 1 || box == null || !box.attached || !box.hasSize) return;
    final to = box.localToGlobal(Offset.zero) & box.size;
    final e = const Interval(0, .8, curve: Cubic(.45, 0, .15, 1)).transform(v);
    final r = Rect.lerp(from, to, e)!;
    final local = globalToLocal(r.topLeft) & r.size;
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    final fill = const Interval(0, .18).transform(v);
    canvas.saveLayer(null, Paint()..color = AdColors.ink.withValues(alpha: fill));
    PaperCard.decoration.createBoxPainter().paint(canvas, local.topLeft, ImageConfiguration(size: local.size));
    canvas.translate(local.left, local.top);
    CardDots().paint(canvas, local.size);
    canvas.restore();
    canvas.restore();
  }
}

// ---- the a, painted on top -----------------------------------------------------------------------------------

/// Paints the a in its seat; as [sheet] opens, hops it onto the sheet's slot; and as [stamp] runs, carries it down into
/// the seal's place, where it becomes the seal, then pops it back into its seat.
class _AStage extends SingleChildRenderObjectWidget {
  const _AStage({
    required this.seatKey,
    required this.slotKey,
    required this.sealKey,
    required this.sheet,
    required this.stamp,
    required this.repaint,
    required super.child,
  });

  final GlobalKey seatKey;
  final GlobalKey slotKey;
  final GlobalKey sealKey;
  final Animation<double> sheet;
  final Animation<double> stamp;
  final Listenable repaint;

  @override
  _RenderAStage createRenderObject(BuildContext context) =>
      _RenderAStage(seatKey, slotKey, sealKey, sheet, stamp, repaint);

  @override
  void updateRenderObject(BuildContext context, _RenderAStage r) {
    r
      ..seatKey = seatKey
      ..slotKey = slotKey
      ..sealKey = sealKey
      ..sheet = sheet
      ..stamp = stamp
      ..repaint = repaint
      ..markNeedsPaint();
  }
}

class _RenderAStage extends RenderProxyBox {
  _RenderAStage(this.seatKey, this.slotKey, this.sealKey, this.sheet, this.stamp, this._repaint);

  GlobalKey seatKey;
  GlobalKey slotKey;
  GlobalKey sealKey;
  Animation<double> sheet;
  Animation<double> stamp;
  Listenable _repaint;
  set repaint(Listenable v) {
    if (v == _repaint) return;
    if (attached) {
      _repaint.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _repaint = v;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _repaint.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _repaint.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tight(GetStartedA.size));
    size = constraints.biggest;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;

  Rect? _rect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final global = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
    return globalToLocal(global.topLeft) & global.size;
  }

  static Offset _arc(Offset p0, Offset p2, double e, double lift) {
    final p1 = Offset((p0.dx + p2.dx) / 2, math.min(p0.dy, p2.dy) - lift);
    final u = 1 - e;
    return p0 * (u * u) + p1 * (2 * u * e) + p2 * (e * e);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final seat = _rect(seatKey);
    if (seat == null || child == null) return;
    const a = GetStartedA.size;
    var center = seat.center;
    var scale = seat.width / a.width;
    var angle = 0.0;
    var opacity = 1.0;

    final p = stamp.value;
    final seal = p > 0 && p < 1 ? _rect(sealKey) : null;
    if (seal != null) {
      final sealScale = seal.width * .92 / a.width;
      if (p < .3) {
        // down into the seal's place, on a little arc, tilting like a hand pressing a stamp
        final e = Curves.easeInOutCubic.transform(p / .3);
        center = _arc(seat.center, seal.center, e, 64);
        scale = scale + (sealScale - scale) * e;
        angle = -14 * math.pi / 180 * e;
      } else if (p < .36) {
        // it becomes the seal
        center = seal.center;
        scale = sealScale * (1 + .1 * (p - .3) / .06);
        angle = -14 * math.pi / 180;
        opacity = 1 - (p - .3) / .06;
      } else if (p < .62) {
        opacity = 0;
      } else if (p < .9) {
        // and pops back into its seat
        final q = (p - .62) / .28;
        scale = scale * (.45 + .55 * Curves.easeOutBack.transform(q));
        opacity = (q * 3).clamp(0.0, 1.0);
      }
    } else if (sheet.value > 0) {
      final slot = _rect(slotKey);
      if (slot != null) {
        final e = Curves.easeInOutCubic.transform(sheet.value);
        center = _arc(seat.center, slot.center, e, 48);
        scale = scale + (slot.width / a.width - scale) * e;
      }
    }
    if (opacity <= 0) return;
    final m = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..rotateZ(angle)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-a.width / 2, -a.height / 2, 0, 1);
    void draw(PaintingContext c, Offset o) =>
        c.pushTransform(needsCompositing, o, m, (c2, o2) => c2.paintChild(child!, o2));
    if (opacity < 1) {
      context.pushOpacity(offset, (opacity * 255).round(), draw);
    } else {
      draw(context, offset);
    }
  }
}
