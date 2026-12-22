// Patient app, part 3: Fam (plan/deep/07-fam.md; look: porcelain/system/6c, board Fam). Fam wears blush. Two kinds of
// person, kept apart everywhere: someone with their own account shares by their own choice (every look in their Who
// looked); someone you manage lives inside your account and you act for them. No judging words; a quiet person takes
// one line.
import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';
import 'p3_fam_live.dart';

const _part = 'Fam';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// In the real app (a LiveWorld carrying your fam) the screen runs on the live services; the atlas keeps the sample.
Widget _live(BuildContext context, Widget live, Widget drawn) => LiveWorld.maybeOf(context)?.fam != null ? live : drawn;

final List<ScreenEntry> famScreens = [
  _e('FAMHOME', 'Fam home', (c) => _live(c, const LiveFamHome(), const _FamHome())),
  _e('MEMBER', 'A member’s page', (c) => _live(c, const LiveMember(), const _Member())),
  _e('ADDFAM', 'Add to your fam', (c) => _live(c, const LiveAddFam(), const _AddFam())),
  _e('ADDFAM-code', 'Add to your fam: the code', (c) => _live(c, const LiveAddFamCode(), const _AddFamCode())),
  _e('INVITE', 'The invite, on their phone', (c) => _live(c, const LiveInvite(), const _Invite())),
  _e('FAMREC', 'Their records', (c) => _live(c, const LiveTheirRecords(), const _TheirRecords())),
  _e('FAMREP', 'A report, as the lab wrote it', (c) => _live(c, const LiveTheirPaper(), const _TheirReport())),
  _e('FAMSCAN', 'Scan an old paper', (c) => const _FamScan()),
  _e('WEEKLY', 'The weekly fam brief', (c) => const _Weekly()),
  _e('MISSED', 'A dose not taken', (c) => const _DoseNotTaken()),
  _e('Y7', 'In hospital', (c) => const _InHospital()),
  _e('Y8a', 'The discharge summary', (c) => const _Discharge()),
  _e('Y8b', 'Home medicines', (c) => const _HomeMeds()),
  _e('HOME', 'Home again', (c) => const _HomeAgain()),
  _e('Y6', 'Pregnancy visits', (c) => const _PregnancyVisits()),
  _e('Y5a', 'Act for someone', (c) => const _ActFor()),
  _e('Y5a-wait', 'Act for someone: waiting for her yes', (c) => const _ActForWait()),
  _e('Y5b', 'A guardian for a teen', (c) => const _Guardian()),
  _e('Y5c', 'Untie it', (c) => _live(c, const LiveUntie(), const _Untie())),
];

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
      child: Txt.label('Shared by $name · this look is in her Who looked', color: c.blushDeep, bold: true),
    );
  }
}

class _FamHome extends StatelessWidget {
  const _FamHome();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainHomeScaffold(
      topLeft: const RisoIcon(RisoGlyph.fam, size: 30),
      topRight: CapsuleButton(
        label: 'Add',
        icon: RisoGlyph.plus,
        tone: CapsuleTone.white,
        onPressed: () => to(context, 'ADDFAM'),
      ),
      dateLine: const Txt.label('Tuesday, 8 December', muted: true),
      greeting: 'your fam',
      rolling: RollingText(
        style: PorcelainText.body.copyWith(color: c.muted),
        lines: [('One thing needs you.', c.blushPrint)],
      ),
      stack: FloatStack(
        cards: [
          Stacked([
            Wrapped([
              KindPill(
                label: 'Not marked',
                palette: RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep),
              ),
              const Txt.label('9:00, after breakfast', muted: true),
            ]),
            const Txt.title('Ba hasn’t marked her 9:00 tablets'),
            const Txt.sub('We called her first, as she asked. No answer yet.', muted: true),
            Wrapped([
              CapsuleButton(label: 'Call Ba', icon: RisoGlyph.phone, onPressed: () {}),
              CapsuleButton(label: 'Her day', tone: CapsuleTone.white, onPressed: () => to(context, 'MISSED')),
            ]),
          ], gap: 8),
          Stacked([
            KindPill(label: 'Tomorrow', palette: PorcelainKind.visit.palette(c)),
            const Txt.title('Papa’s visit, 11:30'),
            const Txt.sub('Dr Shah, Sterling Hospital, token 6', muted: true),
            CapsuleButton(label: 'Act for Papa', tone: CapsuleTone.white, onPressed: () => to(context, 'Y5a')),
          ], gap: 8),
          Stacked([
            KindPill(label: 'Report', palette: PorcelainKind.report.palette(c)),
            const Txt.title('Mummy’s report is out'),
            const Txt.sub('Thyroid profile, with Dr Shah’s note', muted: true),
            CapsuleButton(label: 'Open', onPressed: () => to(context, 'FAMREP')),
          ], gap: 8),
        ],
      ),
      sections: [
        Section(
          'People',
          child: ListCard(
            children: [
              personRow('Ba', sub: '9:00 tablets not marked yet', onTap: toId(context, 'MEMBER')),
              personRow('Papa', sub: 'Visit tomorrow 11:30, Dr Shah', onTap: toId(context, 'MEMBER')),
              personRow('Mummy', sub: 'Report out today', onTap: toId(context, 'FAMREC')),
              personRow(
                'Rohan',
                sub: 'All okay',
                trailing: StatePill('Okay', tone: Tone.done),
                onTap: toId(context, 'Y5b'),
              ),
            ],
          ),
        ),
        Section(
          'Your fam’s week',
          child: ListCard(
            children: [
              kindRow(
                'The Sunday brief',
                sub: 'Each person’s week in one card',
                glyph: RisoGlyph.calendar,
                kind: PorcelainKind.fam,
                onTap: toId(context, 'WEEKLY'),
              ),
            ],
          ),
        ),
      ],
      caughtUp: 'Only what each person shares.',
      bar: PorcelainBar(
        current: 2,
        onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }
}

class _Member extends StatelessWidget {
  const _Member();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Ba',
      onBack: () => back(context),
      band: const _SharedBy(Sample.ba),
      hero: Row(
        children: [
          const Initial(Sample.ba, size: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Stacked([
              const Txt.title('Kamla Sharma, 74'),
              Txt.sub('Shares medicines today, visits and reports', color: c.muted),
            ], gap: 4),
          ),
        ],
      ),
      sections: [
        Section(
          'Her next dose',
          child: PorcelainCard(
            child: Stacked([
              const DayArc(
                moments: [
                  ArcMoment(.1, '9:00', Bead.missed),
                  ArcMoment(.45, '2:00', Bead.next),
                  ArcMoment(.85, '9:00', Bead.open),
                ],
                now: .3,
                height: 120,
                wake: 'Wake 6:00',
                sleep: 'Sleep 10:00',
              ),
              const Txt.sub('2:00, after lunch · 1 tablet', muted: true),
            ], gap: 10),
          ),
        ),
        Section(
          'Her next visit',
          child: ListCard(
            children: [
              kindRow(
                'Dr Kapoor, Monday 11:00',
                sub: 'City Hospital · follow-up',
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
              ),
            ],
          ),
        ),
        Section(
          'Her latest report',
          child: ListCard(
            children: [
              kindRow(
                'Kidney function',
                sub: 'Neuberg Supratech · 2 Dec · with Dr Kapoor’s note',
                glyph: RisoGlyph.tube,
                kind: PorcelainKind.report,
                onTap: toId(context, 'FAMREC'),
              ),
            ],
          ),
        ),
        Wrapped([
          CapsuleButton(label: 'Call Ba', icon: RisoGlyph.phone, onPressed: () {}),
          CapsuleButton(label: 'Act for Ba', tone: CapsuleTone.white, onPressed: () => to(context, 'Y5a')),
          CapsuleButton(label: 'Scan an old paper', tone: CapsuleTone.white, onPressed: () => to(context, 'FAMSCAN')),
        ]),
      ],
    );
  }
}

class _AddFam extends StatelessWidget {
  const _AddFam();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      question: 'Who’s in your fam?',
      line: 'They say yes on their own phone, and choose what you see.',
      onBack: () => back(context),
      body: Stacked([
        PorcelainCard(
          color: c.blush,
          child: Row(
            children: [
              const Initial('Papa', size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Stacked([
                  Txt.row('Invite Papa?', color: c.blushDeep),
                  Txt.label('You booked for him twice.', color: c.blushDeep),
                ], gap: 2),
              ),
            ],
          ),
        ),
        const PzInput(hint: 'A name or number from your contacts', icon: RisoGlyph.search),
        const Txt.label('They are your', muted: true),
        const Pick<int>(
          options: [(0, 'Papa'), (1, 'Mummy'), (2, 'Ba'), (3, 'Brother'), (4, 'Sister'), (5, 'Partner'), (6, 'Friend')],
          initial: 0,
        ),
        const Txt.caption('18 and over only. For a child, add them as someone you manage.'),
      ], gap: 14),
      action: dock('Make an invite', () => to(context, 'ADDFAM-code')),
    );
  }
}

class _AddFamCode extends StatelessWidget {
  const _AddFamCode();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final ch in 'K7M3PQ'.split(''))
            Container(
              width: 46,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                border: Border.all(color: c.hairline),
              ),
              child: Txt.title(ch, tabular: true),
            ),
        ],
      ),
      title: 'Papa’s code',
      line: 'Send it yourself. He enters it on his phone and turns on each thing you may see. Nothing is pre-ticked. It lasts 7 days.',
      actions: [
        CapsuleButton(label: 'Send on WhatsApp', onPressed: () {}, expand: true),
        CapsuleButton(label: 'Send as a text', tone: CapsuleTone.white, onPressed: () {}, expand: true),
      ],
      onClose: () => back(context),
    );
  }
}

class _Invite extends StatelessWidget {
  const _Invite();

  @override
  Widget build(BuildContext context) => PlainPage(
    back: false,
    action: dock2('Join Priya’s fam', () => to(context, 'FAMHOME'), 'Not now', () => back(context)),
    children: [
      const Center(child: Initial(Sample.me, size: 88)),
      const SizedBox(height: 18),
      const Txt.greeting('Priya invited you to her fam', center: true),
      const SizedBox(height: 10),
      const Txt('Turn on only what she may see of you. You can change it or stop any time.', muted: true, center: true),
      const SizedBox(height: 18),
      const PorcelainCard(
        child: Stacked([
          ToggleRow('Your appointments'),
          ToggleRow('Your medicines today'),
          ToggleRow('Your reports'),
          ToggleRow('“I’m okay”, once a day'),
        ], gap: 4),
      ),
      const SizedBox(height: 12),
      const Txt.caption('Never shared: your private space, anything you ask anonymously.'),
    ],
  );
}

class _TheirRecords extends StatelessWidget {
  const _TheirRecords();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Mummy’s records',
    onBack: () => back(context),
    band: const _SharedBy('Mummy'),
    hero: const Txt.sub('Only what she chose to share. Read only.', muted: true),
    sections: [
      Section(
        'December 2026',
        child: ListCard(
          children: [
            kindRow(
              'Thyroid profile',
              sub: 'Sterling Accuris · with Dr Shah’s note',
              glyph: RisoGlyph.tube,
              kind: PorcelainKind.report,
              onTap: toId(context, 'FAMREP'),
            ),
          ],
        ),
      ),
      Section(
        'September 2026',
        child: ListCard(
          children: [
            kindRow('Visit, Dr Shah', sub: 'Sterling Hospital', glyph: RisoGlyph.ticket, kind: PorcelainKind.visit),
          ],
        ),
      ),
    ],
  );
}

class _TheirReport extends StatelessWidget {
  const _TheirReport();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Mummy’s report',
    onBack: () => back(context),
    band: const _SharedBy('Mummy'),
    hero: const Stacked([
      Txt.caption('Dr Shah’s note'),
      Txt.title('“All as before. Same tablet, and we’ll check again in six months.”'),
      Txt.sub('Dr Kiran Shah · signed today, 9:40 am', muted: true),
    ], gap: 6),
    sections: const [
      Section(
        'Thyroid profile, as printed',
        child: ValueCard([
          LabValue('TSH', '3.1 µIU/mL', range: '0.35–4.94'),
          LabValue('Free T4', '1.0 ng/dL', range: '0.70–1.48'),
        ]),
      ),
      Txt.caption('Sterling Accuris. You see it when she could, never before.'),
    ],
  );
}

class _FamScan extends StatelessWidget {
  const _FamScan();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Ba’s old report, flat in the frame',
    subject: CameraSubject.paper,
    found: 'A lab report from 2019. Read it?',
    locked: true,
    bottom: dock2('File in Ba’s records', () => to(context, 'R4-read'), 'Send to Papa to add', () {}),
  );
}

class _Weekly extends StatelessWidget {
  const _Weekly();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget person(String name, int marked, int of, List<String> lines) => PorcelainCard(
      child: Stacked([
        Row(
          children: [
            Initial(name, size: 40),
            const SizedBox(width: 12),
            Expanded(child: Txt.row(name)),
          ],
        ),
        if (of > 0) ...[
          BeadLine(count: of, filled: marked, size: 12, fill: c.ink),
          Txt.caption('Doses: $marked of $of marked'),
        ],
        for (final l in lines) Txt.sub(l, muted: true),
      ], gap: 8),
    );
    return DetailScaffold(
      title: 'Your fam’s week',
      onBack: () => back(context),
      hero: const Txt.sub('Sunday evening · 1 to 7 December · only what each shares', muted: true),
      sections: [
        person('Ba', 13, 14, ['Visit: Dr Kapoor, Thursday', 'Report: kidney function, Tuesday']),
        const SizedBox(height: 10),
        person('Papa', 7, 7, ['Visit booked: Dr Shah, Wednesday']),
        const SizedBox(height: 10),
        person('Mummy', 0, 0, ['Report: thyroid profile, with Dr Shah’s note']),
      ],
    );
  }
}

class _DoseNotTaken extends StatelessWidget {
  const _DoseNotTaken();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Ba hasn’t marked her 9:00 one',
    action: dock2('Call Ba', () {}, 'Change the rules', () => to(context, 'MD11')),
    children: [
      const DayArc(
        moments: [
          ArcMoment(.1, '9:00', Bead.missed),
          ArcMoment(.45, '2:00', Bead.open),
          ArcMoment(.85, '9:00', Bead.open),
        ],
        now: .26,
        wake: 'Wake 6:00',
        sleep: 'Sleep 10:00',
      ),
      const SizedBox(height: 18),
      PorcelainCard(
        hero: true,
        child: Stacked([
          const Row(
            children: [
              LiveDot(),
              SizedBox(width: 8),
              Expanded(child: Txt.row('Calling Ba first')),
            ],
          ),
          const Txt.sub(
            'A gentle call in Gujarati: “Ba, your 9 o’clock tablet. Press 1 if you’ve taken it.” She agreed to it.',
            muted: true,
          ),
        ], gap: 8),
      ),
      const SizedBox(height: 12),
      const Txt.caption('You’re told an hour after her moment, as you both set. Never for a “when needed” medicine.'),
    ],
  );
}

class _InHospital extends StatelessWidget {
  const _InHospital();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Ba, at City Hospital',
    onBack: () => back(context),
    band: const _SharedBy(Sample.ba),
    hero: const Stacked([
      Txt.title('In the ward'),
      Txt.sub('Ward 4B · from City Hospital’s own system', muted: true),
    ], gap: 4),
    sections: const [
      StatusLine(
        steps: [
          ('Admitted', 'Mon 8:10 am'),
          ('In theatre', 'Mon 11:30 am'),
          ('Out of theatre', 'Mon 2:05 pm'),
          ('In the ward', 'Mon 4:20 pm'),
          ('Ready to go home', null),
        ],
        current: 3,
      ),
      SizedBox(height: 14),
      Txt.caption('Only the steps Ba allowed you to see. Never clinical detail.'),
    ],
  );
}

class _Discharge extends StatelessWidget {
  const _Discharge();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget part(String t, String l) => Stacked([Txt.label(t, bold: true), Txt.sub(l, muted: true)], gap: 2);
    return DetailScaffold(
      title: 'Discharge summary',
      onBack: () => back(context),
      hero: Stacked([
        const Txt.caption('As City Hospital signed it'),
        const Txt.title('Kamla Sharma, 74'),
        Container(height: 1, color: c.hairline),
        part('Admitted', '8 Dec 2026, Ward 4B'),
        part('Procedure', 'Right knee replacement, 8 Dec'),
        part('Medicines at home', '3 medicines, each with its dose, as listed'),
        part('Follow-up', 'Dr Kapoor, Monday 15 Dec, 11:00'),
        const Txt.caption('Signed by Dr R. Kapoor, 12 Dec 2026'),
      ], gap: 10),
      sections: [
        CapsuleButton(
          label: 'Explain it, out loud',
          icon: RisoGlyph.mic,
          onPressed: () => to(context, 'EXPLAIN'),
          expand: true,
        ),
        const SizedBox(height: 10),
        const Txt.caption('Plain words using only what the summary says. Nothing added.'),
      ],
    );
  }
}

class _HomeMeds extends StatelessWidget {
  const _HomeMeds();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Ba’s home medicines',
    action: dock('Looks right', () => to(context, 'HOME')),
    children: [
      const DayArc(
        moments: [
          ArcMoment(.1, '8:00', Bead.open),
          ArcMoment(.45, '2:00', Bead.open),
          ArcMoment(.85, '9:00', Bead.open),
        ],
        now: .02,
        showA: false,
        wake: 'Wake 6:00',
        sleep: 'Sleep 10:00',
      ),
      const SizedBox(height: 18),
      const Txt(
        'From the discharge summary, placed by her meal times. Reminders start once you say they look right.',
        muted: true,
      ),
      const SizedBox(height: 12),
      ListCard(
        children: [
          for (final (n, w) in const [
            ('Tablet 1', '1 tablet after breakfast, 14 days, as Dr Kapoor wrote'),
            ('Tablet 2', '1 tablet after lunch and dinner, 5 days'),
            ('Tablet 3', '1 tablet at night, 30 days'),
          ])
            ListRow(title: n, subtitle: w, leading: const BeadDot(Bead.open)),
        ],
      ),
    ],
  );
}

class _HomeAgain extends StatelessWidget {
  const _HomeAgain();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: ACircle(size: 150, ring: c.mint, child: const AMark(size: 64, asleep: true)),
      title: 'Ba is home.',
      line: 'Her medicines start on her arc tonight. Her follow-up with Dr Kapoor is booked for Monday, 11:00.',
      actions: [CapsuleButton(label: 'Her day', onPressed: () => to(context, 'MEMBER'), expand: true)],
      onClose: () => back(context),
    );
  }
}

class _PregnancyVisits extends StatelessWidget {
  const _PregnancyVisits();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Didi’s visits',
      onBack: () => back(context),
      band: const _SharedBy('Didi'),
      hero: Stacked([
        const Txt.title('Week 24'),
        BeadLine(count: 40, filled: 24, today: 23, fill: c.her, size: 10),
        const Txt.caption('From the due date Dr Farah Khan gave'),
      ], gap: 8),
      sections: [
        Section(
          'From Dr Khan’s plan',
          child: ListCard(
            children: [
              kindRow(
                'Scan',
                sub: 'Week 26 · Mon 22 Dec · CIMS Hospital',
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
              ),
              kindRow(
                'Blood test',
                sub: 'Week 28 · as Dr Khan asked',
                glyph: RisoGlyph.tube,
                kind: PorcelainKind.report,
              ),
              kindRow('Visit', sub: 'Week 28 · Dr Farah Khan', glyph: RisoGlyph.ticket, kind: PorcelainKind.visit),
            ],
          ),
        ),
        const Txt.caption('PMSMA: free check-ups on the 9th of every month at government centres.'),
      ],
    );
  }
}

class _ActFor extends StatelessWidget {
  const _ActFor();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'What may you do for Ba?',
    line: 'She asked you to help. She says yes on her own phone.',
    onBack: () => back(context),
    body: const Stacked([
      PorcelainCard(
        child: Stacked([
          ToggleRow('Book her visits', on: true),
          ToggleRow('Order her medicines', on: true),
          ToggleRow('See her reports'),
          ToggleRow('Pay for her'),
        ], gap: 4),
      ),
      Txt.label('Until', muted: true),
      Pick<int>(options: [(1, '1 month'), (6, '6 months'), (0, 'Until she stops')], initial: 0),
    ], gap: 14),
    action: dock('Ask Ba', () => to(context, 'Y5a-wait')),
  );
}

class _ActForWait extends StatelessWidget {
  const _ActForWait();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const Stacked([
      Center(child: Initial(Sample.ba, size: 110)),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LiveDot(),
          SizedBox(width: 8),
          Flexible(child: Txt.label('Waiting for Ba’s yes')),
        ],
      ),
    ], gap: 14),
    title: 'Sent to Ba',
    line: 'She says yes on her phone. Without a phone, she can say it in front of a witness at a clinic.',
    actions: [CapsuleButton(label: 'Back to your fam', onPressed: () => to(context, 'FAMHOME'), expand: true)],
    onClose: () => back(context),
  );
}

class _Guardian extends StatelessWidget {
  const _Guardian();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      question: 'A guardian for Rohan',
      line: 'Rohan is 16. It ends on his 18th birthday.',
      onBack: () => back(context),
      body: Stacked([
        const PorcelainCard(
          child: Stacked([
            ToggleRow('Book his visits', on: true),
            ToggleRow('Pay for his care', on: true),
            ToggleRow('See his visits and reports', on: true),
          ], gap: 4),
        ),
        PorcelainCard(
          color: c.mint,
          child: Stacked([
            Txt.row('Always stays his', color: c.mintDeep),
            Txt.sub('His private space, questions he asks anonymously, and private consults.', color: c.mintDeep),
          ], gap: 4),
        ),
      ], gap: 14),
      action: dock('Ask Rohan', () => back(context)),
    );
  }
}

class _Untie extends StatelessWidget {
  const _Untie();

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    minScaleFactor: 1.3,
    child: FullMoment(
      hero: const Initial(Sample.ba, size: 110),
      title: 'Stop acting for Ba?',
      line: 'It stops at once. Ba is told kindly.',
      actions: [
        CapsuleButton(label: 'Yes, stop', large: true, onPressed: () => to(context, 'FAMHOME'), expand: true),
        TextLink(label: 'Keep it', onPressed: () => back(context)),
      ],
      onClose: () => back(context),
    ),
  );
}
