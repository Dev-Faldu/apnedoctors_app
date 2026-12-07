// Patient app, part 1: opening and getting in (plan/deep/01-getting-in.md; how each looks: porcelain/system/6a).
// Screens already built for real (Welcome, the number, the code, About you, under 13) are used as they are; the rest
// are drawn here with sample people until their backend is wired.
import 'package:flutter/widgets.dart';

import '../../features/about_you/basics.dart';
import '../../features/about_you/pz_about.dart';
import '../../features/get_started/code_verifier.dart';
import '../../features/get_started/pz_code.dart';
import '../../features/get_started/pz_number.dart';
import '../../features/welcome/pz_welcome.dart';
import '../../shared/indian_phone.dart';
import '../atlas.dart';
import '../kit.dart';
import '../sample.dart';
import 'p1_home_ask.dart';

const _part = 'Opening and getting in';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> gettingInScreens = [
  _e('OP1', 'Splash', (c) => const _Splash()),
  _e(
    'OP2',
    'Welcome',
    (c) => PzWelcome(
      start: PzWelcomeStart.returning,
      onGetStarted: () => to(c, 'G3'),
      onSignIn: () => to(c, 'G6'),
      onForDoctors: () => to(c, 'PR0'),
    ),
  ),
  _e(
    'G3',
    'Sign up: your number',
    (c) => PzNumberScreen(
      onBack: () => back(c),
      openCode: (_) async {
        to(c, 'G4');
        return null;
      },
    ),
  ),
  _e(
    'G4',
    'Enter the code',
    (c) => PzCodeScreen(
      arrival: CodeArrival(phone: const PhoneOk('9876543210'), sentAt: DateTime(2026, 12, 8, 9)),
      onBack: () => back(c),
      onVerified: () => to(c, 'G7'),
    ),
  ),
  _e('TI', 'Talk instead', (c) => const _TalkInstead()),
  _e('G7', 'Your name', (c) => const PzAboutScreen()),
  _e(
    'BM',
    'Born: month and year',
    (c) => const PzAboutScreen(
      draft: BasicsDraft(step: 'birth', first: 'Priya', last: 'Sharma'),
    ),
  ),
  _e(
    'GN',
    'Gender',
    (c) => const PzAboutScreen(
      draft: BasicsDraft(step: 'gender', first: 'Priya', last: 'Sharma', month: 3, year: 2004),
    ),
  ),
  _e('G12', 'Under 13', (c) => const PzSeeYouAt13()),
  _e('G11', 'A parent says yes (the teen)', (c) => const _ParentAsk()),
  _e('PP', "The parent's phone", (c) => const _ParentPhone()),
  _e('G10', 'Your rules', (c) => const _Rules()),
  _e('G8', 'Your health', (c) => const _Health()),
  _e('G9', 'Snap all your strips', (c) => const _SnapStrips()),
  _e('G9-read', 'Your strips, read back', (c) => const _StripsRead()),
  _e('G9-call', 'Who to call', (c) => const _WhoToCall()),
  _e('MD17', 'Tell us your day', (c) => const _YourDay()),
  _e('G13', 'ABHA: find or make', (c) => const _Abha()),
  _e('G14', 'ABHA address and your records', (c) => const _AbhaAddress()),
  _e('HT', 'Your health, put together', (c) => const _PutTogether()),
  _e('G15', 'Connect your apps', (c) => const _ConnectApps()),
  _e('AP', 'What your assistant may do', (c) => const _AssistantMay()),
  _e('G16', 'Notifications', (c) => const _Notifications()),
  _e('EN', 'Entering the app', (c) => const _Entering()),
  _e('G17', 'Today, first time', (c) => const TodayHome(mode: TodayMode.firstTime)),
  _e('G5', 'Welcome back', (c) => const _WelcomeBack()),
  _e('G6', 'Sign in', (c) => PzNumberScreen(door: Door.signIn, onBack: () => back(c))),
  _e('G6-none', 'Sign in: no account yet', (c) => const _NoAccount()),
  _e('G18', 'Hospital landing', (c) => const _HospitalLanding()),
  _e('G19', 'I have a token already', (c) => const _HaveToken()),
  _e('V4', 'Type the hospital code', (c) => const _HospitalCode()),
  _e('LP', 'Location permission', (c) => const _Location()),
  _e('CP', 'Camera permission', (c) => const _Camera()),
  _e('CP-refused', 'Camera refused', (c) => const _CameraRefused()),
];

// --------------------------------------------------------------------------------------------------------- opening

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: () => to(context, 'OP2'),
      semanticLabel: 'ApneDoctors. Tap to open Welcome',
      child: ColoredBox(
        color: c.surface,
        child: const Center(child: AMark(size: 96)),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------ talk instead

class _TalkInstead extends StatelessWidget {
  const _TalkInstead();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Tell me about you',
    action: dock2('Check each one', () => to(context, 'G7'), 'Type instead', () => back(context)),
    children: [
      const Center(child: ACircle(size: 120, child: AMark(size: 64))),
      const SizedBox(height: 18),
      const Txt.sub('Listening. Say it the way you would to a friend.', muted: true, center: true),
      const SizedBox(height: 16),
      PorcelainCard(
        child: Txt(
          '“I’m Priya Sharma, born March 2004. I’m allergic to penicillin. '
          'I take a vitamin D every Sunday. Call my mumma if anything happens.”',
        ),
      ),
      const SizedBox(height: 18),
      const Section(
        'What I heard',
        child: Stacked([
          ReadField('First name', 'Priya', source: 'you said “I’m Priya Sharma”'),
          ReadField('Born', 'March 2004', source: 'you said “born March 2004”'),
          ReadField('Allergies', 'Penicillin', source: 'you said “allergic to penicillin”'),
          ReadField('Medicines', 'Vitamin D, Sundays', unsure: true, source: 'you said “a vitamin D every Sunday”'),
          ReadField('Who to call', 'Mumma', source: 'you said “call my mumma”'),
        ], gap: 10),
      ),
      const SizedBox(height: 12),
      const Txt.caption('Nothing is saved until you check each one, one screen at a time.'),
    ],
  );
}

// ------------------------------------------------------------------------------------------------ a parent's yes

class _ParentAsk extends StatelessWidget {
  const _ParentAsk();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    step: 5,
    total: 5,
    question: 'A grown-up says yes',
    line: 'You’re 16, so a parent or guardian says yes before chats with doctors, medicines or posts.',
    action: dock2('Send on WhatsApp', () => to(context, 'PP'), 'Send as a text', () => to(context, 'PP')),
    body: Stacked([
      const PzInput(hint: 'Their mobile number', initial: '98250 ••• 41', icon: RisoGlyph.phone),
      const StatusLine(steps: [('Asked', 'Just now'), ('Sent', null), ('Their yes', null)], current: 1),
      InfoCard(
        title: 'While you wait, you can already',
        lines: const ['Book visits with them', 'Keep your records', 'Fill your emergency card'],
        leading: const IconCircle(glyph: RisoGlyph.check, kind: PorcelainKind.report),
      ),
      const Txt.caption('They see what they approve and what’s done for you. Your private space stays yours.'),
    ]),
  );
}

class _ParentPhone extends StatelessWidget {
  const _ParentPhone();

  @override
  Widget build(BuildContext context) => PlainPage(
    back: false,
    title: 'Rohan, 16, is asking for your yes',
    action: dock2('Yes, I agree', () => to(context, 'G10'), 'Not this time', () => back(context)),
    children: [
      const Txt.sub('ApneDoctors · opened from the link Rohan sent', muted: true),
      const SizedBox(height: 16),
      Section(
        'A yes lets him',
        child: ListCard(
          children: [
            kindRow('Chat with verified doctors', glyph: RisoGlyph.chat, kind: PorcelainKind.visit),
            kindRow('Get medicines a doctor writes', glyph: RisoGlyph.capsule, kind: PorcelainKind.report),
            kindRow('Post in Discover', glyph: RisoGlyph.discover, kind: PorcelainKind.later),
          ],
        ),
      ),
      Section(
        'It never shows you',
        child: ListCard(
          children: [
            kindRow('His private space', glyph: RisoGlyph.lock, kind: PorcelainKind.fam),
            kindRow('Questions he asks anonymously', glyph: RisoGlyph.lock, kind: PorcelainKind.fam),
            kindRow('What he says in a consult', glyph: RisoGlyph.lock, kind: PorcelainKind.fam),
          ],
        ),
      ),
      const Section(
        'Check it’s you',
        child: PzInput(hint: 'The code sent to +91 98250 ••• 41', icon: RisoGlyph.lock),
      ),
      const Section('I am his', child: Pick<int>(options: [(0, 'Mother'), (1, 'Father'), (2, 'Guardian')], initial: 0)),
      const Txt.caption(
        'Your yes, the time and this notice’s version are kept so it can be shown later. It ends on his 18th birthday.',
      ),
    ],
  );
}

// ----------------------------------------------------------------------------------------------------- your rules

class _Rules extends StatelessWidget {
  const _Rules();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    step: 5,
    total: 5,
    question: 'Your health, your rules',
    line: 'Four promises. Read them, then say yes.',
    action: dock('I agree', () => to(context, 'G8')),
    body: Stacked([
      for (final (glyph, kind, title, why, means) in const [
        (
          RisoGlyph.lock,
          PorcelainKind.fam,
          'Your records are yours',
          'Only you, and the doctors you choose, can open them.',
          'Even our team can’t read them. A doctor sees them only during a visit you booked, and only what you shared.',
        ),
        (
          RisoGlyph.records,
          PorcelainKind.report,
          'We ask before anyone sees',
          'A doctor sees your card only when you share it, for that visit.',
          'Each share has a doctor, a reason and an end. Your list of who looked is in You.',
        ),
        (
          RisoGlyph.check,
          PorcelainKind.visit,
          'Nothing is sold',
          'We never sell or rent what you tell us. Not now, not later.',
          'No advertiser, insurer or employer gets your health data from us.',
        ),
        (
          RisoGlyph.close,
          PorcelainKind.later,
          'Leave any time',
          'Download everything, or delete it. Erased 30 days after you ask.',
          'For 30 days you can change your mind and keep your account. Then it’s erased.',
        ),
      ])
        PorcelainCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconCircle(glyph: glyph, kind: kind),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Txt.row(title),
                    const SizedBox(height: 4),
                    Txt.sub(why, muted: true),
                    WhyLink(means, label: 'What does this mean?'),
                  ],
                ),
              ),
            ],
          ),
        ),
      const Section(
        'Only if you want',
        child: ListCard(
          indent: 16,
          children: [
            ToggleRow('Help us make ApneDoctors better', subtitle: 'How the app is used, never your health'),
            ToggleRow('Help research', subtitle: 'Only with names removed, only for approved studies'),
          ],
        ),
      ),
      TextLink(label: 'Read the privacy notice (version 3)', onPressed: () {}),
    ]),
  );
}

// ----------------------------------------------------------------------------------------------------- your health

class _Health extends StatelessWidget {
  const _Health();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Your health',
    line: 'For your emergency card. Skip anything you don’t know.',
    action: dock('Continue', () => to(context, 'G9')),
    footer: TextLink(label: 'Skip for now', onPressed: () => to(context, 'G9')),
    body: Stacked([
      Section(
        'Blood group',
        child: Wrapped([
          for (final g in const ['A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−', 'Not sure'])
            PzChip(g, on: g == 'B+', kind: PorcelainKind.now),
        ]),
      ),
      Section(
        'Allergies',
        child: Stacked([
          const PzInput(hint: 'Type one, like penicillin', initial: 'penicilin', icon: RisoGlyph.search),
          PorcelainCard(
            color: Porcelain.of(context).colors.lilac,
            child: Row(
              children: [
                const Expanded(child: Txt.sub('Did you mean penicillin?')),
                CapsuleButton(label: 'Yes', onPressed: () {}, tone: CapsuleTone.white),
              ],
            ),
          ),
          const Wrapped([
            PzChip('Peanuts', on: true, kind: PorcelainKind.now),
            PzChip('Dust', on: true, kind: PorcelainKind.now),
          ]),
        ], gap: 10),
      ),
      const Section('What a doctor told you', child: PzInput(hint: 'In your own words', lines: 3)),
    ]),
  );
}

// ------------------------------------------------------------------------------------------- medicines and who to call

class _SnapStrips extends StatelessWidget {
  const _SnapStrips();

  @override
  Widget build(BuildContext context) => CameraScaffold(
    hint: 'Hold each strip flat, the name facing you',
    found: 'This is a strip. Next one?',
    counter: '2 strips',
    locked: true,
    bottom: dock2('Done, read them', () => to(context, 'G9-read'), 'I don’t take any', () => to(context, 'G9-call')),
  );
}

class _StripsRead extends StatelessWidget {
  const _StripsRead();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Your strips',
    action: dock('These are right', () => to(context, 'G9-call')),
    children: [
      const Txt.sub('Check what we read. Nothing is saved until you say so.', muted: true),
      const SizedBox(height: 14),
      PorcelainCard(
        child: Stacked([
          const Txt.row('Strip 1'),
          const ReadField('Name', 'Amoxicillin 500', source: 'the front of the strip'),
          const ReadField('Batch', 'AMX2311', source: 'the back, bottom left'),
          const ReadField('Expiry', 'Sep 2027', unsure: true, source: 'the back, faint print'),
          const Txt.label('How you take it, as your doctor told you'),
          const Wrapped([PzChip('Morning', on: true), PzChip('Night', on: true), PzChip('Not sure: ask your doctor')]),
        ], gap: 10),
      ),
      const SizedBox(height: 12),
      PorcelainCard(
        child: Stacked([
          const Txt.row('Strip 2'),
          const ReadField('Name', 'Paracetamol 650', source: 'the front of the strip'),
          const ReadField('Expiry', 'Jan 2028', source: 'the back'),
          const Txt.label('How you take it, as your doctor told you'),
          const Wrapped([PzChip('When needed', on: true), PzChip('Not sure: ask your doctor')]),
        ], gap: 10),
      ),
      const SizedBox(height: 12),
      const Txt.caption('Not sure how you take one? It stays off your day until your doctor says.'),
    ],
  );
}

class _WhoToCall extends StatelessWidget {
  const _WhoToCall();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Who should we call?',
    line: 'If something happens, your card shows them first.',
    action: dock('Continue', () => to(context, 'MD17')),
    body: Stacked([
      FieldCapsule(label: 'Choose from your contacts', icon: RisoGlyph.fam, onTap: () {}),
      ListCard(
        children: [
          personRow(
            Sample.mumma,
            sub: '+91 98250 ••• 41 · chosen',
            trailing: const StatePill('First', tone: Tone.done),
          ),
          personRow('Papa', sub: '+91 98790 ••• 07'),
        ],
      ),
      const Txt.caption('Only their name and number go on your card. We never message them without you.'),
    ]),
  );
}

// ---------------------------------------------------------------------------------------------------------- your day

class _YourDay extends StatelessWidget {
  const _YourDay();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Tell us your day',
    line: 'Three times, so medicines and quiet hours fit your life.',
    action: dock('Continue', () => to(context, 'G13')),
    body: Stacked([
      ListCard(
        indent: 16,
        children: [
          for (final (q, a) in const [
            ('When do you wake?', '7:00 am'),
            ('Breakfast', '8:00 am'),
            ('When’s lunch?', '1:30 pm'),
            ('Dinner', '8:30 pm'),
            ('When do you sleep?', '11:00 pm'),
          ])
            ListRow(title: q, subtitle: a, onTap: () {}),
        ],
      ),
      CapsuleButton(
        label: 'Use my phone’s sleep times',
        icon: RisoGlyph.moon,
        tone: CapsuleTone.white,
        onPressed: () {},
      ),
      const Txt.caption('Read once, only with your yes. Night shift? Your day can cross midnight.'),
    ]),
  );
}

// -------------------------------------------------------------------------------------------------------------- ABHA

class _Abha extends StatelessWidget {
  const _Abha();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Your ABHA',
    line: 'India’s health ID. It brings your records from hospitals into one place.',
    action: dock('Find my ABHA', () => to(context, 'G14')),
    footer: TextLink(label: 'Later', onPressed: () => to(context, 'HT')),
    body: Stacked([
      PorcelainCard(
        onTap: () => to(context, 'G14'),
        child: Row(
          children: [
            const IconCircle(glyph: RisoGlyph.phone, kind: PorcelainKind.visit),
            const SizedBox(width: 14),
            const Expanded(
              child: Stacked([Txt.row('Find it by mobile'), Txt.sub('A code to +91 98••• ••210', muted: true)], gap: 4),
            ),
          ],
        ),
      ),
      PorcelainCard(
        onTap: () => to(context, 'G14'),
        child: Row(
          children: [
            const IconCircle(glyph: RisoGlyph.plus, kind: PorcelainKind.report),
            const SizedBox(width: 14),
            const Expanded(
              child: Stacked([
                Txt.row('Make one with Aadhaar'),
                Txt.sub('A code to the number on your Aadhaar', muted: true),
              ], gap: 4),
            ),
          ],
        ),
      ),
      const Txt.caption('We never keep your Aadhaar number.'),
    ]),
  );
}

class _AbhaAddress extends StatelessWidget {
  const _AbhaAddress();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Your ABHA address',
    action: dock('Bring in my records', () => to(context, 'HT')),
    children: [
      const PzInput(hint: 'Pick an address', initial: 'priya.sharma04@abdm', big: true),
      const SizedBox(height: 10),
      const Wrapped([
        PzChip('priya.sharma04@abdm', on: true, kind: PorcelainKind.report),
        PzChip('priyasharma.amd@abdm', kind: PorcelainKind.report),
        PzChip('sharmapriya@abdm', kind: PorcelainKind.report),
      ]),
      const SizedBox(height: 6),
      const Txt.caption('All three are free.'),
      Section(
        'Bring in my records',
        child: InfoCard(
          title: 'You’re asking for',
          lines: const [
            'From: Shalby Hospital, Neuberg Supratech',
            'Kinds: visit notes, prescriptions, lab reports',
            'From the last 2 years, for this account',
            'You can take this back any time',
          ],
          leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
        ),
      ),
    ],
  );
}

class _PutTogether extends StatelessWidget {
  const _PutTogether();

  @override
  Widget build(BuildContext context) => PlainPage(
    title: 'Your health, put together',
    action: dock('Done', () => to(context, 'G15')),
    children: [
      const Txt.sub('Tick what’s right. Nothing joins your records until you do.', muted: true),
      const SizedBox(height: 14),
      for (final (title, from, kind, glyph, extra) in const [
        ('Visit with Dr Anjali Mehta', 'Shalby Hospital · 12 Mar 2026', PorcelainKind.visit, RisoGlyph.ticket, null),
        (
          'Blood test, 6 values',
          'Neuberg Supratech · 14 Mar 2026',
          PorcelainKind.report,
          RisoGlyph.tube,
          '2 copies, merged',
        ),
        ('Amoxicillin 500', 'Prescription · Dr Anjali Mehta', PorcelainKind.now, RisoGlyph.capsule, null),
        ('Allergy: penicillin', 'Your own words · today', PorcelainKind.fam, RisoGlyph.records, null),
      ]) ...[
        PorcelainCard(
          child: Stacked([
            Row(
              children: [
                IconCircle(glyph: glyph, kind: kind),
                const SizedBox(width: 14),
                Expanded(child: Stacked([Txt.row(title), Txt.sub(from, muted: true)], gap: 4)),
              ],
            ),
            if (extra != null) StatePill(extra, tone: Tone.info),
            Wrapped([
              CapsuleButton(label: 'Tick', icon: RisoGlyph.check, onPressed: () {}),
              CapsuleButton(label: 'Fix', tone: CapsuleTone.white, onPressed: () {}),
              CapsuleButton(label: 'Remove', tone: CapsuleTone.white, onPressed: () {}),
            ]),
          ], gap: 12),
        ),
        const SizedBox(height: 12),
      ],
    ],
  );
}

class _ConnectApps extends StatelessWidget {
  const _ConnectApps();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Connect your apps',
    line: 'Each kind on its own switch. Off unless you turn it on.',
    action: dock('Continue', () => to(context, 'AP')),
    footer: TextLink(label: 'Not now', onPressed: () => to(context, 'AP')),
    body: const ListCard(
      indent: 16,
      children: [
        ToggleRow('Steps', subtitle: 'Health Connect, Google Fit'),
        ToggleRow('Sleep', subtitle: 'Health Connect, your watch'),
        ToggleRow('Heart rate', subtitle: 'Your watch'),
        ToggleRow('Blood pressure', subtitle: 'Omron Connect'),
        ToggleRow('Glucose', subtitle: 'Accu-Chek, OneTouch Reveal'),
      ],
    ),
  );
}

class _AssistantMay extends StatelessWidget {
  const _AssistantMay();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'What your assistant may do',
    line: 'Change any of these later in You.',
    action: dock('Continue', () => to(context, 'G16')),
    body: Stacked([
      for (final (what, start) in const [
        ('Read your records', 1),
        ('Book visits', 1),
        ('Draft payments', 1),
        ('Message doctors for you', 0),
        ('Call your fam', 0),
      ])
        PorcelainCard(
          child: Stacked([
            Txt.row(what),
            Pick<int>(options: const [(0, 'Off'), (1, 'Ask first'), (2, 'Allowed')], initial: start),
          ], gap: 10),
        ),
      const Txt.caption('Paying always asks you, whatever this says.'),
    ]),
  );
}

// ------------------------------------------------------------------------------------------------- notifications

class _Notifications extends StatelessWidget {
  const _Notifications();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'A nudge, never a nag',
      line: 'This is how they look on your lock screen. Private ones never say what they’re about.',
      action: dock('Turn on notifications', () => to(context, 'EN')),
      footer: TextLink(label: 'Not now', onPressed: () => to(context, 'EN')),
      body: Stacked([
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.mindNight, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
          child: Stacked([
            Txt.display('9:41', color: c.inkOn, center: true, tabular: true),
            for (final (t, s) in const [
              ('ApneDoctors', 'Your 8:30 one.'),
              ('ApneDoctors', 'Token 4 at 10:30 am.'),
              ('ApneDoctors', 'A note for you.'),
            ])
              PorcelainCard(child: Stacked([Txt.label(t, muted: true), Txt.sub(s)], gap: 2)),
          ], gap: 10),
        ),
        const ListCard(
          indent: 16,
          children: [
            ToggleRow('Visits and tokens', on: true),
            ToggleRow('Medicine times', on: true),
            ToggleRow('Fam', on: true),
            ToggleRow('Handled for you', on: true),
          ],
        ),
        const InfoCard(title: 'Quiet hours', lines: ['11 pm to 7 am, from your sleep time']),
      ]),
    );
  }
}

class _Entering extends StatelessWidget {
  const _Entering();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const BeadRing(count: 24, filled: 24, size: 200, child: AMark(size: 72)),
    title: 'Your brief is ready',
    line: 'Three useful things, from what you told us.',
    actions: [dock('Open Today', () => to(context, 'G17'))],
  );
}

// --------------------------------------------------------------------------------------------- coming back, signing in

class _WelcomeBack extends StatelessWidget {
  const _WelcomeBack();

  @override
  Widget build(BuildContext context) => PlainPage(
    back: false,
    title: 'Welcome back',
    action: dock2(
      'Unlock with fingerprint',
      () => to(context, 'TODAY'),
      'Use another account',
      () => to(context, 'G6'),
    ),
    children: [
      PorcelainCard(
        hero: true,
        child: Row(
          children: [
            const Initial(Sample.me, size: 64),
            const SizedBox(width: 16),
            Expanded(
              child: Stacked([
                const Txt.title(Sample.meFull),
                Txt.sub(Sample.phone, muted: true, tabular: true),
              ], gap: 4),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const Txt.sub(
        'Your fingerprint opens it on this phone. If it’s been a while, we’ll send a code instead.',
        muted: true,
      ),
      const SizedBox(height: 8),
      TextLink(label: 'Not you? Remove from this phone', onPressed: () {}),
    ],
  );
}

class _NoAccount extends StatelessWidget {
  const _NoAccount();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(child: AMark(size: 64)),
    title: 'No account on this number yet',
    line: 'It’s your number, so you can set one up now. It takes about two minutes.',
    onClose: () => back(context),
    actions: [dock2('Set one up', () => to(context, 'G7'), 'Use another number', () => back(context))],
  );
}

// ------------------------------------------------------------------------------------------------ from a hospital

class _HospitalLanding extends StatelessWidget {
  const _HospitalLanding();

  @override
  Widget build(BuildContext context) {
    final p = Sample.places.first;
    return DetailScaffold(
      title: p.name,
      onBack: () => back(context),
      action: dock('Book with them', () => to(context, 'G3')),
      hero: Stacked([
        Row(
          children: [
            const LiveDot(),
            const SizedBox(width: 8),
            Expanded(child: Txt.sub('${p.open} · ${p.area}')),
          ],
        ),
        Txt.title('${p.doctorsIn} doctors in today'),
        const Txt.sub('Waits update every few seconds from the desk.', muted: true),
      ], gap: 8),
      sections: [
        Section(
          'Today’s doctors',
          child: ListCard(
            children: [
              for (final d in Sample.doctors.take(3))
                personRow(
                  d.name,
                  sub: '${d.kind} · wait ${d.wait}',
                  kind: PorcelainKind.visit,
                  live: true,
                  onTap: () => to(context, 'G3'),
                ),
            ],
          ),
        ),
        Section(
          'Here already?',
          child: ListCard(
            children: [
              kindRow(
                'I have a token already',
                glyph: RisoGlyph.ticket,
                kind: PorcelainKind.visit,
                onTap: () => to(context, 'G19'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HaveToken extends StatelessWidget {
  const _HaveToken();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Your token number',
    line: 'The number on the slip from the desk.',
    action: dock('Show my place in line', () => to(context, 'TODAY')),
    body: Stacked([
      InfoCard(
        title: 'Shalby Hospital',
        lines: const ['SG Highway · from the poster’s code'],
        leading: const IconCircle(glyph: RisoGlyph.pin, kind: PorcelainKind.visit),
      ),
      const PzInput(hint: 'Token', initial: '14', big: true, icon: RisoGlyph.ticket),
      const Txt.caption('It matches a token given today at that desk to +91 98••• ••210.'),
    ]),
  );
}

class _HospitalCode extends StatelessWidget {
  const _HospitalCode();

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    onBack: () => back(context),
    question: 'Type the hospital code',
    line: 'It’s on the poster at the desk: six letters and numbers.',
    action: dock('Yes, this one', () => to(context, 'G18')),
    body: Stacked([
      const PzInput(hint: 'Code', initial: 'shal 7k', big: true),
      PorcelainCard(
        color: Porcelain.of(context).colors.lilac,
        child: const Stacked([
          Txt.sub('Did you mean SHAL7K?'),
          Txt.row('Shalby Hospital'),
          Txt.sub('SG Highway, Ahmedabad', muted: true),
        ], gap: 4),
      ),
    ]),
  );
}

// ------------------------------------------------------------------------------------------------- permissions

class _Location extends StatelessWidget {
  const _Location();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(child: RisoIcon(RisoGlyph.pin, size: 56)),
    title: 'About where you are',
    line: 'To show places near you. Worked out on this phone, never sent. Exact only at a visit and in SOS.',
    onClose: () => back(context),
    actions: [dock2('Use about where I am', () => back(context), 'Type an area instead', () => back(context))],
  );
}

class _Camera extends StatelessWidget {
  const _Camera();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(child: RisoIcon(RisoGlyph.records, size: 56)),
    title: 'Use the camera',
    line: 'To read strips, papers and desk codes. Photos stay private to you.',
    onClose: () => back(context),
    actions: [dock2('Continue', () => to(context, 'T14'), 'Not now', () => to(context, 'CP-refused'))],
  );
}

class _CameraRefused extends StatelessWidget {
  const _CameraRefused();

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(child: RisoIcon(RisoGlyph.lock, size: 56)),
    title: 'The camera is off for ApneDoctors',
    line: 'Type it in instead, or turn the camera on in Settings, then Apps, then ApneDoctors.',
    onClose: () => back(context),
    actions: [dock2('Type it in', () => back(context), 'Open Settings', () {})],
  );
}
