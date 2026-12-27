// Patient app, part 3: tests and records (plan/deep/06-tests-and-records.md; look: porcelain/system/6c). Reports
// wear mint. We copy, never interpret: every value as the lab printed it, with the lab's own range and mark, and no
// words of ours about what it means. The release rule: in range at once; out of range with the doctor's note or after
// 24 hours; critical values reach the doctor first.
import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import 'p3_letters_live.dart';
import 'p3_records_live.dart';

const _part = 'Tests and records';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// In the real app (a LiveWorld carrying your records) the screen runs on the live services; the atlas keeps the sample.
Widget _live(BuildContext context, Widget live, Widget drawn) =>
    LiveWorld.maybeOf(context)?.records != null ? live : drawn;

final List<ScreenEntry> recordsScreens = [
  _e('REPORT-self', 'A report for a test you booked yourself', (c) => _live(c, const LivePaper(), const _ReportSelf())),
  _e('R1', 'Your records', (c) => _live(c, const LiveRecordsHome(), const _Records())),
  _e('R1-arriving', 'Your records: papers still coming in', (c) => const _Records(arriving: true)),
  _e('R2', 'One visit', (c) => _live(c, const LiveOneVisit(), const _OneVisit())),
  _e('R3', 'Search your records', (c) => _live(c, const LiveSearch(), const _Search())),
  _e('ASKREC', 'Ask your records', (c) => const _AskRecords()),
  _e('R12', 'One test over the years', (c) => _live(c, const LiveOverYears(), const _OverYears())),
  _e('R4', 'A paper report: snap it', (c) => _live(c, const LiveAddPaper(), const _PaperSnap())),
  _e('R4-read', 'A paper report, read back', (c) => _live(c, const LiveAddPaper(), const _PaperRead())),
  _e('SEND', 'Send reports in', (c) => const _SendIn()),
  _e('SEND-who', 'Who is this for?', (c) => const _SendWho()),
  _e('R5', 'Vaccines', (c) => _live(c, const LiveVaccines(), const _Vaccines())),
  _e('R6', 'A hospital asks to see', (c) => const _AccessAsk()),
  _e('R6-list', 'Who can see what', (c) => const _AccessList()),
  _e('R7', 'Share for 30 minutes', (c) => const _ShareQr()),
  _e('OPINION', 'Second-opinion pack', (c) => const _Opinion()),
  _e('R8', 'Who looked', (c) => LiveWorld.maybeOf(c)?.followups != null ? const LiveWhoLooked() : const _WhoLooked()),
  _e('R9', 'Your health ID', (c) => _live(c, const LiveHealthId(), const _HealthId())),
  _e('R11', 'Your data', (c) => const _YourData()),
  _e(
    'R14',
    'Letters from your doctor',
    (c) => LiveWorld.maybeOf(c)?.followups != null ? const LiveLetters() : const _Letters(),
  ),
  _e('R15', 'Your devices', (c) => const _Devices()),
  _e('M9', 'Your readings', (c) => _live(c, const LiveReadings(), const _Readings())),
  _e('X9', 'Empty records', (c) => _live(c, const LiveRecordsHome(), const _Empty())),
];

class _ReportSelf extends StatelessWidget {
  const _ReportSelf();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your report',
    onBack: () => back(context),
    hero: Stacked([
      KindPill(label: 'Report', palette: PorcelainKind.report.palette(Porcelain.of(context).colors)),
      const Txt.title('Vitamin D, 25-hydroxy'),
      const Txt.sub('Thyrocare · you booked it yourself · signed off 2 Dec', muted: true),
    ], gap: 6),
    sections: [
      const ValueCard([LabValue('25-OH Vitamin D', '18.4 ng/mL', range: '30–100', mark: 'L')]),
      const SizedBox(height: 14),
      InfoCard(
        title: 'A doctor can tell you what this means',
        lines: const ['These are the values exactly as Thyrocare printed them, with its own marks.'],
        footer: CapsuleButton(label: 'Book a doctor', onPressed: () => to(context, 'F1')),
      ),
    ],
  );
}

class _Records extends StatelessWidget {
  const _Records({this.arriving = false});

  /// After EN kept the papers' download for later (EN-later): what's on the phone opens at once, and the papers still
  /// on their way wait at the top as rows of blocks, each landing with the new dot as it arrives.
  final bool arriving;

  static const _coming = [
    ('Lipid profile', 'Thyrocare · through ABHA', RisoGlyph.tube, PorcelainKind.report),
    ('X-ray report', 'City Hospital · through ABHA', RisoGlyph.records, null),
    ('Vaccination record', 'City Hospital · through ABHA', RisoGlyph.vaccine, PorcelainKind.visit),
  ];

  Widget _comingIn(BuildContext context) => SampleArrival(
    at: const [Duration(milliseconds: 1600), Duration(milliseconds: 2600), Duration(milliseconds: 3600)],
    builder: (context, n) => Section(
      n < _coming.length ? 'Coming in through your ABHA' : 'Just came in',
      trailing: Txt.label('$n of ${_coming.length}', muted: true, tabular: true),
      child: ListCard(
        children: [
          for (var i = 0; i < _coming.length; i++)
            Arriving(
              ready: i < n,
              skeleton: Skeleton(
                label: i == n ? 'A paper is coming in' : null,
                child: SkeletonRow(seed: i),
              ),
              child: kindRow(
                _coming[i].$1,
                sub: _coming[i].$2,
                glyph: _coming[i].$3,
                kind: _coming[i].$4,
                trailing: const NewDot(),
                onTap: toId(context, 'R14'),
              ),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your records',
    onBack: () => back(context),
    topRight: CapsuleButton(
      label: 'Search',
      icon: RisoGlyph.search,
      tone: CapsuleTone.white,
      onPressed: () => to(context, 'R3'),
    ),
    hero: Stacked([
      const Txt.sub(
        'Everything files itself here: prescriptions, reports, ABHA, what you snap or forward.',
        muted: true,
      ),
      Wrapped([
        CapsuleButton(label: 'Ask your records', icon: RisoGlyph.chat, onPressed: () => to(context, 'ASKREC')),
        CapsuleButton(label: 'Add', icon: RisoGlyph.plus, tone: CapsuleTone.white, onPressed: () => to(context, 'R4')),
      ]),
    ], gap: 10),
    sections: [
      if (arriving) _comingIn(context),
      Section(
        'December 2026',
        child: ListCard(
          children: [
            kindRow(
              'Complete blood count',
              sub: 'Neuberg Supratech · from the lab',
              glyph: RisoGlyph.tube,
              kind: PorcelainKind.report,
              onTap: toId(context, 'R17'),
            ),
            kindRow(
              'Prescription, Dr Mehta',
              sub: 'Shalby Hospital · from ApneDoctors',
              glyph: RisoGlyph.capsule,
              kind: PorcelainKind.now,
              onTap: toId(context, 'V13'),
            ),
            kindRow(
              'Visit, token 14',
              sub: 'Shalby Hospital',
              glyph: RisoGlyph.ticket,
              kind: PorcelainKind.visit,
              onTap: toId(context, 'R2'),
            ),
          ],
        ),
      ),
      Section(
        'November 2026',
        child: ListCard(
          children: [
            kindRow(
              'Discharge summary',
              sub: 'City Hospital · through ABHA',
              glyph: RisoGlyph.records,
              onTap: toId(context, 'R14'),
            ),
            kindRow(
              'Vitamin D, 25-hydroxy',
              sub: 'Thyrocare · forwarded from your email',
              glyph: RisoGlyph.tube,
              kind: PorcelainKind.report,
              onTap: toId(context, 'REPORT-self'),
            ),
          ],
        ),
      ),
      Section(
        'Also',
        child: ListCard(
          children: [
            kindRow('Vaccines', glyph: RisoGlyph.calendar, onTap: toId(context, 'R5')),
            kindRow('Your readings', glyph: RisoGlyph.records, onTap: toId(context, 'M9')),
            kindRow('Letters from your doctor', glyph: RisoGlyph.records, onTap: toId(context, 'R14')),
            kindRow('Your health ID', glyph: RisoGlyph.lock, onTap: toId(context, 'R9')),
            kindRow('Who can see what', glyph: RisoGlyph.lock, onTap: toId(context, 'R6-list')),
            kindRow('Send reports in', glyph: RisoGlyph.chat, onTap: toId(context, 'SEND')),
          ],
        ),
      ),
    ],
  );
}

class _OneVisit extends StatelessWidget {
  const _OneVisit();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Visit, 8 December',
    onBack: () => back(context),
    hero: const Stacked([
      Txt.title('Dr Anjali Mehta'),
      Txt.sub('General medicine · Shalby Hospital · token 14', muted: true),
    ], gap: 4),
    sections: const [
      Timeline([
        TimelineItem('Booked token 14', 'Sunday 7 Dec, 8:12 pm'),
        TimelineItem('Your summary, shared for today', 'Tuesday 10:31 am', kind: PorcelainKind.later),
        TimelineItem('Seen', '10:46 am'),
        TimelineItem('Prescription signed', '10:52 am · 3 medicines', kind: PorcelainKind.now),
        TimelineItem('Tests booked', 'Neuberg Supratech · 7:00 am Wednesday', kind: PorcelainKind.report),
        TimelineItem('Report with her note', 'Thursday 11:20 am', kind: PorcelainKind.report),
      ]),
    ],
  );
}

class _Search extends StatelessWidget {
  const _Search();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _Records(),
    title: 'Search your records',
    child: Stacked([
      const PzInput(
        hint: 'The way you remember it',
        initial: 'blood test before Didi’s wedding',
        icon: RisoGlyph.search,
      ),
      Wrapped([
        PzChip('Before Didi’s wedding', on: true, onTap: () {}),
        PzChip('Last monsoon', onTap: () {}),
        PzChip('Reports', onTap: () {}),
      ]),
      ListCard(
        children: [
          kindRow(
            'Thyroid profile',
            sub: 'Sterling Accuris · 2 Feb 2025, two weeks before the wedding',
            glyph: RisoGlyph.tube,
            kind: PorcelainKind.report,
            onTap: () {},
          ),
        ],
      ),
      const Txt.caption('“Didi’s wedding, 16 Feb 2025” is remembered because you said yes once.'),
    ], gap: 12),
  );
}

class _AskRecords extends StatelessWidget {
  const _AskRecords();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _Records(),
    title: 'Ask your records',
    child: Stacked([
      const Align(alignment: Alignment.centerRight, child: Bubble('When was my last sugar test?', mine: true)),
      PorcelainCard(
        child: Stacked([
          const Txt.caption('Fasting plasma glucose'),
          const Txt.display('101 mg/dL', tabular: true),
          const Txt.caption('Lab’s range 70–100 · lab marked H'),
          kindRow(
            'Neuberg Supratech, 14 Sept 2026',
            sub: 'Open the report',
            glyph: RisoGlyph.tube,
            kind: PorcelainKind.report,
            onTap: toId(context, 'R12'),
          ),
        ], gap: 4),
      ),
      const Align(alignment: Alignment.centerRight, child: Bubble('Is it good?', mine: true)),
      const Bubble('Your doctor can tell you what it means.'),
      CapsuleButton(label: 'Ask Dr Mehta', tone: CapsuleTone.white, onPressed: () => to(context, 'MSG')),
    ], gap: 10),
  );
}

class _OverYears extends StatelessWidget {
  const _OverYears();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Fasting plasma glucose',
    onBack: () => back(context),
    hero: const RangeDots(
      [(92, 70, 100), (98, 70, 110), (104, 74, 106), (101, 70, 100)],
      min: 60,
      max: 120,
      values: ['92', '98', '104', '101'],
      labels: ['Mar 2023', 'Jan 2024', 'Feb 2025', 'Sep 2026'],
    ),
    sections: [
      const Txt.caption('mg/dL. Each dot sits over its own lab’s range; ranges differ between labs.'),
      const SizedBox(height: 14),
      ListCard(
        indent: 20,
        children: [
          ListRow(title: '101 mg/dL', subtitle: 'Neuberg Supratech · 14 Sep 2026 · range 70–100 · marked H'),
          ListRow(title: '104 mg/dL', subtitle: 'Sterling Accuris · 2 Feb 2025 · range 74–106'),
          ListRow(title: '98 mg/dL', subtitle: 'Thyrocare · 9 Jan 2024 · range 70–110'),
          ListRow(title: '92 mg/dL', subtitle: 'Converted from 5.1 mmol/L · City Lab · Mar 2023 · range 70–100'),
        ],
      ),
    ],
  );
}

class _PaperSnap extends StatelessWidget {
  const _PaperSnap();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Lay the report flat, the whole page in the frame',
    subject: CameraSubject.paper,
    found: 'A lab report, 1 page. Read it?',
    locked: true,
    bottom: dock('Read it', () => to(context, 'R4-read')),
  );
}

class _PaperRead extends StatelessWidget {
  const _PaperRead();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Is this what it says?',
    action: dock('File it in your records', () => to(context, 'R1')),
    children: const [
      Txt('Read from your photo. Check anything marked; nothing is filed until you say so.', muted: true),
      SizedBox(height: 16),
      Stacked([
        ReadField('Lab', 'Sterling Accuris', source: 'the letterhead'),
        ReadField('Date', '2 February 2025', source: 'printed'),
        ReadField('TSH', '2.84 µIU/mL · range 0.35–4.94', source: 'printed'),
        ReadField('Free T4', '1.1 ng/dL · range 0.7–1.48', unsure: true, source: 'smudged'),
      ], gap: 10),
    ],
  );
}

class _SendIn extends StatelessWidget {
  const _SendIn();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Send reports in',
    onBack: () => back(context),
    hero: const Txt('Forward a lab’s email or a WhatsApp PDF. It’s read and filed in your records.'),
    sections: [
      PorcelainCard(
        child: Stacked([
          const Txt.caption('Your own address'),
          const Txt.row('priya-7f2k@reports.apnedoctors.in'),
          CapsuleButton(label: 'Copy', tone: CapsuleTone.white, onPressed: () {}),
        ], gap: 6),
      ),
      const SizedBox(height: 10),
      const SoonCard(title: 'WhatsApp', line: 'Our WhatsApp number switches on soon. Email works now.'),
      const SizedBox(height: 14),
      Section(
        'What we take',
        child: ListCard(
          indent: 20,
          children: [
            ListRow(title: 'Email only from addresses you added', subtitle: 'Anything else waits for “Is this yours?”'),
            ListRow(title: 'WhatsApp only from your own number'),
            ListRow(title: 'Instructions inside a document are never followed'),
          ],
        ),
      ),
    ],
  );
}

class _SendWho extends StatelessWidget {
  const _SendWho();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _SendIn(),
    title: 'Who is this for?',
    child: Stacked([
      const Txt('A report for “Kamla Sharma” came from your email.'),
      const Pick<int>(options: [(0, 'Ba, in her records'), (1, 'Me'), (2, 'Someone else: delete it')], initial: 0),
      dock('File it', () => back(context)),
    ], gap: 14),
  );
}

class _Vaccines extends StatelessWidget {
  const _Vaccines();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget row(String name, String when, {bool done = false}) => ListRow(
      title: name,
      subtitle: when,
      leading: done
          ? Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: RisoIcon(RisoGlyph.check, size: 20, color: c.mintDeep),
            )
          : const IconCircle(glyph: RisoGlyph.calendar, kind: PorcelainKind.later),
      below: done ? null : StatePill('To confirm with your doctor', tone: Tone.waiting),
    );
    return DetailScaffold(
      title: 'Rohan’s vaccines',
      onBack: () => back(context),
      hero: const Txt.sub(
        'Due dates from India’s national schedule, worked out from his birth date. What his doctor sets always wins.',
        muted: true,
      ),
      sections: [
        Section('At 16', child: ListCard(children: [row('Td', 'Due March 2027')])),
        Section(
          'Done',
          child: ListCard(
            children: [
              row('Td', 'At 10 · set by Dr Neha Patel', done: true),
              row('DPT booster 2', 'At 5 · set by Dr Neha Patel', done: true),
              row('MR 2', 'At 2 · set by Dr Neha Patel', done: true),
            ],
          ),
        ),
        CapsuleButton(label: 'Add one', icon: RisoGlyph.plus, tone: CapsuleTone.white, onPressed: () {}, expand: true),
      ],
    );
  }
}

class _AccessAsk extends StatelessWidget {
  const _AccessAsk();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _AccessList(),
    title: 'City Hospital asks to see your records',
    child: Stacked([
      const Txt('Your reports from 2025, for 30 days. Pick exactly what they see.', muted: true),
      const ToggleRow('Lab reports', on: true),
      const ToggleRow('Prescriptions'),
      const ToggleRow('Visits'),
      const ToggleRow('Discharge summaries'),
      const Pick<int>(options: [(1, '1 day'), (30, '30 days'), (0, 'Until I stop')], initial: 30),
      dock2('Yes, share these', () => back(context), 'No', () => back(context)),
    ], gap: 10),
  );
}

class _AccessList extends StatelessWidget {
  const _AccessList();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Who can see what',
    onBack: () => back(context),
    hero: const Txt.sub('Everyone who can see something of yours. Stop works at once.', muted: true),
    sections: [
      ListCard(
        children: [
          kindRow(
            'Dr Anjali Mehta',
            sub: 'Your visits and reports · until you stop',
            glyph: RisoGlyph.care,
            kind: PorcelainKind.visit,
            trailing: TextLink(label: 'Stop', onPressed: () {}),
          ),
          kindRow(
            'City Hospital',
            sub: 'Lab reports from 2025 · till 7 January',
            glyph: RisoGlyph.records,
            trailing: TextLink(label: 'Stop', onPressed: () {}),
          ),
          kindRow(
            'Mumma',
            sub: 'Appointments · fam',
            glyph: RisoGlyph.fam,
            kind: PorcelainKind.fam,
            trailing: TextLink(label: 'Stop', onPressed: () {}),
          ),
        ],
      ),
      const SizedBox(height: 14),
      CapsuleButton(label: 'Who looked', tone: CapsuleTone.white, onPressed: () => to(context, 'R8'), expand: true),
    ],
  );
}

class _ShareQr extends StatelessWidget {
  const _ShareQr();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: Stacked([
      const PorcelainCard(hero: true, child: QrArt(size: 180)),
      Center(child: StatePill('29:41 left', tone: Tone.now)),
    ], gap: 12),
    title: 'Your last 3 reports',
    line: 'Whoever scans it sees a page with your name across it. Every look is in Who looked. It ends on its own.',
    actions: [
      const Center(child: Pick<int>(options: [(15, '15 min'), (30, '30 min'), (60, '60 min')], initial: 30)),
      CapsuleButton(label: 'Stop sharing now', tone: CapsuleTone.white, onPressed: () => back(context), expand: true),
    ],
    onClose: () => back(context),
  );
}

class _Opinion extends StatelessWidget {
  const _Opinion();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget part(String title, List<String> lines) =>
        Stacked([Txt.label(title, bold: true), for (final l in lines) Txt.sub(l, muted: true)], gap: 4);
    return DetailScaffold(
      title: 'For a second opinion',
      onBack: () => back(context),
      hero: Stacked([
        const Txt.title('Priya Sharma, 22'),
        const Txt.caption('Made from your records · each line points to its record'),
        Container(height: 1, color: c.hairline),
        part('Visits', ['8 Dec 2026 · Dr Anjali Mehta, General medicine', '14 Mar 2026 · Dr Rahul Desai, Skin']),
        part('Tests, as printed', [
          'Complete blood count · 9 Dec 2026',
          'Fasting plasma glucose · 101 mg/dL · 14 Sep 2026',
        ]),
        part('Medicines, the doctor’s words', ['Amoxicillin 500, 1 capsule after breakfast and dinner, 5 days']),
        part('Allergies', ['None on your card']),
      ], gap: 12),
      sections: const [Txt.caption('It lists and orders; it never interprets. Shared for the time you pick.')],
      action: dock('Share for 7 days', () => to(context, 'APPROVE')),
    );
  }
}

class _WhoLooked extends StatelessWidget {
  const _WhoLooked();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Who looked',
    onBack: () => back(context),
    hero: const Txt.sub('Every look at your records, by anyone, kept for good.', muted: true),
    sections: [
      Section(
        'Worth a look',
        child: ListCard(
          children: [
            kindRow(
              'City Hospital',
              sub: 'Lab reports · today 2:14 am',
              glyph: RisoGlyph.records,
              below: StatePill('First look, at 2 am', tone: Tone.warning),
              onTap: () {},
            ),
          ],
        ),
      ),
      Section(
        'Earlier',
        child: ListCard(
          children: [
            kindRow(
              'Dr Anjali Mehta',
              sub: 'Your summary · Tue 10:31 am',
              glyph: RisoGlyph.care,
              kind: PorcelainKind.visit,
            ),
            kindRow('Mumma', sub: 'Your appointments · Mon 8:02 pm', glyph: RisoGlyph.fam, kind: PorcelainKind.fam),
            kindRow('Someone with your QR', sub: '3 reports · Sun 5:40 pm', glyph: RisoGlyph.lock),
          ],
        ),
      ),
      CapsuleButton(
        label: 'Stop City Hospital',
        tone: CapsuleTone.white,
        onPressed: () => to(context, 'R6-list'),
        expand: true,
      ),
    ],
  );
}

class _HealthId extends StatelessWidget {
  const _HealthId();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Your health ID',
      onBack: () => back(context),
      hero: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stacked([
              const Txt.caption('ABHA number'),
              const Txt.title('14-2233-4455-6677', tabular: true),
              const Txt.caption('ABHA address'),
              const Txt.row('priya.sharma@abdm'),
              Txt.label('Priya Sharma · born 2004', color: c.muted),
            ], gap: 4),
          ),
          const SizedBox(width: 12),
          const QrArt(size: 84, seed: 3),
        ],
      ),
      sections: [
        Section(
          'Your medical ID',
          child: PorcelainCard(
            child: Stacked([
              const Line2('Blood group', 'B+', bold: true),
              const Line2('Allergies', 'None on your card'),
              const Line2('Who to call', 'Mumma'),
              TextLink(label: 'Change your card', onPressed: () => to(context, 'G9')),
            ], gap: 8),
          ),
        ),
      ],
    );
  }
}

class _YourData extends StatelessWidget {
  const _YourData();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your data',
    onBack: () => back(context),
    hero: const Txt.sub('Your rights under India’s data protection law, in one place.', muted: true),
    sections: [
      ListCard(
        children: [
          kindRow('See it all', sub: 'Download everything, now', glyph: RisoGlyph.records, onTap: () {}),
          kindRow(
            'Correct something',
            sub: 'Tell us what’s wrong; you’ll see when it’s answered',
            glyph: RisoGlyph.chat,
            onTap: () {},
          ),
          kindRow('Erase', sub: 'Locked at once, erased 30 days later', glyph: RisoGlyph.close, onTap: () {}),
          kindRow(
            'Name someone',
            sub: 'To act for you if you can’t',
            glyph: RisoGlyph.fam,
            kind: PorcelainKind.fam,
            onTap: () {},
          ),
          kindRow(
            'Grievance officer',
            sub: 'Their name and email come with the company’s papers',
            glyph: RisoGlyph.lock,
          ),
        ],
      ),
    ],
  );
}

class _Letters extends StatelessWidget {
  const _Letters();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Letters from your doctor',
    onBack: () => back(context),
    hero: const Txt.sub('Signed documents, as they were signed.', muted: true),
    sections: [
      ListCard(
        children: [
          kindRow('Fitness certificate', sub: 'Dr Anjali Mehta · signed 9 Dec', glyph: RisoGlyph.records, onTap: () {}),
          kindRow(
            'Referral to Dr Rahul Desai',
            sub: 'Dr Anjali Mehta · signed 8 Dec',
            glyph: RisoGlyph.records,
            onTap: () {},
          ),
          kindRow(
            'Discharge summary',
            sub: 'City Hospital · signed 2 Nov',
            glyph: RisoGlyph.records,
            onTap: toId(context, 'Y8a'),
          ),
        ],
      ),
    ],
  );
}

class _Devices extends StatelessWidget {
  const _Devices();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your devices',
    onBack: () => back(context),
    hero: const Txt.sub('What each one sends. Disconnect stops it at once.', muted: true),
    sections: [
      ListCard(
        children: [
          for (final (name, sends) in const [
            ('Health Connect', 'Steps and pulse'),
            ('Mi Band 8', 'Pulse and sleep'),
            ('Omron blood pressure monitor', 'Blood pressure'),
          ])
            kindRow(
              name,
              sub: sends,
              glyph: RisoGlyph.records,
              trailing: TextLink(label: 'Disconnect', onPressed: () {}),
            ),
        ],
      ),
      const SizedBox(height: 14),
      CapsuleButton(
        label: 'Connect another',
        icon: RisoGlyph.plus,
        tone: CapsuleTone.white,
        onPressed: () => to(context, 'G15'),
        expand: true,
      ),
    ],
  );
}

class _Readings extends StatelessWidget {
  const _Readings();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your pulse',
    onBack: () => back(context),
    hero: const RangeDots(
      [(72, 60, 100), (76, 60, 100), (81, 60, 100), (70, 60, 100), (74, 60, 100)],
      min: 40,
      max: 120,
      values: ['72', '76', '81', '70', '74'],
      labels: ['Fri', 'Sat', 'Sun', 'Mon', 'Tue'],
    ),
    sections: [
      const Txt.caption('Beats a minute, from your Mi Band, over the band’s own range. No verdicts.'),
      const SizedBox(height: 14),
      Wrapped([
        PzChip('Pulse', on: true, onTap: () {}),
        PzChip('Blood pressure', onTap: () {}),
        PzChip('Sugar', onTap: () {}),
      ]),
      const SizedBox(height: 14),
      CapsuleButton(
        label: 'Add a reading',
        icon: RisoGlyph.plus,
        tone: CapsuleTone.white,
        onPressed: () {},
        expand: true,
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: ACircle(size: 140, ring: c.mint, child: const RisoIcon(RisoGlyph.records, size: 64)),
      title: 'Nothing here yet',
      line: 'Three ways to fill it. Whatever comes in files itself.',
      actions: [
        CapsuleButton(label: 'Bring in from ABHA', onPressed: () => to(context, 'G13'), expand: true),
        CapsuleButton(label: 'Snap a paper', tone: CapsuleTone.white, onPressed: () => to(context, 'R4'), expand: true),
        CapsuleButton(
          label: 'Forward an email',
          tone: CapsuleTone.white,
          onPressed: () => to(context, 'SEND'),
          expand: true,
        ),
      ],
      onClose: () => back(context),
    );
  }
}
