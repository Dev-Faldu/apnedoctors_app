import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show TextLinkButton;
import '../get_started/get_started_a.dart';
import '../parent/parent.dart' show openerProvider;
import '../space/space.dart' show SpaceKind;
import '../space/space_art.dart';
import 'her.dart';
import 'her_art.dart';

enum _Sheet { none, startDay, endDay, safe }

/// HS1 her space, the lotus (home). Her lotus sits inside a ring with one petal for each day of her cycle: the days she
/// bled in the lotus's red, the days since in rose, today glowing haldi, the days to come waiting as outlines. The a
/// sits in the lotus's heart. One tap says her period started or ended (or a day she picks, with an undo); "how's
/// today?" saves her feelings quietly; her safe circle is one tap away. Everything it says comes from her own logs.
class HerHomeScreen extends ConsumerStatefulWidget {
  const HerHomeScreen({super.key, this.onBack, this.clockFrom = 0});

  final VoidCallback? onBack;
  final double clockFrom;

  @override
  ConsumerState<HerHomeScreen> createState() => _HerHomeScreenState();
}

class _HerHomeScreenState extends ConsumerState<HerHomeScreen> with TickerProviderStateMixin {
  late final _clock = ValueNotifier<double>(widget.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.clockFrom + e.inMicroseconds / 1e6);
  final _dockKey = GlobalKey();

  /// The lotus opening and the petals arriving round the ring (1.9 s), once her space has loaded.
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final _sheet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 260),
  );

  HerSpaceData? _data;
  bool _loading = true;
  String? _failed;
  bool _busy = false;
  String? _note;
  DateTime? _undoStart;
  Timer? _undoTimer;
  double? _rippleAt;

  Set<Feeling> _feelings = {};
  Timer? _saveTimer;
  Timer? _savedTimer;
  String? _feelingLine;
  bool _feelingBad = false;

  _Sheet _sheetOpen = _Sheet.none;
  DateTime? _picked;
  double _dockHeight = 150;

  @override
  void initState() {
    super.initState();
    _load();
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
    _undoTimer?.cancel();
    _saveTimer?.cancel();
    _savedTimer?.cancel();
    _ticker.dispose();
    _open.dispose();
    _sheet.dispose();
    _clock.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  // ---- talking to the server --------------------------------------------------------------------------

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = null;
    });
    final service = ref.read(herServiceProvider);
    final today = herToday(ref.read(herClockProvider)());
    final d = await service.load(since: today.subtract(const Duration(days: 120)));
    if (!mounted) return;
    if (d == null) {
      final word = service.refusal;
      setState(() {
        _loading = false;
        _failed = word == null ? HerCopy.openFailed : HerCopy.refused(word);
      });
      return;
    }
    setState(() {
      _loading = false;
      _data = d;
      _feelings = {...d.feelingsOn(d.today)};
    });
    if (_reduced) {
      _open.value = 1;
    } else {
      _open.forward(from: 0);
    }
  }

  void _say(HerWrite r) {
    setState(() => _note = r is HerRefused ? HerCopy.refused(r.word) : HerCopy.notSaved);
  }

  Future<void> _started(DateTime day) async {
    final d = _data;
    if (_busy || d == null) return;
    // a second tap before the screen has caught up: that day is already inside a period she logged (HS-34)
    if (d.periods.any((p) => !day.isBefore(p.start) && !day.isAfter(p.end ?? p.start.add(const Duration(days: 9))))) {
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await ref.read(herServiceProvider).started(day);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r case HerOk(:final reply)) {
      final start = parseDay(reply['started_on']) ?? day;
      final already = reply['already'] == true;
      setState(() => _data = d.withPeriod(HerPeriod(start, parseDay(reply['ended_on']))));
      if (!already) {
        HapticFeedback.mediumImpact();
        _rippleAt = _clock.value;
        _offerUndo(start);
      }
    } else {
      _say(r);
    }
  }

  Future<void> _ended(DateTime day) async {
    final d = _data;
    if (_busy || d == null) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await ref.read(herServiceProvider).ended(day);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r case HerOk(:final reply)) {
      final start = parseDay(reply['started_on']);
      if (start != null) {
        HapticFeedback.lightImpact();
        _undoTimer?.cancel();
        setState(() {
          _undoStart = null;
          _data = d.withPeriod(HerPeriod(start, parseDay(reply['ended_on']) ?? day));
        });
      }
    } else {
      _say(r);
    }
  }

  void _offerUndo(DateTime start) {
    _undoTimer?.cancel();
    setState(() => _undoStart = start);
    _undoTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _undoStart = null);
    });
  }

  Future<void> _undo() async {
    final d = _data;
    final start = _undoStart;
    if (_busy || d == null || start == null) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await ref.read(herServiceProvider).undo(start);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r is HerOk) {
      _undoTimer?.cancel();
      setState(() {
        _undoStart = null;
        _rippleAt = null;
        _data = d.withoutPeriod(start);
      });
    } else {
      _say(r);
    }
  }

  /// A feeling picked or unpicked: saved after a short pause, so a few quick taps are one save.
  void _toggle(Feeling f) {
    HapticFeedback.selectionClick();
    setState(() {
      _feelings = {..._feelings};
      _feelings.contains(f) ? _feelings.remove(f) : _feelings.add(f);
      _feelingLine = null;
    });
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), _saveFeelings);
  }

  Future<void> _saveFeelings() async {
    final d = _data;
    if (d == null) return;
    final picked = {..._feelings};
    final r = await ref.read(herServiceProvider).logDay(d.today, picked);
    if (!mounted) return;
    _savedTimer?.cancel();
    if (r is HerOk) {
      setState(() {
        _data = _data?.withDay(d.today, picked);
        _feelingLine = HerCopy.savedToday;
        _feelingBad = false;
      });
      _savedTimer = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _feelingLine = null);
      });
    } else {
      setState(() {
        _feelingLine = r is HerRefused ? HerCopy.refused(r.word) : HerCopy.notSaved;
        _feelingBad = true;
      });
    }
  }

  // ---- sheets -----------------------------------------------------------------------------------------

  void _openSheet(_Sheet s) {
    setState(() {
      _sheetOpen = s;
      _picked = null;
    });
    if (_reduced) {
      _sheet.value = 1;
    } else {
      _sheet.forward(from: 0);
    }
  }

  Future<void> _closeSheet() async {
    if (_reduced) {
      _sheet.value = 0;
    } else {
      await _sheet.reverse();
    }
    if (mounted) setState(() => _sheetOpen = _Sheet.none);
  }

  Future<void> _savePicked() async {
    final day = _picked;
    if (day == null) return;
    final kind = _sheetOpen;
    await _closeSheet();
    if (kind == _Sheet.startDay) {
      await _started(day);
    } else {
      await _ended(day);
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
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
      if (mounted && dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
        setState(() => _dockHeight = dock.size.height);
      }
    });

    final d = _data;
    final rhythm = d == null ? null : HerRhythm.of(d);
    final teen = d?.teen ?? false;
    final ring = math.min(math.min(width - 2 * AdSpace.side, short ? 232.0 : 288.0), height * .38);
    final lotus = CycleRing.lotusFor(ring);
    final aScale = lotus * .31 / GetStartedA.size.width;

    final room = width - 2 * AdSpace.side;
    final h1 = HeadlineFit.fittedAll(KpType.h1(compact: short), [
      for (final t in [
        'when it comes,\nyou’ll be ready.',
        'your space,\nyour pace.',
        'it’s here.\nyou’re okay.',
        'your strong\ndays.',
        'day 1.\nbe gentle.',
      ])
        ...t.split('\n'),
    ], room);
    Widget headline(String text) => Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1, HeadlineFit.longestWord(h1, text), room),
        child: CssParagraph(bigText ? HeadlineFit.flow(text) : text, style: h1),
      ),
    );

    final topBar = Padding(
      padding: EdgeInsets.fromLTRB(AdSpace.side - 12, safeTop + 6, AdSpace.side - 4, 0),
      child: Row(
        children: [
          KpBackButton(onTap: widget.onBack ?? () => Navigator.of(context).maybePop()),
          const SizedBox(width: 2),
          Expanded(
            child: Text(HerCopy.title, style: KpType.rowTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          _RoundButton(
            label: HerCopy.safeCircle,
            onTap: () => _openSheet(_Sheet.safe),
            child: SafeCircleMark(time: _clock, reduced: reduced),
          ),
        ],
      ),
    );

    final hero = SizedBox.square(
      dimension: ring,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (rhythm != null)
            CycleRing(rhythm: rhythm, open: _open, time: _clock, size: ring, rippleAt: _rippleAt, reduced: reduced),
          SpaceSymbol(kind: SpaceKind.her, open: _open, time: _clock, size: lotus, reduced: reduced, ring: false),
          // the a hops into the lotus's heart once its petals have opened
          AnimatedBuilder(
            animation: _open,
            builder: (context, child) => Transform.scale(
              scale: aScale * Curves.easeOutBack.transform(((_open.value - .38) / .3).clamp(0.0, 1.0)),
              child: child,
            ),
            child: SizedBox.fromSize(
              size: GetStartedA.size,
              child: GetStartedA(
                time: _clock,
                mood: _busy || _loading
                    ? GsMood.thinking
                    : _failed != null
                    ? GsMood.worried
                    : GsMood.happy,
                reduced: reduced,
              ),
            ),
          ),
        ],
      ),
    );

    final Widget status = _feelingLine == null
        ? const SizedBox(key: ValueKey('none'), width: double.infinity)
        : Semantics(
            key: ValueKey(_feelingLine),
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_feelingBad) ...[
                  const Padding(padding: EdgeInsets.only(top: 1), child: TickMark(size: 18)),
                  const SizedBox(width: 6),
                ],
                Expanded(child: Text(_feelingLine!, style: _feelingBad ? KpType.helpBad : KpType.helpGood)),
              ],
            ),
          );

    final Widget body;
    if (rhythm == null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: short ? 8 : 16),
          if (_failed != null) Semantics(liveRegion: true, child: Text(_failed!, style: KpType.why)),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: short ? 10 : 18),
          AnimatedSwitcher(
            duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 360),
            switchInCurve: const Interval(.3, 1, curve: Curves.easeOutCubic),
            switchOutCurve: const Interval(.5, 1),
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
            child: Column(
              key: ValueKey(HerCopy.headline(rhythm) + HerCopy.lede(rhythm)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headline(HerCopy.headline(rhythm)),
                const SizedBox(height: 12),
                Text(HerCopy.lede(rhythm), style: KpType.why),
              ],
            ),
          ),
          SizedBox(height: short ? 18 : 24),
          // what she said is saved says so beside the question, where she is looking
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(HerCopy.howsToday, style: KpType.promiseTitle),
              const SizedBox(width: 10),
              Expanded(
                child: reduced
                    ? status
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        layoutBuilder: (current, previous) =>
                            Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                        child: status,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in Feeling.values)
                _FeelingChip(
                  feeling: f,
                  on: _feelings.contains(f),
                  time: _clock,
                  reduced: reduced,
                  onTap: () => _toggle(f),
                ),
            ],
          ),
          SizedBox(height: short ? 18 : 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(padding: EdgeInsets.only(top: 1), child: SmallLock()),
              const SizedBox(width: 10),
              Expanded(
                child: Text(HerCopy.private(teen: teen), style: KpType.help),
              ),
            ],
          ),
        ],
      );
    }

    // the one main action, and the quieter way beside it
    Widget? action;
    if (_failed != null && rhythm == null) {
      action = PrimaryButton(label: HerCopy.tryAgain, onPressed: _load);
    } else if (rhythm != null) {
      final today = d!.today;
      Widget second(String label, VoidCallback onTap) => Center(
        child: TextLinkButton(label: label, onTap: onTap),
      );
      final undo = _undoStart == null ? null : second(HerCopy.undo, _undo);
      action = switch (rhythm.mode) {
        HerMode.noTracking => null,
        HerMode.waitingFirst => PrimaryButton(
          label: HerCopy.firstCame,
          busyLabel: HerCopy.saving,
          loading: _busy,
          onPressed: () => _started(today),
        ),
        HerMode.onPeriod => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrimaryButton(
              label: HerCopy.ended,
              busyLabel: HerCopy.saving,
              loading: _busy,
              onPressed: () => _ended(today),
            ),
            const SizedBox(height: 4),
            undo ?? second(HerCopy.endedEarlier, () => _openSheet(_Sheet.endDay)),
          ],
        ),
        HerMode.empty || HerMode.between => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrimaryButton(
              label: HerCopy.started,
              busyLabel: HerCopy.saving,
              loading: _busy,
              onPressed: () => _started(today),
            ),
            const SizedBox(height: 4),
            undo ?? second(HerCopy.startedEarlier, () => _openSheet(_Sheet.startDay)),
          ],
        ),
      };
    }
    final docked = action != null;

    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: AdColors.paper)),
        SingleChildScrollView(
          child: FillColumn(
            minHeight: height,
            top: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                topBar,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AdSpace.side),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: short ? 2 : 10),
                      Center(child: hero),
                      body,
                    ],
                  ),
                ),
              ],
            ),
            bottom: SizedBox(height: docked ? _dockHeight + 8 : math.max(24, mq.padding.bottom)),
          ),
        ),
        if (docked)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DockedAction(
              key: _dockKey,
              route: route,
              reduced: reduced,
              hidden: false,
              excluded: _sheetOpen != _Sheet.none,
              bottomPad: math.max(20, mq.padding.bottom),
              note: _note,
              child: AnimatedSwitcher(
                duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 360),
                switchInCurve: const Interval(.4, 1, curve: Curves.easeOutCubic),
                switchOutCurve: const Interval(.6, 1),
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
                child: KeyedSubtree(
                  key: ValueKey('${rhythm?.mode}${_undoStart != null}'),
                  child: SizedBox(width: double.infinity, child: action),
                ),
              ),
            ),
          ),
        if (_sheetOpen != _Sheet.none) ...[
          Positioned.fill(
            child: FadeTransition(
              opacity: _sheet,
              child: GestureDetector(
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
              child: _sheetOpen == _Sheet.safe
                  ? _SafeSheet(
                      teen: teen,
                      time: _clock,
                      reduced: reduced,
                      bottomPad: math.max(20, mq.padding.bottom),
                      onCall: (h) => ref.read(openerProvider)(Uri(scheme: 'tel', path: h.number)),
                      onClose: _closeSheet,
                    )
                  : _DaySheet(
                      title: _sheetOpen == _Sheet.startDay ? HerCopy.whenStarted : HerCopy.whenEnded,
                      days: _sheetDays(d, rhythm),
                      today: d?.today ?? herToday(DateTime.now()),
                      picked: _picked,
                      bottomPad: math.max(20, mq.padding.bottom),
                      onPick: (day) => setState(() => _picked = day),
                      onSave: _savePicked,
                    ),
            ),
          ),
        ],
      ],
    );
  }

  /// The days she can pick: the last two weeks for a start; from this period's start to today for an end.
  List<DateTime> _sheetDays(HerSpaceData? d, HerRhythm? r) {
    if (d == null) return const [];
    final today = d.today;
    final back = _sheetOpen == _Sheet.endDay && r?.day != null ? math.min(r!.day! - 1, 20) : 13;
    return [for (var i = 0; i <= back; i++) today.subtract(Duration(days: i))];
  }
}

/// A round white button in the top bar (her safe circle).
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.label, required this.onTap, required this.child});
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Center(
          child: Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AdColors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AdColors.line, width: 1.5),
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// A feeling to pick: a white pill with its drawn icon; picked, it takes the feeling's colour and an ink outline.
class _FeelingChip extends StatelessWidget {
  const _FeelingChip({
    required this.feeling,
    required this.on,
    required this.time,
    required this.reduced,
    required this.onTap,
  });
  final Feeling feeling;
  final bool on;
  final ValueListenable<double> time;
  final bool reduced;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quick = reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 200);
    return Semantics(
      button: true,
      toggled: on,
      label: feeling.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedScale(
          scale: on ? 1.0 : .98,
          duration: quick,
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: quick,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
            decoration: BoxDecoration(
              color: on
                  ? Color.alphaBlend(feelingColor(feeling).withValues(alpha: .22), AdColors.white)
                  : AdColors.white,
              borderRadius: const BorderRadius.all(Radius.circular(24)),
              border: Border.all(color: on ? AdColors.ink : AdColors.fieldBorder, width: on ? 2 : 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FeelingMark(feeling: feeling, on: on, time: time, reduced: reduced),
                const SizedBox(width: 8),
                Flexible(child: Text(feeling.label, style: KpType.toggleTitle)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The top of every sheet: paper, rounded, a handle, a headline.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.bottomPad, required this.children, this.aside});
  final String title;
  final double bottomPad;
  final List<Widget> children;
  final Widget? aside;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final room = size.width - 2 * AdSpace.side - (aside == null ? 0 : 64);
    return BlockSemantics(
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: HeadlineFit.flow(title),
        child: Container(
          constraints: BoxConstraints(maxHeight: size.height * .9),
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
                          maxScaleFactor: HeadlineFit.grow(
                            KpType.sheetTitle,
                            HeadlineFit.longestWord(KpType.sheetTitle, title),
                            room,
                          ),
                          child: Text(title, style: KpType.sheetTitle),
                        ),
                      ),
                    ),
                    if (aside != null) ...[const SizedBox(width: 12), aside!],
                  ],
                ),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "It started earlier" / "It ended earlier": the days to pick from, newest first, then Save.
class _DaySheet extends StatelessWidget {
  const _DaySheet({
    required this.title,
    required this.days,
    required this.today,
    required this.picked,
    required this.bottomPad,
    required this.onPick,
    required this.onSave,
  });
  final String title;
  final List<DateTime> days;
  final DateTime today;
  final DateTime? picked;
  final double bottomPad;
  final ValueChanged<DateTime> onPick;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final quick = MediaQuery.disableAnimationsOf(context)
        ? const Duration(microseconds: 1)
        : const Duration(milliseconds: 160);
    return _SheetFrame(
      title: title,
      bottomPad: bottomPad,
      children: [
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final day in days)
              Semantics(
                button: true,
                selected: day == picked,
                label: HerCopy.dayChip(day, today),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onPick(day);
                  },
                  child: AnimatedContainer(
                    duration: quick,
                    constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    decoration: BoxDecoration(
                      color: day == picked ? AdColors.ink : AdColors.white,
                      borderRadius: const BorderRadius.all(Radius.circular(24)),
                      border: Border.all(color: day == picked ? AdColors.ink : AdColors.fieldBorder, width: 1.5),
                    ),
                    child: Text(
                      HerCopy.dayChip(day, today),
                      textAlign: TextAlign.center,
                      style: KpType.toggleTitle.copyWith(color: day == picked ? AdColors.paper : AdColors.ink),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        PrimaryButton(label: HerCopy.save, onPressed: picked == null ? null : onSave),
      ],
    );
  }
}

/// Her safe circle: the helplines, each one tap to call. Childline first for a teen.
class _SafeSheet extends StatelessWidget {
  const _SafeSheet({
    required this.teen,
    required this.time,
    required this.reduced,
    required this.bottomPad,
    required this.onCall,
    required this.onClose,
  });
  final bool teen;
  final ValueListenable<double> time;
  final bool reduced;
  final double bottomPad;
  final ValueChanged<Helpline> onCall;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => _SheetFrame(
    title: HerCopy.safeHeadline,
    bottomPad: bottomPad,
    aside: SafeCircleMark(time: time, reduced: reduced, size: 52),
    children: [
      const SizedBox(height: 10),
      Text(HerCopy.safeWhy, style: KpType.why),
      const SizedBox(height: 14),
      for (final h in Helpline.circle(teen: teen))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Semantics(
            button: true,
            label: 'Call ${h.name}, ${h.number.split('').join(' ')}. ${h.why}',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.mediumImpact();
                onCall(h);
              },
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                decoration: BoxDecoration(
                  color: AdColors.white,
                  borderRadius: const BorderRadius.all(Radius.circular(20)),
                  border: Border.all(color: AdColors.line, width: 1.5),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(h.number, style: KpType.helpline),
                          const SizedBox(height: 4),
                          Text(h.name, style: KpType.rowTitle),
                          const SizedBox(height: 2),
                          Text(h.why, style: KpType.help),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
                      child: const CallMark(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      const SizedBox(height: 4),
      Center(
        child: TextLinkButton(label: 'Close', onTap: onClose),
      ),
    ],
  );
}
