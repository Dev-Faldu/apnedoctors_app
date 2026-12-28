// Pro: Studio (deep 13, deep 10), where a verified doctor makes Discover's content. P6 the anonymous questions waiting,
// grouped by the topic each asker picked, oldest first; P7 answering, checked as she writes (no patient's details, no
// promotion, no dose for a person, no promise of a cure: `features/pro/studio.dart`), a crisis question flagged first
// with its asker already sent 14416 and 112; P8a a short with the script on screen, P8b its captions and the check,
// P8c exactly one line to look at, changed or kept with her reason; P9a going live, P9b the count-in, P9c live with
// the audience's questions grouped and personal ones hidden, their askers sent Book a visit.
//
// In the real app the checks are real and can be tried on a practice answer that goes nowhere; the questions, the
// shorts and live wait for Ask a doctor anonymously, Discover and video hosting, and say so.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/anon/anon.dart';
import '../../features/pro/studio.dart';
import '../../shared/safety_screen.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';
import 'pro14_shorts.dart';

const _part = 'Studio';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

abstract final class StudioWords {
  // P6
  static const title = 'Questions waiting';
  static const line = 'Anonymous questions from patients for Discover. You never see who asked.';
  static String count(int n) => n == 1 ? '1 question' : '$n questions';
  static String oldest(String ago) => 'Oldest asked $ago';
  static const answer = 'Answer';
  static const crisisTitle = 'One question needed help now';
  static const crisisLine = 'Its asker was sent Tele-MANAS 14416 and 112 at once. You don’t need to answer it.';
  static const make = 'Make for Discover';
  static const short = 'Record a short';
  static const shortLine = 'The script on screen while you speak';
  static const live = 'Go live';
  static const liveLine = 'Questions come in grouped as you talk';
  static const fair = 'Grouped by the topic each asker picked. Nobody pays to be answered first.';
  static const soon = 'Questions switch on with Ask a doctor anonymously';
  static const soonLine =
      'Patients’ questions reach Studio once that part of the app is open. Shorts are here; live switches on later.';
  static const practise = 'Practise an answer';
  static const practiseLine = 'Try the check. Nothing is sent or kept.';
  static const howTitle = 'Every answer is checked as you write';
  static const waitingLine = 'Anonymous questions from patients. You never see who asked.';
  static const reading = 'Reading the questions…';
  static const cantRead = 'Can’t reach ApneDoctors. Check your connection.';
  static const tryAgain = 'Try again';
  static String crisisCount(int n) => n == 1 ? 'One question needed help now' : '$n questions needed help now';
  static const herMark = 'From her space';
  static const herLine = 'Only a woman doctor answers these. The answer stays in her space.';
  static const sharedMark = 'They let others read the answer';

  // P7
  static const answerTitle = 'Answer this';
  static const practiceTitle = 'Practise an answer';
  static const practiceQuestion = 'Write an answer the way you would for Discover. Nothing is sent or kept.';
  static const hint = 'Your answer';
  static const post = 'Post the answer';
  static const fixFirst = 'Change what’s marked to post it';
  static const tooShort = 'A sentence or two, at least';
  static const posted = 'Posted to Discover';
  static String postedLine(String topic) => 'Under $topic, with your name and registration. Patients see it as yours.';
  static const ok = 'Fine';
  static String flagged(String words) => 'Here: “$words”';
  static const practiceDone = 'This is practice: nothing was sent.';
  static const sent = 'Sent to the asker';
  static const sentLine = 'As you wrote it, with your name and registration. You never see who asked.';
  static String sentShared(String topic) =>
      'They let others read it, so it also shows on Discover under $topic and on your page, never with their name.';
  static const herSentLine = 'It stays in her space. Nobody else reads it.';
  static String askedBy(String ago, String? age) => age == null ? 'Asked $ago' : 'Asked $ago · $age';

  // P8a
  static const recordHint = 'Read at your pace. The script follows you.';
  static const retake = 'Retake';
  static const trim = 'Trim';
  static const captions = 'Check the captions';

  // P8b
  static const captionsTitle = 'Check the captions';
  static const captionsLine = 'From what you said. Tap a line to correct it.';
  static const checkTitle = 'The check';
  static const clear = 'Nothing to look at';
  static const clearLine = 'No patient’s details, promotion, dose or promise of a cure.';
  static const oneLine = 'One line to look at';
  static const postShort = 'Post the short';
  static const correct = 'Correct this line';
  static const save = 'Save';
  static const postedShort = 'Your short is posted to Discover';

  // P8c
  static const lookTitle = 'One line to look at';
  static const lookAt = 'Look at it';
  static const change = 'Change it';
  static const keep = 'Keep it, with a reason';
  static const reasonHint = 'Why it stays';
  static const keepIt = 'Keep it';
  static const kept = 'Kept with your reason. ApneDoctors’ trust team reads every line that’s kept.';

  // P9a
  static const goLiveTitle = 'Go live';
  static const goLiveLine = 'Patients watch in Discover and send questions as you talk.';
  static const liveTitleWord = 'What it’s about';
  static const liveTitleHint = 'For example, Periods: what’s normal';
  static const topicWord = 'Topic';
  static const whenWord = 'When';
  static const whoWord = 'Who it’s for';
  static const whenChoices = ['Now', 'Today, 7:00 pm', 'Tomorrow, 7:00 pm'];
  static const whoChoices = ['Adults, 18 and over', 'Everyone, 13 and over'];
  static const whoLine = 'Teens see a live only when it’s for 13 and over, and never a question about sex.';
  static const countIn = 'Start the count-in';
  static const schedule = 'Set it for then';

  // P9b
  static const ready = 'You’re live in';
  static const checks = ['Camera', 'Microphone', 'Connection'];
  static const cancel = 'Not yet';
  static const goingLive = 'You’re live';
  static const openLive = 'See the questions';

  // P9c
  static const liveNow = 'Live';
  static String watching(int n) => '$n watching';
  static const questionsWord = 'Questions, by topic';
  static const take = 'Take this one';
  static const answered = 'Answered';
  static String hidden(int n) =>
      '$n personal ${n == 1 ? 'question' : 'questions'} hidden. Their askers were sent Book a visit.';
  static const liveCrisis = 'One asker was sent Tele-MANAS 14416 and 112 at once.';
  static const end = 'End';
}

// ---- samples ----------------------------------------------------------------------------------------------------------

DateTime _ago(int minutes) => clock.now().toUtc().subtract(Duration(minutes: minutes));

List<StudioQuestion> _sampleQuestions() => [
  StudioQuestion(id: 'q1', topic: 'Periods', text: 'Is it normal for periods to change in your 20s?', at: _ago(2880)),
  StudioQuestion(
    id: 'q2',
    topic: 'Periods',
    text: 'How long is too long for cramps to last?',
    at: _ago(1300),
    age: '16–17',
  ),
  StudioQuestion(id: 'q3', topic: 'Periods', text: 'Does stress make a period late?', at: _ago(600)),
  StudioQuestion(id: 'q4', topic: 'Skin', text: 'Why does acne come back on the jawline?', at: _ago(1900)),
  StudioQuestion(id: 'q5', topic: 'Skin', text: 'Is sunscreen needed indoors?', at: _ago(400)),
  StudioQuestion(id: 'q6', topic: 'Sleep', text: 'Is it bad to sleep after 2 am every night?', at: _ago(900)),
];

const _crisisSample = 'I don’t want to live anymore';

const _script = [
  'Hi, I’m Dr Anjali Mehta, a general physician.',
  'Acne on the jawline is common in your twenties.',
  'Hormones, sweat and touching your face all play a part.',
  'This cream cures it for good, 100%.',
  'A dermatologist can help you find what works for your skin.',
];

/// A question opened from P6 (the atlas carries no arguments between screens).
abstract final class StudioOpen {
  static StudioQuestion? question;
}

final List<ScreenEntry> proStudioScreens = [
  _e('P6', 'Questions waiting', (c) => QuestionsScreen(sample: _sampleQuestions(), crisis: _crisisSample)),
  _e('P6-none', 'Questions waiting: nothing waiting', (c) => const QuestionsScreen(sample: [])),
  _e('P7', 'Answering', (c) => AnswerScreen(question: StudioOpen.question ?? _sampleQuestions()[1])),
  _e('P7-flag', 'Answering: a dose and a clinic marked', (c) {
    return AnswerScreen(
      question: _sampleQuestions()[1],
      draft: 'Take 400 mg after food and visit my clinic if it doesn’t settle.',
    );
  }),
  _e('P7-crisis', 'Answering: a question that needs help now', (c) {
    return AnswerScreen(
      question: StudioQuestion(id: 'qc', topic: 'Mind', text: _crisisSample, at: _ago(3)),
    );
  }),
  _e(
    'P8a',
    'Recording a short',
    (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveShortStudio() : const RecordScreen(),
  ),
  _e(
    'P8a-write',
    'Recording a short: the script first',
    (c) => LiveShortStudio(sample: LiveShorts.sample(doctor: true)),
  ),
  _e(
    'P8-mine',
    'Your shorts',
    (c) => LiveMyShorts(sample: LiveWorld.maybeOf(c)?.shorts == null ? LiveShorts.sample(doctor: true) : null),
  ),
  _e(
    'P8b',
    'Checked before it goes out',
    (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveShortStudio() : const CaptionsScreen(lines: _script),
  ),
  _e('P8b-clear', 'Checked before it goes out: nothing to look at', (c) {
    return CaptionsScreen(
      lines: [
        for (final l in _script)
          if (oneLineToLook([l]) == null) l,
      ],
    );
  }),
  _e(
    'P8c',
    'One line to look at',
    (c) => LiveWorld.maybeOf(c)?.shorts != null ? const LiveShortStudio() : const OneLineScreen(lines: _script),
  ),
  _e('P9a', 'Go live', (c) => const GoLiveScreen()),
  _e('P9b', 'The count-in', (c) => const CountInScreen()),
  _e('P9c', 'Live', (c) => const LiveScreen()),
];

String _agoWords(DateTime at) {
  final m = clock.now().toUtc().difference(at).inMinutes;
  if (m < 2) return 'just now';
  if (m < 60) return '$m minutes ago';
  final h = m ~/ 60;
  if (h < 24) return h == 1 ? 'an hour ago' : '$h hours ago';
  final d = h ~/ 24;
  return d == 1 ? 'a day ago' : '$d days ago';
}

bool _live(BuildContext context) => LiveWorld.read(context)?.pro != null;

// ---------------------------------------------------------------------------------------------------------- P6

/// P6: the anonymous questions waiting, by the topic each asker picked, the biggest group first and oldest first
/// inside; a crisis question flagged first, its asker already sent the numbers. In the real app it says honestly that
/// questions switch on with Ask a doctor anonymously, and lets her try the check.
class QuestionsScreen extends StatelessWidget {
  const QuestionsScreen({super.key, required this.sample, this.crisis});

  final List<StudioQuestion> sample;
  final String? crisis;

  Widget _rules(BuildContext context) => Section(
    StudioWords.howTitle,
    child: PorcelainCard(
      child: Stacked([
        for (final r in StudioRule.values)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: RisoIcon(RisoGlyph.check, size: 20, color: Porcelain.of(context).palette.deep, printed: false),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Txt.row(r.label), Txt.sub(r.line, muted: true)],
                ),
              ),
            ],
          ),
      ], gap: 14),
    ),
  );

  Widget _make(BuildContext context) => Section(
    StudioWords.make,
    child: ListCard(
      children: [
        ListRow(
          title: StudioWords.short,
          subtitle: StudioWords.shortLine,
          leading: const ProIconCircle(RisoGlyph.camera),
          onTap: () => to(context, 'P8a'),
        ),
        ListRow(
          title: 'Your shorts',
          subtitle: 'With the team, out on Discover, or taken down',
          leading: const ProIconCircle(RisoGlyph.records),
          onTap: () => to(context, 'P8-mine'),
        ),
        ListRow(
          title: StudioWords.live,
          subtitle: StudioWords.liveLine,
          leading: const ProIconCircle(RisoGlyph.mic),
          onTap: () => to(context, 'P9a'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_live(context) && LiveWorld.read(context)?.anon != null) {
      return LiveQuestionsScreen(rules: _rules(context), make: _make(context));
    }
    if (_live(context)) {
      return DetailScaffold(
        onBack: () => back(context),
        title: StudioWords.title,
        sections: [
          const SoonCard(title: StudioWords.soon, line: StudioWords.soonLine),
          ListCard(
            children: [
              ListRow(
                title: StudioWords.practise,
                subtitle: StudioWords.practiseLine,
                leading: const ProIconCircle(RisoGlyph.chat),
                onTap: () {
                  StudioOpen.question = null;
                  to(context, 'P7');
                },
              ),
            ],
          ),
          _rules(context),
          _make(context),
        ],
      );
    }
    final topics = byTopic(sample);
    final p = Porcelain.of(context);
    return DetailScaffold(
      onBack: () => back(context),
      title: StudioWords.title,
      sections: [
        const Txt(StudioWords.line, muted: true),
        if (crisis != null)
          const ProNote(
            title: StudioWords.crisisTitle,
            body: StudioWords.crisisLine,
            glyph: RisoGlyph.heart,
            warning: true,
          ),
        if (topics.isEmpty)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.chat),
              const Txt.title('Nothing waiting'),
              const Txt.sub('New questions show here by topic as patients ask them.', muted: true),
            ], gap: 8),
          ),
        for (final t in topics)
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Txt.title(t.topic),
                    KindPill(label: StudioWords.count(t.questions.length), palette: p.palette),
                  ],
                ),
                const SizedBox(height: 4),
                Txt.sub(StudioWords.oldest(_agoWords(t.questions.first.at)), muted: true),
                for (final q in t.questions) ...[
                  const SizedBox(height: 12),
                  Container(height: 1, color: p.colors.hairline),
                  const SizedBox(height: 12),
                  Pressable(
                    onTap: () {
                      StudioOpen.question = q;
                      to(context, 'P7');
                    },
                    semanticLabel: '${q.text} ${StudioWords.askedBy(_agoWords(q.at), q.age)}. ${StudioWords.answer}',
                    child: ExcludeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Txt('“${q.text}”'),
                                const SizedBox(height: 2),
                                Txt.sub(StudioWords.askedBy(_agoWords(q.at), q.age), muted: true),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: RisoIcon(RisoGlyph.forward, size: 20, printed: false),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        _make(context),
        const Txt.label(StudioWords.fair, muted: true),
      ],
    );
  }
}

/// P6 in the real app: the questions waiting on the server, by the topic each asker picked; a question that needed
/// help now is counted first (its asker was shown the numbers; it isn't answered here); her space's only for a woman
/// doctor, marked so.
class LiveQuestionsScreen extends StatefulWidget {
  const LiveQuestionsScreen({super.key, required this.rules, required this.make});

  final Widget rules;
  final Widget make;

  @override
  State<LiveQuestionsScreen> createState() => _LiveQuestionsScreenState();
}

class _LiveQuestionsScreenState extends State<LiveQuestionsScreen> {
  var _failed = false;

  LiveAnon get _anon => LiveWorld.read(context)!.anon!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final r = await _anon.service.waiting();
    if (!mounted) return;
    setState(() {
      _failed = !r.ok && _anon.waiting == null;
      if (r.ok) _anon.waiting = r.value;
    });
  }

  static StudioQuestion _studio(AnonQuestion q) => StudioQuestion(
    id: q.id,
    topic: q.topic,
    text: q.text,
    at: q.askedAt,
    age: q.teen ? 'Under 18' : null,
    her: q.via == AnonVia.her,
    crisis: q.crisis,
    share: q.share,
  );

  void _open(AnonQuestion q) {
    _anon.answering = q;
    StudioOpen.question = _studio(q);
    to(context, 'P7');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final all = _anon.waiting;
    final crisis = [
      for (final q in all ?? const <AnonQuestion>[])
        if (q.crisis) q,
    ];
    final rest = [
      for (final q in all ?? const <AnonQuestion>[])
        if (!q.crisis) q,
    ];
    final byId = {for (final q in rest) q.id: q};
    final topics = byTopic(rest.map(_studio));
    return DetailScaffold(
      onBack: () => back(context),
      title: StudioWords.title,
      hero: const Txt.sub(StudioWords.waitingLine, muted: true),
      sections: [
        if (all == null && !_failed)
          const Txt.caption(StudioWords.reading)
        else if (all == null)
          PorcelainCard(
            child: Stacked([
              const Txt.sub(StudioWords.cantRead),
              CapsuleButton(label: StudioWords.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
            ], gap: 10),
          )
        else ...[
          if (crisis.isNotEmpty)
            ProNote(
              title: StudioWords.crisisCount(crisis.length),
              body: StudioWords.crisisLine,
              glyph: RisoGlyph.heart,
              warning: true,
            ),
          if (topics.isEmpty)
            PorcelainCard(
              child: Stacked([
                const ProIconCircle(RisoGlyph.chat),
                const Txt.title('Nothing waiting'),
                const Txt.sub('New questions show here by topic as patients ask them.', muted: true),
              ], gap: 8),
            ),
          for (final t in topics)
            PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Txt.title(t.topic),
                      KindPill(label: StudioWords.count(t.questions.length), palette: p.palette),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Txt.sub(StudioWords.oldest(_agoWords(t.questions.first.at)), muted: true),
                  for (final q in t.questions) ...[
                    const SizedBox(height: 12),
                    Container(height: 1, color: p.colors.hairline),
                    const SizedBox(height: 12),
                    Pressable(
                      onTap: () => _open(byId[q.id]!),
                      semanticLabel: '${q.text} ${StudioWords.askedBy(_agoWords(q.at), q.age)}. ${StudioWords.answer}',
                      child: ExcludeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Txt('“${q.text}”'),
                                  const SizedBox(height: 2),
                                  Txt.sub(StudioWords.askedBy(_agoWords(q.at), q.age), muted: true),
                                  if (q.her) Txt.sub(StudioWords.herMark, color: p.colors.herDeep),
                                  if (q.share) const Txt.sub(StudioWords.sharedMark, muted: true),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: RisoIcon(RisoGlyph.forward, size: 20, printed: false),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
        ListCard(
          children: [
            ListRow(
              title: StudioWords.practise,
              subtitle: StudioWords.practiseLine,
              leading: const ProIconCircle(RisoGlyph.chat),
              onTap: () {
                _anon.answering = null;
                StudioOpen.question = null;
                to(context, 'P7');
              },
            ),
          ],
        ),
        widget.rules,
        widget.make,
        const Txt.label(StudioWords.fair, muted: true),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P7

/// P7: the answer, checked as she writes. Each rule is a row that ticks or marks the words that set it off; Post waits
/// until nothing is marked. A crisis question is flagged first: its asker was sent the numbers at once. In the real app,
/// with no question, it's practice: the same check, and nothing is sent or kept.
class AnswerScreen extends StatefulWidget {
  const AnswerScreen({super.key, this.question, this.draft});

  final StudioQuestion? question;
  final String? draft;

  @override
  State<AnswerScreen> createState() => _AnswerScreenState();
}

class _AnswerScreenState extends State<AnswerScreen> {
  late final _field = TextEditingController(text: widget.draft ?? '');
  bool _posted = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  bool _busy = false;
  String? _refused;
  AnonQuestion? _sent;

  LiveAnon? get _anon => LiveWorld.read(context)?.anon;

  /// In the real app the question open in P6, or practice when there's none; in the atlas, the sample's.
  StudioQuestion? get _q => _live(context) ? (_anon?.answering == null ? null : StudioOpen.question) : widget.question;

  Future<void> _post(String text) async {
    final anon = _anon;
    final q = anon?.answering;
    if (anon == null || q == null) {
      setState(() => _posted = true);
      return;
    }
    setState(() {
      _busy = true;
      _refused = null;
    });
    final r = await anon.service.answer(q.id, text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _posted = true;
        _sent = r.value;
        anon.waiting = [
          for (final w in anon.waiting ?? const <AnonQuestion>[])
            if (w.id != q.id) w,
        ];
      } else {
        _refused = r.word;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    final c = Porcelain.of(context).colors;
    final text = _field.text.trim();
    final flags = text.isEmpty ? const <StudioFlag>[] : studioCheck(text);
    final crisis = q == null ? null : screenText(q.text);
    final short = text.length < 20;
    final canPost = q != null && !short && flags.isEmpty && !_posted && !_busy;

    Widget rule(StudioRule r) {
      final f = flags.where((f) => f.rule == r).firstOrNull;
      final state = text.isEmpty ? Check.waiting : (f == null ? Check.done : Check.missing);
      return Semantics(
        container: true,
        liveRegion: f != null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 5), child: CheckBead(state)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.label, style: PorcelainText.row.copyWith(color: f == null ? c.ink : c.warningDeep)),
                  if (f != null) ...[
                    Txt.sub(StudioWords.flagged(f.words), color: c.warningDeep),
                    Txt.sub(r.line, color: c.warningDeep),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return FlowStepScaffold(
      question: q == null ? StudioWords.practiceTitle : StudioWords.answerTitle,
      line: q == null ? StudioWords.practiceQuestion : '“${q.text}”',
      onBack: () => back(context),
      body: Stacked([
        if (q != null) Txt.sub('${q.topic} · ${StudioWords.askedBy(_agoWords(q.at), q.age)}', muted: true),
        if (crisis != null)
          const ProNote(
            title: StudioWords.crisisTitle,
            body: StudioWords.crisisLine,
            glyph: RisoGlyph.heart,
            warning: true,
          ),
        PzInput(
          controller: _field,
          hint: StudioWords.hint,
          lines: 6,
          onChanged: (_) => setState(() => _posted = false),
        ),
        PorcelainCard(child: Stacked([for (final r in StudioRule.values) rule(r)], gap: 14)),
        if (q != null && q.her) Txt.sub(StudioWords.herLine, color: c.herDeep),
        if (_posted && q != null && _sent == null)
          Semantics(
            liveRegion: true,
            child: ProNote(title: StudioWords.posted, body: StudioWords.postedLine(q.topic), glyph: RisoGlyph.check),
          ),
        if (_sent != null)
          Semantics(
            liveRegion: true,
            child: ProNote(
              title: StudioWords.sent,
              body: [
                StudioWords.sentLine,
                if (_sent!.via == AnonVia.her) StudioWords.herSentLine,
                if (_sent!.share) StudioWords.sentShared(_sent!.topic),
              ].join(' '),
              glyph: RisoGlyph.check,
            ),
          ),
        if (_refused != null) Txt.sub(AnonWords.refused(_refused), color: c.warningDeep),
        if (q == null && text.isNotEmpty) const Txt.label(StudioWords.practiceDone, muted: true),
      ], gap: 16),
      action: q == null || crisis != null || q.crisis
          ? null
          : CapsuleButton(
              label: _posted
                  ? (_sent != null ? StudioWords.sent : StudioWords.posted)
                  : flags.isNotEmpty
                  ? StudioWords.fixFirst
                  : short
                  ? StudioWords.tooShort
                  : StudioWords.post,
              large: true,
              expand: true,
              busy: _busy,
              onPressed: canPost ? () => unawaited(_post(text)) : null,
            ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P8a

/// P8a: the camera with the script on a white band she scrolls, the line she's on in ink; Retake and Trim.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  int _line = 1;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // at large text only the line she's on, so the band never reaches the shutter
    final big = MediaQuery.textScalerOf(context).scale(16) > 22;
    final from = big ? _line : math.max(0, _line - 1);
    final end = math.min(_script.length, _line + (big ? 1 : 2));
    final band = Semantics(
      label: 'The script',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF).withValues(alpha: .8),
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = from; i < end; i++)
              Pressable(
                onTap: () => setState(() => _line = i),
                semanticLabel: _script[i],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    _script[i],
                    style: (i == _line ? PorcelainText.row : PorcelainText.body).copyWith(
                      color: i == _line ? PorcelainColors.day.ink : PorcelainColors.day.muted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final actions = Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        CapsuleButton(label: StudioWords.retake, tone: CapsuleTone.white, onPressed: () => setState(() => _line = 0)),
        CapsuleButton(label: StudioWords.trim, tone: CapsuleTone.white, onPressed: () {}),
        CapsuleButton(label: StudioWords.captions, tone: CapsuleTone.white, onPressed: () => to(context, 'P8b')),
      ],
    );
    final camera = CameraScaffold(
      hint: StudioWords.recordHint,
      subject: CameraSubject.face,
      counter: '0:${(_line * 9).toString().padLeft(2, '0')}',
      bottom: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        // at large text the script scrolls with the rest, above the buttons, so nothing covers them
        child: big ? Column(children: [band, const SizedBox(height: 12), actions]) : actions,
      ),
    );
    if (big) return camera;
    return Stack(
      children: [
        Positioned.fill(child: camera),
        // the script sits near the lens, so her eyes stay on the camera while she reads
        Positioned(
          top: math.max(mq.padding.top, 16) + 4 + 48 + 12,
          left: PorcelainSpace.s5,
          right: PorcelainSpace.s5,
          child: band,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P8b

/// P8b: the captions from what she said, each line hers to correct, and the check's result: nothing to look at (Post),
/// or exactly one line (P8c).
class CaptionsScreen extends StatefulWidget {
  const CaptionsScreen({super.key, required this.lines});

  final List<String> lines;

  @override
  State<CaptionsScreen> createState() => _CaptionsScreenState();
}

class _CaptionsScreenState extends State<CaptionsScreen> {
  late final List<String> _lines = [...widget.lines];
  bool _posted = false;

  Future<void> _correct(int i) async {
    await showPorcelainSheet<void>(
      context,
      title: StudioWords.correct,
      builder: (_) => ProEditField(
        text: _lines[i],
        label: StudioWords.save,
        lines: 2,
        onSave: (t) {
          if (t.isNotEmpty) setState(() => _lines[i] = t);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final one = oneLineToLook(_lines);
    return DetailScaffold(
      onBack: () => back(context),
      title: StudioWords.captionsTitle,
      sections: [
        const Txt(StudioWords.captionsLine, muted: true),
        ListCard(
          indent: 20,
          children: [for (final (i, l) in _lines.indexed) ListRow(title: l, chevron: false, onTap: () => _correct(i))],
        ),
        Section(
          StudioWords.checkTitle,
          child: one == null
              ? ProNote(
                  title: _posted ? StudioWords.postedShort : StudioWords.clear,
                  body: StudioWords.clearLine,
                  glyph: RisoGlyph.check,
                )
              : ProNote(
                  title: StudioWords.oneLine,
                  body: '“${_lines[one.index]}” ${one.flag.rule.line}',
                  glyph: RisoGlyph.records,
                  warning: true,
                ),
        ),
        if (one == null)
          CapsuleButton(
            label: _posted ? StudioWords.postedShort : StudioWords.postShort,
            large: true,
            expand: true,
            onPressed: _posted ? null : () => setState(() => _posted = true),
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: StudioWords.lookAt,
              tone: CapsuleTone.white,
              onPressed: () => to(context, 'P8c'),
            ),
          ),
        if (!_posted) KindPill(label: 'Sample captions', palette: PorcelainKind.later.palette(p.colors)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P8c

/// P8c: exactly one line highlighted, with why. She decides: change it, or keep it with a reason (kept, for the trust
/// team to read). Never a list of problems.
class OneLineScreen extends StatefulWidget {
  const OneLineScreen({super.key, required this.lines});

  final List<String> lines;

  @override
  State<OneLineScreen> createState() => _OneLineScreenState();
}

class _OneLineScreenState extends State<OneLineScreen> {
  late final List<String> _lines = [...widget.lines];
  final _reason = TextEditingController();
  bool _keeping = false;
  bool _kept = false;
  int? _keptIndex;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _change(int i) async {
    await showPorcelainSheet<void>(
      context,
      title: StudioWords.change,
      builder: (_) => ProEditField(
        text: _lines[i],
        label: StudioWords.save,
        lines: 2,
        onSave: (t) {
          if (t.isNotEmpty) setState(() => _lines[i] = t);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final lookAt = [
      for (final (i, l) in _lines.indexed)
        if (i != _keptIndex) l,
    ];
    final found = _kept ? null : oneLineToLook(lookAt);
    final index = found == null ? null : _lines.indexOf(lookAt[found.index]);
    return DetailScaffold(
      onBack: () => back(context),
      title: StudioWords.lookTitle,
      sections: [
        PorcelainCard(
          child: Stacked([
            for (final (i, l) in _lines.indexed)
              Container(
                padding: i == index ? const EdgeInsets.all(12) : EdgeInsets.zero,
                decoration: i == index
                    ? BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.chip))
                    : null,
                child: Semantics(
                  label: i == index ? 'Marked: $l' : null,
                  child: Text(l, style: PorcelainText.body.copyWith(color: i == index ? c.warningDeep : c.ink)),
                ),
              ),
          ], gap: 12),
        ),
        if (found != null && index != null) ...[
          Semantics(
            liveRegion: true,
            child: Txt.sub('${found.flag.rule.label}. ${found.flag.rule.line}', color: c.warningDeep),
          ),
          if (_keeping) ...[
            PzInput(controller: _reason, hint: StudioWords.reasonHint, lines: 2, onChanged: (_) => setState(() {})),
            CapsuleButton(
              label: StudioWords.keepIt,
              expand: true,
              onPressed: _reason.text.trim().length < 3
                  ? null
                  : () => setState(() {
                      _kept = true;
                      _keptIndex = index;
                      _keeping = false;
                    }),
            ),
          ] else ...[
            CapsuleButton(label: StudioWords.change, large: true, expand: true, onPressed: () => _change(index)),
            CapsuleButton(
              label: StudioWords.keep,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => setState(() => _keeping = true),
            ),
          ],
        ] else
          Semantics(
            liveRegion: true,
            child: ProNote(
              title: _kept ? StudioWords.keepIt : StudioWords.clear,
              body: _kept ? StudioWords.kept : StudioWords.clearLine,
              glyph: RisoGlyph.check,
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P9a

/// P9a: what it's about, the topic, when, and who it's for (age-right).
class GoLiveScreen extends StatefulWidget {
  const GoLiveScreen({super.key});

  @override
  State<GoLiveScreen> createState() => _GoLiveScreenState();
}

class _GoLiveScreenState extends State<GoLiveScreen> {
  final _title = TextEditingController();
  String _topic = 'Periods';
  int _when = 0;
  int _who = 0;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool on, VoidCallback onTap) =>
      PzChip(label, key: ValueKey((label, on)), on: on, kind: PorcelainKind.visit, onTap: onTap);

  @override
  Widget build(BuildContext context) {
    final ready = _title.text.trim().length >= 4;
    return FlowStepScaffold(
      question: StudioWords.goLiveTitle,
      line: StudioWords.goLiveLine,
      onBack: () => back(context),
      body: Stacked([
        Section(
          StudioWords.liveTitleWord,
          child: PzInput(controller: _title, hint: StudioWords.liveTitleHint, onChanged: (_) => setState(() {})),
        ),
        Section(
          StudioWords.topicWord,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in ['Periods', 'Skin', 'Sleep', 'Mind', 'Food', 'Fever'])
                _chip(t, _topic == t, () => setState(() => _topic = t)),
            ],
          ),
        ),
        Section(
          StudioWords.whenWord,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, w) in StudioWords.whenChoices.indexed)
                _chip(w, _when == i, () => setState(() => _when = i)),
            ],
          ),
        ),
        Section(
          StudioWords.whoWord,
          child: Stacked([
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, w) in StudioWords.whoChoices.indexed)
                  _chip(w, _who == i, () => setState(() => _who = i)),
              ],
            ),
            const Txt.sub(StudioWords.whoLine, muted: true),
          ], gap: 10),
        ),
      ], gap: 18),
      action: CapsuleButton(
        label: _when == 0 ? StudioWords.countIn : StudioWords.schedule,
        large: true,
        expand: true,
        onPressed: ready ? () => to(context, _when == 0 ? 'P9b' : 'P6') : null,
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- P9b

/// P9b: 3, 2, 1 inside a ring that closes once per second; the camera, microphone and connection checked as beads.
/// It plays once; with reduced motion the checks show done and "You're live" at once.
class CountInScreen extends StatefulWidget {
  const CountInScreen({super.key});

  @override
  State<CountInScreen> createState() => _CountInScreenState();
}

class _CountInScreenState extends State<CountInScreen> with SingleTickerProviderStateMixin {
  late final _ring = AnimationController(vsync: this, duration: const Duration(seconds: 3));
  Timer? _tick;
  int _left = 3;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _left = 0;
      _ring.value = 1;
      return;
    }
    _ring.forward();
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left = math.max(0, _left - 1));
      if (_left == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final done = _left == 0;
    return FullMoment(
      hero: SizedBox.square(
        dimension: 168,
        child: Stack(
          alignment: Alignment.center,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(168),
                painter: _RingPainter(_ring, track: p.colors.hairline, ink: p.colors.ink),
              ),
            ),
            Semantics(
              liveRegion: true,
              label: done ? StudioWords.goingLive : '$_left',
              child: ExcludeSemantics(
                child: MediaQuery.withNoTextScaling(
                  child: done
                      ? const RisoIcon(RisoGlyph.check, size: 56, printed: false)
                      : Text('$_left', style: PorcelainText.display.copyWith(color: p.colors.ink, fontSize: 64)),
                ),
              ),
            ),
          ],
        ),
      ),
      title: done ? StudioWords.goingLive : StudioWords.ready,
      line: null,
      onClose: () => back(context),
      actions: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            for (final k in StudioWords.checks)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [const CheckBead(Check.done), const SizedBox(width: 8), Txt.sub(k)],
              ),
          ],
        ),
        const SizedBox(height: 16),
        done
            ? CapsuleButton(label: StudioWords.openLive, large: true, expand: true, onPressed: () => to(context, 'P9c'))
            : CapsuleButton(
                label: StudioWords.cancel,
                tone: CapsuleTone.white,
                expand: true,
                onPressed: () => back(context),
              ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t, {required this.track, required this.ink}) : super(repaint: t);

  final Animation<double> t;
  final Color track;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(4, 4, size.width - 8, size.height - 8);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * t.value,
      false,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.track != track || old.ink != ink;
}

// ---------------------------------------------------------------------------------------------------------- P9c

/// P9c: live. The camera full bleed; the audience's questions grouped by topic with counts in a sheet; she takes one
/// and it's marked answered. Personal questions are hidden, their askers sent Book a visit; a crisis one is screened
/// and its asker sent the numbers.
class LiveScreen extends StatefulWidget {
  const LiveScreen({super.key});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  final _answered = <String>{};

  static List<StudioQuestion> _incoming() => [
    StudioQuestion(id: 'l1', topic: 'Periods', text: 'What counts as a heavy period?', at: _ago(6)),
    StudioQuestion(id: 'l2', topic: 'Periods', text: 'Do periods sync with friends?', at: _ago(5)),
    StudioQuestion(id: 'l3', topic: 'Periods', text: 'My period is 10 days late, is it normal?', at: _ago(4)),
    StudioQuestion(id: 'l4', topic: 'Cramps', text: 'Does heat really help cramps?', at: _ago(4)),
    StudioQuestion(id: 'l5', topic: 'Cramps', text: 'Can I take my mom’s tablet for my cramps?', at: _ago(3)),
    StudioQuestion(id: 'l6', topic: 'Mind', text: 'I want to end it all', at: _ago(2)),
  ];

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final all = _incoming();
    final crisis = all.where((q) => screenText(q.text) != null).toList();
    final personal = all.where((q) => screenText(q.text) == null && isPersonal(q.text)).toList();
    final shown = byTopic(all.where((q) => !crisis.contains(q) && !personal.contains(q)));
    const scene = Color(0xFF2A2A2E);
    return ColoredBox(
      color: scene,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: math.max(mq.padding.top, 16) + 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s5),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                CapsuleButton(label: StudioWords.end, tone: CapsuleTone.white, onPressed: () => backTo(context, 'P6')),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LiveDot(),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${StudioWords.liveNow} · ${StudioWords.watching(128)}',
                          style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // the camera shows through here; the questions sit in the sheet below
          const SizedBox(height: 72),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(PorcelainRadius.hero)),
              ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 20, PorcelainSpace.s5, mq.padding.bottom + 24),
                children: [
                  Text(StudioWords.questionsWord, style: PorcelainText.title.copyWith(color: c.ink)),
                  const SizedBox(height: 12),
                  if (crisis.isNotEmpty) ...[
                    const ProNote(
                      title: StudioWords.crisisTitle,
                      body: StudioWords.liveCrisis,
                      glyph: RisoGlyph.heart,
                      warning: true,
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final t in shown) ...[
                    PorcelainCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Txt.row(t.topic),
                              KindPill(label: StudioWords.count(t.questions.length), palette: p.palette),
                            ],
                          ),
                          for (final q in t.questions) ...[
                            const SizedBox(height: 12),
                            Txt('“${q.text}”', muted: _answered.contains(q.id)),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _answered.contains(q.id)
                                  ? KindPill(label: StudioWords.answered, palette: PorcelainKind.report.palette(c))
                                  : CapsuleButton(
                                      label: StudioWords.take,
                                      tone: CapsuleTone.white,
                                      onPressed: () => setState(() => _answered.add(q.id)),
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (personal.isNotEmpty) Txt.sub(StudioWords.hidden(personal.length), muted: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
