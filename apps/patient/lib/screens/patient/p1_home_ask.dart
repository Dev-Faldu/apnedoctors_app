// Patient app, part 1: home and Ask (plan/deep/02-home-and-ask.md; how each looks: porcelain/system/6a). Today is the
// daily brief: ranked cards in the floating stack, each with why it's there; Ask is the white orb that plans, asks for a
// yes, and does. Sample people until the engine is wired.
import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';

const _part = 'Home and Ask';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> homeAskScreens = [
  _e('TODAY', 'Today: your daily brief', (c) => const TodayHome()),
  _e('TODAY-arriving', 'Today: something new arriving', (c) => const TodayHome(arriving: true)),
  _e('BAR', 'The bar, something waiting', (c) => const TodayHome(waiting: 2)),
  _e(
    'NIGHT',
    'Today at night',
    (c) => const PorcelainScope(
      mode: PorcelainMode.night,
      child: TodayHome(mode: TodayMode.night),
    ),
  ),
  _e('W6', 'Simple home', (c) => const _SimpleHome()),
  _e('DID', 'What I did for you', (c) => const _DidForYou()),
  _e('APPROVE', 'Approve', (c) => const _Approve()),
  _e('T3', 'Updates', (c) => const _Updates()),
  _e('T4', 'Search', (c) => const _Search()),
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
  });

  final TodayMode mode;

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
  var _taken = false;

  Widget _report(BuildContext context, {bool fresh = false}) => kindRow(
    'Your blood test is in',
    sub: '6 values, as the lab printed them',
    glyph: RisoGlyph.tube,
    kind: PorcelainKind.report,
    trailing: fresh ? const NewDot() : null,
    onTap: () => to(context, 'R4'),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final night = widget.mode == TodayMode.night;
    final first = widget.mode == TodayMode.firstTime;
    return PorcelainHomeScaffold(
      topLeft: RotatingPill(
        onTap: (i) => to(context, i == 1 ? 'T4' : 'T3'),
        faces: [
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
                  const Txt.sub('Search everything', muted: true),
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
            Pressable(onTap: () => to(context, 'YOU'), semanticLabel: 'You', child: const Initial(Sample.me, size: 44)),
          ],
        ),
      ),
      dateLine: Row(
        children: [
          RisoIcon(night ? RisoGlyph.moon : RisoGlyph.today, size: 18),
          const SizedBox(width: 7),
          const Txt.label(Sample.today, muted: true),
        ],
      ),
      greeting: night ? 'Still up, ${Sample.me}?' : (first ? 'Welcome, ${Sample.me}' : 'Good morning, ${Sample.me}'),
      rolling: RollingText(
        style: PorcelainText.body.copyWith(color: c.muted, height: 22 / 16),
        lines: night
            ? [('Only what matters tonight.', c.lilacPrint)]
            : first
            ? [('Three useful things to start.', c.peachPrint), ('Each one from what you told us.', c.skyPrint)]
            : [('4 things today. Swipe through them.', c.peachPrint), ('Ba took her 9:00 tablets.', c.blushPrint)],
      ),
      stack: FloatStack(
        key: widget.stackKey,
        cards: first ? _firstCards(context) : (night ? _nightCards(context) : _briefCards(context, c)),
      ),
      sections: [
        if (!night && !first)
          Section(
            'Later today',
            child: ListCard(
              children: [
                kindRow(
                  'Dr Mehta, token 14',
                  sub: 'Live: 4 ahead, leave by 10:20',
                  glyph: RisoGlyph.ticket,
                  kind: PorcelainKind.visit,
                  live: true,
                  onTap: () => to(context, 'V6'),
                ),
                if (widget.arriving)
                  SampleArrival(
                    at: const [Duration(milliseconds: 2400)],
                    builder: (context, n) => Arriving(
                      ready: n > 0,
                      skeleton: const Skeleton(label: 'Your blood test is coming in', child: SkeletonRow(seed: 1)),
                      child: _report(context, fresh: true),
                    ),
                  )
                else
                  _report(context),
                kindRow(
                  'Ba took her 9:00 tablets',
                  sub: 'Fam, 8 minutes ago',
                  glyph: RisoGlyph.fam,
                  kind: PorcelainKind.fam,
                  onTap: () => to(context, 'FAMHOME'),
                ),
              ],
            ),
          ),
        if (!night && !first)
          Section(
            'Handled for you today',
            child: ListCard(
              children: [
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
        if (!night)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Drift(
                  phase: .3,
                  child: PastelTile(
                    label: 'Her space',
                    body: 'Day 13. Yours only.',
                    palette: PorcelainRole.her.palette(c),
                    onTap: () => to(context, 'H1'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Drift(
                  phase: .7,
                  child: PastelTile(
                    label: 'ApneMind',
                    body: 'Coming soon. Help now: 14416',
                    palette: PorcelainRole.mind.palette(c),
                    onTap: () => to(context, 'MN1'),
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
        waiting: widget.waiting,
        enterDelay: widget.barDelay ?? const Duration(milliseconds: 500),
        onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }

  List<Widget> _briefCards(BuildContext context, PorcelainColors c) => [
    _BriefCard(
      kind: PorcelainKind.now,
      pill: 'Now',
      when: '9:00, after breakfast',
      title: 'Your morning dose',
      line: '1 capsule, as Dr Mehta wrote',
      index: 0,
      total: 4,
      why: 'Dr Mehta’s plan from 12 March has a morning dose at breakfast, and you have breakfast at 8:00.',
      actions: _taken
          ? TakenPill(label: 'Taken at 9:02', onUndo: () => setState(() => _taken = false))
          : Row(
              children: [
                Expanded(
                  child: CapsuleButton(
                    label: 'Mark as taken',
                    icon: RisoGlyph.check,
                    expand: true,
                    onPressed: () => setState(() => _taken = true),
                  ),
                ),
                const SizedBox(width: 10),
                CapsuleButton(label: 'Later', icon: RisoGlyph.clock, tone: CapsuleTone.white, onPressed: () {}),
              ],
            ),
    ),
    _BriefCard(
      kind: PorcelainKind.visit,
      pill: 'Leave by 10:20',
      when: 'Token 14 at 10:45',
      title: 'Leave by 10:20 for Dr Mehta',
      line: '4 ahead of you at Shalby, about 25 minutes by road',
      index: 1,
      total: 4,
      why: 'You booked token 14 for today. The queue and the road both moved in the last few minutes.',
      actions: CapsuleButton(label: 'Your place in line', onPressed: () => to(context, 'V6')),
    ),
    _BriefCard(
      kind: PorcelainKind.report,
      pill: 'New',
      when: 'Neuberg Supratech',
      title: 'Your blood test is in',
      line: '6 values, with the lab’s own ranges. Dr Mehta has it too.',
      index: 2,
      total: 4,
      why: 'Dr Mehta asked for it on 12 March and the lab released it at 8:40.',
      actions: CapsuleButton(label: 'Open it', onPressed: () => to(context, 'R4')),
    ),
    _BriefCard(
      kind: PorcelainKind.fam,
      pill: 'Fam',
      when: '8 minutes ago',
      title: 'Ba took her 9:00 tablets',
      line: 'All three, marked on her phone',
      index: 3,
      total: 4,
      why: 'Ba shares her medicines today with you.',
      actions: CapsuleButton(label: 'Ba’s day', tone: CapsuleTone.white, onPressed: () => to(context, 'MEMBER')),
    ),
  ];

  List<Widget> _firstCards(BuildContext context) => [
    _BriefCard(
      kind: PorcelainKind.fam,
      pill: 'Fam',
      when: 'From your card',
      title: 'Add Mumma to your fam',
      line: 'So she can see what you choose to share.',
      index: 0,
      total: 3,
      why: 'You picked Mumma as who to call.',
      actions: CapsuleButton(label: 'Add her', onPressed: () => to(context, 'ADDFAM')),
    ),
    _BriefCard(
      kind: PorcelainKind.now,
      pill: 'Refill',
      when: '6 days left',
      title: 'Set a refill for Amoxicillin 500',
      line: 'Your strip runs out on Monday.',
      index: 1,
      total: 3,
      why: 'A strip you snapped has 6 days of doses left, by your doctor’s plan.',
      actions: CapsuleButton(label: 'Set it', onPressed: () => to(context, 'MD11')),
    ),
    _BriefCard(
      kind: PorcelainKind.report,
      pill: 'Test',
      when: 'You mentioned it',
      title: 'Book the blood test you mentioned',
      line: 'Labs near you that come home.',
      index: 2,
      total: 3,
      why: 'You said “my doctor asked for a blood test”. We never pick a test for you.',
      actions: CapsuleButton(label: 'Find a lab', onPressed: () => to(context, 'M6')),
    ),
  ];

  List<Widget> _nightCards(BuildContext context) => [
    _BriefCard(
      kind: PorcelainKind.now,
      pill: 'Tonight',
      when: '10:30, after dinner',
      title: 'Your night dose',
      line: '1 capsule, as Dr Mehta wrote',
      index: 0,
      total: 2,
      why: 'Your night dose is the last thing on today’s arc.',
      actions: CapsuleButton(label: 'Mark as taken', icon: RisoGlyph.check, onPressed: () {}),
    ),
    _BriefCard(
      kind: PorcelainKind.visit,
      pill: 'Early',
      when: 'Tomorrow, 8:15',
      title: 'Token 2 with Dr Desai',
      line: 'Leave by 7:50. We’ll check the road in the morning.',
      index: 1,
      total: 2,
      why: 'An early token tomorrow is shown at night so you can plan your sleep.',
      actions: CapsuleButton(label: 'See it', tone: CapsuleTone.white, onPressed: () => to(context, 'V6')),
    ),
  ];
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
  });

  final PorcelainKind kind;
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
                  KindPill(label: pill, palette: kind.palette(c), now: kind == PorcelainKind.now),
                  Txt.label(when, muted: true),
                ],
              ),
            ),
            StackCount(index: index, total: total),
          ],
        ),
        const SizedBox(height: 6),
        Txt.title(title),
        Txt.sub(line, muted: true),
        const SizedBox(height: 16),
        actions,
        WhyLink(why),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------- simple home

class _SimpleHome extends StatelessWidget {
  const _SimpleHome();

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

class _Updates extends StatelessWidget {
  const _Updates();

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

class _Search extends StatelessWidget {
  const _Search();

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
