// Patient app, part 1: home and Ask (plan/deep/02-home-and-ask.md; how each looks: porcelain/system/6a). Today is the
// daily brief: ranked cards in the floating stack, each with why it's there; Ask is the white orb that plans, asks for a
// yes, and does. Sample people until the engine is wired.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../agent/agent.dart';
import '../../features/her/her.dart' show HerRhythm;
import '../atlas.dart';
import 'p1_home_live.dart' show t3, t4, w6;
import '../kit.dart';
import '../sample.dart';
import '../sample_agent.dart';
import 'p1_entering.dart' show EnSetup, enBrief, liveEnSetup;
import 'p1_first_today.dart';

const _part = 'Home and Ask';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> homeAskScreens = [
  _e('TODAY', 'Today: your daily brief', (c) => const TodayHome()),
  _e('TODAY-arriving', 'Today: something new arriving', (c) => const TodayHome(arriving: true)),
  _e('TODAY-back', 'Today after Welcome back: new while you were away', (c) => const TodayHome(back: true)),
  _e('BAR', 'The bar, something waiting', (c) => const TodayHome(waiting: 2)),
  _e(
    'NIGHT',
    'Today at night',
    (c) => const PorcelainScope(
      mode: PorcelainMode.night,
      child: TodayHome(mode: TodayMode.night),
    ),
  ),
  _e('W6', 'Simple home', w6),
  _e('DID', 'What I did for you', (c) => const _DidForYou()),
  _e('APPROVE', 'Approve', (c) => const _Approve()),
  _e('T3', 'Updates', t3),
  _e('T4', 'Search', t4),
  _e('T14', 'Snap', (c) => const _Snap()),
  _e('T15', 'Read back', (c) => const _ReadBack()),
  _e('T16', 'Speak instead', (c) => const _Speak()),
  _e('W4', 'Widgets', (c) => const _Widgets()),
  _e('AI2', 'The Ask sheet', (c) => const _AskSheet()),
  _e('AI3', 'Ask', (c) => const _Ask()),
  _e('AI4', 'Do it for me', (c) => const _DoIt()),
  _e('VOICE', 'Voice mode', (c) => const _Voice()),
  _e('CAMERA', 'Camera mode', (c) => const _CameraAsk()),
  _e('TASK', 'Task in progress', (c) => const _Task()),
  _e('CALL', 'Calling the clinic for you', (c) => const _Call()),
  _e('CALL-live', 'The call, live', (c) => const _CallLive()),
  _e('AI5', 'Your automations', (c) => const _Automations()),
  _e('AI6', 'Make an automation', (c) => const _MakeAutomation()),
];

// ------------------------------------------------------------------------------------------------------------- today

enum TodayMode { brief, firstTime, night }

/// Today: the top pills, the date, the greeting, the rolling line, the ranked stack, later today, the tiles, the bar.
class TodayHome extends StatefulWidget {
  const TodayHome({
    super.key,
    this.mode = TodayMode.brief,
    this.waiting = 1,
    this.stackKey,
    this.barDelay,
    this.arriving = false,
    this.setup = EnSetup.priya,
    this.back = false,
  });

  final TodayMode mode;

  /// Opened by Welcome back (G5): what changed while you were away, as a count only, fades in under the greeting.
  final bool back;

  /// The first time (G17): what setup left on the phone, so the stack holds exactly the brief EN wrote.
  final EnSetup setup;

  /// Opened from the phone at once, with the lab's new report still on its way: its row waits as a skeleton and lands
  /// with the new dot (the only waiting after EN).
  final bool arriving;

  /// On the float stack, so the way in (EN) can fly the brief onto it.
  final Key? stackKey;

  /// The way in holds the bar back until the a has landed on its orb (EN).
  final Duration? barDelay;

  /// Things waiting for a yes: the orb pulses only above zero.
  final int waiting;

  @override
  State<TodayHome> createState() => _TodayHomeState();
}

class _TodayHomeState extends State<TodayHome> {
  /// The real app around Today ([LiveWorld]): the person, their world, now. Read fresh each time: the world arrives after
  /// Today opens (the first read from the account).
  LiveWorld? get _live => LiveWorld.read(context);

  /// Now, as Today reads it. In the real app it is India's wall clock, as the agent reads the person's day.
  late DateTime _now = _live != null ? indiaTime(clock.now()) : clock.now();

  /// G17's setup: what this person really gave (the real app), else the sample's.
  late final EnSetup _setup = _live != null && identical(widget.setup, EnSetup.priya)
      ? liveEnSetup(_live!)
      : widget.setup;

  // The brief, decided by the agent's core from the world's signals (deep 19 §8): in the real app, this person's own;
  // in the atlas, the sample world's. Worked out once when Today opens (in the real app, once the account's read has
  // come back): what lands while it's open lands where it is, and Today re-ranks the next time it opens (AG-21).
  Brief? _decided;

  Brief get _brief => _decided ?? _decide() ?? _nothingYet;

  late final Brief _nothingYet = Brief.day(AgentWorld(const []), _now, adult: true);

  Brief? _decide() {
    final live = _live;
    if (live != null && live.agent == null) return null;
    if (live != null) _now = indiaTime(clock.now());
    _decidedFrom = live?.agent;
    return _decided = switch (live) {
      final live? when _night => Brief.night(live.world, _now),
      final live? => Brief.day(live.world, _now, adult: !live.me.teen),
      _ when widget.mode == TodayMode.night => Brief.night(SampleAgent.evening, SampleAgent.night),
      _ => Brief.day(widget.arriving ? SampleAgent.checking : SampleAgent.day, SampleAgent.morning),
    };
  }

  /// Night: the atlas's night, or in the real app your own night by your day's sleep and wake (NIGHT-01).
  bool get _night =>
      widget.mode == TodayMode.night ||
      (widget.mode == TodayMode.brief && (_live?.nightAt(indiaTime(clock.now())) ?? false));

  /// The real app's first read hasn't come back: Today's cards wait as skeletons (the only waiting after EN).
  bool get _waiting => _decided == null && (_live?.agent == null && _live != null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The account was read again. While Today is on screen what's there stays where it is (AG-21); a world that
    // changed while Today was covered (a token just taken, a dose marked in medicines) is ranked again as it comes
    // back, and while a token's read is on its way Today waits for it.
    final live = LiveWorld.maybeOf(context);
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    final changed = live != null && _decided != null && !identical(live.agent, _decidedFrom);
    if (changed && (live.agent == null || !onTop || !_onTop)) {
      _decided = null;
      _taken.clear();
      _later.clear();
      _said = _saidOn = null;
    }
    _onTop = onTop;
  }

  /// The world Today's brief was ranked from, and whether Today was on screen when it last looked.
  AgentWorld? _decidedFrom;
  var _onTop = true;

  /// The same loops once the agent's check has come back (TODAY-arriving).
  late final Map<String, Loop> _landed = {
    for (final l in (_live?.world ?? SampleAgent.day).liveAt(_live == null ? SampleAgent.morning : _now)) l.id: l,
  };

  /// G5: how many things are new since they last looked, counted by the agent's core. A count, never what.
  late final int _away = widget.back && _live == null
      ? Brief.away(SampleAgent.day, since: SampleAgent.lastSeen, at: SampleAgent.morning)
      : 0;

  /// Doses marked here, each with its Undo; and moments put off till later (real app).
  final _taken = <String>{};
  final _later = <String, DateTime>{};

  /// What a save said when it couldn't keep a mark, shown on that loop's own card, right where it was tapped.
  String? _said;
  String? _saidOn;

  // G17: the first things, and where each stands (null open, true done, false put away).
  late final List<FirstThing> _things = [for (final l in enBrief(_setup)) FirstThing.of(l, _setup)];
  late final List<bool?> _marks = List.filled(_things.length, null);
  var _page = 0;
  var _allSet = false;
  Timer? _beat;

  /// GI-33: said once as Today opens, then gone after a few seconds; never said again.
  late String? _hello = _live?.hello;
  Timer? _helloGone;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hello == null) return;
      _live?.helloSeen?.call();
      _helloGone = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _hello = null);
      });
    });
  }

  @override
  void dispose() {
    _beat?.cancel();
    _helloGone?.cancel();
    super.dispose();
  }

  /// Done or put away: a beat to see it land, then on to the next open card; none left, the stack folds away.
  void _mark(int i, bool? m) {
    _beat?.cancel();
    setState(() {
      _marks[i] = m;
      // Undone or brought back, from the card or from Done today: its card comes back to the front.
      if (m == null) {
        _allSet = false;
        _page = i;
      }
    });
    if (m == null) return;
    _beat = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      final n = _things.length;
      final next = [for (var k = 1; k <= n; k++) (i + k) % n].where((k) => _marks[k] == null).firstOrNull;
      setState(() => next == null ? _allSet = true : _page = next);
    });
  }

  void _do(int i) {
    final t = _things[i];
    if (t.goes case final id?) return to(context, id);
    _mark(i, true);
  }

  Widget? _firstStack() {
    if (_things.isEmpty) return null;
    final motion = porcelainMotion(context);
    final stack = FloatStack(
      key: widget.stackKey,
      page: _page,
      marks: _marks,
      onPage: (i) => setState(() => _page = i),
      cards: [
        for (var i = 0; i < _things.length; i++)
          FirstCard(
            thing: _things[i],
            setup: _setup,
            index: i,
            total: _things.length,
            mark: _marks[i],
            onDo: () => _do(i),
            onMark: (m) => _mark(i, m),
          ),
      ],
    );
    final folded = const SizedBox(width: double.infinity);
    if (!motion) return _allSet ? folded : stack;
    return AnimatedSize(
      duration: PorcelainTimes.enter,
      curve: PorcelainCurves.easeOutSoft,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: AnimatedSwitcher(
        duration: PorcelainTimes.glide,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(scale: Tween(begin: .96, end: 1.0).animate(a), child: child),
        ),
        child: _allSet ? KeyedSubtree(key: const ValueKey('set'), child: folded) : stack,
      ),
    );
  }

  /// G17's "Done today": what was done in place, each with its Undo, once the stack has folded away.
  Widget? _doneToday() {
    final done = [
      for (var i = 0; i < _things.length; i++)
        if (_marks[i] == true && _things[i].doneRow != null) i,
    ];
    if (!_allSet || done.isEmpty) return null;
    return Section(
      FirstWords.doneToday,
      child: ListCard(
        children: [
          for (final i in done)
            kindRow(
              _things[i].doneRow!.$1,
              sub: _things[i].doneRow!.$2,
              glyph: RisoGlyph.bell,
              kind: PorcelainKind.report,
              trailing: TextLink(label: FirstWords.undo, onPressed: () => _mark(i, null)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    // as the brief was decided: a night that starts while Today is open waits for the next opening (AG-21)
    final night = widget.mode == TodayMode.night || _brief.night;
    final first = widget.mode == TodayMode.firstTime;
    final live = LiveWorld.maybeOf(context);
    final name = first ? _setup.name : (live?.me.first ?? Sample.me);
    final settled = first && (_things.isEmpty || _allSet);
    final his = first ? _setup.gender == 'man' : (live?.me.man ?? false);
    // Transgender or "I'd rather not say": their own space (topics they pick), never a door that says "for women".
    final gender = first ? _setup.gender : (live?.me.gender ?? '');
    final yours = gender == 'another' || gender == 'undisclosed';
    return PorcelainHomeScaffold(
      topLeft: RotatingPill(
        onTap: (i) => to(context, live != null || i == 1 ? 'T4' : 'T3'),
        faces: [
          // weather and air come with a weather service; the real app never shows a made-up number
          if (live == null)
            (
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RisoIcon(night ? RisoGlyph.moon : RisoGlyph.sun, size: 20, alive: true),
                    const SizedBox(width: 10),
                    Txt.sub(night ? '19°' : '24°', bold: true),
                    const SizedBox(width: 10),
                    Container(width: 1, height: 18, color: c.hairline),
                    const SizedBox(width: 10),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: c.airModerate, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    const Txt.label('AQI 152'),
                  ],
                ),
              ),
              'Weather and air quality',
            ),
          (
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RisoIcon(RisoGlyph.search, size: 20, color: c.muted),
                  const SizedBox(width: 10),
                  // in its pill on one line; at a large text size it fades at the pill's edge, never past it
                  Flexible(
                    child: Text(
                      'Search everything',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: PorcelainText.sub.copyWith(color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
            'Search everything',
          ),
        ],
      ),
      topRight: Container(
        height: 52,
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Pressable(
              onTap: () => to(context, 'T3'),
              semanticLabel: 'Updates',
              child: const SizedBox(width: 44, height: 44, child: Center(child: RisoIcon(RisoGlyph.bell, size: 24))),
            ),
            const SizedBox(width: 2),
            Pressable(onTap: () => to(context, 'YOU'), semanticLabel: 'You', child: Initial(name, size: 44)),
          ],
        ),
      ),
      dateLine: Row(
        children: [
          RisoIcon(night ? RisoGlyph.moon : RisoGlyph.today, size: 18),
          const SizedBox(width: 7),
          // a long real date (Wednesday, 16 September) wraps in its space, never past the edge
          Flexible(child: Txt.label(live == null ? Sample.today : dayLine(_now), muted: true)),
        ],
      ),
      greeting: night
          ? 'Still up, $name?'
          : (first
                ? (settled ? FirstWords.allSet(name) : FirstWords.welcome(name))
                : '${live == null ? 'Good morning' : _partOfDay(_now)}, $name'),
      rolling: _withAway(
        context,
        RollingText(
          key: ValueKey(settled),
          style: PorcelainText.body.copyWith(color: c.muted, height: 22 / 16),
          lines: night
              ? [(BriefWords.count(_brief), c.lilacPrint)]
              : settled
              ? [(FirstWords.nothing, c.mintPrint)]
              : first
              ? [(FirstWords.start(_things.length), c.peachPrint), (FirstWords.fromYou, c.skyPrint)]
              : _waiting
              ? [(TodayLiveWords.reading, c.skyPrint)]
              : [
                  (BriefWords.count(_brief), c.peachPrint),
                  if (_brief.news.firstOrNull case final n?) (n.words, c.blushPrint),
                ],
        ),
      ),
      stack: first
          ? _firstStack()
          : _waiting
          ? const _BriefSkeleton()
          : (_brief.now.isEmpty ? null : FloatStack(key: widget.stackKey, cards: _cards(context))),
      sections: [
        if (first) ?_doneToday(),
        if (first)
          Section(
            FirstWords.proveWhen,
            child: ListCard(
              children: [
                kindRow(
                  FirstWords.proveTitle,
                  sub: FirstWords.proveLine,
                  glyph: RisoGlyph.lock,
                  kind: PorcelainKind.later,
                  onTap: () => to(context, 'ID'),
                ),
              ],
            ),
          ),
        if (!night && !first && _brief.today.isNotEmpty)
          Section(BriefWords.laterToday, child: ListCard(children: [for (final it in _brief.today) _row(context, it)])),
        if (!night && !first && _brief.soon.isNotEmpty)
          Section(
            BriefWords.thisWeek,
            child: ListCard(
              children: [
                for (final it in _brief.soon) _row(context, it),
                if (_brief.more > 0)
                  kindRow(
                    BriefWords.more(_brief.more),
                    glyph: RisoGlyph.bell,
                    kind: PorcelainKind.later,
                    onTap: () => to(context, 'T3'),
                  ),
              ],
            ),
          ),
        // the real app: a doctor is one tap away from Today (F3 → F8 on the live booking service)
        if (!night && !first && live != null)
          Section(
            TodayLiveWords.care,
            child: ListCard(
              children: [
                kindRow(
                  TodayLiveWords.findDoctor,
                  sub: TodayLiveWords.findDoctorLine,
                  glyph: RisoGlyph.care,
                  kind: PorcelainKind.visit,
                  onTap: () => to(context, 'F3'),
                ),
              ],
            ),
          ),
        if (!night && !first && (live == null || _brief.news.isNotEmpty))
          Section(
            BriefWords.doneToday,
            child: ListCard(
              children: [
                for (final n in _brief.news.take(3))
                  kindRow(
                    BriefWords.newsTitle(n),
                    sub: BriefWords.ago(n, _brief.at),
                    glyph: RisoGlyph.fam,
                    kind: PorcelainKind.fam,
                    onTap: () => to(context, 'FAMHOME'),
                  ),
                if (live == null)
                  kindRow(
                    '2 things, done quietly',
                    sub: '1 waiting for your yes',
                    glyph: RisoGlyph.check,
                    kind: PorcelainKind.later,
                    onTap: () => to(context, 'DID'),
                  ),
              ],
            ),
          ),
        // her space for women, your space for Something else and I'd rather not say; a man has no space tile (founder,
        // 2026-12-27: his space is gone; the ordinary app is his)
        if (!night && !his)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Drift(
                  phase: .3,
                  child: yours
                      ? PastelTile(
                          label: 'Your space',
                          body: 'The topics you pick. Yours only.',
                          palette: PorcelainKind.now.palette(c),
                          onTap: () => to(context, 'HIS'),
                        )
                      : PastelTile(
                          label: 'Her space',
                          // Her day only from her own logs, as last read (never a number she didn't give); the first day
                          // knows nothing of her cycle yet.
                          body: _herLine(live, first: first),
                          palette: PorcelainRole.her.palette(c),
                          onTap: () => to(context, _herOn(live, first: first) ? 'H1' : 'H2'),
                        ),
                ),
              ),
            ],
          ),
        SosStrip(onTap: () => to(context, 'SOS')),
      ],
      caughtUp: night ? 'That’s all for tonight.' : "That's everything for today.",
      bar: PorcelainBar(
        current: 0,
        waiting: live == null ? widget.waiting : 0,
        enterDelay: widget.barDelay ?? const Duration(milliseconds: 500),
        onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }

  /// The rolling line, and under it after Welcome back the count of what changed while you were away (G5); in the real
  /// app, the account's own notes: signed in to the account already on this number (GI-33), and, when the account
  /// can't be reached, that Today shows what's on this phone (GI-11).
  Widget _withAway(BuildContext context, Widget rolling) {
    final offline = LiveWorld.maybeOf(context)?.offline;
    final hello = _hello;
    if (_away == 0 && offline == null && hello == null) return rolling;
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        rolling,
        if (_away > 0) ...[const SizedBox(height: 12), AwayPill(count: _away, onTap: () => to(context, 'T3'))],
        AnimatedSize(
          duration: PorcelainTimes.glide,
          curve: const Cubic(.2, 1, .3, 1),
          alignment: Alignment.topLeft,
          child: hello == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      hello,
                      style: PorcelainText.body.copyWith(color: c.ink, height: 22 / 16),
                    ),
                  ),
                ),
        ),
        if (offline != null) ...[
          const SizedBox(height: 12),
          // The capsule itself opens OFF (what works on this phone without the internet); Today looks as it did.
          Pressable(
            onTap: () => to(context, 'OFF'),
            semanticLabel: 'What works offline',
            child: OfflinePill(label: offline),
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------------------------------------- the brief, drawn

  static PorcelainKind _kind(Loop l) => !l.whose.me
      ? PorcelainKind.fam
      : switch (l.kind) {
          LoopKind.dose || LoopKind.refill || LoopKind.checkIn => PorcelainKind.now,
          LoopKind.visit || LoopKind.followUp => PorcelainKind.visit,
          LoopKind.report || LoopKind.test => PorcelainKind.report,
          _ => PorcelainKind.later,
        };

  static RisoGlyph _glyph(Loop l) => switch (l.kind) {
    LoopKind.dose || LoopKind.refill => RisoGlyph.capsule,
    LoopKind.visit => RisoGlyph.ticket,
    LoopKind.followUp => RisoGlyph.calendar,
    LoopKind.report || LoopKind.test => RisoGlyph.tube,
    LoopKind.checkIn => RisoGlyph.chat,
    LoopKind.promise => RisoGlyph.clock,
    _ => RisoGlyph.bell,
  };

  /// Where a row opens: its next step's screen, or for a dose done in place, your medicines' day.
  static String _opens(Loop l) => l.goes ?? (l.kind == LoopKind.dose ? 'MD1' : 'T3');

  List<Widget> _cards(BuildContext context) => [
    for (final (i, it) in _brief.now.indexed)
      _BriefCard(
        kind: _kind(it.loop),
        pill: it.pill,
        when: it.loop.when,
        title: it.loop.title,
        line: it.loop.line,
        index: i,
        total: _brief.now.length,
        why: it.why,
        now: it.pill == 'Now',
        actions: _actions(context, it.loop),
        // a dose card's own buttons mark it; its title opens the whole day (MD1)
        onOpen: it.loop.kind == LoopKind.dose ? () => _open(context, it.loop) : null,
      ),
  ];

  Widget _actions(BuildContext context, Loop l) {
    // Your own dose is marked in place, at once, with Undo (tier 1). In the real app each tap is kept on the account.
    if (l.kind == LoopKind.dose && l.whose.me && l.goes == null) {
      if (_taken.contains(l.id)) {
        return _withSaid(l, TakenPill(label: 'Taken at ${AgentWords.hm(_brief.at)}', onUndo: () => _undoDose(l)));
      }
      if (_later[l.id] case final until?) {
        return _withSaid(l, TakenPill(label: TodayLiveWords.later(until), onUndo: () => _undoDose(l)));
      }
      final mark = CapsuleButton(
        label: l.next,
        icon: RisoGlyph.check,
        expand: !_brief.night,
        onPressed: () => _markDose(l, taken: true),
      );
      CapsuleButton later({bool expand = false}) => CapsuleButton(
        label: 'Later',
        icon: RisoGlyph.clock,
        tone: CapsuleTone.white,
        expand: expand,
        onPressed: () => _markDose(l, taken: false),
      );
      // side by side; at large text one above the other, so neither is squeezed to a sliver
      final buttons = _brief.night
          ? mark
          : MediaQuery.textScalerOf(context).scale(16) > 22
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [mark, const SizedBox(height: 10), later(expand: true)],
            )
          : Row(
              children: [
                Expanded(child: mark),
                const SizedBox(width: 10),
                later(),
              ],
            );
      return _withSaid(l, buttons);
    }
    return CapsuleButton(
      label: l.next,
      tone: l.next == 'See it' ? CapsuleTone.white : CapsuleTone.ink,
      onPressed: () => _open(context, l),
    );
  }

  /// A mark that couldn't be kept says why on its own card, above what's there to tap again.
  Widget _withSaid(Loop l, Widget child) {
    final said = _saidOn == l.id ? _said : null;
    if (said == null) return child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            said,
            style: PorcelainText.body.copyWith(color: Porcelain.of(context).colors.ink, height: 22 / 16),
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }

  /// A loop's next step: where the real app keeps it (a visit's live place, the doctor to book again), else its screen.
  void _open(BuildContext context, Loop l) {
    if (_live?.openLoop?.call(context, l) ?? false) return;
    to(context, _opens(l));
  }

  /// Taken or Later on a dose card: shown at once, kept on the account in the real app; if it can't be kept, it goes
  /// back and says why (never a mark that isn't saved).
  Future<void> _markDose(Loop l, {required bool taken}) async {
    final live = _live;
    if (_taken.contains(l.id) || _later.containsKey(l.id)) return;
    final until = _now.add(const Duration(minutes: 30));
    setState(() {
      _said = _saidOn = null;
      taken ? _taken.add(l.id) : _later[l.id] = until;
    });
    if (live == null) return;
    final wrong = await live.save(taken ? DoseTaken(l.id) : DoseLater(l.id));
    if (!mounted || wrong == null) return;
    setState(() {
      _taken.remove(l.id);
      _later.remove(l.id);
      _said = wrong;
      _saidOn = l.id;
    });
  }

  Future<void> _undoDose(Loop l) async {
    final live = _live;
    final was = _taken.contains(l.id) ? null : _later[l.id];
    setState(() {
      _said = _saidOn = null;
      _taken.remove(l.id);
      _later.remove(l.id);
    });
    if (live == null) return;
    final wrong = await live.save(DoseUndo(l.id));
    if (!mounted || wrong == null) return;
    setState(() {
      was == null ? _taken.add(l.id) : _later[l.id] = was;
      _said = wrong;
      _saidOn = l.id;
    });
  }

  /// A loop below the stack. What's moving (the agent checking, a lab working) wears the live dot; on TODAY-arriving,
  /// the agent's answer lands in its place with the new dot, and the row never jumps to the stack while you look.
  Widget _row(BuildContext context, BriefItem it) {
    final l = it.loop;
    ListRow row(Loop l, {bool fresh = false, Widget? below}) => kindRow(
      l.title,
      sub: l.kind == LoopKind.dose ? l.when : l.line,
      glyph: _glyph(l),
      kind: _kind(l),
      live: l.owner != Owner.you,
      trailing: fresh ? const NewDot() : null,
      below: below,
      onTap: () => _open(context, l),
    );
    final landed = _landed[l.id];
    if (!widget.arriving || landed == null || landed.line == l.line) return row(l);
    return SampleArrival(
      at: const [Duration(milliseconds: 2400)],
      builder: (context, n) => Arriving(
        ready: n > 0,
        skeleton: row(
          l,
          below: Skeleton(label: null, child: SkeletonLine(style: PorcelainText.label, widthFactor: .7)),
        ),
        child: row(landed, fresh: true),
      ),
    );
  }
}

class _BriefCard extends StatelessWidget {
  const _BriefCard({
    required this.kind,
    required this.pill,
    required this.when,
    required this.title,
    required this.line,
    required this.index,
    required this.total,
    required this.why,
    required this.actions,
    this.now = false,
    this.onOpen,
  });

  final PorcelainKind kind;

  /// Opens the thing the card is about (a dose card: your day), from its title.
  final VoidCallback? onOpen;

  /// The vermilion Now dot: only on what is due now (Porcelain: vermilion for the a, the Now dot and the new dot).
  final bool now;
  final String pill;
  final String when;
  final String title;
  final String line;
  final int index;
  final int total;
  final String why;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  KindPill(label: pill, palette: kind.palette(c), now: now),
                  Txt.label(when, muted: true),
                ],
              ),
            ),
            StackCount(index: index, total: total),
          ],
        ),
        const SizedBox(height: 6),
        if (onOpen case final open?) Pressable(onTap: open, child: Txt.title(title)) else Txt.title(title),
        Txt.sub(line, muted: true),
        const SizedBox(height: 16),
        actions,
        WhyLink(why),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------- simple home

class SimpleHomeSample extends StatelessWidget {
  const SimpleHomeSample({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget big(String label, String title, String line, PorcelainKind kind, String action, VoidCallback onTap) =>
        PorcelainCard(
          hero: true,
          child: Stacked([
            KindPill(label: label, palette: kind.palette(c)),
            Txt.display(title),
            Txt.title(line, muted: true),
            CapsuleButton(label: action, large: true, expand: true, onPressed: onTap),
          ], gap: 10),
        );
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1.5)),
      child: PlainPage(
        back: false,
        children: [
          CapsuleButton(
            label: 'Read it to me',
            icon: RisoGlyph.mic,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () {},
          ),
          const SizedBox(height: 16),
          big('Next medicine', '9:00', 'Morning tablets, after breakfast', PorcelainKind.now, 'I took them', () {}),
          const SizedBox(height: 16),
          big('Next visit', 'Thursday', 'Dr Mehta, 10:45', PorcelainKind.visit, 'See it', () => to(context, 'V6')),
          const SizedBox(height: 16),
          big('Family', 'Priya', 'Your granddaughter', PorcelainKind.fam, 'Call Priya', () {}),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------- what I did

class _DidForYou extends StatelessWidget {
  const _DidForYou();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'What I did for you',
    children: [
      const Txt.sub('Everything the assistant and your automations did, kept as it happened.', muted: true),
      Section(
        'Waiting for your yes',
        child: PorcelainCard(
          child: Stacked([
            const Txt.row('Book token 9 with Dr Desai, Saturday 11:40'),
            const Txt.sub('For you · because you asked “a skin doctor this weekend”', muted: true),
            Wrapped([
              CapsuleButton(label: 'Yes', onPressed: () => to(context, 'APPROVE')),
              CapsuleButton(label: 'Not now', tone: CapsuleTone.white, onPressed: () {}),
            ]),
          ], gap: 8),
        ),
      ),
      Section(
        'Done',
        child: ListCard(
          children: [
            kindRow(
              'Reminded Ba about her 9:00 tablets',
              sub: 'For Ba · her dose wasn’t marked by 10:00',
              glyph: RisoGlyph.bell,
              kind: PorcelainKind.fam,
            ),
            kindRow(
              'Moved your token to 10:45',
              sub: 'For you · you said “after 10” · Undo until 10:30',
              glyph: RisoGlyph.ticket,
              kind: PorcelainKind.visit,
              trailing: TextLink(label: 'Undo', onPressed: () {}),
            ),
          ],
        ),
      ),
      Section(
        'Undone or failed',
        child: ListCard(
          children: [
            kindRow(
              'Couldn’t book Dr Khan, Friday',
              sub: 'The token went before your yes',
              glyph: RisoGlyph.close,
              kind: PorcelainKind.later,
            ),
          ],
        ),
      ),
    ],
  );
}

class _Approve extends StatelessWidget {
  const _Approve();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Book Dr Desai?',
    behind: const TodayHome(),
    child: Stacked([
      const Steps(['Hold token 9, Saturday 11:40', 'Book it for you', 'Add it to Today'], current: 0),
      const Section(
        'Who sees what',
        child: Txt.sub('Sterling Hospital’s desk sees your name and phone. Nothing else.'),
      ),
      const Section(
        'What it costs',
        child: Stacked([
          Line2('Dr Desai’s fee, paid at the desk', '₹700'),
          Line2('Our booking fee', '₹0'),
          Line2('Cancel before 10:40 Saturday', 'free'),
        ], gap: 6),
      ),
      CapsuleButton(label: 'Yes, with fingerprint', large: true, expand: true, onPressed: () => back(context)),
      CapsuleButton(
        label: 'Not now',
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => back(context),
      ),
    ]),
  );
}

// ------------------------------------------------------------------------------------------------ updates, search

class UpdatesSample extends StatelessWidget {
  const UpdatesSample({super.key});

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Updates',
    children: [
      ListCard(
        children: [
          kindRow(
            'Your visit with Dr Mehta',
            sub: 'Token 14 · 3 updates · 4 ahead now',
            glyph: RisoGlyph.ticket,
            kind: PorcelainKind.visit,
            live: true,
          ),
          kindRow(
            'Your blood test',
            sub: 'Released by Neuberg · 8:40',
            glyph: RisoGlyph.tube,
            kind: PorcelainKind.report,
          ),
          kindRow('Ba’s medicines', sub: 'Ba · 9:00 taken · 2 updates', glyph: RisoGlyph.fam, kind: PorcelainKind.fam),
          kindRow(
            'Amoxicillin 500, refill',
            sub: 'This was removed',
            glyph: RisoGlyph.capsule,
            kind: PorcelainKind.later,
          ),
        ],
      ),
      const SizedBox(height: 12),
      const Txt.caption('The same thing said twice shows once.'),
    ],
  );
}

class SearchSample extends StatelessWidget {
  const SearchSample({super.key});

  @override
  Widget build(BuildContext context) => PlainPage(
    children: [
      const PzInput(
        hint: 'Search everything',
        initial: 'the skin doctor I saw in March',
        icon: RisoGlyph.search,
        autofocus: true,
      ),
      Section(
        'Your visits',
        child: ListCard(
          children: [
            personRow(
              'Dr Rahul Desai',
              sub: 'Skin · Sterling Hospital · 14 March 2026',
              kind: PorcelainKind.visit,
              onTap: () {},
            ),
          ],
        ),
      ),
      Section(
        'Doctors near you',
        child: ListCard(
          children: [
            for (final d in Sample.doctors.where((d) => d.kind == 'Skin'))
              personRow(
                d.name,
                sub: '${d.kind} · ${d.place} · wait ${d.wait}',
                kind: PorcelainKind.visit,
                onTap: () {},
              ),
          ],
        ),
      ),
      Section(
        'From Discover',
        child: ListCard(
          children: [
            kindRow(
              'When to see a skin doctor',
              sub: 'Dr Rahul Desai · 3 min',
              glyph: RisoGlyph.discover,
              kind: PorcelainKind.later,
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      const Txt.caption('“skin doctor” means Skin and hair. Your records are searched only on this account.'),
    ],
  );
}

// ------------------------------------------------------------------------------------------------- snap, read back

class _Snap extends StatelessWidget {
  const _Snap();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'A strip, a prescription, a report, a bill or an insurance card',
    found: 'This is a prescription. Continue?',
    locked: true,
    subject: CameraSubject.paper,
    bottom: dock2('Continue', () => to(context, 'T15'), 'It’s something else', () {}),
  );
}

class _ReadBack extends StatelessWidget {
  const _ReadBack();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'What I read',
    action: dock('Save to my records', () => back(context)),
    children: [
      const Txt.sub(
        'Tap a field to see where on the photo it came from. Nothing is saved until you say so.',
        muted: true,
      ),
      const SizedBox(height: 14),
      const Stacked([
        ReadField('Doctor', 'Dr Anjali Mehta', source: 'the letterhead'),
        ReadField('Registration', 'G-24518', source: 'under the signature'),
        ReadField('Date', '12 March 2026', source: 'top right'),
        ReadField('Medicine', 'Amoxicillin 500 · 1 capsule · after breakfast and dinner · 5 days', source: 'line 1'),
        ReadField('Medicine', 'Paracetam… 650 · when needed', unsure: true, source: 'line 2, smudged: check this'),
      ], gap: 10),
    ],
  );
}

class _Speak extends StatelessWidget {
  const _Speak();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Speak',
    action: dock('Yes, set it', () => back(context)),
    children: [
      const Center(child: ACircle(size: 110, child: AMark(size: 56))),
      const SizedBox(height: 14),
      const Bubble('Remind me to check Ba’s blood pressure at 7', mine: true),
      const SizedBox(height: 14),
      PorcelainCard(
        child: Stacked([
          const Txt.row('Remind you to check Ba’s blood pressure'),
          const Txt.label('7 in the morning or the evening?'),
          const Pick<int>(options: [(0, '7 am'), (1, '7 pm')], initial: 1),
          const Txt.label('Once, or every day?'),
          const Pick<int>(options: [(0, 'Once'), (1, 'Every day')], initial: 1),
        ], gap: 10),
      ),
    ],
  );
}

class _Widgets extends StatelessWidget {
  const _Widgets();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget tile(String label, String big, String small, PorcelainKind kind) => Expanded(
      child: PorcelainCard(
        child: Stacked([
          KindPill(label: label, palette: kind.palette(c)),
          Txt.headline(big, tabular: true),
          Txt.label(small, muted: true),
        ], gap: 6),
      ),
    );
    return PlainPage(
      title: 'On your home screen',
      children: [
        const Txt.sub('Private by default: no medicine or doctor names unless you turn names on.', muted: true),
        const SizedBox(height: 16),
        Row(
          children: [
            tile('Next dose', '8:30', 'Your 8:30 one', PorcelainKind.now),
            const SizedBox(width: 12),
            tile('Next visit', 'Thu', 'Token 4 at 10:30', PorcelainKind.visit),
          ],
        ),
        const SizedBox(height: 12),
        PorcelainCard(
          child: Row(
            children: [
              const LiveDot(),
              const SizedBox(width: 10),
              const Expanded(child: Txt.row('Token 14 · 4 ahead')),
              Txt.label('about 25 min', color: c.muted),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const ToggleRow('Show names on widgets', subtitle: 'Anyone who sees your phone will see them'),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- ask

class _AskSheet extends StatelessWidget {
  const _AskSheet();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const TodayHome(),
    child: Stacked([
      const Pick<int>(options: [(0, 'Ask'), (1, 'Do'), (2, 'Automations')], initial: 0),
      const PzInput(hint: 'Ask anything, or tell me what to do', icon: RisoGlyph.chat),
      Wrapped([
        PzChip('When should I leave?', kind: PorcelainKind.visit, onTap: () => to(context, 'AI3')),
        PzChip('Explain my plan', kind: PorcelainKind.now, onTap: () => to(context, 'AI3')),
        PzChip('Book a skin doctor this weekend', kind: PorcelainKind.later, onTap: () => to(context, 'AI4')),
      ]),
      Row(
        children: [
          Expanded(
            child: CapsuleButton(
              label: 'Talk',
              icon: RisoGlyph.mic,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => to(context, 'VOICE'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CapsuleButton(
              label: 'Show it',
              icon: RisoGlyph.search,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => to(context, 'CAMERA'),
            ),
          ),
        ],
      ),
      SosStrip(onTap: () => to(context, 'SOS')),
    ]),
  );
}

class _Ask extends StatelessWidget {
  const _Ask();

  @override
  Widget build(BuildContext context) => ChatScaffold(
    title: 'Ask',
    subtitle: 'ApneDoctors · it never names a condition',
    avatar: const AMark(size: 36),
    messages: [
      const Bubble('There’s a rash on my arm since Saturday', mine: true, time: '9:12'),
      const Bubble(
        'I’m sorry, that sounds uncomfortable. A few quick questions, then I’ll find the right doctor. Is it itchy?',
        time: '9:12',
      ),
      const Bubble('Yes, a lot', mine: true, time: '9:13'),
      const Bubble(
        'A skin and hair doctor is the right start, because it’s on your skin and has lasted a few days.',
        time: '9:13',
      ),
      PorcelainCard(
        child: Stacked([
          const Txt.row('Dr Rahul Desai · Skin'),
          const Txt.sub('Sterling Hospital · token 9 at 11:40 today · ₹700 at the desk', muted: true),
          CapsuleButton(label: 'Book it', onPressed: () => to(context, 'APPROVE')),
        ], gap: 8),
      ),
    ],
    replies: const ['Not sure', 'Someone sooner', 'A woman doctor'],
    hint: 'Ask anything',
    footer: SosStrip(onTap: () => to(context, 'SOS')),
  );
}

class _DoIt extends StatelessWidget {
  const _DoIt();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Here’s the plan',
    action: dock2('Yes, do it', () => to(context, 'TASK'), 'Change something', () => back(context)),
    children: [
      const Bubble('Book a woman skin doctor this Saturday, under ₹800, near me', mine: true),
      const SizedBox(height: 16),
      PorcelainCard(
        child: Stacked([
          const Steps([
            'Find women skin doctors near you on Saturday',
            'Hold the best token for 10 minutes',
            'Book it, after your yes',
            'Add it to Today and remind you the evening before',
          ], current: 0),
          const Line2('Fee, paid at the desk', 'under ₹800'),
          const Line2('Our booking fee', '₹0'),
          const Txt.sub('The clinic sees your name and phone. Nothing else.', muted: true),
        ], gap: 12),
      ),
      const SizedBox(height: 10),
      const Txt.caption('If a step needs a different yes, like paying, it stops and asks.'),
    ],
  );
}

class _Voice extends StatelessWidget {
  const _Voice();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: ACircle(size: 160, ring: Porcelain.of(context).colors.lilac, child: const AMark(size: 80)),
    title: '“When should I leave for Dr Mehta?”',
    line: 'Leave by 10:20. Four people are ahead of you and the road is about 25 minutes. Want a reminder at 10:10?',
    onClose: () => back(context),
    actions: [dock2('Yes, remind me', () => back(context), 'Stop', () => back(context))],
  );
}

class _CameraAsk extends StatelessWidget {
  const _CameraAsk();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Point at a strip, a report or a bill, then ask',
    locked: true,
    bottom: Stacked([
      const Bubble('When does this expire?', mine: true),
      const Bubble('The strip says EXP 09/2027: September 2027.'),
      CapsuleButton(
        label: 'Is this the strip Dr Mehta wrote?',
        tone: CapsuleTone.white,
        expand: true,
        onPressed: () {},
      ),
    ], gap: 8),
  );
}

class _Task extends StatelessWidget {
  const _Task();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Working on it',
    action: dock('Yes, book Dr Khan', () => to(context, 'APPROVE')),
    children: [
      PorcelainCard(
        hero: true,
        child: Stacked([
          const Row(
            children: [
              LiveDot(),
              SizedBox(width: 8),
              Expanded(child: Txt.sub('A woman skin doctor, Saturday, under ₹800, nearby')),
            ],
          ),
          const Steps(['Found 3 options', 'Holding the best one', 'Waiting for your yes'], current: 2),
        ], gap: 12),
      ),
      Section(
        'Holding for you · 9:12 left',
        child: ListCard(
          children: [
            personRow(
              'Dr Farah Khan',
              sub: 'CIMS · Saturday 10:20 · ₹750 · 4.1 km',
              kind: PorcelainKind.visit,
              trailing: const StatePill('Held', tone: Tone.now),
            ),
          ],
        ),
      ),
      Section(
        'Also compared',
        child: ListCard(
          children: [
            personRow('Dr Kavya Rao', sub: 'City Clinic · Saturday 12:40 · ₹600 · 0.9 km', kind: PorcelainKind.visit),
            personRow('Dr Meera Joshi', sub: 'Sterling · Saturday 5:00 · ₹800 · 2.6 km', kind: PorcelainKind.visit),
          ],
        ),
      ),
    ],
  );
}

class _Call extends StatelessWidget {
  const _Call();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Call them for me',
    action: dock('Yes, call now', () => to(context, 'CALL-live')),
    children: [
      const Txt.sub('Rao Clinic isn’t on ApneDoctors. Here’s exactly what I’ll say.', muted: true),
      const SizedBox(height: 14),
      const PorcelainCard(
        child: Txt(
          '“Hello, I’m an AI assistant calling for Priya Sharma to book a visit with Dr Rao. Is Saturday morning possible?”',
        ),
      ),
      Section(
        'What I’ll share',
        child: ListCard(
          children: [
            kindRow('Priya Sharma', glyph: RisoGlyph.fam, kind: PorcelainKind.fam),
            kindRow('Saturday morning', glyph: RisoGlyph.calendar, kind: PorcelainKind.visit),
            kindRow('+91 98••• ••210, for their reply', glyph: RisoGlyph.phone, kind: PorcelainKind.later),
          ],
        ),
      ),
      const Txt.caption(
        'No health details. Only between 9 am and 8 pm. No recording; I keep the words and tell them so.',
      ),
    ],
  );
}

class _CallLive extends StatelessWidget {
  const _CallLive();

  @override
  Widget build(BuildContext context) => ChatScaffold(
    title: 'Calling Rao Clinic',
    subtitle: 'Live · 1:04',
    live: true,
    avatar: const AMark(size: 36),
    messages: const [
      Bubble(
        'Hello, I’m an AI assistant calling for Priya Sharma to book a visit with Dr Rao. Is Saturday morning possible?',
        mine: true,
      ),
      Bubble('Saturday 11 o’clock is free.', who: 'Rao Clinic'),
      Bubble('Thank you. May I book 11 am for Priya Sharma? Her number is 98••• ••210.', mine: true),
      Bubble('Done, 11 am Saturday.', who: 'Rao Clinic'),
    ],
    footer: CapsuleButton(label: 'End the call', tone: CapsuleTone.white, expand: true, onPressed: () => back(context)),
  );
}

// ---------------------------------------------------------------------------------------------------- automations

class _Automations extends StatelessWidget {
  const _Automations();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Your automations',
    action: dock('Make one', () => to(context, 'AI6')),
    children: [
      for (final (name, last, next, on) in const [
        ('A dose not marked, for Ba', 'Last: today 10:00, reminded you', 'Next: tomorrow 10:00', true),
        ('A token tomorrow', 'Last: Monday 7 pm', 'Next: tonight 7 pm', true),
        ('Running low', 'Last: 3 December', 'Next: when 5 doses are left', true),
        ('The morning-after check-in', 'Last: 13 March', 'Next: after your next visit', false),
      ]) ...[
        PorcelainCard(
          child: Stacked([
            Row(
              children: [
                Expanded(child: Txt.row(name)),
                PzToggle(on: on),
              ],
            ),
            Txt.sub('$last · $next', muted: true),
            Wrapped([
              CapsuleButton(label: 'Pause', tone: CapsuleTone.white, onPressed: () {}),
              CapsuleButton(label: 'Edit', tone: CapsuleTone.white, onPressed: () => to(context, 'AI6')),
            ]),
          ], gap: 8),
        ),
        const SizedBox(height: 12),
      ],
    ],
  );
}

class _MakeAutomation extends StatelessWidget {
  const _MakeAutomation();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Make an automation',
    action: dock('Turn it on', () => back(context)),
    children: [
      const PzInput(
        hint: 'Say it in a sentence',
        initial: 'When Ba hasn’t taken her 9 am dose by 10, call me',
        lines: 2,
      ),
      const SizedBox(height: 14),
      PorcelainCard(
        child: Stacked([
          const Txt.label('WHEN'),
          const Txt.row('Ba’s 9 am dose isn’t marked by 10 am'),
          const Txt.label('THEN'),
          const Txt.row('Call you'),
        ], gap: 6),
      ),
      const Section(
        'A test run, the last 14 days',
        child: InfoCard(title: 'It would have called you twice', lines: ['3 December and 9 December']),
      ),
      const Txt.caption('Automations never pay, delete, or share outside your doctors without asking each time.'),
    ],
  );
}

/// After Welcome back (G5): "3 new things while you were away" in a white capsule with the new dot, fading in a beat
/// after Today has risen. A count only: never what it was. Tap it for the updates (T3).
class AwayPill extends StatefulWidget {
  const AwayPill({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  State<AwayPill> createState() => _AwayPillState();
}

class _AwayPillState extends State<AwayPill> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (porcelainMotion(context)) {
      if (_in.value == 0 && !_in.isAnimating) _in.forward();
    } else {
      _in.value = 1;
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    // It waits for Today to rise, then fades up into place.
    final a = CurvedAnimation(
      parent: _in,
      curve: const Interval(.45, 1, curve: PorcelainCurves.easeOutSoft),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, .35), end: Offset.zero).animate(a),
        child: Pressable(
          onTap: widget.onTap,
          semanticLabel: BriefWords.away(widget.count),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.fromLTRB(14, 10, 16, 10),
            decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const NewDot(),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    BriefWords.away(widget.count),
                    style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Good morning" till noon, "Good afternoon" till 5 pm, then "Good evening" (India's clock).
String _partOfDay(DateTime india) => india.hour < 12
    ? 'Good morning'
    : india.hour < 17
    ? 'Good afternoon'
    : 'Good evening';

/// What Today says in the real app around the agent's brief.
abstract final class TodayLiveWords {
  static const reading = 'Reading your day.';
  static const care = 'Care';
  static const findDoctor = 'Find a doctor';
  static const findDoctorLine = 'Places near you, shortest wait first. Never by who pays.';
  static String later(DateTime until) => 'Later, at ${AgentWords.hm(until)}';
}

/// The brief's card while the account's first read comes back: the same card in soft blocks (SK-01).
class _BriefSkeleton extends StatelessWidget {
  const _BriefSkeleton();

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: TodayLiveWords.reading,
      child: Stacked([
        Row(
          children: [
            const SkeletonBlock.circle(28),
            const SizedBox(width: 10),
            Expanded(child: SkeletonLine(style: PorcelainText.label, widthFactor: .35)),
          ],
        ),
        SkeletonLine(style: PorcelainText.title, widthFactor: .8),
        SkeletonLine(style: PorcelainText.sub, widthFactor: .6),
        const SizedBox(height: 4),
        SkeletonLine(style: PorcelainText.row, widthFactor: 1),
      ], gap: 10),
    ),
  );
}

/// Her space is on: in the real app, once her space has been read with a stage; in the atlas after the first day.
bool _herOn(LiveWorld? live, {required bool first}) => live == null ? !first : live.her?.kept?.stage != null;

/// Today's her tile: her day from her own logs as last read, else an invitation. Never a made-up day.
String _herLine(LiveWorld? live, {required bool first}) {
  if (live == null) return first ? 'Ready when you are. Yours only.' : 'Day 13. Yours only.';
  final kept = live.her?.kept;
  if (kept == null || kept.stage == null) return 'Ready when you are. Yours only.';
  final day = HerRhythm.of(kept).day;
  return day == null ? 'Open it when you like. Yours only.' : 'Day $day. Yours only.';
}
