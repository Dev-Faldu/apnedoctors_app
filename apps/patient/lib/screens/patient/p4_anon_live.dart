// Ask a doctor anonymously, in the real app (deep 10: ANON, ANSWER, DOC; deep 08: H7), on the live `AnonService`
// (AQ-01 … AQ-12). The question is shown exactly as a doctor will read it before it goes, with what was taken out;
// crisis words get the numbers first; from Discover the asker may let others read the answer, off unless turned on and
// never for a teen; from her space only a woman doctor answers and the answer stays in her space. ANSWER lists your
// questions and answers; DOC is a verified doctor's page with the answers their askers shared.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/anon/anon.dart';
import '../../shared/safety_screen.dart' show screenText;
import '../kit.dart';
import 'p4_shorts_live.dart';

abstract final class AnonCopy {
  static const title = 'Ask anonymously';
  static const herTitle = 'Ask a woman doctor';
  static const line = 'A verified doctor answers. Your name, number and anything that points to you come out first.';
  static const herLine = 'A verified woman doctor answers. The answer comes back to your space only.';
  static const topic = 'What it’s about';
  static const hint = 'Your question, in your words';
  static const reads = 'What the doctor reads';
  static const readsEmpty = 'Your question shows here, as the doctor will read it.';
  static String takenOut(List<String> out) => 'Taken out: ${out.join(', ')}.';
  static const share = 'Let others read the answer';
  static const shareLine = 'Without your name, under the topic. Off unless you turn it on.';
  static const send = 'Send it';
  static const pickTopic = 'Pick what it’s about';
  static const tooShort = 'A few words more';
  static const sendToo = 'Send my question too';
  static const another = 'Ask another question';
  static const crisisFirst = 'You don’t have to wait for an answer. Talk to someone now:';
  static const sent = 'Sent';
  static const sentLine = 'A verified doctor reads it as shown. The answer lands in Your questions.';
  static const herSent = 'A verified woman doctor reads it as shown. The answer lands here, in your space.';
  static const yours = 'Your questions';
  static const yoursLine = 'Answers from verified doctors, as they wrote them.';
  static const herYours = 'Your questions here';
  static const waiting = 'Waiting for a doctor';
  static const flagged = 'You were shown 14416 and 112. A doctor doesn’t answer this one here; a visit is quicker.';
  static String answeredBy(AnonDoctor? d) => d == null ? 'A verified doctor' : d.title;
  static const shared = 'Others can read this answer, without your name';
  static const theirPage = 'See their page';
  static const delete = 'Delete';
  static const deleteAsk = 'Delete this question and its answer?';
  static const deleteYes = 'Delete it';
  static const keep = 'Keep it';
  static const none = 'No questions yet';
  static const noneLine = 'Ask one anonymously. A verified doctor answers.';
  static const ask = 'Ask a question';
  static const reading = 'Reading your questions…';
  static const cantRead = 'Can’t reach ApneDoctors. Check your connection.';
  static const tryAgain = 'Try again';
  static const visit = 'A doctor can look at it properly in a visit';
  static const book = 'Book a doctor';

  // DOC
  static const verified = 'Verified doctor';
  static const answers = 'Their answers';
  static const answersNone = 'No answers shared yet.';
  static const bookThem = 'Book a visit';
  static const notBookable = 'Not taking bookings in the app yet.';
  static const follow = 'Following switches on soon';
  static const followLine = 'Their new answers will show on Discover for you.';
  static const gone = 'This doctor’s page isn’t there';
  static const goneLine = 'They may have left ApneDoctors.';
}

String _ago(DateTime at) {
  final m = clock.now().toUtc().difference(at).inMinutes;
  if (m < 2) return 'just now';
  if (m < 60) return '$m minutes ago';
  final h = m ~/ 60;
  if (h < 24) return h == 1 ? 'an hour ago' : '$h hours ago';
  final d = h ~/ 24;
  return d == 1 ? 'yesterday' : '$d days ago';
}

/// The question as asked, set apart on the stack colour (it's theirs, not ours).
class AnonQuote extends StatelessWidget {
  const AnonQuote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Porcelain.of(context).colors.stack1,
      borderRadius: BorderRadius.circular(PorcelainRadius.card),
    ),
    child: Txt.sub('“$text”'),
  );
}

// ------------------------------------------------------------------------------------------------------- ANON / H7

class LiveAnonAsk extends StatefulWidget {
  const LiveAnonAsk({super.key, this.via = AnonVia.discover});

  final AnonVia via;

  @override
  State<LiveAnonAsk> createState() => _LiveAnonAskState();
}

class _LiveAnonAskState extends State<LiveAnonAsk> {
  final _field = TextEditingController();
  String? _topic;
  var _share = false;
  var _busy = false;
  String? _refused;
  String? _crisisShown;
  AnonQuestion? _sent;

  LiveWorld get _live => LiveWorld.read(context)!;
  LiveAnon get _anon => _live.anon!;
  bool get _her => widget.via == AnonVia.her;

  @override
  void initState() {
    super.initState();
    _field.addListener(() {
      if (_refused != null || (_crisisShown != null && _crisisShown != _field.text.trim())) {
        _refused = null;
        _crisisShown = null;
      }
      setState(() {});
    });
    if (_her) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final r = await _anon.service.mine();
    if (!mounted || !r.ok) return;
    setState(() => _anon.mine = r.value);
  }

  Stripped get _stripped {
    final me = _live.me;
    return anonStrip(_field.text, names: [me.first, ...me.full.split(RegExp(r'\s+'))]);
  }

  void _dial(String n) => unawaited(_live.save(OpenLink(Uri(scheme: 'tel', path: n))));

  Future<void> _send() async {
    final words = _field.text.trim();
    final crisis = screenText(words) != null;
    // crisis words: the numbers first; Send my question too sends it, flagged
    if (crisis && _crisisShown != words) {
      setState(() => _crisisShown = words);
      return;
    }
    setState(() => _busy = true);
    final r = await _anon.service.ask(
      widget.via,
      _topic!,
      _stripped.text,
      share: _share && !_her && !_live.me.teen,
      crisis: crisis,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _sent = r.value;
        _anon.mine = [r.value!, ...?_anon.mine];
        _field.clear();
        _topic = null;
        _share = false;
        _crisisShown = null;
      } else {
        _refused = r.word;
      }
    });
  }

  Widget _crisis() {
    final screened = screenText(_crisisShown ?? '');
    return PorcelainCard(
      child: Semantics(
        liveRegion: true,
        child: Stacked([
          const Txt.row(AnonCopy.crisisFirst),
          for (final n in screened?.calls ?? const ['112'])
            CapsuleButton(label: 'Call $n', tone: CapsuleTone.sos, expand: true, onPressed: () => _dial(n)),
          if (screened != null) Txt.sub(screened.reply, muted: true),
        ], gap: 10),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final teen = _live.me.teen;
    final s = _stripped;
    final typed = _field.text.trim().isNotEmpty;
    final long = anonLongEnough(s.text);
    final crisis = _crisisShown != null;
    final ready = _topic != null && long && !_busy;
    final mine = [
      for (final q in _anon.mine ?? const <AnonQuestion>[])
        if (q.via == AnonVia.her) q,
    ];
    final herList = _her && mine.isNotEmpty
        ? Section(
            AnonCopy.herYours,
            child: Stacked([for (final q in mine) AnonCard(q: q, onChanged: _read)]),
          )
        : null;
    // crisis words: the numbers take the page's place, so they're never below the fold; the question can still go
    if (crisis) {
      return DetailScaffold(
        title: _her ? AnonCopy.herTitle : AnonCopy.title,
        onBack: () => setState(() => _crisisShown = null),
        sections: [
          _crisis(),
          Section(AnonCopy.reads, child: AnonQuote(s.text)),
        ],
        action: CapsuleButton(
          label: AnonCopy.sendToo,
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          busy: _busy,
          onPressed: _busy ? null : () => unawaited(_send()),
        ),
      );
    }
    // sent: the moment takes the page, then Ask another
    if (_sent != null) {
      return DetailScaffold(
        title: _her ? AnonCopy.herTitle : AnonCopy.title,
        onBack: () => back(context),
        sections: [
          Semantics(
            liveRegion: true,
            child: PorcelainCard(
              child: Stacked([
                const TakenPill(label: AnonCopy.sent),
                AnonQuote(_sent!.text),
                Txt.sub(_her ? AnonCopy.herSent : AnonCopy.sentLine, muted: true),
                if (!_her)
                  CapsuleButton(
                    label: AnonCopy.yours,
                    tone: CapsuleTone.white,
                    expand: true,
                    onPressed: () => to(context, 'ANSWER'),
                  ),
              ], gap: 10),
            ),
          ),
          ?herList,
        ],
        action: CapsuleButton(
          label: AnonCopy.another,
          large: true,
          expand: true,
          onPressed: () => setState(() => _sent = null),
        ),
      );
    }
    return DetailScaffold(
      title: _her ? AnonCopy.herTitle : AnonCopy.title,
      onBack: () => back(context),
      hero: Txt.sub(_her ? AnonCopy.herLine : AnonCopy.line, muted: true),
      sections: [
        Section(
          AnonCopy.topic,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in anonTopics(teen: teen))
                PzChip(t, on: _topic == t, onTap: () => setState(() => _topic = _topic == t ? null : t)),
            ],
          ),
        ),
        PzInput(controller: _field, hint: AnonCopy.hint, lines: 4),
        Section(
          AnonCopy.reads,
          child: Stacked([
            AnonQuote(typed ? s.text : AnonCopy.readsEmpty),
            if (s.out.isNotEmpty) Txt.sub(AnonCopy.takenOut(s.out), color: c.mintDeep),
          ], gap: 8),
        ),
        if (!_her && !teen)
          ToggleRow(
            AnonCopy.share,
            subtitle: AnonCopy.shareLine,
            on: _share,
            onChanged: (v) => setState(() => _share = v),
          ),
        ?herList,
      ],
      action: Stacked([
        if (_refused != null)
          Semantics(liveRegion: true, child: Txt.sub(AnonWords.refused(_refused), color: c.warningDeep)),
        CapsuleButton(
          label: _topic == null
              ? AnonCopy.pickTopic
              : typed && !long
              ? AnonCopy.tooShort
              : AnonCopy.send,
          large: true,
          expand: true,
          busy: _busy,
          onPressed: ready ? () => unawaited(_send()) : null,
        ),
      ], gap: 8),
    );
  }
}

// ---------------------------------------------------------------------------------------------------- one question

/// One question as asked, and where it stands: waiting, answered (by whom, as written), or flagged as needing help now.
class AnonCard extends StatefulWidget {
  const AnonCard({super.key, required this.q, this.onChanged});

  final AnonQuestion q;
  final Future<void> Function()? onChanged;

  @override
  State<AnonCard> createState() => _AnonCardState();
}

class _AnonCardState extends State<AnonCard> {
  var _asking = false;
  var _busy = false;
  String? _word;

  Future<void> _delete() async {
    final anon = LiveWorld.read(context)!.anon!;
    setState(() => _busy = true);
    final r = await anon.service.delete(widget.q.id);
    if (!mounted) return;
    if (r.ok) {
      anon.mine = [
        for (final x in anon.mine ?? const <AnonQuestion>[])
          if (x.id != widget.q.id) x,
      ];
    }
    setState(() {
      _busy = false;
      _asking = false;
      _word = r.ok ? null : r.word;
    });
    if (r.ok) await widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final p = Porcelain.of(context);
    final d = q.doctor;
    return PorcelainCard(
      child: Stacked([
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            KindPill(label: q.topic, palette: PorcelainKind.later.palette(p.colors)),
            Txt.caption('Asked ${_ago(q.askedAt)}'),
          ],
        ),
        AnonQuote(q.text),
        if (q.answered) ...[
          Txt.row(AnonCopy.answeredBy(d)),
          if (d?.registered != null) Txt.caption(d!.registered!),
          Txt.sub(q.answer!),
          if (q.share) const Txt.caption(AnonCopy.shared),
          if (d != null && q.via == AnonVia.discover)
            CapsuleButton(
              label: AnonCopy.theirPage,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () {
                LiveWorld.read(context)!.anon!.doctorOpen = d.id;
                to(context, 'DOC');
              },
            ),
        ] else if (q.crisis)
          Txt.sub(AnonCopy.flagged, color: p.colors.warningDeep)
        else
          const Txt.sub(AnonCopy.waiting, muted: true),
        if (_asking) ...[
          const Txt.row(AnonCopy.deleteAsk),
          CapsuleButton(
            label: AnonCopy.deleteYes,
            tone: CapsuleTone.white,
            expand: true,
            busy: _busy,
            onPressed: _busy ? null : () => unawaited(_delete()),
          ),
          CapsuleButton(
            label: AnonCopy.keep,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => setState(() => _asking = false),
          ),
        ] else
          CapsuleButton(
            label: AnonCopy.delete,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () => setState(() => _asking = true),
          ),
        if (_word != null) Txt.sub(AnonWords.refused(_word), color: p.colors.warningDeep),
      ], gap: 10),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- ANSWER

/// ANSWER: your questions from Discover and their answers, newest first; answers you haven't opened are marked seen.
class LiveAnonMine extends StatefulWidget {
  const LiveAnonMine({super.key});

  @override
  State<LiveAnonMine> createState() => _LiveAnonMineState();
}

class _LiveAnonMineState extends State<LiveAnonMine> {
  var _failed = false;

  LiveAnon get _anon => LiveWorld.read(context)!.anon!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final r = await _anon.service.mine();
    if (!mounted) return;
    setState(() {
      _failed = !r.ok && _anon.mine == null;
      if (r.ok) _anon.mine = r.value;
    });
    for (final q in r.value ?? const <AnonQuestion>[]) {
      if (q.answered && q.seenAt == null) unawaited(_anon.service.seen(q.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _anon.mine;
    final mine = [
      for (final q in all ?? const <AnonQuestion>[])
        if (q.via == AnonVia.discover) q,
    ];
    return DetailScaffold(
      title: AnonCopy.yours,
      onBack: () => back(context),
      hero: const Txt.sub(AnonCopy.yoursLine, muted: true),
      sections: [
        if (all == null && !_failed)
          const Txt.caption(AnonCopy.reading)
        else if (all == null)
          PorcelainCard(
            child: Stacked([
              const Txt.sub(AnonCopy.cantRead),
              CapsuleButton(label: AnonCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
            ], gap: 10),
          )
        else if (mine.isEmpty)
          const PorcelainCard(
            child: Stacked([Txt.title(AnonCopy.none), Txt.sub(AnonCopy.noneLine, muted: true)], gap: 6),
          )
        else
          for (final q in mine) AnonCard(q: q, onChanged: _read),
        ListCard(
          children: [
            ListRow(
              title: AnonCopy.visit,
              subtitle: AnonCopy.book,
              leading: const IconCircle(glyph: RisoGlyph.calendar, kind: PorcelainKind.visit),
              onTap: () => to(context, 'F3'),
            ),
          ],
        ),
      ],
      action: dock(AnonCopy.ask, () => to(context, 'ANON')),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- DOC

/// DOC: a verified doctor's facts and the answers their askers let others read; Book when they take bookings.
class LiveDoctorPublic extends StatefulWidget {
  const LiveDoctorPublic({super.key});

  @override
  State<LiveDoctorPublic> createState() => _LiveDoctorPublicState();
}

class _LiveDoctorPublicState extends State<LiveDoctorPublic> {
  String? _word;

  LiveWorld get _live => LiveWorld.read(context)!;
  LiveAnon get _anon => _live.anon!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  Future<void> _read() async {
    final id = _anon.doctorOpen;
    if (id == null) {
      setState(() => _word = 'not_found');
      return;
    }
    final r = await _anon.service.doctor(id);
    if (!mounted) return;
    setState(() {
      if (r.ok) _anon.pages[id] = r.value!;
      _word = r.ok ? null : r.word;
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = _anon.pages[_anon.doctorOpen];
    final p = Porcelain.of(context);
    if (page == null) {
      return DetailScaffold(
        title: AnonCopy.verified,
        onBack: () => back(context),
        sections: [
          if (_word == null)
            const Txt.caption(AnonCopy.reading)
          else if (_word == 'not_found')
            const PorcelainCard(
              child: Stacked([Txt.title(AnonCopy.gone), Txt.sub(AnonCopy.goneLine, muted: true)], gap: 6),
            )
          else
            PorcelainCard(
              child: Stacked([
                const Txt.sub(AnonCopy.cantRead),
                CapsuleButton(label: AnonCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
              ], gap: 10),
            ),
        ],
      );
    }
    final d = page.doctor;
    return DetailScaffold(
      title: d.title,
      onBack: () => back(context),
      hero: Txt.sub([d.speciality, d.registered].whereType<String>().join(' · '), muted: true),
      sections: [
        Wrap(
          children: [KindPill(label: AnonCopy.verified, palette: PorcelainKind.visit.palette(p.colors))],
        ),
        Section(
          AnonCopy.answers,
          child: page.answers.isEmpty
              ? const Txt.sub(AnonCopy.answersNone, muted: true)
              : Stacked([
                  for (final a in page.answers)
                    PorcelainCard(
                      child: Stacked([
                        KindPill(label: a.topic, palette: PorcelainKind.later.palette(p.colors)),
                        AnonQuote(a.text),
                        Txt.sub(a.answer),
                        Txt.caption(_ago(a.at)),
                      ], gap: 8),
                    ),
                ]),
        ),
        if (_live.shorts != null)
          DoctorShorts(doctorId: d.id)
        else
          const SoonCard(title: AnonCopy.follow, line: AnonCopy.followLine),
        if (!page.bookable) const Txt.sub(AnonCopy.notBookable, muted: true),
      ],
      action: page.bookable
          ? dock(AnonCopy.bookThem, () {
              _live.book
                ?..startOver()
                ..doctorId = d.id;
              to(context, 'F5');
            })
          : null,
    );
  }
}
