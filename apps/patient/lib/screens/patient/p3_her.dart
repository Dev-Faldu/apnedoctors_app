// Patient app, part 3: her space (plan/deep/08-her-space.md; look: porcelain/system/6c, board HerSpace). Rose touches
// only. Kept private in her account (founder, 2026-12-22): only she can open it, never in the fam view, never sold; it
// helps make ApneDoctors better only when she turns that on, with her name taken off. Reminders never say "period".
// Every guess is said as a guess, from her own logs. The real app's screens are in `p3_her_live.dart`.
// Lines kept from `features/her/her_deep.dart` still wait for a gynaecologist's review (gynaeReview there).
import 'package:flutter/widgets.dart';

import '../../features/anon/anon.dart' show AnonVia;

import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';
import 'p2_find_book.dart' show Slots;
import 'p3_her_live.dart';
import 'p4_anon_live.dart';

const _part = 'Her space';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// In the real app (a LiveWorld carrying her space) the live screen, with her own rhythm; in the atlas the drawn one.
Widget _live(BuildContext context, Widget live, Widget drawn) => LiveWorld.maybeOf(context)?.her != null ? live : drawn;

final List<ScreenEntry> herScreens = [
  _e('H2', 'Turn on her space', (c) => _live(c, const LiveHerTurnOn(), const _TurnOn())),
  _e('H2-lock', 'Turn on her space: its own lock', (c) => const _OwnLock()),
  _e('H2-backup', 'Turn on her space: on a new phone', (c) => const _Backup()),
  _e('H1', 'Her rhythm', (c) => _live(c, const LiveHerHome(), const _Rhythm())),
  _e('H3', 'Log today', (c) => _live(c, const LiveHerLog(), const _LogToday())),
  _e('H4', 'First period', (c) => _live(c, const LiveHerFirst(), const _FirstPeriod())),
  _e('H5', 'Tell someone', (c) => _live(c, const LiveHerTell(), const _TellSomeone())),
  _e('H6', 'Worth a doctor’s look', (c) => _live(c, const LiveHerWorth(), const _WorthALook())),
  _e('H7', 'Ask anonymously', (c) {
    if (LiveWorld.maybeOf(c)?.anon != null) return const LiveAnonAsk(via: AnonVia.her);
    return _live(c, const LiveHerAsk(), const _AskAnon());
  }),
  _e('H7-check', 'Ask anonymously: what the doctor will see', (c) => const _AskAnonCheck()),
  _e('H8', 'Where are you right now?', (c) => _live(c, const LiveHerWhere(), const _WhereNow())),
  _e('H9', 'Fertile days', (c) => _live(c, const LiveHerFertile(), const _FertileDays())),
  _e('H10', 'After the birth', (c) => _live(c, const LiveHerAfter(), const _AfterBirth())),
  _e('H11', 'Quiet mode, after a loss', (c) => _live(c, const LiveHerGentle(), const _Quiet())),
  _e('H12', 'Your changes', (c) => _live(c, const LiveHerChanges(), const _Changes())),
  _e('H12-sum', 'Your changes, for a doctor', (c) => _live(c, const LiveHerForDoctor(), const _ChangesSummary())),
  _e('H13', 'Yours, only yours', (c) => _live(c, const LiveHerYours(), const _YoursOnly())),
  _e('H14', 'Your safe circle', (c) => _live(c, const LiveHerCircle(), const _SafeCircle())),
  _e('H15', 'The period kit', (c) => _live(c, const LiveHerKit(), const _Kit())),
];

RolePalette _rose(PorcelainColors c) => RolePalette(fill: c.her, deep: c.herDeep, print: c.herDeep);

/// Her ring as the board draws it: 28 day beads, her period days strong, her day big in the middle.
class _Ring extends StatelessWidget {
  const _Ring({this.size = 230, this.marks = const {}, this.caption = 'of your cycle'});

  final double size;
  static const day = 12;
  final Map<int, Color> marks;
  final String caption;

  @override
  Widget build(BuildContext context) => Center(
    child: BeadRing(
      count: 28,
      filled: day,
      today: day - 1,
      strong: 5,
      size: size,
      marks: marks,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [Txt.greeting('Day $day', center: true), Txt.label(caption, muted: true)],
      ),
    ),
  );
}

/// A person in her circle: an initial in a rose circle.
class _RoseFace extends StatelessWidget {
  const _RoseFace(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.her, shape: BoxShape.circle),
          child: Txt.title(name.characters.first, color: c.herDeep),
        ),
        const SizedBox(height: 6),
        Txt.label(name),
      ],
    );
  }
}

Widget _chips(BuildContext context, List<String> labels, {Set<int> on = const {}}) {
  final pal = _rose(Porcelain.of(context).colors);
  return Wrapped([for (var i = 0; i < labels.length; i++) PzChip(labels[i], on: on.contains(i), palette: pal)]);
}

class _TurnOn extends StatelessWidget {
  const _TurnOn();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    step: 1,
    total: 3,
    question: 'A space that’s only yours',
    line: 'Your rhythm, your days, your questions. Only you can open it.',
    onBack: () => back(context),
    body: Stacked([
      PorcelainCard(
        child: Row(
          children: [
            const BeadRing(count: 28, filled: 9, today: 8, strong: 5, size: 96),
            const SizedBox(width: 16),
            Expanded(
              child: Stacked([
                const Txt.row('Only you can see this.'),
                Txt.sub('Not your fam, not anyone who acts for you, not a doctor unless you send it.', muted: true),
              ], gap: 4),
            ),
          ],
        ),
      ),
      ListCard(
        children: [
          ListRow(
            title: 'Kept private in your account',
            subtitle: 'There on a new phone too. Delete it all any time.',
            leading: const RisoIcon(RisoGlyph.lock, size: 28),
          ),
          ListRow(
            title: 'Never in the fam view',
            subtitle: 'Even people who act for you don’t see it',
            leading: const RisoIcon(RisoGlyph.fam, size: 28),
          ),
          ListRow(
            title: 'Quiet on the lock screen',
            subtitle: 'Its reminders say “A note for you.”, nothing more',
            leading: const RisoIcon(RisoGlyph.bell, size: 28),
          ),
        ],
      ),
    ], gap: 14),
    action: dock('Turn it on', () => to(context, 'H2-lock')),
  );
}

class _OwnLock extends StatelessWidget {
  const _OwnLock();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      step: 2,
      total: 3,
      question: 'Give it its own lock',
      line: 'It locks whenever you leave it.',
      onBack: () => back(context),
      body: Stacked([
        const Pick<int>(options: [(0, 'Face or fingerprint'), (1, 'A PIN of its own')], initial: 1),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 4; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < 2 ? c.herDeep : c.card,
                  border: Border.all(color: i < 2 ? c.herDeep : c.hairlineStrong, width: 1.5),
                ),
              ),
          ],
        ),
        const Txt.caption('Not your phone’s PIN. Only you know this one.', center: true),
      ], gap: 14),
      action: dock('Set the lock', () => to(context, 'H2-backup')),
    );
  }
}

class _Backup extends StatelessWidget {
  const _Backup();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    step: 3,
    total: 3,
    question: 'It goes where you go',
    line: 'Kept private in your account, so a new phone has it too. Only you can open it.',
    onBack: () => back(context),
    body: const Stacked([
      PorcelainCard(
        child: Stacked([
          Txt.row('Help make ApneDoctors better?'),
          Txt.sub('Your logs with your name taken off. Off unless you turn it on, here or in your rules.', muted: true),
        ], gap: 4),
      ),
      Txt.caption('Delete it all any time, from Yours, only yours.'),
    ], gap: 12),
    action: dock('Continue', () => to(context, 'H8')),
  );
}

class _Rhythm extends StatelessWidget {
  const _Rhythm();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final rose = _rose(c);
    return DetailScaffold(
      title: 'Her space',
      onBack: () => back(context),
      topRight: KindPill(label: 'Locks when you leave', palette: rose),
      hero: Stacked([
        const _Ring(),
        const Txt.caption('Only you can see this.', center: true),
        const Txt.sub('Next one in about 16 days, a guess from your last 4 cycles.', muted: true, center: true),
        Wrapped([
          CapsuleButton(label: 'It started today', onPressed: () => to(context, 'H3')),
          CapsuleButton(label: 'Log today', tone: CapsuleTone.white, onPressed: () => to(context, 'H3')),
        ]),
      ], gap: 10),
      sections: [
        Section('How’s today?', child: _chips(context, const ['Calm', 'Tired', 'Cramps', 'Low', 'Full of energy'])),
        PorcelainCard(
          color: c.her,
          onTap: () => to(context, 'H7'),
          child: Stacked([
            Txt.label('Anonymous', color: c.herDeep, bold: true),
            Txt.row('Ask a woman doctor. Your name stays hidden.', color: c.herDeep),
          ], gap: 4),
        ),
        const SizedBox(height: 4),
        Section(
          'More for you',
          child: ListCard(
            children: [
              ListRow(title: 'Where are you right now?', subtitle: 'Periods', onTap: toId(context, 'H8')),
              ListRow(title: 'Worth a doctor’s look', subtitle: 'One thing you logged', onTap: toId(context, 'H6')),
              ListRow(title: 'Your likely fertile days', subtitle: 'Off', onTap: toId(context, 'H9')),
              ListRow(
                title: 'Your safe circle',
                subtitle: '181, 112, 14416 and your people',
                onTap: toId(context, 'H14'),
              ),
              ListRow(title: 'The period kit', subtitle: 'In a plain box', onTap: toId(context, 'H15')),
              ListRow(title: 'Yours, only yours', subtitle: 'What’s kept, and where', onTap: toId(context, 'H13')),
            ],
          ),
        ),
      ],
    );
  }
}

class _LogToday extends StatelessWidget {
  const _LogToday();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _Rhythm(),
    title: 'Today',
    child: Stacked([
      const Txt.label('Flow', muted: true),
      _chips(context, const ['Light', 'Medium', 'Heavy', 'Very heavy'], on: {1}),
      const Txt.label('Cramps', muted: true),
      _chips(context, const ['None', 'A little', 'A lot'], on: {1}),
      const Txt.label('What you used', muted: true),
      _chips(context, const ['Pad', 'Cup', 'Period underwear', 'Tampon'], on: {0}),
      dock('Save today', () => back(context)),
    ], gap: 10),
  );
}

class _FirstPeriod extends StatelessWidget {
  const _FirstPeriod();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const BeadRing(count: 28, filled: 1, today: 0, strong: 1, size: 150, child: AMark(size: 44)),
    title: 'It’s here. You’ve got this.',
    line: 'It comes to every girl, in its own time. You haven’t done anything wrong.',
    actions: [
      ListCard(
        children: [
          const ListRow(
            title: 'What’s happening',
            subtitle: 'Your body lets go of a lining it made. A little blood, for a few days, about once a month.',
          ),
          ListRow(
            title: 'What you can use',
            subtitle: 'A pad is the easiest to start with',
            onTap: toId(context, 'H15'),
          ),
          ListRow(title: 'Ask a woman doctor', subtitle: 'Your name stays hidden', onTap: toId(context, 'H7')),
        ],
      ),
      CapsuleButton(label: 'Tell someone you trust', onPressed: () => to(context, 'H5'), expand: true),
    ],
    onClose: () => back(context),
  );
}

class _TellSomeone extends StatelessWidget {
  const _TellSomeone();

  @override
  Widget build(BuildContext context) => SheetScreen(
    behind: const _Rhythm(),
    title: 'Tell someone',
    child: Stacked([
      const Wrap(spacing: 18, children: [_RoseFace(Sample.mumma), _RoseFace('Didi'), _RoseFace('Ms Rao')]),
      const PzInput(initial: 'Mumma, my period started today. Can you help me get pads?', lines: 3),
      const Txt.caption('Change any word. We don’t send anything; you do.'),
      dock2('Send on WhatsApp', () => back(context), 'Send as a text', () => back(context)),
    ], gap: 12),
  );
}

class _WorthALook extends StatelessWidget {
  const _WorthALook();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Worth a doctor’s look',
      onBack: () => back(context),
      hero: Stacked([
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: KindPill(label: 'From your own logs', palette: _rose(c)),
        ),
        const Txt.title('This is worth showing a doctor'),
        const Txt.sub('You logged a very heavy flow in each of your last 3 cycles.', muted: true),
      ], gap: 8),
      sections: [
        Section(
          'A woman doctor’s next tokens',
          child: PorcelainCard(
            child: Stacked([
              const Txt.row('Dr Farah Khan · gynaecologist'),
              const Txt.sub('CIMS Hospital · tomorrow', muted: true),
              const Slots(['10:00', '10:30', '11:15', '4:30'], chosen: 1, taken: {0}),
              CapsuleButton(label: 'Book 10:30', onPressed: () => to(context, 'F7'), expand: true),
            ], gap: 10),
          ),
        ),
        PorcelainCard(
          color: c.sosSoft,
          child: Stacked([
            Txt.row('Very unwell, or bleeding a lot?', color: c.sos),
            CapsuleButton(label: 'Call 108', icon: RisoGlyph.phone, onPressed: () {}),
          ], gap: 10),
        ),
        const SizedBox(height: 10),
        const Txt.caption('From rules gynaecologists wrote. It never names a condition.'),
      ],
    );
  }
}

class _AskAnon extends StatelessWidget {
  const _AskAnon();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'Ask a woman doctor',
    line: 'Your name stays hidden. You see exactly what she’ll see before it goes.',
    onBack: () => back(context),
    body: const Stacked([
      PzInput(
        initial: 'I’m Priya, 24, from Ahmedabad. My periods have been about 40 days apart since March. Is that worth a check?',
        lines: 5,
      ),
      Txt.caption('A verified woman doctor answers. The answer comes back to your space only.'),
    ], gap: 12),
    action: dock('See what she’ll see', () => to(context, 'H7-check')),
  );
}

class _AskAnonCheck extends StatelessWidget {
  const _AskAnonCheck();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    InlineSpan hidden(String what) => WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.stack1),
        child: Txt.sub(what, color: c.muted),
      ),
    );
    return PlainPage(
      title: 'What the doctor will see',
      action: dock2('Send', () => to(context, 'H1'), 'Change it', () => back(context)),
      children: [
        PorcelainCard(
          child: Text.rich(
            TextSpan(
              style: PorcelainText.body.copyWith(color: c.ink, height: 1.7),
              children: [
                const TextSpan(text: 'I’m '),
                hidden('a name'),
                const TextSpan(text: ', '),
                hidden('an age'),
                const TextSpan(text: ', from '),
                hidden('a place'),
                const TextSpan(text: '. My periods have been about 40 days apart since '),
                hidden('a month'),
                const TextSpan(text: '. Is that worth a check?'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Txt.caption('Taken out on your phone, then checked again before it goes. Nothing else is attached.'),
      ],
    );
  }
}

class _WhereNow extends StatelessWidget {
  const _WhereNow();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget stage(String t, String l, {bool on = false}) => ListRow(
      title: t,
      subtitle: l,
      trailing: on ? RisoIcon(RisoGlyph.check, size: 22, color: c.herDeep, printed: false) : null,
    );
    return FlowStepScaffold(
      question: 'Where are you right now?',
      line: 'It shapes your whole app, Today and Discover too. Change it any time.',
      onBack: () => back(context),
      body: Stacked([
        ListCard(
          children: [
            stage('Periods', 'Track, understand, feel better', on: true),
            stage('Trying', 'Your likely fertile days, when you want them'),
            stage('Pregnant', 'Week by week, with your doctor'),
            stage('After birth', 'Your recovery, not only theirs'),
            stage('Menopause', 'Your changes, written down'),
            stage('Rather not say', 'Checks, doctors, safety. Nothing tracked'),
          ],
        ),
        Center(
          child: TextLink(label: 'I lost my pregnancy', onPressed: () => to(context, 'H11')),
        ),
      ], gap: 12),
      action: dock('Done', () => to(context, 'H1')),
    );
  }
}

class _FertileDays extends StatelessWidget {
  const _FertileDays();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Your likely fertile days',
      onBack: () => back(context),
      hero: _Ring(
        size: 210,
        marks: {for (var d = 12; d <= 17; d++) d: c.lilacPrint},
        caption: 'Days 13 to 18, a guess',
      ),
      sections: const [
        PorcelainCard(child: ToggleRow('Show them on my ring', subtitle: 'Off unless you turn it on', on: true)),
        SizedBox(height: 12),
        Txt('A guess from your last 4 cycles, not a promise. It isn’t birth control.'),
        SizedBox(height: 8),
        Txt.caption('Talk to a gynaecologist whenever you’re ready. Trying is a good thing to share.'),
      ],
    );
  }
}

class _AfterBirth extends StatelessWidget {
  const _AfterBirth();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'After the birth',
      onBack: () => back(context),
      hero: Stacked([
        const Txt.title('Week 3'),
        BeadLine(count: 12, filled: 3, today: 2, fill: c.her, size: 14),
        const Txt.caption('Your recovery, not only theirs'),
      ], gap: 8),
      sections: [
        Section('How are you, really?', child: _chips(context, const ['Okay', 'Tired', 'Teary', 'Low', 'Proud'])),
        PorcelainCard(
          color: c.her,
          child: Stacked([
            Txt.row('Low most days? You’re not alone.', color: c.herDeep),
            Txt.sub('Tele-MANAS listens, any time, free.', color: c.herDeep),
            Wrapped([
              CapsuleButton(label: 'Call 14416', icon: RisoGlyph.phone, onPressed: () {}),
              CapsuleButton(label: 'Call 112', tone: CapsuleTone.white, onPressed: () {}),
            ]),
          ], gap: 8),
        ),
        const SizedBox(height: 10),
        Section(
          'From Dr Khan’s plan',
          child: ListCard(
            children: [
              kindRow(
                'Your check-up',
                sub: 'Week 6 · Dr Farah Khan',
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'We’re here',
    children: [
      const PorcelainCard(
        child: Stacked([
          Txt.title('We’re so sorry.'),
          Txt.sub('Everything about pregnancy is put away, across the app. Take all the time you need.', muted: true),
        ], gap: 6),
      ),
      const SizedBox(height: 14),
      ListCard(
        children: [
          ListRow(
            title: 'Talk to someone now',
            subtitle: 'Tele-MANAS 14416, free, any time',
            leading: const RisoIcon(RisoGlyph.phone, size: 28),
            onTap: () {},
          ),
          ListRow(
            title: 'A woman doctor',
            subtitle: 'When you’re ready',
            leading: const RisoIcon(RisoGlyph.care, size: 28),
            onTap: toId(context, 'H7'),
          ),
          ListRow(
            title: 'Tell someone for you',
            subtitle: 'A message you send yourself',
            leading: const RisoIcon(RisoGlyph.chat, size: 28),
            onTap: toId(context, 'H5'),
          ),
        ],
      ),
      const SizedBox(height: 14),
      const PorcelainCard(child: ToggleRow('Quiet mode', subtitle: 'No baby content anywhere in the app', on: true)),
      const SizedBox(height: 10),
      const Txt.caption('Our server only ever sees “quiet: on”, never why.'),
    ],
  );
}

class _Changes extends StatelessWidget {
  const _Changes();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    ListRow change(String t, int days) => ListRow(
      title: t,
      subtitle: 'Logged $days of 7 days',
      below: BeadLine(count: 7, filled: days, fill: c.herDeep, size: 12),
    );
    return DetailScaffold(
      title: 'Your changes',
      onBack: () => back(context),
      hero: const Stacked([
        Txt.title('This week'),
        Txt.sub('Four taps a day, only what you choose to log.', muted: true),
      ], gap: 4),
      sections: [
        ListCard(children: [change('Hot flushes', 4), change('Slept badly', 3), change('Mood up and down', 2)]),
        const SizedBox(height: 12),
        CapsuleButton(label: 'Take this to a doctor', onPressed: () => to(context, 'H12-sum'), expand: true),
      ],
    );
  }
}

class _ChangesSummary extends StatelessWidget {
  const _ChangesSummary();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget line(String a, String b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Txt.sub(a)),
        const SizedBox(width: 12),
        Txt.sub(b, bold: true, tabular: true),
      ],
    );
    return DetailScaffold(
      title: 'For your doctor',
      onBack: () => back(context),
      hero: Stacked([
        const Txt.caption('From your own logs, September to December 2026'),
        Container(height: 1, color: c.hairline),
        line('Hot flushes', '41 days of 92'),
        line('Slept badly', '33 days of 92'),
        line('Mood up and down', '19 days of 92'),
        line('Periods logged', '2, 61 days apart'),
        Container(height: 1, color: c.hairline),
        const Txt.caption('Only what you logged. No words of ours about what it means.'),
      ], gap: 10),
      sections: [dock2('Share it', () {}, 'Show it full screen', () {})],
    );
  }
}

class _YoursOnly extends StatelessWidget {
  const _YoursOnly();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Yours, only yours',
      onBack: () => back(context),
      hero: const Txt.sub('Where your space lives, and who can see it.', muted: true),
      sections: [
        ListCard(
          children: [
            const ListRow(
              title: 'Private, in your account',
              subtitle: 'Only you can open it. It’s there on a new phone too.',
              leading: RisoIcon(RisoGlyph.lock, size: 28),
            ),
            const ListRow(
              title: 'Never sold, never for ads',
              subtitle: 'Better ApneDoctors only if you turn it on, your name taken off',
              leading: RisoIcon(RisoGlyph.records, size: 28),
            ),
            const ListRow(
              title: 'Ever sent from it',
              subtitle: 'One anonymous question, stripped, on 2 Dec',
              leading: RisoIcon(RisoGlyph.forward, size: 28),
            ),
            Pressable(
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Stacked([
                  Txt.row('Delete everything', color: c.errorDeep),
                  Txt.sub('From your account, for good. It can’t be undone.', muted: true),
                ], gap: 2),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SafeCircle extends StatelessWidget {
  const _SafeCircle();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    ListRow helpline(String n, String who) =>
        ListRow(title: who, subtitle: n, leading: const RisoIcon(RisoGlyph.phone, size: 28), onTap: () {});
    return DetailScaffold(
      title: 'Your safe circle',
      onBack: () => back(context),
      hero: const Wrap(
        spacing: 18,
        runSpacing: 12,
        children: [_RoseFace(Sample.mumma), _RoseFace('Didi'), _RoseFace('Ananya')],
      ),
      sections: [
        PorcelainCard(
          color: c.her,
          child: Stacked([
            Txt.label('Your “I need you” message', color: c.herDeep, bold: true),
            Txt.row('I need you. Can you call me now?', color: c.herDeep),
            CapsuleButton(label: 'Send to all three', onPressed: () {}),
          ], gap: 8),
        ),
        const SizedBox(height: 4),
        Section(
          'One tap to call',
          child: ListCard(
            children: [
              helpline('181', 'Women’s helpline'),
              helpline('112', 'Emergency'),
              helpline('14416', 'Tele-MANAS, someone to talk to'),
            ],
          ),
        ),
        const Txt.caption('Your people are kept on this phone. You send the message yourself.'),
      ],
    );
  }
}

class _Kit extends StatelessWidget {
  const _Kit();

  @override
  Widget build(BuildContext context) {
    final pal = _rose(Porcelain.of(context).colors);
    Widget product(String t, String l, {bool on = false}) => PorcelainCard(
      child: Row(
        children: [
          Expanded(child: Stacked([Txt.row(t), Txt.sub(l, muted: true)], gap: 2)),
          const SizedBox(width: 12),
          PzChip(on ? 'Added' : 'Add', on: on, palette: pal),
        ],
      ),
    );
    return DetailScaffold(
      title: 'The period kit',
      onBack: () => back(context),
      hero: const Row(
        children: [
          RisoIcon(RisoGlyph.lock, size: 28),
          SizedBox(width: 12),
          Expanded(child: Txt.sub('A plain box with a neutral name. The order lives here only, not in Care.')),
        ],
      ),
      sections: [
        product('Pads', 'Day and night, your pick', on: true),
        const SizedBox(height: 10),
        product('Period underwear', 'Washed and worn again'),
        const SizedBox(height: 10),
        product('A cup', 'Used again for years'),
        const SizedBox(height: 14),
        const SoonCard(
          title: 'Plain-box delivery switches on soon',
          line: 'It needs a pharmacy partner who sends plain boxes, and payments.',
        ),
      ],
    );
  }
}
