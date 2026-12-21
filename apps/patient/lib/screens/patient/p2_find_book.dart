// Patient app, part 2: find and book care (plan/deep/03-find-and-book.md; look: porcelain/system/6b). Visits and
// tokens wear sky; payments ink; reports mint; red only for emergencies. Never ranked by who pays; no stars, ever.
import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';
import 'p2_book_live.dart';

const _part = 'Find and book';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// In the real app (a [LiveWorld] with booking), the live screen; in the atlas, the drawn sample.
WidgetBuilder _live(Widget live, Widget drawn) =>
    (c) => LiveWorld.maybeOf(c)?.book != null ? live : drawn;

final List<ScreenEntry> findBookScreens = [
  _e('F1', 'Find care: the map', (c) => const _FindMap()),
  _e('F1-list', 'Find care: the list', _live(const LivePlaces(), const _FindList())),
  _e('F1-list-loading', 'Find care: waits arriving', (c) => const _FindList(loading: true)),
  _e('F3', 'Pick a department', _live(const LiveDepartment(), const _Department())),
  _e('F3-sos', 'This needs help now', (c) => const _NeedsHelpNow()),
  _e('F2', 'The hospital', _live(const LivePlace(), const _Hospital())),
  _e('F10', 'What a package includes', (c) => const _Package()),
  _e('F5', 'Doctor profile', _live(const LiveDoctor(), const _Doctor())),
  _e('F6', 'Who is this visit for?', _live(const LiveWho(), const _Who())),
  _e('F7', 'Confirm and pay', _live(const LiveConfirm(), const _Confirm())),
  _e('X8', 'Payment didn’t go through', (c) => const _PayFailed()),
  _e('F8', 'You’re in: token 14', _live(const LiveYoureIn(), const _YoureIn())),
  _e('F9', 'Book a video consult', (c) => const _Video()),
  _e('F11', 'Book again', (c) => const _BookAgain()),
  _e('F12', 'Change or cancel', (c) => const _ChangeCancel()),
  _e('F13', 'Refund status', (c) => const _Refund()),
  _e('F14', 'Payment history', (c) => const _Payments()),
  _e('F15', 'Insurance: snap your policy', (c) => const _InsuranceSnap()),
  _e('F15-policy', 'Insurance: your policy', (c) => const _Policy()),
];

/// Slots as capsules, one chosen.
class Slots extends StatelessWidget {
  const Slots(this.times, {super.key, this.chosen = 0, this.taken = const {}});

  final List<String> times;
  final int chosen;
  final Set<int> taken;

  @override
  Widget build(BuildContext context) => Wrapped([
    for (final (i, t) in times.indexed)
      taken.contains(i)
          ? Opacity(opacity: .4, child: PzChip(t))
          : PzChip(t, on: i == chosen, kind: PorcelainKind.visit),
  ]);
}

Widget _filters() => const SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  child: Row(
    spacing: 8,
    children: [
      PzChip('Near me', on: true, kind: PorcelainKind.visit),
      PzChip('Open now', on: true, kind: PorcelainKind.visit),
      PzChip('Video'),
      PzChip('Woman doctor'),
      PzChip('Speaks Gujarati'),
    ],
  ),
);

Widget _placeCard(BuildContext context, Place p) => PorcelainCard(
  onTap: () => to(context, 'F2'),
  child: Stacked([
    Row(
      children: [
        Expanded(child: Txt.row(p.name)),
        Txt.label(p.distance, muted: true, tabular: true),
      ],
    ),
    Row(
      children: [
        const LiveDot(),
        const SizedBox(width: 8),
        Expanded(child: Txt.sub('Wait now ${p.wait} · ${p.doctorsIn} doctors in', muted: true)),
      ],
    ),
    Txt.label('${p.open} · ${p.area}', muted: true),
  ], gap: 6),
);

// ------------------------------------------------------------------------------------------------------------- find

class _FindMap extends StatelessWidget {
  const _FindMap();

  @override
  Widget build(BuildContext context) => MapScaffold(
    pins: const [
      MapPin(.5, .55, me: true),
      MapPin(.3, .32, label: '25–40 min'),
      MapPin(.72, .28, label: '10–20 min'),
      MapPin(.62, .7, label: '5–15 min'),
      MapPin(.18, .68, label: '40–55 min'),
    ],
    top: Stacked([
      FieldCapsule(label: 'A doctor, a hospital, a kind of care', onTap: () => to(context, 'F3')),
      _filters(),
    ], gap: 10),
    cards: [
      for (final p in Sample.places.take(2)) _placeCard(context, p),
      CapsuleButton(label: 'List', tone: CapsuleTone.white, onPressed: () => to(context, 'F1-list')),
    ],
  );
}

class _FindList extends StatelessWidget {
  const _FindList({this.loading = false});

  /// A new area: the places and their waits come from the network, so each card waits as its own skeleton while the
  /// filters already work (EN's rule: the only waiting is a skeleton where something new arrives).
  final bool loading;

  static final _order = [Sample.places[3], Sample.places[1], Sample.places[0], Sample.places[2]];

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Care near you',
    topRight: CapsuleButton(label: 'Map', icon: RisoGlyph.pin, tone: CapsuleTone.white, onPressed: () => back(context)),
    children: [
      _filters(),
      const SizedBox(height: 10),
      const Pick<int>(options: [(0, 'Shortest wait'), (1, 'Nearest')], initial: 0),
      const SizedBox(height: 14),
      if (loading)
        SampleArrival(
          at: [for (var i = 0; i < _order.length; i++) Duration(milliseconds: 1800 + 130 * i)],
          builder: (context, n) => Column(
            children: [
              for (var i = 0; i < _order.length; i++) ...[
                Arriving(
                  ready: i < n,
                  skeleton: _PlaceSkeleton(seed: i),
                  child: _placeCard(context, _order[i]),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        )
      else
        for (final p in _order) ...[_placeCard(context, p), const SizedBox(height: 12)],
      const Txt.caption(
        'Sorted by wait and distance only. Never by who pays us. Distance is worked out on your phone.',
      ),
    ],
  );
}

/// A place card still to come: the same card, its name, distance, wait and hours as blocks.
class _PlaceSkeleton extends StatelessWidget {
  const _PlaceSkeleton({required this.seed});

  final int seed;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: seed == 0 ? 'Finding care near you' : null,
      child: Stacked([
        Row(
          children: [
            Expanded(
              child: SkeletonLine(style: PorcelainText.row, widthFactor: const [.66, .52, .74, .58][seed % 4]),
            ),
            const SizedBox(width: 24),
            const SizedBox(width: 44, child: SkeletonLine(style: PorcelainText.label)),
          ],
        ),
        Row(
          children: [
            const SkeletonBlock.circle(8),
            const SizedBox(width: 8),
            Expanded(
              child: SkeletonLine(style: PorcelainText.sub, widthFactor: const [.78, .7, .84, .64][seed % 4]),
            ),
          ],
        ),
        SkeletonLine(style: PorcelainText.label, widthFactor: const [.5, .42, .56, .46][seed % 4]),
      ], gap: 6),
    ),
  );
}

class _Department extends StatelessWidget {
  const _Department();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'What’s it about?',
    line: 'In your own words. It finds the kind of doctor; it isn’t a diagnosis.',
    action: dock('See skin doctors near you', () => to(context, 'F1-list')),
    footer: TextLink(label: 'Not sure? Start with general medicine', onPressed: () => to(context, 'F1-list')),
    body: Stacked([
      const PzInput(
        hint: 'Like “eye”, “skin”, “child has fever”',
        initial: 'itchy patches on my arm',
        icon: RisoGlyph.search,
      ),
      PorcelainCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconCircle(glyph: RisoGlyph.care, kind: PorcelainKind.visit),
            const SizedBox(width: 14),
            const Expanded(
              child: Stacked([
                Txt.row('Skin and hair'),
                Txt.sub('For skin, hair and nails. You said “itchy patches”.', muted: true),
                Txt.label('9 skin doctors in today near you'),
              ], gap: 4),
            ),
          ],
        ),
      ),
      Section(
        'Or pick one',
        child: Wrapped([
          for (final k in const [
            'General medicine',
            'Children',
            'Women’s health',
            'Eyes',
            'Bones and joints',
            'Ear, nose, throat',
            'Teeth',
            'Mind',
          ])
            PzChip(k, kind: PorcelainKind.visit),
        ]),
      ),
      SosStrip(onTap: () => to(context, 'F3-sos')),
    ]),
  );
}

class _NeedsHelpNow extends StatelessWidget {
  const _NeedsHelpNow();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      ground: c.sosSoft,
      hero: ACircle(
        ring: c.sos,
        child: RisoIcon(RisoGlyph.phone, size: 56, color: c.sos),
      ),
      title: 'This needs help now',
      line: 'You wrote “chest pain, can’t breathe”. Call an ambulance first. A doctor can be found after.',
      onClose: () => back(context),
      actions: [
        CapsuleButton(label: 'Call 108, ambulance', tone: CapsuleTone.sos, large: true, expand: true, onPressed: () {}),
        CapsuleButton(
          label: 'Call 112, emergency',
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () {},
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------- hospital and doctor

class _Hospital extends StatelessWidget {
  const _Hospital();

  @override
  Widget build(BuildContext context) {
    final p = Sample.places.first;
    return DetailScaffold(
      title: p.name,
      onBack: () => back(context),
      topRight: CapsuleButton(label: 'Directions', icon: RisoGlyph.pin, tone: CapsuleTone.white, onPressed: () {}),
      hero: Stacked([
        Row(
          children: [
            const LiveDot(),
            const SizedBox(width: 8),
            Expanded(child: Txt.sub('${p.open} · ${p.area} · ${p.distance}')),
          ],
        ),
        const Txt.label('Verified facility · HFR IN2410000123', muted: true),
        const Wrapped([PzChip('Lab on site'), PzChip('Pharmacy'), PzChip('X-ray'), PzChip('Wheelchair access')]),
      ], gap: 8),
      sections: [
        Section(
          'Doctors in today, shortest wait first',
          child: ListCard(
            children: [
              for (final (d, wait) in [
                (Sample.doctors[1], 'about 10–20 min'),
                (Sample.doctors[0], 'about 20–35 min'),
                (Sample.doctors[4], 'about 25–40 min'),
              ])
                personRow(
                  d.name,
                  sub: '${d.kind} · $wait · ${d.fee}',
                  kind: PorcelainKind.visit,
                  live: true,
                  onTap: () => to(context, 'F5'),
                ),
            ],
          ),
        ),
        Section(
          'Packages',
          child: ListCard(
            children: [
              kindRow(
                'Full body check-up',
                sub: '₹2,400 · 4 hours',
                glyph: RisoGlyph.tube,
                kind: PorcelainKind.report,
                onTap: () => to(context, 'F10'),
              ),
              kindRow(
                'Cataract operation',
                sub: '₹28,000 · 1 day',
                glyph: RisoGlyph.care,
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'F10'),
              ),
            ],
          ),
        ),
        const Txt.caption('No stars or reviews. Waits come from today’s real queue.'),
      ],
    );
  }
}

class _Package extends StatelessWidget {
  const _Package();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget list(String title, List<String> items, bool inn) => Expanded(
      child: PorcelainCard(
        child: Stacked([
          Txt.row(title),
          for (final i in items)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RisoIcon(inn ? RisoGlyph.check : RisoGlyph.close, size: 18, color: inn ? c.mintDeep : c.muted),
                const SizedBox(width: 8),
                Expanded(child: Txt.label(i, muted: !inn)),
              ],
            ),
        ], gap: 8),
      ),
    );
    return DetailScaffold(
      title: 'Cataract operation',
      onBack: () => back(context),
      action: dock('Ask Shalby about a date', () => to(context, 'F5')),
      hero: const Stacked([
        Txt.title('₹28,000'),
        Txt.sub('Shalby Hospital · 1 day · twin-sharing room', muted: true),
      ], gap: 4),
      sections: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            list('What’s in', const ['The operation', 'The lens', 'Day care', 'One check after'], true),
            const SizedBox(width: 12),
            list('What’s out', const ['Medicines to take home', 'A private room', 'Glasses'], false),
          ],
        ),
        Section(
          'Against your insurance',
          child: ListCard(
            indent: 16,
            children: const [
              ListRow(
                title: 'Room limit',
                subtitle: '1% of sum insured a day: ₹5,000. This room: ₹3,000.',
                chevron: false,
              ),
              ListRow(title: 'Co-pay', subtitle: 'None in your policy', chevron: false),
              ListRow(title: 'Waiting period', subtitle: 'Cataract: 2 years. Yours ended March 2026.', chevron: false),
            ],
          ),
        ),
        const Txt.caption('From your Star Health policy schedule. Your insurer decides what it pays.'),
      ],
    );
  }
}

class _Doctor extends StatelessWidget {
  const _Doctor();

  @override
  Widget build(BuildContext context) {
    final d = Sample.doctors[1];
    return DetailScaffold(
      title: d.name,
      onBack: () => back(context),
      action: dock('Next free: today 11:40, token 9', () => to(context, 'F6')),
      hero: Stacked([
        Row(
          children: [
            const Initial('Rahul', kind: PorcelainKind.visit, size: 64),
            const SizedBox(width: 14),
            Expanded(
              child: Stacked([
                Txt.row('${d.kind} · ${d.years}'),
                const Txt.sub('MBBS, MD (Dermatology)', muted: true),
              ], gap: 4),
            ),
          ],
        ),
        Txt.label('${d.council} · checked', muted: true),
        TextLink(label: 'See it on the Indian Medical Register', onPressed: () {}),
        const Wrapped([PzChip('English'), PzChip('Hindi'), PzChip('Gujarati')]),
      ], gap: 10),
      sections: [
        Section(
          'Today at ${d.place}',
          child: ListCard(
            indent: 16,
            children: [
              ListRow(title: 'Fee ${d.fee}, paid at the desk', subtitle: 'Follow-ups free for 7 days', chevron: false),
              const ListRow(
                title: 'Room 3, first floor',
                subtitle: 'Now seeing token 6 · about 10–20 min',
                live: true,
                chevron: false,
              ),
            ],
          ),
        ),
        const Section(
          'Tokens',
          child: Stacked([
            Pick<int>(options: [(0, 'Today'), (1, 'Wed 9'), (2, 'Thu 10'), (3, 'Fri 11')], initial: 0),
            Slots(['9 · 11:40', '10 · 11:50', '11 · 12:00', '12 · 12:10', '14 · 12:30', '15 · 4:10'], taken: {1, 2}),
          ], gap: 12),
        ),
        const Txt.caption(
          'No stars. A rating can’t tell you if a doctor is right for you; their registration and wait can.',
        ),
      ],
    );
  }
}

class _Who extends StatelessWidget {
  const _Who();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Who is this visit for?',
    action: dock('Continue', () => to(context, 'F7')),
    body: Stacked([
      for (final (name, sub, on) in const [
        ('You', 'Priya, 22', true),
        ('Ba', 'Kamla Sharma, 74 · you manage her visits', false),
        ('Rohan', '16 · he can book for himself too', false),
      ])
        PorcelainCard(
          onTap: () {},
          child: Row(
            children: [
              Initial(name == 'You' ? Sample.me : name, size: 44),
              const SizedBox(width: 14),
              Expanded(child: Stacked([Txt.row(name), Txt.sub(sub, muted: true)], gap: 2)),
              if (on) const RisoIcon(RisoGlyph.check, size: 22),
            ],
          ),
        ),
      CapsuleButton(label: 'Add a family member', icon: RisoGlyph.plus, tone: CapsuleTone.white, onPressed: () {}),
      const InfoCard(
        title: 'For a teen',
        lines: [
          'A grown-up can come along. A doctor may ask for a parent for some visits. A private visit stays private.',
        ],
      ),
    ]),
  );
}

class _Confirm extends StatelessWidget {
  const _Confirm();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Confirm',
    onBack: () => back(context),
    action: dock2('Pay ₹300 with fingerprint', () => to(context, 'F8'), 'Pay at the desk', () => to(context, 'F8')),
    hero: Row(
      children: [
        const IconCircle(glyph: RisoGlyph.ticket, kind: PorcelainKind.visit),
        const SizedBox(width: 14),
        const Expanded(
          child: Stacked([
            Txt.row('Dr Rahul Desai · token 9'),
            Txt.sub('Today 11:40 · Sterling Hospital · be there by 11:25', muted: true),
          ], gap: 4),
        ),
      ],
    ),
    sections: [
      Section(
        'What it costs',
        child: PorcelainCard(
          child: Stacked([
            const Line2('Dr Desai’s fee', '₹700'),
            const Line2('Booking fee', '₹0'),
            const Line2('Your Plus benefit', '−₹100'),
            const Line2('OPD cover, Star Health', '−₹300'),
            Container(height: 1, color: Porcelain.of(context).colors.hairline),
            const Line2('You pay', '₹300', bold: true),
          ], gap: 10),
        ),
      ),
      const Txt.caption('Cancel before 10:40 for a full refund. UPI asks for your PIN in its own app.'),
    ],
  );
}

class _PayFailed extends StatelessWidget {
  const _PayFailed();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Payment didn’t go through',
    onBack: () => back(context),
    action: dock('Try again', () => to(context, 'F8')),
    hero: const Stacked([
      StatePill('The UPI app timed out', tone: Tone.error),
      Txt.sub('No money left your account. If your bank shows a charge, it comes back by itself.'),
      StatePill('Token 9 held for you · 9:12', tone: Tone.waiting),
    ], gap: 10),
    sections: [
      ListCard(
        children: [
          kindRow('Try another UPI app', glyph: RisoGlyph.phone, kind: PorcelainKind.later, onTap: () {}),
          kindRow(
            'Pay at the desk instead',
            glyph: RisoGlyph.ticket,
            kind: PorcelainKind.visit,
            onTap: () => to(context, 'F8'),
          ),
        ],
      ),
      const Txt.caption('You’re never charged twice: one order, taken once.'),
    ],
  );
}

class _YoureIn extends StatelessWidget {
  const _YoureIn();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: Container(
        width: 220,
        padding: const EdgeInsets.symmetric(vertical: 22),
        decoration: BoxDecoration(color: c.sky, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
        child: Column(
          children: [
            Txt.label('TOKEN', color: c.skyDeep, bold: true),
            Txt.display('14', color: c.skyDeep, tabular: true),
            Txt.label('Dr Mehta · 10:45', color: c.skyDeep),
          ],
        ),
      ),
      title: 'You’re in',
      line: 'Leave by 10:20. Your place in line goes live on the day.',
      onClose: () => to(context, 'TODAY'),
      actions: [dock2('Add to calendar', () {}, 'Directions', () {})],
    );
  }
}

class _Video extends StatelessWidget {
  const _Video();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'A video visit',
    line: 'Dr Neha Patel, children · ₹600',
    action: dock('Book 5:20 pm', () => to(context, 'F7')),
    body: Stacked([
      PorcelainCard(
        child: Stacked([
          const Txt.row('Your connection'),
          for (final t in const ['Camera works', 'Microphone works', 'Fast enough for video'])
            Row(
              children: [
                const RisoIcon(RisoGlyph.check, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Txt.sub(t)),
              ],
            ),
        ], gap: 8),
      ),
      const Section('Today', child: Slots(['4:40', '5:00', '5:20', '5:40', '6:00'], chosen: 2)),
      const Txt.caption('Nothing is recorded. The doctor checks who you are when the call starts.'),
    ]),
  );
}

class _BookAgain extends StatelessWidget {
  const _BookAgain();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Book Dr Mehta again',
    behind: const _FindList(),
    child: Stacked([
      const Row(children: [StatePill('Free until 14 Dec', tone: Tone.done)]),
      const Txt.sub('A follow-up within her window costs nothing.', muted: true),
      const Slots(['Thu 10:30', 'Thu 10:45', 'Fri 9:15', 'Sat 11:00']),
      CapsuleButton(label: 'Book Thursday 10:30', large: true, expand: true, onPressed: () => to(context, 'F8')),
    ]),
  );
}

class _ChangeCancel extends StatelessWidget {
  const _ChangeCancel();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SheetScreen(
      title: 'Token 14 with Dr Mehta',
      behind: const _FindList(),
      child: Stacked([
        const Pick<int>(options: [(0, 'Move'), (1, 'Cancel')], initial: 1),
        PorcelainCard(
          color: c.mint,
          child: Txt.sub('₹300 back to your UPI in about 1 day.', color: c.mintDeep),
        ),
        const Txt.sub('Or move it: Thu 10:45, Fri 9:15 and Sat 11:00 are free.', muted: true),
        CapsuleButton(label: 'Cancel visit', large: true, expand: true, onPressed: () => to(context, 'F13')),
        CapsuleButton(
          label: 'Keep it',
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => back(context),
        ),
      ]),
    );
  }
}

class _Refund extends StatelessWidget {
  const _Refund();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your refund',
    onBack: () => back(context),
    hero: const Stacked([
      Txt.title('₹300'),
      Txt.sub('For token 14 with Dr Mehta, cancelled today', muted: true),
    ], gap: 4),
    sections: [
      const PorcelainCard(
        child: StatusLine(
          steps: [
            ('Started', 'Today 9:40'),
            ('Sent to your bank', 'Today 9:41'),
            ('In your account', 'Expected tomorrow'),
          ],
          current: 2,
        ),
      ),
      const Section('Reference your bank can trace', child: ReadField('UTR', '432918765012')),
      TextLink(label: 'Past tomorrow? Talk to a person', onPressed: () {}),
    ],
  );
}

class _Payments extends StatelessWidget {
  const _Payments();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Payments',
    onBack: () => back(context),
    topRight: CapsuleButton(label: 'Export', tone: CapsuleTone.white, onPressed: () {}),
    sections: [
      Section(
        'You',
        child: ListCard(
          children: [
            kindRow(
              'Dr Mehta · 12 March',
              sub: '₹500 · invoice',
              glyph: RisoGlyph.ticket,
              kind: PorcelainKind.visit,
              onTap: () {},
            ),
            kindRow(
              'Blood test · 14 March',
              sub: '₹850 · invoice · may count under 80D',
              glyph: RisoGlyph.tube,
              kind: PorcelainKind.report,
              onTap: () {},
            ),
          ],
        ),
      ),
      Section(
        'Ba',
        child: ListCard(
          children: [
            kindRow(
              'Dr Iyer · 2 March',
              sub: '₹900 · invoice · may count under 80D',
              glyph: RisoGlyph.ticket,
              kind: PorcelainKind.visit,
              onTap: () {},
            ),
          ],
        ),
      ),
      const Txt.caption('“May count under 80D” is a tag, not tax advice. Check with your tax adviser.'),
    ],
  );
}

class _InsuranceSnap extends StatelessWidget {
  const _InsuranceSnap();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Your policy card, or the first page of the schedule',
    found: 'This is an insurance card. Continue?',
    locked: true,
    subject: CameraSubject.bill,
    bottom: dock2('Continue', () => to(context, 'F15-policy'), 'Choose a PDF instead', () {}),
  );
}

class _Policy extends StatelessWidget {
  const _Policy();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your policy',
    onBack: () => back(context),
    action: dock('These are right', () => back(context)),
    hero: const Stacked([
      Txt.title('Star Health · Family floater'),
      Txt.sub('Policy 11240098765 · TPA: in-house', muted: true),
      Line2('Sum insured', '₹5,00,000'),
      Line2('Valid till', '31 Mar 2027'),
    ], gap: 6),
    sections: [
      const Section(
        'Who’s covered',
        child: Wrapped([PzChip('Priya'), PzChip('Mumma'), PzChip('Papa'), PzChip('Rohan')]),
      ),
      const Section(
        'From the schedule',
        child: Stacked([
          ReadField('Room limit', '1% of sum insured a day', source: 'schedule, page 2'),
          ReadField('Co-pay', 'None', source: 'schedule, page 2'),
          ReadField('OPD cover', '₹3,000 a year', unsure: true, source: 'page 3, faint: check this'),
        ], gap: 10),
      ),
    ],
  );
}
