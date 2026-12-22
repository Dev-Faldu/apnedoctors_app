// MD17, tell us your day. Your day drawn as a sky: one arc from when you wake (the left horizon) to when you sleep
// (the right). Roll a wheel and the sun glides along the arc to that time while the time stands big under the dome;
// breakfast and dinner drop in as dashed beads we guessed (an hour after waking; three hours before sleep, as India's
// weekday dinner averages 8:14 pm, IKEA Cooking and Eating Report 2026), yours to change, and breakfast can be "usually
// skipped"; under the horizon a moon marks your quiet hours. It's the arc your medicines will sit on. The same for
// everyone, women and men: no default, line or guess depends on gender, and sleep is never counted or judged (2026
// surveys find women sleep later and less, and are tired of being told so). A night shift crosses midnight (MD17-01);
// the phone's sleep is read once with a yes, or the wheels if it has none (MD17-02); a night that looks unlikely is
// asked about, never used (MD17-03).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../kit.dart';

/// A time of day as people say it: "7:00 am", "12:30 am".
String dayClock(int minute) {
  final m = minute % 1440, h = m ~/ 60, min = m % 60;
  final hour = h % 12 == 0 ? 12 : h % 12;
  return '$hour:${min.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}

int _q15(num m) => ((m / 15).round() * 15) % 1440;

/// A person's day in minutes after midnight, read from when they wake, so a night shift simply crosses midnight
/// (MD17-01). Breakfast and dinner are guessed until the person sets them.
class DaySky {
  const DaySky({
    this.wake = 420,
    this.lunch = 810,
    this.sleep = 1410,
    this.breakfast,
    this.dinner,
    this.skipsBreakfast = false,
  });

  final int wake;
  final int lunch;
  final int sleep;
  final int? breakfast;
  final int? dinner;

  /// "I usually skip it": no breakfast bead; morning medicines sit at waking instead.
  final bool skipsBreakfast;

  /// Minutes after waking.
  int after(int minute) => (minute - wake) % 1440;

  /// How long the day is awake, in minutes (a day that ends where it starts is a whole day).
  int get span {
    final s = after(sleep);
    return s == 0 ? 1440 : s;
  }

  /// Where a time sits on the arc: 0 at waking, 1 at sleep.
  double t(int minute) => (after(minute) / span).clamp(0.0, 1.0);

  bool get crossesMidnight => wake + span > 1440;

  int get breakfastAt => breakfast ?? guessBreakfast(wake, lunch);
  int get dinnerAt => dinner ?? guessDinner(wake, lunch, sleep);

  /// An hour after waking, or halfway to lunch if lunch comes sooner.
  static int guessBreakfast(int wake, int lunch) {
    final toLunch = (lunch - wake) % 1440;
    return _q15(wake + math.min(60, toLunch ~/ 2));
  }

  /// Three hours before sleep, at least three hours after lunch and an hour before sleep; halfway when the afternoon is
  /// too short for both.
  static int guessDinner(int wake, int lunch, int sleep) {
    final l = (lunch - wake) % 1440;
    final s = (sleep - wake) % 1440 == 0 ? 1440 : (sleep - wake) % 1440;
    final lo = l + 180, hi = s - 60;
    final d = lo > hi ? (l + s) / 2 : (s - 180).clamp(lo, hi);
    return _q15(wake + d);
  }

  DaySky copyWith({int? wake, int? lunch, int? sleep, int? breakfast, int? dinner, bool? skipsBreakfast}) => DaySky(
    wake: wake ?? this.wake,
    lunch: lunch ?? this.lunch,
    sleep: sleep ?? this.sleep,
    breakfast: breakfast ?? this.breakfast,
    dinner: dinner ?? this.dinner,
    skipsBreakfast: skipsBreakfast ?? this.skipsBreakfast,
  );
}

/// What the phone's health app says about sleep, read once with a yes. [hours] null: nothing saved (MD17-02).
class PhoneSleep {
  const PhoneSleep({required this.wake, required this.sleep, required this.hours, this.nights = 14});
  const PhoneSleep.none() : wake = 0, sleep = 0, hours = null, nights = 0;

  final int wake;
  final int sleep;
  final double? hours;
  final int nights;

  /// Fewer than 4 or more than 13 hours a night is asked about, never used as it is (MD17-03).
  bool get unlikely => hours != null && (hours! < 4 || hours! > 13);
}

enum DayStep { wake, lunch, sleep, done }

/// The phone's answer when the person says yes, until Health Connect and HealthKit are wired.
const samplePhoneSleep = PhoneSleep(wake: 465, sleep: 45, hours: 7);

class YourDay extends StatefulWidget {
  const YourDay({super.key, this.step = DayStep.wake, this.day = const DaySky(), this.phone, this.fromPhone = false});

  final DayStep step;
  final DaySky day;

  /// An answer from the phone waiting to be looked at (none saved, or an unlikely night).
  final PhoneSleep? phone;

  /// Wake and sleep came from the phone: the sleep question is skipped.
  final bool fromPhone;

  @override
  State<YourDay> createState() => _YourDayState();
}

class _YourDayState extends State<YourDay> {
  late DayStep _step = widget.step;
  late DaySky _day = widget.day;
  late PhoneSleep? _phone = widget.phone;
  late bool _fromPhone = widget.fromPhone;
  late bool _setBreakfast = widget.day.breakfast != null;
  late bool _setDinner = widget.day.dinner != null;

  var _started = false;
  var _saving = false;
  String? _note;

  void _go(DayStep s) => setState(() => _step = s);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // in the real app, the day kept from before is where it starts
    final kept = LiveWorld.maybeOf(context)?.setup.day;
    if (kept == null) return;
    int? at(String k) => kept[k] is int ? kept[k] as int : null;
    _day = DaySky(
      wake: at('wake') ?? _day.wake,
      lunch: at('lunch') ?? _day.lunch,
      sleep: at('sleep') ?? _day.sleep,
      breakfast: at('breakfast'),
      dinner: at('dinner'),
      skipsBreakfast: kept['skips'] == true,
    );
    _setBreakfast = _day.breakfast != null;
    _setDinner = _day.dinner != null;
  }

  void _next() => switch (_step) {
    DayStep.wake => _go(DayStep.lunch),
    DayStep.lunch => _go(_fromPhone ? DayStep.done : DayStep.sleep),
    DayStep.sleep => _go(DayStep.done),
    DayStep.done => _keep(),
  };

  /// Looks right: kept for real in the real app, then on to ABHA.
  Future<void> _keep() async {
    final live = LiveWorld.read(context);
    if (live == null) return to(context, 'G13');
    if (_saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final d = _day;
    final wrong = await live.save(
      SaveDay(
        wake: d.wake,
        breakfast: d.skipsBreakfast ? null : d.breakfastAt,
        lunch: d.lunch,
        dinner: d.dinnerAt,
        sleep: d.sleep,
      ),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = wrong;
    });
    if (wrong == null) to(context, 'G13');
  }

  void _back() => switch (_step) {
    DayStep.wake => back(context),
    DayStep.lunch => _go(DayStep.wake),
    DayStep.sleep => _go(DayStep.lunch),
    DayStep.done => _go(_fromPhone ? DayStep.lunch : DayStep.sleep),
  };

  void _usePhone(PhoneSleep p) => setState(() {
    _day = _day.copyWith(wake: _q15(p.wake), sleep: _q15(p.sleep));
    _phone = null;
    _fromPhone = true;
    _step = DayStep.lunch;
  });

  Future<void> _askPhone() async {
    final yes = await showPorcelainSheet<bool>(context, builder: (context) => const _ReadOnce());
    if (yes != true || !mounted) return;
    final p = samplePhoneSleep;
    if (p.hours == null || p.unlikely) return setState(() => _phone = p);
    _usePhone(p);
  }

  Future<void> _change(String what, int from, int to, int now, ValueChanged<int> set, {bool skippable = false}) async {
    final picked = await showPorcelainSheet<int>(
      context,
      builder: (context) => _TimeSheet(what: what, from: from, to: to, now: now, skippable: skippable),
    );
    if (picked != null && mounted) set(picked);
  }

  String get _question => switch (_step) {
    DayStep.wake => 'When do you wake?',
    DayStep.lunch => 'When’s lunch?',
    DayStep.sleep => 'When do you sleep?',
    DayStep.done => 'Your day, drawn',
  };

  String get _line => switch (_step) {
    DayStep.wake => 'Your medicines will sit on this arc.',
    DayStep.lunch =>
      _fromPhone ? 'Your phone knows your nights. Lunch is yours.' : 'We guessed breakfast. Change it later.',
    DayStep.sleep => 'After midnight is fine too.',
    DayStep.done => 'Medicines land on it. Reminders stay quiet at night.',
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final motion = porcelainMotion(context);
    final rows = mq.size.height < 900 ? 3 : 5;
    final focus = switch (_step) {
      DayStep.wake => _day.wake,
      DayStep.lunch => _day.lunch,
      DayStep.sleep || DayStep.done => _day.sleep,
    };
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 24),
              children: [
                Entrance(
                  index: 0,
                  child: Row(
                    children: [
                      BackCircle(onPressed: _back),
                      const Spacer(),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Entrance(
                  index: 1,
                  child: DaySkyCard(
                    day: _day,
                    step: _step,
                    focus: focus,
                    breakfastGuessed: !_setBreakfast,
                    dinnerGuessed: !_setDinner,
                    showSleep: _step == DayStep.sleep || _step == DayStep.done || _fromPhone,
                  ),
                ),
                const SizedBox(height: 26),
                AnimatedSwitcher(
                  duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      for (final p in previous) Positioned(left: 0, right: 0, top: 0, child: p),
                      ?current,
                    ],
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(_question, style: PorcelainText.greeting.copyWith(color: c.ink)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _note ?? _line,
                          style: PorcelainText.body.copyWith(color: _note == null ? c.muted : c.ink),
                        ),
                        const SizedBox(height: 22),
                        _body(rows),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, math.max(mq.padding.bottom, 0) + 20),
            child: dock(_step == DayStep.done ? 'Looks right' : 'Next', _saving ? null : _next, busy: _saving),
          ),
        ],
      ),
    );
  }

  Widget _body(int rows) {
    final d = _day;
    switch (_step) {
      case DayStep.wake:
        final phone = _phone;
        final wheel = _TimeWheel(
          key: const ValueKey('wake'),
          label: 'When do you wake?',
          from: 0,
          count: 96,
          now: d.wake,
          rows: rows,
          onChanged: (m) => setState(() => _day = d.copyWith(wake: m)),
        );
        return Stacked([
          if (phone == null) ...[
            wheel,
            // the phone's sleep is read through Health Connect or HealthKit; the real app offers it once they're wired
            if (LiveWorld.maybeOf(context) == null)
              CapsuleButton(
                label: 'Use my phone’s sleep',
                icon: RisoGlyph.moon,
                tone: CapsuleTone.white,
                onPressed: _askPhone,
              ),
          ] else if (phone.hours == null) ...[
            const _Note(glyph: RisoGlyph.moon, text: 'Your phone has no sleep saved yet. Roll the wheel instead.'),
            wheel,
          ] else ...[
            _Unlikely(phone: phone, onYes: () => _usePhone(phone), onNo: () => setState(() => _phone = null)),
            wheel,
          ],
        ], gap: 16);
      case DayStep.lunch:
        final room = _fromPhone ? math.max(4, (d.span - 180) ~/ 15) : 57;
        return Stacked([
          _TimeWheel(
            key: const ValueKey('lunch'),
            label: 'When’s lunch?',
            from: d.wake + 60,
            count: room,
            now: d.lunch,
            rows: rows,
            onChanged: (m) => setState(() => _day = d.copyWith(lunch: m)),
          ),
          if (_fromPhone)
            _Note(
              glyph: RisoGlyph.moon,
              mint: true,
              text: 'From your phone: up about ${dayClock(d.wake)}, asleep about ${dayClock(d.sleep)}.',
            ),
        ], gap: 16);
      case DayStep.sleep:
        final first = d.lunch + 120;
        final count = math.max(1, (23 * 60 - d.after(first)) ~/ 15 + 1);
        return _TimeWheel(
          key: const ValueKey('sleep'),
          label: 'When do you sleep?',
          from: first,
          count: count,
          now: d.sleep,
          rows: rows,
          onChanged: (m) => setState(() => _day = d.copyWith(sleep: m)),
        );
      case DayStep.done:
        return Stacked([
          _Moments(
            day: d,
            breakfastGuessed: !_setBreakfast,
            dinnerGuessed: !_setDinner,
            onBreakfast: () => _change('Breakfast', d.wake, d.lunch - 30, d.breakfastAt, skippable: true, (m) {
              setState(() {
                _day = m < 0 ? d.copyWith(skipsBreakfast: true) : d.copyWith(breakfast: m, skipsBreakfast: false);
                _setBreakfast = true;
              });
            }),
            onDinner: () => _change('Dinner', d.lunch + 60, d.sleep - 30, d.dinnerAt, (m) {
              setState(() {
                _day = d.copyWith(dinner: m);
                _setDinner = true;
              });
            }),
          ),
          if (d.skipsBreakfast) const Txt.caption('Morning medicines sit at when you wake instead.', muted: true),
          if (d.crossesMidnight) const Txt.caption('Your day crosses midnight. Medicines follow it.', muted: true),
        ], gap: 14);
    }
  }
}

// ------------------------------------------------------------------------------------------------------------- the sky

/// The hero: the arc of your day on a white card, the sun riding it, the time big under the dome, the guessed meals as
/// dashed beads, and the quiet hours under the horizon.
class DaySkyCard extends StatefulWidget {
  const DaySkyCard({
    super.key,
    required this.day,
    required this.step,
    required this.focus,
    this.breakfastGuessed = true,
    this.dinnerGuessed = true,
    this.showSleep = true,
  });

  final DaySky day;
  final DayStep step;
  final int focus;
  final bool breakfastGuessed;
  final bool dinnerGuessed;
  final bool showSleep;

  @override
  State<DaySkyCard> createState() => _DaySkyCardState();
}

class _DaySkyCardState extends State<DaySkyCard> with TickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  late final _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// Done: the day plays once, wake to sleep, and the sun becomes the moon.
  late final _play = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (porcelainMotion(context)) {
      _spin.repeat();
      _draw.forward();
      if (widget.step == DayStep.done) _play.forward();
    } else {
      _draw.value = 1;
      _play.value = 1;
    }
  }

  @override
  void didUpdateWidget(DaySkyCard old) {
    super.didUpdateWidget(old);
    if (widget.step == DayStep.done && old.step != DayStep.done) {
      porcelainMotion(context) ? _play.forward(from: 0) : _play.value = 1;
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _draw.dispose();
    _play.dispose();
    super.dispose();
  }

  String get _said {
    final d = widget.day;
    String g(bool guessed) => guessed ? ', guessed' : '';
    return [
      'Your day. Up at ${dayClock(d.wake)}',
      if (widget.step != DayStep.wake)
        d.skipsBreakfast
            ? 'breakfast usually skipped'
            : 'breakfast ${dayClock(d.breakfastAt)}${g(widget.breakfastGuessed)}',
      if (widget.step != DayStep.wake) 'lunch ${dayClock(d.lunch)}',
      if (widget.showSleep) 'dinner ${dayClock(d.dinnerAt)}${g(widget.dinnerGuessed)}',
      if (widget.showSleep) 'asleep at ${dayClock(d.sleep)}',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final d = widget.day;
    final done = widget.step == DayStep.done;
    final target = done ? 1.0 : d.t(widget.focus);
    final moon = widget.step == DayStep.sleep ? 1.0 : 0.0;
    final big = done ? '${dayClock(d.wake)} – ${dayClock(d.sleep)}' : dayClock(widget.focus);
    return Semantics(
      label: _said,
      container: true,
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(PorcelainRadius.hero),
            border: Border.all(color: c.hairline),
            boxShadow: p.shadows.floatHero,
          ),
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 176,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: target),
                  duration: porcelainMotion(context) ? const Duration(milliseconds: 520) : Duration.zero,
                  curve: Curves.easeInOutCubic,
                  builder: (context, at, _) => TweenAnimationBuilder<double>(
                    tween: Tween(end: moon),
                    duration: porcelainMotion(context) ? PorcelainTimes.glide : Duration.zero,
                    builder: (context, m, _) => RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_spin, _draw, _play]),
                        builder: (context, _) {
                          final play = Curves.easeInOutCubic.transform(_play.value);
                          final sunAt = done ? play : at;
                          final moonness = done ? ((play - .8) / .2).clamp(0.0, 1.0) : m;
                          return CustomPaint(
                            painter: _SkyPainter(
                              day: d,
                              colours: c,
                              dawn: PorcelainKind.now.palette(c),
                              noon: PorcelainKind.visit.palette(c),
                              dusk: PorcelainKind.later.palette(c),
                              draw: Curves.easeOutCubic.transform(_draw.value),
                              sun: sunAt,
                              moon: moonness,
                              spin: _spin.value,
                              showMeals: widget.step != DayStep.wake,
                              showDinner: widget.showSleep,
                              breakfastGuessed: widget.breakfastGuessed,
                              dinnerGuessed: widget.dinnerGuessed,
                            ),
                            child: Align(
                              alignment: const Alignment(0, .5),
                              child: _BigTime(text: big, small: done),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _End(label: 'UP', time: dayClock(d.wake)),
                  ),
                  if (widget.showSleep) ...[
                    const Flexible(
                      child: FittedBox(fit: BoxFit.scaleDown, child: _Quiet()),
                    ),
                    Expanded(
                      child: _End(label: 'ASLEEP', time: dayClock(d.sleep), right: true),
                    ),
                  ] else
                    const Spacer(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The time big under the dome; a new time rolls up into place.
class _BigTime extends StatelessWidget {
  const _BigTime({required this.text, this.small = false});

  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final parts = text.split(' ');
    final style = (small ? PorcelainText.title : PorcelainText.display).copyWith(
      color: c.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1,
    );
    final words = small
        ? Text(text, style: style, maxLines: 1)
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: parts.first),
                TextSpan(
                  text: ' ${parts.last}',
                  style: PorcelainText.title.copyWith(color: c.muted, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            style: style,
            maxLines: 1,
          );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: small ? 180 : 220, maxHeight: 52),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AnimatedSwitcher(
          duration: porcelainMotion(context) ? const Duration(milliseconds: 180) : const Duration(microseconds: 1),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, .35), end: Offset.zero).animate(a),
              child: child,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(text), child: words),
        ),
      ),
    );
  }
}

/// A horizon end: UP 7:00 am at the left, ASLEEP 11:30 pm at the right.
class _End extends StatelessWidget {
  const _End({required this.label, required this.time, this.right = false});

  final String label;
  final String time;
  final bool right;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    // part of the drawing: at large text it shrinks to fit rather than break a word (the card's label says it all)
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: right ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            style: PorcelainText.caption.copyWith(color: c.muted, letterSpacing: 1.2, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            time,
            maxLines: 1,
            style: PorcelainText.row.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

/// The quiet hours, a small lilac moon pill under the horizon. Never a count of hours: sleep isn't scored here.
class _Quiet extends StatelessWidget {
  const _Quiet();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainKind.later.palette(c);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 11, 5),
      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RisoIcon(RisoGlyph.moon, size: 18, color: pal.deep),
          const SizedBox(width: 4),
          Text(
            'Quiet',
            style: PorcelainText.caption.copyWith(color: pal.deep, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required this.day,
    required this.colours,
    required this.dawn,
    required this.noon,
    required this.dusk,
    required this.draw,
    required this.sun,
    required this.moon,
    required this.spin,
    required this.showMeals,
    required this.showDinner,
    required this.breakfastGuessed,
    required this.dinnerGuessed,
  });

  final DaySky day;
  final PorcelainColors colours;
  final RolePalette dawn;
  final RolePalette noon;
  final RolePalette dusk;
  final double draw;
  final double sun;
  final double moon;
  final double spin;
  final bool showMeals;
  final bool showDinner;
  final bool breakfastGuessed;
  final bool dinnerGuessed;

  late double _horizon;
  late Offset _centre;
  late double _rx;
  late double _ry;

  Offset _at(double t) {
    final a = math.pi * (1 - t);
    return Offset(_centre.dx + _rx * math.cos(a), _horizon - _ry * math.sin(a));
  }

  @override
  void paint(Canvas canvas, Size size) {
    _horizon = size.height - 8;
    _centre = Offset(size.width / 2, _horizon);
    _rx = size.width / 2 - 18;
    _ry = size.height - 36;
    final ink = colours.ink;

    // the horizon, a hairline with a soft dotted ground under it
    canvas.drawLine(
      Offset(0, _horizon),
      Offset(size.width, _horizon),
      Paint()
        ..color = colours.hairlineStrong
        ..strokeWidth = 1,
    );

    // the arc: a pastel band, dawn to noon to dusk, with the ink line printed just off it (riso)
    final arc = Path();
    for (var i = 0; i <= 120; i++) {
      final p = _at(i / 120);
      i == 0 ? arc.moveTo(p.dx, p.dy) : arc.lineTo(p.dx, p.dy);
    }
    final metric = arc.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * draw);
    final band = Paint()
      ..shader = LinearGradient(colors: [dawn.print, noon.print, dusk.print]).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(drawn.shift(const Offset(2.5, 2.5)), band);
    canvas.drawPath(
      drawn,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    if (draw < 1) return;

    // the meals on the arc: lunch set; breakfast and dinner guessed (dashed, turning) until set
    if (showMeals) {
      if (!day.skipsBreakfast) _bead(canvas, _at(day.t(day.breakfastAt)), dawn, guessed: breakfastGuessed);
      _bead(canvas, _at(day.t(day.lunch)), noon, guessed: false);
    }
    if (showDinner) _bead(canvas, _at(day.t(day.dinnerAt)), dusk, guessed: dinnerGuessed);

    // the sun (or the moon), clipped at the horizon so it rises and sets
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-40, -40, size.width + 40, _horizon));
    final lift = 13 * (1 - math.sin(math.pi * sun.clamp(0.0, 1.0)));
    _body(canvas, _at(sun) - Offset(0, lift));
    canvas.restore();
  }

  void _bead(Canvas canvas, Offset at, RolePalette pal, {required bool guessed}) {
    const r = 9.0;
    if (guessed) {
      canvas.drawCircle(at, r, Paint()..color = colours.card);
      final dash = Paint()
        ..color = colours.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a0 = spin * 2 * math.pi + i * math.pi / 4;
        canvas.drawArc(Rect.fromCircle(center: at, radius: r), a0, math.pi / 7, false, dash);
      }
      return;
    }
    canvas.drawCircle(at + const Offset(1.5, 1.5), r, Paint()..color = pal.print);
    canvas.drawCircle(at, r, Paint()..color = colours.card);
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..color = colours.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(at, 3, Paint()..color = colours.ink);
  }

  void _body(Canvas canvas, Offset at) {
    const r = 19.0;
    final ink = Paint()
      ..color = colours.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // the sun's disc narrows into the moon's crescent: an offset circle bites in as [moon] grows
    final disc = Path()..addOval(Rect.fromCircle(center: at, radius: r));
    final shape = moon <= 0
        ? disc
        : Path.combine(
            PathOperation.difference,
            disc,
            Path()
              ..addOval(Rect.fromCircle(center: at + Offset(r * (1.6 - .9 * moon), -r * .45 * moon), radius: r * .92)),
          );
    final printColour = Color.lerp(dawn.print, dusk.print, moon)!;
    canvas.drawPath(shape.shift(const Offset(3, 3)), Paint()..color = printColour);
    canvas.drawPath(shape, Paint()..color = colours.card.withValues(alpha: .35));
    // rays fade as it turns into the moon
    final rays = 1 - moon;
    if (rays > 0) {
      final ray = Paint()
        ..color = colours.ink.withValues(alpha: rays)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a = spin * 2 * math.pi + i * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(at + d * (r + 5), at + d * (r + 10), ray);
      }
    }
    canvas.drawPath(shape, ink);
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.draw != draw ||
      old.sun != sun ||
      old.moon != moon ||
      old.spin != spin ||
      old.day != day ||
      old.showMeals != showMeals ||
      old.showDinner != showDinner ||
      old.breakfastGuessed != breakfastGuessed ||
      old.dinnerGuessed != dinnerGuessed ||
      old.colours != colours;
}

// ------------------------------------------------------------------------------------------------------------ wheels

/// One wheel of quarter hours from [from], [count] rows, rolled to [now].
class _TimeWheel extends StatelessWidget {
  const _TimeWheel({
    super.key,
    required this.label,
    required this.from,
    required this.count,
    required this.now,
    required this.rows,
    required this.onChanged,
  });

  final String label;
  final int from;
  final int count;
  final int now;
  final int rows;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final at = (((now - from) % 1440) ~/ 15).clamp(0, count - 1);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 240),
        child: WheelPicker(
          count: count,
          selected: at,
          label: (i) => dayClock(from + i * 15),
          semanticLabel: label,
          rows: rows,
          tabular: true,
          onChanged: (i) => onChanged((from + i * 15) % 1440),
        ),
      ),
    );
  }
}

/// A sheet with one wheel, for changing a guessed meal.
class _TimeSheet extends StatefulWidget {
  const _TimeSheet({
    required this.what,
    required this.from,
    required this.to,
    required this.now,
    this.skippable = false,
  });

  final String what;
  final int from;
  final int to;
  final int now;

  /// Breakfast: "I usually skip it" answers -1.
  final bool skippable;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late int _now = widget.now;

  @override
  Widget build(BuildContext context) {
    final count = math.max(1, ((widget.to - widget.from) % 1440) ~/ 15 + 1);
    return Stacked([
      Txt.title(widget.what),
      _TimeWheel(
        label: widget.what,
        from: widget.from,
        count: count,
        now: _now,
        rows: MediaQuery.sizeOf(context).height < 700 ? 3 : 5,
        onChanged: (m) => _now = m,
      ),
      CapsuleButton(
        label: 'Set ${widget.what.toLowerCase()}',
        expand: true,
        onPressed: () => Navigator.of(context).pop(_now),
      ),
      if (widget.skippable)
        Center(
          child: TextLink(label: 'I usually skip it', onPressed: () => Navigator.of(context).pop(-1)),
        ),
    ], gap: 18);
  }
}

// ------------------------------------------------------------------------------------------------------------- notes

/// The yes before the phone's sleep is read: once, and only when and how long.
class _ReadOnce extends StatelessWidget {
  const _ReadOnce();

  @override
  Widget build(BuildContext context) => Stacked([
    const IconCircle(glyph: RisoGlyph.moon, kind: PorcelainKind.later),
    const Txt.title('Read your sleep once?'),
    const Txt.sub(
      'From your phone’s health app: when you fell asleep and woke, the last 14 nights. Nothing else, and only now.',
      muted: true,
    ),
    CapsuleButton(label: 'Read once', expand: true, onPressed: () => Navigator.of(context).pop(true)),
    Center(
      child: TextLink(label: 'Not now', onPressed: () => Navigator.of(context).pop(false)),
    ),
  ], gap: 14);
}

class _Note extends StatelessWidget {
  const _Note({required this.glyph, required this.text, this.mint = false});

  final RisoGlyph glyph;
  final String text;
  final bool mint;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = mint ? PorcelainKind.report.palette(c) : PorcelainKind.later.palette(c);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(PorcelainRadius.tileIcon)),
      child: Row(
        children: [
          RisoIcon(glyph, size: 22, color: pal.deep),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: PorcelainText.sub.copyWith(color: pal.deep, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// MD17-03: a night that looks unlikely is asked about, never used as it is.
class _Unlikely extends StatelessWidget {
  const _Unlikely({required this.phone, required this.onYes, required this.onNo});

  final PhoneSleep phone;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            RisoIcon(RisoGlyph.moon, size: 22, color: c.warningDeep),
            const SizedBox(width: 10),
            Expanded(child: Txt.row('Your phone says asleep ${dayClock(phone.sleep)}, up ${dayClock(phone.wake)}.')),
          ],
        ),
        const Txt.sub('Is that your usual night? We use it only if you say so.', muted: true),
        Wrapped([
          CapsuleButton(label: 'Yes, use it', onPressed: onYes),
          CapsuleButton(label: 'I’ll set them', tone: CapsuleTone.white, onPressed: onNo),
        ]),
      ], gap: 10),
    );
  }
}

/// The five moments, read back: guessed ones say so and open a wheel.
class _Moments extends StatelessWidget {
  const _Moments({
    required this.day,
    required this.breakfastGuessed,
    required this.dinnerGuessed,
    required this.onBreakfast,
    required this.onDinner,
  });

  final DaySky day;
  final bool breakfastGuessed;
  final bool dinnerGuessed;
  final VoidCallback onBreakfast;
  final VoidCallback onDinner;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final large = MediaQuery.textScalerOf(context).scale(16) > 24;
    Widget row(String what, int? minute, {bool guessed = false, VoidCallback? onTap}) => Pressable(
      onTap: onTap,
      semanticLabel:
          '$what ${minute == null ? 'usually skipped' : dayClock(minute)}${guessed ? ', we guessed. Change it' : ''}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Flex(
          direction: large ? Axis.vertical : Axis.horizontal,
          crossAxisAlignment: large ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            if (large) Txt.row(what) else Expanded(child: Txt.row(what)),
            if (large) const SizedBox(height: 4),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                if (guessed) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: c.hairlineStrong),
                    ),
                    child: Text('Guessed', style: PorcelainText.caption.copyWith(color: c.muted)),
                  ),
                  const SizedBox(width: 10),
                ],
                Text(
                  minute == null ? 'Usually skipped' : dayClock(minute),
                  style: PorcelainText.row.copyWith(
                    color: minute == null ? c.muted : c.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (onTap != null) ...[const SizedBox(width: 6), RisoIcon(RisoGlyph.forward, size: 18, color: c.faint)],
              ],
            ),
          ],
        ),
      ),
    );
    final rows = [
      row('Up', day.wake),
      row('Breakfast', day.skipsBreakfast ? null : day.breakfastAt, guessed: breakfastGuessed, onTap: onBreakfast),
      row('Lunch', day.lunch),
      row('Dinner', day.dinnerAt, guessed: dinnerGuessed, onTap: onDinner),
      row('Asleep', day.sleep),
    ];
    return PorcelainCard(
      padding: const EdgeInsets.fromLTRB(18, 4, 14, 4),
      child: Column(
        children: [
          for (final (i, r) in rows.indexed) ...[if (i > 0) Container(height: 1, color: c.hairline), r],
        ],
      ),
    );
  }
}
