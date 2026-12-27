// Patient app, part 3: medicines on the sun arc (plan/deep/05-medicines.md; look: porcelain/system/6c, board
// Medicines). Medicines wear peach. A dose only ever comes from a doctor: the app writes down, places, reminds and
// counts; it never advises. No streaks, no guilt, no judging words.
import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';
import 'p3_meds_live.dart';

const _part = 'Medicines';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// In the real app (a LiveWorld carrying the medicines service) the live screen; in the atlas the sample one.
Widget _live(BuildContext context, Widget live, Widget drawn) =>
    LiveWorld.maybeOf(context)?.meds != null ? live : drawn;

final List<ScreenEntry> medicinesScreens = [
  _e('MD1', 'Your day on the sun arc', (c) => _live(c, const LiveMedsHome(), const _MedsHome())),
  _e('MD2', 'Taken', (c) => const _Taken()),
  _e('MD3', 'Later', (c) => const _Later()),
  _e('MD4', 'From the doctor', (c) => _live(c, const LiveFromDoctor(), const _FromDoctor())),
  _e('MD5', 'One medicine', (c) => _live(c, const LiveOneMed(), const _OneMed())),
  _e('MD6', 'Add by camera: the strip', (c) => const _AddCamera()),
  _e('MD6-read', 'Add by camera: read back', (c) => const _AddRead()),
  _e('MD6-words', 'Add by camera: the doctor’s words', (c) => _live(c, const LiveAddMed(), const _AddWords())),
  _e('MD6-ask', 'Ask your doctor to add it', (c) => const _AddAskDoctor()),
  _e('RIGHT', 'Is this the right strip?', (c) => const _RightScan()),
  _e('RIGHT-match', 'The right strip: match', (c) => const _RightResult(_Strip.match)),
  _e('RIGHT-brand', 'The right strip: another brand', (c) => const _RightResult(_Strip.brand)),
  _e('RIGHT-no', 'The right strip: doesn’t match', (c) => const _RightResult(_Strip.no)),
  _e('MD7', 'Changing doses', (c) => _live(c, const LiveSteps(), const _Steps())),
  _e('MD8', 'Eye drops and inhalers', (c) => _live(c, const LiveGap(), const _Gap())),
  _e('MD8-set', 'Set the gap your doctor told you', (c) => _live(c, const LiveGapSet(), const _GapSet())),
  _e('MD9', 'Injections', (c) => _live(c, const LiveInjections(), const _Injections())),
  _e('MD10', 'Stock and refill', (c) => _live(c, const LiveStock(), const _Stock())),
  _e('MD12', 'Missed one', (c) => const _Missed()),
  _e('MD11', 'Fam buddy', (c) => const _Buddy()),
  _e('MD13', 'Large type, for Ba', (c) => _live(c, const LiveLargeType(), const _LargeType())),
  _e('MD14', 'Lock screen', (c) => const _MedLock()),
  _e('MD15', 'For the doctor', (c) => _live(c, const LiveTwoWeeks(), const _ForDoctor())),
  _e('MD16', 'Course done', (c) => _live(c, const LiveCourseDone(), const _CourseDone())),
  _e('M2', 'Medicine info', (c) => const _MedInfo()),
];

Widget _bar(BuildContext context, int current) => PorcelainBar(
  current: current,
  onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
  onAsk: () => to(context, 'AI2'),
);

/// The next dose, as the board's front card: the bead, when, how much, whose words.
Widget _nextCard(BuildContext context, {String when = '2:00, after lunch', String what = '1 capsule'}) {
  final c = Porcelain.of(context).colors;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(padding: EdgeInsets.only(top: 6), child: RisoIcon(RisoGlyph.capsule, size: 36)),
      const SizedBox(width: 14),
      Expanded(
        child: Stacked([
          Wrapped([
            KindPill(label: 'Next', palette: PorcelainKind.now.palette(c), now: true),
            Txt.label(when, muted: true),
          ]),
          Txt.title(what),
          const Txt.sub('Amoxicillin 500 · as Dr Mehta wrote on 8 Dec', muted: true),
          Wrapped([
            CapsuleButton(label: 'Taken', icon: RisoGlyph.check, onPressed: () => to(context, 'MD2')),
            CapsuleButton(
              label: 'Later',
              icon: RisoGlyph.clock,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'MD3'),
            ),
          ]),
        ], gap: 8),
      ),
    ],
  );
}

Widget _katori(BuildContext context, {int pills = 2, String line = '1 capsule at 9:02, after breakfast'}) =>
    PorcelainCard(
      color: Porcelain.of(context).colors.surface,
      child: Row(
        children: [
          Katori(pills: pills),
          const SizedBox(width: 14),
          Expanded(child: Stacked([const Txt.row('In the katori'), Txt.sub(line, muted: true)], gap: 2)),
        ],
      ),
    );

class _MedsHome extends StatelessWidget {
  const _MedsHome();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainHomeScaffold(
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
        onPressed: () => to(context, 'MD6'),
      ),
      dateLine: const Row(
        children: [RisoIcon(RisoGlyph.capsule, size: 18), SizedBox(width: 7), Txt.label('Your day', muted: true)],
      ),
      greeting: 'Medicines',
      rolling: RollingText(
        style: PorcelainText.body.copyWith(color: c.muted),
        lines: [('1 of 3 taken today.', c.peachPrint)],
      ),
      stack: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const DayArc(),
          const SizedBox(height: 18),
          FloatStack(
            cards: [
              _nextCard(context),
              Stacked([
                KindPill(label: 'Learned from your ticks', palette: PorcelainKind.later.palette(c)),
                const Txt.title('Move breakfast to 9:00?'),
                const Txt.sub(
                  'You ticked your breakfast dose around 9:10 on 5 of the last 7 days. Nothing moves unless you say yes.',
                  muted: true,
                ),
                Wrapped([
                  CapsuleButton(label: 'Yes, 9:00', onPressed: () {}),
                  CapsuleButton(label: 'Not now', tone: CapsuleTone.white, onPressed: () {}),
                ]),
              ], gap: 8),
            ],
          ),
        ],
      ),
      sections: [
        _katori(context),
        Section(
          'Your medicines',
          child: ListCard(
            children: [
              for (final m in Sample.meds.where((m) => m.howLong != 'when needed'))
                kindRow(
                  m.name,
                  sub: '${m.amount}, ${m.when}, ${m.howLong}',
                  glyph: RisoGlyph.capsule,
                  kind: PorcelainKind.now,
                  onTap: () => to(context, 'MD5'),
                ),
            ],
          ),
        ),
        Section(
          'When needed',
          child: ListCard(
            children: [
              kindRow(
                'Paracetamol 650',
                sub: 'Only if the fever is over 100°F · your last: none today',
                glyph: RisoGlyph.capsule,
                kind: PorcelainKind.now,
                onTap: () => to(context, 'MD5'),
              ),
            ],
          ),
        ),
        Section(
          'More',
          child: ListCard(
            children: [
              kindRow(
                'Stock and refill',
                sub: 'Enough till Saturday',
                glyph: RisoGlyph.records,
                onTap: toId(context, 'MD10'),
              ),
              kindRow('Two weeks, for Dr Mehta', glyph: RisoGlyph.calendar, onTap: toId(context, 'MD15')),
              kindRow(
                'Ba’s day',
                sub: 'Through you',
                glyph: RisoGlyph.fam,
                kind: PorcelainKind.fam,
                onTap: toId(context, 'MD11'),
              ),
              kindRow('Large type', glyph: RisoGlyph.search, onTap: toId(context, 'MD13')),
              kindRow(
                'Is this the right strip?',
                glyph: RisoGlyph.check,
                kind: PorcelainKind.report,
                onTap: toId(context, 'RIGHT'),
              ),
            ],
          ),
        ),
      ],
      caughtUp: 'Doses only ever come from your doctor.',
      bar: _bar(context, 3),
    );
  }
}

class _Taken extends StatelessWidget {
  const _Taken();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Lunch, done.',
    action: dock('Back to your day', () => to(context, 'MD1')),
    children: [
      const DayArc(
        moments: [
          ArcMoment(.12, '8:00', Bead.taken),
          ArcMoment(.5, '2:00', Bead.taken),
          ArcMoment(.86, '9:00', Bead.next),
        ],
        now: .52,
      ),
      const SizedBox(height: 18),
      PorcelainCard(
        hero: true,
        child: Stacked([
          const Txt.title('1 capsule, into the katori'),
          TakenPill(label: 'Taken at 1:41', onUndo: () {}),
          const Txt.sub('Next: dinner at 8:30. Undo stays for 12 hours.', muted: true),
        ], gap: 10),
      ),
      const SizedBox(height: 14),
      _katori(context, pills: 3, line: '2 doses today, at 9:02 and 1:41'),
    ],
  );
}

class _Later extends StatelessWidget {
  const _Later();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _MedsHome(),
    title: 'Later',
    child: Stacked([
      const Txt('One nudge at about 2:20. That’s when you usually tick, about 20 minutes after a reminder.'),
      const Pick<int>(options: [(0, 'At my usual time'), (30, 'In 30 minutes'), (60, 'In an hour')], initial: 0),
      const Txt.caption('It waits at the top of your day. Nobody else is told, unless you set a fam buddy.'),
      dock('Remind me later', () => back(context), icon: RisoGlyph.clock),
    ], gap: 14),
  );
}

class _FromDoctor extends StatelessWidget {
  const _FromDoctor();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'From the doctor',
      onBack: () => back(context),
      hero: Stacked([
        KindPill(label: 'From Dr Mehta', palette: PorcelainKind.visit.palette(c)),
        const Txt.title('A new prescription'),
        const Txt.sub(
          'Signed today at 10:52 · Shalby Hospital. Check they look right; reminders start after.',
          muted: true,
        ),
      ], gap: 8),
      sections: [
        Section(
          'Waiting to be placed',
          child: ListCard(
            children: [
              for (final m in Sample.meds)
                ListRow(
                  title: m.name,
                  subtitle: '${m.amount}, ${m.when}, ${m.howLong}',
                  leading: const BeadDot(Bead.open),
                ),
            ],
          ),
        ),
        Section(
          'From City Hospital, through ABHA',
          child: ListCard(
            children: [
              ListRow(
                title: 'Paracetamol 500',
                subtitle: '1 tablet when needed, as Dr Shah wrote on 2 Dec',
                leading: const BeadDot(Bead.open),
                below: StatePill('Two prescriptions name it', tone: Tone.warning),
              ),
            ],
          ),
        ),
        PorcelainCard(
          child: Stacked([
            const Txt.row('Which one is current?'),
            const Txt.sub('Dr Mehta’s is newer. The other stays in your records.', muted: true),
            const Pick<int>(options: [(0, 'Dr Mehta’s, 8 Dec'), (1, 'Dr Shah’s, 2 Dec')], initial: 0),
          ], gap: 8),
        ),
        const SizedBox(height: 12),
        InfoCard(
          title: 'One line we couldn’t read',
          lines: const ['Ask your doctor when to take this. It isn’t placed on your day until then.'],
          leading: IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
        ),
      ],
      action: dock2('Looks right', () => to(context, 'MD1'), 'Something’s wrong', () => to(context, 'MSG')),
    );
  }
}

class _OneMed extends StatelessWidget {
  const _OneMed();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Amoxicillin 500',
      onBack: () => back(context),
      hero: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: c.peach, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: const RisoIcon(RisoGlyph.capsule, size: 40),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Stacked([
              Txt.caption('Your doctor’s words'),
              Txt.title('1 capsule after breakfast and dinner, for 5 days'),
              Txt.sub('Dr Anjali Mehta · signed 8 December', muted: true),
            ], gap: 4),
          ),
        ],
      ),
      sections: [
        Section(
          'The course',
          child: Stacked([
            BeadLine(count: 10, filled: 3, today: 3, fill: c.mint, size: 16),
            const Txt.caption('3 of 10 · day 2 of 5'),
          ], gap: 8),
        ),
        Section(
          'Your strip',
          child: PorcelainCard(
            child: Stacked([
              const Line2('Left in the strip', '7', bold: true),
              const Txt.sub('Enough till Saturday, the course’s last day.', muted: true),
            ], gap: 6),
          ),
        ),
        Section(
          'Also',
          child: ListCard(
            children: [
              kindRow(
                'Missed one?',
                sub: 'What Dr Mehta wrote',
                glyph: RisoGlyph.clock,
                kind: PorcelainKind.later,
                onTap: toId(context, 'MD12'),
              ),
              kindRow(
                'About this medicine',
                sub: 'From the licensed reference',
                glyph: RisoGlyph.records,
                onTap: toId(context, 'M2'),
              ),
              kindRow(
                'Is this the right strip?',
                glyph: RisoGlyph.check,
                kind: PorcelainKind.report,
                onTap: toId(context, 'RIGHT'),
              ),
            ],
          ),
        ),
        const Section(
          'How it’s going, for Dr Mehta',
          child: PzInput(hint: 'In your words. Only Dr Mehta reads it.', lines: 3),
        ),
      ],
    );
  }
}

class _AddCamera extends StatelessWidget {
  const _AddCamera();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Snap the strip. The QR on the pack first, if it has one.',
    found: 'Read from the pack’s QR. Continue?',
    locked: true,
    bottom: dock2('Continue', () => to(context, 'MD6-read'), 'Type it instead', () => to(context, 'MD6-words')),
  );
}

class _AddRead extends StatelessWidget {
  const _AddRead();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Is this right?',
    action: dock('Looks right, next: the doctor’s words', () => to(context, 'MD6-words')),
    children: [
      const Txt('Read from the strip. Nothing is saved until you say so.', muted: true),
      const SizedBox(height: 16),
      const Stacked([
        ReadField('Name', 'Cetirizine 10 mg', source: 'the pack’s QR'),
        ReadField('Brand', 'Okacet', source: 'the pack’s QR'),
        ReadField('Batch', 'OK24117', source: 'printed'),
        ReadField('Expires', 'Mar 2027', unsure: true, source: 'printed, half hidden'),
      ], gap: 10),
      const SizedBox(height: 14),
      const InfoCard(
        title: 'This strip expired in March 2026?',
        lines: ['Only if the date above is wrong. Check the end of the strip.'],
      ),
    ],
  );
}

class _AddWords extends StatelessWidget {
  const _AddWords();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'What did your doctor say?',
    line: 'In their words. We never fill in a dose.',
    onBack: () => back(context),
    step: 2,
    total: 3,
    body: Stacked([
      const PzInput(hint: 'For example: 1 tablet at night for 5 days', lines: 3, autofocus: true),
      CapsuleButton(
        label: 'Snap the prescription',
        icon: RisoGlyph.records,
        tone: CapsuleTone.white,
        onPressed: () => to(context, 'G9'),
      ),
      const Txt.caption('Over the counter? Add it in your own words, or “as on the pack” if the pack says how.'),
    ], gap: 14),
    action: dock('Add to my day', () => to(context, 'MD1')),
  );
}

class _AddAskDoctor extends StatelessWidget {
  const _AddAskDoctor();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(size: 140, child: RisoIcon(RisoGlyph.capsule, size: 64)),
    title: 'Ask your doctor to add it',
    line: 'This one needs a prescription, and there isn’t one on file. It’s kept in your list, but not on your day until a doctor’s words exist.',
    actions: [
      CapsuleButton(label: 'Message Dr Mehta', onPressed: () => to(context, 'MSG'), expand: true),
      CapsuleButton(
        label: 'Snap a prescription',
        tone: CapsuleTone.white,
        onPressed: () => to(context, 'G9'),
        expand: true,
      ),
    ],
    onClose: () => back(context),
  );
}

class _RightScan extends StatelessWidget {
  const _RightScan();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Scan the strip in your hand. We check it against Dr Mehta’s prescription.',
    found: 'Amoxicillin 500 mg. Checking…',
    locked: true,
    bottom: dock('See the result', () => to(context, 'RIGHT-match')),
  );
}

enum _Strip { match, brand, no }

class _RightResult extends StatelessWidget {
  const _RightResult(this.result);

  final _Strip result;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final (fill, deep, title, line, glyph) = switch (result) {
      _Strip.match => (
        c.mint,
        c.mintDeep,
        'Match',
        'Amoxicillin 500 mg, the medicine and strength Dr Mehta wrote.',
        RisoGlyph.check,
      ),
      _Strip.brand => (
        c.warning,
        c.warningDeep,
        'Same salt and strength, another brand',
        'Mox 500 instead of Novamox 500. Ask your pharmacist if you’re unsure.',
        RisoGlyph.chat,
      ),
      _Strip.no => (
        c.error,
        c.errorDeep,
        'Doesn’t match',
        'This is Azithromycin 500, not what Dr Mehta wrote. Ask your pharmacist before taking it.',
        RisoGlyph.close,
      ),
    };
    return PlainPage(
      title: 'Is this the right strip?',
      action: result == _Strip.match
          ? dock('Done', () => back(context))
          : dock2('Call my pharmacist', () {}, 'Scan again', () => to(context, 'RIGHT')),
      children: [
        PorcelainCard(
          hero: true,
          color: fill,
          child: Stacked([
            Row(
              children: [
                RisoIcon(glyph, size: 28, color: deep),
                const SizedBox(width: 10),
                Expanded(child: Txt.title(title, color: deep)),
              ],
            ),
            Txt(line, color: deep),
          ], gap: 10),
        ),
        const SizedBox(height: 14),
        const Txt.caption('Checked from the pack’s QR and the drug database. We never say a medicine is fine to take.'),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Prednisolone, in steps',
      onBack: () => back(context),
      hero: const Stacked([
        Txt.caption('Today, step 2 of 4'),
        Txt.display('30 mg', tabular: true),
        Txt.sub('After breakfast · exactly as Dr Iyer wrote', muted: true),
      ], gap: 4),
      sections: [
        Section(
          'The steps',
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, (mg, days)) in const [
                  ('40 mg', '5 days'),
                  ('30 mg', '5 days'),
                  ('20 mg', '5 days'),
                  ('10 mg', '3 days'),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: ShapeDecoration(
                      shape: StadiumBorder(side: BorderSide(color: c.hairline)),
                      color: i == 1 ? c.ink : c.card,
                    ),
                    child: Column(
                      children: [
                        Txt.row(mg, color: i == 1 ? c.inkOn : null),
                        Txt.caption(days, color: i == 1 ? c.inkOn : null),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        PorcelainCard(
          color: c.lilac,
          child: Stacked([
            Txt.row('Tomorrow evening', color: c.lilacDeep),
            Txt.sub('From Friday it’s 20 mg. Your reminder changes on its own.', color: c.lilacDeep),
          ], gap: 4),
        ),
        const SizedBox(height: 12),
        const Txt.caption('We follow the doctor’s steps exactly. Nothing is rounded or moved.'),
      ],
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: CountdownRing(
      left: .62,
      child: Stacked([
        FittedBox(fit: BoxFit.scaleDown, child: Txt.display('3:06', tabular: true, center: true)),
        Txt.caption('of 5 minutes', center: true),
      ], gap: 2),
    ),
    title: 'Wait before the next drop',
    line: 'The gap is from your pharmacist’s label. We’ll remind you when it’s time, even with the app closed.',
    actions: [
      CapsuleButton(label: 'Done, both drops', onPressed: () => back(context), expand: true),
      TextLink(label: 'Change the gap', onPressed: () => to(context, 'MD8-set')),
    ],
    onClose: () => back(context),
  );
}

class _GapSet extends StatelessWidget {
  const _GapSet();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'Set the gap your doctor told you',
    line: 'Neither the prescription nor the label says one. We never invent a number.',
    onBack: () => back(context),
    body: const Stacked([
      Pick<int>(options: [(3, '3 minutes'), (5, '5 minutes'), (10, '10 minutes'), (15, '15 minutes')], initial: 5),
      Txt.caption('Not sure? Ask your doctor or pharmacist first.'),
    ], gap: 14),
    action: dock('Save the gap', () => back(context)),
  );
}

class _Injections extends StatelessWidget {
  const _Injections();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Where to give it today',
    onBack: () => back(context),
    hero: const BodyMap(
      sites: [
        Offset(.42, .42),
        Offset(.58, .42),
        Offset(.42, .66),
        Offset(.58, .66),
        Offset(.24, .38),
        Offset(.76, .38),
      ],
      last: 0,
      next: 1,
      height: 280,
    ),
    sections: [
      PorcelainCard(
        child: Stacked([
          const Txt.title('Next: belly, right side'),
          const Txt.sub(
            'Last time: belly, left side, Monday 9:00 pm. Never the same spot twice in a row.',
            muted: true,
          ),
          CapsuleButton(label: 'Given here', icon: RisoGlyph.check, onPressed: () => to(context, 'MD1')),
        ], gap: 8),
      ),
      const SizedBox(height: 12),
      const Txt.caption('The sites are the ones your diabetes educator listed. We only take turns through them.'),
    ],
  );
}

class _Stock extends StatelessWidget {
  const _Stock();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget stock(String name, int days, int total, String line) => PorcelainCard(
      child: Stacked([
        Txt.row(name),
        BeadLine(count: total, filled: days, fill: days <= 5 ? c.warning : c.peach, size: 14),
        Txt.caption(line),
      ], gap: 8),
    );
    return DetailScaffold(
      title: 'Stock and refill',
      onBack: () => back(context),
      hero: Stacked([
        KindPill(label: 'Drafted for you', palette: PorcelainKind.later.palette(c)),
        const Txt.title('A refill for Ba’s tablets'),
        const Txt.sub('5 days left. Apollo Pharmacy, Vastrapur · 30 tablets · ₹186 · today by 6 pm', muted: true),
        Wrapped([
          CapsuleButton(label: 'Approve', onPressed: () => to(context, 'V15')),
          CapsuleButton(label: 'Not now', tone: CapsuleTone.white, onPressed: () {}),
        ]),
      ], gap: 8),
      sections: [
        Section(
          'Days left',
          child: Stacked([
            stock('Amoxicillin 500', 4, 5, 'Exactly enough for the course'),
            stock('Ba: Amlodipine 5', 5, 30, 'Dr Shah’s prescription allows a refill'),
          ], gap: 10),
        ),
        const Txt.caption(
          'Counted from the doses you mark. Never past the end of a course, never without a prescription.',
        ),
      ],
    );
  }
}

class _Missed extends StatelessWidget {
  const _Missed();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Missed your 9:00?',
    action: dock2('Call my pharmacist', () {}, 'Mark taken now', () => to(context, 'MD2')),
    children: [
      const DayArc(
        moments: [
          ArcMoment(.12, '9:00', Bead.open),
          ArcMoment(.5, '2:00', Bead.next),
          ArcMoment(.86, '9:00', Bead.open),
        ],
        now: .4,
      ),
      const SizedBox(height: 18),
      PorcelainCard(
        hero: true,
        child: Stacked([
          const Txt.caption('Dr Mehta wrote'),
          const Txt.title('“If you miss one, take it when you remember, unless the next is within 4 hours.”'),
          const Txt.caption('Her words, from the prescription. We add nothing.'),
        ], gap: 8),
      ),
      const SizedBox(height: 12),
      const Txt.caption('If she had written nothing, you’d see one thing here: call your pharmacist.'),
    ],
  );
}

class _Buddy extends StatelessWidget {
  const _Buddy();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Looking out for Ba',
      onBack: () => back(context),
      hero: Row(
        children: [
          const Initial(Sample.ba, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Stacked([
              const Txt.title('Ba agreed'),
              Row(
                children: [
                  RisoIcon(RisoGlyph.check, size: 18, color: c.mintDeep),
                  const SizedBox(width: 6),
                  const Expanded(child: Txt.label('On her phone, 2 December', muted: true)),
                ],
              ),
            ], gap: 4),
          ),
        ],
      ),
      sections: [
        Section(
          'The rules you both set',
          child: ListCard(
            children: [
              ListRow(title: 'Tell me after', subtitle: '1 hour', trailing: const Txt.label('Change')),
              ListRow(title: 'Which medicines', subtitle: 'Her morning and night tablets'),
              ListRow(title: 'Quiet hours', subtitle: '10 pm to 7 am'),
              ListRow(title: 'Call Ba first', subtitle: 'A gentle call in Gujarati. She agreed.'),
            ],
          ),
        ),
        const Txt.caption('Never for a “when needed” medicine. Ba can change these or stop any time.'),
        const SizedBox(height: 14),
        CapsuleButton(
          label: 'See Ba’s day',
          tone: CapsuleTone.white,
          onPressed: () => to(context, 'MISSED'),
          expand: true,
        ),
      ],
    );
  }
}

class _LargeType extends StatelessWidget {
  const _LargeType();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1.5,
      child: PlainPage(
        back: false,
        action: CapsuleButton(
          label: 'Read it to me',
          icon: RisoGlyph.mic,
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () {},
        ),
        children: [
          Row(
            children: [
              const Expanded(child: Txt.label('Tuesday, 8 December', muted: true)),
              const Initial(Sample.ba, size: 48),
            ],
          ),
          const SizedBox(height: 14),
          const Txt.greeting('Good afternoon, Ba'),
          const SizedBox(height: 18),
          PorcelainCard(
            hero: true,
            child: Stacked([
              const Row(
                children: [
                  RisoIcon(RisoGlyph.capsule, size: 40),
                  SizedBox(width: 14),
                  Expanded(child: Stacked([Txt.label('At 2:00', muted: true), Txt.title('1 tablet')], gap: 2)),
                ],
              ),
              CapsuleButton(label: 'I took it', icon: RisoGlyph.check, large: true, expand: true, onPressed: () {}),
              TakenPill(label: 'Done. Priya knows.', onUndo: () {}),
            ], gap: 14),
          ),
          const SizedBox(height: 14),
          PastelTile(label: 'Call Priya', body: 'Or Papa, Mummy', palette: PorcelainKind.fam.palette(c), onTap: () {}),
        ],
      ),
    );
  }
}

class _MedLock extends StatelessWidget {
  const _MedLock();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainPage(
      ground: c.mindNight,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 70, PorcelainSpace.s5, 40),
        children: [
          Txt.label('Tuesday 8 December', center: true, color: c.inkOn),
          Txt.display('1:58', center: true, color: c.inkOn, tabular: true),
          const SizedBox(height: 30),
          PorcelainCard(
            child: Stacked([
              const Row(
                children: [
                  AMark(size: 22),
                  SizedBox(width: 8),
                  Expanded(child: Txt.label('ApneDoctors · now', muted: true)),
                ],
              ),
              const Txt.row('Your 2:00 one.'),
              Wrapped([
                CapsuleButton(label: 'Taken', icon: RisoGlyph.check, onPressed: () => to(context, 'MD2')),
                CapsuleButton(label: 'In 30 minutes', tone: CapsuleTone.white, onPressed: () {}),
              ]),
            ], gap: 8),
          ),
          const SizedBox(height: 16),
          Txt.caption(
            'The lock screen never names a medicine. Taken works without unlocking; opening the app needs your lock.',
            center: true,
            color: c.inkOn,
          ),
        ],
      ),
    );
  }
}

class _ForDoctor extends StatelessWidget {
  const _ForDoctor();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Two weeks, as they were',
    onBack: () => back(context),
    hero: const Stacked([
      Txt.title('Amoxicillin 500 and ORS'),
      Txt.sub('24 Nov to 7 Dec · 37 taken, 3 taken late, 1 skipped, 1 not marked', muted: true),
    ], gap: 6),
    sections: const [
      DoseGrid([
        ('Breakfast', [1, 1, 1, 2, 1, 1, 0, 1, 1, 1, 1, 2, 1, 1]),
        ('Lunch', [1, 1, 3, 1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1]),
        ('Dinner', [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]),
      ]),
      SizedBox(height: 14),
      Section('Your notes', child: Txt('“Felt sleepy after the lunch one for two days.” · 30 Nov', muted: true)),
    ],
    action: _ShareAction(),
  );
}

class _ShareAction extends StatelessWidget {
  const _ShareAction();

  @override
  Widget build(BuildContext context) =>
      dock2('Share with Dr Mehta', () => to(context, 'APPROVE'), 'Share as text', () {});
}

class _CourseDone extends StatelessWidget {
  const _CourseDone();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FullMoment(
      hero: BeadRing(
        count: 9,
        filled: 9,
        fill: c.mint,
        size: 200,
        child: RisoIcon(RisoGlyph.check, size: 56, color: c.mintDeep),
      ),
      title: 'ORS, done',
      line: '3 days, 9 of 9. It leaves your day now. Any sachets left? Ask your pharmacist what to do with them.',
      actions: [CapsuleButton(label: 'Back to your day', onPressed: () => to(context, 'MD1'), expand: true)],
      onClose: () => back(context),
    );
  }
}

class _MedInfo extends StatelessWidget {
  const _MedInfo();

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Amoxicillin 500',
    onBack: () => back(context),
    hero: const Stacked([
      Txt.caption('Your doctor’s words come first'),
      Txt.title('1 capsule after breakfast and dinner, for 5 days'),
      Txt.sub('Dr Anjali Mehta', muted: true),
    ], gap: 4),
    sections: [
      Section(
        'From the reference',
        child: ListCard(
          indent: 20,
          children: [
            ListRow(title: 'What it is', subtitle: 'Amoxicillin (as trihydrate)'),
            ListRow(title: 'Strength and form', subtitle: '500 mg capsule'),
            ListRow(title: 'Usually taken', subtitle: 'By mouth, with or without food'),
            ListRow(
              title: 'Side effects it lists',
              subtitle: 'Loose stools, feeling sick, a rash. Tell your doctor if you notice anything new.',
            ),
          ],
        ),
      ),
      const Txt.caption(
        'From the licensed drug reference, named here once it’s chosen. Nothing here says whether it’s right for you; your doctor decides.',
      ),
    ],
  );
}
