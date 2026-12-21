// G15, connect your apps. What your phone already knows comes in as five tiles that wake up. Each kind is its own
// switch and nothing is picked to start; "Bring in 3" opens Health Connect (Apple Health on an iPhone), where the yes is
// given kind by kind, and what comes back wakes one tile after another: the steps count up, the heart's readings pop
// in as dots, the rest rise into place, each number with where it's from and when.
//
// The intelligence: two sources never add up twice. Where your watch and this phone both counted the same hour, the one
// higher in your order (set in Health Connect or Apple Health) counts, and the other only fills the hours the first
// missed, the way both platforms merge their own totals (G15-01). Health Connect said no to a kind: it stays off and
// says so, with a way to its settings, never a loop of asking (Health Connect stops showing the ask after repeated no's);
// an iPhone never tells an app it was told no, so there it reads as nothing yet (G15-02). No Health Connect on the
// phone: get it first (G15-03). Nothing yet is said in words, never as a zero (G15-04). Health Connect gives the last
// 30 days; older needs its own yes (G15-05). Sleep comes in only as your usual times, for your day, never how long and
// never a score (G15-06). Read only, never written back, and only while the app is open (G15-07). Readings come as
// the device recorded them, with no ranges or verdicts (G15-08).
//
// 2026: India's wearables fell again in Q2 2026 (IDC, as reported: 24.7 million units; smartwatches about 6.4 million,
// a tenth quarter of decline), so most people have no watch: the phone alone is a whole source, and a tile never asks
// for one. No 2026 survey compares how women and men use these; nothing here depends on gender.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../kit.dart';
import 'p1_your_day.dart' show dayClock;

// ------------------------------------------------------------------------------------------------------------ the rules

/// The kinds of health a phone keeps that we may read, each its own switch.
enum CaKind { steps, heart, pressure, glucose, sleep }

extension CaKindLook on CaKind {
  String get label => switch (this) {
    CaKind.steps => 'Steps',
    CaKind.heart => 'Heart rate',
    CaKind.pressure => 'Blood pressure',
    CaKind.glucose => 'Glucose',
    CaKind.sleep => 'Sleep times',
  };

  RisoGlyph get glyph => switch (this) {
    CaKind.steps => RisoGlyph.steps,
    CaKind.heart => RisoGlyph.heart,
    CaKind.pressure => RisoGlyph.pressure,
    CaKind.glucose => RisoGlyph.drop,
    CaKind.sleep => RisoGlyph.moon,
  };

  /// Where it usually comes from, shown before anything is read.
  String get from => switch (this) {
    CaKind.steps => 'Your watch, this phone',
    CaKind.heart => 'Your watch',
    CaKind.pressure => 'A BP monitor’s app',
    CaKind.glucose => 'A sugar meter’s app',
    CaKind.sleep => 'Your watch, this phone',
  };

  /// What Health Connect is asked for: reads only, never a write (G15-07).
  List<String> get healthConnect => switch (this) {
    CaKind.steps => const ['android.permission.health.READ_STEPS'],
    CaKind.heart => const ['android.permission.health.READ_HEART_RATE'],
    CaKind.pressure => const ['android.permission.health.READ_BLOOD_PRESSURE'],
    CaKind.glucose => const ['android.permission.health.READ_BLOOD_GLUCOSE'],
    CaKind.sleep => const ['android.permission.health.READ_SLEEP'],
  };

  /// What Apple Health is asked to share with us: reads only, never a write (G15-07).
  List<String> get healthKit => switch (this) {
    CaKind.steps => const ['HKQuantityTypeIdentifierStepCount'],
    CaKind.heart => const ['HKQuantityTypeIdentifierHeartRate'],
    CaKind.pressure => const [
      'HKQuantityTypeIdentifierBloodPressureSystolic',
      'HKQuantityTypeIdentifierBloodPressureDiastolic',
    ],
    CaKind.glucose => const ['HKQuantityTypeIdentifierBloodGlucose'],
    CaKind.sleep => const ['HKCategoryTypeIdentifierSleepAnalysis'],
  };
}

/// Steps one source counted in one hour of the day.
typedef StepHour = ({String source, int hour, int steps});

/// Steps, counted once (G15-01).
@immutable
class StepsCounted {
  const StepsCounted({required this.total, required this.added, required this.own});

  final int total;

  /// What each source added to [total], in the person's order; a source that added nothing isn't here.
  final List<(String, int)> added;

  /// What each source counted on its own, in the person's order.
  final List<(String, int)> own;

  /// What a simple sum would have said.
  int get addedUp => own.fold(0, (a, b) => a + b.$2);
}

/// Where two sources counted the same hour, only the one higher in [order] counts (the order the person set in Health
/// Connect or Apple Health; a source not in it goes last); the next fills only the hours the first has nothing for.
/// Nothing is ever added twice (G15-01).
StepsCounted countedOnce(List<StepHour> hours, List<String> order) {
  int rank(String s) {
    final i = order.indexOf(s);
    return i < 0 ? order.length : i;
  }

  int before(String a, String b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : a.compareTo(b);
  }

  final sources = {for (final h in hours) h.source}.toList()..sort(before);
  final best = <int, StepHour>{};
  final own = {for (final s in sources) s: 0};
  for (final h in hours) {
    if (h.steps <= 0) continue;
    own[h.source] = own[h.source]! + h.steps;
    final b = best[h.hour];
    if (b == null || before(h.source, b.source) < 0) best[h.hour] = h;
  }
  final added = {for (final s in sources) s: 0};
  for (final h in best.values) {
    added[h.source] = added[h.source]! + h.steps;
  }
  return StepsCounted(
    total: added.values.fold(0, (a, b) => a + b),
    added: [
      for (final s in sources)
        if (added[s]! > 0) (s, added[s]!),
    ],
    own: [for (final s in sources) (s, own[s]!)],
  );
}

/// A night as the phone kept it.
typedef SleepNight = ({DateTime asleep, DateTime up});

/// Your usual times, for your day (G15-06): the middle of your nights, to the quarter hour, in minutes after midnight.
/// Only the times: never how long you slept, never a score. Null with fewer than three nights.
({int asleep, int up})? usualTimes(List<SleepNight> nights) {
  if (nights.length < 3) return null;
  int middle(List<int> xs) => ([...xs]..sort())[xs.length ~/ 2];
  int quarter(int m) => ((m / 15).round() * 15) % 1440;
  // Bedtimes are read from noon, so 11:40 pm and 12:20 am sit next to each other.
  final bed = [for (final n in nights) (n.asleep.hour * 60 + n.asleep.minute - 720) % 1440];
  final up = [for (final n in nights) n.up.hour * 60 + n.up.minute];
  return (asleep: quarter(middle(bed) + 720), up: quarter(middle(up)));
}

/// "7,830".
String caNumber(int n) {
  final s = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// One reading as the device recorded it (G15-08): the value, its unit, when, and where from. No range, no verdict.
@immutable
class CaReading {
  const CaReading({required this.value, required this.unit, required this.when, required this.from, this.meal});

  final String value;
  final String unit;
  final String when;
  final String from;

  /// For glucose, what the device kept about the meal ("Before breakfast").
  final String? meal;
}

// ------------------------------------------------------------------------------------------------------- the sample

/// The order the person set in Health Connect: the watch first.
const caOrder = ['Your watch', 'This phone'];

/// Today, hour by hour. The watch from 7 am to 8 pm (it charged after); this phone all day.
final caStepHours = <StepHour>[
  for (final (i, n) in const [620, 540, 880, 410, 300, 720, 650, 380, 290, 510, 840, 760, 312, 200].indexed)
    (source: 'Your watch', hour: 7 + i, steps: n),
  for (final (i, n) in const [560, 480, 790, 350, 260, 650, 600, 330, 240, 470, 780, 700, 252, 100, 210, 208].indexed)
    (source: 'This phone', hour: 7 + i, steps: n),
];

/// The phone alone, for someone with no watch.
final caPhoneOnly = [
  for (final h in caStepHours)
    if (h.source == 'This phone') h,
];

/// Today's heart readings from the watch: (minute of the day, beats a minute).
const caHeart = <(int, int)>[
  (440, 64),
  (540, 78),
  (690, 82),
  (790, 88),
  (900, 76),
  (1060, 94),
  (1140, 80),
  (1275, 70),
  (1332, 68),
];

const caPressure = CaReading(value: '118/76', unit: 'mmHg', when: 'Sun 8:15 am', from: 'your BP monitor');

const caGlucose = CaReading(
  value: '104',
  unit: 'mg/dL',
  when: 'yesterday 7:50 am',
  from: 'your sugar meter',
  meal: 'Before breakfast',
);

/// The last week of nights, from the watch.
final caNights = <SleepNight>[
  for (final (d, ah, am, uh, um) in const [
    (1, 23, 20, 6, 50),
    (2, 23, 45, 7, 5),
    (3, 0, 10, 7, 30),
    (4, 23, 30, 7, 0),
    (5, 23, 35, 6, 55),
    (6, 0, 40, 8, 20),
    (7, 23, 25, 7, 0),
  ])
    (asleep: DateTime(2026, 12, ah < 12 ? d + 1 : d, ah, am), up: DateTime(2026, 12, d + 1, uh, um)),
];

// -------------------------------------------------------------------------------------------------------- the words

/// Every word on the screen.
abstract final class CaWords {
  static String hub(bool iphone) => iphone ? 'Apple Health' : 'Health Connect';
  static const title = 'Connect your apps';
  static String pickLine(bool iphone) => 'Pick what we may read. You say yes in ${hub(iphone)}.';
  static const onLine = 'Here’s what came in. Each number says where it’s from.';
  static String getLine = 'It keeps your apps’ health in one place, on this phone.';
  static String through(bool iphone) => 'Through ${hub(iphone)}';
  static String connected(bool iphone) => 'Connected to ${hub(iphone)}';
  static const later = 'Later';
  static const pickFirst = 'Pick what to bring in';
  static String bringIn(int n) => 'Bring in $n';
  static String waiting(bool iphone) => 'Waiting for ${hub(iphone)}';
  static const cont = 'Continue';
  static const getHc = 'Get Health Connect';
  static const noHc = 'Health Connect isn’t on this phone';
  static const noHcLine = 'It’s free from Google. Get it, then come back here.';

  static const stepsToday = 'steps today';
  static String notAddedUp(int n) => 'Counted once, not ${caNumber(n)}.';
  static const whileOff = 'While your watch was off';
  static const beats = 'bpm';
  static const asleep = 'Asleep about';
  static const up = 'Up about';
  static const usual = 'Your usual, from your watch';

  static String saidNo(bool iphone) => '${hub(iphone)} said no';
  static const turnOnThere = 'Turn it on there';
  static String goThere(bool iphone) => 'Turn it on in ${hub(iphone)}, then come back.';
  static const nothing = 'Nothing yet';
  static const nothingLine = 'It shows up here when your apps have some.';
  static const nothingIphone = 'If you said no, turn it on in Settings, then Health.';
  static String off(String label) => '$label off. What came in stays in your records.';
  static const undo = 'Undo';

  static const days30 = 'The last 30 days';
  static String everything(bool iphone) => 'Everything ${hub(iphone)} kept';
  static const older = 'Bring in older too';
  static const olderIn = 'Older readings are in too.';
  static const readOnly = 'Read only while ApneDoctors is open. Never written back.';
}

// --------------------------------------------------------------------------------------------------------- the flow

/// The states the atlas opens on.
enum CaAt {
  /// Nothing picked yet.
  pick,

  /// Everything came in.
  on,

  /// Health Connect said no to two kinds (G15-02).
  some,

  /// No Health Connect on this phone (G15-03).
  get,

  /// No watch: steps from this phone alone, nothing else yet (G15-04).
  empty,

  /// On an iPhone, through Apple Health; a no looks like nothing (G15-02).
  iphone,
}

enum _Phase { noHub, pick, asking, on }

/// What a tile shows.
enum CaTile { off, picked, asking, on, refused, nothing }

class ConnectAppsFlow extends StatefulWidget {
  const ConnectAppsFlow({super.key, this.at = CaAt.pick});

  final CaAt at;

  @override
  State<ConnectAppsFlow> createState() => ConnectAppsState();
}

@visibleForTesting
class ConnectAppsState extends State<ConnectAppsFlow> with TickerProviderStateMixin {
  late final bool _iphone = widget.at == CaAt.iphone;
  late _Phase _phase = switch (widget.at) {
    CaAt.pick => _Phase.pick,
    CaAt.get => _Phase.noHub,
    _ => _Phase.on,
  };

  /// Kinds that have something to read on this phone.
  late final Set<CaKind> _has = switch (widget.at) {
    CaAt.empty => {CaKind.steps},
    CaAt.iphone => {CaKind.steps, CaKind.heart, CaKind.pressure, CaKind.sleep},
    _ => {...CaKind.values},
  };

  /// Kinds the person said no to in Health Connect.
  late final Set<CaKind> _refused = widget.at == CaAt.some ? {CaKind.pressure, CaKind.glucose} : {};

  final _picked = <CaKind>{};
  final _tiles = <CaKind, CaTile>{};
  String? _said;
  VoidCallback? _undo;
  bool _older = false;
  CaKind? _rewaking;

  late final AnimationController _ask = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final AnimationController _wake = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final AnimationController _one = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  /// For tests: what each tile shows.
  Map<CaKind, CaTile> get tiles => {for (final k in CaKind.values) k: _tile(k)};

  @override
  void initState() {
    super.initState();
    if (_phase == _Phase.on) _grant(CaKind.values.toSet());
    _ask.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted && _phase == _Phase.asking) {
        setState(() => _grant(_picked));
        _play();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _phase == _Phase.on) _play();
    });
  }

  @override
  void dispose() {
    _ask.dispose();
    _wake.dispose();
    _one.dispose();
    super.dispose();
  }

  bool get _motion => porcelainMotion(context);

  void _grant(Set<CaKind> asked) {
    for (final k in asked) {
      _tiles[k] = _refused.contains(k)
          ? CaTile.refused
          : _has.contains(k)
          ? CaTile.on
          : CaTile.nothing;
    }
    _phase = _Phase.on;
  }

  void _play() {
    if (_motion) {
      _wake.forward(from: 0);
    } else {
      _wake.value = 1;
    }
  }

  CaTile _tile(CaKind k) => switch (_phase) {
    _Phase.noHub => CaTile.off,
    _Phase.pick => _picked.contains(k) ? CaTile.picked : CaTile.off,
    _Phase.asking => _picked.contains(k) ? CaTile.asking : CaTile.off,
    _Phase.on => _tiles[k] ?? CaTile.off,
  };

  void _say(String? words, [VoidCallback? undo]) {
    _said = words;
    _undo = undo;
  }

  void _tap(CaKind k) {
    HapticFeedback.selectionClick();
    setState(() {
      switch (_phase) {
        case _Phase.noHub || _Phase.asking:
          return;
        case _Phase.pick:
          _picked.contains(k) ? _picked.remove(k) : _picked.add(k);
        case _Phase.on:
          final was = _tile(k);
          switch (was) {
            case CaTile.on || CaTile.nothing:
              _tiles[k] = CaTile.off;
              _say(
                CaWords.off(k.label),
                () => setState(() {
                  _tiles[k] = was;
                  _say(null);
                }),
              );
            case CaTile.refused:
              _say(CaWords.goThere(_iphone));
            case CaTile.off || CaTile.picked || CaTile.asking:
              _grant({k});
              _say(null);
              _rewaking = k;
              _motion ? _one.forward(from: 0) : _one.value = 1;
          }
      }
    });
  }

  /// In the real app, Bring in: reading Health Connect or HealthKit needs a real phone set up for it; it says so.
  var _soon = false;

  void _connect() {
    if (_picked.isEmpty) return;
    if (LiveWorld.read(context) != null) return setState(() => _soon = true);
    HapticFeedback.lightImpact();
    setState(() {
      _phase = _Phase.asking;
      _say(null);
    });
    if (_motion) {
      _ask.forward(from: 0);
    } else {
      setState(() => _grant(_picked));
      _play();
    }
  }

  void _getHub() {
    HapticFeedback.lightImpact();
    setState(() => _phase = _Phase.pick);
  }

  void _bringOlder() {
    HapticFeedback.selectionClick();
    setState(() {
      _older = true;
      _say(CaWords.olderIn);
    });
  }

  /// How far tile [i] has woken, 0..1.
  double _woke(CaKind k) {
    if (k == _rewaking && _one.isAnimating) return Curves.easeOutCubic.transform(_one.value);
    final n = CaKind.values.length;
    final total = _wake.duration!.inMilliseconds;
    const each = 700, gap = 170;
    final start = (k.index * gap) / total;
    final end = math.min(1.0, start + each / total);
    final v = Interval(start, end, curve: Curves.easeOutCubic).transform(_wake.value);
    return n == 0 ? 1 : v;
  }

  bool get _oneColumn {
    final mq = MediaQuery.of(context);
    return mq.textScaler.scale(10) > 15 || mq.size.width < 340;
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final n = _picked.length;
    final Widget dockChild = switch (_phase) {
      _Phase.noHub => dock(CaWords.getHc, _getHub),
      _Phase.pick when _soon => dock(CaWords.cont, () => to(context, 'AP')),
      _Phase.pick => dock(n == 0 ? CaWords.pickFirst : CaWords.bringIn(n), n == 0 ? null : _connect),
      _Phase.asking => dock(CaWords.waiting(_iphone), null),
      _Phase.on => dock(CaWords.cont, () => to(context, 'AP')),
    };
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 28),
              children: [
                Entrance(
                  index: 0,
                  child: Row(
                    children: [
                      BackCircle(onPressed: () => back(context)),
                      const Spacer(),
                      if (_phase != _Phase.on) TextLink(label: CaWords.later, onPressed: () => to(context, 'AP')),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Entrance(
                  index: 1,
                  child: Semantics(
                    header: true,
                    child: Text(CaWords.title, style: PorcelainText.greeting.copyWith(color: c.ink)),
                  ),
                ),
                const SizedBox(height: 8),
                Entrance(
                  index: 2,
                  child: AnimatedSwitcher(
                    // One line leaves before the next arrives, so the two never sit on top of each other.
                    duration: _motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                    switchInCurve: const Interval(.5, 1, curve: Curves.easeOut),
                    switchOutCurve: const Interval(.5, 1, curve: Curves.easeIn),
                    layoutBuilder: (current, previous) =>
                        Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                    child: Text(
                      key: ValueKey(_phase == _Phase.on),
                      _phase == _Phase.on
                          ? CaWords.onLine
                          : _phase == _Phase.noHub
                          ? CaWords.getLine
                          : CaWords.pickLine(_iphone),
                      style: PorcelainText.body.copyWith(color: c.muted),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Entrance(
                  index: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _HubPill(
                      words: _phase == _Phase.on ? CaWords.connected(_iphone) : CaWords.through(_iphone),
                      live: _phase == _Phase.on,
                      iphone: _iphone,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (_phase == _Phase.noHub) ...[Entrance(index: 4, child: const _GetHub()), const SizedBox(height: 16)],
                if (_soon) ...[
                  SoonCard(
                    title: _iphone ? 'Apple Health switches on soon' : 'Health Connect switches on soon',
                    line:
                        'Bringing these in needs the app set up on your phone for it. We’ve kept what you picked; '
                        'nothing is read until then.',
                  ),
                  const SizedBox(height: 16),
                ],
                Entrance(index: 4, child: _grid()),
                if (_phase == _Phase.on && _tiles.values.contains(CaTile.nothing)) ...[
                  const SizedBox(height: 12),
                  Text(
                    _iphone ? CaWords.nothingIphone : CaWords.nothingLine,
                    style: PorcelainText.sub.copyWith(color: c.muted),
                  ),
                ],
                const SizedBox(height: 18),
                Entrance(
                  index: 5,
                  child: _phase == _Phase.on
                      ? _notes(context)
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const RisoIcon(RisoGlyph.lock, size: 22),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(CaWords.readOnly, style: PorcelainText.sub.copyWith(color: c.muted)),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, math.max(mq.padding.bottom, 0) + 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Said(text: _said, onUndo: _undo),
                dockChild,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid() => AnimatedBuilder(
    animation: Listenable.merge([_wake, _one, _ask]),
    builder: (context, _) {
      Widget tile(CaKind k, {bool paired = false}) => _Tile(
        kind: k,
        paired: paired,
        state: _tile(k),
        woke: _woke(k),
        spin: _ask.value,
        iphone: _iphone,
        dim: _phase == _Phase.noHub,
        onTap: _phase == _Phase.noHub || _phase == _Phase.asking ? null : () => _tap(k),
        onThere: () => setState(() => _say(CaWords.goThere(_iphone))),
      );
      const gap = 12.0;
      if (_oneColumn) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in CaKind.values) ...[if (k.index > 0) const SizedBox(height: gap), tile(k)],
          ],
        );
      }
      Widget pair(CaKind a, CaKind b) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: tile(a, paired: true)),
            const SizedBox(width: gap),
            Expanded(child: tile(b, paired: true)),
          ],
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile(CaKind.steps),
          const SizedBox(height: gap),
          pair(CaKind.heart, CaKind.pressure),
          const SizedBox(height: gap),
          pair(CaKind.glucose, CaKind.sleep),
        ],
      );
    },
  );

  Widget _notes(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final history = _iphone || _older;
    return PorcelainCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const RisoIcon(RisoGlyph.calendar, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      history ? CaWords.everything(_iphone) : CaWords.days30,
                      style: PorcelainText.row.copyWith(color: c.ink),
                    ),
                    if (!history) _Link(CaWords.older, _bringOlder),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const RisoIcon(RisoGlyph.lock, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(CaWords.readOnly, style: PorcelainText.sub.copyWith(color: c.muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- the pieces

/// Where it all comes through: Health Connect or Apple Health, live once connected.
class _HubPill extends StatelessWidget {
  const _HubPill({required this.words, required this.live, required this.iphone});

  final String words;
  final bool live;
  final bool iphone;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.pill),
        boxShadow: p.shadows.floatChrome,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const RisoIcon(RisoGlyph.mobile, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              words,
              style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w700),
            ),
          ),
          if (live) ...[const SizedBox(width: 10), const LiveDot()],
        ],
      ),
    );
  }
}

/// No Health Connect on this phone (G15-03).
class _GetHub extends StatelessWidget {
  const _GetHub();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      hero: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconCircle(glyph: RisoGlyph.mobile, kind: PorcelainKind.visit),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(CaWords.noHc, style: PorcelainText.headline.copyWith(color: c.ink)),
                const SizedBox(height: 6),
                Text(CaWords.noHcLine, style: PorcelainText.body.copyWith(color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One kind of health: a dashed place before it's picked, a card once it is, and awake once it's read.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.kind,
    required this.state,
    required this.woke,
    required this.spin,
    required this.iphone,
    required this.dim,
    required this.onTap,
    required this.onThere,
    this.paired = false,
  });

  final CaKind kind;
  final CaTile state;
  final double woke;
  final double spin;
  final bool iphone;
  final bool dim;
  final VoidCallback? onTap;
  final VoidCallback onThere;

  /// Beside another tile in a row of two, so the bottom lines can meet at the bottom.
  final bool paired;

  bool get _solid => state != CaTile.off && state != CaTile.refused;

  String get _semantics => switch (state) {
    CaTile.off => '${kind.label}, off. From ${kind.from.toLowerCase()}',
    CaTile.picked => '${kind.label}, picked',
    CaTile.asking => '${kind.label}, waiting',
    CaTile.on => '${kind.label}, on',
    CaTile.refused => '${kind.label}, ${CaWords.saidNo(iphone)}',
    CaTile.nothing => '${kind.label}, on, ${CaWords.nothing}',
  };

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final motion = porcelainMotion(context);
    final body = switch (state) {
      CaTile.on => _awake(context),
      CaTile.nothing => _nothing(context),
      CaTile.refused => _refused(context),
      _ => _asleep(context),
    };
    return Semantics(
      toggled: state == CaTile.picked || state == CaTile.on || state == CaTile.nothing || state == CaTile.asking,
      child: Pressable(
        onTap: onTap,
        semanticLabel: _semantics,
        child: Opacity(
          opacity: dim ? .45 : 1,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _solid ? 1 : 0),
            duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
            curve: Curves.easeOutCubic,
            builder: (context, s, child) {
              // A small lift as it's picked; the dashed line gives way to the card.
              final lift = motion ? 1 + .025 * math.sin(math.pi * s) : 1.0;
              return Transform.scale(
                scale: lift,
                child: CustomPaint(
                  foregroundPainter: s < 1 ? _Dashes(color: c.hairlineStrong.withValues(alpha: 1 - s)) : null,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Color.lerp(c.surface, c.card, s),
                      borderRadius: BorderRadius.circular(PorcelainRadius.card),
                      border: Border.all(color: c.hairline.withValues(alpha: s)),
                      boxShadow: [
                        for (final b in p.shadows.floatCard)
                          b.copyWith(color: b.color.withValues(alpha: b.color.a * s)),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: child,
                  ),
                ),
              );
            },
            child: body,
          ),
        ),
      ),
    );
  }

  /// The icon with its tick, and the kind: beside each other on a whole-width tile, the kind under the icon on a half
  /// one, so a label is never squeezed beside a tick on a small phone.
  Widget _head(BuildContext context, {Widget? end, bool printed = true}) {
    final c = Porcelain.of(context).colors;
    final icon = RisoIcon(kind.glyph, size: 28, printed: printed);
    final label = Text(
      kind.label,
      style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
    );
    if (!paired) {
      return Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(child: label),
          ?end,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [icon, const Spacer(), ?end]),
        const SizedBox(height: 10),
        label,
      ],
    );
  }

  /// Before it's read: what it is and where it usually comes from, with a tick.
  Widget _asleep(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final tick = switch (state) {
      CaTile.picked => const _Tick(on: true),
      CaTile.asking => _Waiting(spin: spin),
      _ => const _Tick(on: false),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(context, end: tick, printed: state != CaTile.off),
        const SizedBox(height: 4),
        Text(kind.from, style: PorcelainText.sub.copyWith(color: c.muted)),
      ],
    );
  }

  Widget _refused(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(context, printed: false),
        const SizedBox(height: 4),
        Text(CaWords.saidNo(iphone), style: PorcelainText.sub.copyWith(color: c.ink)),
        Align(alignment: Alignment.centerLeft, child: _Link(CaWords.turnOnThere, onThere)),
      ],
    );
  }

  Widget _nothing(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(context),
        const SizedBox(height: 4),
        Text(CaWords.nothing, style: PorcelainText.sub.copyWith(color: c.muted)),
      ],
    );
  }

  /// Read: the number as the device kept it, and where it's from (G15-08).
  Widget _awake(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final w = woke.clamp(0.0, 1.0);
    final rise = Interval(.25, 1, curve: Curves.easeOutCubic).transform(w);
    Widget risen(Widget child) => Opacity(
      opacity: rise,
      child: Transform.translate(offset: Offset(0, 10 * (1 - rise)), child: child),
    );
    switch (kind) {
      case CaKind.steps:
        return _StepsAwake(head: _head(context), woke: w);
      case CaKind.heart:
        final last = caHeart.last;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(context),
            const SizedBox(height: 8),
            risen(_Value(value: '${last.$2}', unit: CaWords.beats)),
            const SizedBox(height: 10),
            _HeartDots(readings: caHeart, shown: w),
            const SizedBox(height: 10),
            risen(_From('From your watch', when: dayClock(last.$1))),
          ],
        );
      case CaKind.pressure || CaKind.glucose:
        final r = kind == CaKind.pressure ? caPressure : caGlucose;
        final meal = r.meal;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(context),
            const SizedBox(height: 8),
            risen(_Value(value: r.value, unit: r.unit)),
            if (meal != null) ...[
              const SizedBox(height: 2),
              risen(
                Text(
                  meal,
                  style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            if (paired) const Spacer(),
            const SizedBox(height: 10),
            risen(_From('From ${r.from}', when: r.when)),
          ],
        );
      case CaKind.sleep:
        final u = usualTimes(caNights)!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(context),
            const SizedBox(height: 8),
            risen(_Time(words: CaWords.asleep, time: dayClock(u.asleep))),
            const SizedBox(height: 6),
            risen(_Time(words: CaWords.up, time: dayClock(u.up))),
            if (paired) const Spacer(),
            const SizedBox(height: 10),
            risen(const _From(CaWords.usual)),
          ],
        );
    }
  }
}

/// A text link that lines up with the words above it.
class _Link extends StatelessWidget {
  const _Link(this.label, this.onPressed);

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-8, 0),
    child: TextLink(label: label, onPressed: onPressed),
  );
}

/// The steps, awake: the total counting up, and where it came from, joined so nothing counts twice (G15-01).
class _StepsAwake extends StatelessWidget {
  const _StepsAwake({required this.head, required this.woke});

  final Widget head;
  final double woke;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final phoneOnly = context.findAncestorStateOfType<ConnectAppsState>()?.widget.at == CaAt.empty;
    final counted = countedOnce(phoneOnly ? caPhoneOnly : caStepHours, caOrder);
    final count = Curves.easeOutCubic.transform(Interval(0, .85).transform(woke));
    final shown = (counted.total * count).round();
    final rows = [
      for (final (i, (source, n)) in counted.added.indexed)
        (source, n, source == 'Your watch' ? RisoGlyph.watch : RisoGlyph.mobile, i > 0 ? CaWords.whileOff : null),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        head,
        const SizedBox(height: 10),
        _Value(value: caNumber(shown), unit: CaWords.stepsToday, big: true),
        SizedBox(height: rows.length == 1 ? 4 : 14),
        if (rows.length == 1)
          Opacity(opacity: Interval(.5, 1).transform(woke), child: _From('From ${rows.single.$1.toLowerCase()}, today'))
        else
          for (final (i, (source, n, glyph, note)) in rows.indexed)
            _SourceRow(
              source: source,
              steps: n,
              glyph: glyph,
              note: note,
              first: i == 0,
              last: i == rows.length - 1,
              shown: Interval(.2 + .2 * i, .7 + .2 * i, curve: Curves.easeOutCubic).transform(woke),
            ),
        if (counted.own.length > 1) ...[
          const SizedBox(height: 10),
          Opacity(
            opacity: Interval(.75, 1).transform(woke),
            child: Text(
              CaWords.notAddedUp(counted.addedUp),
              style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}

/// One source of the steps, on a thread that joins the others into the one total.
class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.source,
    required this.steps,
    required this.glyph,
    required this.note,
    required this.first,
    required this.last,
    required this.shown,
  });

  final String source;
  final int steps;
  final RisoGlyph glyph;
  final String? note;
  final bool first;
  final bool last;
  final double shown;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final n = note;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: CustomPaint(
              painter: _Thread(color: c.ink, first: first, last: last, t: shown),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Opacity(
              opacity: shown,
              child: Transform.translate(
                offset: Offset(12 * (1 - shown), 0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      RisoIcon(glyph, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(source, style: PorcelainText.row.copyWith(color: c.ink)),
                            if (n != null) Text(n, style: PorcelainText.label.copyWith(color: c.muted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        caNumber(steps),
                        style: PorcelainText.row.copyWith(
                          color: c.ink,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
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

/// The thread down the left of the sources: from the total, a branch to each source, a dot where it lands.
class _Thread extends CustomPainter {
  _Thread({required this.color, required this.first, required this.last, required this.t});

  final Color color;
  final bool first;
  final bool last;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final x = 6.0, y = size.height / 2;
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // Down the rail: from the top (or the total above the first) to this row, and on past it unless it's the last.
    final top = first ? -6.0 : 0.0;
    final bottom = last ? y : size.height;
    canvas.drawLine(Offset(x, top), Offset(x, top + (bottom - top) * t), line);
    // The branch out to the source, and its dot.
    final reach = x + (size.width - x) * t;
    canvas.drawLine(Offset(x, y), Offset(reach, y), line);
    canvas.drawCircle(Offset(reach, y), 3 * t, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Thread old) => old.t != t || old.color != color;
}

/// A number as the device kept it, big, with its unit.
class _Value extends StatelessWidget {
  const _Value({required this.value, required this.unit, this.big = false});

  final String value;
  final String unit;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            value,
            style: (big ? PorcelainText.display : PorcelainText.greeting).copyWith(
              color: c.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 6),
          Text(unit, style: PorcelainText.sub.copyWith(color: c.muted)),
        ],
      ),
    );
  }
}

class _From extends StatelessWidget {
  const _From(this.words, {this.when});

  final String words;

  /// When it was recorded, on its own line so a time never breaks.
  final String? when;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final w = when;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(words, style: PorcelainText.label.copyWith(color: c.muted)),
        if (w != null)
          Text(
            w,
            style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}

/// A usual time: "Asleep about 11:30 pm". Never how long, never a score (G15-06).
class _Time extends StatelessWidget {
  const _Time({required this.words, required this.time});

  final String words;
  final String time;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(words, style: PorcelainText.label.copyWith(color: c.muted)),
        Text(
          time,
          style: PorcelainText.headline.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}

/// Today's heart readings as dots across the day, each where it was taken: no line, no bands, no colours that judge.
class _HeartDots extends StatelessWidget {
  const _HeartDots({required this.readings, required this.shown});

  final List<(int, int)> readings;
  final double shown;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: 30,
        child: CustomPaint(
          size: Size.infinite,
          painter: _Dots(readings: readings, shown: shown, ink: c.ink, ring: c.hairlineStrong),
        ),
      ),
    );
  }
}

class _Dots extends CustomPainter {
  _Dots({required this.readings, required this.shown, required this.ink, required this.ring});

  final List<(int, int)> readings;
  final double shown;
  final Color ink;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (readings.isEmpty) return;
    final lo = readings.map((r) => r.$2).reduce(math.min), hi = readings.map((r) => r.$2).reduce(math.max);
    final from = readings.first.$1, to = readings.last.$1;
    canvas.drawLine(
      Offset(0, size.height - .5),
      Offset(size.width, size.height - .5),
      Paint()
        ..color = ring
        ..strokeWidth = 1,
    );
    for (final (i, (m, v)) in readings.indexed) {
      final t = Interval(i / readings.length * .7, (i / readings.length * .7 + .3).clamp(0, 1)).transform(shown);
      if (t <= 0) continue;
      final x = 4 + (size.width - 8) * (to == from ? .5 : (m - from) / (to - from));
      final y = 4 + (size.height - 10) * (hi == lo ? .5 : 1 - (v - lo) / (hi - lo));
      final r = (i == readings.length - 1 ? 3.6 : 2.6) * Curves.easeOutBack.transform(t);
      canvas.drawCircle(Offset(x, y), r, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.shown != shown || old.ink != ink;
}

/// The tick in a tile's corner: a dashed circle, or ink with a check once picked.
class _Tick extends StatelessWidget {
  const _Tick({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SizedBox.square(
      dimension: 24,
      child: on
          ? DecoratedBox(
              decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
              child: Center(child: RisoIcon(RisoGlyph.check, size: 16, color: c.inkOn, printed: false)),
            )
          : CustomPaint(painter: _Ring(color: c.hairlineStrong, turn: 0)),
    );
  }
}

/// Waiting for the yes: the circle turns.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.spin});

  final double spin;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 24,
    child: CustomPaint(
      painter: _Ring(color: Porcelain.of(context).colors.lilacDeep, turn: spin * 2),
    ),
  );
}

class _Ring extends CustomPainter {
  _Ring({required this.color, required this.turn});

  final Color color;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1.5;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const n = 10;
    for (var i = 0; i < n; i++) {
      final a = turn * 2 * math.pi + i * 2 * math.pi / n;
      canvas.drawArc(
        Rect.fromCircle(center: size.center(Offset.zero), radius: r),
        a,
        2 * math.pi / n * .55,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.turn != turn || old.color != color;
}

/// The dashed edge of a place not filled yet.
class _Dashes extends CustomPainter {
  _Dashes({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(PorcelainRadius.card));
    final path = Path()..addRRect(r.deflate(.8));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const dash = 7.0, gap = 6.0;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// What just happened, over the dock, with Undo where it can be undone.
class _Said extends StatelessWidget {
  const _Said({required this.text, required this.onUndo});

  final String? text;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = text;
    return AnimatedSize(
      duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: t == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t,
                        style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (onUndo != null) ...[const SizedBox(width: 8), TextLink(label: CaWords.undo, onPressed: onUndo)],
                  ],
                ),
              ),
            ),
    );
  }
}
