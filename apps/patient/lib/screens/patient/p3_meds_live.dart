// Medicines in the real app (plan/deep/05-medicines.md), on the live medicines service: the same drawn screens as the
// atlas with the person's own medicines, doses and day. A dose only ever comes from a doctor: every line here is the
// doctor's own fields phrased (`howToRead`), or the person's own words for one they added; nothing is suggested, filled
// in or explained by us. Taken, Later and a missed one happen on your day itself (MD1), all or none for a moment, with
// Undo. Each read shows the last good one at once (cache-first) and says so when the account can't be reached.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/pdf/paper.dart';
import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/book/book.dart' show BookCopy, istDay;
import '../../features/meds/meds.dart';
import '../../features/pad/rx.dart' show RxItem, RxStep, amountWord, gapChoices, gapWord, siteLabel, unitWord, units;
import '../../shared/safety_screen.dart' show screenText;
import '../kit.dart';

part 'p3_meds_detail_live.dart';

/// The medicines holder of the real app; these screens are only built inside one.
LiveMeds _medsOf(BuildContext context) => LiveWorld.read(context)!.meds!;

/// "8:30", the arc's short clock (the arc itself says morning from night).
String _clock(int minute) {
  final h = (minute ~/ 60) % 12;
  return '${h == 0 ? 12 : h}:${(minute % 60).toString().padLeft(2, '0')}';
}

String _first(String name) => name.split(' ').first;

/// One line, starting with a capital: the older lowercase headlines as a sheet's title.
String _sentence(String s) {
  final t = s.replaceAll('\n', ' ');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

/// Whose medicines these are, for a line: "your", "Ba’s".
String _whose(MedsView v) => v.person == null ? 'your' : '${v.person!.first}’s';

void _dial(BuildContext context, String number) =>
    LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: number)));

/// Opens a medicines screen on top and, when it closes, tells [then] (to read again).
Future<void> _open(BuildContext context, String id, VoidCallback then) async {
  await GoRouter.of(context).push<Object?>('/s/$id');
  then();
}

// ---------------------------------------------------------------------------------------------------------- reading

/// What every medicines screen reads: the person's view, the last good one shown at once, read again quietly; Try again
/// only when nothing was ever read.
class _ViewRead extends StatefulWidget {
  const _ViewRead({required this.skeleton, required this.builder});

  final Widget skeleton;
  final Widget Function(BuildContext context, MedsView v, bool stale, Future<void> Function() again) builder;

  @override
  State<_ViewRead> createState() => _ViewReadState();
}

class _ViewReadState extends State<_ViewRead> {
  late final LiveMeds _m = _medsOf(context);
  late MedsView? _v = _m.kept[_m.personId];
  var _stale = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final v = await _m.service.view(personId: _m.personId);
      _m.kept[_m.personId] = v;
      if (mounted) {
        setState(() {
          _v = v;
          _stale = false;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = _v == null;
          _stale = _v != null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    if (v == null) {
      return _failed
          ? PlainPage(
              children: [
                _CantReach(
                  onRetry: () {
                    setState(() => _failed = false);
                    _load();
                  },
                ),
              ],
            )
          : widget.skeleton;
    }
    return widget.builder(context, v, _stale, _load);
  }
}

class _CantReach extends StatelessWidget {
  const _CantReach({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Stacked([
    const OfflinePill(label: 'Can’t reach ApneDoctors right now.'),
    const Txt.sub(MedCopy.couldNotLoad),
    CapsuleButton(label: 'Try again', tone: CapsuleTone.white, onPressed: onRetry),
  ], gap: 12);
}

const _staleLine = 'Can’t reach ApneDoctors. Showing what was read last.';

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({this.label, this.seed = 0});

  final String? label;
  final int seed;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: label,
      child: Stacked([
        SkeletonLine(style: PorcelainText.row, widthFactor: const [.62, .5, .72][seed % 3]),
        SkeletonLine(style: PorcelainText.sub, widthFactor: const [.8, .7, .76][seed % 3]),
        SkeletonLine(style: PorcelainText.label, widthFactor: const [.44, .5, .38][seed % 3]),
      ], gap: 6),
    ),
  );
}

Widget _skeletons(String label, {int n = 3}) => Column(
  children: [
    for (var i = 0; i < n; i++) ...[_CardSkeleton(label: i == 0 ? label : null, seed: i), const SizedBox(height: 12)],
  ],
);

Widget _detailSkeleton(BuildContext context, String title, String label) =>
    DetailScaffold(title: title, onBack: () => back(context), sections: [_skeletons(label)]);

/// A choice that shows what's picked, kept in step with the screen's own state.
Widget _choice(String label, {required bool on, required VoidCallback onTap, PorcelainKind kind = PorcelainKind.now}) =>
    PzChip(label, key: ValueKey((label, on)), on: on, kind: kind, onTap: onTap);

/// A number that goes down and up by taps: its label above, so nothing squeezes at large text.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.less,
    required this.more,
    this.onLess,
    this.onMore,
  });

  final String label;
  final String value;
  final String less;
  final String more;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.label(label, muted: true),
    Row(
      children: [
        Semantics(
          label: less,
          button: true,
          excludeSemantics: true,
          child: CapsuleButton(label: '−', tone: CapsuleTone.white, onPressed: onLess),
        ),
        Expanded(child: Semantics(liveRegion: true, child: Txt.title(value, center: true, tabular: true))),
        Semantics(
          label: more,
          button: true,
          excludeSemantics: true,
          child: CapsuleButton(label: '+', tone: CapsuleTone.white, onPressed: onMore),
        ),
      ],
    ),
  ], gap: 6);
}

// ------------------------------------------------------------------------------------------------------ MD1 your day

/// MD1: your day on the sun arc. The moments come from the doctor's lines placed by your meal times; the one that needs
/// you is in front, with Taken (into the katori, Undo for 12 hours) and Later; one from earlier asks only what the doctor
/// wrote about a missed dose. People you manage have their own day here, through you (MD11).
class LiveMedsHome extends StatefulWidget {
  const LiveMedsHome({super.key});

  @override
  State<LiveMedsHome> createState() => _LiveMedsHomeState();
}

class _LiveMedsHomeState extends State<LiveMedsHome> {
  late final LiveMeds _m = _medsOf(context);
  MedsView? _v;
  var _stale = false;
  var _failed = false;
  var _busy = false;

  /// A line about what just happened ("Okay, 2:20 pm then."), and what couldn't be kept, on the card it came from.
  String? _good;
  String? _bad;
  String _badAt = '';

  /// What Undo takes back, and the moment just finished.
  List<String> _undo = const [];
  (Slot, DateTime)? _justDone;
  String? _neededDone;

  @override
  void initState() {
    super.initState();
    _v = _m.kept[_m.personId];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // a note about someone you manage opens their day (an inbox note, a reminder)
      try {
        final extra = GoRouterState.of(context).extra;
        if (extra is String && extra != _m.personId) {
          _m.personId = extra;
          setState(() => _v = _m.kept[extra]);
        }
      } catch (_) {}
      _load();
    });
  }

  Future<void> _load() async {
    final who = _m.personId;
    try {
      final v = await _m.service.view(personId: who);
      _m.kept[who] = v;
      if (!mounted || who != _m.personId) return;
      setState(() {
        _v = v;
        _stale = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || who != _m.personId) return;
      setState(() {
        _failed = _v == null;
        _stale = _v != null;
      });
    }
  }

  void _switch(String? person) {
    if (person == _m.personId) return;
    _m.personId = person;
    setState(() {
      _v = _m.kept[person];
      _failed = false;
      _stale = false;
      _good = null;
      _bad = null;
      _undo = const [];
      _justDone = null;
      _neededDone = null;
    });
    _load();
  }

  void _changed() => _m.onChanged?.call();

  /// Marks every open medicine of a moment, all or none: a half-kept moment is taken back and said so.
  Future<List<Dose>?> _mark(DateTime day, Moment m, DoseStatus status, String where, {DateTime? at}) async {
    if (_busy) return null;
    setState(() {
      _busy = true;
      _bad = null;
      _good = null;
    });
    final kept = <Dose>[];
    for (final (med, dose) in m.meds) {
      if (dose != null && dose.status != DoseStatus.later) continue;
      final r = await _m.service.log(med.key, day, m.slot, status, at: at);
      final d = r.dose;
      if (d == null) {
        for (final k in kept) {
          await _m.service.undo(k.id);
        }
        if (!mounted) return null;
        setState(() {
          _busy = false;
          _bad = MedCopy.refused(r.word ?? 'failed');
          _badAt = where;
        });
        return null;
      }
      kept.add(d);
    }
    if (!mounted) return null;
    final v = _v!;
    final next = v.withDoses([
      for (final d in v.doses)
        if (!kept.any((k) => k.key == d.key && k.day == d.day && k.slot == d.slot)) d,
      ...kept,
    ]);
    _m.kept[_m.personId] = next;
    setState(() {
      _busy = false;
      _v = next;
    });
    _changed();
    return kept;
  }

  Future<void> _taken(DateTime day, Moment m, {DateTime? at, String where = 'front'}) async {
    final kept = await _mark(day, m, DoseStatus.taken, where, at: at);
    if (kept == null || kept.isEmpty || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _undo = [for (final k in kept) k.id];
      _neededDone = null;
      _justDone = istDay(clock.now()) == day ? (m.slot, kept.last.at) : null;
      if (_justDone == null) _good = 'Marked as taken at ${BookCopy.time(kept.last.at)}.';
    });
    // MD16: the course's last dose
    final v = _v!;
    for (final (med, _) in m.meds) {
      if (courseComplete(v, med)) {
        _m.done = (med, courseTally(v, med));
        if (mounted) await _open(context, 'MD16', _load);
        break;
      }
    }
  }

  Future<void> _later(Moment m) async {
    final minutes = await showPorcelainSheet<int>(
      context,
      title: 'Later, then',
      builder: (c) => Stacked([
        const Txt.sub('One nudge then. It waits at the top of your day.', muted: true),
        for (final (n, tone) in const [(30, CapsuleTone.ink), (60, CapsuleTone.white)])
          CapsuleButton(
            label: MedCopy.laterIn(n),
            tone: tone,
            large: true,
            expand: true,
            onPressed: () => Navigator.pop(c, n),
          ),
        const Txt.caption(MedCopy.laterNote),
      ]),
    );
    if (minutes == null || !mounted) return;
    final until = clock.now().add(Duration(minutes: minutes));
    final kept = await _mark(istDay(clock.now()), m, DoseStatus.later, 'front', at: until);
    if (kept == null || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _undo = const [];
      _justDone = null;
      _good = MedCopy.laterLine(until);
    });
  }

  Future<void> _missed(DateTime day, Moment m, String where) async {
    final r = await showPorcelainSheet<Object>(
      context,
      title: _sentence(MedCopy.missedTitle(m.slot, istDay(clock.now()) == day)),
      builder: (_) => _MissedSheet(day: day, moment: m),
    );
    if (!mounted) return;
    if (r is DateTime) await _taken(day, m, at: r, where: where);
    if (r == true) {
      final kept = await _mark(day, m, DoseStatus.skipped, where);
      if (kept == null || !mounted) return;
      setState(() {
        _undo = [for (final k in kept) k.id];
        _justDone = null;
        _good = MedCopy.skipLine;
      });
    }
  }

  Future<void> _tookNeeded(Medicine med) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _bad = null;
      _good = null;
    });
    final r = await _m.service.log(med.key, istDay(clock.now()), Slot.needed, DoseStatus.taken);
    if (!mounted) return;
    final d = r.dose;
    if (d == null) {
      setState(() {
        _busy = false;
        _bad = MedCopy.refused(r.word ?? 'failed');
        _badAt = 'needed:${med.key}';
      });
      return;
    }
    HapticFeedback.mediumImpact();
    final next = _v!.withDoses([..._v!.doses, d]);
    _m.kept[_m.personId] = next;
    setState(() {
      _busy = false;
      _v = next;
      _undo = [d.id];
      _justDone = null;
      _neededDone = med.key;
    });
    _changed();
  }

  Future<void> _undoLast() async {
    if (_busy) return;
    final ids = _undo;
    setState(() => _busy = true);
    String? wrong;
    for (final id in ids) {
      wrong ??= await _m.service.undo(id);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _undo = const [];
      _justDone = null;
      _neededDone = null;
      _good = wrong == null ? null : MedCopy.refused(wrong);
    });
    _changed();
    await _load();
  }

  Future<void> _yourDay(MedsView v) async {
    final d = await showPorcelainSheet<MedDay>(
      context,
      title: v.person == null ? 'Your day' : '${v.person!.first}’s day',
      builder: (_) => _DaySheet(day: v.dayOrDefault),
    );
    if (d == null || !mounted) return;
    setState(() => _busy = true);
    final wrong = await _m.service.saveDay(_m.personId, d);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _good = wrong == null ? 'Saved. Every dose moved with ${v.person == null ? 'your' : 'the'} meal times.' : null;
      _bad = wrong == null ? null : MedCopy.refused(wrong);
      _badAt = 'day';
    });
    if (wrong == null) {
      _changed();
      await _load();
    }
  }

  void _openMed(Medicine m) {
    _m.medKey = m.key;
    _open(context, 'MD5', _load);
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    if (v == null) {
      return _home(
        context,
        null,
        sections: [
          if (_failed)
            _CantReach(
              onRetry: () {
                setState(() => _failed = false);
                _load();
              },
            )
          else
            _skeletons('Reading your medicines'),
        ],
      );
    }
    final now = clock.now();
    final today = istDay(now);
    final moments = momentsOn(v, today, now);
    return _home(
      context,
      v,
      stack: _stack(context, v, moments, today, now),
      sections: _sections(context, v, today, now),
    );
  }

  Widget _home(BuildContext context, MedsView? v, {Widget? stack, List<Widget> sections = const []}) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final moments = v == null ? const <Moment>[] : momentsOn(v, istDay(now), now);
    final done = moments.where((m) => m.state == MomentState.done).length;
    final line = v == null
        ? 'Reading your day.'
        : moments.isEmpty
        ? 'Nothing due today.'
        : done == moments.length
        ? 'All done for today.'
        : '$done of ${moments.length} done today.';
    return PorcelainHomeScaffold(
      // the back circle on the left, Add on the right (the home's top row keeps them side by side otherwise)
      topLeft: Row(
        children: [
          BackCircle(onPressed: () => back(context)),
          const Spacer(),
        ],
      ),
      topRight: CapsuleButton(
        label: 'Add',
        icon: RisoGlyph.plus,
        tone: CapsuleTone.white,
        onPressed: () => _open(context, 'MD6-words', _load),
      ),
      dateLine: Row(
        children: [
          const RisoIcon(RisoGlyph.capsule, size: 18),
          const SizedBox(width: 7),
          Flexible(child: Txt.label(v?.person == null ? 'Your day' : '${v!.person!.first}’s day', muted: true)),
        ],
      ),
      greeting: 'Medicines',
      rolling: RollingText(
        key: ValueKey(line),
        style: PorcelainText.body.copyWith(color: c.muted),
        lines: [(line, c.peachPrint)],
      ),
      stack: stack,
      sections: sections,
      caughtUp: v == null ? null : 'Doses only ever come from your doctor.',
      bar: PorcelainBar(
        current: 3,
        onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }

  Bead _bead(MomentState s) => switch (s) {
    MomentState.done => Bead.taken,
    MomentState.due => Bead.next,
    MomentState.later => Bead.later,
    MomentState.missed => Bead.missed,
    MomentState.upcoming => Bead.open,
  };

  Widget? _stack(BuildContext context, MedsView v, List<Moment> moments, DateTime today, DateTime now) {
    final c = Porcelain.of(context).colors;
    final d = v.dayOrDefault;
    double at(int minute) => ((minute - d.wake) / (d.sleep - d.wake)).clamp(0.0, 1.0);
    final focus = focusOf(moments);
    final open = [
      for (final m in moments)
        if (m.open) m,
    ];
    final cards = <Widget>[
      if (_justDone case (final slot, final takenAt))
        Stacked([
          KindPill(label: 'Done', palette: PorcelainKind.report.palette(c)),
          Txt.title(MedCopy.doneLine(slot, takenAt)),
          TakenPill(label: 'In the katori', onUndo: _undo.isEmpty || _busy ? null : _undoLast),
          Txt.sub(MedCopy.nextLine(open.firstOrNull), muted: true),
        ], gap: 8),
      if (focus != null) _momentCard(context, v, focus, today, now),
      for (final a in v.arrived)
        Stacked([
          KindPill(label: 'From ${a.doctor}', palette: PorcelainKind.visit.palette(c)),
          const Txt.title('A new prescription'),
          Txt.sub(MedCopy.arrived(a), muted: true),
          CapsuleButton(
            label: 'Check them',
            onPressed: () {
              _m.prescriptionId = a.prescriptionId;
              _open(context, 'MD4', _load);
            },
          ),
        ], gap: 8),
      // MD7: the evening before a dose in steps changes, said as a lilac card, never the medicine on the lock screen
      if (istMinute(now) >= 17 * 60)
        for (final med in v.medicines)
          if (med.changesTomorrow(today) case final next?)
            Stacked([
              KindPill(label: StepCopy.tomorrow, palette: PorcelainKind.later.palette(c)),
              Txt.title(StepCopy.changes(med.item.name)),
              Txt.sub(
                StepCopy.changesLine('${amountWord(next)} ${unitWord(med.item.unit, next)}', med.by),
                muted: true,
              ),
              CapsuleButton(
                label: StepCopy.see,
                tone: CapsuleTone.white,
                onPressed: () {
                  _m.medKey = med.key;
                  _open(context, 'MD7', _load);
                },
              ),
            ], gap: 8),
      if (focus == null && _justDone == null && moments.isNotEmpty)
        Stacked([
          KindPill(label: 'Today', palette: PorcelainKind.report.palette(c)),
          const Txt.title('All done for today.'),
          Txt.sub(MedCopy.sub(null, moments), muted: true),
        ], gap: 8),
    ];
    if (moments.isEmpty && cards.isEmpty) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (moments.isNotEmpty)
          DayArc(
            moments: [for (final m in moments) ArcMoment(at(m.minute), _clock(m.minute), _bead(m.state))],
            now: at(istMinute(now)),
            wake: 'Wake ${MedCopy.time(d.wake)}',
            sleep: 'Sleep ${MedCopy.time(d.sleep)}',
          ),
        if (moments.isNotEmpty && cards.isNotEmpty) const SizedBox(height: 18),
        if (cards.isNotEmpty) FloatStack(cards: cards),
      ],
    );
  }

  Widget _momentCard(BuildContext context, MedsView v, Moment m, DateTime today, DateTime now) {
    final c = Porcelain.of(context).colors;
    final foods = {for (final x in m.meds) x.$1.item.food};
    final pill = switch (m.state) {
      MomentState.due => KindPill(label: 'Now', palette: PorcelainKind.now.palette(c), now: true),
      MomentState.later => KindPill(label: 'Later', palette: PorcelainKind.later.palette(c)),
      MomentState.missed => const StatePill('Still open', tone: Tone.warning),
      _ => KindPill(label: 'Next', palette: PorcelainKind.visit.palette(c)),
    };
    return Stacked([
      Wrapped([pill, Txt.label('${MedCopy.meal(m.slot)} · ${MedCopy.time(m.minute)}', muted: true)]),
      Txt.title(MedCopy.what(m.meds)),
      for (final (med, _) in m.meds) ...[
        Txt.sub(
          '${med.item.name} · ${med.doseOn(today)}'
          '${med.by == null ? '' : ', as ${med.by} wrote'}',
          muted: true,
        ),
        // the detail the doctor wrote, one tap from the moment it matters (MD7, MD8, MD9)
        if (med.changesTomorrow(today) case final next?)
          Txt.caption('From tomorrow: ${amountWord(next)} ${unitWord(med.item.unit, next)}'),
        // small white capsules, never underlined links (the founder, 2026-12-25)
        if ((med.item.rotates && nextSite(med, v.sites) != null) || med.item.dropLike)
          Wrapped([
            if (med.item.rotates && nextSite(med, v.sites) != null)
              CapsuleButton(
                label: 'Next spot: ${_lower(siteLabel(nextSite(med, v.sites)!))}',
                icon: RisoGlyph.pin,
                tone: CapsuleTone.white,
                onPressed: () {
                  _m.medKey = med.key;
                  _open(context, 'MD9', _load);
                },
              ),
            if (med.item.dropLike)
              CapsuleButton(
                label: med.item.unit == 'puff' ? 'Time the gap between puffs' : 'Time the gap between drops',
                icon: RisoGlyph.clock,
                tone: CapsuleTone.white,
                onPressed: () {
                  _m.medKey = med.key;
                  _open(context, 'MD8', _load);
                },
              ),
          ]),
      ],
      if (foods.length == 1) Txt.caption(MedCopy.foodWord(foods.first, m.slot)),
      if (m.state == MomentState.later && m.until != null)
        Txt.caption('Later, at ${BookCopy.time(m.until!)}. Nobody else is told.'),
      if (m.state == MomentState.upcoming)
        Txt.caption('Placed at ${MedCopy.time(m.minute)}, by ${_whose(v)} ${MedCopy.mealLower(m.slot)}.'),
      if (m.state == MomentState.due || m.state == MomentState.later)
        Wrapped([
          CapsuleButton(
            label: MedCopy.taken,
            icon: RisoGlyph.check,
            busy: _busy,
            onPressed: _busy ? null : () => _taken(today, m),
          ),
          if (m.state == MomentState.due)
            CapsuleButton(
              label: MedCopy.later,
              icon: RisoGlyph.clock,
              tone: CapsuleTone.white,
              onPressed: _busy ? null : () => _later(m),
            ),
        ]),
      if (m.state == MomentState.missed)
        CapsuleButton(label: 'Took it, or skip it', onPressed: _busy ? null : () => _missed(today, m, 'front')),
      if (_good case final g? when _justDone == null) Semantics(liveRegion: true, child: Txt.sub(g)),
      if (_bad case final b? when _badAt == 'front') Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
    ], gap: 8);
  }

  List<Widget> _sections(BuildContext context, MedsView v, DateTime today, DateTime now) {
    final c = Porcelain.of(context).colors;
    final earlier = earlierOpen(v, now);
    final running = [
      for (final m in v.medicines)
        if (!m.doneBy(today)) m,
    ];
    final fixed = [
      for (final m in running)
        if (!m.needed) m,
    ];
    final needed = [
      for (final m in running)
        if (m.needed && m.runsOn(today)) m,
    ];
    final takenToday = [
      for (final d in v.doses)
        if (d.day == today && d.status == DoseStatus.taken) d,
    ]..sort((a, b) => a.at.compareTo(b.at));
    final anyStrip = fixed.any((m) => countable(m.item.unit));
    final me = LiveWorld.read(context)?.me.first ?? '';
    return [
      if (_stale) const OfflinePill(label: _staleLine),
      if (_stale) const SizedBox(height: 12),
      if (v.people.isNotEmpty)
        Section(
          'Whose day',
          child: Wrapped([
            _choice(me.isEmpty ? 'You' : 'You, $me', on: _m.personId == null, onTap: () => _switch(null)),
            for (final p in v.people)
              _choice(p.first, on: _m.personId == p.id, kind: PorcelainKind.fam, onTap: () => _switch(p.id)),
          ]),
        ),
      if (v.medicines.isEmpty)
        PorcelainCard(
          child: Stacked([
            const Txt.title('No medicines right now'),
            const Txt.sub(MedCopy.emptyLine, muted: true),
            CapsuleButton(label: MedCopy.addOne, onPressed: () => _open(context, 'MD6-words', _load)),
          ], gap: 8),
        ),
      if (v.day == null && v.medicines.isNotEmpty)
        PorcelainCard(
          child: Stacked([
            const Txt.row(MedCopy.tellDay),
            const Txt.sub(MedCopy.tellDayLine, muted: true),
            CapsuleButton(label: 'Set my day', tone: CapsuleTone.white, onPressed: () => _yourDay(v)),
          ], gap: 8),
        ),
      if (takenToday.isNotEmpty || fixed.isNotEmpty)
        PorcelainCard(
          color: c.surface,
          child: Row(
            children: [
              Katori(pills: takenToday.length.clamp(0, 3)),
              const SizedBox(width: 14),
              Expanded(
                child: Stacked([
                  const Txt.row('In the katori'),
                  Txt.sub(
                    takenToday.isEmpty
                        ? 'Nothing marked yet today.'
                        : '${takenToday.length == 1 ? 'One' : takenToday.length} today, the last at ${BookCopy.time(takenToday.last.at)}',
                    muted: true,
                  ),
                ], gap: 2),
              ),
            ],
          ),
        ),
      if (earlier.isNotEmpty)
        Section(
          'Still open',
          child: Stacked([
            ListCard(
              children: [
                for (final (day, m) in earlier)
                  kindRow(
                    '${MedCopy.meal(m.slot)}, ${BookCopy.date(day)}',
                    sub: [for (final x in m.meds) x.$1.item.name].join(', '),
                    glyph: RisoGlyph.clock,
                    kind: PorcelainKind.later,
                    onTap: _busy ? null : () => _missed(day, m, 'earlier'),
                  ),
              ],
            ),
            if (_good case final g?
                when _justDone == null && _badAt != 'front' && _undo.isNotEmpty && _neededDone == null)
              Row(
                children: [
                  Expanded(child: Semantics(liveRegion: true, child: Txt.sub(g))),
                  TextLink(label: 'Undo', onPressed: _busy ? null : _undoLast),
                ],
              ),
            if (_bad case final b? when _badAt == 'earlier')
              Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
          ], gap: 10),
        ),
      if (needed.isNotEmpty)
        Section('When needed', child: Stacked([for (final m in needed) _neededCard(context, v, m, today)], gap: 12)),
      if (running.isNotEmpty)
        Section(
          'Your medicines',
          child: ListCard(
            children: [
              for (final m in running)
                kindRow(
                  m.item.name,
                  sub: [
                    MedCopy.notationLine(m.item, amount: m.runsOn(today) ? m.amountOn(today) : null),
                    if (!m.needed) MedCopy.dayOf(m.course(today)),
                    if (!m.fromDoctor) 'added by you',
                  ].join(' · '),
                  glyph: RisoGlyph.capsule,
                  kind: PorcelainKind.now,
                  onTap: () => _openMed(m),
                ),
            ],
          ),
        ),
      Section(
        'More',
        child: Stacked([
          ListCard(
            children: [
              if (anyStrip)
                kindRow(
                  'Stock and refill',
                  sub: 'What’s left in each strip',
                  glyph: RisoGlyph.records,
                  onTap: () => _open(context, 'MD10', _load),
                ),
              kindRow(
                'Two weeks, for your doctors',
                sub: 'Exactly as they were',
                glyph: RisoGlyph.calendar,
                onTap: () => _open(context, 'MD15', _load),
              ),
              kindRow(
                v.person == null ? 'Your day' : '${v.person!.first}’s day',
                sub: v.day == null
                    ? 'Not set yet'
                    : 'Wake ${MedCopy.time(v.dayOrDefault.wake)} · sleep ${MedCopy.time(v.dayOrDefault.sleep)}',
                glyph: RisoGlyph.clock,
                kind: PorcelainKind.later,
                onTap: _busy ? null : () => _yourDay(v),
              ),
              kindRow(
                'Large type',
                sub: 'One moment, one big button',
                glyph: RisoGlyph.search,
                onTap: () => _open(context, 'MD13', _load),
              ),
              kindRow(
                MedCopy.addOne,
                sub: 'In your doctor’s words',
                glyph: RisoGlyph.plus,
                onTap: () => _open(context, 'MD6-words', _load),
              ),
            ],
          ),
          if (_good case final g? when _badAt == 'day' && _bad == null) Semantics(liveRegion: true, child: Txt.sub(g)),
          if (_bad case final b? when _badAt == 'day')
            Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
        ], gap: 10),
      ),
    ];
  }

  Widget _neededCard(BuildContext context, MedsView v, Medicine m, DateTime today) {
    final c = Porcelain.of(context).colors;
    final i = m.item;
    final taken = v.needed(m.key, today);
    final last = taken.isEmpty ? null : taken.map((d) => d.at).reduce((a, b) => a.isAfter(b) ? a : b);
    final over = i.maxPerDay != null && taken.length >= i.maxPerDay!;
    final limits = MedCopy.limits(i);
    final justNow = _neededDone == m.key;
    return PorcelainCard(
      onTap: () => _openMed(m),
      child: Stacked([
        Txt.row(i.name),
        Txt.sub(i.howToRead),
        if (limits.isNotEmpty || last != null)
          Txt.caption(
            [
              if (limits.isNotEmpty) '${m.by ?? 'Your doctor'} wrote $limits.',
              if (last != null) MedCopy.lastAt(last),
              if (last != null && i.gapHours != null) MedCopy.earliest(last.add(Duration(hours: i.gapHours!))),
            ].join(' '),
          ),
        if (over) Semantics(liveRegion: true, child: Txt.sub(MedCopy.overLimit(m.by), color: c.warningDeep)),
        if (justNow)
          TakenPill(label: 'Taken at ${BookCopy.time(last!)}', onUndo: _busy ? null : _undoLast)
        else
          CapsuleButton(
            label: MedCopy.tookOne,
            tone: CapsuleTone.white,
            onPressed: _busy ? null : () => _tookNeeded(m),
          ),
        if (_bad case final b? when _badAt == 'needed:${m.key}')
          Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
      ], gap: 8),
    );
  }
}

/// MD12: a moment whose time has gone. Only what the doctor wrote about a missed dose (or the pharmacist), then I took
/// it (roughly when) or skip it. Never advice of ours.
class _MissedSheet extends StatefulWidget {
  const _MissedSheet({required this.day, required this.moment});

  final DateTime day;
  final Moment moment;

  @override
  State<_MissedSheet> createState() => _MissedSheetState();
}

class _MissedSheetState extends State<_MissedSheet> {
  var _when = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final m = widget.moment;
    final now = clock.now();
    final today = istDay(now) == widget.day;
    final base = atMinute(widget.day, m.minute);
    final choices = <(String, DateTime)>[
      (MedCopy.atMoment, base),
      for (final h in const [1, 2]) (MedCopy.hoursAfter(h), base.add(Duration(hours: h))),
      if (today) (MedCopy.justNow, now),
    ].where((x) => !x.$2.isAfter(now) && istDay(x.$2) == widget.day).toList();
    return Stacked([
      Txt.sub(
        '${[for (final x in m.meds) x.$1.item.name].join(', ')}, ${MedCopy.mealLower(m.slot)}. '
        '${today ? 'It’s ${BookCopy.time(now)} now. ' : ''}${MedCopy.happens}',
        muted: true,
      ),
      for (final (med, _) in m.meds)
        PorcelainCard(
          color: c.surface,
          child: Stacked([
            Txt.caption(MedCopy.missedNoteTitle(med.by)),
            Txt.row(med.item.missedNote == null ? MedCopy.noNote(med.by) : '“${med.item.missedNote}”'),
            if (m.meds.length > 1) Txt.caption(med.item.name),
          ], gap: 4),
        ),
      if (!_when)
        CapsuleButton(label: MedCopy.tookIt, large: true, expand: true, onPressed: () => setState(() => _when = true))
      else ...[
        const Txt.row(MedCopy.roughly),
        Wrapped([
          for (final (label, at) in choices)
            CapsuleButton(
              label: '$label · ${BookCopy.time(at)}',
              tone: CapsuleTone.white,
              onPressed: () => Navigator.pop(context, at),
            ),
        ]),
      ],
      CapsuleButton(
        label: MedCopy.skip,
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => Navigator.pop(context, true),
      ),
      const Txt.caption(MedCopy.skipLine),
    ], gap: 12);
  }
}

/// Your day (MD17 from medicines): wake, the three meals and sleep, a quarter hour a tap; each after the one before.
class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.day});

  final MedDay day;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late var _d = widget.day;

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub(MedCopy.dayLede, muted: true),
    for (var i = 0; i < 5; i++)
      _Stepper(
        label: MedCopy.dayParts[i],
        value: MedCopy.time(_d.all[i]),
        less: '${MedCopy.dayParts[i]} earlier',
        more: '${MedCopy.dayParts[i]} later',
        onLess: _d.all[i] < 15 ? null : () => setState(() => _d = _d.withValue(i, _d.all[i] - 15)),
        onMore: _d.all[i] > 1439 - 15 ? null : () => setState(() => _d = _d.withValue(i, _d.all[i] + 15)),
      ),
    if (!_d.valid) Semantics(liveRegion: true, child: const Txt.sub(MedCopy.dayOrder)),
    CapsuleButton(
      label: MedCopy.saveDay,
      large: true,
      expand: true,
      onPressed: _d.valid ? () => Navigator.pop(context, _d) : null,
    ),
  ], gap: 14);
}

// ------------------------------------------------------------------------------------------------- MD4 from the doctor

/// MD4: a signed prescription's medicines, already placed in your day by your meal times; Looks right, or Something's
/// wrong (a message to the doctor, when messages switch on).
class LiveFromDoctor extends StatefulWidget {
  const LiveFromDoctor({super.key});

  @override
  State<LiveFromDoctor> createState() => _LiveFromDoctorState();
}

class _LiveFromDoctorState extends State<LiveFromDoctor> {
  var _busy = false;

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, 'From the doctor', 'Reading the prescription'),
    builder: (context, v, stale, again) {
      final m = _medsOf(context);
      final c = Porcelain.of(context).colors;
      Arrived? a;
      for (final x in v.arrived) {
        if (x.prescriptionId == m.prescriptionId) a = x;
      }
      a ??= v.arrived.firstOrNull;
      final id = a?.prescriptionId ?? m.prescriptionId;
      final meds = [
        for (final x in v.medicines)
          if (x.prescriptionId == id) x,
      ];
      final d = v.dayOrDefault;
      // where each one sits in your day; a when-needed one sits at no set time
      String placed(Medicine x) => x.needed
          ? 'Not at a set time: only when you need it.'
          : _sentence([for (final s in x.slots) '${MedCopy.mealLower(s)} ${MedCopy.time(d.moment(s))}'].join(', '));
      if (a == null && meds.isEmpty) {
        return FullMoment(
          hero: const ACircle(child: AMark(size: 72, asleep: true)),
          title: 'Nothing new from your doctors',
          line: 'When a doctor signs a prescription, its medicines land in your day, placed by your meal times.',
          onClose: () => back(context),
          actions: [dock('Back to your day', () => back(context))],
        );
      }
      return DetailScaffold(
        title: 'From the doctor',
        onBack: () => back(context),
        hero: Stacked([
          KindPill(
            label: 'From ${a?.doctor ?? meds.first.doctor ?? 'your doctor'}',
            palette: PorcelainKind.visit.palette(c),
          ),
          const Txt.title('A new prescription'),
          const Txt.sub('Already placed in your day, by your meal times. Check they look right.', muted: true),
        ], gap: 8),
        sections: [
          if (stale) const OfflinePill(label: _staleLine),
          Section(
            'Placed in your day',
            // the prescription is known but its medicines haven't been read yet: said, never an empty card
            child: meds.isEmpty
                ? const PorcelainCard(
                    child: Txt.sub('Its medicines aren’t in your day yet. Come back in a moment; nothing is lost.'),
                  )
                : ListCard(
                    children: [
                      for (final x in meds)
                        ListRow(
                          title: x.item.name,
                          subtitle: '${x.item.howToRead}\n${placed(x)}',
                          leading: const BeadDot(Bead.open),
                        ),
                    ],
                  ),
          ),
          // MD4-01: the same medicine in another prescription still running: both shown, the newer one named,
          // and which one is current is the person's question for their doctor (nothing is stopped by us)
          if (_twice(v, meds, id) case final twice when twice.isNotEmpty)
            Section(
              MedCopy.alsoElsewhere,
              child: ListCard(
                children: [
                  for (final (now, before) in twice)
                    ListRow(
                      title: now.item.name,
                      subtitle: MedCopy.whichCurrent(
                        before.doctor ?? 'another doctor',
                        BookCopy.date(before.startDay),
                        newer: now.startDay.isBefore(before.startDay) ? before.doctor : now.doctor,
                      ),
                      leading: const BeadDot(Bead.later),
                    ),
                ],
              ),
            ),
          const Txt.caption(MedCopy.doseRule),
        ],
        action: dock2(
          MedCopy.looksRight,
          _busy || a == null
              ? null
              : () async {
                  setState(() => _busy = true);
                  await m.service.seen(a!.prescriptionId);
                  m.onChanged?.call();
                  if (context.mounted) back(context);
                },
          'Something’s wrong',
          () => to(context, 'MSG'),
        ),
      );
    },
  );
}

/// MD4-01: each medicine of prescription [id] that is also in another prescription still running, with that one.
List<(Medicine, Medicine)> _twice(MedsView v, List<Medicine> meds, String? id) {
  final today = istDay(clock.now());
  String name(Medicine x) => x.item.name.trim().toLowerCase();
  return [
    for (final x in meds)
      for (final o in v.medicines)
        if (o.prescriptionId != id && o.prescriptionId != null && name(o) == name(x) && !o.doneBy(today)) (x, o),
  ];
}

// ---------------------------------------------------------------------------------------------- MD5 one medicine

/// MD5: one medicine, in the doctor's own words, how far through the course, the strip counted down, what the doctor
/// wrote about a missed dose, and how it's going in your words for the doctor.
class LiveOneMed extends StatefulWidget {
  const LiveOneMed({super.key});

  @override
  State<LiveOneMed> createState() => _LiveOneMedState();
}

class _LiveOneMedState extends State<LiveOneMed> {
  final _words = TextEditingController();
  var _busy = false;
  String? _good;
  String? _bad;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _do(Future<String?> Function() f, String good, Future<void> Function() again) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _good = null;
      _bad = null;
    });
    final wrong = await f();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _good = wrong == null ? good : null;
      _bad = wrong == null ? null : MedCopy.refused(wrong);
    });
    if (wrong == null) {
      HapticFeedback.selectionClick();
      _medsOf(context).onChanged?.call();
      await again();
    }
  }

  Future<void> _count(Medicine m, Future<void> Function() again) async {
    final n = await showPorcelainSheet<int>(
      context,
      title: 'Count what’s left',
      builder: (_) => _CountSheet(unit: m.item.unit, start: m.stock?.left.floor() ?? 10),
    );
    if (n == null || !mounted) return;
    await _do(() => _medsOf(context).service.setStock(m.key, n), MedCopy.left(n), again);
  }

  void _missedNote(Medicine m) => showPorcelainSheet<void>(
    context,
    title: MedCopy.missedOne,
    builder: (c) => Stacked([
      Txt.caption(MedCopy.missedNoteTitle(m.by)),
      Txt.row(m.item.missedNote == null ? MedCopy.noNote(m.by) : '“${m.item.missedNote}”'),
      const Txt.caption('To mark one from earlier, open it on your day.'),
      CapsuleButton(
        label: 'Close',
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => Navigator.pop(c),
      ),
    ], gap: 10),
  );

  Future<void> _stop(Medicine m, Future<void> Function() again) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: 'Stop ${m.item.name}?',
      builder: (c) => Stacked([
        const Txt.sub('It leaves your day and stays in your history. You can add it again any time.', muted: true),
        CapsuleButton(label: MedCopy.stop, large: true, expand: true, onPressed: () => Navigator.pop(c, true)),
        CapsuleButton(
          label: 'Keep it',
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => Navigator.pop(c, false),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    await _do(() => _medsOf(context).service.stop(m.key), MedCopy.stopped, again);
  }

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, 'Your medicine', 'Reading your medicine'),
    builder: (context, v, stale, again) {
      final m = v.medicine(_medsOf(context).medKey ?? '');
      if (m == null) {
        return FullMoment(
          hero: const ACircle(child: RisoIcon(RisoGlyph.capsule, size: 56)),
          title: 'Not on your list now',
          line: 'It may have been stopped or finished. It stays in your history.',
          onClose: () => back(context),
          actions: [dock('Back to your day', () => back(context))],
        );
      }
      return _page(context, v, m, stale, again);
    },
  );

  Widget _page(BuildContext context, MedsView v, Medicine m, bool stale, Future<void> Function() again) {
    final c = Porcelain.of(context).colors;
    final i = m.item;
    final now = clock.now();
    final today = istDay(now);
    final course = m.course(today);
    final due = m.needed || m.endDay == null ? 0 : (m.endDay!.difference(m.startDay).inDays + 1) * m.slots.length;
    final taken = v.doses.where((d) => d.key == m.key && d.status == DoseStatus.taken).length;
    final left = daysLeft(m, today);
    final state = stockState(m, today);
    final typed = _words.text.trim();
    final crisis = typed.isEmpty ? null : screenText(typed);
    final notes = [
      for (final n in v.notes)
        if (n.key == m.key) n,
    ];
    return DetailScaffold(
      title: i.name,
      onBack: () => back(context),
      hero: Builder(
        builder: (context) {
          final mark = Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: c.peach, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: const RisoIcon(RisoGlyph.capsule, size: 40),
          );
          final words = Stacked([
            Txt.caption(MedCopy.howWrote(m)),
            Txt.title(i.howToRead),
            Txt.sub(MedCopy.notationLine(i, amount: m.runsOn(today) ? m.amountOn(today) : null), muted: true),
            // the doctor's own words, as written ("for the runny nose"), never "For: for …"
            if (i.purpose case final p?) Txt.sub(_sentence(p), muted: true),
            if (m.fromDoctor && m.doctor != null)
              Txt.sub('${m.doctor} · from ${BookCopy.date(m.startDay)}', muted: true),
          ], gap: 4);
          // at large text the mark sits above, so the doctor's words keep the card's width
          if (MediaQuery.textScalerOf(context).scale(16) > 22) return Stacked([mark, words], gap: 12);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              mark,
              const SizedBox(width: 14),
              Expanded(child: words),
            ],
          );
        },
      ),
      sections: [
        if (stale) const OfflinePill(label: _staleLine),
        if (!m.needed)
          Section(
            'The course',
            child: course == null
                ? const Txt.sub('Until your doctor says stop.', muted: true)
                : Stacked([
                    if (due > 0 && due <= 60) BeadLine(count: due, filled: taken.clamp(0, due), fill: c.mint, size: 14),
                    Txt.caption('${taken == 1 ? 'One' : '$taken'} taken · ${MedCopy.dayOf(course).toLowerCase()}'),
                  ], gap: 8),
          ),
        if (m.needed && MedCopy.limits(i).isNotEmpty)
          Section('Your doctor’s limits', child: Txt.sub('${m.by ?? 'Your doctor'} wrote ${MedCopy.limits(i)}.')),
        if (!m.needed && countable(i.unit))
          Section(
            'Your strip',
            child: PorcelainCard(
              child: Stacked([
                if (m.stock == null)
                  const Txt.sub('Count what’s left, and it counts down as you mark doses.', muted: true)
                else ...[
                  Line2('Left in the strip', amountWord(m.stock!.left), bold: true),
                  Txt.sub(switch (state) {
                    StockState.low => MedCopy.low,
                    StockState.exact => MedCopy.exact,
                    StockState.ended => MedCopy.fresh(m.by),
                    _ => left == null ? '' : MedCopy.enoughTill(today.add(Duration(days: left))),
                  }, muted: true),
                  const Txt.caption(MedCopy.reorderSoon),
                ],
                CapsuleButton(
                  label: m.stock == null ? MedCopy.setCount : 'Count again',
                  tone: CapsuleTone.white,
                  onPressed: _busy ? null : () => _count(m, again),
                ),
              ], gap: 8),
            ),
          ),
        Section(
          'Also',
          child: ListCard(
            children: [
              // what the doctor wrote in more detail (MD7, MD8, MD9)
              if (i.stepped)
                kindRow(
                  'Doses in steps',
                  sub: m.runsOn(today)
                      ? 'Today: ${m.doseOn(today)}, step ${m.stepOn(today)! + 1} of ${i.steps.length}'
                      : 'See the steps, as ${m.by ?? 'your doctor'} wrote them',
                  glyph: RisoGlyph.steps,
                  kind: PorcelainKind.later,
                  onTap: () => _open(context, 'MD7', () => unawaited(again())),
                ),
              if (i.dropLike)
                kindRow(
                  i.unit == 'puff' ? 'Wait between puffs' : 'Wait between drops',
                  sub: switch (_medsOf(context).gapFor(m)) {
                    null => GapCopy.setQuestion,
                    final g when i.gapSeconds != null => '${gapWord(g)}, as ${m.by ?? 'your doctor'} wrote',
                    final g => '${gapWord(g)}, the gap you set',
                  },
                  glyph: RisoGlyph.clock,
                  kind: PorcelainKind.later,
                  onTap: () => _open(context, 'MD8', () => unawaited(again())),
                ),
              if (i.rotates && nextSite(m, v.sites) != null)
                kindRow(
                  'Where to give it',
                  sub: SiteCopy.next(nextSite(m, v.sites)!),
                  glyph: RisoGlyph.pin,
                  kind: PorcelainKind.now,
                  onTap: () => _open(context, 'MD9', () => unawaited(again())),
                ),
              if (!m.needed)
                kindRow(
                  MedCopy.missedOne,
                  sub: 'What ${m.by ?? 'your doctor'} wrote',
                  glyph: RisoGlyph.clock,
                  kind: PorcelainKind.later,
                  onTap: () => _missedNote(m),
                ),
              kindRow(
                'About this medicine',
                sub: 'From a licensed drug reference',
                glyph: RisoGlyph.records,
                onTap: () => to(context, 'M2'),
              ),
              kindRow(
                'Is this the right strip?',
                glyph: RisoGlyph.check,
                kind: PorcelainKind.report,
                onTap: () => to(context, 'RIGHT'),
              ),
            ],
          ),
        ),
        Section(
          MedCopy.howGoing,
          child: Stacked([
            Txt.sub(MedCopy.howGoingLine(m.doctor), muted: true),
            PzInput(controller: _words, hint: MedCopy.yourWords, lines: 3, onChanged: (_) => setState(() {})),
            if (crisis != null)
              PorcelainCard(
                child: Stacked([
                  Txt.sub(crisis.reply),
                  for (final n in crisis.calls)
                    CapsuleButton(
                      label: 'Call $n',
                      tone: CapsuleTone.sos,
                      expand: true,
                      onPressed: () => _dial(context, n),
                    ),
                ], gap: 10),
              ),
            CapsuleButton(
              label: MedCopy.send,
              onPressed: _busy || typed.length < 2
                  ? null
                  : () => _do(() => _medsOf(context).service.note(m.key, typed), MedCopy.sent, () async {
                      _words.clear();
                      await again();
                    }),
            ),
            for (final n in notes.take(3)) Txt.caption('“${n.text}” · ${BookCopy.date(n.at)}'),
          ], gap: 10),
        ),
        if (_good case final g?) Semantics(liveRegion: true, child: Txt.sub(g)),
        if (_bad case final b?) Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
        if (!m.fromDoctor) ...[
          const SizedBox(height: 12),
          CapsuleButton(
            label: MedCopy.stop,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: _busy ? null : () => _stop(m, again),
          ),
        ],
        const SizedBox(height: 12),
        const Txt.caption('Your doctor’s words come first. Doses change only when your doctor changes them.'),
      ],
    );
  }
}

/// How many are left in the strip, a tap at a time.
class _CountSheet extends StatefulWidget {
  const _CountSheet({required this.unit, required this.start});

  final String unit;
  final int start;

  @override
  State<_CountSheet> createState() => _CountSheetState();
}

class _CountSheetState extends State<_CountSheet> {
  late var _n = widget.start.clamp(0, 999);

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub('Count the ones still in the strip. It counts down as you mark doses.', muted: true),
    _Stepper(
      label: MedCopy.strip,
      value: '$_n ${unitWord(widget.unit, _n)}',
      less: 'One fewer',
      more: 'One more',
      onLess: _n <= 0 ? null : () => setState(() => _n--),
      onMore: _n >= 999 ? null : () => setState(() => _n++),
    ),
    CapsuleButton(label: 'Save', large: true, expand: true, onPressed: () => Navigator.pop(context, _n)),
  ], gap: 14);
}

// ------------------------------------------------------------------------------------------------ MD6 in their words

/// MD6, typed (the camera's reading waits for its private endpoint): a medicine you take, exactly as your doctor told
/// you. We never fill in a dose: every field is the person's.
class LiveAddMed extends StatefulWidget {
  const LiveAddMed({super.key});

  @override
  State<LiveAddMed> createState() => _LiveAddMedState();
}

class _LiveAddMedState extends State<LiveAddMed> {
  final _name = TextEditingController();
  final _onlyIf = TextEditingController();
  final _by = TextEditingController();
  num _amount = 1;
  String _unit = 'tablet';
  var _needed = false;
  var _morning = false, _afternoon = false, _night = false;
  String _food = 'any';
  int? _days;
  var _busy = false;
  String? _bad;

  @override
  void dispose() {
    for (final c in [_name, _onlyIf, _by]) {
      c.dispose();
    }
    super.dispose();
  }

  RxItem get _item => RxItem(
    name: _name.text.trim(),
    amount: _amount,
    unit: _unit,
    schedule: _needed ? 'needed' : 'fixed',
    morning: !_needed && _morning,
    afternoon: !_needed && _afternoon,
    night: !_needed && _night,
    whenNeeded: _onlyIf.text.trim().isEmpty ? null : _onlyIf.text.trim(),
    food: _food,
    days: _days,
  );

  double get _step => _unit == 'ml' ? 2.5 : .5;

  Future<void> _add() async {
    if (_busy) return;
    final it = _item;
    final why = it.name.length < 2
        ? 'Write the medicine’s name, as on the strip.'
        : _needed && (it.whenNeeded?.length ?? 0) < 2
        ? 'Write when, as your doctor said: “only if …”.'
        : !_needed && !(_morning || _afternoon || _night)
        ? 'Pick when you take it.'
        : null;
    if (why != null) return setState(() => _bad = why);
    setState(() {
      _busy = true;
      _bad = null;
    });
    final m = _medsOf(context);
    final wrong = await m.service.addOwn(m.personId, it, toldBy: _by.text.trim().isEmpty ? null : _by.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    if (wrong == null) {
      HapticFeedback.mediumImpact();
      m.onChanged?.call();
      Navigator.of(context).maybePop(true);
    } else {
      setState(() => _bad = wrong == 'field_invalid' ? MedCopy.notSaved : MedCopy.refused(wrong));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final it = _item;
    return FlowStepScaffold(
      question: 'What did your doctor say?',
      line: MedCopy.addLede,
      onBack: () => back(context),
      action: dock('Add to my day', _busy ? null : _add, busy: _busy),
      body: Stacked([
        PzInput(controller: _name, hint: MedCopy.name, icon: RisoGlyph.capsule, onChanged: (_) => setState(() {})),
        _Stepper(
          label: 'How much each time',
          value: '${amountWord(_amount)} ${unitWord(_unit, _amount)}',
          less: 'Less',
          more: 'More',
          onLess: _amount <= _step ? null : () => setState(() => _amount -= _step),
          onMore: _amount >= 50 ? null : () => setState(() => _amount += _step),
        ),
        Wrapped([
          for (final u in units.take(6))
            _choice(
              unitWord(u, 2),
              on: _unit == u,
              onTap: () => setState(() {
                _unit = u;
                _amount = u == 'ml' ? 5 : 1;
              }),
            ),
        ]),
        const Txt.label('When', muted: true),
        Wrapped([
          _choice(
            'Morning',
            on: !_needed && _morning,
            onTap: () => setState(() {
              _needed = false;
              _morning = !_morning;
            }),
          ),
          _choice(
            'Afternoon',
            on: !_needed && _afternoon,
            onTap: () => setState(() {
              _needed = false;
              _afternoon = !_afternoon;
            }),
          ),
          _choice(
            'Night',
            on: !_needed && _night,
            onTap: () => setState(() {
              _needed = false;
              _night = !_night;
            }),
          ),
          _choice(
            'Only when needed',
            on: _needed,
            kind: PorcelainKind.later,
            onTap: () => setState(() => _needed = !_needed),
          ),
        ]),
        if (_needed)
          PzInput(controller: _onlyIf, hint: 'Only if … (as your doctor said)', onChanged: (_) => setState(() {})),
        const Txt.label('Food', muted: true),
        Wrapped([
          for (final (f, w) in const [('after', 'After food'), ('before', 'Before food'), ('any', 'Any time')])
            _choice(w, on: _food == f, onTap: () => setState(() => _food = f)),
        ]),
        const Txt.label('For how long', muted: true),
        Wrapped([
          for (final d in const [3, 5, 7, 10, 14])
            _choice('$d days', on: _days == d, onTap: () => setState(() => _days = d)),
          _choice('Until told to stop', on: _days == null, onTap: () => setState(() => _days = null)),
        ]),
        PzInput(
          controller: _by,
          hint: '${MedCopy.toldByLabel}: ${MedCopy.toldByHint}',
          onChanged: (_) => setState(() {}),
        ),
        // MD6-01: an over-the-counter medicine, as the pack says (still typed by the person, never filled in by us)
        Wrapped([
          _choice(
            MedCopy.asOnPack,
            on: _by.text.trim() == MedCopy.asOnPack,
            onTap: () {
              setState(() => _by.text = _by.text.trim() == MedCopy.asOnPack ? '' : MedCopy.asOnPack);
            },
          ),
        ]),
        if (it.name.length >= 2)
          PorcelainCard(
            color: c.surface,
            child: Stacked([const Txt.caption('How it will read'), Txt.row(it.howToRead)], gap: 4),
          ),
        if (_bad case final b?) Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
        const Txt.caption('Snapping the strip or the prescription switches on soon.'),
      ], gap: 14),
    );
  }
}

// ---------------------------------------------------------------------------------------------------- MD10 stock

/// MD10: what's left in each strip, counted from the doses marked; never past the end of a course. A refill drafted from
/// a pharmacy waits for pharmacies.
class LiveStock extends StatefulWidget {
  const LiveStock({super.key});

  @override
  State<LiveStock> createState() => _LiveStockState();
}

class _LiveStockState extends State<LiveStock> {
  var _busy = false;
  String? _said;

  Future<void> _count(Medicine m, Future<void> Function() again) async {
    final n = await showPorcelainSheet<int>(
      context,
      title: 'Count what’s left',
      builder: (_) => _CountSheet(unit: m.item.unit, start: m.stock?.left.floor() ?? 10),
    );
    if (n == null || !mounted) return;
    final meds = _medsOf(context);
    setState(() => _busy = true);
    final wrong = await meds.service.setStock(m.key, n);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = wrong == null ? '${m.item.name}: ${MedCopy.left(n).toLowerCase()}.' : MedCopy.refused(wrong);
    });
    if (wrong == null) {
      meds.onChanged?.call();
      await again();
    }
  }

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, 'Stock and refill', 'Counting your strips'),
    builder: (context, v, stale, again) {
      final c = Porcelain.of(context).colors;
      final today = istDay(clock.now());
      final meds = [
        for (final m in v.medicines)
          if (!m.needed && !m.doneBy(today) && countable(m.item.unit)) m,
      ];
      return DetailScaffold(
        title: 'Stock and refill',
        onBack: () => back(context),
        hero: const Stacked([
          Txt.title('What’s left'),
          Txt.sub('Counted from the doses you mark. Never past the end of a course.', muted: true),
        ], gap: 6),
        sections: [
          if (stale) const OfflinePill(label: _staleLine),
          if (meds.isEmpty)
            const Txt.sub('Nothing to count: none of your medicines comes in a strip right now.', muted: true),
          for (final m in meds) ...[
            PorcelainCard(
              child: Stacked([
                Txt.row(m.item.name),
                if (m.stock == null)
                  const Txt.sub('Not counted yet.', muted: true)
                else ...[
                  if (daysLeft(m, today) case final left?)
                    BeadLine(
                      count: (m.endDay == null
                          ? left.clamp(1, 30)
                          : (m.endDay!.difference(today).inDays + 1).clamp(1, 30)),
                      filled: left.clamp(0, 30),
                      fill: stockState(m, today) == StockState.low ? c.warning : c.peach,
                      size: 14,
                    ),
                  Txt.caption(
                    '${MedCopy.left(m.stock!.left)}. ${switch (stockState(m, today)) {
                      StockState.low => MedCopy.low,
                      StockState.exact => MedCopy.exact,
                      StockState.ended => MedCopy.fresh(m.by),
                      _ => daysLeft(m, today) == null ? '' : MedCopy.enoughTill(today.add(Duration(days: daysLeft(m, today)!))),
                    }}',
                  ),
                ],
                CapsuleButton(
                  label: m.stock == null ? MedCopy.setCount : 'Count again',
                  tone: CapsuleTone.white,
                  onPressed: _busy ? null : () => _count(m, again),
                ),
              ], gap: 8),
            ),
            const SizedBox(height: 12),
          ],
          if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s)),
          const Txt.caption(MedCopy.reorderSoon),
        ],
      );
    },
  );
}

// ------------------------------------------------------------------------------------------------ MD13 large type

/// MD13: one moment, one big button, never under 150%.
class LiveLargeType extends StatefulWidget {
  const LiveLargeType({super.key});

  @override
  State<LiveLargeType> createState() => _LiveLargeTypeState();
}

class _LiveLargeTypeState extends State<LiveLargeType> {
  var _busy = false;
  List<String> _undo = const [];
  DateTime? _at;
  String? _bad;

  Future<void> _took(Moment m, DateTime day, Future<void> Function() again) async {
    if (_busy) return;
    final meds = _medsOf(context);
    setState(() {
      _busy = true;
      _bad = null;
    });
    final kept = <Dose>[];
    for (final (med, dose) in m.meds) {
      if (dose != null && dose.status != DoseStatus.later) continue;
      final r = await meds.service.log(med.key, day, m.slot, DoseStatus.taken);
      if (r.dose == null) {
        for (final k in kept) {
          await meds.service.undo(k.id);
        }
        if (mounted) {
          setState(() {
            _busy = false;
            _bad = MedCopy.refused(r.word ?? 'failed');
          });
        }
        return;
      }
      kept.add(r.dose!);
    }
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    setState(() {
      _busy = false;
      _undo = [for (final k in kept) k.id];
      _at = kept.isEmpty ? null : kept.last.at;
    });
    meds.onChanged?.call();
    await again();
  }

  Future<void> _undoIt(Future<void> Function() again) async {
    final meds = _medsOf(context);
    setState(() => _busy = true);
    for (final id in _undo) {
      await meds.service.undo(id);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _undo = const [];
      _at = null;
    });
    meds.onChanged?.call();
    await again();
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    minScaleFactor: 1.5,
    child: _ViewRead(
      skeleton: PlainPage(children: [_skeletons('Reading your medicines', n: 1)]),
      builder: (context, v, stale, again) {
        final now = clock.now();
        final today = istDay(now);
        final moments = momentsOn(v, today, now);
        final focus = focusOf(moments);
        final h = istMinute(now) ~/ 60;
        final hello = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
        final first = v.person?.first ?? LiveWorld.read(context)?.me.first ?? '';
        final c = Porcelain.of(context).colors;
        return PlainPage(
          children: [
            if (stale) const OfflinePill(label: _staleLine),
            Txt.greeting(first.isEmpty ? hello : '$hello, $first'),
            const SizedBox(height: 18),
            PorcelainCard(
              hero: true,
              child: _at != null
                  ? Stacked([
                      const Txt.title('Done.'),
                      TakenPill(label: 'Taken at ${BookCopy.time(_at!)}', onUndo: _busy ? null : () => _undoIt(again)),
                      Txt.sub(MedCopy.nextLine(focus), muted: true),
                    ], gap: 14)
                  : switch (focus?.state) {
                      MomentState.due || MomentState.later => Stacked([
                        Row(
                          children: [
                            const RisoIcon(RisoGlyph.capsule, size: 40),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Stacked([
                                Txt.label('At ${MedCopy.time(focus!.minute)}', muted: true),
                                Txt.title(MedCopy.what(focus.meds)),
                              ], gap: 2),
                            ),
                          ],
                        ),
                        Txt.sub([for (final x in focus.meds) x.$1.item.name].join(', ')),
                        CapsuleButton(
                          label: MedCopy.tookItBig,
                          icon: RisoGlyph.check,
                          large: true,
                          expand: true,
                          busy: _busy,
                          onPressed: _busy ? null : () => _took(focus, today, again),
                        ),
                        if (_bad case final b?) Semantics(liveRegion: true, child: Txt.sub(b, color: c.errorDeep)),
                      ], gap: 14),
                      MomentState.missed => const Txt.title(
                        'One from earlier is still open. Open your day to mark it.',
                      ),
                      MomentState.upcoming => Txt.title(
                        'Next: ${MedCopy.mealLower(focus!.slot)} at ${MedCopy.time(focus.minute)}.',
                      ),
                      _ => const Txt.title(MedCopy.nothingNow),
                    },
            ),
          ],
        );
      },
    ),
  );
}

// ------------------------------------------------------------------------------------------------- MD15 two weeks

/// MD15: two weeks of doses exactly as they were, with no judging words; the notes in the person's words; shared as
/// text through the phone's own share sheet.
class LiveTwoWeeks extends StatefulWidget {
  const LiveTwoWeeks({super.key});

  @override
  State<LiveTwoWeeks> createState() => _LiveTwoWeeksState();
}

class _LiveTwoWeeksState extends State<LiveTwoWeeks> {
  String? _said;
  static const _shareText = 'Share as text';

  static String text(MedsView v, DateTime now) {
    final (due, taken, skipped) = tally(v, now);
    return [
      'Medicines, the last 2 weeks${v.person == null ? '' : ' (${v.person!.name})'}',
      MedCopy.reportLine(taken, due),
      MedCopy.skippedLine(skipped),
      for (final m in v.medicines) '· ${m.item.name}: ${m.item.howToRead}',
      for (final n in v.notes) '“${n.text}” (${BookCopy.date(n.at)})',
      'Sent with ApneDoctors',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) => _ViewRead(
    skeleton: _detailSkeleton(context, 'Two weeks, as they were', 'Reading two weeks'),
    builder: (context, v, stale, again) {
      final now = clock.now();
      final today = istDay(now);
      final grid = twoWeeks(v, now);
      final (due, taken, skipped) = tally(v, now);
      int code(GridCell g) => switch (g) {
        GridCell.taken => 1,
        GridCell.late => 2,
        GridCell.skipped => 3,
        GridCell.open => 0,
        GridCell.none => -1,
      };
      final rows = [
        for (final s in Slot.fixed)
          if (grid.any((d) => d.$2[s] != GridCell.none)) (MedCopy.meal(s), [for (final d in grid) code(d.$2[s]!)]),
      ];
      final from = today.subtract(const Duration(days: 13));
      return DetailScaffold(
        title: 'Two weeks, as they were',
        onBack: () => back(context),
        hero: Stacked([
          Txt.title(
            v.medicines.isEmpty ? 'No medicines in these two weeks' : v.medicines.map((m) => m.item.name).join(', '),
          ),
          Txt.sub(
            '${BookCopy.date(from)} to ${BookCopy.date(today)} · ${MedCopy.reportLine(taken, due)} ${MedCopy.skippedLine(skipped)}',
            muted: true,
          ),
        ], gap: 6),
        sections: [
          if (stale) const OfflinePill(label: _staleLine),
          if (rows.isNotEmpty) DoseGrid(rows),
          const SizedBox(height: 14),
          const Txt.caption(MedCopy.sees),
          if (v.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Section(
              'Your notes',
              child: Stacked([
                for (final n in v.notes.take(8)) Txt.sub('“${n.text}” · ${BookCopy.date(n.at)}', muted: true),
              ], gap: 6),
            ),
          ],
          if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s)),
          const SizedBox(height: 8),
          CapsuleButton(
            label: _shareText,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () async {
              final wrong = await LiveWorld.read(context)?.save(ShareText(text(v, now)));
              if (mounted) setState(() => _said = wrong);
            },
          ),
        ],
        action: dock(PaperWords.shareAsPdf, () async {
          final world = LiveWorld.read(context);
          final who = v.person?.name ?? world?.me.full ?? '';
          final wrong = await world?.save(SharePdf(twoWeeksDoc(v, now, who: who)));
          if (mounted) setState(() => _said = wrong);
        }),
      );
    },
  );
}

// ------------------------------------------------------------------------------------------------ MD16 course done

/// MD16: the course's last dose marked. How it went, as it was; it leaves your day; leftovers are the pharmacist's to
/// advise on, never ours.
class LiveCourseDone extends StatelessWidget {
  const LiveCourseDone({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final done = _medsOf(context).done;
    if (done == null) {
      return FullMoment(
        hero: const ACircle(child: AMark(size: 72, asleep: true)),
        title: 'Nothing finished just now',
        line: 'When a course’s last dose is marked, it shows here.',
        onClose: () => back(context),
        actions: [dock('Back to your day', () => back(context))],
      );
    }
    final (m, t) = done;
    final days = m.endDay == null ? 1 : m.endDay!.difference(m.startDay).inDays + 1;
    final unit = unitWord(m.item.unit, 2);
    return FullMoment(
      hero: BeadRing(
        count: t.$1.clamp(1, 60),
        filled: t.$2.clamp(0, 60),
        fill: c.mint,
        size: 200,
        child: RisoIcon(RisoGlyph.check, size: 56, color: c.mintDeep),
      ),
      title: '${_first(m.item.name)}, done',
      line:
          '${MedCopy.doneCount(t, days)} ${MedCopy.doneHow(t)} It leaves your day now. '
          'Any $unit left? Ask your pharmacist what to do with them.',
      actions: [CapsuleButton(label: MedCopy.lovely, onPressed: () => back(context), expand: true)],
      onClose: () => back(context),
    );
  }
}

/// Two weeks of doses as a PDF made on the phone, for a doctor: every moment as it was marked, drawn as the screen's
/// own dots, the counts in the screen's own words, each medicine as the doctor wrote it and the notes in the person's
/// words. No judging word (MD15-PDF).
PaperDoc twoWeeksDoc(MedsView v, DateTime now, {String who = ''}) {
  final today = istDay(now);
  final from = today.subtract(const Duration(days: 13));
  final grid = twoWeeks(v, now);
  final (due, taken, skipped) = tally(v, now);
  PaperCell cell(GridCell g) => switch (g) {
    GridCell.taken => PaperCell.taken,
    GridCell.late => PaperCell.late,
    GridCell.skipped => PaperCell.skipped,
    GridCell.open => PaperCell.open,
    GridCell.none => PaperCell.none,
  };
  final rows = [
    for (final s in Slot.fixed)
      if (grid.any((d) => d.$2[s] != GridCell.none)) (MedCopy.meal(s), [for (final d in grid) cell(d.$2[s]!)]),
  ];
  final name = who.trim().isEmpty ? 'Two weeks of medicines' : who.trim();
  return PaperDoc(
    kind: 'Two weeks of doses',
    tone: PaperTone.visit,
    issuer: name,
    issuerLines: const ['As marked on their phone in ApneDoctors'],
    reference: '${paperDay(from)} to ${paperDay(today)}',
    about: [('From', paperDay(from)), ('To', paperDay(today))],
    blocks: [
      PaperText('${MedCopy.reportLine(taken, due)} ${MedCopy.skippedLine(skipped)}', strong: true),
      if (rows.isNotEmpty) ...[
        const PaperHeading('Every moment, as marked'),
        PaperGrid(days: [for (final d in grid) '${d.$1.day}'], rows: rows),
      ],
      if (v.medicines.isNotEmpty) ...[
        const PaperHeading('The medicines'),
        PaperMeds([for (final m in v.medicines) PaperMed(m.item.name, how: m.item.howToRead)]),
      ],
      if (v.notes.isNotEmpty) ...[
        const PaperHeading('Notes, in their own words'),
        PaperBullets([for (final n in v.notes) '“${n.text}” · ${paperDay(n.at)}']),
      ],
    ],
    small: const ['Exactly as marked. Nothing is added, judged or explained by ApneDoctors.'],
    madeAt: now,
    fileName: paperFileName(['two weeks of doses', paperDay(today)], now),
    title: 'Two weeks of doses',
  );
}
