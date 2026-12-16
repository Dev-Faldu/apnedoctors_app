import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/step_pace.dart';
import '../../shared/headline_fit.dart';
import '../../shared/indian_phone.dart';
import '../../shared/widgets/docked_action.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/kp_icons.dart';
import '../../shared/widgets/page_moves.dart';
import '../../shared/widgets/phone_field.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/seat_flight.dart';
import '../get_started/get_started_a.dart';
import '../get_started/petals.dart';
import '../get_started/toran.dart';
import '../launch/launch_store.dart';
import '../../shared/widgets/paper_card.dart';
import '../consent/consent_parts.dart' show Promise, PromiseIcon;
import 'parent.dart';
import 'parent_parts.dart';

/// Where a teen is in asking for their parent's yes.
enum ParentStep { checking, ask, send, waiting, yes, no, expired, eighteen }

/// What the screen before hands over.
class ParentArrival {
  const ParentArrival({this.clockFrom = 0, this.firstName = '', this.age, this.resume = false});
  final double clockFrom;

  /// The teen's first name, for the message they send.
  final String firstName;

  /// The teen's age, when About you just saved it ("You're 15").
  final int? age;

  /// Reopened (at launch, or sent back from the consent): ask the server where things stand first.
  final bool resume;
}

/// GS4 · G11 "one quick yes from a parent." (13–17): designed for ApneDoctors (no board).
///
/// A small toran of three marigolds says where the request stands: Asked · Sent · Their yes. The teen gives their
/// parent's number; the request is kept on the server; then they send the message themselves, opened ready to send in
/// WhatsApp (or as a text): free, no SMS bill. While they wait, the last marigold breathes as a bud and the page checks
/// by itself; when the parent says yes it blooms, petals fly and the a jumps for joy. No, or seven days without an
/// answer, are said kindly with a way to ask again. Turning 18 meanwhile needs no yes at all.
///
/// - GI-43: the parent's number can't be the teen's own. GI-44: a no or a request that ran out shows its own screen.
/// - GI-45: 18 while waiting: "welcome to 18." No consults, orders or public posts until the yes (the server holds this).
class ParentScreen extends ConsumerStatefulWidget {
  const ParentScreen({super.key, this.arrival = const ParentArrival(), this.onDone});

  final ParentArrival arrival;

  /// The parent said yes (or the teen turned 18): on to their rules (GS5).
  final VoidCallback? onDone;

  @override
  ConsumerState<ParentScreen> createState() => _ParentScreenState();
}

class _ParentScreenState extends ConsumerState<ParentScreen> with SingleTickerProviderStateMixin, StepPace {
  late final _clock = ValueNotifier<double>(widget.arrival.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.arrival.clockFrom + e.inMicroseconds / 1e6);
  final _scroll = ScrollController();
  late final Listenable _stageRepaint = Listenable.merge([_clock, _scroll]);
  final _phone = TextEditingController();
  final _phoneFocus = FocusNode();
  final _seatKey = GlobalKey();
  final _slotKey = GlobalKey();
  final _dockKey = GlobalKey();
  final _fieldKey = GlobalKey();
  late final AppLifecycleListener _life = AppLifecycleListener(onResume: _resumed);

  late ParentStep _step = widget.arrival.resume ? ParentStep.checking : ParentStep.ask;
  PhoneParse? _parse;
  PhoneOk? _parent;
  bool _busy = false;
  String? _note;
  bool _noteOnField = false;
  bool _openedApp = false;
  double? _bloomAt;
  double _dockHeight = 120;
  double _lastKeyboard = 0;
  Timer? _poll;
  Timer? _visible;
  bool _cheer = true;
  Timer? _settle;

  @override
  void initState() {
    super.initState();
    _life; // listen for coming back from WhatsApp
    _settle = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _cheer = false);
    });
    if (widget.arrival.resume) _check();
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
    _life.dispose();
    _poll?.cancel();
    _visible?.cancel();
    _settle?.cancel();
    _ticker.dispose();
    _clock.dispose();
    _scroll.dispose();
    _phone.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  // ---- where things stand -------------------------------------------------------------------------------

  Future<void> _check() async {
    final s = await ref.read(parentServiceProvider).status();
    if (!mounted || s == null) {
      if (mounted && _step == ParentStep.checking) _go(ParentStep.ask);
      return;
    }
    _parent ??= s.parent;
    if (_parent != null && _phone.text.isEmpty) _phone.text = _parent!.display;
    switch (s.state) {
      case ParentState.granted:
        _celebrate(ParentStep.yes);
      case ParentState.notNeeded:
        _celebrate(ParentStep.eighteen);
      case ParentState.declined:
        _go(ParentStep.no);
      case ParentState.expired:
        _go(ParentStep.expired);
      case ParentState.pending:
        if (_step == ParentStep.checking || _step == ParentStep.ask) _go(ParentStep.waiting);
      case ParentState.needed:
        if (_step == ParentStep.checking) _go(ParentStep.ask);
    }
  }

  void _celebrate(ParentStep step) {
    if (_step == step) return;
    _poll?.cancel();
    HapticFeedback.mediumImpact();
    unawaited(ref.read(launchStoreProvider).setOnboardingStep('data_consent'));
    setState(() => _bloomAt = _clock.value);
    _go(step);
  }

  void _go(ParentStep step) {
    FocusManager.instance.primaryFocus?.unfocus();
    stepMoved();
    setState(() {
      _step = step;
      _note = null;
      _noteOnField = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _poll?.cancel();
    if (step == ParentStep.waiting) {
      _poll = Timer.periodic(const Duration(seconds: 8), (_) => _check());
    }
  }

  void _resumed() {
    if (_openedApp && _step == ParentStep.send) {
      _openedApp = false;
      _go(ParentStep.waiting);
    } else if (_step == ParentStep.waiting) {
      _check();
    }
  }

  // ---- asking ------------------------------------------------------------------------------------------

  Future<void> _ask() async {
    if (stepSettling) return; // a quick double tap acts once (J-13)
    final p = _parse;
    if (p is! PhoneOk || _busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await ref.read(parentServiceProvider).ask(p);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case Asked():
        _parent = p;
        _go(ParentStep.send);
      case AskRefused(:final kind):
        switch (kind) {
          case AskRefusal.ownNumber:
            setState(() {
              _note = ParentCopy.ownNumber;
              _noteOnField = true;
            });
          case AskRefusal.invalid:
            setState(() {
              _note = 'That doesn’t look like an Indian mobile number.';
              _noteOnField = true;
            });
          case AskRefusal.notTeen:
            _celebrate(ParentStep.eighteen);
          case AskRefusal.alreadyGranted:
            _celebrate(ParentStep.yes);
        }
      case AskWait(:final seconds):
        setState(() => _note = ParentCopy.wait(seconds));
      case AskFailed(:final message):
        setState(() => _note = message);
    }
  }

  // ---- sending -----------------------------------------------------------------------------------------

  String get _message => ParentCopy.message(firstName: widget.arrival.firstName, parent: _parent!);

  Future<void> _send({required bool whatsapp}) async {
    if (stepSettling) return;
    final p = _parent;
    if (p == null) return;
    final ok = await ref.read(openerProvider)(whatsapp ? whatsappLink(p, _message) : textLink(p, _message));
    if (!mounted) return;
    if (ok) {
      _openedApp = true;
      setState(() => _note = null);
    } else {
      setState(() => _note = whatsapp ? ParentCopy.noWhatsapp : ParentCopy.noTexts);
    }
  }

  // ---- the keyboard (GI-63) ----------------------------------------------------------------------------

  void _afterLayout(double keyboard) {
    final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
    if (dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
      setState(() => _dockHeight = dock.size.height);
    }
    if (keyboard > 0 && keyboard != _lastKeyboard) {
      _visible?.cancel();
      _visible = Timer(const Duration(milliseconds: 360), _keepFieldVisible);
    }
    _lastKeyboard = keyboard;
  }

  void _keepFieldVisible() {
    if (!mounted || !_scroll.hasClients) return;
    final field = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (field == null || !field.attached) return;
    final mq = MediaQuery.of(context);
    final room = mq.size.height - mq.viewInsets.bottom - _dockHeight;
    final bottom = field.localToGlobal(Offset(0, field.size.height)).dy;
    final want = _scroll.offset + bottom + 12 - room;
    if (want > _scroll.offset) _scroll.jumpTo(want.clamp(0.0, _scroll.position.maxScrollExtent));
  }

  GsMood get _mood => switch (_step) {
    ParentStep.yes || ParentStep.eighteen => GsMood.celebrating,
    ParentStep.no || ParentStep.expired => GsMood.worried,
    ParentStep.checking || ParentStep.waiting => GsMood.thinking,
    _ when _busy => GsMood.thinking,
    _ when _cheer => GsMood.happy,
    ParentStep.send => GsMood.happy,
    _ => GsMood.listening,
  };

  // ---- layout ------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final height = mq.size.height;
    final keyboard = mq.viewInsets.bottom;
    final safeTop = mq.padding.top;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final move = reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 320);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _afterLayout(keyboard);
    });

    final heroWidth = width - 2 * AdSpace.side - (bigText ? 0 : 102);
    // one size for every step's headline: as big as the widest line allows beside the a (and never bigger than the
    // screens before)
    final h1 = HeadlineFit.fittedAll(HeadlineFit.fitted(KpType.h1(), 'old are you?', width - 2 * AdSpace.side - 102), [
      for (final t in [
        ParentCopy.askHeadline,
        ParentCopy.sendHeadline,
        ParentCopy.waitHeadline,
        ParentCopy.yesHeadline,
        ParentCopy.noHeadline,
        ParentCopy.expiredHeadline,
        ParentCopy.eighteenHeadline,
      ])
        ...t.split('\n'),
    ], width - 2 * AdSpace.side - 102);
    // with large text the words grow until the longest fills the line, so the set breaks would leave words alone
    // ("one quick / yes / from a / parent."): there, the headline flows and wraps where it fits
    Widget headline(String text) => Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1, HeadlineFit.longestWord(h1, text), heroWidth),
        child: CssParagraph(bigText ? HeadlineFit.flow(text) : text, style: h1),
      ),
    );

    final (title, why) = switch (_step) {
      ParentStep.checking || ParentStep.ask => (ParentCopy.askHeadline, ParentCopy.askWhy(widget.arrival.age)),
      ParentStep.send => (ParentCopy.sendHeadline, ParentCopy.sendWhy),
      ParentStep.waiting => (ParentCopy.waitHeadline, ParentCopy.waitWhy),
      ParentStep.yes => (ParentCopy.yesHeadline, ParentCopy.yesWhy),
      ParentStep.no => (ParentCopy.noHeadline, ParentCopy.noWhy),
      ParentStep.expired => (ParentCopy.expiredHeadline, ParentCopy.expiredWhy),
      ParentStep.eighteen => (ParentCopy.eighteenHeadline, ParentCopy.eighteenWhy),
    };
    final done = switch (_step) {
      ParentStep.checking || ParentStep.ask => 0,
      ParentStep.send => 1,
      ParentStep.waiting || ParentStep.no || ParentStep.expired => 2,
      ParentStep.yes => 3,
      ParentStep.eighteen => 3,
    };
    final showThread = switch (_step) {
      ParentStep.ask || ParentStep.send || ParentStep.waiting || ParentStep.yes => true,
      _ => false,
    };

    final body = Column(
      key: ValueKey(_step),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: bigText ? 16 : 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: headline(title)),
              if (!bigText) const SizedBox(width: 102, height: 92),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(why, style: KpType.why),
        if (showThread) ...[
          const SizedBox(height: 22),
          MarigoldThread(
            done: done,
            time: _clock,
            labels: ParentCopy.steps,
            reduced: reduced,
            bloomAt: _step == ParentStep.yes ? _bloomAt : null,
          ),
        ],
        if (_step == ParentStep.ask) ...[
          const SizedBox(height: 26),
          Text(ParentCopy.numberLabel, style: KpType.label),
          const SizedBox(height: 8),
          KeyedSubtree(
            key: _fieldKey,
            child: PhoneField(
              controller: _phone,
              focusNode: _phoneFocus,
              holdScroll: true,
              locked: _busy,
              validHelp: ParentCopy.numberHelp,
              message: _noteOnField ? _note : null,
              messageIsError: _noteOnField,
              onChanged: (p) => setState(() {
                _parse = p;
                if (_noteOnField) {
                  _note = null;
                  _noteOnField = false;
                }
              }),
              onSubmitted: (_) => _ask(),
            ),
          ),
        ],
        if (_step == ParentStep.send && _parent != null) ...[const SizedBox(height: 22), MessageCard(text: _message)],
        if (_step == ParentStep.waiting && _parent != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(color: AdColors.white, borderRadius: BorderRadius.all(Radius.circular(18))),
            child: Row(
              children: [
                const PhoneMark(),
                const SizedBox(width: 12),
                Expanded(child: Text(ParentCopy.askedLine(_parent!), style: KpType.rowTitle)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // the canvas (G11): chat, posts and medicines wait; the rest is already theirs
          PaperCard(
            frame: false,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ParentCopy.alreadyTitle, style: KpType.promiseTitle),
                for (final line in ParentCopy.already)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        const TickMark(size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(line, style: KpType.why.copyWith(color: AdColors.ink)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PromiseIcon(promise: Promise.see, time: _clock, reduced: reduced),
                    const SizedBox(width: 12),
                    Expanded(child: Text(ParentCopy.theySee, style: KpType.why)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );

    final content = AnimatedSwitcher(
      duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 420),
      switchInCurve: const Interval(.25, 1, curve: Curves.easeOutCubic),
      switchOutCurve: const Interval(.6, 1),
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: reduced
            ? child
            : SlideTransition(
                position: Tween(begin: const Offset(.08, 0), end: Offset.zero).animate(animation),
                child: child,
              ),
      ),
      child: body,
    );

    final aScale = bigText ? .56 : 1.0;
    final aLeft = bigText ? width - AdSpace.side - 100 * aScale + 4 : width - AdSpace.side - 100 + 6;
    final aTop = bigText ? safeTop + 40 + 3 : safeTop + 40 + 24;
    final topH = bigText ? 40.0 + 56 : 40.0;

    final page = Stack(
      children: [
        Positioned(
          top: safeTop,
          left: 0,
          right: 0,
          child: Toran(time: _clock, reduced: reduced),
        ),
        FillColumn(
          minHeight: height - keyboard,
          top: Padding(
            padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop + topH, AdSpace.side, 0),
            child: SlideIn(route: route, start: .2, child: content),
          ),
          bottom: SizedBox(height: _dockHeight + 8),
        ),
        AnimatedPositioned(
          duration: move,
          curve: Curves.easeInOutCubic,
          left: aLeft,
          top: aTop,
          child: AnimatedScale(
            duration: move,
            alignment: Alignment.topLeft,
            scale: aScale,
            child: KeyedSubtree(
              key: _seatKey,
              child: SizedBox.fromSize(size: GetStartedA.size),
            ),
          ),
        ),
      ],
    );

    final phoneOk = _parse is PhoneOk;
    final Widget? action = switch (_step) {
      ParentStep.checking => null,
      ParentStep.ask => PrimaryButton(
        label: ParentCopy.ask,
        busyLabel: ParentCopy.asking,
        loading: _busy,
        onPressed: phoneOk ? _ask : null,
      ),
      ParentStep.send => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(label: ParentCopy.whatsapp, leading: const ChatMark(), onPressed: () => _send(whatsapp: true)),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 22,
            children: [
              _Link(label: ParentCopy.text, onTap: () => _send(whatsapp: false)),
              _Link(label: ParentCopy.sent, onTap: () => stepSettling ? null : _go(ParentStep.waiting)),
            ],
          ),
        ],
      ),
      ParentStep.waiting => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PrimaryButton(
            label: ParentCopy.sendAgain,
            tone: ButtonTone.outline,
            onPressed: () => stepSettling ? null : _go(ParentStep.send),
          ),
          Center(
            child: _Link(label: ParentCopy.change, onTap: () => _go(ParentStep.ask)),
          ),
        ],
      ),
      ParentStep.yes || ParentStep.eighteen => PrimaryButton(
        label: ParentCopy.next,
        onPressed: () => stepSettling ? null : leave(() => widget.onDone?.call()),
      ),
      ParentStep.no ||
      ParentStep.expired => PrimaryButton(label: ParentCopy.askAgain, onPressed: () => _go(ParentStep.ask)),
    };

    return Stack(
      children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: route, curve: const Interval(.9, 1)),
            child: const ColoredBox(color: AdColors.paper),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: SingleChildScrollView(controller: _scroll, child: page),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: keyboard,
          child: DockedAction(
            key: _dockKey,
            route: route,
            reduced: reduced,
            hidden: action == null,
            bottomPad: keyboard > 0 ? 12 : math.max(20, mq.padding.bottom),
            note: _noteOnField ? null : _note,
            child: AnimatedSwitcher(
              duration: move,
              // the old action is gone before the new one arrives: never two buttons on top of each other
              switchInCurve: const Interval(.4, 1, curve: Curves.easeOutCubic),
              switchOutCurve: const Interval(.6, 1),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: SizedBox(width: double.infinity, child: action ?? const SizedBox(height: 56)),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: SeatFlight(
              seatKey: _seatKey,
              toKey: _slotKey,
              progress: kAlwaysDismissedAnimation,
              repaint: _stageRepaint,
              size: GetStartedA.size,
              child: GetStartedA(time: _clock, mood: _mood, digits: _phone.text.length, reduced: reduced),
            ),
          ),
        ),
        if (_bloomAt != null && !reduced)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, box) => PetalBurst(
                  time: _clock,
                  firedAt: _bloomAt! + .25,
                  origin: Offset(box.maxWidth / 2, safeTop + topH + 230),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// An underlined text button with a 48 px touch area.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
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
