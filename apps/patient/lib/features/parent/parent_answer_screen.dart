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
import '../consent/consent_parts.dart' show Promise, PromiseIcon;
import '../get_started/get_started_a.dart';
import '../get_started/petals.dart';
import '../get_started/toran.dart';
import 'parent.dart';

/// GS4 · G11, the parent's side: right after a parent signs in with the number their teen gave, before anything about
/// themselves. "Priya asked you to say yes." A card says who is asking (a first name and age, nothing more), what a yes
/// lets them do, and that their health details stay theirs. Yes or No; then thank you, and the parent can set up
/// ApneDoctors for themselves. Several children asking: one after another.
class ParentAnswerScreen extends ConsumerStatefulWidget {
  const ParentAnswerScreen({super.key, required this.requests, this.clockFrom = 0, this.onFinished});

  final List<ParentRequest> requests;
  final double clockFrom;

  /// Every request answered: on to the parent's own About you.
  final VoidCallback? onFinished;

  @override
  ConsumerState<ParentAnswerScreen> createState() => _ParentAnswerScreenState();
}

class _ParentAnswerScreenState extends ConsumerState<ParentAnswerScreen> with SingleTickerProviderStateMixin {
  late final _clock = ValueNotifier<double>(widget.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.clockFrom + e.inMicroseconds / 1e6);
  final _scroll = ScrollController();
  late final Listenable _repaint = Listenable.merge([_clock, _scroll]);
  final _seatKey = GlobalKey();
  final _dockKey = GlobalKey();

  int _at = 0;
  bool _busy = false;
  bool? _answered; // null: asking; true: said yes; false: said no
  String? _note;
  double? _petalsAt;
  double _dockHeight = 150;

  ParentRequest get _request => widget.requests[_at];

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
    _clock.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _answer(bool approve) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await ref.read(parentServiceProvider).answer(_request.id, approve: approve);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case Answered(:final approved):
        if (approved) HapticFeedback.mediumImpact();
        setState(() {
          _answered = approved;
          if (approved) _petalsAt = _clock.value + .2;
        });
      case AnswerClosed():
        setState(() => _note = AnswerCopy.notOpen);
      case AnswerFailed(:final message):
        setState(() => _note = message);
    }
  }

  void _next() {
    if (_at + 1 < widget.requests.length) {
      setState(() {
        _at++;
        _answered = null;
        _note = null;
        _petalsAt = null;
      });
      return;
    }
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final height = mq.size.height;
    final safeTop = mq.padding.top;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
      if (mounted && dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
        setState(() => _dockHeight = dock.size.height);
      }
    });

    final name = _request.firstName.isEmpty ? 'Your child' : _request.firstName;
    final heroWidth = width - 2 * AdSpace.side - (bigText ? 0 : 102);
    final h1 = HeadlineFit.fitted(KpType.h1(), 'old are you?', width - 2 * AdSpace.side - 102);
    // one size for the three headlines, so nothing jumps when the answer comes back
    final h1All = HeadlineFit.fittedAll(h1, [
      for (final t in [AnswerCopy.headline(name), AnswerCopy.thanksHeadline, AnswerCopy.okayHeadline]) ...t.split('\n'),
    ], heroWidth);
    final title = switch (_answered) {
      null => AnswerCopy.headline(name),
      true => AnswerCopy.thanksHeadline,
      false => AnswerCopy.okayHeadline,
    };
    final headline = Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1All, HeadlineFit.longestWord(h1All, title), heroWidth),
        child: CssParagraph(bigText ? HeadlineFit.flow(title) : title, style: h1All),
      ),
    );

    Widget point(Widget icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(right: 14), child: icon),
          Expanded(child: Text(text, style: KpType.why)),
        ],
      ),
    );
    const tickTile = DecoratedBox(
      decoration: BoxDecoration(color: AdColors.paper, borderRadius: BorderRadius.all(Radius.circular(14))),
      child: SizedBox.square(dimension: 44, child: Center(child: TickMark(size: 22))),
    );

    final body = Column(
      key: ValueKey('$_at$_answered'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: bigText ? 16 : 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: headline),
              if (!bigText) const SizedBox(width: 102, height: 92),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_answered == null) ...[
          Text(AnswerCopy.why, style: KpType.why),
          const SizedBox(height: 20),
          PaperCard(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AnswerCopy.who(name, _request.age), style: KpType.promiseTitle),
                point(tickTile, AnswerCopy.lets(name)),
                point(PromiseIcon(promise: Promise.see, time: _clock, reduced: reduced), AnswerCopy.sees(name)),
                point(PromiseIcon(promise: Promise.control, time: _clock, reduced: reduced), AnswerCopy.ends(name)),
              ],
            ),
          ),
        ] else
          Text(_answered! ? AnswerCopy.thanks(name) : AnswerCopy.okay(name), style: AdType.lede()),
      ],
    );

    final aScale = bigText ? .56 : 1.0;
    final aLeft = bigText ? width - AdSpace.side - 100 * aScale + 4 : width - AdSpace.side - 100 + 6;
    final aTop = bigText ? safeTop + 40 + 3 : safeTop + 40 + 24;
    final topH = bigText ? 40.0 + 56 : 40.0;
    final more = _at + 1 < widget.requests.length;

    final action = _answered == null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: AnswerCopy.yes,
                busyLabel: AnswerCopy.answering,
                loading: _busy,
                onPressed: () => _answer(true),
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: AnswerCopy.no,
                tone: ButtonTone.outline,
                onPressed: _busy ? null : () => _answer(false),
              ),
            ],
          )
        : PrimaryButton(label: more ? 'Next' : AnswerCopy.setUp, onPressed: _next);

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
                child: Toran(time: _clock, reduced: reduced),
              ),
              FillColumn(
                minHeight: height,
                top: Padding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop + topH, AdSpace.side, 0),
                  child: SlideIn(
                    route: route,
                    start: .2,
                    child: AnimatedSwitcher(
                      duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 420),
                      switchInCurve: const Interval(.25, 1, curve: Curves.easeOutCubic),
                      switchOutCurve: const Interval(.6, 1),
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                      child: body,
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
                key: ValueKey('$_at$_answered'),
                child: SizedBox(width: double.infinity, child: action),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: SeatFlight(
              seatKey: _seatKey,
              toKey: _seatKey,
              progress: kAlwaysDismissedAnimation,
              repaint: _repaint,
              size: GetStartedA.size,
              child: GetStartedA(
                time: _clock,
                mood: _busy
                    ? GsMood.thinking
                    : switch (_answered) {
                        true => GsMood.celebrating,
                        false => GsMood.listening,
                        null => GsMood.happy,
                      },
                digits: 2,
                reduced: reduced,
              ),
            ),
          ),
        ),
        if (_petalsAt != null && !reduced)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, box) =>
                    PetalBurst(time: _clock, firedAt: _petalsAt, origin: Offset(aLeft + 50, aTop + 30)),
              ),
            ),
          ),
      ],
    );
  }
}
