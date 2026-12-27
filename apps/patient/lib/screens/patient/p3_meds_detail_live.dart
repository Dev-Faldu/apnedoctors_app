// Three medicines the doctor writes in more detail (plan/deep/05-medicines.md MD7–MD9; look: porcelain/system/6c):
// doses in steps (MD7), the gap between drops or puffs (MD8, MD8-set) and injection sites taken in turn (MD9). Every
// amount, gap and site is the doctor's own, written on the pad (P18) and kept on the server (`pad_save_line`); the
// person's own gap only when the doctor wrote none, from what their doctor or pharmacist told them. Nothing is rounded,
// moved, filled in or made up.
part of 'p3_meds_live.dart';

/// The medicine a detail page is for: the one open (MD5), else the first that has this detail (a reminder tapped).
Medicine? _detailOf(BuildContext context, MedsView v, bool Function(RxItem i) has) {
  final open = v.medicine(_medsOf(context).medKey ?? '');
  if (open != null && has(open.item)) return open;
  return v.medicines.where((m) => has(m.item) && !m.doneBy(istDay(clock.now()))).firstOrNull;
}

/// Nothing of this kind on their list: said plainly, with the way back.
Widget _noneWritten(BuildContext context, String title, String line, RisoGlyph glyph) => FullMoment(
  hero: ACircle(child: RisoIcon(glyph, size: 56)),
  title: title,
  line: line,
  onClose: () => back(context),
  actions: [dock('Back to your day', () => back(context))],
);

// ------------------------------------------------------------------------------------------------------ MD7 steps

/// Each step with its first and last day, from the day the course began (MD7).
List<(RxStep, DateTime, DateTime)> stepDays(Medicine m) {
  final out = <(RxStep, DateTime, DateTime)>[];
  var from = m.startDay;
  for (final s in m.item.steps) {
    final to = from.add(Duration(days: s.days - 1));
    out.add((s, from, to));
    from = to.add(const Duration(days: 1));
  }
  return out;
}

/// "26 Dec", "26–28 Dec", "30 Dec–1 Jan".
String _span(DateTime a, DateTime b) {
  String d(DateTime x) => '${x.day} ${BookCopy.chipMonth(x)}';
  if (a == b) return d(a);
  if (a.month == b.month) return '${a.day}–${d(b)}';
  return '${d(a)}–${d(b)}';
}

abstract final class StepCopy {
  static String title(String name) => '$name, in steps';
  static String today(int step, int of) => 'Today, step $step of $of';
  static String startsOn(DateTime day) => 'Starts ${BookCopy.date(day)}';
  static String ended(DateTime day) => 'The last step ended ${BookCopy.date(day)}';
  static String exactly(String? by) => 'exactly as ${by ?? 'your doctor'} wrote';
  static const tomorrow = 'Tomorrow';
  static String fromTomorrow(String dose) => 'From tomorrow it’s $dose. Your reminders follow it on their own.';
  static const next = 'The next step';
  static String fromDay(DateTime day, String dose) => 'From ${BookCopy.date(day)} it’s $dose.';
  static const last = 'The last step';
  static String endsOn(DateTime day) => 'This is the last step. The course ends ${BookCopy.date(day)}.';
  static String follow(String? by) => 'We follow ${by ?? 'your doctor'}’s steps exactly. Nothing is rounded or moved.';
  static String stepLabel(int n, String dose, String span, {required bool now, required bool done}) =>
      'Step $n, $dose, $span${now ? ', today' : (done ? ', done' : '')}';
  static String changes(String name) => '$name changes tomorrow';
  static String changesLine(String dose, String? by) => 'From tomorrow it’s $dose, as ${by ?? 'your doctor'} wrote.';
  static const see = 'See the steps';
}

/// MD7: today's step big, the steps as a strip with today's in ink, and what changes next as a lilac card.
class LiveSteps extends StatelessWidget {
  const LiveSteps({super.key});

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, 'Doses in steps', 'Reading your steps'),
    builder: (context, v, stale, again) {
      final m = _detailOf(context, v, (i) => i.stepped);
      if (m == null) {
        return _noneWritten(
          context,
          'No doses in steps',
          'None of your medicines change step by step. When a doctor writes one, its steps show here.',
          RisoGlyph.steps,
        );
      }
      return _page(context, m, stale);
    },
  );

  Widget _page(BuildContext context, Medicine m, bool stale) {
    final c = Porcelain.of(context).colors;
    final today = istDay(clock.now());
    final steps = stepDays(m);
    final started = !today.isBefore(m.startDay);
    final over = m.doneBy(today);
    final at = started && !over ? m.stepOn(today) : null;
    final lead = over
        ? StepCopy.ended(steps.last.$3)
        : (at == null ? StepCopy.startsOn(m.startDay) : StepCopy.today(at + 1, steps.length));
    final big = m.doseOn(over ? steps.last.$2 : (started ? today : m.startDay));
    final tomorrow = over ? null : m.changesTomorrow(today);
    final later = at == null || over ? null : steps.skip(at + 1).firstOrNull;
    return DetailScaffold(
      title: StepCopy.title(m.item.name),
      onBack: () => back(context),
      hero: Stacked([
        Txt.caption(lead),
        Txt.display(big, tabular: true),
        Txt.sub(
          '${notation(m.item, amount: m.amountOn(started ? today : m.startDay))} · ${StepCopy.exactly(m.by)}',
          muted: true,
        ),
      ], gap: 4),
      sections: [
        if (stale) const OfflinePill(label: _staleLine),
        Section(
          'The steps',
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, (s, from, to)) in steps.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Semantics(
                    label: StepCopy.stepLabel(
                      i + 1,
                      '${amountWord(s.amount)} ${unitWord(m.item.unit, s.amount)}',
                      _span(from, to),
                      now: i == at,
                      done: started && to.isBefore(today),
                    ),
                    excludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: ShapeDecoration(
                        shape: StadiumBorder(side: BorderSide(color: i == at ? c.ink : c.hairline)),
                        color: i == at ? c.ink : c.card,
                      ),
                      child: Column(
                        children: [
                          Txt.row(
                            '${amountWord(s.amount)} ${unitWord(m.item.unit, s.amount)}',
                            color: i == at ? c.inkOn : (started && to.isBefore(today) ? c.muted : null),
                          ),
                          Txt.caption(_span(from, to), color: i == at ? c.inkOn : null),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (tomorrow != null)
          _ahead(
            context,
            StepCopy.tomorrow,
            StepCopy.fromTomorrow('${amountWord(tomorrow)} ${unitWord(m.item.unit, tomorrow)}'),
          )
        else if (later != null)
          _ahead(
            context,
            StepCopy.next,
            StepCopy.fromDay(later.$2, '${amountWord(later.$1.amount)} ${unitWord(m.item.unit, later.$1.amount)}'),
          )
        else if (at != null)
          _ahead(context, StepCopy.last, StepCopy.endsOn(steps.last.$3)),
        const SizedBox(height: 12),
        Txt.caption(StepCopy.follow(m.by)),
      ],
    );
  }

  /// What comes next, as 6c draws it: a lilac card.
  Widget _ahead(BuildContext context, String title, String line) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      color: c.lilac,
      child: Stacked([Txt.row(title, color: c.lilacDeep), Txt.sub(line, color: c.lilacDeep)], gap: 4),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- MD8 the gap

abstract final class GapCopy {
  static String what(String unit) => unit == 'puff' ? 'puff' : 'drop';
  static String waitTitle(String unit) => 'Wait before the next ${what(unit)}';
  static String readyTitle(String seconds, String unit) => 'Wait $seconds between ${what(unit)}s';
  static String doneTitle(String unit) => 'Time for the next ${what(unit)}';
  static String fromDoctor(String? by) => 'The gap is as ${by ?? 'your doctor'} wrote it.';
  static const fromYou = 'The gap is the one you set from what your doctor told you.';
  static String start(String unit) => unit == 'puff' ? 'First puff done, start' : 'First drop in, start';
  static const startLine =
      'Start it after the first one. Your phone reminds you when it’s time, if notifications are on.';
  static const runningLine =
      'Your phone reminds you when it’s time, even with the app closed, if notifications are on.';
  static const doneLine = 'Put the next one in now.';
  static String done(String unit) => 'Done, both ${what(unit)}s';
  static const stop = 'Stop the wait';
  static const change = 'Change the gap';
  static String of(String seconds) => 'of $seconds';
  static const noneTitle = 'No gap written yet';
  static String noneLine(String? by) =>
      '${by ?? 'Your doctor'} didn’t write a gap on the prescription, and we never make one up. Set the one your doctor '
      'or pharmacist told you.';
  static const set = 'Set the gap';
  static const setQuestion = 'Set the gap your doctor told you';
  static String setLine(String? by) =>
      'Neither ${by ?? 'your doctor'}’s prescription nor anything here says one. We never invent a number.';
  static const notSure = 'Not sure? Ask your doctor or pharmacist first. It stays on this phone.';
  static const save = 'Save the gap';
  static String doctorSet(String seconds, String? by) =>
      '${by ?? 'Your doctor'} wrote $seconds. Only ${by ?? 'your doctor'} can change it.';
  static const back = 'Back';

  /// "4:59": whole seconds still to go, rounded up as a countdown reads (5:00 until a full second has gone).
  static String left(Duration d) {
    final s = (d.inMilliseconds / 1000).ceil();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}

/// MD8: a ring counting down, the time in display. The gap is the doctor's, or the one the person set; never made up.
class LiveGap extends StatefulWidget {
  const LiveGap({super.key});

  @override
  State<LiveGap> createState() => _LiveGapState();
}

class _LiveGapState extends State<LiveGap> with SingleTickerProviderStateMixin {
  late final LiveMeds _m = _medsOf(context);
  late final AnimationController _ring = AnimationController(vsync: this);
  final _left = ValueNotifier<Duration>(Duration.zero);
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    _ring.dispose();
    _left.dispose();
    super.dispose();
  }

  bool _runningFor(Medicine m) => _m.gapKey == m.key && (_m.gapEnds?.isAfter(clock.now()) ?? false);

  /// Keeps the ring and the time in step with the gap running; the time once a second, the ring at paint time.
  void _follow(Medicine m, int seconds) {
    final ends = _m.gapEnds;
    if (_m.gapKey != m.key || ends == null) return;
    final left = ends.difference(clock.now());
    _left.value = left.isNegative ? Duration.zero : left;
    final total = Duration(seconds: seconds);
    final share = (_left.value.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    _ring.duration = total;
    _ring.value = share;
    if (porcelainMotion(context) && share > 0) unawaited(_ring.animateTo(0, duration: _left.value));
    _tick ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final l = (_m.gapEnds ?? clock.now()).difference(clock.now());
      _left.value = l.isNegative ? Duration.zero : l;
      if (!porcelainMotion(context)) _ring.value = (_left.value.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
      if (_left.value == Duration.zero) {
        _tick?.cancel();
        _tick = null;
        HapticFeedback.mediumImpact();
        setState(() {});
      }
    });
  }

  Future<void> _start(Medicine m, int seconds) async {
    HapticFeedback.selectionClick();
    final ends = clock.now().add(Duration(seconds: seconds));
    setState(() {
      _m
        ..gapEnds = ends
        ..gapKey = m.key;
    });
    _follow(m, seconds);
    await _m.gapTimer?.call(ends);
  }

  Future<void> _stop() async {
    _tick?.cancel();
    _tick = null;
    _ring.stop();
    setState(() {
      _m
        ..gapEnds = null
        ..gapKey = null;
    });
    await _m.gapTimer?.call(null);
  }

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, 'Between drops', 'Reading your medicine'),
    builder: (context, v, stale, again) {
      final m = _detailOf(context, v, (i) => i.dropLike);
      if (m == null) {
        return _noneWritten(
          context,
          'No drops or puffs',
          'None of your medicines are drops or puffs, so there’s no gap to wait.',
          RisoGlyph.drop,
        );
      }
      final seconds = _m.gapFor(m);
      if (seconds == null) {
        return FullMoment(
          hero: const ACircle(child: RisoIcon(RisoGlyph.clock, size: 56)),
          title: GapCopy.noneTitle,
          line: GapCopy.noneLine(m.by),
          onClose: () => back(context),
          actions: [
            dock(GapCopy.set, () {
              _m.medKey = m.key;
              _open(context, 'MD8-set', () => setState(() {}));
            }),
          ],
        );
      }
      if (_runningFor(m) && _tick == null) _follow(m, seconds);
      final running = _runningFor(m);
      final finished = _m.gapKey == m.key && !running && _m.gapEnds != null;
      final words = gapWord(seconds);
      final unit = m.item.unit;
      return FullMoment(
        hero: CountdownRing(
          left: running ? _ring.value : (finished ? 0 : 1),
          running: running ? _ring : null,
          child: Stacked([
            Semantics(
              liveRegion: true,
              child: ValueListenableBuilder<Duration>(
                valueListenable: _left,
                // one line always, shrinking inside the ring at large text
                builder: (_, l, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Txt.display(
                    running ? GapCopy.left(l) : (finished ? '0:00' : GapCopy.left(Duration(seconds: seconds))),
                    tabular: true,
                    center: true,
                  ),
                ),
              ),
            ),
            Txt.caption(GapCopy.of(words), center: true),
          ], gap: 2),
        ),
        title: running
            ? GapCopy.waitTitle(unit)
            : (finished ? GapCopy.doneTitle(unit) : GapCopy.readyTitle(words, unit)),
        line: [
          running ? GapCopy.runningLine : (finished ? GapCopy.doneLine : GapCopy.startLine),
          m.item.gapSeconds != null ? GapCopy.fromDoctor(m.by) : GapCopy.fromYou,
        ].join(' '),
        onClose: () => back(context),
        actions: [
          if (running)
            CapsuleButton(
              label: GapCopy.stop,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => unawaited(_stop()),
            )
          else if (finished)
            CapsuleButton(
              label: GapCopy.done(unit),
              icon: RisoGlyph.check,
              expand: true,
              onPressed: () async {
                await _stop();
                if (context.mounted) back(context);
              },
            )
          else
            CapsuleButton(label: GapCopy.start(unit), expand: true, onPressed: () => unawaited(_start(m, seconds))),
          // only the person's own gap is theirs to change; the doctor's stays as written
          if (m.item.gapSeconds == null && !running)
            TextLink(
              label: GapCopy.change,
              onPressed: () {
                _m.medKey = m.key;
                _open(context, 'MD8-set', () => setState(() {}));
              },
            ),
        ],
      );
    },
  );
}

/// MD8-set: the gap the person's doctor or pharmacist told them, kept on this phone; nothing picked for them.
class LiveGapSet extends StatefulWidget {
  const LiveGapSet({super.key});

  @override
  State<LiveGapSet> createState() => _LiveGapSetState();
}

class _LiveGapSetState extends State<LiveGapSet> {
  late final LiveMeds _m = _medsOf(context);
  int? _picked;
  var _busy = false;

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, GapCopy.setQuestion, 'Reading your medicine'),
    builder: (context, v, stale, again) {
      final m = _detailOf(context, v, (i) => i.dropLike);
      if (m == null) {
        return _noneWritten(
          context,
          'No drops or puffs',
          'None of your medicines are drops or puffs, so there’s no gap to set.',
          RisoGlyph.drop,
        );
      }
      final doctor = m.item.gapSeconds;
      if (doctor != null) {
        return FlowStepScaffold(
          question: GapCopy.setQuestion,
          line: GapCopy.doctorSet(gapWord(doctor), m.by),
          onBack: () => back(context),
          body: const SizedBox.shrink(),
          action: dock(GapCopy.back, () => back(context)),
        );
      }
      final picked = _picked ?? _m.gaps[m.key];
      return FlowStepScaffold(
        question: GapCopy.setQuestion,
        line: GapCopy.setLine(m.by),
        onBack: () => back(context),
        body: Stacked([
          Wrapped([
            for (final g in gapChoices)
              _choice(gapWord(g), on: picked == g, kind: PorcelainKind.later, onTap: () => setState(() => _picked = g)),
          ]),
          const Txt.caption(GapCopy.notSure),
        ], gap: 14),
        action: dock(
          GapCopy.save,
          picked == null || _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  await _m.saveGap?.call(m.key, picked);
                  HapticFeedback.selectionClick();
                  if (context.mounted) back(context);
                },
          busy: _busy,
        ),
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------- MD9 injection sites

/// Where each site sits on the drawing, as you look down at yourself (your left on the left).
const Map<String, Offset> _sitePlaces = {
  'belly_left': Offset(.42, .42),
  'belly_right': Offset(.58, .42),
  'thigh_left': Offset(.42, .66),
  'thigh_right': Offset(.58, .66),
  'arm_left': Offset(.24, .38),
  'arm_right': Offset(.76, .38),
};

String _lower(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

abstract final class SiteCopy {
  static const title = 'Where to give it today';
  static String titleFor(String first) => 'Where to give $first’s today';
  static String next(String site) => 'Next: ${_lower(siteLabel(site))}';
  static String last(String site, DateTime at) =>
      'Last time: ${_lower(siteLabel(site))}, ${BookCopy.date(at)}, ${BookCopy.time(at)}. Never the same spot twice '
      'in a row.';
  static String first(String? by) => 'Take turns through the spots ${by ?? 'your doctor'} listed, in order.';
  static const given = 'Given here';
  static const another = 'Another spot';
  static const anotherTitle = 'Where did it go?';
  static const anotherLine = 'Only the spots your doctor listed. Not the same as last time.';
  static String givenAt(String site, DateTime at) => 'Given: ${_lower(siteLabel(site))} · ${BookCopy.time(at)}';
  static const marked = 'Marked taken on your day too.';
  static const notMarked = 'Kept where it went. Mark the dose on your day.';
  static const before = 'Before';
  static String row(String site) => siteLabel(site);
  static String rowSub(DateTime at) => '${BookCopy.date(at)}, ${BookCopy.time(at)}';
  static String listed(String? by) =>
      'The spots are the ones ${by ?? 'your doctor'} listed. We only take turns through them.';
  static const drawn = 'Drawn as you look down at yourself.';
  static const noneTitle = 'No spots written';
  static String noneLine(String? by) =>
      '${by ?? 'Your doctor'} didn’t list spots to take turns through. Ask them where to give it.';
}

/// MD9: the body in riso with the doctor's sites as beads, the last in ink, the next with a soft pulse; Given here
/// keeps where it went (and marks the dose of that moment taken), with Undo.
class LiveInjections extends StatefulWidget {
  const LiveInjections({super.key});

  @override
  State<LiveInjections> createState() => _LiveInjectionsState();
}

class _LiveInjectionsState extends State<LiveInjections> with SingleTickerProviderStateMixin {
  late final LiveMeds _m = _medsOf(context);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  var _busy = false;
  MedSite? _just;
  bool _marked = false;
  String? _bad;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = porcelainMotion(context);
    if (on && !_pulse.isAnimating) {
      unawaited(_pulse.repeat());
    } else if (!on && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// The moment of today this injection belongs to: due, later or still open, with this medicine not yet taken.
  (DateTime, Slot)? _momentFor(MedsView v, Medicine m) {
    final now = clock.now();
    final today = istDay(now);
    for (final x in momentsOn(v, today, now)) {
      if (x.state != MomentState.due && x.state != MomentState.later && x.state != MomentState.missed) continue;
      for (final (med, dose) in x.meds) {
        if (med.key == m.key && dose?.status != DoseStatus.taken) return (today, x.slot);
      }
    }
    return null;
  }

  Future<void> _give(MedsView v, Medicine m, String site, Future<void> Function() again) async {
    if (_busy) return;
    final moment = _momentFor(v, m);
    setState(() {
      _busy = true;
      _bad = null;
    });
    final r = await _m.service.site(m.key, site, day: moment?.$1, slot: moment?.$2);
    if (!mounted) return;
    if (r.id case final id?) {
      HapticFeedback.selectionClick();
      setState(() {
        _busy = false;
        _just = MedSite(id: id, key: m.key, site: site, at: clock.now());
        _marked = moment != null;
      });
      _m.onChanged?.call();
      await again();
    } else {
      setState(() {
        _busy = false;
        _bad = MedCopy.refused(r.word ?? 'failed');
      });
    }
  }

  Future<void> _undo(Future<void> Function() again) async {
    final j = _just;
    if (j == null || _busy) return;
    setState(() => _busy = true);
    final wrong = await _m.service.undoSite(j.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (wrong == null) _just = null;
      _bad = wrong == null ? null : MedCopy.refused(wrong);
    });
    if (wrong == null) {
      _m.onChanged?.call();
      await again();
    }
  }

  Future<void> _another(MedsView v, Medicine m, Future<void> Function() again) async {
    final last = lastSite(m, v.sites)?.site;
    final site = await showPorcelainSheet<String>(
      context,
      title: SiteCopy.anotherTitle,
      builder: (c) => Stacked([
        const Txt.sub(SiteCopy.anotherLine, muted: true),
        ListCard(
          children: [
            for (final s in m.item.sites)
              if (s != last)
                ListRow(
                  title: siteLabel(s),
                  leading: const IconCircle(glyph: RisoGlyph.pin, kind: PorcelainKind.now),
                  onTap: () => Navigator.pop(c, s),
                ),
          ],
        ),
      ], gap: 12),
    );
    if (site == null || !mounted) return;
    await _give(v, m, site, again);
  }

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, SiteCopy.title, 'Reading where it went'),
    builder: (context, v, stale, again) {
      final m = _detailOf(context, v, (i) => i.injectable);
      if (m == null || !m.item.rotates) {
        return _noneWritten(context, SiteCopy.noneTitle, SiteCopy.noneLine(m?.by), RisoGlyph.pin);
      }
      return _page(context, v, m, stale, again);
    },
  );

  Widget _page(BuildContext context, MedsView v, Medicine m, bool stale, Future<void> Function() again) {
    final c = Porcelain.of(context).colors;
    final sites = m.item.sites;
    final last = lastSite(m, v.sites);
    final next = nextSite(m, v.sites);
    final history = [
      for (final s in v.sites)
        if (s.key == m.key) s,
    ];
    final just = _just;
    return DetailScaffold(
      title: v.person == null ? SiteCopy.title : SiteCopy.titleFor(v.person!.first),
      onBack: () => back(context),
      hero: Semantics(
        label: [
          if (next != null) SiteCopy.next(next),
          if (last != null) 'Last: ${_lower(siteLabel(last.site))}',
        ].join('. '),
        child: BodyMap(
          sites: [for (final s in sites) _sitePlaces[s] ?? const Offset(.5, .5)],
          last: last == null ? null : sites.indexOf(last.site),
          next: next == null ? null : sites.indexOf(next),
          height: 280,
          pulse: _pulse.isAnimating ? _pulse : null,
        ),
      ),
      sections: [
        if (stale) const OfflinePill(label: _staleLine),
        PorcelainCard(
          child: Stacked([
            Txt.caption('${m.item.name} · ${m.doseOn(istDay(clock.now()))}'),
            if (next != null) Txt.title(SiteCopy.next(next)),
            Txt.sub(last == null ? SiteCopy.first(m.by) : SiteCopy.last(last.site, last.at), muted: true),
            if (just != null) ...[
              TakenPill(label: SiteCopy.givenAt(just.site, just.at), onUndo: _busy ? null : () => _undo(again)),
              Txt.caption(_marked ? SiteCopy.marked : SiteCopy.notMarked),
            ] else
              Wrapped([
                if (next != null)
                  CapsuleButton(
                    label: SiteCopy.given,
                    icon: RisoGlyph.check,
                    busy: _busy,
                    onPressed: _busy ? null : () => _give(v, m, next, again),
                  ),
                CapsuleButton(
                  label: SiteCopy.another,
                  tone: CapsuleTone.white,
                  onPressed: _busy ? null : () => _another(v, m, again),
                ),
              ]),
            if (_bad case final b?) Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
          ], gap: 8),
        ),
        if (history.isNotEmpty)
          Section(
            SiteCopy.before,
            child: ListCard(
              children: [
                for (final s in history.take(6))
                  ListRow(
                    title: SiteCopy.row(s.site),
                    subtitle: SiteCopy.rowSub(s.at),
                    leading: const IconCircle(glyph: RisoGlyph.pin, kind: PorcelainKind.now),
                    chevron: false,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Txt.caption('${SiteCopy.listed(m.by)} ${SiteCopy.drawn}'),
      ],
    );
  }
}
