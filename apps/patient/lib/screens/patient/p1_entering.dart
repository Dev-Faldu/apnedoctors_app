// EN, entering the app: "Your brief is ready". The setup's last button presses and the screen clears to white; the a
// wakes in its white disc. Everything you made in setup floats in round it as small porcelain objects (your day's sky,
// your blood group, your strips, who to call, the words you said, your papers home): all of you, in one place. Then the
// a reads them one by one: a thread draws from each object to the a, the object follows it in, and the a's ring of
// beads fills in that object's colour. Read, the a smiles and writes your first brief, each line saying what it came
// from. Then it glides down into the Ask orb in the middle of the bar, and Today rises round it, the brief landing on
// its float stack (G17).
//
// There is no skip (founder, 2026-12-16): EN is the setup time for the whole app. Every piece of work that makes the app
// ready for good (reminders set to your day, your medical ID and medicines on the phone, who to call on SOS, your papers
// brought onto the phone, Today, help near you kept for offline, SOS without internet) starts on the first frame and
// runs while the a reads. Each object waits at the end of its thread, a bead running along it, until its own work is
// done, saying what it's doing; the brief waits until all of it is. After EN nothing in the app waits but a skeleton
// where something new arrives (EN-05). Work that can't finish (no network, or 20 seconds gone) is kept on the phone,
// finishes by itself and is said so, never an error (EN-08). Reduced motion or a screen reader gets the same work,
// still, with Open Today once it's ready. The brief is built on the phone from the answers alone, in fixed sentences, so
// it never waits for the network or a model (EN-03).

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric, lerpDouble;

import 'package:clock/clock.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shared/widgets/living_a.dart';
import '../kit.dart';
import '../sample.dart';
import 'p1_home_ask.dart' show TodayHome, TodayMode;
import 'p1_notifications.dart' show nfQuiet;
import 'p1_your_day.dart' show DaySky, dayClock;

// ------------------------------------------------------------------------------------------------------------ the rules

/// What one setup answer became.
enum EnKind { day, id, strips, call, slip, words, papers }

/// One object you made in setup, as it floats round the a.
@immutable
class EnThing {
  const EnThing(this.kind, this.value, this.label, this.tone, {this.glyph});

  final EnKind kind;

  /// Big, on the object ("B+", "Mumma").
  final String value;

  /// Small, under it ("Medical ID").
  final String label;
  final PorcelainKind tone;

  /// Its riso icon; null where it's drawn (the day's sky, a person's initial).
  final RisoGlyph? glyph;
}

/// One line of the first brief, and the answer it came from.
@immutable
class EnLine {
  const EnLine(this.title, this.from, this.source);

  final String title;
  final String from;
  final EnKind source;

  @override
  bool operator ==(Object other) =>
      other is EnLine && other.title == title && other.from == from && other.source == source;

  @override
  int get hashCode => Object.hash(title, from, source);

  @override
  String toString() => 'EnLine($title · $from)';
}

/// What setup left on the phone. Each field is something the person entered; nothing is guessed.
@immutable
class EnSetup {
  const EnSetup({
    this.name = Sample.me,
    this.teen = false,
    this.gender = 'woman',
    this.day = const DaySky(),
    this.blood = 'B+',
    this.callFirst = Sample.mumma,
    this.strips = 3,
    this.refill = 'Amoxicillin 500',
    this.refillDays = 6,
    this.saidTest = 'blood test',
    this.papers = 11,
    this.okayFrom,
    this.now = 600,
  });

  /// Priya, 22: everything entered.
  static const priya = EnSetup();

  /// Priya entering after her sleep time: the brief is for tomorrow (EN-01).
  static const late = EnSetup(now: 1430);

  /// Little entered: her day and her blood group, nothing that needs her (EN-02).
  static const little = EnSetup(callFirst: null, strips: 0, refill: null, saidTest: null, papers: 0);

  /// Rohan, 16, with his mother's okay on its way (EN-06).
  static const rohan = EnSetup(
    name: Sample.rohan,
    teen: true,
    gender: 'man',
    blood: 'O+',
    strips: 0,
    refill: null,
    saidTest: null,
    papers: 0,
    okayFrom: Sample.mumma,
  );

  final String name;
  final bool teen;

  /// Kept only to prove it changes nothing: the brief is the same for women and men (EN-07).
  final String gender;

  /// From MD17.
  final DaySky day;

  /// From G8; null when not given.
  final String? blood;

  /// From G9's who to call.
  final String? callFirst;

  /// How many strips G9 read.
  final int strips;

  /// A snapped strip running low by the doctor's plan, and the days it has left.
  final String? refill;
  final int refillDays;

  /// A test the person named in their own words ("my doctor asked for a blood test"); never one we pick.
  final String? saidTest;

  /// Papers brought home through ABHA (G13–14, HT).
  final int papers;

  /// A teen: whose okay (G11) is on its way.
  final String? okayFrom;

  /// Minutes after midnight, IST, when they enter.
  final int now;
}

/// The objects that float round the a, at most six, in the order they arrive.
/// EN from the real app: what this person really gave in setup, nothing more. A test they mentioned is only noted
/// when the server's reader has it (it never guesses from their words), and papers only once ABHA brings some home.
EnSetup liveEnSetup(LiveWorld live, {DateTime? now}) {
  final s = live.setup;
  final d = s.day;
  int? at(String k) => d != null && d[k] is int ? d[k] as int : null;
  final t = now ?? clock.now();
  return EnSetup(
    name: live.me.first,
    teen: live.me.teen,
    gender: live.me.gender,
    day: DaySky(
      wake: at('wake') ?? 420,
      lunch: at('lunch') ?? 810,
      sleep: at('sleep') ?? 1410,
      breakfast: at('breakfast'),
      dinner: at('dinner'),
      skipsBreakfast: d?['skips'] == true,
    ),
    blood: s.blood,
    callFirst: s.call?.name,
    strips: s.strips.length,
    refill: null,
    saidTest: null,
    papers: 0,
    now: t.hour * 60 + t.minute,
  );
}

/// EN's real work in the real app: each piece runs for real and the brief waits for all of it (EN-05).
List<EnStep> liveEnSteps(LiveWorld live, EnSetup s) {
  Future<void> work(String what) async {
    final wrong = await live.save(SetupWork(what));
    if (wrong != null) throw StateError(wrong);
  }

  return [
    EnStep('Setting your reminders to your day', thing: EnKind.day, run: () => work('reminders')),
    if (s.blood != null || live.setup.allergies.isNotEmpty)
      EnStep('Putting your medical ID on this phone', thing: EnKind.id, run: () => work('card')),
    if (s.strips > 0) EnStep('Saving your medicines on this phone', thing: EnKind.strips, run: () => work('medicines')),
    if (s.callFirst case final who?) EnStep('Putting $who on your SOS', thing: EnKind.call, run: () => work('sos')),
    EnStep('Getting Today ready', run: () => work('today')),
    EnStep('Keeping help near you for offline', run: () => work('help')),
    EnStep('Making SOS work without internet', run: () => work('offline')),
  ];
}

List<EnThing> enThings(EnSetup s) => [
  EnThing(EnKind.day, dayClock(s.day.wake), 'Your day', PorcelainKind.now),
  if (s.blood case final b?) EnThing(EnKind.id, b, 'Medical ID', PorcelainKind.fam, glyph: RisoGlyph.drop),
  if (s.strips > 0)
    EnThing(
      EnKind.strips,
      '${s.strips} ${s.strips == 1 ? 'strip' : 'strips'}',
      'Snapped',
      PorcelainKind.visit,
      glyph: RisoGlyph.capsule,
    ),
  if (s.callFirst case final who?) EnThing(EnKind.call, who, 'Call first', PorcelainKind.fam),
  if (s.okayFrom case final who? when s.teen)
    EnThing(EnKind.slip, 'Sent', '$who’s okay', PorcelainKind.later, glyph: RisoGlyph.check),
  if (s.saidTest case final t?) EnThing(EnKind.words, _cap(t), 'You said', PorcelainKind.later, glyph: RisoGlyph.chat),
  if (s.papers > 0)
    EnThing(
      EnKind.papers,
      '${s.papers}',
      s.papers == 1 ? 'Paper home' : 'Papers home',
      PorcelainKind.report,
      glyph: RisoGlyph.records,
    ),
].take(6).toList();

/// The first brief: at most three lines, each from something the person entered, in the plan's order (G17). Never a
/// filler line. A teen gets no fam or medicine line: fam is for adults and medicines wait for a parent's okay (EN-06).
List<EnLine> enBrief(EnSetup s) => [
  if (s.teen && s.okayFrom != null)
    EnLine('${s.okayFrom}’s okay is on its way', 'Chat, medicines and posts open with a yes', EnKind.slip),
  if (!s.teen && s.callFirst != null) EnLine('Add ${s.callFirst} to your fam', 'From who to call', EnKind.call),
  if (!s.teen && s.strips > 0 && s.refill != null && s.refillDays <= 7)
    EnLine('Set a refill for ${s.refill}', 'From your strips · ${s.refillDays} days left', EnKind.strips),
  if (s.saidTest case final t?) EnLine('Book the $t you mentioned', 'From your words', EnKind.words),
].take(3).toList();

/// Entering after sleep time: the brief is for tomorrow, and nothing rings tonight (EN-01).
bool enTonight(EnSetup s) => nfQuiet(s.day, s.now);

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

abstract final class EnWords {
  static String allSet(String name) => 'All set, $name.';
  static const gathered = 'Everything you gave us, in one place.';
  static String reading(int k, int n) => 'Reading what you gave us: $k of $n';
  static const ready = 'Your brief is ready';
  static String readyLine(int n) =>
      '${const ['One', 'Two', 'Three'][n - 1]} useful '
      '${n == 1 ? 'thing' : 'things'}, from what you told us.';
  static const tomorrow = 'Your brief for tomorrow';
  static String quietLine(String wake) => 'Nothing rings tonight. Quiet till $wake.';
  static const nothing = 'Nothing needs you yet.';
  static const onlyYou = 'Only you see this.';
  static const open = 'Open Today';
  static String progress(int k, int n) => 'Getting your app ready: $k of $n';
  static String later(int n) => n == 1
      ? 'One thing is still coming in. It finishes on its own.'
      : '$n things are still coming in. They finish on their own.';
}

// ------------------------------------------------------------------------------------------------------------ the work

/// Where one piece of work stands.
enum EnState { working, done, later }

/// One piece of setting the whole app up, done while the a reads, so nothing waits after EN (EN-05).
@immutable
class EnStep {
  const EnStep(this.label, {this.thing, this.run, this.sample = 0, this.sampleLater = false});

  /// What it's doing, in a few words ("Bringing your 11 papers onto this phone").
  final String label;

  /// The object it belongs to; null for the app's own work (Today, help near you, SOS).
  final EnKind? thing;

  /// The real work. A failure keeps it to finish later (EN-08). Null in the sample world.
  final Future<void> Function()? run;

  /// Sample world: seconds until it's done.
  final double sample;

  /// Sample world: it can't finish now (no network), so it's kept to finish later.
  final bool sampleLater;
}

/// The work of setting the whole app up, in the sample world, with how long each piece takes. Offline, the pieces that
/// need the network are kept to finish later. With the backend layer each gets its real [EnStep.run].
List<EnStep> enSampleSteps(EnSetup s, {bool offline = false, double pace = 1}) {
  EnStep net(String label, double secs, {EnKind? thing}) =>
      EnStep(label, thing: thing, sample: offline ? .6 : secs * pace, sampleLater: offline);
  return [
    EnStep('Setting your reminders to your day', thing: EnKind.day, sample: 1.1 * pace),
    if (s.blood != null) EnStep('Putting your medical ID on this phone', thing: EnKind.id, sample: .8 * pace),
    if (s.strips > 0) EnStep('Saving your medicines on this phone', thing: EnKind.strips, sample: 1.6 * pace),
    if (s.callFirst case final who?) EnStep('Putting $who on your SOS', thing: EnKind.call, sample: 1.0 * pace),
    if (s.okayFrom case final who? when s.teen)
      EnStep('Watching for $who’s okay', thing: EnKind.slip, sample: .9 * pace),
    if (s.saidTest case final t?) EnStep('Noting the $t you mentioned', thing: EnKind.words, sample: 1.3 * pace),
    if (s.papers > 0)
      net(
        s.papers == 1 ? 'Bringing your paper onto this phone' : 'Bringing your ${s.papers} papers onto this phone',
        4.8,
        thing: EnKind.papers,
      ),
    net('Getting Today ready', 2.8),
    net('Keeping help near you for offline', 5.6),
    EnStep('Making SOS work without internet', sample: 1.8 * pace),
  ];
}

// ------------------------------------------------------------------------------------------------------- the timeline

/// When each part moves, in seconds from the press. The reading waits for the work: each object follows its thread in
/// only once its own work is done, and the brief comes only once all of it is (EN-05).
@immutable
class EnTimeline {
  const EnTimeline(this.things, this.lines, {this.settled = const [], this.ready = 0});

  final int things;
  final int lines;

  /// When object k's work was done, on this clock; infinity while it's still going; missing, done from the start.
  final List<double> settled;

  /// When all the work was done, the app's own included; infinity while any is still going.
  final double ready;

  /// Work still going this long after the press (seconds) is kept to finish later, so nobody waits forever (EN-08).
  static const backstop = 20.0;

  /// Object k leaves its edge, and lands round the a.
  double start(int k) => .30 + k * .20;
  double landed(int k) => start(k) + .60;
  double get gathered => things == 0 ? .6 : landed(things - 1);

  /// The a starts reading: object k's thread draws, then the object follows it in once its work is done.
  double get readStart => gathered + .55;
  double readAt(int k) => readStart + k * .24;
  double drawn(int k) => readAt(k) + .30;
  double follow(int k) => math.max(drawn(k), k < settled.length ? settled[k] : 0);
  double arrived(int k) => follow(k) + .42;
  double get readEnd {
    var end = readStart;
    for (var k = 0; k < things; k++) {
      end = math.max(end, arrived(k));
    }
    return end;
  }

  /// The brief: once everything is read and all the work is done, the a rises, the card comes, the lines write in.
  double get brief => math.max(readEnd, ready) + .2;
  double row(int j) => brief + .8 + j * .28;
  double get written => lines == 0 ? brief + .6 : row(lines - 1) + .45;

  /// Into Today: the a glides down onto the Ask orb, lands while the bar is still rising, rides it up, and lets go
  /// once the bar has settled, so there is only ever one a.
  double get handoff => written + (lines == 0 ? 1.4 : 1.7);
  static const flight = .9;

  /// Today holds its bar back this long, so it rises under the a just as it lands.
  static const barDelay = .9;
  double get landedOnOrb => handoff + .05 + flight;
  double get letGo => handoff + barDelay + .95;
  double get end => letGo + .2;
}

/// Which moment the atlas holds: the whole way in, the constellation (all of you, in one place), or the brief.
enum EnAt { play, orbit, brief }

// ------------------------------------------------------------------------------------------------------------- screen

class EnteringApp extends StatefulWidget {
  const EnteringApp({super.key, this.setup = EnSetup.priya, this.at = EnAt.play, this.steps});

  final EnSetup setup;
  final EnAt at;

  /// The work this way in does; the sample world's by default.
  final List<EnStep>? steps;

  @override
  State<EnteringApp> createState() => EnteringAppState();
}

@visibleForTesting
const enDisc = ValueKey('en-disc');

class EnteringAppState extends State<EnteringApp> with SingleTickerProviderStateMixin {
  /// In the real app, the person's own setup and its real work.
  late final LiveWorld? _live = context.getInheritedWidgetOfExactType<LiveWorld>();
  late final EnSetup _setup = _live == null ? widget.setup : liveEnSetup(_live);
  late final List<EnThing> _things = enThings(_setup);
  late final List<EnLine> _lines = enBrief(_setup);
  late final bool _tonight = enTonight(_setup);
  late final List<EnStep> _steps = widget.steps ?? (_live == null ? enSampleSteps(_setup) : liveEnSteps(_live, _setup));
  late final List<EnState> _work = List.filled(_steps.length, EnState.working);
  late final List<double> _settledAt = List.filled(_steps.length, 0);

  /// Each object's piece of work, by its place round the a; -1 where it has none.
  late final List<int> _stepOf = [for (final x in _things) _steps.indexWhere((s) => s.thing == x.kind)];
  late EnTimeline _tl = EnTimeline(_things.length, _lines.length);
  late final Ticker _ticker = createTicker(_tick);

  /// The way in's own clock (seconds), and the wall clock since the press.
  final _clock = ValueNotifier<double>(0);
  var _wall = 0.0;

  final _stackKey = GlobalKey();
  final _cardKey = GlobalKey();
  late final Widget _today = TodayHome(
    mode: _tonight ? TodayMode.night : TodayMode.firstTime,
    setup: _setup,
    waiting: 0,
    stackKey: _stackKey,
    barDelay: const Duration(milliseconds: 900),
  );

  var _started = false;
  var _still = false;
  var _done = false;
  var _beats = 0;
  Rect? _cardRect;
  Rect? _stackRect;

  @visibleForTesting
  double get t => _clock.value;
  @visibleForTesting
  EnTimeline get timeline => _tl;
  @visibleForTesting
  bool get done => _done;
  @visibleForTesting
  bool get still => _still;
  @visibleForTesting
  bool get ready => _ready;
  @visibleForTesting
  List<EnState> get work => List.unmodifiable(_work);

  bool get _ready => !_work.contains(EnState.working);
  int get _later => _work.where((w) => w == EnState.later).length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final motion = porcelainMotion(context) && !MediaQuery.accessibleNavigationOf(context);
    _still = !motion || widget.at == EnAt.brief;
    if (widget.at != EnAt.play) {
      // The atlas's held moments: the work is already done.
      _work.fillRange(0, _work.length, EnState.done);
      _retime();
      if (widget.at == EnAt.orbit) _clock.value = _tl.gathered + .3;
      return;
    }
    // Everything starts now, side by side, while the a wakes.
    for (final (i, step) in _steps.indexed) {
      if (step.run case final run?) {
        Future.sync(run).then((_) => _settle(i, EnState.done), onError: (Object _) => _settle(i, EnState.later));
      }
    }
    _retime();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _settle(int i, EnState to) {
    if (!mounted || _work[i] != EnState.working) return;
    _work[i] = to;
    _settledAt[i] = _clock.value;
    _retime();
    if (_still) setState(() {});
  }

  void _retime() {
    _tl = EnTimeline(
      _things.length,
      _lines.length,
      settled: [
        for (final i in _stepOf)
          if (i < 0) 0 else if (_work[i] == EnState.working) double.infinity else _settledAt[i],
      ],
      ready: _ready ? _settledAt.fold(0.0, math.max) : double.infinity,
    );
  }

  void _tick(Duration elapsed) {
    final now = elapsed.inMicroseconds / 1e6;
    final dt = (now - _wall).clamp(0.0, .1);
    _wall = now;
    for (final (i, step) in _steps.indexed) {
      if (_work[i] != EnState.working) continue;
      if (step.run == null && now >= step.sample) {
        _settle(i, step.sampleLater ? EnState.later : EnState.done);
      } else if (now >= EnTimeline.backstop) {
        _settle(i, EnState.later);
      }
    }
    if (_still) {
      if (_ready) _ticker.stop();
      return;
    }
    final t = _clock.value + dt;
    if (t >= _tl.end) {
      _ticker.stop();
      _clock.value = _tl.end;
      setState(() => _done = true);
      // Today has risen in place; in the real app, opened again, it opens on Today, not the way in again
      if (LiveWorld.read(context) case final live?) unawaited(live.save(SetupAt(_tonight ? 'TODAY' : 'G17')));
      return;
    }
    _clock.value = t;
    _beat();
  }

  /// A light tick as each object lands and as each is read; a firmer one when the ring is full.
  void _beat() {
    final t = this.t;
    var n = 0;
    for (var k = 0; k < _things.length; k++) {
      if (t >= _tl.landed(k)) n++;
      if (t >= _tl.arrived(k)) n++;
    }
    if (n <= _beats) return;
    final full = _beats < 2 * _things.length && n == 2 * _things.length;
    _beats = n;
    if (full) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  /// Object k's work is still going.
  bool _waits(int k) => _stepOf[k] >= 0 && _work[_stepOf[k]] == EnState.working;

  /// The work the a is waiting on once it has waited a moment: its words take the line under "All set".
  EnStep? _waitingOn(double t) {
    for (var k = 0; k < _things.length; k++) {
      if (_waits(k) && t >= _tl.drawn(k) + .5) return _steps[_stepOf[k]];
    }
    if (!_ready && t >= _tl.readEnd + .5) return _steps[_work.indexOf(EnState.working)];
    return null;
  }

  // ------------------------------------------------------------------------------------------------- where things are

  Offset _discAt(double t, _Geo g) {
    if (t < _tl.brief) return g.center;
    final k = PorcelainCurves.roll.transform(((t - _tl.brief) / .6).clamp(0, 1));
    return Offset.lerp(g.center, g.top, k)!;
  }

  double _discScale(double t, _Geo g) {
    final appear = .86 + .14 * _e(t / .5);
    if (t < _tl.brief) return g.s * appear;
    final k = PorcelainCurves.roll.transform(((t - _tl.brief) / .6).clamp(0, 1));
    return lerpDouble(g.s, _Geo.briefScale, k)!;
  }

  /// The thread from object k to the a: a soft curve ending on the ring.
  PathMetric _thread(int k, _Geo g) {
    final from = g.slots[k];
    final d = g.center - from;
    final to = g.center - d / d.distance * (g.ringR * g.s);
    final mid = Offset.lerp(from, to, .5)!;
    final perp = Offset(-d.dy, d.dx) / d.distance;
    final c = mid + perp * (d.distance * .22 * (k.isEven ? 1 : -1));
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(c.dx, c.dy, to.dx, to.dy);
    return path.computeMetrics().first;
  }

  /// The ring's 24 beads: each object fills its share in its colour as it arrives; work kept for later stays hollow.
  List<_Bead> _beads(double t, PorcelainColors c) {
    final n = _things.length;
    return [
      for (var j = 0; j < 24; j++)
        () {
          final k = j * n ~/ 24;
          final first = (k * 24 + n - 1) ~/ n;
          final pop = _still
              ? (_waits(k) ? 0.0 : 1.0)
              : ((t - _tl.arrived(k) - (j - first) * .035) / .2).clamp(0.0, 1.0);
          final later = _stepOf[k] >= 0 && _work[_stepOf[k]] == EnState.later;
          return (color: pop > 0 ? _things[k].tone.palette(c).print : null, pop: pop, hollow: later);
        }(),
    ];
  }

  void _measure() {
    if (!mounted) return;
    final me = context.findRenderObject();
    if (me is! RenderBox || !me.hasSize) return;
    Rect? rectOf(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return null;
      return box.localToGlobal(Offset.zero, ancestor: me) & box.size;
    }

    _cardRect ??= rectOf(_cardKey);
    _stackRect = rectOf(_stackKey) ?? _stackRect;
  }

  // ------------------------------------------------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (_still) return _stillPage(context, c);
    return ColoredBox(
      color: c.surface,
      child: LayoutBuilder(
        builder: (context, box) {
          final g = _Geo.of(context, box.biggest, _things.length, _gatherText);
          return ValueListenableBuilder<double>(
            valueListenable: _clock,
            builder: (context, t, _) {
              final into = widget.at == EnAt.play && t >= _tl.handoff;
              if (into && !_done) WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
              return Stack(
                children: [
                  if (into) KeyedSubtree(key: const ValueKey('en-today'), child: _today),
                  if (!_done) Positioned.fill(child: _overlay(context, c, g, t)),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// Every line that can sit under "All set", so the words' room is measured for the longest.
  (String, List<String>) get _gatherText => (
    EnWords.allSet(_setup.name),
    [EnWords.gathered, EnWords.reading(_things.length, _things.length), for (final s in _steps) s.label],
  );

  String get _briefTitle =>
      _lines.isEmpty ? EnWords.allSet(_setup.name) : (_tonight ? EnWords.tomorrow : EnWords.ready);

  String get _briefLine => _tonight
      ? EnWords.quietLine(dayClock(_setup.day.wake))
      : (_lines.isEmpty ? EnWords.nothing : EnWords.readyLine(_lines.length));

  Widget _overlay(BuildContext context, PorcelainColors c, _Geo g, double t) {
    final h = t - _tl.handoff;
    final inToday = h >= 0;
    final flow = (_wall % 1.1) / 1.1;
    final read = <int, (PathMetric, double, double, double?)>{};
    for (var k = 0; k < _things.length; k++) {
      if (t < _tl.readAt(k) || t >= _tl.arrived(k) + .02) continue;
      final q = ((t - _tl.readAt(k)) / .30).clamp(0.0, 1.0);
      final u = ((t - _tl.follow(k)) / .42).clamp(0.0, 1.0);
      // Still working: a bead runs along the drawn thread, from the object into the a.
      read[k] = (_thread(k, g), q, u, _waits(k) && q >= 1 ? flow : null);
    }

    // The a: where it is, how big, and its mood.
    var disc = _discAt(t, g);
    var scale = _discScale(t, g);
    var discOpacity = _e(t / .45);
    if (inToday) {
      final from = (_discAt(_tl.handoff, g), _discScale(_tl.handoff, g));
      final f = PorcelainCurves.roll.transform(((h - .05) / EnTimeline.flight).clamp(0, 1));
      // The orb rises with the bar (held back, then 0.9 s and 34 px), so the a lands on it where it is.
      final bar = PorcelainCurves.easeOutSoft.transform(((h - EnTimeline.barDelay) / .9).clamp(0, 1));
      final orb = g.orb + Offset(0, 34 * (1 - bar));
      final bend = Offset(lerpDouble(from.$1.dx, orb.dx, .5)! + g.w * .16, lerpDouble(from.$1.dy, orb.dy, .45)!);
      disc = _quad(from.$1, bend, orb, f);
      scale = lerpDouble(from.$2, PorcelainSize.orb / g.discD, f)!;
      discOpacity = 1 - ((t - _tl.letGo) / .15).clamp(0.0, 1.0);
    }
    final mood = t < _tl.landed(0) * .8 ? AMood.waking : (t < _tl.brief ? AMood.listening : AMood.happy);
    final started = [
      for (var k = 0; k < _things.length; k++)
        if (t >= _tl.start(k)) k,
    ].length;
    final lookK = t < _tl.readStart ? (started == 0 ? null : started - 1) : (read.keys.isEmpty ? null : read.keys.last);
    final lookAt = lookK == null ? .5 : (g.slots[lookK].dx / g.w).clamp(0.0, 1.0);
    final beadsFade = inToday ? 1 - (h / .4).clamp(0.0, 1.0) : 1.0;
    // Everything read, the app's own work still going: a light runs round the ring.
    final spin = !_ready && t >= _tl.readEnd + .3 ? (_wall % 1.6) / 1.6 : null;

    // The words under the constellation.
    final gatherOut = 1 - _e((t - _tl.brief) / .3);
    final title1 = _e((t - .7) / .5) * gatherOut;
    final line1 = _e((t - .9) / .5) * (1 - _e((t - _tl.readStart) / .25)) * gatherOut;
    final line2 = _e((t - _tl.readStart - .1) / .25) * gatherOut;
    final reading = [
      for (var k = 0; k < _things.length; k++)
        if (t >= _tl.readAt(k)) k,
    ].length;
    final waiting = _waitingOn(t);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The threads, and the ring's one pulse when everything's read.
        if (!inToday)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _WeavePainter(
                  threads: [
                    for (final e in read.entries)
                      (e.value.$1, e.value.$2, e.value.$3, _things[e.key].tone.palette(c).print, e.value.$4),
                  ],
                  ink: c.ink,
                  pulse: ((t - _tl.readEnd) / .7).clamp(0.0, 1.0),
                  center: g.center,
                  ring: g.ringR * g.s,
                ),
              ),
            ),
          ),
        // The objects: flying in, floating, then following their thread into the a once their work is done.
        for (var k = 0; k < _things.length; k++)
          if (t >= _tl.start(k) && t < _tl.arrived(k)) _object(context, g, k, t, read[k]),
        // All set: the words under the constellation.
        if (gatherOut > 0)
          Positioned(
            left: PorcelainSpace.s5,
            right: PorcelainSpace.s5,
            top: g.textTop,
            child: IgnorePointer(
              child: Column(
                children: [
                  _rise(
                    title1,
                    Semantics(
                      header: true,
                      liveRegion: true,
                      child: Text(
                        EnWords.allSet(_setup.name),
                        textAlign: TextAlign.center,
                        style: PorcelainText.greeting.copyWith(color: c.ink),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      _rise(
                        line1,
                        Text(
                          EnWords.gathered,
                          textAlign: TextAlign.center,
                          style: PorcelainText.body.copyWith(color: c.muted),
                        ),
                      ),
                      _rise(
                        line2,
                        AnimatedSwitcher(
                          duration: PorcelainTimes.quick,
                          child: Text(
                            waiting?.label ?? EnWords.reading(math.max(reading, 1), _things.length),
                            key: ValueKey(waiting?.label ?? 'reading'),
                            textAlign: TextAlign.center,
                            style: PorcelainText.body.copyWith(
                              color: c.muted,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        // The brief.
        if (t >= _tl.brief) Positioned.fill(child: _briefColumn(context, c, g, t)),
        // The a.
        Positioned(
          left: disc.dx - g.ringBox / 2,
          top: disc.dy - g.ringBox / 2,
          width: g.ringBox,
          height: g.ringBox,
          child: IgnorePointer(
            child: Opacity(
              opacity: discOpacity.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: scale,
                child: _Disc(
                  key: enDisc,
                  d: g.discD,
                  mood: mood,
                  lookAt: lookAt,
                  beads: _beads(t, c),
                  beadsOpacity: beadsFade,
                  spin: spin,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _object(BuildContext context, _Geo g, int k, double t, (PathMetric, double, double, double?)? thread) {
    final thing = _things[k];
    final slot = g.slots[k];
    final p = ((t - _tl.start(k)) / .60).clamp(0.0, 1.0);
    final e = PorcelainCurves.easeOutSoft.transform(p);
    final tilt = const [-.045, .035, -.03, .05, -.04, .03][k % 6];
    var at = Offset.lerp(g.starts[k], slot, e)!;
    // A soft arc on the way in, not a straight slide.
    final d = slot - g.starts[k];
    if (d.distance > 0) at += Offset(-d.dy, d.dx) / d.distance * (math.sin(math.pi * e) * 26 * (k.isEven ? 1 : -1));
    var size = g.s * lerpDouble(.82, 1, e)!;
    var angle = lerpDouble(k.isEven ? -.32 : .32, tilt, e)!;
    var opacity = (p * 3).clamp(0.0, 1.0);
    final following = thread != null && thread.$3 > 0;
    if (following) {
      final u = Curves.easeInCubic.transform(thread.$3);
      final m = thread.$1;
      at = m.getTangentForOffset(m.length * u)?.position ?? at;
      size *= lerpDouble(1, .28, u)!;
      angle = lerpDouble(tilt, 0, u)!;
      opacity *= 1 - ((thread.$3 - .65) / .35).clamp(0.0, 1.0);
    }
    // Its work still going: a soft band of its colour sweeps across it, like a skeleton.
    final sweep = !following && thread != null && thread.$2 >= 1 && _waits(k) ? (_wall % 1.3) / 1.3 : null;
    final tile = _Tile(thing, w: g.tileW, h: g.tileH, sweep: sweep);
    return Positioned(
      left: at.dx - g.tileW / 2,
      top: at.dy - g.tileH / 2,
      width: g.tileW,
      height: g.tileH,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            opacity: opacity,
            child: Transform.rotate(
              angle: angle,
              child: Transform.scale(
                scale: size,
                child: !following && p >= 1 ? Drift(amplitude: 2.5, phase: k * .17, child: tile) : tile,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The brief: the title, its line, and the card whose lines write themselves in. Still, the a sits in the top slot.
  Widget _briefColumn(BuildContext context, PorcelainColors c, _Geo g, double t, {bool still = false}) {
    final h = t - _tl.handoff;
    final out = still || h < 0 ? 1.0 : 1 - _e(h / .3);
    // The words come once the a has risen past them.
    final title = still ? 1.0 : _e((t - _tl.brief - .42) / .4);
    final line = still ? 1.0 : _e((t - _tl.brief - .52) / .4);
    final card = still ? 1.0 : _e((t - _tl.brief - .6) / .4);
    var cardOpacity = card;
    Matrix4? fly;
    if (!still && h >= 0) {
      cardOpacity = 1 - _e((h - .45) / .25);
      final from = _cardRect;
      final to = _stackRect;
      if (from != null && to != null) {
        final f = PorcelainCurves.roll.transform((h / .7).clamp(0.0, 1.0));
        final sc = lerpDouble(1, to.width / from.width, f)!;
        final dx = lerpDouble(0, to.left - from.left, f)!;
        final dy = lerpDouble(0, to.top + 20 - from.top, f)!;
        fly = Matrix4.translationValues(dx, dy, 0)..scaleByDouble(sc, sc, 1, 1);
      }
    }
    return IgnorePointer(
      ignoring: !still,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, g.briefTop, PorcelainSpace.s5, still ? 20 : 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: g.discArea,
              child: still
                  ? Center(
                      child: Transform.scale(
                        scale: _Geo.briefScale,
                        child: _Disc(
                          key: enDisc,
                          d: g.discD,
                          mood: AMood.happy,
                          beads: _beads(t, c),
                          semanticLabel: 'Read: ${_things.map((x) => '${x.label} ${x.value}').join(', ')}',
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 14),
            _rise(
              title * out,
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  _briefTitle,
                  textAlign: TextAlign.center,
                  style: PorcelainText.greeting.copyWith(color: c.ink),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _rise(
              line * out,
              Text(
                _briefLine,
                textAlign: TextAlign.center,
                style: PorcelainText.body.copyWith(color: c.muted),
              ),
            ),
            if (_lines.isNotEmpty) ...[
              const SizedBox(height: 22),
              Opacity(
                opacity: cardOpacity.clamp(0.0, 1.0),
                child: Transform(
                  transform: fly ?? Matrix4.translationValues(0, 24 * (1 - card), 0),
                  alignment: Alignment.topLeft,
                  child: KeyedSubtree(
                    key: _cardKey,
                    child: _card(context, c, t, still: still),
                  ),
                ),
              ),
            ],
            if (_later > 0) ...[const SizedBox(height: 16), _rise(card * out, _laterNote(c))],
          ],
        ),
      ),
    );
  }

  /// Work kept for later, said plainly: it finishes by itself, and its place in the app shows a skeleton till then.
  Widget _laterNote(PorcelainColors c) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 8),
            decoration: ShapeDecoration(
              shape: CircleBorder(side: BorderSide(color: PorcelainKind.later.palette(c).deep, width: 1.4)),
            ),
          ),
        ),
        TextSpan(text: EnWords.later(_later)),
      ],
    ),
    textAlign: TextAlign.center,
    style: PorcelainText.label.copyWith(color: c.muted),
  );

  Widget _card(BuildContext context, PorcelainColors c, double t, {required bool still}) => PorcelainCard(
    hero: true,
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (j, line) in _lines.indexed) ...[
          if (j > 0) Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.hairline),
          _Row(
            line,
            thing: _things.firstWhere((x) => x.kind == line.source),
            p: still ? 1 : ((t - _tl.row(j)) / .45).clamp(0.0, 1.0),
          ),
        ],
        const SizedBox(height: 14),
        Opacity(
          opacity: still ? 1 : _e((t - _tl.written + .15) / .35),
          child: Row(
            children: [
              RisoIcon(RisoGlyph.lock, size: 16, color: c.muted, printed: false),
              const SizedBox(width: 8),
              Expanded(
                child: Text(EnWords.onlyYou, style: PorcelainText.label.copyWith(color: c.muted)),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// Reduced motion or a screen reader: the same work, still. The a and its beads fill as each piece is done, the line
  /// says what it's doing, and Open Today waits until the app is ready; then the brief.
  Widget _stillPage(BuildContext context, PorcelainColors c) {
    final mq = MediaQuery.of(context);
    final ready = _ready;
    return PorcelainPage(
      body: LayoutBuilder(
        builder: (context, box) {
          final g = _Geo.of(context, box.biggest, _things.length, _gatherText);
          return Column(
            children: [
              Expanded(child: ready ? _briefColumn(context, c, g, _tl.end, still: true) : _settingUp(context, c, g)),
              Padding(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 4, PorcelainSpace.s5, 16 + mq.padding.bottom),
                child: dock(EnWords.open, ready ? () => to(context, _tonight ? 'NIGHT' : 'G17') : null),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _settingUp(BuildContext context, PorcelainColors c, _Geo g) {
    final i = _work.indexOf(EnState.working);
    final done = _work.length - _work.where((w) => w == EnState.working).length;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, g.briefTop, PorcelainSpace.s5, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: g.discArea,
            child: Center(
              child: Transform.scale(
                scale: _Geo.briefScale,
                child: _Disc(key: enDisc, d: g.discD, mood: AMood.listening, beads: _beads(0, c)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              EnWords.allSet(_setup.name),
              textAlign: TextAlign.center,
              style: PorcelainText.greeting.copyWith(color: c.ink),
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              i < 0 ? '' : _steps[i].label,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            EnWords.progress(done, _work.length),
            textAlign: TextAlign.center,
            style: PorcelainText.label.copyWith(color: c.muted, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

double _e(double x) => PorcelainCurves.easeOutSoft.transform(x.clamp(0.0, 1.0));

Offset _quad(Offset a, Offset b, Offset c, double t) => a * ((1 - t) * (1 - t)) + b * (2 * (1 - t) * t) + c * (t * t);

Widget _rise(double v, Widget child) => Opacity(
  opacity: v.clamp(0.0, 1.0),
  child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: child),
);

// ------------------------------------------------------------------------------------------------------------ geometry

/// Where everything sits on this phone: the constellation round the a (scaled down to fit when the words are large),
/// the a's place above the brief, and the Ask orb it lands on.
@immutable
class _Geo {
  const _Geo({
    required this.w,
    required this.padTop,
    required this.center,
    required this.s,
    required this.discD,
    required this.ringR,
    required this.tileW,
    required this.tileH,
    required this.slots,
    required this.starts,
    required this.textTop,
    required this.top,
    required this.briefTop,
    required this.orb,
  });

  static const briefScale = .8;
  static const tileH0 = 96.0;

  final double w;
  final double padTop;
  final Offset center;
  final double s;
  final double discD;
  final double ringR;
  final double tileW;
  final double tileH;
  final List<Offset> slots;
  final List<Offset> starts;
  final double textTop;
  final Offset top;
  final double briefTop;
  final Offset orb;

  double get ringBox => discD + 2 * 20;
  double get discArea => ringBox * briefScale;

  static _Geo of(BuildContext context, Size size, int n, (String, List<String>) words) {
    final mq = MediaQuery.of(context);
    final w = size.width;
    final h = size.height;
    final padTop = math.max(mq.padding.top, 16.0);
    final discD = (w * .24).clamp(84.0, 100.0);
    final ringR = discD / 2 + 14;
    final tileW = ((w - 40 - 2 * (ringR + 10)) / 2).clamp(84.0, 116.0);
    const tileH = tileH0;

    // The words under the constellation, measured at the person's text size.
    final scaler = mq.textScaler;
    double tall(String s, TextStyle st) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: st),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        textScaler: scaler,
      )..layout(maxWidth: w - 2 * PorcelainSpace.s5);
      final v = tp.height;
      tp.dispose();
      return v;
    }

    final textH =
        tall(words.$1, PorcelainText.greeting) +
        8 +
        words.$2.map((l) => tall(l, PorcelainText.body)).fold(0.0, math.max);
    final bottom = 28 + mq.padding.bottom;
    final stageTop = padTop + 52;
    final avail = h - bottom - stageTop;
    final natH = 2 * (ringR + 12 + tileH) + 8;
    const gap = 30.0;
    final s = math.min(1.0, math.max(.45, (avail - gap - textH) / natH));
    // The objects and the words below them, as one group a little above the middle.
    final top0 = stageTop + math.max(0.0, avail - natH * s - gap - textH) / 2 * .8;
    final center = Offset(w / 2, top0 + natH * s / 2);
    final textTop = top0 + natH * s + gap;

    final dxM = ringR + 10 + tileW / 2;
    final dxT = tileW / 2 + 6;
    final dy = ringR + 12 + tileH / 2;
    final named = <String, Offset>{
      'tl': Offset(-dxT, -dy),
      'tr': Offset(dxT, -dy),
      'mr': Offset(dxM, 0),
      'br': Offset(dxT, dy),
      'bl': Offset(-dxT, dy),
      'ml': Offset(-dxM, 0),
      'tc': Offset(0, -dy),
      'bc': Offset(0, dy),
    };
    final order = switch (n) {
      0 => const <String>[],
      1 => const ['tc'],
      2 => const ['ml', 'mr'],
      3 => const ['tc', 'br', 'bl'],
      4 => const ['tl', 'tr', 'br', 'bl'],
      5 => const ['tl', 'tr', 'mr', 'bc', 'ml'],
      _ => const ['tl', 'tr', 'mr', 'br', 'bl', 'ml'],
    };
    final slots = [for (final o in order) center + named[o]! * s];
    final far = math.max(w, h) * .75;
    final starts = [
      for (final o in order)
        () {
          final v = named[o]!;
          return center + v / v.distance * far;
        }(),
    ];

    final briefTop = padTop + 8;
    final ringBox = discD + 40;
    final top = Offset(w / 2, briefTop + ringBox * briefScale / 2);
    // The Ask orb, as the bar lays it out (PorcelainPage, PorcelainBar).
    final orb = Offset(
      w / 2,
      h - (28 + mq.padding.bottom * .5) - PorcelainSize.barH - 30 + (PorcelainSize.orb + 28) / 2,
    );
    return _Geo(
      w: w,
      padTop: padTop,
      center: center,
      s: s,
      discD: discD,
      ringR: ringR,
      tileW: tileW,
      tileH: tileH,
      slots: slots,
      starts: starts,
      textTop: textTop,
      top: top,
      briefTop: briefTop,
      orb: orb,
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- pieces

/// The a in its white disc, inside its ring of 24 beads.
class _Disc extends StatelessWidget {
  const _Disc({
    super.key,
    required this.d,
    required this.mood,
    this.lookAt,
    required this.beads,
    this.beadsOpacity = 1,
    this.spin,
    this.semanticLabel,
  });

  final double d;
  final AMood mood;
  final double? lookAt;
  final List<_Bead> beads;
  final double beadsOpacity;

  /// Where the light running round the ring is (0–1), while the app's own work finishes; null when it isn't.
  final double? spin;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: d + 40,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (beadsOpacity > 0)
              Positioned.fill(
                child: Opacity(
                  opacity: beadsOpacity,
                  child: CustomPaint(
                    painter: _BeadsPainter(beads, r: d / 2 + 14, empty: c.hairline, ink: c.ink, spin: spin),
                  ),
                ),
              ),
            Container(
              width: d,
              height: d,
              decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatOrb),
              alignment: Alignment.center,
              child: LivingA(mood: mood, size: d * .5, lookAt: lookAt, eyes: c.brandEyes),
            ),
          ],
        ),
      ),
    );
  }
}

/// One bead of the ring: its colour once filled, how far it has popped in, and whether its work is kept for later.
typedef _Bead = ({Color? color, double pop, bool hollow});

class _BeadsPainter extends CustomPainter {
  _BeadsPainter(this.beads, {required this.r, required this.empty, required this.ink, this.spin});

  final List<_Bead> beads;
  final double r;
  final Color empty;
  final Color ink;
  final double? spin;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = empty;
    final fill = Paint();
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final (j, b) in beads.indexed) {
      final a = -math.pi / 2 + j * 2 * math.pi / beads.length;
      final at = o + Offset(math.cos(a), math.sin(a)) * r;
      final color = b.color;
      if (color == null || b.pop <= 0) {
        canvas.drawCircle(at, 2.6, line);
        continue;
      }
      // A small pop as it fills: up past full, then settling. Kept for later: an open bead in its colour.
      final k = b.pop < .6 ? b.pop / .6 * 1.35 : 1.35 - (b.pop - .6) / .4 * .35;
      if (b.hollow) {
        canvas.drawCircle(at, 3 * k, ring..color = color);
      } else {
        canvas.drawCircle(at, 3.4 * k, fill..color = color);
      }
    }
    // The app's own work still finishing: a short light running round outside the beads.
    if (spin case final s?) {
      final a = -math.pi / 2 + s * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: o, radius: r + 9),
        a,
        .7,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = ink.withValues(alpha: .45),
      );
    }
  }

  @override
  bool shouldRepaint(_BeadsPainter old) => true;
}

/// The threads the a reads along, and the ring's one pulse once everything is read.
class _WeavePainter extends CustomPainter {
  _WeavePainter({
    required this.threads,
    required this.ink,
    required this.pulse,
    required this.center,
    required this.ring,
  });

  /// Each: the thread, how far it's drawn, how far its object has travelled, its colour, and where the bead running
  /// along it is while its work goes on (null once done).
  final List<(PathMetric, double, double, Color, double?)> threads;
  final Color ink;
  final double pulse;
  final Offset center;
  final double ring;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = ink.withValues(alpha: .45);
    for (final (m, q, u, color, flow) in threads) {
      if (u <= 0) {
        final end = m.length * PorcelainCurves.easeOutSoft.transform(q);
        canvas.drawPath(m.extractPath(0, end), line);
        final tip = m.getTangentForOffset(end)?.position;
        if (tip != null) canvas.drawCircle(tip, 4, Paint()..color = color);
        // Its work still going: a bead runs from the object into the a, again and again.
        if (flow != null) {
          final at = m.getTangentForOffset(m.length * Curves.easeInOut.transform(flow))?.position;
          final fade = math.sin(math.pi * flow).clamp(0.0, 1.0);
          if (at != null) canvas.drawCircle(at, 3.2, Paint()..color = color.withValues(alpha: fade));
        }
      } else {
        final from = m.length * Curves.easeInCubic.transform(u);
        canvas.drawPath(m.extractPath(from, m.length), line);
      }
    }
    if (pulse > 0 && pulse < 1) {
      final k = Curves.easeOut.transform(pulse);
      canvas.drawCircle(
        center,
        ring + 46 * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = ink.withValues(alpha: .2 * (1 - k)),
      );
    }
  }

  @override
  bool shouldRepaint(_WeavePainter old) => true;
}

/// One object you made in setup, as a small porcelain tile.
class _Tile extends StatelessWidget {
  const _Tile(this.thing, {required this.w, required this.h, this.sweep});

  final EnThing thing;
  final double w;
  final double h;

  /// Where the band sweeping across it is (0–1) while its work goes on; null once done.
  final double? sweep;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      width: w,
      height: h,
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          side: BorderSide(color: c.hairline),
        ),
        shadows: p.shadows.floatCard,
      ),
      foregroundDecoration: switch (sweep) {
        final s? => ShapeDecoration(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PorcelainRadius.card)),
          gradient: LinearGradient(
            begin: Alignment(lerpDouble(-3, 1, s)!, -.3),
            end: Alignment(lerpDouble(-1, 3, s)!, .3),
            colors: [
              const Color(0x00000000),
              thing.tone.palette(c).print.withValues(alpha: .32),
              const Color(0x00000000),
            ],
          ),
        ),
        null => null,
      },
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Art(thing, size: 30),
              const SizedBox(height: 8),
              Text(
                thing.value,
                maxLines: 1,
                style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700, height: 1.15),
              ),
              const SizedBox(height: 2),
              Text(thing.label, maxLines: 1, style: PorcelainText.label.copyWith(color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// An object's picture: its riso icon, the day's little sky, or the person's initial in blush.
class _Art extends StatelessWidget {
  const _Art(this.thing, {required this.size});

  final EnThing thing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = thing.tone.palette(c);
    if (thing.glyph case final g?) return RisoIcon(g, size: size, print: pal.print);
    if (thing.kind == EnKind.day) {
      return CustomPaint(
        size: Size(size * 1.3, size * .82),
        painter: _SkyArt(ink: c.ink, dawn: c.peachPrint, noon: c.skyPrint, dusk: c.lilacPrint),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: CircleBorder(side: BorderSide(color: pal.print, width: 1.5)),
        color: pal.fill,
      ),
      alignment: Alignment.center,
      child: Text(
        thing.value.characters.first,
        style: PorcelainText.label.copyWith(color: pal.deep, fontWeight: FontWeight.w700, height: 1),
        textScaler: TextScaler.noScaling,
      ),
    );
  }
}

/// Your day as a little sky: the dawn, noon and dusk prints a touch off the ink arc, the sun rising at its left end.
class _SkyArt extends CustomPainter {
  _SkyArt({required this.ink, required this.dawn, required this.noon, required this.dusk});

  final Color ink;
  final Color dawn;
  final Color noon;
  final Color dusk;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(3, 4, size.width - 6, (size.height - 5) * 2);
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final printR = r.shift(const Offset(1.6, 1.6));
    for (final (i, col) in [dawn, noon, dusk].indexed) {
      canvas.drawArc(printR, math.pi + i * math.pi / 3, math.pi / 3, false, band..color = col);
    }
    canvas.drawArc(
      r,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = ink,
    );
    final a = math.pi * 1.16;
    final sun = r.center + Offset(math.cos(a) * r.width / 2, math.sin(a) * r.height / 2);
    canvas.drawCircle(sun, 3.4, Paint()..color = dawn);
    canvas.drawCircle(
      sun,
      3.4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = ink,
    );
  }

  @override
  bool shouldRepaint(_SkyArt old) => old.ink != ink || old.dawn != dawn;
}

/// One line of the brief: its object's picture pops in, then the words write themselves in from the left.
class _Row extends StatelessWidget {
  const _Row(this.line, {required this.thing, required this.p});

  final EnLine line;
  final EnThing thing;
  final double p;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pop = Curves.easeOutBack.transform((p / .55).clamp(0.0, 1.0));
    final wipe = PorcelainCurves.easeOutSoft.transform(((p - .15) / .85).clamp(0.0, 1.0));
    return Semantics(
      container: true,
      label: '${line.title}. ${line.from}.',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Opacity(
            opacity: (p * 3).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: lerpDouble(.4, 1, pop)!,
              child: SizedBox(width: 42, height: 40, child: Center(child: _Art(thing, size: 28))),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRect(
              clipper: _Wipe(wipe),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.title,
                    style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(line.from, style: PorcelainText.label.copyWith(color: c.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Wipe extends CustomClipper<Rect> {
  _Wipe(this.f);
  final double f;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * f, size.height);

  @override
  bool shouldReclip(_Wipe old) => old.f != f;
}
