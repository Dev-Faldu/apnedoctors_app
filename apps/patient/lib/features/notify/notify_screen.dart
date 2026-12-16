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
import '../../shared/widgets/docked_action.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../about_you/basics.dart' show istToday;
import '../get_started/get_started_a.dart';
import '../get_started/petals.dart';
import '../get_started/toran.dart';
import '../launch/launch_store.dart';
import 'notify.dart';
import 'notify_art.dart';

enum _Stage { choosing, allowed, declined, skipped }

/// GS8 notifications, the last step of setup. The hero is her own lock screen, alive: night, the real time in India,
/// and taps dropping in the way they would. Turning a kind off takes its taps off the lock screen at once; the private
/// one always reads "A note for you". Turn on asks the phone, saves the choices and finishes setup: a welcome lands on
/// the lock screen, petals fall, the a jumps for joy, "you're in."
class NotifyScreen extends ConsumerStatefulWidget {
  const NotifyScreen({super.key, this.firstName = '', this.clockFrom = 0, this.onDone});

  final String firstName;
  final double clockFrom;

  /// Setup is done: the doors open ('done').
  final ValueChanged<String>? onDone;

  @override
  ConsumerState<NotifyScreen> createState() => _NotifyScreenState();
}

class _NotifyScreenState extends ConsumerState<NotifyScreen> with TickerProviderStateMixin, StepPace {
  late final _clock = ValueNotifier<double>(widget.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.clockFrom + e.inMicroseconds / 1e6);
  final _dockKey = GlobalKey();
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  NotifyChoices _choices = const NotifyChoices();
  _Stage _stage = _Stage.choosing;
  bool _busy = false;
  String? _note;
  String _next = 'done';
  double? _petalsAt;
  double _dockHeight = 150;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      _reduced ? _rise.value = 1 : _rise.forward();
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
    _ticker.dispose();
    _rise.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  Future<void> _finish({required bool ask}) async {
    // once saved, a late second tap on the old button does nothing (GI-110)
    if (_busy || _stage != _Stage.choosing) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final allowed = ask && await ref.read(notifyAskerProvider)();
    if (!mounted) return;
    final r = await ref.read(notifyServiceProvider).save(_choices, osAllowed: allowed);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case NotifySaved(:final nextStep):
        _next = nextStep;
        await ref.read(launchStoreProvider).setOnboardingStep(nextStep);
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        stepMoved(); // "you're in." arrives where the button was: a double tap doesn't skip past it (J-13)
        setState(() {
          _stage = !ask
              ? _Stage.skipped
              : allowed
              ? _Stage.allowed
              : _Stage.declined;
          _petalsAt = _clock.value + .2;
        });
      case NotifyFailed(:final message):
        setState(() => _note = message);
    }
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
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
      if (mounted && dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
        setState(() => _dockHeight = dock.size.height);
      }
    });

    final room = width - 2 * AdSpace.side;
    final done = _stage != _Stage.choosing;
    final lockW = math.min(room, short ? 268.0 : 300.0);
    final lockH = short ? 262.0 : 318.0;
    final ist = ref.read(notifyClockProvider)().toUtc().add(const Duration(hours: 5, minutes: 30));
    final today = istToday(ref.read(notifyClockProvider)());
    final now = DateTime.utc(today.year, today.month, today.day, ist.hour, ist.minute);

    final h1 = HeadlineFit.fittedAll(KpType.h1(compact: short), [
      ...NotifyCopy.headline.split('\n'),
      NotifyCopy.doneHeadline,
    ], room);
    Widget headline(String text) => Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1, HeadlineFit.longestWord(h1, text), room),
        child: CssParagraph(bigText ? HeadlineFit.flow(text) : text, style: h1),
      ),
    );

    final hero = SizedBox(
      width: lockW + 40,
      height: lockH + 12,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 20,
            top: 0,
            child: AnimatedBuilder(
              animation: _rise,
              builder: (context, child) {
                final e = Curves.easeOutBack.transform(_rise.value);
                return Opacity(
                  opacity: _rise.value.clamp(0.0, 1.0),
                  child: Transform.translate(offset: Offset(0, (1 - e) * 60), child: child),
                );
              },
              child: LockScreen(
                choices: _choices,
                time: _clock,
                now: now,
                width: lockW,
                height: lockH,
                welcome: done ? NotifyCopy.welcome(widget.firstName) : null,
                reduced: reduced,
              ),
            ),
          ),
          // the a leans on the lock screen's corner, watching the taps come in
          Positioned(
            right: -6,
            bottom: -6,
            child: IgnorePointer(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _rise, curve: const Interval(.5, 1)),
                child: Transform.scale(
                  scale: .58,
                  alignment: Alignment.bottomRight,
                  child: SizedBox.fromSize(
                    size: GetStartedA.size,
                    child: GetStartedA(
                      time: _clock,
                      mood: _busy
                          ? GsMood.thinking
                          : done
                          ? GsMood.celebrating
                          : _note != null
                          ? GsMood.worried
                          : GsMood.happy,
                      reduced: reduced,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final choosing = Column(
      key: const ValueKey('choosing'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        headline(NotifyCopy.headline),
        const SizedBox(height: 10),
        Text(NotifyCopy.lede, style: KpType.why),
        SizedBox(height: short ? 14 : 20),
        Text(NotifyCopy.whatTaps, style: KpType.label),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final k in NotifyKind.values)
              SizedBox(
                width: bigText ? room : (room - 10) / 2,
                child: NotifyTile(
                  kind: k,
                  on: _choices.allows(k),
                  onTap: () => setState(() => _choices = _choices.toggled(k)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _QuietRow(
          on: _choices.quietNights,
          onTap: () => setState(() => _choices = _choices.withQuiet(!_choices.quietNights)),
        ),
      ],
    );

    final finished = Column(
      key: const ValueKey('done'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        headline(NotifyCopy.doneHeadline),
        const SizedBox(height: 10),
        Text(switch (_stage) {
          _Stage.allowed => NotifyCopy.allowedLine,
          _Stage.declined => NotifyCopy.declinedLine,
          _ => NotifyCopy.skippedLine,
        }, style: KpType.why),
      ],
    );

    final action = done
        ? PrimaryButton(
            label: NotifyCopy.next,
            onPressed: () => stepSettling ? null : leave(() => widget.onDone?.call(_next)),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PrimaryButton(
                label: NotifyCopy.turnOn,
                busyLabel: NotifyCopy.asking,
                loading: _busy,
                onPressed: () => _finish(ask: true),
              ),
              const SizedBox(height: 4),
              Center(
                child: TextLinkButton(label: NotifyCopy.notNow, onTap: () => _finish(ask: false)),
              ),
            ],
          );

    return Stack(
      children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: route, curve: const Interval(.6, 1)),
            child: const ColoredBox(color: AdColors.paper),
          ),
        ),
        SingleChildScrollView(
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
                  padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop + 60, AdSpace.side, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: hero),
                      SizedBox(height: short ? 18 : 26),
                      AnimatedSwitcher(
                        duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 420),
                        switchInCurve: const Interval(.3, 1, curve: Curves.easeOutCubic),
                        switchOutCurve: const Interval(.6, 1),
                        layoutBuilder: (current, previous) =>
                            Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                        child: done ? finished : choosing,
                      ),
                    ],
                  ),
                ),
                bottom: SizedBox(height: _dockHeight + 8),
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
              duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 300),
              switchInCurve: const Interval(.4, 1, curve: Curves.easeOutCubic),
              switchOutCurve: const Interval(.6, 1),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
              child: KeyedSubtree(
                key: ValueKey(done),
                child: SizedBox(width: double.infinity, child: action),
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
                origin: Offset(width / 2, safeTop + 60 + lockH * .45),
              ),
            ),
          ),
      ],
    );
  }
}

/// Quiet nights: a moon, the promise, and a painted switch.
class _QuietRow extends StatelessWidget {
  const _QuietRow({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quick = MediaQuery.disableAnimationsOf(context)
        ? const Duration(microseconds: 1)
        : const Duration(milliseconds: 220);
    return Semantics(
      toggled: on,
      label: '${NotifyCopy.quiet}. ${NotifyCopy.quietWhy}',
      button: true,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
            border: Border.all(color: AdColors.line, width: 1.5),
          ),
          child: Row(
            children: [
              const MoonMark(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(NotifyCopy.quiet, style: KpType.tileLabel),
                    Text(NotifyCopy.quietWhy, style: KpType.help),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: quick,
                width: 54,
                height: 32,
                padding: const EdgeInsets.all(3),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: on ? AdColors.vermilion : AdColors.disabledFill,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                ),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(color: AdColors.white, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
