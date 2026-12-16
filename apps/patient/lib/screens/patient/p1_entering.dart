// EN, entering the app: "Your brief is ready". The setup's last button presses and the screen clears to white; the a
// wakes in its white disc. Everything you made in setup floats in round it as small porcelain objects (your day's sky,
// your blood group, your strips, who to call, the words you said, your papers home): all of you, in one place. Then the
// a reads them one by one: a thread draws from each object to the a, the object follows it in, and the a's ring of
// beads fills in that object's colour. Read, the a smiles and writes your first brief, each line saying what it came
// from. Then it glides down into the Ask orb in the middle of the bar, and Today rises round it, the brief landing on
// its float stack (G17). A tap skips straight to the landing; reduced motion or a screen reader gets the brief, still,
// with Open Today. The brief is built on the phone from the answers alone, in fixed sentences, so it never waits for the
// network or a model (EN-03).

import 'dart:math' as math;
import 'dart:ui' show PathMetric, lerpDouble;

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
  static const skip = 'Skip';
}

// ------------------------------------------------------------------------------------------------------- the timeline

/// When each part moves, in seconds from the press.
@immutable
class EnTimeline {
  const EnTimeline(this.things, this.lines);

  final int things;
  final int lines;

  /// Object k leaves its edge, and lands round the a.
  double start(int k) => .30 + k * .20;
  double landed(int k) => start(k) + .60;
  double get gathered => things == 0 ? .6 : landed(things - 1);

  /// The a starts reading: object k's thread draws, then the object follows it in.
  double get readStart => gathered + .55;
  double readAt(int k) => readStart + k * .24;
  double arrived(int k) => readAt(k) + .72;
  double get readEnd => things == 0 ? readStart : arrived(things - 1);

  /// The brief: the a rises, the card comes, the lines write in one by one.
  double get brief => readEnd + .2;
  double row(int j) => brief + .65 + j * .28;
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
  const EnteringApp({super.key, this.setup = EnSetup.priya, this.at = EnAt.play});

  final EnSetup setup;
  final EnAt at;

  @override
  State<EnteringApp> createState() => EnteringAppState();
}

@visibleForTesting
const enDisc = ValueKey('en-disc');

class EnteringAppState extends State<EnteringApp> with SingleTickerProviderStateMixin {
  late final List<EnThing> _things = enThings(widget.setup);
  late final List<EnLine> _lines = enBrief(widget.setup);
  late final bool _tonight = enTonight(widget.setup);
  late final EnTimeline _tl = EnTimeline(_things.length, _lines.length);
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_tl.end * 1000).round()),
  );
  final _stackKey = GlobalKey();
  final _cardKey = GlobalKey();
  late final Widget _today = TodayHome(
    mode: _tonight ? TodayMode.night : TodayMode.firstTime,
    waiting: 0,
    stackKey: _stackKey,
    barDelay: const Duration(milliseconds: 900),
  );

  var _started = false;
  var _still = false;
  var _done = false;
  var _beats = 0;
  _Geo? _geo;
  Rect? _cardRect;
  Rect? _stackRect;

  /// Skipped: where the a was, and whether the brief had been written yet.
  (Offset, double)? _skipFrom;
  var _skippedEarly = false;

  @visibleForTesting
  double get t => _clock.value * _tl.end;
  @visibleForTesting
  EnTimeline get timeline => _tl;
  @visibleForTesting
  bool get done => _done;
  @visibleForTesting
  bool get still => _still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final motion = porcelainMotion(context) && !MediaQuery.accessibleNavigationOf(context);
    _still = !motion || widget.at == EnAt.brief;
    if (_still) return;
    if (widget.at == EnAt.orbit) {
      _clock.value = (_tl.gathered + .3) / _tl.end;
      return;
    }
    _clock
      ..addListener(_beat)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) setState(() => _done = true);
      })
      ..forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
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
    if (_skipFrom != null) return;
    if (full) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _skip() {
    if (widget.at != EnAt.play || _still || _done) {
      to(context, _tonight ? 'NIGHT' : 'G17');
      return;
    }
    final g = _geo;
    final t = this.t;
    if (g == null || t >= _tl.handoff) return;
    _skipFrom = (_discAt(t, g), _discScale(t, g));
    _skippedEarly = t < _tl.written;
    _clock
      ..value = _tl.handoff / _tl.end
      ..forward();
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

  /// The ring's 24 beads: each object fills its share in its colour as it arrives.
  List<(Color?, double)> _beads(double t, PorcelainColors c) {
    final n = _things.length;
    return [
      for (var j = 0; j < 24; j++)
        () {
          final k = j * n ~/ 24;
          final first = (k * 24 + n - 1) ~/ n;
          final pop = _still ? 1.0 : ((t - _tl.arrived(k) - (j - first) * .035) / .2).clamp(0.0, 1.0);
          return (pop > 0 ? _things[k].tone.palette(c).print : null, pop);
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
          final g = _geo = _Geo.of(context, box.biggest, _things.length, _gatherText(context));
          return AnimatedBuilder(
            animation: _clock,
            builder: (context, _) {
              final t = this.t;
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

  (String, String, String) _gatherText(BuildContext context) =>
      (EnWords.allSet(widget.setup.name), EnWords.gathered, EnWords.reading(_things.length, _things.length));

  String get _briefTitle =>
      _lines.isEmpty ? EnWords.allSet(widget.setup.name) : (_tonight ? EnWords.tomorrow : EnWords.ready);

  String get _briefLine => _tonight
      ? EnWords.quietLine(dayClock(widget.setup.day.wake))
      : (_lines.isEmpty ? EnWords.nothing : EnWords.readyLine(_lines.length));

  Widget _overlay(BuildContext context, PorcelainColors c, _Geo g, double t) {
    final h = t - _tl.handoff;
    final inToday = h >= 0;
    final read = <int, (PathMetric, double, double)>{};
    for (var k = 0; k < _things.length; k++) {
      final q = ((t - _tl.readAt(k)) / .30).clamp(0.0, 1.0);
      final u = ((t - _tl.readAt(k) - .30) / .42).clamp(0.0, 1.0);
      if (t >= _tl.readAt(k) && t < _tl.arrived(k) + .02) read[k] = (_thread(k, g), q, u);
    }

    // The a: where it is, how big, and its mood.
    var disc = _discAt(t, g);
    var scale = _discScale(t, g);
    var discOpacity = _e(t / .45);
    if (inToday) {
      final from = _skipFrom ?? (_discAt(_tl.handoff, g), _discScale(_tl.handoff, g));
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
    final beadsFade = inToday ? (_skippedEarly ? 0.0 : 1 - (h / .4).clamp(0.0, 1.0)) : 1.0;

    // The words under the constellation.
    final gatherOut = 1 - _e((t - _tl.brief) / .3);
    final title1 = _e((t - .7) / .5) * gatherOut;
    final line1 = _e((t - .9) / .5) * (1 - _e((t - _tl.readStart) / .25)) * gatherOut;
    final line2 = _e((t - _tl.readStart - .1) / .25) * gatherOut;
    final reading = [
      for (var k = 0; k < _things.length; k++)
        if (t >= _tl.readAt(k)) k,
    ].length;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: Stack(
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
                        (e.value.$1, e.value.$2, e.value.$3, _things[e.key].tone.palette(c).print),
                    ],
                    ink: c.ink,
                    pulse: ((t - _tl.readEnd) / .7).clamp(0.0, 1.0),
                    center: g.center,
                    ring: g.ringR * g.s,
                  ),
                ),
              ),
            ),
          // The objects: flying in, floating, then following their thread into the a.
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
                          EnWords.allSet(widget.setup.name),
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
                          Text(
                            EnWords.reading(math.max(reading, 1), _things.length),
                            textAlign: TextAlign.center,
                            style: PorcelainText.body.copyWith(
                              color: c.muted,
                              fontFeatures: const [FontFeature.tabularFigures()],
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
                  ),
                ),
              ),
            ),
          ),
          if (!inToday)
            Positioned(
              top: g.padTop,
              right: 8,
              child: Opacity(
                opacity: _e((t - .4) / .4),
                child: TextLink(label: EnWords.skip, onPressed: _skip),
              ),
            ),
        ],
      ),
    );
  }

  Widget _object(BuildContext context, _Geo g, int k, double t, (PathMetric, double, double)? thread) {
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
    if (thread != null && thread.$3 > 0) {
      final u = Curves.easeInCubic.transform(thread.$3);
      final m = thread.$1;
      at = m.getTangentForOffset(m.length * u)?.position ?? at;
      size *= lerpDouble(1, .28, u)!;
      angle = lerpDouble(tilt, 0, u)!;
      opacity *= 1 - ((thread.$3 - .65) / .35).clamp(0.0, 1.0);
    }
    final tile = _Tile(thing, w: g.tileW, h: g.tileH);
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
                child: thread == null && p >= 1 ? Drift(amplitude: 2.5, phase: k * .17, child: tile) : tile,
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
    final out = still || h < 0 ? 1.0 : (_skippedEarly ? 0.0 : 1 - _e(h / .3));
    final title = still ? 1.0 : _e((t - _tl.brief - .2) / .45);
    final line = still ? 1.0 : _e((t - _tl.brief - .32) / .45);
    final card = still ? 1.0 : _e((t - _tl.brief - .45) / .4);
    var cardOpacity = card;
    Matrix4? fly;
    if (!still && h >= 0) {
      final from = _cardRect;
      final to = _stackRect;
      if (_skippedEarly || from == null || to == null) {
        cardOpacity = _skippedEarly ? 0 : 1 - _e((h - .45) / .25);
      } else {
        final f = PorcelainCurves.roll.transform((h / .7).clamp(0.0, 1.0));
        final sc = lerpDouble(1, to.width / from.width, f)!;
        final dx = lerpDouble(0, to.left - from.left, f)!;
        final dy = lerpDouble(0, to.top + 20 - from.top, f)!;
        fly = Matrix4.translationValues(dx, dy, 0)..scaleByDouble(sc, sc, 1, 1);
        cardOpacity = 1 - _e((h - .45) / .25);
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
                liveRegion: !still,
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
          ],
        ),
      ),
    );
  }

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

  Widget _stillPage(BuildContext context, PorcelainColors c) {
    final mq = MediaQuery.of(context);
    return PorcelainPage(
      body: LayoutBuilder(
        builder: (context, box) {
          final g = _geo = _Geo.of(context, box.biggest, _things.length, _gatherText(context));
          return Column(
            children: [
              Expanded(child: _briefColumn(context, c, g, _tl.end, still: true)),
              Padding(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 4, PorcelainSpace.s5, 16 + mq.padding.bottom),
                child: dock(EnWords.open, () => to(context, _tonight ? 'NIGHT' : 'G17')),
              ),
            ],
          );
        },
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

  static _Geo of(BuildContext context, Size size, int n, (String, String, String) words) {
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
        math.max(tall(words.$2, PorcelainText.body), tall(words.$3, PorcelainText.body));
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
    this.semanticLabel,
  });

  final double d;
  final AMood mood;
  final double? lookAt;
  final List<(Color?, double)> beads;
  final double beadsOpacity;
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
                    painter: _BeadsPainter(beads, r: d / 2 + 14, empty: c.hairline),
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

class _BeadsPainter extends CustomPainter {
  _BeadsPainter(this.beads, {required this.r, required this.empty});

  final List<(Color?, double)> beads;
  final double r;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = empty;
    final fill = Paint();
    for (final (j, (color, pop)) in beads.indexed) {
      final a = -math.pi / 2 + j * 2 * math.pi / beads.length;
      final at = o + Offset(math.cos(a), math.sin(a)) * r;
      if (color == null || pop <= 0) {
        canvas.drawCircle(at, 2.6, line);
        continue;
      }
      // A small pop as it fills: up past full, then settling.
      final k = pop < .6 ? pop / .6 * 1.35 : 1.35 - (pop - .6) / .4 * .35;
      canvas.drawCircle(at, 3.4 * k, fill..color = color);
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

  /// Each: the thread, how far it's drawn, how far its object has travelled, its colour.
  final List<(PathMetric, double, double, Color)> threads;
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
    for (final (m, q, u, color) in threads) {
      if (u <= 0) {
        final end = m.length * PorcelainCurves.easeOutSoft.transform(q);
        canvas.drawPath(m.extractPath(0, end), line);
        final tip = m.getTangentForOffset(end)?.position;
        if (tip != null) canvas.drawCircle(tip, 4, Paint()..color = color);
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
  const _Tile(this.thing, {required this.w, required this.h});

  final EnThing thing;
  final double w;
  final double h;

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
