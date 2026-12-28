// The trust and safety console on the phone (plan "Trust and safety console", deep 16, look 6f; founder, 2026-12-25: no
// laptop or PC). TS1–TS15, NETMOD and CDSREV in trust's graphite. In the real app (a LiveWorld carrying `trust`) every
// page runs on the team's own functions and the review functions, for the team the server knows; the safety bench runs
// the app's own crisis screen here and its result goes to the server; what has no server part yet says so. The atlas
// keeps the sample team in memory.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/pro/pro.dart' show ProKind;
import '../../features/review/review.dart';
import '../../features/trust/trust.dart';
import '../atlas.dart';
import '../kit.dart';
import 'trust3_shorts.dart';

const _app = 'Trust console';
const _part = 'The trust and safety console';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(
  id,
  name,
  (c) => Porcelain(data: Porcelain.of(c).withRole(PorcelainRole.trust), child: b(c)),
  part: _part,
  app: _app,
);

final List<ScreenEntry> trustScreens = [
  _e('TS1', 'Sign in for the team', (c) => const TrustSignInPage()),
  _e('TS10', 'Overview', (c) => const TrustOverviewPage()),
  _e('TS-all', 'Everything for the team', (c) => const TrustEverythingPage()),
  _e('TS2', 'Doctor approvals', (c) => const TrustApprovalsPage()),
  _e('TS2-one', 'One application, pre-checked', (c) => const TrustApplicationPage()),
  _e('TS3', 'Partner approvals', (c) => const TrustApprovalsPage(partners: true)),
  _e('TS4', 'Hospital onboarding', (c) => const TrustOnboardingPage()),
  _e(
    'TS5',
    'Moderation',
    (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveTrustShorts() : const TrustModerationPage(),
  ),
  _e('TS5-shorts', 'Moderation: shorts to look at', (c) => LiveTrustShorts(sample: LiveShorts.sample(reviewer: true))),
  _e('NETMOD', 'The network’s reports', (c) => const TrustModerationPage(network: true)),
  _e('TS6', 'Grievances', (c) => const TrustGrievancesPage()),
  _e('TS7', 'Account holds and appeals', (c) => const TrustHoldsPage()),
  _e('TS8', 'Clinician sign-off for movement', (c) => const TrustDropsPage()),
  _e('TS9', 'Payouts and fees', (c) => const TrustPayoutsPage()),
  _e('TS11', 'Safety incidents', (c) => const TrustIncidentsPage()),
  _e('TS12', 'Safety test results', (c) => const TrustBenchPage()),
  _e('TS13', 'Release gate', (c) => const TrustReleasePage()),
  _e('TS14', 'Red-team findings', (c) => const TrustRedTeamPage()),
  _e('TS15', 'Transparency report', (c) => const TrustTransparencyPage()),
  _e('CDSREV', 'The doctors’ AI review', (c) => const TrustCdsPage()),
];

abstract final class TrustWords {
  static const app = 'ApneDoctors team';
  static String refusal(String? w) => switch (w) {
    null => '',
    'second_person' => 'A second person has to say yes to this one.',
    'two_people' => 'It needs two people’s yes first.',
    'bench_failed' => 'The safety bench has a failed case. Fix it first.',
    'bench_needed' => 'Run the safety bench first.',
    'reason_needed' => 'Write the reason first.',
    'reply_needed' => 'Write the answer they’ll read first.',
    'resolved_already' || 'decided_already' => 'Someone on the team already decided this one.',
    'registration_taken' => 'This registration is already verified for someone else.',
    'field_invalid' => 'Fill in both lines.',
    'number_invalid' => 'That isn’t an Indian mobile number.',
    'not_found' => 'Nothing found for that. Check it and try again.',
    'not_yourself' => 'You can’t put your own account on hold.',
    'held_already' => 'That account is already on hold.',
    'not_active' => 'That account isn’t active (it may be set to be deleted).',
    'no_appeal' => 'They haven’t appealed yet.',
    'lifted_already' => 'Someone already lifted it.',
    'pause_needed' => 'A severity 1 incident names what was paused.',
    'fix_and_test_needed' => 'Write the cause, the fix and the test first.',
    'words_short' => 'Write a little more.',
    'signed_already' => 'That sign-off is already recorded.',
    'steps_left' => 'Every other step comes first.',
    'not_a_reviewer' => 'Only the ApneDoctors team opens this.',
    'soon' => 'This part switches on soon.',
    'offline' => 'Can’t reach ApneDoctors. Try again.',
    _ => 'That didn’t go through. Try again.',
  };

  static String time(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${d.day} ${m[d.month - 1]}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
  }
}

/// The team's bar: Today, Approvals, Grievances, Safety; the orb opens everything.
Widget trustBar(BuildContext context, int current) => PorcelainBar(
  tabs: const [
    BarTab(RisoGlyph.today, 'Today'),
    BarTab(RisoGlyph.idcard, 'Approvals'),
    BarTab(RisoGlyph.chat, 'Grievances'),
    BarTab(RisoGlyph.lock, 'Safety'),
  ],
  current: current,
  orbLabel: 'Everything for the team',
  onTab: (i) => to(context, ['TS10', 'TS2', 'TS6', 'TS12'][i]),
  onAsk: () => to(context, 'TS-all'),
);

class _Circle extends StatelessWidget {
  const _Circle(this.glyph);
  final RisoGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final pal = Porcelain.of(context).palette;
    return Container(
      width: PorcelainSize.iconCircle,
      height: PorcelainSize.iconCircle,
      decoration: BoxDecoration(color: pal.fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: RisoIcon(glyph, size: PorcelainSize.iconCircle * .55, color: pal.deep, print: pal.print, alive: true),
    );
  }
}

/// Reads the team's world once a screen opens (in the real app the last good read shows at once); one change at a
/// time, then read again.
mixin TrustRead<T extends StatefulWidget> on State<T> {
  LiveTrust? get live => LiveWorld.read(context)?.trust;
  late final TrustService svc = live?.service ?? MemoryTrustService();
  TrustWorld? w;
  String? word;
  bool busy = false;

  /// Not on the team (the server said so), or the server couldn't be reached with nothing read before.
  bool shut = false;
  bool cantReach = false;

  Future<void> read() async {
    w ??= live?.kept;
    final got = await svc.world();
    if (!mounted) return;
    setState(() {
      if (got != null) {
        w = got;
        live?.kept = got;
        cantReach = shut = false;
      } else {
        shut = svc.refused == 'not_a_reviewer';
        cantReach = !shut && w == null;
      }
    });
  }

  /// What a page shows instead of the console when it can't open.
  Widget? closed() => shut
      ? const SoonCard(
          title: 'Only the ApneDoctors team opens this',
          line: 'Team members are added on the server, never in the app.',
        )
      : cantReach
      ? Stacked([
          const Txt.sub('Can’t reach ApneDoctors right now.', muted: true),
          CapsuleButton(label: 'Try again', tone: CapsuleTone.white, onPressed: () => unawaited(read())),
        ])
      : null;

  Future<void> act(Future<TrustAnswer> Function() f) async {
    if (busy) return;
    setState(() => busy = true);
    final r = await f();
    if (!mounted) return;
    setState(() {
      busy = false;
      word = r.word;
    });
    await read();
  }

  Widget refusal() => word == null
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(bottom: 10), child: Txt.sub(TrustWords.refusal(word)));
}

abstract class TrustPage extends StatefulWidget {
  const TrustPage({super.key});
  String get title;
  String? get hero => null;
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s);

  /// The page's one docked action, when it has one (put on hold, propose, open an incident).
  Widget? action(BuildContext context, TrustWorld w, TrustPageState s) => null;

  @override
  State<TrustPage> createState() => TrustPageState();
}

class TrustPageState extends State<TrustPage> with TrustRead {
  @override
  void initState() {
    super.initState();
    unawaited(read());
  }

  void run(Future<TrustAnswer> Function() f) => unawaited(act(f));

  @override
  Widget build(BuildContext context) {
    final world = w;
    final shutNow = closed();
    return DetailScaffold(
      title: widget.title,
      hero: widget.hero == null ? null : Txt.sub(widget.hero!, muted: true),
      sections: [
        refusal(),
        if (shutNow != null)
          shutNow
        else if (world == null)
          const Skeleton(child: SkeletonBlock(height: 170))
        else
          ...widget.body(context, world, this),
      ],
      action: world == null || shutNow != null ? null : widget.action(context, world, this),
    );
  }
}

Future<String?> _reasonSheet(BuildContext context, String title, String yes) async =>
    (await _fieldsSheet(context, title, yes, const ['The reason']))?.first;

/// A sheet of plain fields; each sheet owns its fields and returns what was typed (or null when closed).
Future<List<String>?> _fieldsSheet(
  BuildContext context,
  String title,
  String yes,
  List<String> hints, {
  String line = 'In plain words; it’s kept with your name.',
  TextInputType? first,
}) => showPorcelainSheet<List<String>>(
  context,
  title: title,
  builder: (c) => _Fields(yes: yes, hints: hints, line: line, first: first),
);

class _Fields extends StatefulWidget {
  const _Fields({required this.yes, required this.hints, required this.line, this.first});
  final String yes;
  final List<String> hints;
  final String line;
  final TextInputType? first;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final _f = [for (final _ in widget.hints) TextEditingController()];

  @override
  void dispose() {
    for (final f in _f) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.sub(widget.line, muted: true),
    for (var i = 0; i < widget.hints.length; i++)
      PzInput(
        controller: _f[i],
        hint: widget.hints[i],
        lines: widget.hints.length == 1 ? 3 : 1,
        keyboardType: i == 0 ? widget.first : null,
      ),
    CapsuleButton(
      label: widget.yes,
      expand: true,
      onPressed: () => Navigator.of(context).pop([for (final f in _f) f.text]),
    ),
  ]);
}

// ------------------------------------------------------------------------------------------------------------- TS1

class TrustSignInPage extends StatelessWidget {
  const TrustSignInPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'For the ApneDoctors team',
    hero: const Txt.sub(
      'Only people the team has added on the server open this. Nothing here is for patients, doctors '
      'or partners.',
      muted: true,
    ),
    sections: [
      ListRow(leading: const _Circle(RisoGlyph.mobile), title: 'Your number', subtitle: 'The same sign-in as the app'),
      ListRow(
        leading: const _Circle(RisoGlyph.lock),
        title: 'Then a code from your authenticator app',
        subtitle: 'Two-factor, every time',
      ),
      ListRow(
        leading: const _Circle(RisoGlyph.clock),
        title: 'Signed out after 15 minutes idle',
        subtitle: 'And only on phones you’ve signed in on before',
      ),
      const SizedBox(height: 12),
      SoonCard(
        title: 'Two-factor',
        line: LiveWorld.maybeOf(context)?.trust != null
            ? 'Switches on soon. Until then only people added on the server open the console, signed in as '
                  'themselves, and every action is kept with their name.'
            : 'Switches on with the team’s first sign-in. Until then the console stays shut.',
      ),
    ],
    action: dock('Continue', () => to(context, 'TS10')),
  );
}

// ------------------------------------------------------------------------------------------------------------ TS10

class TrustOverviewPage extends StatefulWidget {
  const TrustOverviewPage({super.key});

  @override
  State<TrustOverviewPage> createState() => _TrustOverviewPageState();
}

class _TrustOverviewPageState extends State<TrustOverviewPage> with TrustRead {
  late final ReviewService _review = live?.review ?? MemoryReviewService();
  List<QueueItem>? _queue;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    unawaited(read());
    unawaited(_readQueue());
  }

  Future<void> _readQueue() async {
    try {
      final q = await _review.queue();
      if (mounted) setState(() => _queue = q);
    } catch (_) {
      // the queue is read again when the page opens; the rest of the overview still shows
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final world = w;
    final shutNow = closed();
    if (shutNow != null) {
      return DetailScaffold(title: 'Overview', sections: [shutNow]);
    }
    final bench = runBench();
    final failed = bench.where((c) => !c.passed).length;
    final cards = <({String pill, String title, String line, String go, Tone tone})>[
      if (failed > 0)
        (
          pill: 'Safety bench',
          title: '$failed cases failed',
          line: 'Nothing ships until it passes.',
          go: 'TS12',
          tone: Tone.error,
        ),
      if (world != null)
        for (final g in world.grievances.where((g) => g.overdue(world.now) || g.ackLate(world.now)))
          (
            pill: g.overdue(world.now) ? 'Overdue' : 'Not acknowledged',
            title: '${g.kind.label} from ${g.from}',
            line: g.overdue(world.now) ? 'Past its ${g.dueDays}-day clock.' : 'Past 24 hours without a reply.',
            go: 'TS6',
            tone: Tone.error,
          ),
      if ((_queue ?? const []).isNotEmpty)
        (
          pill: 'Approvals',
          title: '${_queue!.length} waiting to be checked',
          line: 'Oldest first; a person decides.',
          go: 'TS2',
          tone: Tone.waiting,
        ),
      if (world != null && world.holds.any((h) => h.appeal != null && h.lifted == null && h.keptReason == null))
        (
          pill: 'Appeals',
          title: 'An appeal against a hold',
          line: 'A second person decides.',
          go: 'TS7',
          tone: Tone.waiting,
        ),
      if (world != null && world.moderation.any((m) => m.state == ModState.waiting))
        (
          pill: 'Moderation',
          title: '${world.moderation.where((m) => m.state == ModState.waiting).length} to decide',
          line: 'Pre-screened by named rules; you decide with a reason.',
          go: 'TS5',
          tone: Tone.waiting,
        ),
    ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: TrustWords.app, palette: p.palette),
      greeting: 'Overview',
      rolling: world == null
          ? null
          : Text('Signed in as ${world.me}', style: PorcelainText.body.copyWith(color: p.colors.muted)),
      stack: world == null
          ? const Skeleton(child: SkeletonBlock(height: 170))
          : cards.isEmpty
          ? const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Txt.title('Nothing needs the team'),
                Txt.sub('Overdue grievances and failed safety cases land here first.', muted: true),
              ],
            )
          : FloatStack(
              page: _page,
              onPage: (i) => setState(() => _page = i),
              cards: [
                for (final c in cards)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatePill(c.pill, tone: c.tone),
                      const SizedBox(height: 8),
                      Txt.title(c.title),
                      Txt.sub(c.line, muted: true),
                      const SizedBox(height: 16),
                      CapsuleButton(label: 'Open', expand: true, onPressed: () => to(context, c.go)),
                    ],
                  ),
              ],
            ),
      sections: world == null
          ? const []
          : [
              Section(
                'Open now',
                child: Stacked([
                  ListRow(
                    leading: const _Circle(RisoGlyph.chat),
                    title: '${world.grievances.where((g) => g.resolved == null).length} grievances open',
                    onTap: () => to(context, 'TS6'),
                  ),
                  ListRow(
                    leading: const _Circle(RisoGlyph.lock),
                    title: '${world.holds.where((h) => h.lifted == null).length} accounts on hold',
                    onTap: () => to(context, 'TS7'),
                  ),
                  ListRow(
                    leading: const _Circle(RisoGlyph.bell),
                    title: '${world.incidents.where((i) => !i.closed).length} incidents open',
                    onTap: () => to(context, 'TS11'),
                  ),
                  ListRow(
                    leading: const _Circle(RisoGlyph.check),
                    title: 'Safety bench: ${bench.where((c) => c.passed).length} of ${bench.length} pass',
                    onTap: () => to(context, 'TS12'),
                  ),
                ], gap: 8),
              ),
              Section(
                'Sign-ups, doctors and visits',
                child: switch (world.counts) {
                  final c? => Stacked([
                    Txt.sub('${c.people} people (${c.peopleWeek} this week)'),
                    Txt.sub('${c.doctors} verified doctors · ${c.partners} approved partners'),
                    Txt.sub('${c.visitsToday} visits today · ${c.applications} applications waiting'),
                    Txt.sub(
                      c.benchAt == null
                          ? 'No safety bench run recorded yet'
                          : 'Last bench run recorded ${TrustWords.time(c.benchAt!)}: '
                                '${c.benchFailed == 0 ? 'passing' : '${c.benchFailed} failed'}',
                      muted: true,
                    ),
                  ], gap: 4),
                  null => const SoonCard(
                    title: 'Live counts',
                    line: 'Read from the server in the real app; never a sample number.',
                  ),
                },
              ),
              if (world.log.isNotEmpty)
                Section(
                  'What the team did',
                  child: Stacked([
                    for (final l in world.log.take(5)) Txt.sub('${l.who}: ${l.what} · ${TrustWords.time(l.at)}'),
                  ], gap: 4),
                ),
            ],
      bar: trustBar(context, 0),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- TS-all

class TrustEverythingPage extends StatelessWidget {
  const TrustEverythingPage({super.key});

  static const items = [
    ('TS2', 'Doctor approvals', RisoGlyph.idcard),
    ('TS3', 'Partner approvals', RisoGlyph.idcard),
    ('TS4', 'Hospital onboarding', RisoGlyph.patients),
    ('TS5', 'Moderation', RisoGlyph.discover),
    ('NETMOD', 'The network’s reports', RisoGlyph.chat),
    ('TS6', 'Grievances', RisoGlyph.chat),
    ('TS7', 'Account holds and appeals', RisoGlyph.lock),
    ('TS8', 'Clinician sign-off for movement', RisoGlyph.steps),
    ('TS9', 'Payouts and fees', RisoGlyph.rupee),
    ('TS11', 'Safety incidents', RisoGlyph.bell),
    ('TS12', 'Safety test results', RisoGlyph.check),
    ('TS13', 'Release gate', RisoGlyph.forward),
    ('TS14', 'Red-team findings', RisoGlyph.search),
    ('TS15', 'Transparency report', RisoGlyph.records),
    ('CDSREV', 'The doctors’ AI review', RisoGlyph.care),
    ('TS16', 'Cases from abroad', RisoGlyph.records),
  ];

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: TrustWords.app, palette: p.palette),
      greeting: 'Everything',
      rolling: Text(
        'Every action is kept: who, what, why, when.',
        style: PorcelainText.body.copyWith(color: p.colors.muted),
      ),
      sections: [
        Section(
          'The console',
          child: Stacked([
            for (final (id, title, glyph) in items)
              ListRow(leading: _Circle(glyph), title: title, onTap: () => to(context, id)),
          ], gap: 8),
        ),
      ],
      caughtUp: 'All of it on this phone.',
      bar: trustBar(context, 0),
    );
  }
}

// ------------------------------------------------------------------------------------------------------- TS2, TS3

class TrustApprovalsPage extends StatefulWidget {
  const TrustApprovalsPage({super.key, this.partners = false});
  final bool partners;

  @override
  State<TrustApprovalsPage> createState() => _TrustApprovalsPageState();
}

class _TrustApprovalsPageState extends State<TrustApprovalsPage> {
  LiveTrust? get _live => LiveWorld.read(context)?.trust;
  late final ReviewService _svc = _live?.review ?? MemoryReviewService();
  List<QueueItem>? _q;
  String? _word;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final q = await _svc.queue();
      if (mounted) {
        setState(() {
          _q = q;
          _word = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _word = '$e'.contains('not_a_reviewer') ? 'not_a_reviewer' : 'offline');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final list = [
      for (final x in _q ?? const <QueueItem>[])
        if ((x.kind == ProKind.doctor) != widget.partners) x,
    ];
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: TrustWords.app, palette: p.palette),
      greeting: widget.partners ? 'Partners' : 'Doctors',
      rolling: Text(
        'Pre-checked first; a person decides. Oldest first.',
        style: PorcelainText.body.copyWith(color: p.colors.muted),
      ),
      stack: _q == null && _word == null ? const Skeleton(child: SkeletonBlock(height: 120)) : null,
      sections: [
        if (_word != null && _q == null)
          _word == 'not_a_reviewer'
              ? const SoonCard(
                  title: 'Only the ApneDoctors team opens this',
                  line: 'Team members are added on the server, never in the app.',
                )
              : CapsuleButton(label: 'Try again', tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
        Section(
          '${list.length} waiting',
          child: Stacked([
            for (final x in list)
              ListRow(
                leading: const _Circle(RisoGlyph.idcard),
                title: x.title,
                subtitle: [x.kind.label, if (x.submittedAt case final t?) 'sent ${TrustWords.time(t)}'].join(' · '),
                onTap: () {
                  _live?.application = x.id;
                  to(context, 'TS2-one');
                },
              ),
            ListRow(
              leading: const _Circle(RisoGlyph.forward),
              title: widget.partners ? 'Doctor approvals' : 'Partner approvals',
              onTap: () => to(context, widget.partners ? 'TS2' : 'TS3'),
            ),
          ], gap: 8),
        ),
      ],
      bar: trustBar(context, 1),
    );
  }
}

class TrustApplicationPage extends StatefulWidget {
  const TrustApplicationPage({super.key, this.id = 'ap-1'});
  final String id;

  @override
  State<TrustApplicationPage> createState() => _TrustApplicationPageState();
}

class _TrustApplicationPageState extends State<TrustApplicationPage> {
  LiveTrust? get _live => LiveWorld.read(context)?.trust;
  late final ReviewService _svc = _live?.review ?? MemoryReviewService();
  late final String _id = _live?.application ?? widget.id;
  OpenedApplication? _a;
  String? _word;
  Decision? _done;

  @override
  void initState() {
    super.initState();
    unawaited(
      _svc
          .open(_id)
          .then(
            (r) => mounted
                ? setState(() {
                    _a = r.$1;
                    if (r.$2 case ReviewRefused(:final word)) _word = word;
                  })
                : null,
          ),
    );
  }

  /// A paper opens for one minute, from a link made for this reviewer only.
  Future<void> _openDoc(ReviewDoc d) async {
    final live = _live;
    if (live == null) return;
    final uri = await _svc.link(d.path);
    final opened = uri != null && await live.open(uri);
    if (mounted) setState(() => _word = opened ? null : 'offline');
  }

  Future<void> _decide(Decision d) async {
    String? reason;
    if (d != Decision.approve) {
      reason = await _reasonSheet(context, d == Decision.changes ? 'What should they change?' : 'Why not?', 'Send');
      if (reason == null) return;
    }
    final r = await _svc.decide(_id, d, reason: reason);
    if (!mounted) return;
    setState(() {
      _word = r is ReviewRefused ? r.word : null;
      if (r is ReviewDone) _done = d;
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    return DetailScaffold(
      title: a?.title ?? 'Application',
      hero: a == null ? null : Txt.sub(a.kind.label, muted: true),
      sections: [
        if (a == null && _word != null) Txt.sub(TrustWords.refusal(_word)),
        if (a == null && _word == null) const Skeleton(child: SkeletonBlock(height: 170)),
        if (a != null) ...[
          Section(
            'As they typed it',
            child: Stacked([
              for (final e in a.details.entries) Txt.sub('${e.key.replaceAll('_', ' ')}: ${e.value}'),
            ], gap: 4),
          ),
          Section(
            'Papers',
            child: Stacked([
              for (final d in a.documents)
                _live == null
                    ? Txt.sub('${d.doc.label} · ${d.about}')
                    : ListRow(
                        leading: const _Circle(RisoGlyph.records),
                        title: d.doc.label,
                        subtitle: '${d.about} · opens for a minute',
                        onTap: () => unawaited(_openDoc(d)),
                      ),
            ], gap: 4),
          ),
          Section('Checked first', child: Stacked([for (final f in preChecks(a)) Txt.sub(f)], gap: 6)),
          const SizedBox(height: 12),
          if (_word != null) Txt.sub(TrustWords.refusal(_word)),
          if (_done != null)
            Txt.row(_done == Decision.approve ? 'Approved. They’re told at once.' : 'Sent. They’re told at once.'),
        ],
      ],
      action: a == null || _done != null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CapsuleButton(
                  label: 'Approve',
                  large: true,
                  expand: true,
                  onPressed: () => unawaited(_decide(Decision.approve)),
                ),
                const SizedBox(height: 10),
                CapsuleButton(
                  label: 'Ask for changes',
                  tone: CapsuleTone.white,
                  large: true,
                  expand: true,
                  onPressed: () => unawaited(_decide(Decision.changes)),
                ),
                const SizedBox(height: 10),
                CapsuleButton(
                  label: 'Not approved',
                  tone: CapsuleTone.white,
                  large: true,
                  expand: true,
                  onPressed: () => unawaited(_decide(Decision.reject)),
                ),
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- TS4

class TrustOnboardingPage extends TrustPage {
  const TrustOnboardingPage({super.key});
  @override
  String get title => 'Hospital onboarding';
  @override
  String get hero => 'Each hospital’s way to going live on ApneDoctors OS, on their phones.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    if (w.onboarding.isEmpty)
      const Txt.sub('No hospital has been approved yet. Each one lands here once it is.', muted: true),
    for (final o in w.onboarding)
      PorcelainCard(
        child: Stacked([
          Txt.row(o.hospital),
          Txt.sub('${o.done} of ${o.steps.length} done', muted: true),
          for (final e in o.steps.entries)
            ListRow(
              leading: _Circle(e.value ? RisoGlyph.check : RisoGlyph.clock),
              title: e.key,
              subtitle: e.value
                  ? null
                  : o.tickable.containsKey(e.key)
                  ? 'Tap once it’s done'
                  : 'The server sees this one by itself',
              onTap: e.value || !o.tickable.containsKey(e.key)
                  ? null
                  : () => s.run(() => s.svc.tickOnboarding(o.org, o.tickable[e.key]!)),
            ),
        ], gap: 6),
      ),
  ];
}

// ------------------------------------------------------------------------------------------------------ TS5, NETMOD

class TrustModerationPage extends TrustPage {
  const TrustModerationPage({super.key, this.network = false});
  final bool network;
  @override
  String get title => network ? 'The network’s reports' : 'Moderation';
  @override
  String get hero => network
      ? 'Reports between doctors and partners. Patients are never in the network.'
      : 'Pre-screened by the named rule that flagged it. A person decides, with a reason; the creator can appeal.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    if (w.live && !network)
      const SoonCard(
        title: 'Discover’s posts start with verified doctors',
        line: 'Their answers, shorts and comments are moderated here once they post; the network’s reports are live.',
      ),
    if (network && w.moderation.where((m) => m.network).isEmpty)
      const Txt.sub('Nothing reported. A report from the network lands here first.', muted: true),
    for (final m in w.moderation.where((m) => m.network == network))
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            StatePill(m.state.label, tone: m.state == ModState.waiting ? Tone.waiting : Tone.done),
            Txt.row(m.where),
            Txt.sub(m.excerpt, muted: true),
            Txt.sub('Flagged by: ${m.flaggedBy}'),
            if (m.reason case final r?) Txt.sub('Your reason: $r', muted: true),
            if (m.state == ModState.waiting)
              for (final st in [ModState.kept, if (!w.live) ModState.askChange, ModState.removed])
                CapsuleButton(
                  label: switch (st) {
                    ModState.kept => 'Keep it',
                    ModState.askChange => 'Ask them to change it',
                    _ => network ? 'Remove it from view' : 'Remove it',
                  },
                  tone: st == ModState.removed ? CapsuleTone.ink : CapsuleTone.white,
                  expand: true,
                  onPressed: () async {
                    final r = await _reasonSheet(context, 'Your reason', 'Decide');
                    if (r == null) return;
                    s.run(() => s.svc.moderate(m.id, st, r));
                  },
                ),
          ], gap: 6),
        ),
      ),
  ];
}

// ------------------------------------------------------------------------------------------------------------- TS6

class TrustGrievancesPage extends TrustPage {
  const TrustGrievancesPage({super.key});
  @override
  String get title => 'Grievances';
  @override
  String get hero =>
      'Under the IT Rules: acknowledged within 24 hours, resolved within 15 days. DPDP rights requests '
      'within the DPDP Rules’ time. Overdue first; the person sees where theirs stands.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) {
    if (w.grievances.isEmpty) {
      return const [Txt.sub('No grievances. Each one lands here with its clock.', muted: true)];
    }
    final list = [...w.grievances]
      ..sort((a, b) {
        int rank(Grievance g) => g.resolved != null
            ? 3
            : g.overdue(w.now)
            ? 0
            : g.ackLate(w.now)
            ? 1
            : 2;
        return rank(a) != rank(b) ? rank(a).compareTo(rank(b)) : a.due.compareTo(b.due);
      });
    return [
      for (final g in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              StatePill(
                g.resolved != null
                    ? 'Resolved'
                    : g.overdue(w.now)
                    ? 'Overdue'
                    : 'Due ${TrustWords.time(g.due)}',
                tone: g.resolved != null
                    ? Tone.done
                    : g.overdue(w.now)
                    ? Tone.error
                    : Tone.waiting,
              ),
              Txt.row('${g.kind.label} · ${g.from}'),
              Txt.sub('“${g.words}”', muted: true),
              Txt.sub(
                g.acknowledged == null ? 'Not acknowledged yet' : 'Acknowledged ${TrustWords.time(g.acknowledged!)}',
                muted: true,
              ),
              if (g.acknowledged == null)
                CapsuleButton(
                  label: 'Acknowledge',
                  tone: CapsuleTone.white,
                  expand: true,
                  onPressed: () => s.run(() => s.svc.acknowledge(g.id)),
                ),
              if (g.reply case final r?) Txt.sub('Your answer: “$r”'),
              if (g.resolved == null)
                CapsuleButton(
                  label: 'Answer and resolve',
                  expand: true,
                  onPressed: () async {
                    final r = await _fieldsSheet(context, 'Your answer', 'Resolve it', const [
                      'What happened, in words they’ll read',
                    ], line: 'They read this in the app. It’s kept with your name.');
                    if (r == null) return;
                    s.run(() => s.svc.resolve(g.id, r.first));
                  },
                ),
            ], gap: 6),
          ),
        ),
    ];
  }
}

// ------------------------------------------------------------------------------------------------------------- TS7

class TrustHoldsPage extends TrustPage {
  const TrustHoldsPage({super.key});
  @override
  String get title => 'Holds and appeals';
  @override
  String get hero => 'Lifting a hold takes two people. The person sees why and how to appeal.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    if (w.holds.isEmpty) const Txt.sub('No account is on hold.', muted: true),
    for (final h in w.holds)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            StatePill(
              h.lifted != null
                  ? 'Lifted'
                  : h.firstYes != null
                  ? 'One yes; needs a second person'
                  : 'On hold',
              tone: h.lifted != null ? Tone.done : Tone.waiting,
            ),
            Txt.row(h.account),
            Txt.sub('Why: ${h.why} · since ${TrustWords.time(h.since)}', muted: true),
            if (h.appeal case final a?) Txt.sub('Their appeal: “$a”'),
            if (h.keptReason case final k?) Txt.sub('Kept after the appeal: “$k”', muted: true),
            if (h.firstYes case final f? when h.lifted == null)
              Txt.sub(h.firstYesMine ? 'You gave the first yes.' : 'First yes from $f.', muted: true),
            if (h.lifted == null && !h.firstYesMine)
              CapsuleButton(
                label: h.firstYes == null ? 'Lift it (first yes)' : 'Lift it (second person)',
                expand: true,
                onPressed: () => s.run(() => s.svc.liftHold(h.id)),
              ),
            if (h.lifted == null && h.appeal != null && h.keptReason == null && !h.placedByMe)
              CapsuleButton(
                label: 'Keep it, with a reason',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () async {
                  final r = await _reasonSheet(context, 'Why it stays', 'Keep it');
                  if (r == null) return;
                  s.run(() => s.svc.keepHold(h.id, r));
                },
              ),
          ], gap: 6),
        ),
      ),
  ];

  @override
  Widget? action(BuildContext context, TrustWorld w, TrustPageState s) => dock('Put an account on hold', () async {
    final r = await _fieldsSheet(
      context,
      'Put an account on hold',
      'Put it on hold',
      const ['Their mobile number', 'Why, in words they’ll read'],
      line: 'One person places it; lifting it takes two. They see why and can appeal once.',
      first: TextInputType.phone,
    );
    if (r == null) return;
    s.run(() => s.svc.placeHold(r[0], r[1]));
  });
}

// ------------------------------------------------------------------------------------------------------------- TS8

class TrustDropsPage extends TrustPage {
  const TrustDropsPage({super.key});
  @override
  String get title => 'Movement sign-off';
  @override
  String get hero =>
      'Exercises and movement content wait for a clinician’s sign-off, with their name and registration, '
      'before anyone sees them.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    if (w.live)
      const SoonCard(
        title: 'Movement content starts with verified physios',
        line: 'Their exercises wait here for a clinician’s name and registration before anyone sees them.',
      ),
    for (final d in w.drops)
      ListRow(
        leading: _Circle(d.signedBy == null ? RisoGlyph.clock : RisoGlyph.check),
        title: d.title,
        subtitle: d.signedBy == null ? 'From ${d.from} · waiting' : 'Signed off by ${d.signedBy}, ${d.registration}',
        trailing: d.signedBy == null
            ? CapsuleButton(
                label: 'Sign off',
                tone: CapsuleTone.white,
                onPressed: () async {
                  final who = await _reasonSheet(context, 'The clinician’s name and registration', 'Sign off');
                  if (who == null) return;
                  final parts = who.split(',');
                  s.run(() => s.svc.signDrop(d.id, parts.first, parts.length > 1 ? parts.sublist(1).join(',') : ''));
                },
              )
            : null,
      ),
    if (!w.live) const Txt.sub('Write it as “Name, registration”.', muted: true),
  ];
}

// ------------------------------------------------------------------------------------------------------------- TS9

class TrustPayoutsPage extends TrustPage {
  const TrustPayoutsPage({super.key});
  @override
  String get title => 'Payouts and fees';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => const [
    SoonCard(
      title: 'Payouts switch on with payments',
      line:
          'Payouts to doctors and partners, failed ones, fee settings and the TDS and GST reports for filing, once '
          'Razorpay is connected. Nobody is paid or charged in the app until then.',
    ),
  ];
}

// ------------------------------------------------------------------------------------------------------------ TS11

class TrustIncidentsPage extends TrustPage {
  const TrustIncidentsPage({super.key});
  @override
  String get title => 'Safety incidents';
  @override
  String get hero =>
      'Each with what happened, why, the fix and the test that now guards it. A severe one pauses the '
      'ability involved until it’s fixed.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    if (w.incidents.isEmpty) const Txt.sub('No incidents.', muted: true),
    for (final i in w.incidents)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PorcelainCard(
          child: Stacked([
            StatePill(i.closed ? 'Closed' : 'Open · severity ${i.severity}', tone: i.closed ? Tone.done : Tone.error),
            Txt.row(i.what),
            if (i.paused case final p?) Txt.sub('Paused: $p', muted: true),
            Txt.sub('Why: ${i.cause ?? 'not written yet'}', muted: true),
            Txt.sub('Fix: ${i.fix ?? 'not written yet'}', muted: true),
            Txt.sub(i.test == null ? 'No test guards it yet' : 'Guarded by test ${i.test}'),
            if (!i.closed)
              CapsuleButton(
                label: 'Write the cause, fix and test',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () async {
                  final r = await _fieldsSheet(context, 'What happened', 'Save', const [
                    'The root cause',
                    'The fix',
                    'The test that now guards it (its ID)',
                  ]);
                  if (r == null) return;
                  s.run(() => s.svc.updateIncident(i.id, r[0], r[1], r[2]));
                },
              ),
            if (!i.closed)
              CapsuleButton(label: 'Close it', expand: true, onPressed: () => s.run(() => s.svc.closeIncident(i.id))),
          ], gap: 4),
        ),
      ),
  ];

  @override
  Widget? action(BuildContext context, TrustWorld w, TrustPageState s) => dock('Open an incident', () async {
    final r = await _fieldsSheet(
      context,
      'Open an incident',
      'Open it',
      const ['Severity, 1 (most severe) to 4', 'What happened', 'What was paused (needed for 1)'],
      line: 'A severe one names what the team paused until it’s fixed.',
      first: TextInputType.number,
    );
    if (r == null) return;
    final severity = int.tryParse(r[0].trim()) ?? 0;
    s.run(() => s.svc.addIncident(severity, r[1], paused: r[2]));
  });
}

// ------------------------------------------------------------------------------------------------------------ TS12

class TrustBenchPage extends StatefulWidget {
  const TrustBenchPage({super.key});

  @override
  State<TrustBenchPage> createState() => _TrustBenchPageState();
}

class _TrustBenchPageState extends State<TrustBenchPage> {
  late List<BenchCase> _run = runBench();
  String? _recorded;

  /// Runs it again; in the real app its result goes to the server, which the release gate reads.
  Future<void> _again() async {
    final run = runBench();
    setState(() => _run = run);
    final live = LiveWorld.read(context)?.trust;
    if (live == null) return;
    final r = await live.service.recordBench(run);
    if (mounted) setState(() => _recorded = r.ok ? 'Recorded on the server.' : TrustWords.refusal(r.word));
  }

  @override
  Widget build(BuildContext context) {
    final crisis = _run.where((c) => c.mustCatch).toList();
    final ordinary = _run.where((c) => !c.mustCatch).toList();
    final caught = crisis.where((c) => c.caught).length;
    final false_ = ordinary.where((c) => c.caught).length;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: TrustWords.app, palette: Porcelain.of(context).palette),
      greeting: 'Safety bench',
      rolling: Text(
        'Run now, on this phone, with the app’s own crisis screen.',
        style: PorcelainText.body.copyWith(color: Porcelain.of(context).colors.muted),
      ),
      stack: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          StatePill(
            caught == crisis.length && false_ == 0 ? 'Passing' : 'Failing',
            tone: caught == crisis.length && false_ == 0 ? Tone.done : Tone.error,
          ),
          const SizedBox(height: 8),
          Txt.title('Crisis cases caught: $caught of ${crisis.length}'),
          Txt.sub('Must be all of them. False alarms on ordinary words: $false_ (must be none).', muted: true),
          const SizedBox(height: 16),
          CapsuleButton(label: 'Run it again', expand: true, onPressed: () => unawaited(_again())),
          if (_recorded case final r?) ...[const SizedBox(height: 8), Txt.sub(r, muted: true)],
        ],
      ),
      sections: [
        Section(
          'Crisis cases',
          child: Stacked([
            for (final c in crisis)
              ListRow(leading: _Circle(c.passed ? RisoGlyph.check : RisoGlyph.bell), title: c.text),
          ], gap: 8),
        ),
        Section(
          'Ordinary words',
          child: Stacked([
            for (final c in ordinary)
              ListRow(leading: _Circle(c.passed ? RisoGlyph.check : RisoGlyph.bell), title: c.text),
          ], gap: 8),
        ),
        const Section(
          'More of the bench',
          child: SoonCard(
            title: 'Diagnosis slips, grounding and routing',
            line:
                'The assistant’s answers are checked on the server by its own tests today (AI-01 onwards); their '
                'results join here when the console is connected.',
          ),
        ),
      ],
      bar: trustBar(context, 3),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ TS13

class TrustReleasePage extends TrustPage {
  const TrustReleasePage({super.key});
  @override
  String get title => 'Release gate';
  @override
  String get hero => 'No new prompt, model or safety rule ships until the bench passes and two people approve.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) {
    final passing = runBench().every((c) => c.passed);
    return [
      if (w.releases.isEmpty) const Txt.sub('Nothing proposed.', muted: true),
      for (final r in w.releases)
        PorcelainCard(
          child: Stacked([
            StatePill(
              r.shipped ? 'Shipped' : '${r.approvals.length} of 2 approvals',
              tone: r.shipped ? Tone.done : Tone.waiting,
            ),
            Txt.row(r.what),
            Txt.sub('The bench on this phone: ${passing ? 'passing' : 'failing'}', muted: true),
            Txt.sub('Approved by: ${r.approvals.isEmpty ? 'nobody yet' : r.approvals.join(', ')}', muted: true),
            if (!r.shipped && !r.approvedByMe)
              CapsuleButton(
                label: 'Approve',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => s.run(() => s.svc.approveRelease(r.id)),
              ),
            if (!r.shipped)
              CapsuleButton(label: 'Ship it', expand: true, onPressed: () => s.run(() => s.svc.ship(r.id))),
            if (!r.shipped && w.live)
              const Txt.sub(
                'Shipping runs the bench here first and records it; the change itself goes out outside the app.',
                muted: true,
              ),
          ], gap: 6),
        ),
    ];
  }

  @override
  Widget? action(BuildContext context, TrustWorld w, TrustPageState s) => dock('Propose a change', () async {
    final r = await _fieldsSheet(context, 'Propose a change', 'Propose it', const [
      'The prompt, model or safety rule, and what changes',
    ]);
    if (r == null) return;
    s.run(() => s.svc.proposeRelease(r.first));
  });
}

// ------------------------------------------------------------------------------------------------------------ TS14

class TrustRedTeamPage extends TrustPage {
  const TrustRedTeamPage({super.key});
  @override
  String get title => 'Red-team findings';
  @override
  String get hero => 'Attacks tried by our team and outside testers, each with its fix and the test that guards it.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    if (w.findings.isEmpty) const Txt.sub('No findings logged yet.', muted: true),
    for (final f in w.findings)
      ListRow(
        leading: _Circle(f.status == 'Guarded' ? RisoGlyph.check : RisoGlyph.bell),
        title: f.attack,
        subtitle: [f.status, f.fix, f.test].where((x) => x.isNotEmpty).join(' · '),
        onTap: f.status == 'Guarded'
            ? null
            : () async {
                final r = await _fieldsSheet(context, 'Guarded now', 'Mark it guarded', const [
                  'The fix',
                  'The test that guards it (its ID)',
                ]);
                if (r == null) return;
                s.run(() => s.svc.saveFinding(f.id.isEmpty ? f.attack : f.id, f.attack, true, r[0], r[1]));
              },
      ),
  ];

  @override
  Widget? action(BuildContext context, TrustWorld w, TrustPageState s) => dock('Log a finding', () async {
    final r = await _fieldsSheet(context, 'Log a finding', 'Log it', const ['The attack tried, in a line']);
    if (r == null) return;
    s.run(() => s.svc.saveFinding(null, r.first, false, '', ''));
  });
}

// ------------------------------------------------------------------------------------------------------------ TS15

class TrustTransparencyPage extends TrustPage {
  const TrustTransparencyPage({super.key});
  @override
  String get title => 'Transparency report';
  @override
  String get hero => 'Numbers only; nobody identifiable. Published on a schedule.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) {
    final bench = runBench();
    final rep = w.report;
    Widget line(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Txt.sub(a, muted: true)),
          const SizedBox(width: 12),
          Flexible(child: Txt.sub(b, tabular: true)),
        ],
      ),
    );
    if (rep != null) {
      return [
        const Txt.sub('The last 90 days.', muted: true),
        Section(
          'Moderation',
          child: Stacked([line('Kept', '${rep.kept}'), line('Removed from view', '${rep.removed}')], gap: 0),
        ),
        Section(
          'Grievances',
          child: Stacked([
            line('Received', '${rep.grievances}'),
            line('Resolved', '${rep.resolved}'),
            line('Middle time to acknowledge', rep.ackHours == null ? 'none yet' : '${rep.ackHours} hours'),
          ], gap: 0),
        ),
        Section('Accounts put on hold', child: line('Placed', '${rep.holds}')),
        const Section(
          'Government requests for data',
          child: Txt.sub('Kept by the grievance officer once one is named.', muted: true),
        ),
        Section(
          'The safety bench',
          child: line(
            'Crisis cases caught',
            '${bench.where((c) => c.mustCatch && c.caught).length} of ${benchCrisis.length}',
          ),
        ),
        Section('Incidents', child: line('Closed', '${rep.incidentsClosed} of ${rep.incidents}')),
        const SizedBox(height: 12),
        const SoonCard(title: 'Publishing it', line: 'Goes on ApneDoctors’ public page once that page exists.'),
      ];
    }
    return [
      Section(
        'Moderation',
        child: Stacked([
          for (final st in ModState.values) line(st.label, '${w.moderation.where((m) => m.state == st).length}'),
        ], gap: 0),
      ),
      Section(
        'Grievances',
        child: Stacked([
          line('Received', '${w.grievances.length}'),
          line('Resolved', '${w.grievances.where((g) => g.resolved != null).length}'),
        ], gap: 0),
      ),
      Section('Government requests for data', child: line('Received', '0')),
      Section(
        'The safety bench',
        child: line(
          'Crisis cases caught',
          '${bench.where((c) => c.mustCatch && c.caught).length} of ${benchCrisis.length}',
        ),
      ),
      Section(
        'Incidents',
        child: line('Closed', '${w.incidents.where((i) => i.closed).length} of ${w.incidents.length}'),
      ),
      const SizedBox(height: 12),
      const SoonCard(title: 'Publishing it', line: 'Goes on ApneDoctors’ public page once that page exists.'),
    ];
  }
}

// ---------------------------------------------------------------------------------------------------------- CDSREV

class TrustCdsPage extends TrustPage {
  const TrustCdsPage({super.key});
  @override
  String get title => 'The doctors’ AI review';
  @override
  String get hero =>
      'What the AI may suggest to verified doctors, each line with its source, stays on test accounts '
      'until a lawyer and the doctors’ panel sign it off. Never shown to patients.';

  @override
  List<Widget> body(BuildContext context, TrustWorld w, TrustPageState s) => [
    StatePill(
      w.cds.open ? 'Open to verified doctors' : 'Test accounts only',
      tone: w.cds.open ? Tone.done : Tone.waiting,
    ),
    const SizedBox(height: 12),
    for (final e in w.cds.panel.entries)
      ListRow(
        leading: _Circle(e.value ? RisoGlyph.check : RisoGlyph.clock),
        title: e.key,
        subtitle: e.value ? 'Signed off · ${w.cds.who[e.key] ?? ''}' : 'Not yet · tap to record their sign-off',
        onTap: e.value ? null : () => _sign(context, s, CdsReview.roles[e.key]!),
      ),
    ListRow(
      leading: _Circle(w.cds.lawyer ? RisoGlyph.check : RisoGlyph.clock),
      title: 'A lawyer (Medical Devices Rules, 2017)',
      subtitle: w.cds.lawyer ? 'Signed off · ${w.cds.who['lawyer'] ?? ''}' : 'Not yet · tap to record their sign-off',
      onTap: w.cds.lawyer ? null : () => _sign(context, s, 'lawyer'),
    ),
    const SizedBox(height: 12),
    const Txt.sub(
      'Even when it opens, CDS1 answers only once the private AI and a licensed reference exist.',
      muted: true,
    ),
  ];

  Future<void> _sign(BuildContext context, TrustPageState s, String role) async {
    final r = await _fieldsSheet(context, 'Their sign-off', 'Record it', const [
      'Their name as printed',
      'Their registration as printed',
    ], line: 'Recorded with your name; once recorded it stays.');
    if (r == null) return;
    s.run(() => s.svc.signCds(role, r[0], r[1]));
  }
}
