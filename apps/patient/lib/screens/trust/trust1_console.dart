// The trust and safety console on the phone (plan "Trust and safety console", deep 16, look 6f; founder, 2026-12-25: no
// laptop or PC). TS1–TS15, NETMOD and CDSREV in trust's graphite. Approvals run on the review functions (live in the
// real app); the safety bench runs the app's own crisis screen here; the rest on the team's sample world in memory.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/pro/pro.dart' show ProKind;
import '../../features/review/review.dart';
import '../../features/trust/trust.dart';
import '../atlas.dart';
import '../kit.dart';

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
  _e('TS5', 'Moderation', (c) => const TrustModerationPage()),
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
    'reason_needed' => 'Write the reason first.',
    'registration_taken' => 'This registration is already verified for someone else.',
    'field_invalid' => 'Fill in both lines.',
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

/// Reads the team's world once a screen opens; one change at a time, then read again.
mixin TrustRead<T extends StatefulWidget> on State<T> {
  final TrustService svc = MemoryTrustService();
  TrustWorld? w;
  String? word;
  bool busy = false;

  Future<void> read() async {
    final got = await svc.world();
    if (mounted) setState(() => w = got);
  }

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
    return DetailScaffold(
      title: widget.title,
      hero: widget.hero == null ? null : Txt.sub(widget.hero!, muted: true),
      sections: [
        refusal(),
        if (world == null) const Skeleton(child: SkeletonBlock(height: 170)) else ...widget.body(context, world, this),
      ],
    );
  }
}

Future<String?> _reasonSheet(BuildContext context, String title, String yes) => showPorcelainSheet<String>(
  context,
  title: title,
  builder: (c) => _Reason(yes: yes),
);

class _Reason extends StatefulWidget {
  const _Reason({required this.yes});
  final String yes;

  @override
  State<_Reason> createState() => _ReasonState();
}

class _ReasonState extends State<_Reason> {
  final _f = TextEditingController();

  @override
  void dispose() {
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.sub('In plain words; it’s kept with your name, and shown to them.', muted: true),
    PzInput(controller: _f, hint: 'The reason', lines: 3),
    CapsuleButton(label: widget.yes, expand: true, onPressed: () => Navigator.of(context).pop(_f.text)),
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
      const SoonCard(
        title: 'Two-factor',
        line: 'Switches on with the team’s first sign-in. Until then the console stays shut.',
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
  final _review = MemoryReviewService();
  List<QueueItem>? _queue;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    unawaited(read());
    unawaited(_review.queue().then((q) => mounted ? setState(() => _queue = q) : null));
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final world = w;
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
      if (world != null && world.holds.any((h) => h.appeal != null && h.lifted == null))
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
              const Section(
                'Sign-ups, visits and orders',
                child: SoonCard(
                  title: 'Live counts',
                  line: 'Read from the server once the console is connected; never a sample number.',
                ),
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
  final _svc = MemoryReviewService();
  List<QueueItem>? _q;

  @override
  void initState() {
    super.initState();
    unawaited(_svc.queue().then((q) => mounted ? setState(() => _q = q) : null));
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
      stack: _q == null ? const Skeleton(child: SkeletonBlock(height: 120)) : null,
      sections: [
        Section(
          '${list.length} waiting',
          child: Stacked([
            for (final x in list)
              ListRow(
                leading: const _Circle(RisoGlyph.idcard),
                title: x.title,
                subtitle: x.kind.label,
                onTap: () => to(context, 'TS2-one'),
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
  final _svc = MemoryReviewService();
  OpenedApplication? _a;
  String? _word;
  Decision? _done;

  @override
  void initState() {
    super.initState();
    unawaited(_svc.open(widget.id).then((r) => mounted ? setState(() => _a = r.$1) : null));
  }

  Future<void> _decide(Decision d) async {
    String? reason;
    if (d != Decision.approve) {
      reason = await _reasonSheet(context, d == Decision.changes ? 'What should they change?' : 'Why not?', 'Send');
      if (reason == null) return;
    }
    final r = await _svc.decide(widget.id, d, reason: reason);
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
        if (a == null) const Skeleton(child: SkeletonBlock(height: 170)),
        if (a != null) ...[
          Section(
            'As they typed it',
            child: Stacked([
              for (final e in a.details.entries) Txt.sub('${e.key.replaceAll('_', ' ')}: ${e.value}'),
            ], gap: 4),
          ),
          Section(
            'Papers',
            child: Stacked([for (final d in a.documents) Txt.sub('${d.doc.label} · ${d.about}')], gap: 4),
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
    for (final o in w.onboarding)
      PorcelainCard(
        child: Stacked([
          Txt.row(o.hospital),
          Txt.sub('${o.done} of ${o.steps.length} done', muted: true),
          for (final e in o.steps.entries)
            ListRow(leading: _Circle(e.value ? RisoGlyph.check : RisoGlyph.clock), title: e.key),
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
              for (final st in [ModState.kept, ModState.askChange, ModState.removed])
                CapsuleButton(
                  label: switch (st) {
                    ModState.kept => 'Keep it',
                    ModState.askChange => 'Ask them to change it',
                    _ => 'Remove it',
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
              if (g.resolved == null)
                CapsuleButton(label: 'Mark resolved', expand: true, onPressed: () => s.run(() => s.svc.resolve(g.id))),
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
    for (final h in w.holds)
      PorcelainCard(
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
          Txt.sub('Why: ${h.why}', muted: true),
          if (h.appeal case final a?) Txt.sub('Their appeal: “$a”'),
          if (h.lifted == null)
            CapsuleButton(
              label: h.firstYes == null ? 'Lift it (first yes)' : 'Lift it (second person)',
              expand: true,
              onPressed: () => s.run(() => s.svc.liftHold(h.id)),
            ),
        ], gap: 6),
      ),
  ];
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
    const Txt.sub('Write it as “Name, registration”.', muted: true),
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
    for (final i in w.incidents)
      PorcelainCard(
        child: Stacked([
          StatePill(i.closed ? 'Closed' : 'Open · severity ${i.severity}', tone: i.closed ? Tone.done : Tone.error),
          Txt.row(i.what),
          Txt.sub('Why: ${i.cause}', muted: true),
          Txt.sub('Fix: ${i.fix}', muted: true),
          Txt.sub('Guarded by test ${i.test}'),
        ], gap: 4),
      ),
  ];
}

// ------------------------------------------------------------------------------------------------------------ TS12

class TrustBenchPage extends StatefulWidget {
  const TrustBenchPage({super.key});

  @override
  State<TrustBenchPage> createState() => _TrustBenchPageState();
}

class _TrustBenchPageState extends State<TrustBenchPage> {
  late List<BenchCase> _run = runBench();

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
          CapsuleButton(label: 'Run it again', expand: true, onPressed: () => setState(() => _run = runBench())),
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
      for (final r in w.releases)
        PorcelainCard(
          child: Stacked([
            StatePill(
              r.shipped ? 'Shipped' : '${r.approvals.length} of 2 approvals',
              tone: r.shipped ? Tone.done : Tone.waiting,
            ),
            Txt.row(r.what),
            Txt.sub('The bench: ${passing ? 'passing' : 'failing'}', muted: true),
            Txt.sub('Approved by: ${r.approvals.isEmpty ? 'nobody yet' : r.approvals.join(', ')}', muted: true),
            if (!r.shipped && !r.approvals.contains(w.me))
              CapsuleButton(
                label: 'Approve',
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => s.run(() => s.svc.approveRelease(r.id)),
              ),
            if (!r.shipped)
              CapsuleButton(label: 'Ship it', expand: true, onPressed: () => s.run(() => s.svc.ship(r.id))),
          ], gap: 6),
        ),
    ];
  }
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
    for (final f in w.findings)
      ListRow(
        leading: _Circle(f.status == 'Guarded' ? RisoGlyph.check : RisoGlyph.bell),
        title: f.attack,
        subtitle: '${f.status} · ${f.fix} · ${f.test}',
      ),
  ];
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
        subtitle: e.value ? 'Signed off' : 'Not yet',
      ),
    ListRow(
      leading: _Circle(w.cds.lawyer ? RisoGlyph.check : RisoGlyph.clock),
      title: 'A lawyer (Medical Devices Rules, 2017)',
      subtitle: w.cds.lawyer ? 'Signed off' : 'Not yet',
    ),
  ];
}
