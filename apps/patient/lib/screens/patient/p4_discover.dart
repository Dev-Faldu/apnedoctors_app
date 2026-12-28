// Discover (plan Part 4, deep 10, look 6d; board Discover). Only verified doctors post; five a day, then "You're caught
// up"; no endless feed, no likes race, no paid placement; education only (NMC bars doctors' advertising). In the real
// app nothing is posted yet, so Discover says it fills as verified doctors join, never a sample short.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../features/anon/anon.dart' show AnonQuestion;

import '../../features/network/network.dart' show looksLikePatient;
import '../../shared/safety_screen.dart';
import '../atlas.dart';
import '../kit.dart';
import 'p4_anon_live.dart';
import 'p4_shorts_live.dart';

const _part = 'Discover';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> discoverScreens = [
  _e('DISCOVER', 'Discover', (c) => const DiscoverHome()),
  _e('T1', 'Today’s five', (c) => const DiscoverHome()),
  _e('SHORT', 'A short', (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveShort() : const ShortPage()),
  _e('LIVE', 'Live Q&A', (c) => const LiveQaPage()),
  _e('ANON', 'Ask anonymously', (c) => LiveWorld.maybeOf(c)?.anon != null ? const LiveAnonAsk() : const AnonAskPage()),
  _e('ANSWER', 'The answer', (c) => LiveWorld.maybeOf(c)?.anon != null ? const LiveAnonMine() : const AnswerPage()),
  _e('DONE', 'You’re caught up', (c) => const CaughtUpPage()),
  _e(
    'DOC',
    'A doctor’s page',
    (c) => LiveWorld.maybeOf(c)?.anon != null ? const LiveDoctorPublic() : const DoctorPublicPage(),
  ),
  _e('T6', 'Comments', (c) => const CommentsPage()),
  _e('T7', 'Report', (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveReports() : const ReportPage()),
  _e('T9', 'Following', (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveFollowing() : const FollowingPage()),
];

/// The sample five (verified doctors, education only).
const discoverFive = [
  ('Sleep before exams: what actually helps', 'Dr Kavya Rao, psychiatrist', '1 min'),
  ('Sunscreen in Indian summers, simply', 'Dr Meera Shah, dermatologist', '1 min'),
  ('When a fever needs a doctor today', 'Dr Anjali Mehta, general medicine', '2 min'),
  ('Periods and sport: what to know', 'Dr Ritu Desai, gynaecologist', '1 min'),
  ('Screens and your eyes at night', 'Dr Kavya Iyer, optometrist', '1 min'),
];

// --------------------------------------------------------------------------------------------------------------- T1

class DiscoverHome extends StatefulWidget {
  const DiscoverHome({super.key});

  @override
  State<DiscoverHome> createState() => _DiscoverHomeState();
}

class _DiscoverHomeState extends State<DiscoverHome> {
  var _tab = 0;
  List<AnonQuestion>? _shared;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final anon = LiveWorld.read(context)?.anon;
    if (anon == null) return;
    final r = await anon.service.discover();
    if (!mounted || !r.ok) return;
    setState(() => _shared = anon.discover = r.value);
  }

  List<Widget> _live(BuildContext context, PorcelainData p) {
    final anon = LiveWorld.read(context)?.anon;
    final shared = _shared ?? anon?.discover;
    final ask = PastelTile(
      label: 'Ask a doctor',
      body: 'Anonymously. Your details come out before anyone sees it.',
      palette: PorcelainKind.later.palette(p.colors),
      mark: const IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
      onTap: () => to(context, 'ANON'),
    );
    const live = SoonCard(
      title: 'Live Q&A switches on soon',
      line: 'Only from verified doctors. Shorts and answers are here already.',
    );
    if (anon == null) {
      return const [
        SoonCard(
          title: 'Discover fills as doctors join',
          line: 'Shorts, live Q&A and answers come only from verified doctors, five a day. None are posted yet.',
        ),
      ];
    }
    return [
      // Discover's five lead For you: the doctors' shorts, then asking one, then their shared answers
      if (_tab == 0 && LiveWorld.maybeOf(context)?.shorts != null) const TodaysShorts(),
      if (_tab != 1) ask,
      if (_tab == 2)
        ListCard(
          children: [
            ListRow(
              title: 'Your questions',
              subtitle: 'And their answers, as the doctor wrote them',
              leading: const IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
              onTap: () => to(context, 'ANSWER'),
            ),
          ],
        ),
      if (_tab == 0)
        Section(
          'Answers from verified doctors',
          child: shared == null || shared.isEmpty
              ? Txt.sub(
                  shared == null
                      ? 'Reading today’s answers…'
                      : 'Answers show here as people let others read them, five a day. None yet.',
                  muted: true,
                )
              : Stacked([
                  for (final (i, q) in shared.indexed)
                    PorcelainCard(
                      onTap: q.doctor == null
                          ? null
                          : () {
                              anon.doctorOpen = q.doctor!.id;
                              to(context, 'DOC');
                            },
                      child: Stacked([
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            KindPill(label: q.topic, palette: PorcelainKind.later.palette(p.colors)),
                            Txt.caption('${i + 1} of ${shared.length}'),
                          ],
                        ),
                        AnonQuote(q.text),
                        Txt.sub(q.answer ?? ''),
                        Txt.caption([q.doctor?.title, q.doctor?.speciality].whereType<String>().join(' · ')),
                      ], gap: 8),
                    ),
                ]),
        ),
      if (_tab == 1) live,
      if (_tab == 2)
        ListCard(
          children: [
            ListRow(
              title: 'Doctors you follow',
              leading: const IconCircle(glyph: RisoGlyph.care, kind: PorcelainKind.visit),
              onTap: () => to(context, 'T9'),
            ),
            ListRow(
              title: 'What you reported',
              leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.later),
              onTap: () => to(context, 'T7'),
            ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final real = LiveWorld.maybeOf(context) != null;
    final shared = _shared ?? LiveWorld.maybeOf(context)?.anon?.discover;
    return PorcelainHomeScaffold(
      topLeft: const SizedBox.shrink(),
      topRight: const SizedBox.shrink(),
      dateLine: KindPill(label: 'Verified doctors only', palette: PorcelainKind.visit.palette(p.colors)),
      greeting: 'Discover',
      rolling: Text(
        'Five a day, from verified doctors. Then you’re caught up.',
        style: PorcelainText.body.copyWith(color: p.colors.muted),
      ),
      stack: Wrap(
        spacing: 8,
        children: [
          for (final (i, t) in const ['For you', 'Live', 'Ask a doctor'].indexed)
            PzChip(t, on: _tab == i, kind: PorcelainKind.visit, onTap: () => setState(() => _tab = i)),
        ],
      ),
      sections: real
          ? _live(context, p)
          : [
              if (_tab == 1 || _tab == 0)
                PorcelainCard(
                  onTap: () => to(context, 'LIVE'),
                  child: Row(
                    children: [
                      const LiveDot(),
                      const SizedBox(width: 10),
                      const Expanded(child: Txt.row('Free Q&A on skin, 7 pm')),
                      KindPill(label: 'Live', palette: PorcelainKind.report.palette(p.colors)),
                    ],
                  ),
                ),
              if (_tab == 2)
                PastelTile(
                  label: 'Ask a doctor',
                  body: 'Anonymously. Your details come out before anyone sees it.',
                  palette: PorcelainKind.later.palette(p.colors),
                  mark: const IconCircle(glyph: RisoGlyph.chat, kind: PorcelainKind.later),
                  onTap: () => to(context, 'ANON'),
                ),
              if (_tab != 2)
                Section(
                  'Shorts',
                  child: Stacked([
                    for (final (i, (title, who, len)) in discoverFive.indexed)
                      PorcelainCard(
                        onTap: () => to(context, i == 0 ? 'SHORT' : 'DOC'),
                        child: Stacked([
                          Row(children: [Txt.caption('$len · ${i + 1} of 5')]),
                          Txt.title(title),
                          Txt.sub(who, muted: true),
                        ], gap: 4),
                      ),
                  ]),
                ),
            ],
      caughtUp: !real || (_tab == 0 && (shared?.isNotEmpty ?? false)) ? 'You’re caught up. See you tomorrow.' : null,
      bar: PorcelainBar(
        current: 1,
        onTab: (i) => to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]),
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ SHORT

class ShortPage extends StatelessWidget {
  const ShortPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Sleep before exams: what actually helps',
    hero: const Txt.sub('Dr Kavya Rao, psychiatrist · verified · KMC 66120', muted: true),
    sections: [
      AspectRatio(
        aspectRatio: 9 / 12,
        child: Container(
          decoration: BoxDecoration(
            color: Porcelain.of(context).colors.stack1,
            borderRadius: BorderRadius.circular(PorcelainRadius.hero),
          ),
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.all(16),
          child: const PorcelainCard(child: Txt.sub('“Keep the same wake time, even on the night before.”')),
        ),
      ),
      const SizedBox(height: 12),
      const PorcelainCard(
        child: Stacked([
          Txt.sub('Keep the same wake time, even the night before.'),
          Txt.sub('A short walk in the morning light helps you sleep that night.'),
          Txt.sub('If worry keeps you up, write it down and leave it for the morning.'),
        ], gap: 8),
      ),
      const SizedBox(height: 12),
      const Txt.sub(
        'For learning, not for your own care. A doctor who sees you can tell you what fits you. In an emergency, call 112.',
        muted: true,
      ),
      const SizedBox(height: 12),
      Wrapped([
        CapsuleButton(label: 'Follow', tone: CapsuleTone.white, onPressed: () {}),
        CapsuleButton(label: 'Report', tone: CapsuleTone.white, onPressed: () => to(context, 'T7')),
      ]),
    ],
    action: dock('See Dr Kavya Rao’s page', () => to(context, 'DOC')),
  );
}

// ------------------------------------------------------------------------------------------------------------- LIVE

class LiveQaPage extends StatefulWidget {
  const LiveQaPage({super.key});

  @override
  State<LiveQaPage> createState() => _LiveQaPageState();
}

class _LiveQaPageState extends State<LiveQaPage> {
  final _q = TextEditingController();
  String? _said;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _ask() {
    final t = _q.text.trim();
    if (t.isEmpty) return;
    final hit = screenText(t);
    setState(() {
      _said = hit != null && hit.kind != ScreenKind.low
          ? '${hit.reply} ${hit.calls.join(' or ')}.'
          : RegExp(r'\b(my|i have|i’m|i am)\b', caseSensitive: false).hasMatch(t)
          ? 'That sounds like it’s about you. A doctor can look properly in a visit.'
          : 'Sent. Questions are grouped by topic; the doctor picks one from each.';
      _q.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return DetailScaffold(
      title: 'Free Q&A on skin',
      hero: Row(
        children: [
          const LiveDot(),
          const SizedBox(width: 8),
          Expanded(child: Txt.sub('Live now · Dr Meera Shah, dermatologist · 214 watching', color: p.colors.muted)),
        ],
      ),
      sections: [
        Section(
          'Questions, by topic',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in const ['Acne 42', 'Sunscreen 31', 'Hair fall 18', 'Dark circles 9'])
                PzChip(t, kind: PorcelainKind.later),
            ],
          ),
        ),
        const SoonCard(title: 'Live video', line: 'Switches on with live streaming. Questions are screened first.'),
        const SizedBox(height: 12),
        PzInput(controller: _q, hint: 'Ask a question (not about your own body)'),
        if (_said != null) ...[const SizedBox(height: 8), Txt.sub(_said!)],
      ],
      action: dock('Send', _ask),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- ANON

class AnonAskPage extends StatefulWidget {
  const AnonAskPage({super.key});

  @override
  State<AnonAskPage> createState() => _AnonAskPageState();
}

class _AnonAskPageState extends State<AnonAskPage> {
  final _q = TextEditingController(text: 'I’m 22, my number is 9876543210. Is it normal to get acne before exams?');
  var _sent = false;

  @override
  void initState() {
    super.initState();
    _q.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  String get _stripped => _q.text
      .split(RegExp(r'\s+'))
      .map((w) => looksLikePatient(w) == null ? w : '[taken out]')
      .join(' ')
      .replaceAll(RegExp(r'\bI’m \d{1,3}\b'), 'I’m [age]');

  @override
  Widget build(BuildContext context) {
    final crisis = screenText(_q.text);
    return DetailScaffold(
      title: 'Ask anonymously',
      hero: const Txt.sub(
        'A verified doctor answers. Your name, number and anything that points to you come out first.',
        muted: true,
      ),
      sections: [
        PzInput(controller: _q, hint: 'Your question', lines: 3),
        Section('What the doctor sees', child: PorcelainCard(child: Txt.sub(_stripped))),
        if (crisis != null && crisis.kind != ScreenKind.low)
          PorcelainCard(child: Txt.sub('${crisis.reply} Call ${crisis.calls.join(' or ')}.')),
        if (_sent) const Txt.row('Sent. The answer lands in your space.'),
      ],
      action: _sent ? null : dock('Send', () => setState(() => _sent = true)),
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- ANSWER

class AnswerPage extends StatelessWidget {
  const AnswerPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'The answer',
    sections: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Porcelain.of(context).colors.stack1,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
        ),
        child: const Txt.sub('“I’m [age]. Is it normal to get acne before exams?”'),
      ),
      const SizedBox(height: 12),
      const PorcelainCard(
        child: Stacked([
          Txt.row('Dr Meera Shah, dermatologist'),
          Txt.sub(
            'Stress and sleep changes around exams can make skin break out for many people. If it hurts, scars or '
            'lasts, a dermatologist can look at it properly in a visit.',
          ),
        ], gap: 6),
      ),
      const SizedBox(height: 8),
      const Txt.sub('Saved to your space.', muted: true),
    ],
    action: dock('Book a visit', () => to(context, 'F3')),
  );
}

// ------------------------------------------------------------------------------------------------------------- DONE

class CaughtUpPage extends StatelessWidget {
  const CaughtUpPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const FullMoment(hero: _A(), title: 'You’re caught up.', line: 'See you tomorrow.');
}

class _A extends StatelessWidget {
  const _A();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(color: p.colors.card, shape: BoxShape.circle, boxShadow: p.shadows.floatCard),
      alignment: Alignment.center,
      child: const RisoIcon(RisoGlyph.check, size: 40, printed: false),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- DOC

class DoctorPublicPage extends StatefulWidget {
  const DoctorPublicPage({super.key});

  @override
  State<DoctorPublicPage> createState() => _DoctorPublicPageState();
}

class _DoctorPublicPageState extends State<DoctorPublicPage> {
  var _following = false;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Dr Kavya Rao',
    hero: const Txt.sub('Psychiatrist · Karnataka Medical Council 66120, checked by a person · 9 years', muted: true),
    sections: [
      Section(
        'Shorts',
        child: Stacked([
          for (final t in const ['Sleep before exams: what actually helps', 'When worry won’t switch off'])
            PorcelainCard(onTap: () => to(context, 'SHORT'), child: Txt.row(t)),
        ]),
      ),
      const Txt.sub('Following never tells the doctor who you are.', muted: true),
    ],
    action: dock2(
      'Book',
      () => to(context, 'F5'),
      _following ? 'Following' : 'Follow',
      () => setState(() => _following = !_following),
    ),
  );
}

// --------------------------------------------------------------------------------------------------------------- T6

class CommentsPage extends StatefulWidget {
  const CommentsPage({super.key, this.teen = false});

  /// A teen reads but can't comment (no contact with other users under 18).
  final bool teen;

  @override
  State<CommentsPage> createState() => _CommentsPageState();
}

class _CommentsPageState extends State<CommentsPage> {
  final _c = TextEditingController();
  final _list = <String>['Same wake time actually worked for me.', 'Saved this for my brother.'];
  String? _word;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Comments',
    hero: const Txt.sub('Screened first; a person reviews anything flagged. No names or numbers.', muted: true),
    sections: [
      for (final t in _list)
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.chat),
          title: t,
          chevron: false,
        ),
      if (!widget.teen) ...[
        const SizedBox(height: 12),
        PzInput(controller: _c, hint: 'Add a comment'),
        if (_word != null) Txt.sub(_word!),
      ] else
        const Txt.sub('You can read comments. Writing them opens at 18.', muted: true),
    ],
    action: widget.teen
        ? null
        : dock('Post', () {
            final t = _c.text.trim();
            if (t.isEmpty) return;
            setState(() {
              if (looksLikePatient(t) != null) {
                _word = 'Take out the number or date first. Comments never carry anyone’s details.';
              } else {
                _word = null;
                _list.add(t);
                _c.clear();
              }
            });
          }),
  );
}

// --------------------------------------------------------------------------------------------------------------- T7

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  String? _why;

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Report',
    hero: const Txt.sub('A person on our trust team decides. We tell you what we decide.', muted: true),
    sections: [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in const ['False health claim', 'Harmful', 'Abuse', 'Something else'])
            PzChip(
              r,
              on: _why == r,
              kind: PorcelainKind.later,
              onTap: _why == null ? () => setState(() => _why = r) : null,
            ),
        ],
      ),
      if (_why != null) ...[const SizedBox(height: 12), const Txt.row('Thanks. We’ll tell you what we decide.')],
    ],
  );
}

// --------------------------------------------------------------------------------------------------------------- T9

class FollowingPage extends StatefulWidget {
  const FollowingPage({super.key});

  @override
  State<FollowingPage> createState() => _FollowingPageState();
}

class _FollowingPageState extends State<FollowingPage> {
  final _list = ['Dr Kavya Rao, psychiatrist', 'Dr Meera Shah, dermatologist'];

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Following',
    hero: const Txt.sub('They never see who follows them.', muted: true),
    sections: [
      if (_list.isEmpty) const Txt.sub('Nobody yet. Follow a doctor from their page.', muted: true),
      for (final d in [..._list])
        ListRow(
          title: d,
          trailing: CapsuleButton(
            label: 'Unfollow',
            tone: CapsuleTone.white,
            onPressed: () => setState(() => _list.remove(d)),
          ),
          chevron: false,
        ),
    ],
  );
}
