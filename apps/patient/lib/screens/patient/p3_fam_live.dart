// Fam in the real app (plan/deep/07-fam.md), on the live fam service, booking and medicines: the same drawn screens as
// the atlas with the person's own fam. Two kinds of person, kept apart everywhere: someone with their own account shares
// by their own choice, said yes to on their own phone with nothing pre-ticked, and every look of yours is written in
// their "who looked"; someone you manage lives inside your account, and you act for them (their day, their visits, their
// papers, through you). Home ranks what needs you first; a quiet person takes one line. While the account can't keep
// fam yet, every fam screen says so plainly ("switches on soon"), never an error and never a sample; the people you
// manage are here already. Each read shows the last good one at once (cache-first) and says so when it's old.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/book/book.dart' show Person, Visit, istDay;
import '../../features/fam/fam.dart';
import '../../features/meds/meds.dart'
    show GridCell, MedCopy, MedsView, Moment, MomentState, Slot, momentsOn, twoWeeks, weekCount;
import '../../features/records/records.dart' show PaperRecord, RecordKind, RecordsCopy;
import '../kit.dart';
import 'p3_stay_live.dart' show stayLine;

/// The fam holder of the real app; these screens are only built inside one.
LiveFam _famOf(BuildContext context) => LiveWorld.read(context)!.fam!;

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

String _first(String name) => name.trim().split(RegExp(r'\s+')).first;

/// "9:10 am", India's clock.
String _hm(DateTime at) {
  final t = indiaTime(at);
  final h = t.hour % 12;
  return '${h == 0 ? 12 : h}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'am' : 'pm'}';
}

/// "Today, 11:30 am", "Tomorrow, 9:00 am", "Mon 14 Dec, 11:00 am".
String _when(DateTime at, DateTime now) {
  final d = istDay(at);
  final today = istDay(now);
  final gap = d.difference(today).inDays;
  final day = switch (gap) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => '${_days[d.weekday - 1].substring(0, 3)} ${d.day} ${_months[d.month - 1].substring(0, 3)}',
  };
  return '$day, ${_hm(at)}';
}

/// "2 December 2026".
String _long(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

Future<T?> _soft<T>(Future<T> f) async {
  try {
    return await f;
  } catch (_) {
    return null;
  }
}

/// Opens a fam screen on top; answers what it closed with (true: something changed, read again).
Future<Object?> _open(BuildContext context, String id) => GoRouter.of(context).push<Object?>('/s/$id');

/// Closes this screen, telling the one below that something changed.
void _done(BuildContext context) => GoRouter.of(context).pop(true);

/// A yes before something stops.
Future<bool> _sure(BuildContext context, {required String title, required String line, required String yes}) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (context) => Stacked([
        Txt.sub(line),
        CapsuleButton(label: yes, onPressed: () => Navigator.of(context).pop(true), expand: true),
        CapsuleButton(
          label: FamCopy.notNow,
          tone: CapsuleTone.white,
          onPressed: () => Navigator.of(context).pop(false),
          expand: true,
        ),
      ], gap: 12),
    ) ??
    false;

const _staleLine = 'Can’t reach ApneDoctors. Showing what was read last.';

/// The words fam's own screens use for "switches on soon".
const _soon = SoonCard(title: FamCopy.soonTitle, line: FamCopy.soonLine);

/// One adult who could join your fam, from the people you booked for: who, and how many visits.
(Person, int)? famSuggestion(List<Person> people, List<Visit> visits, FamView? v, DateTime now) {
  final year = istDay(now).year;
  final taken = {for (final l in v?.lookOutFor ?? const <FamLink>[]) l.name.trim().toLowerCase()};
  (Person, int)? best;
  for (final p in people) {
    final adult = (p.age ?? (year - p.birthYear)) >= 18;
    if (!adult || taken.contains(p.name.trim().toLowerCase())) continue;
    final n = visits.where((x) => x.personId == p.id).length;
    if (n > 0 && (best == null || n > best.$2)) best = (p, n);
  }
  return best;
}

/// What a code typed looks like to the server: letters and digits only, in capitals ("abcd-2345" → "ABCD2345").
String famCode(String typed) => typed.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// The blush band over someone else's things: whose they are, and that the look is kept.
class _SharedBy extends StatelessWidget {
  const _SharedBy(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: double.infinity,
      color: c.blush,
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
      child: Txt.label('Shared by ${_first(name)} · they see that you looked', color: c.blushDeep, bold: true),
    );
  }
}

/// The lilac band over someone you manage: they live in your account, and you act for them.
class _ThroughYou extends StatelessWidget {
  const _ThroughYou(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      width: double.infinity,
      color: c.lilac,
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
      child: Txt.label('${_first(name)} is in your account · you act for them', color: c.lilacDeep, bold: true),
    );
  }
}

class _CantReach extends StatelessWidget {
  const _CantReach({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Stacked([
    const OfflinePill(label: 'Can’t reach ApneDoctors right now.'),
    const Txt.sub(FamCopy.couldNotLoad),
    CapsuleButton(label: FamCopy.tryAgain, tone: CapsuleTone.white, onPressed: onRetry),
  ], gap: 12);
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({this.label, this.seed = 0});

  final String? label;
  final int seed;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: label,
      child: Column(children: [for (var i = 0; i < 3; i++) SkeletonRow(seed: seed + i)]),
    ),
  );
}

/// A line that says what didn't go through, in words, where the person is looking.
Widget _wrongLine(BuildContext context, String line) {
  final c = Porcelain.of(context).colors;
  return Semantics(liveRegion: true, child: Txt.sub(line, color: c.warningDeep));
}

// ---------------------------------------------------------------------------------------------------- FAMHOME

/// FAMHOME: your fam, ranked by what needs you (someone who hasn't said "I'm okay" by 11, a dose of someone you manage
/// still open, your own "I'm okay", a code that ran out), then the people: those you look out for, those you manage,
/// those who look out for you. Nothing here opens anyone's things: that happens only on their page, and is logged.
class LiveFamHome extends StatefulWidget {
  const LiveFamHome({super.key});

  @override
  State<LiveFamHome> createState() => _LiveFamHomeState();
}

class _LiveFamHomeState extends State<LiveFamHome> {
  late final LiveFam _f = _famOf(context);
  var _failed = false;
  var _stale = false;
  var _okayBusy = false;
  String? _okayWrong;
  DateTime? _okaySaid;
  String? _againBusy;
  String? _againWrong;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final got = await Future.wait<Object?>([
      _soft<FamView?>(_f.service.view()),
      _soft<List<Person>>(_f.book.people()),
      _soft<List<Visit>>(_f.book.visits()),
    ]);
    if (!mounted) return;
    final v = got[0] as FamView?;
    final people = got[1] as List<Person>?;
    if (v != null) _f.kept = v;
    if (people != null) _f.people = people;
    if (got[2] case final List<Visit> x) _f.visits = x;
    // the days of the people you manage live in your own account: reading them is in nobody's "who looked"
    final ps = _f.people ?? const <Person>[];
    final days = await Future.wait([for (final p in ps) _soft(_f.meds.view(personId: p.id))]);
    if (!mounted) return;
    for (final (i, p) in ps.indexed) {
      if (days[i] case final MedsView d) _f.days[p.id] = d;
    }
    setState(() {
      _failed = _f.kept == null && _f.people == null;
      _stale = (v == null && _f.kept != null) || (people == null && _f.people != null);
    });
  }

  Future<void> _reopen(String id) async {
    final r = await _open(context, id);
    if (mounted && r != null) unawaited(_load());
  }

  void _member({String? linkId, String? personId}) {
    _f
      ..linkId = linkId
      ..personId = personId;
    _reopen('MEMBER');
  }

  Future<void> _sayOkay() async {
    if (_okayBusy) return;
    setState(() {
      _okayBusy = true;
      _okayWrong = null;
    });
    final at = await _f.service.okayToday();
    if (!mounted) return;
    setState(() {
      _okayBusy = false;
      if (at == null) {
        _okayWrong = FamCopy.notSaved;
        return;
      }
      _okaySaid = at;
      final k = _f.kept;
      if (k != null) {
        _f.kept = FamView(
          today: k.today,
          teen: k.teen,
          lookOutFor: k.lookOutFor,
          lookOutForMe: k.lookOutForMe,
          okayToday: at,
          sharesOkay: k.sharesOkay,
          on: k.on,
        );
      }
    });
    if (at != null) _f.onChanged?.call();
  }

  /// A code that ran out: a new one for the same person, sent by you.
  Future<void> _inviteAgain(FamLink l) async {
    if (_againBusy != null) return;
    setState(() {
      _againBusy = l.id;
      _againWrong = null;
    });
    final r = await _f.service.invite(l.name, l.relation);
    if (!mounted) return;
    final code = r.code;
    if (code == null) {
      setState(() {
        _againBusy = null;
        _againWrong = famRefusal(r.word);
      });
      return;
    }
    _f.made = (name: l.name, code: code);
    await _open(context, 'ADDFAM-code');
    if (!mounted) return;
    setState(() => _againBusy = null);
    unawaited(_load());
  }

  void _code(FamLink l) {
    final code = l.code;
    if (code == null) return;
    _f.made = (name: l.name, code: code);
    _reopen('ADDFAM-code');
  }

  Future<void> _theirDay(Person p) async {
    final m = LiveWorld.read(context)?.meds;
    final was = m?.personId;
    m?.personId = p.id;
    await _open(context, 'MD1');
    m?.personId = was;
    if (mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final v = _f.kept;
    final people = _f.people;
    if (v == null && people == null) {
      return _home(
        context,
        line: 'Reading your fam.',
        sections: [
          if (_failed)
            _CantReach(
              onRetry: () {
                setState(() => _failed = false);
                _load();
              },
            )
          else ...[
            const _CardSkeleton(label: 'Reading your fam'),
            const SizedBox(height: 14),
            const _CardSkeleton(seed: 3),
          ],
        ],
      );
    }
    final now = clock.now();
    final cards = _cards(context, v, people ?? const [], now);
    final line = switch (cards.length) {
      0 => 'Nothing needs you.',
      1 => 'One thing needs you.',
      final n => '$n things need you.',
    };
    return _home(
      context,
      line: line,
      add: v != null && v.on && !v.teen,
      stack: cards.isEmpty ? null : FloatStack(cards: cards),
      sections: _sections(context, v, people ?? const [], now),
    );
  }

  List<Widget> _cards(BuildContext context, FamView? v, List<Person> people, DateTime now) {
    final c = Porcelain.of(context).colors;
    final lv = v != null && v.on ? v : null;
    final today = istDay(now);
    final out = <Widget>[];
    // 1. someone who shares "I'm okay" hasn't said it, and it's past 11 (when their note would have gone out)
    if (lv != null && indiaTime(now).hour >= 11) {
      for (final l in lv.lookOutFor) {
        if (!l.active || !l.shares.contains(FamShare.okay) || l.okayAt != null) continue;
        out.add(
          Stacked([
            const StatePill('Not yet today', tone: Tone.warning),
            Txt.title('${_first(l.name)} hasn’t said I’m okay yet'),
            const Txt.sub('It usually comes by 11. A call is often the quickest way to know.', muted: true),
            CapsuleButton(
              label: 'Open ${_first(l.name)}',
              onPressed: () => _member(linkId: l.id),
            ),
          ], gap: 8),
        );
      }
    }
    // 2. a dose of someone you manage, still open today (theirs to take; you mark it for them, through you)
    for (final p in people) {
      final d = _f.days[p.id];
      if (d == null) continue;
      final ms = momentsOn(d, today, now);
      final Moment? m =
          ms.where((x) => x.state == MomentState.missed).firstOrNull ??
          ms.where((x) => x.state == MomentState.due).firstOrNull;
      if (m == null) continue;
      final missed = m.state == MomentState.missed;
      out.add(
        Stacked([
          if (missed)
            const StatePill('Still open', tone: Tone.warning)
          else
            KindPill(label: 'Now', palette: PorcelainKind.now.palette(c), now: true),
          Txt.title(
            missed
                ? '${_first(p.name)}’s ${MedCopy.mealLower(m.slot)} dose isn’t marked'
                : '${_first(p.name)}’s ${MedCopy.mealLower(m.slot)} dose is due',
          ),
          Txt.sub('${MedCopy.meal(m.slot)} · ${MedCopy.time(m.minute)} · ${MedCopy.what(m.meds)}', muted: true),
          CapsuleButton(label: '${_first(p.name)}’s day', onPressed: () => _theirDay(p)),
        ], gap: 8),
      );
    }
    // 3. your own "I'm okay", when someone looks out for it
    final said = _okaySaid;
    if (said != null) {
      out.add(
        Stacked([
          KindPill(label: 'Done', palette: PorcelainKind.report.palette(c)),
          const Txt.title('Your fam knows you’re okay'),
          Txt.sub(FamCopy.okayDone(_hm(said)), muted: true),
        ], gap: 8),
      );
    } else if (lv != null && lv.sharesOkay && lv.okayToday == null && !lv.teen) {
      out.add(
        Stacked([
          KindPill(label: 'Today', palette: PorcelainKind.fam.palette(c)),
          const Txt.title(FamCopy.okayTitle),
          const Txt.sub(FamCopy.okayLine, muted: true),
          if (_okayWrong case final w?) _wrongLine(context, w),
          CapsuleButton(label: FamCopy.okayButton, busy: _okayBusy, onPressed: _okayBusy ? null : _sayOkay),
        ], gap: 8),
      );
    }
    // 4. a code that ran out before they used it
    if (lv != null) {
      for (final l in lv.lookOutFor) {
        if (l.active || !l.expired) continue;
        out.add(
          Stacked([
            KindPill(label: 'Code', palette: PorcelainKind.later.palette(c)),
            Txt.title('${_first(l.name)}’s code ran out'),
            const Txt.sub('Codes last 7 days. Make a new one and send it yourself.', muted: true),
            if (_againWrong case final w?) _wrongLine(context, w),
            CapsuleButton(
              label: 'Invite again',
              busy: _againBusy == l.id,
              onPressed: _againBusy != null ? null : () => _inviteAgain(l),
            ),
          ], gap: 8),
        );
      }
    }
    return out;
  }

  List<Widget> _sections(BuildContext context, FamView? v, List<Person> people, DateTime now) {
    final lv = v != null && v.on ? v : null;
    final managed = [
      for (final p in people)
        personRow(
          p.name,
          kind: PorcelainKind.later,
          sub: _daySub(p, now),
          onTap: () => _member(personId: p.id),
        ),
    ];
    return [
      if (_stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
      if (v == null || !v.on) ...[_soon, const SizedBox(height: 14)],
      if (lv != null && lv.teen) ...[
        const SoonCard(title: 'Fam is for 18 and over', line: FamCopy.notForAge),
        const SizedBox(height: 14),
      ],
      if (lv != null && !lv.teen)
        Section(
          'You look out for',
          child: lv.lookOutFor.isEmpty
              ? PorcelainCard(
                  child: Stacked([
                    const Txt.sub(FamCopy.nobody, muted: true),
                    CapsuleButton(
                      label: FamCopy.add,
                      icon: RisoGlyph.plus,
                      tone: CapsuleTone.white,
                      onPressed: () => _reopen('ADDFAM'),
                    ),
                  ], gap: 12),
                )
              : ListCard(children: [for (final l in lv.lookOutFor) _linkRow(l)]),
        ),
      Section(
        'People you manage',
        child: managed.isEmpty
            ? const PorcelainCard(child: Txt.sub(FamCopy.children, muted: true))
            : ListCard(children: managed),
      ),
      if (lv != null && !lv.teen) ...[
        Section(
          'Look out for you',
          child: lv.lookOutForMe.isEmpty
              ? const PorcelainCard(child: Txt.sub(FamCopy.nobodyForMe, muted: true))
              : ListCard(
                  children: [
                    for (final w in lv.lookOutForMe)
                      personRow(
                        w.name,
                        sub: FamCopy.sees(w.shares),
                        onTap: () {
                          _f.watcherId = w.id;
                          _reopen('INVITE');
                        },
                      ),
                  ],
                ),
        ),
        if (lv.okayToday case final at? when _okaySaid == null) ...[
          Txt.caption(FamCopy.okayDone(_hm(at))),
          const SizedBox(height: 14),
        ],
        Section(
          'More',
          child: ListCard(
            children: [
              kindRow(
                FamCopy.haveCode,
                sub: 'Join the fam of someone who sent you one',
                glyph: RisoGlyph.fam,
                kind: PorcelainKind.fam,
                onTap: () {
                  _f.watcherId = null;
                  _reopen('INVITE');
                },
              ),
              kindRow(
                WeeklyCopy.title,
                sub: 'Each person’s last seven days, from what they share',
                glyph: RisoGlyph.calendar,
                kind: PorcelainKind.fam,
                onTap: () => _reopen('WEEKLY'),
              ),
              kindRow(
                FamCopy.whoLooked,
                sub: FamCopy.whoLookedLine,
                glyph: RisoGlyph.records,
                kind: PorcelainKind.later,
                onTap: () => _whoLooked(context),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  ListRow _linkRow(FamLink l) {
    if (l.active) {
      final sub = l.shares.contains(FamShare.okay)
          ? (l.okayAt == null ? FamCopy.okayNotYet : FamCopy.okaySaid(_hm(l.okayAt!)))
          : _shares(l.shares);
      return personRow(
        l.name,
        sub: sub,
        onTap: () => _member(linkId: l.id),
      );
    }
    // the state in words under the name, never a pill beside it (a name never squeezes at large text)
    final code = l.code;
    return personRow(
      l.name,
      sub: l.expired || code == null ? FamCopy.expired : FamCopy.invited(code),
      onTap: l.expired || code == null ? () => _inviteAgain(l) : () => _code(l),
    );
  }

  /// "Shares appointments, medicines today" (what they chose for you to see).
  String _shares(Set<FamShare> s) => s.isEmpty
      ? FamCopy.sharesNothing
      : 'Shares ${[for (final x in FamShare.values)
          if (s.contains(x)) x.short].join(', ')}';

  /// The one quiet line for someone you manage: their day so far.
  String _daySub(Person p, DateTime now) {
    final d = _f.days[p.id];
    if (d == null) return 'Through you · their day, visits and papers';
    final ms = momentsOn(d, istDay(now), now);
    if (ms.isEmpty) return 'Through you · nothing due today';
    final done = ms.where((m) => m.state == MomentState.done).length;
    return 'Through you · $done of ${ms.length} done today';
  }

  Future<void> _whoLooked(BuildContext context) =>
      showPorcelainSheet<void>(context, title: 'Who looked at your things', builder: (context) => const _WhoLooked());

  Widget _home(
    BuildContext context, {
    required String line,
    bool add = false,
    Widget? stack,
    List<Widget> sections = const [],
  }) {
    final c = Porcelain.of(context).colors;
    return PorcelainHomeScaffold(
      topLeft: Row(
        children: [
          BackCircle(onPressed: () => back(context)),
          const Spacer(),
        ],
      ),
      topRight: add
          ? CapsuleButton(
              label: 'Add',
              icon: RisoGlyph.plus,
              tone: CapsuleTone.white,
              onPressed: () => _reopen('ADDFAM'),
            )
          : const SizedBox.shrink(),
      dateLine: Row(
        children: [
          const RisoIcon(RisoGlyph.fam, size: 18),
          const SizedBox(width: 7),
          Flexible(child: Txt.label(dayLine(indiaTime(clock.now())), muted: true)),
        ],
      ),
      greeting: 'Fam',
      rolling: RollingText(
        key: ValueKey(line),
        style: PorcelainText.body.copyWith(color: c.muted),
        lines: [(line, c.blushPrint)],
      ),
      stack: stack,
      sections: sections,
      caughtUp: _f.kept == null && _f.people == null ? null : 'Only what each person shares.',
      bar: PorcelainBar(
        current: 2,
        onTab: (i) {
          if (i != 2) to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]);
        },
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }
}

/// Who opened your things, newest first: every look by someone in your fam, the last 90 days.
class _WhoLooked extends StatefulWidget {
  const _WhoLooked();

  @override
  State<_WhoLooked> createState() => _WhoLookedState();
}

class _WhoLookedState extends State<_WhoLooked> {
  List<Looked>? _looked;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _soft(_famOf(context).service.whoLooked());
    if (!mounted) return;
    setState(() {
      _looked = r;
      _failed = r == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = _looked;
    final now = clock.now();
    return Stacked([
      const Txt.sub(FamCopy.lookedWhy, muted: true),
      if (_failed)
        _CantReach(
          onRetry: () {
            setState(() => _failed = false);
            _load();
          },
        )
      else if (l == null)
        const _CardSkeleton(label: 'Reading who looked')
      else if (l.isEmpty)
        const Txt.sub(FamCopy.nobodyLooked)
      else
        ListCard(
          children: [
            for (final x in l.take(30))
              personRow(x.who, sub: '${FamCopy.lookedLine(_first(x.who), x.what)} · ${_when(x.at, now)}'),
          ],
        ),
    ], gap: 14);
  }
}

// ------------------------------------------------------------------------------------------------------------ MEMBER

/// MEMBER: one person. Someone who shares with you: only what they turned on (I'm okay, appointments, today's medicines
/// on their arc, their papers), read once as the page opens and written in their "who looked". Someone you manage:
/// their day, their next visit and their papers, all inside your account, through you.
class LiveMember extends StatefulWidget {
  const LiveMember({super.key});

  @override
  State<LiveMember> createState() => _LiveMemberState();
}

class _LiveMemberState extends State<LiveMember> {
  late final LiveFam _f = _famOf(context);
  late final String? _link = _f.linkId;
  late final String? _person = _f.personId;
  var _failed = false;
  var _stale = false;
  var _read = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final link = _link;
    final person = _person;
    if (link != null) {
      // one look per opening: it's written in their "who looked"
      final m = await _soft(_f.service.member(link));
      if (!mounted) return;
      if (m != null) _f.members[link] = m;
      setState(() {
        _read = true;
        _failed = _f.members[link] == null;
        _stale = m == null && _f.members[link] != null;
      });
    } else if (person != null) {
      final got = await Future.wait<Object?>([_soft(_f.meds.view(personId: person)), _soft(_f.book.visits())]);
      if (!mounted) return;
      if (got[0] case final MedsView d) _f.days[person] = d;
      if (got[1] case final List<Visit> x) _f.visits = x;
      setState(() {
        _read = true;
        _stale = got[0] == null || got[1] == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = _link;
    final person = _person;
    if (link != null) return _linked(context, link);
    final p = (_f.people ?? const <Person>[]).where((x) => x.id == person).firstOrNull;
    if (p == null) {
      return DetailScaffold(title: 'Your fam', onBack: () => back(context), sections: const [_soon]);
    }
    return _managed(context, p);
  }

  // ---- someone who shares with you

  Widget _linked(BuildContext context, String link) {
    final m = _f.members[link];
    final l = _f.kept?.lookOutFor.where((x) => x.id == link).firstOrNull;
    final name = m?.name ?? l?.name ?? 'Your fam';
    if (m == null) {
      return DetailScaffold(
        title: _first(name),
        onBack: () => back(context),
        band: _SharedBy(name),
        sections: [
          if (_failed && _read)
            _CantReach(
              onRetry: () {
                setState(() => _failed = false);
                _load();
              },
            )
          else ...[
            _CardSkeleton(label: 'Opening what ${_first(name)} shares'),
            const SizedBox(height: 14),
            const _CardSkeleton(seed: 3),
          ],
        ],
      );
    }
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final s = m.shares;
    final visits = [
      for (final x in m.visits ?? const <FamVisit>[])
        if (!istDay(x.startsAt).isBefore(istDay(now))) x,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final papers = [...?m.records]..sort((a, b) => b.on.compareTo(a.on));
    return DetailScaffold(
      title: _first(m.name),
      onBack: () => back(context),
      band: _SharedBy(m.name),
      hero: Row(
        children: [
          Initial(m.name, size: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Stacked([
              Txt.title(m.relation.label),
              Txt.sub('They chose what you see here.', color: c.muted),
            ], gap: 4),
          ),
        ],
      ),
      sections: [
        if (_stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
        if (s.isEmpty) const PorcelainCard(child: Txt.sub(FamCopy.sharesNothing, muted: true)),
        if (s.contains(FamShare.okay))
          Section(
            'I’m okay',
            child: ListCard(
              children: [
                kindRow(
                  m.okayAt == null ? FamCopy.okayNotYet : FamCopy.okaySaid(_hm(m.okayAt!)),
                  glyph: RisoGlyph.heart,
                  kind: m.okayAt == null ? PorcelainKind.later : PorcelainKind.report,
                ),
              ],
            ),
          ),
        if (s.contains(FamShare.medicines)) Section('${_first(m.name)}’s day', child: _arc(context, m.meds, now)),
        if (s.contains(FamShare.visits))
          Section(
            'Appointments',
            child: visits.isEmpty
                ? const PorcelainCard(child: Txt.sub(FamCopy.noAppointments, muted: true))
                : ListCard(
                    children: [
                      for (final x in visits.take(3))
                        kindRow(
                          _when(x.startsAt, now),
                          sub: ['Dr ${x.doctor}', ?x.place, 'token ${x.token}'].join(' · '),
                          glyph: RisoGlyph.ticket,
                          kind: PorcelainKind.visit,
                        ),
                    ],
                  ),
          ),
        if (s.contains(FamShare.hospital))
          Section(
            'In hospital',
            child: (m.stays ?? const <FamStay>[]).isEmpty
                ? const PorcelainCard(child: Txt.sub(FamCopy.noStay, muted: true))
                : Stacked([
                    for (final x in m.stays!)
                      PorcelainCard(
                        child: Stacked([
                          Txt.row(FamCopy.stayAt(x)),
                          Txt.sub(FamCopy.stayLine(x, now), muted: true),
                          if (x.steps case final st?) ...[
                            const SizedBox(height: 6),
                            Builder(
                              builder: (context) {
                                final l = stayLine(st, home: x.home, now: now);
                                return StatusLine(steps: l.steps, current: l.current);
                              },
                            ),
                          ],
                        ], gap: 4),
                      ),
                  ], gap: 12),
          ),
        if (s.contains(FamShare.records))
          Section(
            'Reports and prescriptions',
            child: papers.isEmpty
                ? const PorcelainCard(child: Txt.sub(FamCopy.noPapers, muted: true))
                : ListCard(
                    children: [
                      for (final p in papers.take(3)) _paperRow(context, p),
                      if (papers.length > 3)
                        kindRow(
                          'All ${papers.length} papers',
                          glyph: RisoGlyph.records,
                          onTap: () => _open(context, 'FAMREC'),
                        ),
                    ],
                  ),
          ),
        const Txt.caption(FamCopy.logged),
        const SizedBox(height: 18),
        CapsuleButton(
          label: FamCopy.stopLooking(_first(m.name)),
          tone: CapsuleTone.white,
          onPressed: () async {
            final r = await _open(context, 'Y5c');
            if (r == true && context.mounted) _done(context);
          },
        ),
      ],
    );
  }

  Widget _paperRow(BuildContext context, PaperRecord p) => kindRow(
    p.title,
    sub: [?p.place, _long(p.on)].join(' · '),
    glyph: p.kind == RecordKind.prescription ? RisoGlyph.capsule : RisoGlyph.tube,
    kind: p.kind == RecordKind.prescription ? PorcelainKind.now : PorcelainKind.report,
    onTap: () {
      _f.paperId = p.id;
      _open(context, 'FAMREP');
    },
  );

  // ---- someone you manage

  Widget _managed(BuildContext context, Person p) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final first = _first(p.name);
    final d = _f.days[p.id];
    final next = [
      for (final v in _f.visits ?? const <Visit>[])
        if (v.personId == p.id && v.upcoming(now)) v,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return DetailScaffold(
      title: first,
      onBack: () => back(context),
      band: _ThroughYou(p.name),
      hero: Row(
        children: [
          Initial(p.name, kind: PorcelainKind.later, size: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Stacked([
              Txt.title(p.age == null ? p.name : '${p.name}, ${p.age}'),
              Txt.sub('In your account. You book, mark and keep things for them.', color: c.muted),
            ], gap: 4),
          ),
        ],
      ),
      sections: [
        if (_stale && _read) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
        Section(
          '$first’s day',
          child: !_read && d == null ? const _CardSkeleton(label: 'Reading their day') : _arc(context, d, now),
        ),
        CapsuleButton(
          label: 'Open $first’s day',
          onPressed: () async {
            final m = LiveWorld.read(context)?.meds;
            final was = m?.personId;
            m?.personId = p.id;
            await _open(context, 'MD1');
            m?.personId = was;
            if (mounted) unawaited(_load());
          },
        ),
        const SizedBox(height: 18),
        Section(
          '$first’s next visit',
          child: next.isEmpty
              ? PorcelainCard(
                  child: Stacked([
                    const Txt.sub(FamCopy.noAppointments, muted: true),
                    CapsuleButton(
                      label: 'Book for $first',
                      tone: CapsuleTone.white,
                      onPressed: () => to(context, 'F3'),
                    ),
                  ], gap: 12),
                )
              : ListCard(
                  children: [
                    for (final v in next.take(2))
                      kindRow(
                        _when(v.startsAt, now),
                        sub: '${v.doctor.fullName} · ${v.place.name} · token ${v.token}',
                        glyph: RisoGlyph.ticket,
                        kind: PorcelainKind.visit,
                        onTap: () {
                          LiveWorld.read(context)?.book?.following = v;
                          to(context, 'V6');
                        },
                      ),
                  ],
                ),
        ),
        Section(
          '$first’s papers',
          child: ListCard(
            children: [
              kindRow(
                '$first’s records',
                sub: 'Visits, papers and vaccines, as printed',
                glyph: RisoGlyph.records,
                kind: PorcelainKind.report,
                onTap: () => _theirRecords(context, p),
              ),
              kindRow(
                'Add an old paper',
                sub: 'Typed as printed, into $first’s records',
                glyph: RisoGlyph.plus,
                onTap: () => to(context, 'FAMSCAN'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _theirRecords(BuildContext context, Person p) async {
    final r = LiveWorld.read(context)?.records;
    final was = r?.personId;
    r?.personId = p.id;
    await _open(context, 'R1');
    r?.personId = was;
  }

  /// Their day on the arc: each moment as a bead, theirs to mark (or yours, through you, for someone you manage).
  Widget _arc(BuildContext context, MedsView? d, DateTime now) {
    if (d == null) return const PorcelainCard(child: Txt.sub(FamCopy.noMedicines, muted: true));
    final ms = momentsOn(d, istDay(now), now);
    if (ms.isEmpty) return const PorcelainCard(child: Txt.sub(FamCopy.noMedicines, muted: true));
    final day = d.dayOrDefault;
    double at(int minute) => ((minute - day.wake) / (day.sleep - day.wake)).clamp(0.0, 1.0);
    Bead bead(MomentState s) => switch (s) {
      MomentState.done => Bead.taken,
      MomentState.due => Bead.next,
      MomentState.later => Bead.later,
      MomentState.missed => Bead.missed,
      MomentState.upcoming => Bead.open,
    };
    String clockOf(int minute) {
      final h = (minute ~/ 60) % 12;
      return '${h == 0 ? 12 : h}:${(minute % 60).toString().padLeft(2, '0')}';
    }

    String word(MomentState s) => switch (s) {
      MomentState.done => 'taken',
      MomentState.due => 'due now',
      MomentState.later => 'later',
      MomentState.missed => 'not marked',
      MomentState.upcoming => 'to come',
    };
    final minute = indiaTime(now).hour * 60 + indiaTime(now).minute;
    return PorcelainCard(
      child: Stacked([
        DayArc(
          moments: [for (final m in ms) ArcMoment(at(m.minute), clockOf(m.minute), bead(m.state))],
          now: at(minute),
          height: 120,
          wake: 'Wake ${MedCopy.time(day.wake)}',
          sleep: 'Sleep ${MedCopy.time(day.sleep)}',
        ),
        for (final m in ms)
          Txt.sub('${MedCopy.meal(m.slot)} · ${MedCopy.time(m.minute)} · ${word(m.state)}', muted: true),
      ], gap: 8),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ ADDFAM

/// ADDFAM: who's in your fam. 18 and over; they get a code you send yourself, say yes on their own phone and pick
/// what you see. Starts with someone you've booked for, when there is one.
class LiveAddFam extends StatefulWidget {
  const LiveAddFam({super.key});

  @override
  State<LiveAddFam> createState() => _LiveAddFamState();
}

class _LiveAddFamState extends State<LiveAddFam> {
  late final LiveFam _f = _famOf(context);
  final _name = TextEditingController();
  FamRelation? _rel;
  var _busy = false;
  String? _wrong;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _wrong = FamCopy.needName);
      return;
    }
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final r = await _f.service.invite(name, _rel ?? FamRelation.other);
    if (!mounted) return;
    final code = r.code;
    if (code == null) {
      setState(() {
        _busy = false;
        _wrong = famRefusal(r.word);
      });
      return;
    }
    // stays busy until the code's page is closed: a second tap never makes a second code
    HapticFeedback.lightImpact();
    _f.made = (name: name, code: code);
    await _open(context, 'ADDFAM-code');
    if (mounted) _done(context);
  }

  FamRelation _fromPerson(Person p) => switch (p.relation) {
    'mother' => FamRelation.mother,
    'father' => FamRelation.father,
    'grandmother' => FamRelation.grandmother,
    'grandfather' => FamRelation.grandfather,
    'spouse' || 'partner' => FamRelation.partner,
    'sibling' => FamRelation.sibling,
    'friend' => FamRelation.friend,
    _ => FamRelation.other,
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final v = _f.kept;
    final off = v == null || !v.on;
    final teen = v?.teen ?? false;
    final hint = off || teen ? null : famSuggestion(_f.people ?? const [], _f.visits ?? const [], v, clock.now());
    return FlowStepScaffold(
      question: 'Who’s in your fam?',
      line: 'They say yes on their own phone, and choose what you see.',
      onBack: () => back(context),
      body: off
          ? _soon
          : teen
          ? const SoonCard(title: 'Fam is for 18 and over', line: FamCopy.notForAge)
          : Stacked([
              if (hint case (final p, final n))
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() {
                    _name.text = p.name;
                    _rel = _fromPerson(p);
                    _wrong = null;
                  }),
                  child: Semantics(
                    button: true,
                    child: PorcelainCard(
                      color: c.blush,
                      child: Row(
                        children: [
                          Initial(p.name, size: 44),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Stacked([
                              Txt.row('Invite ${_first(p.name)}?', color: c.blushDeep),
                              Txt.label(
                                n == 1 ? 'You booked a visit for them.' : 'You booked $n visits for them.',
                                color: c.blushDeep,
                              ),
                            ], gap: 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Txt.label(FamCopy.nameField, muted: true),
              PzInput(
                hint: FamCopy.nameHint,
                controller: _name,
                onChanged: (_) {
                  if (_wrong != null) setState(() => _wrong = null);
                },
              ),
              const Txt.label('They are your', muted: true),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in FamRelation.values)
                    PzChip(
                      r.label,
                      key: ValueKey((r, _rel == r)),
                      on: _rel == r,
                      kind: PorcelainKind.fam,
                      onTap: () => setState(() => _rel = r),
                    ),
                ],
              ),
              const Txt.caption(
                '18 and over only. A child or a teen? Add them when you book: you look after it until they’re 18.',
              ),
              if (_wrong case final w?) _wrongLine(context, w),
            ], gap: 14),
      action: off || teen ? null : dock(FamCopy.makeCode, _busy ? null : _make, busy: _busy),
    );
  }
}

/// ADDFAM-code: the code, to send yourself on WhatsApp or as a text. It lasts 7 days; nothing is pre-ticked on their side.
class LiveAddFamCode extends StatelessWidget {
  const LiveAddFamCode({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final f = _famOf(context);
    final made = f.made;
    if (made == null) {
      return DetailScaffold(title: 'Your fam', onBack: () => back(context), sections: const [_soon]);
    }
    final first = _first(made.name);
    final code = made.code;
    // two rows of four, the way it's read out ("W X Y Z, 6 7 8 9"); each tile keeps its size, the letter fits inside
    Widget tile(String ch) => Container(
      width: 48,
      height: 60,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        border: Border.all(color: c.hairline),
      ),
      child: FittedBox(child: Txt.title(ch, tabular: true)),
    );
    Widget row(String part) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, ch) in part.split('').indexed) ...[if (i > 0) const SizedBox(width: 8), tile(ch)],
      ],
    );
    Future<void> send(Uri u) async {
      final wrong = await LiveWorld.read(context)?.save(OpenLink(u));
      if (wrong != null && context.mounted) {
        await showPorcelainSheet<void>(context, title: 'That didn’t open', builder: (context) => Txt.sub(wrong));
      }
    }

    return FullMoment(
      hero: Semantics(
        label: 'The code: ${code.split('').join(' ')}',
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [row(code.substring(0, 4)), const SizedBox(height: 10), row(code.substring(4))],
          ),
        ),
      ),
      title: '$first’s code',
      line: '${FamCopy.codeWhy(first)} Send it yourself. Nothing is pre-ticked on their side.',
      actions: [
        CapsuleButton(
          label: FamCopy.sendWhatsApp,
          onPressed: () => send(Uri.https('wa.me', '/', {'text': famInviteMessage(code)})),
          expand: true,
        ),
        CapsuleButton(
          label: FamCopy.sendText,
          tone: CapsuleTone.white,
          onPressed: () => send(Uri(scheme: 'sms', queryParameters: {'body': famInviteMessage(code)})),
          expand: true,
        ),
        TextLink(label: FamCopy.done, onPressed: () => _done(context)),
      ],
      onClose: () => _done(context),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ INVITE

/// INVITE: on your own phone. With a code: who asked, then only what you turn on (nothing pre-ticked), then you're in
/// their fam. For someone already looking out for you: what they see, changed or stopped at once.
class LiveInvite extends StatefulWidget {
  const LiveInvite({super.key});

  @override
  State<LiveInvite> createState() => _LiveInviteState();
}

class _LiveInviteState extends State<LiveInvite> {
  late final LiveFam _f = _famOf(context);
  late final FamWatcher? _watcher = _f.kept?.lookOutForMe.where((w) => w.id == _f.watcherId).firstOrNull;
  late Set<FamShare> _shares = {...?_watcher?.shares};
  final _code = TextEditingController();
  String? _from;
  String? _joined;
  var _busy = false;
  String? _wrong;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_busy) return;
    final code = famCode(_code.text);
    if (code.length != 8) {
      setState(() => _wrong = FamCopy.codeHint);
      return;
    }
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final r = await _f.service.preview(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.from case final from?) {
        _from = from;
        _shares = {};
      } else {
        _wrong = famRefusal(r.word, sentBy: r.sentBy);
      }
    });
  }

  Future<void> _join() async {
    final from = _from;
    if (_busy || from == null) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final word = await _f.service.join(famCode(_code.text), _shares);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word == null) {
        _joined = from;
      } else {
        _wrong = famRefusal(word);
      }
    });
    if (word == null) {
      HapticFeedback.lightImpact();
      _f.onChanged?.call();
    }
  }

  Future<void> _save() async {
    final w = _watcher;
    if (_busy || w == null) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final word = await _f.service.setShares(w.id, _shares);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word != null) _wrong = famRefusal(word);
    });
    if (word == null) {
      _f.onChanged?.call();
      _done(context);
    }
  }

  Future<void> _stop() async {
    final w = _watcher;
    if (_busy || w == null) return;
    final yes = await _sure(
      context,
      title: 'Stop sharing with ${_first(w.name)}?',
      line: FamCopy.stopWhy,
      yes: FamCopy.stopYes,
    );
    if (!yes || !mounted) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final word = await _f.service.leave(w.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word != null) _wrong = famRefusal(word);
    });
    if (word == null) {
      _f.onChanged?.call();
      _done(context);
    }
  }

  Widget _toggles() => PorcelainCard(
    child: Stacked([
      for (final s in FamShare.values)
        ToggleRow(
          s.label,
          subtitle: s.line,
          on: _shares.contains(s),
          onChanged: _busy
              ? null
              : (on) => setState(() {
                  _shares = on ? {..._shares, s} : ({..._shares}..remove(s));
                }),
        ),
    ], gap: 4),
  );

  @override
  Widget build(BuildContext context) {
    final v = _f.kept;
    if (v != null && !v.on) return PlainPage(children: const [_soon]);
    if (v != null && v.teen) {
      return PlainPage(
        children: const [SoonCard(title: 'Fam is for 18 and over', line: FamCopy.notForAge)],
      );
    }
    final w = _watcher;
    if (w != null) return _what(context, w);
    final joined = _joined;
    if (joined != null) {
      return PlainPage(
        action: dock('Back to your fam', () => _done(context)),
        children: [
          Center(child: Initial(joined, size: 88)),
          const SizedBox(height: 18),
          Txt.greeting(FamCopy.joined(_first(joined)), center: true),
          const SizedBox(height: 10),
          Txt(
            _shares.isEmpty
                ? '${_first(joined)} sees nothing of yours yet. Turn things on from your fam, any time.'
                : '${_first(joined)} ${FamCopy.sees(_shares).toLowerCase()} of yours. Change it or stop any time.',
            muted: true,
            center: true,
          ),
        ],
      );
    }
    final from = _from;
    if (from == null) {
      return FlowStepScaffold(
        question: 'Enter the code',
        line: 'The one someone sent you, to look out for you.',
        onBack: () => back(context),
        body: Stacked([
          const Txt.label(FamCopy.codeField, muted: true),
          PzInput(
            hint: 'ABCD-2345',
            controller: _code,
            autofocus: true,
            onChanged: (_) {
              if (_wrong != null) setState(() => _wrong = null);
            },
          ),
          const Txt.caption('8 letters and numbers. Never 0, O, 1 or I.'),
          if (_wrong case final wr?) _wrongLine(context, wr),
        ], gap: 12),
        action: dock(FamCopy.check, _busy ? null : _check, busy: _busy),
      );
    }
    final first = _first(from);
    return PlainPage(
      action: dock2(
        _busy ? 'Joining…' : FamCopy.join(first),
        _busy ? null : _join,
        FamCopy.notNow,
        () => back(context),
      ),
      children: [
        Center(child: Initial(from, size: 88)),
        const SizedBox(height: 18),
        Txt.greeting('$first wants to look out for you', center: true),
        const SizedBox(height: 10),
        const Txt(
          'Turn on only what they may see of you. Nothing is shared until you say yes, and you can change it or stop any time.',
          muted: true,
          center: true,
        ),
        const SizedBox(height: 18),
        _toggles(),
        const SizedBox(height: 12),
        const Txt.caption('Never shared: your private space, anything you ask anonymously.'),
        if (_wrong case final wr?) ...[const SizedBox(height: 12), _wrongLine(context, wr)],
      ],
    );
  }

  /// What someone already looking out for you sees: change it or stop, at once.
  Widget _what(BuildContext context, FamWatcher w) {
    final first = _first(w.name);
    return PlainPage(
      action: dock2(FamCopy.saveShares, _busy ? null : _save, FamCopy.stop(first), _busy ? null : _stop),
      children: [
        Center(child: Initial(w.name, size: 88)),
        const SizedBox(height: 18),
        Txt.greeting('What $first sees of you', center: true),
        const SizedBox(height: 10),
        const Txt(FamCopy.shareWhy, muted: true, center: true),
        const SizedBox(height: 18),
        _toggles(),
        const SizedBox(height: 12),
        const Txt.caption('Every time they open something, it’s in your Who looked.'),
        if (_wrong case final wr?) ...[const SizedBox(height: 12), _wrongLine(context, wr)],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------- FAMREC, FAMREP

/// FAMREC: their papers, newest first by month, read only, only what they share. From the page you just opened.
class LiveTheirRecords extends StatelessWidget {
  const LiveTheirRecords({super.key});

  @override
  Widget build(BuildContext context) {
    final f = _famOf(context);
    final m = f.members[f.linkId];
    if (m == null || !m.shares.contains(FamShare.records)) {
      return DetailScaffold(title: 'Their records', onBack: () => back(context), sections: const [_soon]);
    }
    final papers = [...?m.records]..sort((a, b) => b.on.compareTo(a.on));
    final byMonth = <String, List<PaperRecord>>{};
    for (final p in papers) {
      byMonth.putIfAbsent('${_months[p.on.month - 1]} ${p.on.year}', () => []).add(p);
    }
    return DetailScaffold(
      title: '${_first(m.name)}’s records',
      onBack: () => back(context),
      band: _SharedBy(m.name),
      hero: const Txt.sub('Only what they chose to share. Read only, as printed.', muted: true),
      sections: [
        if (papers.isEmpty) const PorcelainCard(child: Txt.sub(FamCopy.noPapers, muted: true)),
        for (final e in byMonth.entries)
          Section(
            e.key,
            child: ListCard(
              children: [
                for (final p in e.value)
                  kindRow(
                    p.title,
                    sub: [?p.place, if (p.doctor != null) 'Dr ${p.doctor}', _long(p.on)].join(' · '),
                    glyph: p.kind == RecordKind.prescription ? RisoGlyph.capsule : RisoGlyph.tube,
                    kind: p.kind == RecordKind.prescription ? PorcelainKind.now : PorcelainKind.report,
                    onTap: () {
                      f.paperId = p.id;
                      _open(context, 'FAMREP');
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// FAMREP: one of their papers, every value exactly as printed with the lab's own range and mark; no words of ours.
class LiveTheirPaper extends StatelessWidget {
  const LiveTheirPaper({super.key});

  @override
  Widget build(BuildContext context) {
    final f = _famOf(context);
    final m = f.members[f.linkId];
    final p = m?.records?.where((x) => x.id == f.paperId).firstOrNull;
    if (m == null || p == null) {
      return DetailScaffold(title: 'Their paper', onBack: () => back(context), sections: const [_soon]);
    }
    String? mark(String? flag) => switch (flag) {
      'low' => 'low',
      'high' => 'high',
      _ => null,
    };
    return DetailScaffold(
      title: '${_first(m.name)}’s paper',
      onBack: () => back(context),
      band: _SharedBy(m.name),
      hero: Stacked([
        Txt.title(p.title),
        Txt.sub([?p.place, if (p.doctor != null) 'Dr ${p.doctor}', _long(p.on)].join(' · '), muted: true),
        const Txt.caption('Kept by them, as printed'),
      ], gap: 6),
      sections: [
        if (p.values.isNotEmpty) ...[
          Section(
            'Every value, as printed',
            child: ValueCard([
              for (final x in p.values)
                LabValue(
                  x.name,
                  [x.value, x.unit].where((w) => w.isNotEmpty).join(' '),
                  range: x.range.isEmpty ? null : x.range,
                  mark: mark(x.flag),
                ),
            ]),
          ),
          const Txt.caption(RecordsCopy.flagsAreTheLabs),
          const SizedBox(height: 14),
        ] else
          const PorcelainCard(child: Txt.sub('No values typed from this paper.', muted: true)),
        if (p.files.isNotEmpty) const Txt.caption('Photos of the paper open only on their phone.'),
        const SizedBox(height: 14),
        const Txt.caption('What it means is for their doctor to say. A doctor can tell them; you can help them book.'),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ Y5c

/// Y5c: stop looking out for someone, in big type. It stops at once; they can invite you, or you them, again.
class LiveUntie extends StatefulWidget {
  const LiveUntie({super.key});

  @override
  State<LiveUntie> createState() => _LiveUntieState();
}

class _LiveUntieState extends State<LiveUntie> {
  late final LiveFam _f = _famOf(context);
  var _busy = false;
  String? _wrong;

  Future<void> _stop(String id) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final word = await _f.service.leave(id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word != null) _wrong = famRefusal(word);
    });
    if (word == null) {
      _f.members.remove(id);
      _f.onChanged?.call();
      _done(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = _f.linkId;
    final name =
        (id == null ? null : _f.members[id]?.name) ?? _f.kept?.lookOutFor.where((l) => l.id == id).firstOrNull?.name;
    if (id == null || name == null) {
      return DetailScaffold(title: 'Your fam', onBack: () => back(context), sections: const [_soon]);
    }
    final first = _first(name);
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1.3,
      child: FullMoment(
        hero: Initial(name, size: 110),
        title: 'Stop looking out for $first?',
        line: '${FamCopy.stopLookingWhy}${_wrong == null ? '' : '\n\n$_wrong'}',
        actions: [
          CapsuleButton(
            label: 'Yes, stop',
            large: true,
            busy: _busy,
            onPressed: _busy ? null : () => _stop(id),
            expand: true,
          ),
          TextLink(label: 'Keep it', onPressed: () => back(context)),
        ],
        onClose: () => back(context),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- WEEKLY

/// Words for WEEKLY: counts only, as they were, never a judging word.
abstract final class WeeklyCopy {
  static const title = 'Your fam’s week';
  static String range(DateTime from, DateTime to) =>
      '${_days[from.weekday - 1].substring(0, 3)} ${from.day} ${_months[from.month - 1].substring(0, 3)} to '
      '${_days[to.weekday - 1].substring(0, 3)} ${to.day} ${_months[to.month - 1].substring(0, 3)}. '
      'Only what each person shares with you; each look is in their Who looked.';
  static const reading = 'Reading the week';
  static const through = 'Through you';
  static String okay(int n) => 'Said I’m okay on $n of 7 days';
  static const noMeds = 'No medicines this week';
  static String doses(({int taken, int late, int skipped, int open}) w) => [
    '${w.taken} taken',
    if (w.late > 0) '${w.late} taken late',
    if (w.skipped > 0) '${w.skipped} skipped',
    if (w.open > 0) '${w.open} not marked',
  ].join(' · ');
  static String seen(int n) => n == 0 ? 'No visits seen this week' : (n == 1 ? '1 visit seen' : '$n visits seen');
  static String next(String doctor, String when) => 'Next: $doctor, $when';
  static String papers(int n) => n == 0 ? 'No papers added' : (n == 1 ? '1 paper added' : '$n papers added');
  static String open(String first) => 'Open $first’s page';
  static const nobody = 'Nobody in your fam yet';
  static const nobodyLine = 'When someone shares with you, or you manage someone, their week shows here.';
  static const asWas = 'Counts only, as they were. Nothing here is judged.';
}

/// WEEKLY: each person's last seven days in one place, from what they share (each look written in their Who looked)
/// or, for someone you manage, from your own account.
class LiveFamWeekly extends StatefulWidget {
  const LiveFamWeekly({super.key});

  @override
  State<LiveFamWeekly> createState() => _LiveFamWeeklyState();
}

class _LiveFamWeeklyState extends State<LiveFamWeekly> {
  late final LiveFam _f = _famOf(context);
  var _failed = false;
  var _stale = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final w = await _soft(_f.service.weekly());
    if (!mounted) return;
    if (w != null) _f.week = w;
    setState(() {
      _failed = _f.week == null;
      _stale = w == null && _f.week != null;
    });
  }

  void _openPage(FamWeekPerson x) {
    _f
      ..linkId = x.managed ? null : x.id
      ..personId = x.managed ? x.id : null;
    to(context, 'MEMBER');
  }

  @override
  Widget build(BuildContext context) {
    final w = _f.week;
    final now = clock.now();
    return DetailScaffold(
      title: WeeklyCopy.title,
      onBack: () => back(context),
      hero: w == null ? null : Txt.sub(WeeklyCopy.range(w.from, w.today), muted: true),
      sections: [
        if (_stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
        if (w == null && _failed)
          _CantReach(
            onRetry: () {
              setState(() => _failed = false);
              _load();
            },
          )
        else if (w == null) ...[
          const _CardSkeleton(label: WeeklyCopy.reading),
          const SizedBox(height: 14),
          const _CardSkeleton(seed: 3),
        ] else if (w.people.isEmpty)
          PorcelainCard(
            child: Stacked([
              const Txt.title(WeeklyCopy.nobody),
              const Txt.sub(WeeklyCopy.nobodyLine, muted: true),
              CapsuleButton(
                label: FamCopy.add,
                icon: RisoGlyph.plus,
                tone: CapsuleTone.white,
                onPressed: () => to(context, 'ADDFAM'),
              ),
            ], gap: 10),
          )
        else ...[
          for (final x in w.people) _person(context, x, now),
          const Txt.caption(WeeklyCopy.asWas),
        ],
      ],
    );
  }

  Widget _person(BuildContext context, FamWeekPerson x, DateTime now) {
    final c = Porcelain.of(context).colors;
    final m = x.meds;
    final grid = m == null ? null : twoWeeks(m, now, days: 7);
    int code(GridCell g) => switch (g) {
      GridCell.taken => 1,
      GridCell.late => 2,
      GridCell.skipped => 3,
      GridCell.open => 0,
      GridCell.none => -1,
    };
    final rows = grid == null
        ? const <(String, List<int>)>[]
        : [
            for (final s in Slot.fixed)
              if (grid.any((d) => d.$2[s] != GridCell.none)) (MedCopy.meal(s), [for (final d in grid) code(d.$2[s]!)]),
          ];
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            Initial(x.name, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Stacked([
                Txt.title(x.name),
                Txt.sub(x.managed ? WeeklyCopy.through : x.relation.label, color: c.muted),
              ], gap: 2),
            ),
          ],
        ),
        if (x.empty) const Txt.sub(FamCopy.sharesNothing, muted: true),
        if (x.okayDays case final n?) Txt.sub(WeeklyCopy.okay(n)),
        if (m != null) ...[
          if (m.medicines.isEmpty)
            const Txt.sub(WeeklyCopy.noMeds, muted: true)
          else ...[
            if (rows.isNotEmpty) DoseGrid(rows),
            Txt.sub(WeeklyCopy.doses(weekCount(m, now))),
          ],
        ],
        if (x.visitsSeen case final n?) Txt.sub(WeeklyCopy.seen(n)),
        if (x.next case final nx?) Txt.sub(WeeklyCopy.next(nx.doctor, _when(nx.at, now)), muted: true),
        if (x.papersAdded case final n?) Txt.sub(WeeklyCopy.papers(n)),
        CapsuleButton(
          label: WeeklyCopy.open(_first(x.name)),
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => _openPage(x),
        ),
      ], gap: 10),
    );
  }
}
