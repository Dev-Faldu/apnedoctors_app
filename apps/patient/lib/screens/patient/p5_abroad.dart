// Part 5, care in India from abroad (plan deep 18): one app, two homes. Home is where you live, asked once (AB0) only
// when a signal points outside India; where you are now changes only the emergency numbers, the time zone and what's
// near. The rules that never bend: never a diagnosis or who needs surgery; never ranked by who pays, every fee written
// on each quote; the hospital's package and the whole trip written apart, changed only with your yes; a video call
// before the trip is an opinion, not treatment; emergencies go local (911 and 988 in the US, 112 and 14416 in India);
// no savings or outcome claims; a named person on every case; consent for every share; fit to fly before the flight
// home. Drawn on a sample person and sample hospitals (not real ones); the first wedge and city are the founder's call.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/about_you/helpline.dart';
import '../atlas.dart';
import '../kit.dart';

const _part = 'Care from abroad';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

/// The drawn screens still on sample data (AB0, AB1–AB5, AB7, AB8 and AB11 run on the live server, in
/// `p5_abroad_live.dart`): AB6 waits for video, AB9 for payments, AB10 and AB12–AB16 are part 2.
final List<ScreenEntry> abroadScreens = [
  _e('AB0-away', 'Home stays India, abroad on holiday', (c) => const AwayLinePage()),
  _e('AB6', 'Meet your doctor before you fly', (c) => const MeetDoctorPage()),
  _e('AB9', 'Pay in steps', (c) => const PayStepsPage()),
  _e('AB10', 'Visa and papers', (c) => const VisaPage()),
  _e('AB12', 'Landing', (c) => const LandingPage()),
  _e('AB13', 'In India', (c) => const InIndiaPage()),
  _e('AB14', 'Fit to fly', (c) => const FitToFlyPage()),
  _e('AB15', 'Records for home', (c) => const RecordsHomePage()),
  _e('AB16', 'Home, your doctor came too', (c) => const HomeAgainPage()),
];

// ------------------------------------------------------------------------------------------------------ the rules

/// Help by where you are now, never by home (AB0-06). A small table kept current; anywhere not in it says "the local
/// emergency number".
const emergencyByCountry = <String, ({String emergency, String? crisis, String crisisName})>{
  'IN': (emergency: '112', crisis: '14416', crisisName: 'Tele-MANAS'),
  'US': (emergency: '911', crisis: '988', crisisName: 'the 988 Lifeline'),
  'GB': (emergency: '999', crisis: '111', crisisName: 'NHS 111'),
  'CA': (emergency: '911', crisis: '988', crisisName: 'the 988 Lifeline'),
  'AE': (emergency: '999', crisis: null, crisisName: ''),
  'AU': (emergency: '000', crisis: '131114', crisisName: 'Lifeline'),
  'NZ': (emergency: '111', crisis: '1737', crisisName: 'Need to talk?'),
  'IE': (emergency: '112', crisis: '116123', crisisName: 'Samaritans'),
  'SG': (emergency: '995', crisis: '1767', crisisName: 'SOS'),
  'NL': (emergency: '112', crisis: '113', crisisName: '113 Zelfmoordpreventie'),
  'SA': (emergency: '997', crisis: null, crisisName: ''),
  'QA': (emergency: '999', crisis: null, crisisName: ''),
  'KW': (emergency: '112', crisis: null, crisisName: ''),
  'OM': (emergency: '9999', crisis: null, crisisName: ''),
  'BH': (emergency: '999', crisis: null, crisisName: ''),
  'MY': (emergency: '999', crisis: null, crisisName: ''),
  'DE': (emergency: '112', crisis: null, crisisName: ''),
  'KE': (emergency: '999', crisis: null, crisisName: ''),
  'TZ': (emergency: '112', crisis: null, crisisName: ''),
  'NG': (emergency: '112', crisis: null, crisisName: ''),
  'ZA': (emergency: '112', crisis: null, crisisName: ''),
  'BD': (emergency: '999', crisis: null, crisisName: ''),
  'NP': (emergency: '102', crisis: null, crisisName: ''),
  'LK': (emergency: '1990', crisis: null, crisisName: ''),
  'MV': (emergency: '102', crisis: null, crisisName: ''),
};

({String emergency, String? crisis, String crisisName}) emergencyFor(String country) =>
    emergencyByCountry[country] ?? (emergency: '', crisis: null, crisisName: '');

/// The first open's no-permission signals (AB0). Every one saying India opens the Indian home with no question; any one
/// saying somewhere else asks, and the person's answer wins (AB0-03, AB0-04).
({bool ask, String? guess}) homeFromSignals(List<String?> signals) {
  final known = [
    for (final s in signals)
      if (s != null && s.isNotEmpty) s,
  ];
  final abroad = [
    for (final s in known)
      if (s != 'IN') s,
  ];
  if (abroad.isEmpty) return (ask: false, guess: 'IN');
  final counts = <String, int>{};
  for (final a in abroad) {
    counts[a] = (counts[a] ?? 0) + 1;
  }
  final guess = (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  return (ask: true, guess: guess);
}

/// A trip home is booked no earlier than the treating team's fit-to-fly note plus the buffer they and CDC suggest.
DateTime earliestHome(DateTime fitToFly, {int bufferDays = 0}) => fitToFly.add(Duration(days: bufferDays));

/// Words a quote, a plan or the home screen may never use: savings claims, outcome promises, rankings by fee.
bool abroadLineIsClean(String text) => !RegExp(
  r'\bsave\s+\d+\s*%|\bbest\s+(surgeon|doctor|hospital)|\bguarantee|\bcheapest\b|\b100\s*%\s*success|\bpromise',
  caseSensitive: false,
).hasMatch(text);

/// The whole trip, each part apart (never one blurred number).
class TripSum {
  const TripSum({
    required this.package,
    required this.flights,
    required this.stay,
    required this.attendant,
    required this.ourFee,
  });
  final int package;
  final int flights;
  final int stay;
  final int attendant;
  final int ourFee;
  int get total => package + flights + stay + attendant + ourFee;
}

const _sampleSum = TripSum(package: 6800, flights: 1450, stay: 1120, attendant: 980, ourFee: 450);
const _homeQuote = 28400;

String usd(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '\$$b';
}

// ---------------------------------------------------------------------------------------------- shared pieces

/// The abroad home's bar: your trip, your case file, Ask, your case manager, records for home.
const abroadTabs = [
  BarTab(RisoGlyph.today, 'Trip'),
  BarTab(RisoGlyph.records, 'File'),
  BarTab(RisoGlyph.chat, 'Ritika'),
  BarTab(RisoGlyph.care, 'Home'),
];

PorcelainBar _abroadBar(BuildContext context, int current) => PorcelainBar(
  tabs: abroadTabs,
  current: current,
  onTab: (i) => to(context, const ['AB1', 'AB4', 'AB5', 'AB16'][i]),
  onAsk: () => to(context, 'AI2'),
);

/// The emergency line by where you are: always first, a direct dial.
class LocalHelp extends ConsumerWidget {
  const LocalHelp({super.key, this.country = 'US', this.where = 'the US'});
  final String country;
  final String where;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Porcelain.of(context).colors;
    final h = emergencyFor(country);
    if (h.emergency.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
        child: Txt.row('An emergency in $where? Call your local emergency number first.', color: c.ink),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Stacked([
        Txt.row('An emergency in $where? Call ${h.emergency} first.', color: c.ink),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CapsuleButton(
              label: 'Call ${h.emergency}',
              onPressed: () => unawaited(ref.read(diallerProvider)(h.emergency)),
            ),
            if (h.crisis case final n?)
              CapsuleButton(
                label: 'Call $n',
                tone: CapsuleTone.white,
                onPressed: () => unawaited(ref.read(diallerProvider)(n)),
              ),
          ],
        ),
      ], gap: 10),
    );
  }
}

/// A line of the trip: what it is, its amount, what it covers.
Widget _sumRow(String what, int amount, {String? covers, bool strong = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [strong ? Txt.row(what) : Txt.sub(what), if (covers case final cv?) Txt.caption(cv)],
        ),
      ),
      const SizedBox(width: 12),
      strong ? Txt.row(usd(amount), tabular: true) : Txt.sub(usd(amount), tabular: true),
    ],
  ),
);

// ------------------------------------------------------------------------------------------------------------ AB0

class WhereLivePage extends StatefulWidget {
  const WhereLivePage({super.key});

  @override
  State<WhereLivePage> createState() => _WhereLivePageState();
}

class _WhereLivePageState extends State<WhereLivePage> {
  String? _home;

  @override
  Widget build(BuildContext context) {
    final guess = homeFromSignals(const ['US', 'US', null, 'IN']).guess;
    final options = [('IN', 'India'), (guess ?? 'US', 'United States'), ('XX', 'Somewhere else')];
    return FlowStepScaffold(
      question: 'Where do you live?',
      line: 'Your phone’s region and store say the United States. Your answer decides your home in the app.',
      body: Stacked([
        for (final (code, label) in options)
          PorcelainCard(
            onTap: () => setState(() => _home = code),
            child: Row(
              children: [
                Expanded(child: Txt.row(label)),
                if (_home == code) const RisoIcon(RisoGlyph.check, size: 22),
              ],
            ),
          ),
        const Txt.sub(
          'Travelling never changes it. Change it any time in your profile; nothing is deleted.',
          muted: true,
        ),
      ], gap: 10),
      action: dock('Continue', _home == null ? null : () => to(context, _home == 'IN' ? 'TODAY' : 'AB1')),
    );
  }
}

class AwayLinePage extends StatelessWidget {
  const AwayLinePage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'You’re in London',
    hero: const Txt.sub('Your home stays India: your medicines, records and her space are all here.', muted: true),
    sections: [
      const LocalHelp(country: 'GB', where: 'the UK'),
      const SizedBox(height: 12),
      const ListRow(
        title: 'Reminders keep India’s clock',
        subtitle: 'Want them on London time? We ask once and never move a dose by ourselves.',
        chevron: false,
      ),
      const Txt.caption('For medicines with set hours, ask your doctor or pharmacist before you change the times.'),
    ],
    action: dock('Back to Today', () => to(context, 'TODAY')),
  );
}

// ------------------------------------------------------------------------------------------------------------ AB1

class AbroadHomePage extends StatelessWidget {
  const AbroadHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Txt.caption('Thursday 24 December · New Jersey', color: c.muted),
      greeting: 'Care in India, from home',
      bar: _abroadBar(context, 0),
      sections: [
        PorcelainCard(
          onTap: () => to(context, 'AB5'),
          child: Row(
            children: [
              IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.fam),
              const SizedBox(width: 12),
              const Expanded(child: Txt.row('Ritika, your case manager, replied')),
              const NewDot(),
            ],
          ),
        ),
        Section(
          'What you’re coming for',
          child: PorcelainCard(
            child: Stacked([
              const Txt.sub('“My dentist says I need work on most of my teeth. I want to know my options.”'),
              Txt.caption('In your words. The doctors decide what’s done; we never do.', color: c.muted),
            ], gap: 6),
          ),
        ),
        Section(
          'Your quote from home',
          child: PorcelainCard(
            onTap: () => to(context, 'AB2'),
            child: Stacked([
              Txt.title(usd(_homeQuote)),
              const Txt.caption('Read from your photo of the quote, as printed. Tap a number to fix it.'),
            ], gap: 4),
          ),
        ),
        Section(
          'Next',
          child: Stacked([
            ListRow(
              title: 'Can you travel?',
              subtitle: 'Passport, time, someone to come',
              onTap: () => to(context, 'AB3'),
            ),
            ListRow(title: 'Your case file', subtitle: '3 of 5 added', onTap: () => to(context, 'AB4')),
            ListRow(title: 'Quotes side by side', subtitle: 'Asked of 3 hospitals', onTap: () => to(context, 'AB7')),
          ], gap: 0),
        ),
        const LocalHelp(),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB2

class RealSumsPage extends StatelessWidget {
  const RealSumsPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'The real sums',
    hero: const Txt.sub('Your own numbers, side by side. We don’t say what you’d save; you can see it.', muted: true),
    sections: [
      PorcelainCard(child: _sumRow('Your quote at home', _homeQuote, strong: true, covers: 'As printed on your photo')),
      const SizedBox(height: 12),
      PorcelainCard(
        child: Stacked([
          _sumRow('The hospital’s package', _sampleSum.package, covers: 'What it includes is on each quote'),
          _sumRow('Flights, return', _sampleSum.flights, covers: 'From your dates, Newark to Ahmedabad'),
          _sumRow('Stay near the hospital, 16 nights', _sampleSum.stay),
          _sumRow('Someone to come with you', _sampleSum.attendant, covers: 'Their flight and meals'),
          _sumRow('Our fee', _sampleSum.ourFee, covers: 'The same for every hospital; it never changes the order'),
          _sumRow('The whole trip', _sampleSum.total, strong: true),
        ], gap: 0),
      ),
      const SizedBox(height: 8),
      const Txt.caption('Flights and stay are estimates for your dates. The package is written by the hospital.'),
    ],
    action: dock('Can you travel?', () => to(context, 'AB3')),
  );
}

// ------------------------------------------------------------------------------------------------------------ AB3

class CanTravelPage extends StatefulWidget {
  const CanTravelPage({super.key, this.fits = true});
  final bool fits;

  @override
  State<CanTravelPage> createState() => _CanTravelPageState();
}

class _CanTravelPageState extends State<CanTravelPage> {
  late final _ticks = <String, bool>{
    'My passport is valid for 6 more months': widget.fits,
    'I can be away 2 to 4 weeks': widget.fits,
    'Someone can come with me': widget.fits,
  };

  @override
  Widget build(BuildContext context) {
    final all = _ticks.values.every((v) => v);
    if (!widget.fits) {
      return DetailScaffold(
        title: 'Not this way, for now',
        hero: const Txt.sub(
          'From what you told us, a trip isn’t right yet. That’s not about your health: a doctor near you can help '
          'with what’s next.',
          muted: true,
        ),
        sections: const [
          ListRow(title: 'Your passport needs 6 months left', subtitle: 'Renew it, then come back', chevron: false),
          SizedBox(height: 12),
          LocalHelp(),
        ],
        action: dock('Talk to Ritika', () => to(context, 'AB5')),
      );
    }
    return DetailScaffold(
      title: 'Can you travel?',
      hero: const Txt.sub(
        'The hospital’s medical questions are read by their clinician, never judged by the app.',
        muted: true,
      ),
      sections: [
        for (final e in _ticks.entries)
          ToggleRow(e.key, on: e.value, onChanged: (v) => setState(() => _ticks[e.key] = v)),
        const SizedBox(height: 8),
        const ListRow(
          title: 'The hospital’s questions',
          subtitle: '12 questions, read by their clinician',
          chevron: false,
        ),
      ],
      action: dock('Continue', all ? () => to(context, 'AB4') : null),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB4

class CaseFilePage extends StatelessWidget {
  const CaseFilePage({super.key});

  static const files = [
    ('Dental X-ray (OPG)', '12 Dec · shared with 3 hospitals', true),
    ('Your dentist’s letter', '10 Dec · shared with 3 hospitals', true),
    ('Your medicines, as written', 'Shared with 3 hospitals', true),
    ('A 3D dental scan (CBCT)', 'Asked by Sabarmati Dental Hospital', false),
    ('Your passport’s photo page', 'Needed for the visa letter', false),
  ];

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your case file',
    hero: const Txt.sub(
      'Each file says who it’s shared with. Nothing goes to anyone new without your yes.',
      muted: true,
    ),
    sections: [
      for (final (name, line, done) in files)
        ListRow(
          leading: IconCircle(
            glyph: done ? RisoGlyph.records : RisoGlyph.plus,
            kind: done ? PorcelainKind.report : null,
          ),
          title: name,
          subtitle: line,
          trailing: done ? null : const StatePill('Needed', tone: Tone.waiting),
          onTap: () {},
        ),
      const SizedBox(height: 8),
      ListRow(title: 'Who looked', subtitle: '3 hospitals, this week', onTap: () => to(context, 'R8')),
    ],
    action: dock('Add a file', () {}),
  );
}

// ------------------------------------------------------------------------------------------------------------ AB5

class CaseManagerPage extends StatelessWidget {
  const CaseManagerPage({super.key});

  @override
  Widget build(BuildContext context) => const ChatScaffold(
    title: 'Ritika, your case manager',
    subtitle: 'Here 9 am to 6 pm your time · never medical advice',
    live: true,
    messages: [
      LocalHelp(),
      SizedBox(height: 12),
      Bubble(
        'Hi Maya, I have your X-ray and your dentist’s letter. Sabarmati Dental asked for a 3D scan too.',
        who: 'Ritika',
      ),
      Bubble('Can I get that done here?', mine: true),
      Bubble(
        'Yes, any imaging centre near you can do a CBCT. Upload it to your case file and I’ll send it once you say yes.',
        who: 'Ritika',
      ),
    ],
    replies: ['Okay', 'When are the quotes due?'],
  );
}

// ------------------------------------------------------------------------------------------------------------ AB6

class MeetDoctorPage extends StatelessWidget {
  const MeetDoctorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    Widget sky(String where, String time, PorcelainKind kind) {
      final pal = kind.palette(c);
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
          child: Stacked([Txt.caption(where, color: pal.deep), Txt.title(time, color: pal.deep)], gap: 4),
        ),
      );
    }

    return DetailScaffold(
      title: 'Meet your doctor before you fly',
      hero: const Txt.sub(
        'A video call is an opinion, not treatment. The plan is made after they examine you in India.',
        muted: true,
      ),
      sections: [
        Row(
          children: [
            sky('You, New Jersey', '8:30 am', PorcelainKind.later),
            const SizedBox(width: 10),
            sky('Dr Kavya Desai, Ahmedabad', '7:00 pm', PorcelainKind.now),
          ],
        ),
        const SizedBox(height: 12),
        const ListRow(
          title: 'Dr Kavya Desai',
          subtitle: 'Prosthodontist · Gujarat State Dental Council, checked in the register',
          chevron: false,
        ),
        const ListRow(
          title: 'What she reads first',
          subtitle: 'Your X-ray, your dentist’s letter, your medicines',
          chevron: false,
        ),
        Section(
          'Free times, in your time',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in const ['Mon 8:30 am', 'Tue 9:00 am', 'Wed 8:00 am'])
                PzChip(t, on: t == 'Mon 8:30 am', kind: PorcelainKind.later, onTap: () {}),
            ],
          ),
        ),
      ],
      action: dock('Book Mon 8:30 am', () => to(context, 'AB7')),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB7

class QuotesPage extends StatelessWidget {
  const QuotesPage({super.key});

  static const quotes = [
    (
      'Sabarmati Dental Hospital',
      'Dr Kavya Desai, prosthodontist · NABH',
      6800,
      'Implant brand as named on the quote · 9 nights near the hospital',
      'Not included: a bone graft, if the in-person check finds it’s needed',
    ),
    (
      'Narmada Multispeciality',
      'Dr Arjun Mehta, oral surgeon · JCI',
      7400,
      'Implant brand as named on the quote · 11 nights',
      'Not included: medicines after you fly home',
    ),
  ];

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Quotes side by side',
    hero: const Txt.sub(
      'In the order they arrived, never by fee. Our fee is the same for each and written on every quote.',
      muted: true,
    ),
    sections: [
      for (final (name, doc, pkg, inc, exc) in quotes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            onTap: () => to(context, 'AB8'),
            child: Stacked([
              Txt.title(name),
              Txt.sub(doc, muted: true),
              _sumRow('The package', pkg),
              Txt.caption(inc),
              Txt.caption(exc),
              const Txt.caption('If there’s a complication: the hospital’s own written rule, attached'),
              _sumRow(
                'The whole trip',
                pkg + _sampleSum.flights + _sampleSum.stay + _sampleSum.attendant + _sampleSum.ourFee,
                strong: true,
              ),
            ], gap: 4),
          ),
        ),
      const Txt.caption('A third hospital hasn’t replied yet; Ritika chases it by Monday.'),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------ AB8

class PlanWritingPage extends StatelessWidget {
  const PlanWritingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'Your plan, in writing',
      hero: const Txt.sub('Signed by Sabarmati Dental Hospital. Written; it changes only with your yes.', muted: true),
      sections: [
        const PorcelainCard(
          child: Stacked([
            Txt.row('Dr Kavya Desai’s written plan'),
            Txt.sub('In the hospital’s own words, attached as signed.'),
            Txt.caption('Signed 23 Dec 2026'),
          ], gap: 4),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PorcelainKind.later.palette(c).fill,
            borderRadius: BorderRadius.circular(PorcelainRadius.card),
          ),
          child: Txt.sub(
            'Different from the quote: the stay is 10 nights, not 9. The package is the same.',
            color: PorcelainKind.later.palette(c).deep,
          ),
        ),
        const SizedBox(height: 12),
        const ListRow(
          title: 'What could change after the in-person check',
          subtitle: 'A bone graft if needed. You’d see the new price and say yes or no first.',
          chevron: false,
        ),
      ],
      action: dock2('Looks right', () => to(context, 'AB9'), 'Ask Ritika', () => to(context, 'AB5')),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ AB9

class PayStepsPage extends StatelessWidget {
  const PayStepsPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Pay in steps',
    hero: const Txt.sub('Paid to the hospital directly where it can be. Each step says when it’s due.', muted: true),
    sections: [
      const ListRow(
        leading: RisoIcon(RisoGlyph.check, size: 22),
        title: 'Deposit, \$500',
        subtitle: 'Paid 22 Dec · receipt',
        chevron: false,
      ),
      const ListRow(title: 'At the first visit, \$3,150', subtitle: 'Due 12 Jan, in India', chevron: false),
      const ListRow(title: 'Before the final teeth, \$3,150', subtitle: 'Due 24 Jan', chevron: false),
      const SizedBox(height: 8),
      const ListRow(
        title: 'Refunds',
        subtitle: 'The hospital’s written rule: full deposit back up to 7 days before',
        chevron: false,
      ),
      const SoonCard(
        title: 'Paying in the app switches on soon',
        line: 'Until then the hospital’s own international desk takes it.',
      ),
    ],
  );
}

// ----------------------------------------------------------------------------------------------------------- AB10

class VisaPage extends StatelessWidget {
  const VisaPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Visa and papers',
    hero: const Txt.sub('Rules change. Always check the official Indian visa portal before you apply.', muted: true),
    sections: [
      const ListRow(
        leading: RisoIcon(RisoGlyph.check, size: 22),
        title: 'The hospital’s invitation letter',
        subtitle: 'Arrived 23 Dec',
        chevron: false,
      ),
      const ListRow(
        title: 'Your e-Medical visa',
        subtitle: 'Apply by 28 Dec for a 12 Jan flight',
        trailing: StatePill('Due soon', tone: Tone.warning),
        chevron: false,
      ),
      const ListRow(title: 'Your attendant’s visa', subtitle: 'e-Medical Attendant, apply with yours', chevron: false),
      const ListRow(title: 'Passport', subtitle: 'Valid till March 2031', chevron: false),
    ],
  );
}

// ----------------------------------------------------------------------------------------------------------- AB11

class CarePassPage extends StatelessWidget {
  const CarePassPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return DetailScaffold(
      title: 'Your care pass',
      sections: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(PorcelainRadius.hero),
            boxShadow: p.shadows.floatCard,
          ),
          child: Stacked([
            const Txt.caption('MAYA PATEL · 12 JAN – 28 JAN 2027'),
            const Txt.title('Sabarmati Dental Hospital, Ahmedabad'),
            const Txt.sub('Dr Kavya Desai · the plan signed 23 Dec'),
            _sumRow('The hospital’s package', _sampleSum.package),
            _sumRow('The whole trip', _sampleSum.total, strong: true),
            const Txt.caption('Written; changes only with your yes.'),
            Center(
              child: Text('MP-7K4M', style: PorcelainText.headline.copyWith(letterSpacing: 3, color: c.ink)),
            ),
            const Txt.caption('Show this code at the desk. A scannable QR comes with the desk’s scanner.'),
          ], gap: 8),
        ),
      ],
      action: dock('Share with family', () {}),
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- AB12

class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Welcome to Ahmedabad',
    hero: const Txt.sub('It’s 11:40 pm here. Your phone now shows India’s time.', muted: true),
    sections: [
      const ListRow(
        leading: LiveDot(),
        title: 'Your driver, Harish',
        subtitle: 'At gate 2 with your name · KA-01 sample',
        chevron: false,
      ),
      const ListRow(title: 'Your stay', subtitle: 'Riverfront Residency, 1.2 km from the hospital', chevron: false),
      const ListRow(title: 'A daily check-in at 9 pm', subtitle: 'Miss one and Ritika is told', chevron: false),
      const SizedBox(height: 12),
      const LocalHelp(country: 'IN', where: 'India'),
    ],
    action: dock('I’m okay', () => to(context, 'AB13')),
  );
}

// ----------------------------------------------------------------------------------------------------------- AB13

class InIndiaPage extends StatelessWidget {
  const InIndiaPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'In India',
    hero: const Txt.sub(
      'The same visit day everyone in India has: your token, your place, the plan as it’s written.',
      muted: true,
    ),
    sections: [
      ListRow(
        title: 'Today’s visit',
        subtitle: 'Token 4 at 10:00 am · follow your place',
        onTap: () => to(context, 'V6'),
      ),
      ListRow(title: 'Your medicines', subtitle: 'As Dr Desai wrote them', onTap: () => to(context, 'MD1')),
      ListRow(title: 'Your plan', subtitle: 'Signed, with what to watch for', onTap: () => to(context, 'V13')),
      const SizedBox(height: 12),
      const LocalHelp(country: 'IN', where: 'India'),
    ],
  );
}

// ----------------------------------------------------------------------------------------------------------- AB14

class FitToFlyPage extends StatelessWidget {
  const FitToFlyPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Fit to fly',
    hero: const Txt.sub('Your flight home waits for the treating team’s note.', muted: true),
    sections: [
      const PorcelainCard(
        child: Stacked([
          Txt.row('Dr Kavya Desai’s note'),
          Txt.sub('“Fit to fly from 28 January.” As written.'),
          Txt.caption('Signed 25 Jan 2027'),
        ], gap: 4),
      ),
      const SizedBox(height: 12),
      const ListRow(
        title: 'Your flight reminder moved',
        subtitle: 'To 28 Jan, the earliest safe date in the note',
        chevron: false,
      ),
    ],
    action: dock('Records for home', () => to(context, 'AB15')),
  );
}

// ----------------------------------------------------------------------------------------------------------- AB15

class RecordsHomePage extends StatelessWidget {
  const RecordsHomePage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Records for home',
    hero: const Txt.sub('One pack for your dentist at home, in English, from the hospital’s own records.', muted: true),
    sections: const [
      ListRow(title: 'The procedure note', subtitle: 'As the hospital wrote it', chevron: false),
      ListRow(title: 'Implant card', subtitle: 'Brand and lot numbers as printed', chevron: false),
      ListRow(title: 'Imaging', subtitle: 'Before and after, the hospital’s files', chevron: false),
      ListRow(title: 'Medicines', subtitle: 'By generic name, as written', chevron: false),
    ],
    action: dock2('Send to my dentist', () {}, 'Download', () {}),
  );
}

// ----------------------------------------------------------------------------------------------------------- AB16

class HomeAgainPage extends StatelessWidget {
  const HomeAgainPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: Txt.caption('Monday 8 February · New Jersey', color: c.muted),
      greeting: 'Day 12 since your procedure',
      bar: _abroadBar(context, 3),
      sections: [
        const LocalHelp(),
        const SizedBox(height: 12),
        PorcelainCard(
          child: Stacked([
            const Txt.row('Today’s video call, 8:30 am your time'),
            Txt.sub('Dr Kavya Desai checks how you’re healing.', color: c.muted),
          ], gap: 4),
        ),
        Section(
          'The follow-up path',
          child: Stacked([
            const BeadLine(count: 6, filled: 2, today: 2),
            Txt.caption('Calls on day 3, 12, 30 and 90; your dentist at home at 6 months', color: c.muted),
          ], gap: 8),
        ),
        const ListRow(
          title: 'Your dentist at home has it all',
          subtitle: 'The records pack, sent 30 Jan',
          chevron: false,
        ),
        const ListRow(
          title: 'Something feels wrong?',
          subtitle: 'Tell Ritika; the treating team is told at once. An emergency: 911 first.',
          chevron: false,
        ),
      ],
    );
  }
}
