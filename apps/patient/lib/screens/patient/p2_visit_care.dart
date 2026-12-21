// Patient app, part 2: the visit day and the Care tab (plan/deep/04-visit-day-and-care.md; look: porcelain/system/6b).
// Every medicine and dose comes from the doctor; the app writes down, phrases and sends, and never adds advice.
import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';
import 'p2_book_live.dart' show LiveCare, LiveMove, LiveNextMorning, LivePlan, LiveVisitDay;
import 'p2_find_book.dart' show Slots;

const _part = 'The visit day and Care';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// In the real app (a LiveWorld that books), the screen on the live services; in the atlas, the drawn one.
WidgetBuilder _live(Widget live, Widget drawn) =>
    (c) => LiveWorld.maybeOf(c)?.book != null ? live : drawn;

final List<ScreenEntry> visitCareScreens = [
  _e('V1', 'On the way', (c) => const _OnTheWay()),
  _e('V2', 'You’re at the hospital', (c) => const _Arrived()),
  _e('V3', 'Scan in at the desk', (c) => const _ScanIn()),
  _e('V3-done', 'Checked in', (c) => const _CheckedIn()),
  _e('X7', 'Wrong QR code', (c) => const _WrongQr()),
  _e('V5', 'The hospital asks to see your history', (c) => const _ShareHistory()),
  _e('PVQ', 'Pre-visit questions', (c) => const _PreVisit()),
  _e('DESK', 'Show this to the desk now', (c) => const _Desk()),
  _e('SUM', 'What the doctor will see', (c) => const _Summary()),
  _e('V6', 'Your place, live', _live(const LiveVisitDay(), const _Place())),
  _e('X4', 'You’re running late', (c) => const _RunningLate()),
  _e('X5', 'The doctor is running late', (c) => const _DoctorLate()),
  _e('X6', 'Missed your turn', (c) => const _Missed()),
  _e('V10', 'It’s your turn', (c) => const _YourTurn()),
  _e('LQ', 'The queue on your lock screen', (c) => const _LockQueue()),
  _e('V11', 'You’re with the doctor', (c) => const _InRoom()),
  _e('SCRIBE', 'Scribe consent', (c) => const _Scribe()),
  _e('V12', 'Your plan, arriving live', (c) => const _PlanArriving()),
  _e('V13', 'Here’s your plan', _live(const LivePlan(), const _Plan())),
  _e('EXPLAIN', 'Explain my plan', (c) => const _Explain()),
  _e('V14', 'Medicines onto your day', (c) => const _OntoArc()),
  _e('V15', 'Get your medicines', (c) => const _GetMedicines()),
  _e('M4', 'The pharmacy asks to swap', (c) => const _Swap()),
  _e('PICKUP', 'Ready to pick up', (c) => const _Pickup()),
  _e('W9', 'Delivery on your lock screen', (c) => const _Delivery()),
  _e('V16', 'The blood test', (c) => const _BloodTest()),
  _e('V18a', 'One bill for today', (c) => const _Bill()),
  _e('V18b', 'Rate your visit', (c) => const _Rate()),
  _e('V19', 'Referral', (c) => const _Referral()),
  _e('V20', 'All done, go rest', (c) => const _AllDone()),
  _e('V21', 'Next morning', _live(const LiveNextMorning(), const _NextMorning())),
  _e('CARE', 'Care', _live(const LiveCare(), const _CareHome())),
  _e('MSG', 'Messages with your doctor', (c) => const _Messages()),
  _e('READY', 'Getting ready for the follow-up', (c) => const _Ready()),
  _e('THREAD', 'A past visit, as a thread', (c) => const _Thread()),
  _e('VWAIT', 'Video waiting room', (c) => const _VideoWait()),
  _e('VCALL', 'In the video call', (c) => const _VideoCall()),
  _e('MOVE', 'Move a visit', _live(const LiveMove(), const _Move())),
];

/// The day's tokens as beads: seen ink, now live, yours sky and ringed, still to come hairline.
class QueueBeads extends StatelessWidget {
  const QueueBeads({super.key, this.total = 18, this.seen = 9, this.mine = 13});

  final int total;
  final int seen;
  final int mine;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      label: 'Token ${seen + 1} is with the doctor. Yours is $mine. ${mine - seen - 1} ahead of you.',
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 1; i <= total; i++)
            Container(
              width: i == mine ? 18 : 12,
              height: i == mine ? 18 : 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= seen
                    ? c.ink
                    : i == seen + 1
                    ? c.live
                    : i == mine
                    ? c.sky
                    : c.hairline,
                border: i == mine ? Border.all(color: c.skyDeep, width: 2) : null,
              ),
            ),
        ],
      ),
    );
  }
}

Widget _lockScreen(BuildContext context, List<Widget> cards) {
  final c = Porcelain.of(context).colors;
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: c.mindNight, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
    child: Stacked([
      Txt.display('10:12', color: c.inkOn, center: true, tabular: true),
      Txt.label('Tuesday 8 December', color: c.inkOn, center: true),
      ...cards,
    ], gap: 10),
  );
}

// ------------------------------------------------------------------------------------------------- getting there

class _OnTheWay extends StatelessWidget {
  const _OnTheWay();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Leave by 10:20',
    action: dock2('Directions', () {}, 'I’m running late', () => to(context, 'X4')),
    children: [
      PorcelainCard(
        hero: true,
        child: Stacked([
          const Row(
            children: [
              LiveDot(),
              SizedBox(width: 8),
              Expanded(child: Txt.sub('Token 14 · Dr Mehta · Shalby Hospital')),
            ],
          ),
          const Txt.title('About 25 minutes by road'),
          const Txt.sub('You’ll likely be seen around 10:50. 4 people are ahead of you.', muted: true),
          RollingText(
            style: PorcelainText.body.copyWith(color: Porcelain.of(context).colors.muted),
            lines: [('You can leave 20 minutes later.', Porcelain.of(context).colors.mintPrint)],
          ),
        ], gap: 8),
      ),
      const SizedBox(height: 16),
      const QueueBeads(),
      const SizedBox(height: 12),
      const Txt.caption(
        'Worked out from the queue’s real pace today and the road at this hour, plus 5 minutes to park.',
      ),
    ],
  );
}

class _Arrived extends StatelessWidget {
  const _Arrived();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'You’re at Shalby Hospital',
    behind: const _OnTheWay(),
    child: Stacked([
      const Txt.sub('Token 14 with Dr Mehta, room 3, first floor.', muted: true),
      CapsuleButton(label: 'Check in', large: true, expand: true, onPressed: () => to(context, 'V3')),
      CapsuleButton(
        label: 'Not yet',
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => back(context),
      ),
    ]),
  );
}

class _ScanIn extends StatelessWidget {
  const _ScanIn();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Scan the code on the desk',
    subject: CameraSubject.qr,
    locked: true,
    found: 'Shalby Hospital, Dr Mehta’s desk',
    bottom: dock2('Check in', () => to(context, 'V3-done'), 'Type the desk code', () => to(context, 'V4-desk')),
  );
}

class _CheckedIn extends StatelessWidget {
  const _CheckedIn();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: ACircle(
        ring: c.mint,
        child: RisoIcon(RisoGlyph.check, size: 64, color: c.mintDeep),
      ),
      title: 'Checked in. Token 14.',
      line: '4 ahead of you. Sit anywhere; this phone tells you when it’s your turn.',
      actions: [dock('Your place in line', () => to(context, 'V6'))],
    );
  }
}

class _WrongQr extends StatelessWidget {
  const _WrongQr();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'This is City Clinic’s desk',
    behind: const _ScanIn(),
    child: Stacked([
      const Txt.sub('Your token is at Shalby Hospital, SG Highway, 2 km away.'),
      InfoCard(
        title: 'Shalby Hospital',
        lines: const ['Dr Mehta, desk 2, first floor', 'Token 14 at 10:45'],
        leading: const IconCircle(glyph: RisoGlyph.pin, kind: PorcelainKind.visit),
      ),
      CapsuleButton(label: 'Directions', large: true, expand: true, onPressed: () {}),
    ]),
  );
}

class _ShareHistory extends StatelessWidget {
  const _ShareHistory();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Skin and hair asks to see',
    behind: const _OnTheWay(),
    child: Stacked([
      const ListCard(
        indent: 16,
        children: [
          ToggleRow('Your allergies', subtitle: 'Penicillin, peanuts', on: true),
          ToggleRow('Medicines you take now', subtitle: '2, from Dr Mehta’s plan', on: true),
          ToggleRow('Photos of your skin', subtitle: '3, from 2 December'),
        ],
      ),
      const Txt.caption(
        'For Dr Desai, today only. Ends after your visit. Saying no never changes your place or your care.',
      ),
      CapsuleButton(label: 'Share', large: true, expand: true, onPressed: () => to(context, 'PVQ')),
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

class _PreVisit extends StatelessWidget {
  const _PreVisit();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    step: 3,
    total: 5,
    question: 'Is it there all the time, or does it come and go?',
    line: 'For Dr Mehta, before you go in. Skip any question.',
    footer: TextLink(label: 'Skip the rest', onPressed: () => to(context, 'V6')),
    body: Stacked([
      for (final (a, on) in const [
        ('All the time', false),
        ('It comes and goes', true),
        ('Only at night', false),
        ('Not sure', false),
      ])
        ChoiceCapsule(label: a, selected: on, onTap: () => to(context, 'SUM')),
      const Txt.caption('Questions written and approved by doctors. Your answers go only to Dr Mehta.'),
    ]),
  );
}

class _Desk extends StatelessWidget {
  const _Desk();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      ground: c.sosSoft,
      hero: Stacked([
        Txt.label('TOKEN', color: c.sos, center: true, bold: true),
        Txt.display('14', color: c.sos, center: true, tabular: true),
      ], gap: 0),
      title: 'Show this to the desk now',
      line: 'Chest pain now.',
      actions: [
        CapsuleButton(label: 'Call 108', tone: CapsuleTone.sos, large: true, expand: true, onPressed: () {}),
        const Txt.caption('The desk has been told on their screen too.'),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'What Dr Mehta will see',
    onBack: () => back(context),
    hero: Stacked([
      for (final (line, src) in const [
        ('Fever since Saturday, highest 101.4°F', 'your answers'),
        ('Comes and goes, worse at night', 'your answers'),
        ('Allergic to penicillin', 'shared today'),
        ('Took 9 of 10 doses in two weeks', 'your medicines'),
      ])
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Txt.sub(line)),
            const SizedBox(width: 8),
            PzChip(src, kind: PorcelainKind.report),
          ],
        ),
    ], gap: 12),
    sections: const [Txt.caption('Written only from your answers and what you shared. It never names a condition.')],
  );
}

// ---------------------------------------------------------------------------------------------------- the queue

class _Place extends StatelessWidget {
  const _Place();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: '4 ahead of you',
    action: dock2('I’m running late', () => to(context, 'X4'), 'Move or cancel', () => to(context, 'F12')),
    children: [
      PorcelainCard(
        hero: true,
        child: Stacked([
          const Row(
            children: [
              LiveDot(),
              SizedBox(width: 8),
              Expanded(child: Txt.sub('Live · Dr Mehta · room 3')),
            ],
          ),
          const Txt.display('25–40 min', tabular: true),
          const Txt.sub('Now seeing token 10. Yours is 14.', muted: true),
          const QueueBeads(),
        ], gap: 10),
      ),
      const SizedBox(height: 14),
      ListCard(
        children: [
          kindRow(
            'Questions for Dr Mehta',
            sub: '3 left, about a minute',
            glyph: RisoGlyph.chat,
            kind: PorcelainKind.later,
            onTap: () => to(context, 'PVQ'),
          ),
          kindRow(
            'What she’ll see',
            sub: 'Your summary, 4 lines',
            glyph: RisoGlyph.records,
            kind: PorcelainKind.report,
            onTap: () => to(context, 'SUM'),
          ),
        ],
      ),
      const SizedBox(height: 10),
      const Txt.caption('From how fast Dr Mehta is seeing people today. Never earlier than your token’s time.'),
    ],
  );
}

class _RunningLate extends StatelessWidget {
  const _RunningLate();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Running late?',
    behind: const _Place(),
    child: Stacked([
      const Txt.sub('Dr Mehta has these free. Your place now stays until you choose.', muted: true),
      CapsuleButton(label: 'Today 11:20, token 19', large: true, expand: true, onPressed: () => back(context)),
      CapsuleButton(
        label: 'Tomorrow 9:15, token 2',
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => back(context),
      ),
      const TakenPill(label: 'Moved to 11:20'),
    ]),
  );
}

class _DoctorLate extends StatelessWidget {
  const _DoctorLate();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Dr Mehta is about 40 minutes late',
    behind: const _OnTheWay(),
    child: Stacked([
      const Txt.sub('You can leave at 11:00 instead of 10:20.', muted: true),
      CapsuleButton(label: 'Leave later', large: true, expand: true, onPressed: () => back(context)),
      CapsuleButton(
        label: 'Move my visit',
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => to(context, 'MOVE'),
      ),
      CapsuleButton(
        label: 'Switch to video',
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: () => to(context, 'VWAIT'),
      ),
    ]),
  );
}

class _Missed extends StatelessWidget {
  const _Missed();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Your turn went by',
    children: [
      PorcelainCard(
        hero: true,
        child: const Stacked([
          StatePill('No penalty the first time', tone: Tone.done),
          Txt.title('You’re next after the patient in the room'),
          Txt.sub('Token 14 · Dr Mehta · room 3', muted: true),
        ], gap: 8),
      ),
      const SizedBox(height: 12),
      const Txt.caption('If it happens again within 90 days, you’ll go to the end of that day’s line.'),
    ],
  );
}

class _YourTurn extends StatelessWidget {
  const _YourTurn();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: ACircle(
        size: 160,
        ring: c.sky,
        child: RisoIcon(RisoGlyph.care, size: 72, color: c.skyDeep),
      ),
      title: 'Room 3, Dr Mehta',
      line: 'It’s your turn. First floor, on the left.',
      actions: [dock('I’m going in', () => to(context, 'V11'))],
    );
  }
}

class _LockQueue extends StatelessWidget {
  const _LockQueue();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'On your lock screen',
    children: [
      _lockScreen(context, [
        const PorcelainCard(
          child: Stacked([
            Row(
              children: [
                LiveDot(),
                SizedBox(width: 8),
                Expanded(child: Txt.label('ApneDoctors · live')),
              ],
            ),
            Txt.title('Token 14 · 4 ahead'),
            Txt.sub('About 25–40 min', muted: true),
            QueueBeads(),
          ], gap: 6),
        ),
      ]),
      const SizedBox(height: 12),
      const Txt.caption('Ends when you’re seen. Private by default: no doctor’s name unless you turn names on.'),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------ the room

class _InRoom extends StatelessWidget {
  const _InRoom();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PlainPage(
      back: false,
      title: 'With Dr Mehta',
      children: [
        PorcelainCard(
          color: c.ink,
          hero: true,
          child: Stacked([
            Row(
              children: [
                const AMark(size: 40, asleep: true),
                const SizedBox(width: 12),
                Expanded(child: Txt.sub('Room 3 · 6 minutes', color: c.inkOn)),
              ],
            ),
            Txt.title('“Fever since Saturday, worse at night.”', color: c.inkOn),
            Txt.label('Your words, big, so you can show her', color: c.inkOn),
          ], gap: 10),
        ),
        const SizedBox(height: 14),
        const Align(
          alignment: Alignment.centerLeft,
          child: StatePill('Your summary is open on her screen', tone: Tone.done),
        ),
        const SizedBox(height: 10),
        const Txt.caption('Nothing is recorded.'),
      ],
    );
  }
}

class _Scribe extends StatelessWidget {
  const _Scribe();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Dr Mehta would like her scribe to take notes',
    behind: const _InRoom(),
    child: Stacked([
      const Txt.sub('The audio is deleted once she signs the note. No changes nothing about your care.', muted: true),
      Row(
        children: [
          Expanded(
            child: CapsuleButton(label: 'Yes', large: true, expand: true, onPressed: () => back(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CapsuleButton(
              label: 'No',
              tone: CapsuleTone.white,
              large: true,
              expand: true,
              onPressed: () => back(context),
            ),
          ),
        ],
      ),
    ]),
  );
}

class _PlanArriving extends StatelessWidget {
  const _PlanArriving();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Your plan',
    behind: const _InRoom(),
    child: Stacked([
      const Row(
        children: [
          LiveDot(),
          SizedBox(width: 8),
          Expanded(child: Txt.sub('Dr Mehta is writing')),
        ],
      ),
      for (final (i, m) in Sample.meds.indexed)
        Entrance(
          index: i,
          child: kindRow(m.name, sub: '${m.amount} · ${m.when}', glyph: RisoGlyph.capsule, kind: PorcelainKind.now),
        ),
      const Txt.caption('Only the doctor can add to it.'),
    ]),
  );
}

class _Plan extends StatelessWidget {
  const _Plan();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Your plan',
      onBack: () => back(context),
      topRight: CapsuleButton(label: 'Explain', tone: CapsuleTone.white, onPressed: () => to(context, 'EXPLAIN')),
      action: dock('Get your medicines', () => to(context, 'V15')),
      hero: const Stacked([
        Txt.title('Dr Anjali Mehta'),
        Txt.sub('General medicine · Shalby Hospital · today', muted: true),
      ], gap: 4),
      sections: [
        Section(
          'Medicines',
          child: ListCard(
            children: [
              for (final m in Sample.meds)
                kindRow(
                  m.name,
                  sub: '${m.amount}, ${m.when}, ${m.howLong}',
                  glyph: RisoGlyph.capsule,
                  kind: PorcelainKind.now,
                ),
            ],
          ),
        ),
        Section(
          'Tests',
          child: ListCard(
            children: [
              kindRow(
                'Complete blood count',
                sub: 'Before your next visit',
                glyph: RisoGlyph.tube,
                kind: PorcelainKind.report,
                onTap: () => to(context, 'V16'),
              ),
            ],
          ),
        ),
        Section(
          'Come back straight away if',
          child: PorcelainCard(
            color: c.sosSoft,
            child: Txt.sub('The fever is over 103°F, or you can’t keep water down. Call 108.', color: c.sos),
          ),
        ),
        const Section('Next visit', child: Txt.sub('In 5 days, free follow-up')),
        const Txt.caption(
          'Signed by Dr Anjali Mehta · Gujarat Medical Council · G-24518. Doses change only if she changes them.',
        ),
      ],
    );
  }
}

class _Explain extends StatelessWidget {
  const _Explain();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your plan, in plain words',
    onBack: () => back(context),
    topRight: CapsuleButton(label: 'Listen', icon: RisoGlyph.mic, tone: CapsuleTone.white, onPressed: () {}),
    hero: const Stacked([
      Txt('Take one Amoxicillin 500 capsule after breakfast and one after dinner, for 5 days.'),
      Txt('Take one Paracetamol 650 tablet only if the fever is over 100°F. At most 3 in a day, 6 hours apart.'),
      Txt('Mix one ORS sachet in a litre of water and sip it through the day, for 3 days.'),
    ], gap: 14),
    sections: [
      const Txt.caption('Only what Dr Mehta wrote, said simply. Nothing added.'),
      Section(
        'About these medicines',
        child: ListCard(
          children: [
            kindRow(
              'What Amoxicillin is',
              sub: 'From a licensed medicine reference',
              glyph: RisoGlyph.records,
              kind: PorcelainKind.later,
              onTap: () {},
            ),
          ],
        ),
      ),
    ],
  );
}

class _OntoArc extends StatelessWidget {
  const _OntoArc();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Placed in your day',
    action: dock('These look right', () => to(context, 'MD1')),
    children: [
      const MiniArc(moments: [.15, .35, .62, .85], now: .4, height: 120, taken: 1),
      const SizedBox(height: 14),
      ListCard(
        children: [
          kindRow(
            '8:15 am · after breakfast',
            sub: 'Amoxicillin 500, 1 capsule',
            glyph: RisoGlyph.sun,
            kind: PorcelainKind.now,
          ),
          kindRow(
            '8:45 pm · after dinner',
            sub: 'Amoxicillin 500, 1 capsule',
            glyph: RisoGlyph.moon,
            kind: PorcelainKind.now,
          ),
          kindRow('Through the day', sub: 'ORS, sip it', glyph: RisoGlyph.clock, kind: PorcelainKind.later),
        ],
      ),
      const SizedBox(height: 12),
      const InfoCard(
        title: 'Check with your doctor',
        lines: ['Paracetamol 650 is “when needed”, so it isn’t on your day. It’s one tap away.'],
      ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------- after

class _GetMedicines extends StatelessWidget {
  const _GetMedicines();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Get your medicines',
    onBack: () => back(context),
    action: dock('Order from Apollo, ₹214', () => to(context, 'APPROVE')),
    sections: [
      for (final (name, stock, ok, price, eta) in const [
        ('Apollo Pharmacy, Vastrapur', 'Has all 3', true, '₹214 · MRP ₹238', 'Delivery in 35 min · 1.1 km'),
        ('Jan Aushadhi Kendra, Paldi', 'Has all 3', true, '₹96 · MRP ₹96', 'Pick up · 3.4 km'),
        ('MedPlus, Bodakdev', 'Missing 1', false, '₹188 · MRP ₹205', 'Delivery in 50 min · 2.2 km'),
      ]) ...[
        PorcelainCard(
          child: Stacked([
            Txt.row(name),
            Row(children: [StatePill(stock, tone: ok ? Tone.done : Tone.warning)]),
            Txt.sub('$price · $eta', muted: true),
          ], gap: 6),
        ),
        const SizedBox(height: 12),
      ],
      const Txt.caption(
        'Ranked by stock, price and distance. Never above the government’s ceiling price. Your prescription goes only to the one you choose.',
      ),
    ],
  );
}

class _Swap extends StatelessWidget {
  const _Swap();

  @override
  Widget build(BuildContext context) {
    Widget med(String title, String name, String price) => Expanded(
      child: PorcelainCard(child: Stacked([Txt.label(title, muted: true), Txt.row(name), Txt.sub(price)], gap: 4)),
    );
    return SheetScreen(
      title: 'Apollo asks to give a different brand',
      behind: const _GetMedicines(),
      child: Stacked([
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [med('Written', 'Crocin 650', '₹32'), const SizedBox(width: 10), med('Offered', 'Dolo 650', '₹30')],
        ),
        const Wrapped([StatePill('Same salt: paracetamol'), StatePill('Same strength: 650 mg')]),
        const Txt.caption('Only you decide.'),
        Row(
          children: [
            Expanded(
              child: CapsuleButton(label: 'Yes', large: true, expand: true, onPressed: () => back(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CapsuleButton(
                label: 'No',
                tone: CapsuleTone.white,
                large: true,
                expand: true,
                onPressed: () => back(context),
              ),
            ),
          ],
        ),
      ]),
    );
  }
}

class _Pickup extends StatelessWidget {
  const _Pickup();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: PorcelainCard(
        hero: true,
        child: Column(
          children: [
            SizedBox(
              width: 140,
              height: 140,
              child: GridView.count(
                crossAxisCount: 7,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 49; i++)
                    ColoredBox(color: (i * 7 + i ~/ 7 * 3) % 3 == 0 || i % 8 == 0 ? c.ink : c.card),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Txt.headline('K7Q-4MP', tabular: true),
          ],
        ),
      ),
      title: 'Ready to pick up',
      line: 'Jan Aushadhi Kendra, Paldi. Works once, for this order.',
      onClose: () => back(context),
      actions: [dock('Directions', () {})],
    );
  }
}

class _Delivery extends StatelessWidget {
  const _Delivery();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'On your lock screen',
    children: [
      _lockScreen(context, [
        const PorcelainCard(
          child: Stacked([
            Txt.label('ApneDoctors · your order'),
            Txt.title('Arriving 11:05'),
            StatusLine(
              steps: [('Packed', null), ('On the way', null), ('Near you', null), ('Handed over', null)],
              current: 1,
            ),
          ], gap: 6),
        ),
      ]),
      const SizedBox(height: 12),
      const Txt.caption('The rider’s location shows only while they’re on the way.'),
    ],
  );
}

class _BloodTest extends StatelessWidget {
  const _BloodTest();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Complete blood count',
    onBack: () => back(context),
    action: dock('Book 4:00 at the lab', () => to(context, 'APPROVE')),
    hero: const Pick<int>(options: [(0, 'At the lab today'), (1, 'At home')], initial: 0),
    sections: [
      const Section('Shalby lab, ground floor', child: Slots(['3:30', '4:00', '4:30', '5:00'], chosen: 1)),
      Section(
        'From the lab',
        child: PorcelainCard(
          child: const Stacked([
            Txt('No need to stay hungry for this test.'),
            Txt.caption('Neuberg Supratech, word for word'),
          ], gap: 6),
        ),
      ),
    ],
  );
}

class _Bill extends StatelessWidget {
  const _Bill();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'One bill for today',
    onBack: () => back(context),
    action: dock('Pay ₹1,064 once', () => to(context, 'APPROVE')),
    sections: [
      PorcelainCard(
        child: Stacked([
          const Line2('Consult, Dr Mehta', '₹500'),
          const Line2('Medicines, Apollo', '₹214'),
          const Line2('Blood test, Shalby lab', '₹650'),
          const Line2('Star Health OPD cover', '−₹300'),
          Container(height: 1, color: Porcelain.of(context).colors.hairline),
          const Line2('You pay', '₹1,064', bold: true),
        ], gap: 10),
      ),
      const Wrapped([StatePill('Blood test may count under 80D', tone: Tone.info)]),
      const Txt.caption('Each provider sends its own invoice. Check 80D with your tax adviser.'),
    ],
  );
}

class _Rate extends StatelessWidget {
  const _Rate();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'How was it?',
    behind: const _Plan(),
    child: Stacked([
      for (final q in const ['Did you feel heard?', 'Was the wait what we said?', 'Was the place clean?'])
        Stacked([
          Txt.row(q),
          const Pick<int>(options: [(0, 'Yes'), (1, 'Partly'), (2, 'No')], initial: 0),
        ], gap: 8),
      const Txt.caption('Private. The hospital only sees a summary of 5 or more answers. No stars.'),
      CapsuleButton(label: 'Send', large: true, expand: true, onPressed: () => back(context)),
    ]),
  );
}

class _Referral extends StatelessWidget {
  const _Referral();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'A referral',
    onBack: () => back(context),
    hero: const Stacked([
      Txt.title('Dr Mehta referred you to Dr Iyer'),
      Txt.sub('Bones and joints · Zydus Hospital', muted: true),
    ], gap: 4),
    sections: [
      ListCard(
        children: [
          kindRow(
            'Send my records',
            sub: 'Today’s plan and your blood test, until 31 December',
            glyph: RisoGlyph.records,
            kind: PorcelainKind.report,
            onTap: () => to(context, 'APPROVE'),
          ),
          kindRow(
            'Book Dr Iyer',
            sub: 'Next: Thursday 10:15, token 3',
            glyph: RisoGlyph.ticket,
            kind: PorcelainKind.visit,
            onTap: () => to(context, 'F5'),
          ),
        ],
      ),
      const Txt.caption('Dr Iyer sees only what you send, until the day you choose.'),
    ],
  );
}

class _AllDone extends StatelessWidget {
  const _AllDone();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(child: AMark(size: 72, asleep: true)),
    title: 'All done. Go rest.',
    line: 'Your plan is in Care. We’ll ask how you are tomorrow morning.',
    onClose: () => to(context, 'TODAY'),
    actions: [dock('Back to Today', () => to(context, 'TODAY'))],
  );
}

class _NextMorning extends StatelessWidget {
  const _NextMorning();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(child: RisoIcon(RisoGlyph.sun, size: 64, alive: true)),
    title: 'Is the fever down?',
    line: 'Dr Mehta asked us to check this morning.',
    onClose: () => back(context),
    actions: [
      for (final a in const ['Better', 'Same', 'Worse'])
        CapsuleButton(
          label: a,
          tone: a == 'Better' ? CapsuleTone.ink : CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => back(context),
        ),
      const Txt.caption('Worse? Dr Mehta will see it. If it’s hard to breathe, call 108 first.'),
    ],
  );
}

// -------------------------------------------------------------------------------------------------------- Care

class _CareHome extends StatelessWidget {
  const _CareHome();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return PorcelainHomeScaffold(
      topLeft: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RisoIcon(RisoGlyph.search, size: 20, color: c.muted),
            const SizedBox(width: 10),
            const Flexible(child: Txt.sub('Search your care', muted: true)),
          ],
        ),
      ),
      topRight: Pressable(onTap: () => to(context, 'YOU'), child: const Initial(Sample.me, size: 48)),
      dateLine: const Row(
        children: [RisoIcon(RisoGlyph.care, size: 18), SizedBox(width: 7), Txt.label('Your care', muted: true)],
      ),
      greeting: 'Care',
      rolling: RollingText(
        style: PorcelainText.body.copyWith(color: c.muted),
        lines: [('What needs you first.', c.skyPrint)],
      ),
      stack: FloatStack(
        cards: [
          Stacked([
            KindPill(label: 'Message', palette: PorcelainKind.visit.palette(c)),
            const Txt.title('Dr Mehta replied'),
            const Txt.sub('“Keep the ORS going. See you Thursday.”', muted: true),
            CapsuleButton(label: 'Open', onPressed: () => to(context, 'MSG')),
          ], gap: 6),
          Stacked([
            KindPill(label: 'Running', palette: PorcelainKind.now.palette(c)),
            const Txt.title('Your plan, day 2 of 5'),
            const Txt.sub('Next: Amoxicillin after dinner', muted: true),
            CapsuleButton(label: 'Your plan', onPressed: () => to(context, 'V13')),
          ], gap: 6),
          Stacked([
            KindPill(label: 'Coming up', palette: PorcelainKind.visit.palette(c)),
            const Txt.title('Thursday, token 4'),
            const Txt.sub('Dr Mehta, free follow-up', muted: true),
            CapsuleButton(label: 'Get ready', onPressed: () => to(context, 'READY')),
          ], gap: 6),
        ],
      ),
      sections: [
        Section(
          'Your doctors',
          child: ListCard(
            children: [
              personRow(
                'Dr Anjali Mehta',
                sub: 'General medicine · messages on',
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'MSG'),
              ),
              personRow(
                'Dr Rahul Desai',
                sub: 'Skin · last seen 14 March',
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'F5'),
              ),
            ],
          ),
        ),
        Section(
          'Past visits',
          child: ListCard(
            children: [
              kindRow(
                'Dr Mehta · 12 March',
                sub: 'Plan, blood test, check-in',
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'THREAD'),
              ),
              kindRow(
                'Dr Desai · 14 March',
                sub: 'Plan',
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'THREAD'),
              ),
            ],
          ),
        ),
        ListCard(
          children: [
            kindRow(
              'Your medicines',
              glyph: RisoGlyph.capsule,
              kind: PorcelainKind.now,
              onTap: () => to(context, 'MD1'),
            ),
            kindRow(
              'Your records',
              glyph: RisoGlyph.records,
              kind: PorcelainKind.report,
              onTap: () => to(context, 'R1'),
            ),
            kindRow('Payments', glyph: RisoGlyph.ticket, kind: PorcelainKind.later, onTap: () => to(context, 'F14')),
          ],
        ),
      ],
      bar: PorcelainBar(
        current: 3,
        onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages();

  @override
  Widget build(BuildContext context) => ChatScaffold(
    title: 'Dr Anjali Mehta',
    subtitle: 'Usually replies within a day',
    avatar: const Initial('Anjali', kind: PorcelainKind.visit, size: 36),
    messages: const [
      Bubble(
        'The fever is lower today, 99.8°F in the morning. Still tired. I’ve had all my doses.',
        mine: true,
        time: 'Yesterday',
      ),
      Bubble('Thank you for the update. Keep the ORS going. See you Thursday.', who: 'Dr Mehta', time: '9:20'),
    ],
    replies: const ['What’s happening', 'Since when', 'What I tried'],
    hint: 'Write to Dr Mehta',
    footer: SosStrip(onTap: () => to(context, 'SOS')),
  );
}

class _Ready extends StatelessWidget {
  const _Ready();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Ready for Thursday',
    onBack: () => back(context),
    sections: [
      const Section(
        'Your doses, two weeks',
        child: DotRow([1, 1, 1, .5, 1, 1, 0, 1, 1, 1, 1, 1, .5, 1], height: 60, kind: PorcelainKind.now),
      ),
      Section(
        'Your readings',
        child: Stacked([
          // Temperature as typed, drawn as dots between 99 and 102 °F: no bands, no judging colours.
          DotRow(
            [
              for (final t in [99.8, 100.4, 101.4, 100.2, 99.6]) (t - 99) / 3,
            ],
            labels: ['Fri', 'Sat', 'Sun', 'Mon', 'Tue'],
            height: 70,
            kind: PorcelainKind.report,
          ),
          const Txt.caption('Temperature, as you typed it: 99.8, 100.4, 101.4, 100.2, 99.6 °F', muted: true),
        ], gap: 6),
      ),
      Section(
        'Your questions for Dr Mehta',
        child: Stacked([
          ListCard(
            children: [
              kindRow('Can I go back to college on Monday?', glyph: RisoGlyph.chat, kind: PorcelainKind.later),
            ],
          ),
          CapsuleButton(label: 'Add a question', icon: RisoGlyph.plus, tone: CapsuleTone.white, onPressed: () {}),
        ], gap: 10),
      ),
      const Txt.caption('Dr Mehta sees this in her brief before you go in.'),
    ],
  );
}

class _Thread extends StatelessWidget {
  const _Thread();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Dr Mehta · 12 March',
    onBack: () => back(context),
    sections: const [
      Timeline([
        TimelineItem('Token 14, seen at 10:52', 'Shalby Hospital'),
        TimelineItem('You shared your allergies', 'For that visit only', kind: PorcelainKind.fam),
        TimelineItem('Your plan, signed', '3 medicines, 1 test', kind: PorcelainKind.now),
        TimelineItem('Blood test report', 'Neuberg · 14 March', kind: PorcelainKind.report),
        TimelineItem('Bill paid, ₹1,064', 'Invoices from each', kind: PorcelainKind.later),
        TimelineItem('Next morning: Better', '13 March', kind: PorcelainKind.report),
      ]),
    ],
  );
}

class _VideoWait extends StatelessWidget {
  const _VideoWait();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: Container(
        width: 220,
        height: 260,
        decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
        alignment: Alignment.bottomCenter,
        padding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            const Center(child: Initial(Sample.me, size: 96)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card),
              child: const Txt.label('Move into the light'),
            ),
          ],
        ),
      ),
      title: 'Dr Patel will join in about 4 minutes',
      line: 'Your connection is good enough. Nothing is recorded.',
      onClose: () => back(context),
      actions: [dock('I’m ready', () => to(context, 'VCALL'))],
    );
  }
}

class _VideoCall extends StatelessWidget {
  const _VideoCall();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    Widget control(RisoGlyph g, String label, {bool end = false}) => Pressable(
      onTap: end ? () => back(context) : () {},
      semanticLabel: label,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(shape: BoxShape.circle, color: end ? c.sos : c.card),
        child: Center(child: RisoIcon(g, size: 24, color: end ? c.inkOn : c.ink)),
      ),
    );
    return ColoredBox(
      color: c.ink,
      child: Stack(
        children: [
          const Center(child: Initial('Neha', kind: PorcelainKind.visit, size: 140)),
          Positioned(
            top: mq.padding.top + 16,
            right: 16,
            child: Container(
              width: 96,
              height: 128,
              decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
              child: const Center(child: Initial(Sample.me, size: 48)),
            ),
          ),
          Positioned(
            top: mq.padding.top + 20,
            left: 20,
            right: 128,
            child: Txt.sub('Dr Neha Patel · 6:12', color: c.inkOn),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: mq.padding.bottom + 24,
            child: Stacked([
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
                child: const Txt.sub('“Show me where it hurts, and how high the fever went last night.”'),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  control(RisoGlyph.mic, 'Mute'),
                  control(RisoGlyph.search, 'Camera'),
                  control(RisoGlyph.close, 'End the call', end: true),
                ],
              ),
            ], gap: 16),
          ),
        ],
      ),
    );
  }
}

class _Move extends StatelessWidget {
  const _Move();

  @override
  Widget build(BuildContext context) => SheetScreen(
    title: 'Move your visit',
    behind: const _Place(),
    child: Stacked([
      const Txt.sub('These fit your calendar. It’s read on your phone only.', muted: true),
      const Slots(['Thu 10:45', 'Thu 11:15', 'Fri 9:15', 'Sat 11:00']),
      CapsuleButton(label: 'Move to Thursday 10:45', large: true, expand: true, onPressed: () => back(context)),
    ]),
  );
}
