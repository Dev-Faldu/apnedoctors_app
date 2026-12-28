part of 'pro2_the_day.dart';

// WATCH, LETTERS and PPAGE on the live server (20261227090000_followups_letters, FL-01 … FL-12): her follow-ups (the
// next morning's check-ins of her own visits, as answered, worse first), her letters and certificates (the facts are
// the visit's own record; every judgement is a blank only she fills; signing waits for each), and one patient's page
// (only her own visits, their card only while shared, her own medicines' doses and reports; the open is kept in their
// Who looked). Cache-first: the last read stays when the next can't reach the server.

abstract final class LiveAfterWords {
  static const months = LivePlistWords.months;
  static String dm(DateTime d) => '${d.day} ${months[d.month - 1]}';

  // WATCH
  static String said(WatchItem w) {
    final when = w.answeredAt;
    final day = when == null ? null : DateTime(when.year, when.month, when.day);
    final after = DateTime(w.visitDay.year, w.visitDay.month, w.visitDay.day + 1);
    final label = switch (w.answer) {
      CheckAnswer.worse => 'Worse',
      CheckAnswer.same => 'Same',
      CheckAnswer.better => 'Better',
      CheckAnswer.none => '',
    };
    if (w.answer == CheckAnswer.none) return 'Asked ${dm(w.askedOn)}. Asked once; it won’t ask again.';
    if (day != null && day == after) return 'Said $label the morning after their visit, ${dm(day)}.';
    return 'Said $label on ${dm(day ?? w.askedOn)}, after their visit on ${dm(w.visitDay)}.';
  }

  static const worseShown = 'On their phone, Worse showed 112 and 108 first, and an earlier visit to book.';
  static String quiet(int n) =>
      n == 1 ? 'Nobody worse. 1 checked on in the last 14 days.' : 'Nobody worse. $n checked on in the last 14 days.';
  static const nobodyTitle = 'Nobody to follow up yet';
  static const nobodyLine = 'After a visit you sign, the next morning’s check-in asks them once, in plain words.';
  static const readingWatch = 'Reading your follow-ups';
  static const notYet = 'Follow-ups show here once you’re approved';

  // LETTERS
  static const lettersLine =
      'Drafted from the visit’s own record, on your letterhead. Every judgement is left blank for you.';
  static const noneTitle = 'No letters yet';
  static const noneLine = 'Write one from a patient’s page, after their visit.';
  static const discharge =
      'Discharge summaries are written in ApneDoctors OS, with the hospital stay, and signed there.';
  static String signedLine(DoctorLetter l) {
    final s = l.signedAt!;
    final hh = s.hour % 12 == 0 ? 12 : s.hour % 12;
    final mm = s.minute.toString().padLeft(2, '0');
    return 'Signed ${dm(s)}, $hh:$mm ${s.hour < 12 ? 'am' : 'pm'}. In ${l.aboutName.split(' ').first}’s records.';
  }

  static String opened(DoctorLetter l) => 'Opened by ${l.aboutName.split(' ').first} on ${dm(l.openedAt!)}.';
  static const deleteDraft = 'Delete draft';
  static const readingLetters = 'Reading your letters';

  // PPAGE
  static String band(PatientPage p) => p.card != null
      ? 'Their card is shared with you for this visit · this look is in ${p.first}’s Who looked'
      : 'Only your own visits with ${p.first} · this look is in their Who looked';
  static String since(PatientPage p) => [
    if (p.age != null) '${p.age}',
    if (p.since != null) 'your patient since ${dm(p.since!)}' else 'first visit',
  ].join(' · ');
  static const card = 'Their card, as they wrote it';
  static const noAllergy = 'No allergy on their card';
  static const reportLine = 'As the lab printed it. It goes to them with your note, or 24 hours after signing.';
  static String yourNote(String n) => 'Your note: “$n”';
  static const noteTitle = 'Your note';
  static const noteLine = 'It goes with the report, exactly as you write it.';
  static const send = 'Send with the report';
  static String doses(PatientPage p) =>
      '${p.dosesTaken} of ${p.dosesDue} taken, as they marked them. Your medicines only, the last 14 days.';
  static const visits = 'Your visits with them';
  static String visitTitle(PageVisit v) => '${dm(v.day)}${v.token == null ? '' : ' · token ${v.token}'}';
  static String status(String s) => switch (s) {
    'done' => 'Seen',
    'in_room' => 'In your room',
    'called' => 'Called in',
    'checked_in' => 'Here',
    'missed' => 'Didn’t come',
    _ => 'Booked',
  };
  static String words(String r) => 'In their words: “$r”';
  static String plan(PageVisit v) => [
    if (v.medicines.isNotEmpty) v.medicines.join(', '),
    if (v.tests.isNotEmpty) 'tests: ${v.tests.join(', ')}',
    if (v.reviewDays != null) 'see again in ${v.reviewDays} days',
  ].join(' · ');
  static String checkin(PageVisit v) => switch (v.checkin) {
    CheckAnswer.worse => 'The next morning: Worse',
    CheckAnswer.same => 'The next morning: Same',
    CheckAnswer.better => 'The next morning: Better',
    CheckAnswer.none => 'The next morning: asked, no answer',
    null => '',
  };
  static const write = 'Write a letter';
  static const writeTitle = 'A letter for this visit';
  static const writeLine = 'The facts come from this visit’s record. Every judgement is left blank for you.';
  static const to = 'Who it’s to';
  static const toHint = 'Dr Suresh Iyer, Shalby Hospital';
  static const draft = 'Draft it';
  static const drafted = 'Drafted. Fill its blanks in Letters.';
  static const openLetters = 'Open Letters';
  static const reading = 'Reading their page';
  static const gone = 'This page isn’t yours to open';
  static const goneLine = 'Only a doctor they’ve booked sees their page, and only their own visits.';
}

/// Reads one kept list cache-first and says what happened.
mixin _AfterRead<T extends StatefulWidget> on State<T> {
  LivePro? pro;
  bool failed = false;
  bool refused = false;
  bool reading = false;

  Future<void> load();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = LiveWorld.maybeOf(context)?.pro;
    if (pro != null || p == null) return;
    pro = p;
    unawaited(again());
  }

  Future<void> again() async {
    if (reading) return;
    setState(() => reading = true);
    try {
      await load();
    } finally {
      if (mounted) setState(() => reading = false);
    }
  }

  void outcome(MAnswer<Object?> r) {
    if (!mounted) return;
    setState(() {
      failed = !r.ok;
      refused = r.word == 'not_a_verified_doctor' || r.word == 'not_your_patient';
    });
  }

  Widget waiting(String readingLabel, {String? refusedTitle, String? refusedLine}) {
    if (!failed) {
      return Semantics(
        label: readingLabel,
        child: const ExcludeSemantics(
          child: Skeleton(
            label: null,
            child: Column(
              children: [
                SkeletonLine(style: PorcelainText.title),
                SizedBox(height: 12),
                SkeletonLine(style: PorcelainText.body, widthFactor: .7),
              ],
            ),
          ),
        ),
      );
    }
    return PorcelainCard(
      child: Stacked([
        const ProIconCircle(RisoGlyph.fam),
        Txt.title(refused ? (refusedTitle ?? LiveAfterWords.notYet) : LivePlistWords.cantRead),
        if (refused && refusedLine != null) Txt.sub(refusedLine, muted: true),
        if (!refused)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: LivePlistWords.tryAgain,
              tone: CapsuleTone.white,
              busy: reading,
              onPressed: again,
            ),
          ),
      ], gap: 8),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ WATCH

class LiveProWatch extends StatefulWidget {
  const LiveProWatch({super.key});

  @override
  State<LiveProWatch> createState() => _LiveProWatchState();
}

class _LiveProWatchState extends State<LiveProWatch> with _AfterRead<LiveProWatch> {
  @override
  Future<void> load() async {
    final p = pro!;
    final r = await p.after.service.watch();
    if (r.value case final v?) p.after.watch = v;
    outcome(r);
  }

  RolePalette _palette(CheckAnswer k, PorcelainColors c) => switch (k) {
    CheckAnswer.worse => RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep),
    CheckAnswer.same => PorcelainKind.later.palette(c),
    CheckAnswer.better => PorcelainKind.report.palette(c),
    CheckAnswer.none => RolePalette(fill: c.stack1, deep: c.muted, print: c.muted),
  };

  static const _pill = {
    CheckAnswer.worse: 'Worse',
    CheckAnswer.same: 'Same',
    CheckAnswer.better: 'Better',
    CheckAnswer.none: 'No answer',
  };

  Widget _row(WatchItem w) {
    final c = Porcelain.of(context).colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pressable(
            onTap: () {
              pro?.after.pageKey = w.key;
              to(context, 'PPAGE');
            },
            semanticLabel: '${w.who}. ${LiveAfterWords.said(w)}',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PatientMark(w.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(w.who, bold: true),
                      Text(LiveAfterWords.said(w), style: PorcelainText.body.copyWith(color: c.muted)),
                      const SizedBox(height: 6),
                      KindPill(label: _pill[w.answer]!, palette: _palette(w.answer, c)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (w.answer == CheckAnswer.worse) ...[
            const SizedBox(height: 10),
            Txt.label(LiveAfterWords.worseShown, muted: true),
            const SizedBox(height: 10),
            CapsuleButton(
              label: WatchWords.call,
              icon: RisoGlyph.phone,
              onPressed: () => _callSoon(context, w.name.split(' ').first),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final all = pro?.after.watch;
    final worse = all?.where((w) => w.answer == CheckAnswer.worse).length ?? 0;
    return DetailScaffold(
      title: WatchWords.title,
      onBack: () => back(context),
      hero: all == null || all.isEmpty
          ? null
          : Txt.sub(worse > 0 ? WatchWords.line : LiveAfterWords.quiet(all.length), muted: true),
      sections: [
        if (all == null)
          waiting(LiveAfterWords.readingWatch)
        else if (all.isEmpty)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.heart),
              const Txt.title(LiveAfterWords.nobodyTitle),
              const Txt.sub(LiveAfterWords.nobodyLine, muted: true),
            ], gap: 8),
          )
        else ...[
          if (failed) const Txt.label(LivePlistWords.stale, muted: true),
          for (final k in CheckAnswer.values)
            if (all.any((w) => w.answer == k))
              Section(
                WatchWords.sections[Checked.values[k.index]]!,
                child: PorcelainCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (n, w) in all.where((w) => w.answer == k).indexed) ...[
                        if (n > 0)
                          Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                        _row(w),
                      ],
                    ],
                  ),
                ),
              ),
        ],
        const Txt.label(WatchWords.rule, muted: true),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- LETTERS

class LiveProLetters extends StatefulWidget {
  const LiveProLetters({super.key});

  @override
  State<LiveProLetters> createState() => _LiveProLettersState();
}

class _LiveProLettersState extends State<LiveProLetters> with _AfterRead<LiveProLetters> {
  String? _busy;
  final Map<String, String> _said = {};

  @override
  Future<void> load() async {
    final p = pro!;
    final r = await p.after.service.letters();
    if (r.value case final v?) p.after.letters = v;
    outcome(r);
  }

  void _replace(DoctorLetter l) {
    final p = pro!;
    p.after.letters = [for (final x in p.after.letters ?? const <DoctorLetter>[]) x.id == l.id ? l : x];
  }

  Future<void> _fill(DoctorLetter l, String key) async {
    final words = await showPorcelainSheet<String>(
      context,
      title: LetterCopy.blank(key),
      builder: (context) => _BlankSheet(text: l.blanks[key] ?? '', hint: LetterCopy.blankHint(key)),
    );
    if (words == null || words.trim().isEmpty || !mounted) return;
    setState(() => _busy = l.id);
    final r = await pro!.after.service.fill(l.id, key, words);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.value case final v?) {
        _replace(v);
        _said.remove(l.id);
      } else {
        _said[l.id] = LetterCopy.refused(r.word);
      }
    });
  }

  Future<void> _sign(DoctorLetter l) async {
    setState(() => _busy = l.id);
    final r = await pro!.after.service.sign(l.id);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.value case final v?) {
        _replace(v);
        _said.remove(l.id);
      } else {
        _said[l.id] = LetterCopy.refused(r.word);
      }
    });
  }

  Future<void> _delete(DoctorLetter l) async {
    setState(() => _busy = l.id);
    final r = await pro!.after.service.delete(l.id);
    if (!mounted) return;
    setState(() {
      _busy = null;
      if (r.ok) {
        pro!.after.letters = [
          for (final x in pro!.after.letters ?? const <DoctorLetter>[])
            if (x.id != l.id) x,
        ];
      } else {
        _said[l.id] = LetterCopy.refused(r.word);
      }
    });
  }

  Widget _footer(DoctorLetter l) {
    final c = Porcelain.of(context).colors;
    final open = l.open;
    final busy = _busy == l.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_said[l.id] case final s?) ...[
          Semantics(liveRegion: true, child: Txt.label(s, color: c.warningDeep, bold: true)),
          const SizedBox(height: 8),
        ],
        if (l.signed) ...[
          Semantics(liveRegion: true, child: TakenPill(label: LiveAfterWords.signedLine(l))),
          if (l.openedAt != null) ...[const SizedBox(height: 8), Txt.caption(LiveAfterWords.opened(l))],
          const SizedBox(height: 10),
          CapsuleButton(
            label: PaperWords.shareAsPdf,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: () async {
              final doc = letterDoc(l);
              if (doc == null) return;
              final wrong = await LiveWorld.read(context)?.save(SharePdf(doc));
              if (mounted && wrong != null) setState(() => _said[l.id] = wrong);
            },
          ),
        ] else ...[
          if (open.isNotEmpty) ...[
            Txt.label(LettersWords.blanks(open.length), color: c.warningDeep, bold: true),
            const SizedBox(height: 8),
          ],
          CapsuleButton(
            label: LettersWords.sign,
            expand: true,
            busy: busy,
            onPressed: open.isEmpty && !busy ? () => _sign(l) : null,
          ),
          const SizedBox(height: 8),
          CapsuleButton(
            label: LiveAfterWords.deleteDraft,
            tone: CapsuleTone.white,
            expand: true,
            onPressed: busy ? null : () => _delete(l),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = pro?.after.letters;
    return DetailScaffold(
      title: LettersWords.title,
      onBack: () => back(context),
      hero: const Txt.sub(LiveAfterWords.lettersLine, muted: true),
      sections: [
        if (all == null)
          waiting(LiveAfterWords.readingLetters)
        else if (all.isEmpty)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.records),
              const Txt.title(LiveAfterWords.noneTitle),
              const Txt.sub(LiveAfterWords.noneLine, muted: true),
            ], gap: 8),
          )
        else ...[
          if (failed) const Txt.label(LivePlistWords.stale, muted: true),
          for (final l in all)
            LetterPaper(letter: l, onFill: l.signed || _busy == l.id ? null : (k) => _fill(l, k), footer: _footer(l)),
        ],
        const Txt.label(LiveAfterWords.discharge, muted: true),
        const Txt.label(LettersWords.rule, muted: true),
      ],
    );
  }
}

/// One blank, in her words: the sheet owns its field and gives back what was typed.
class _BlankSheet extends StatefulWidget {
  const _BlankSheet({required this.text, required this.hint});

  final String text;
  final String hint;

  @override
  State<_BlankSheet> createState() => _BlankSheetState();
}

class _BlankSheetState extends State<_BlankSheet> {
  late final _field = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PzInput(controller: _field, hint: widget.hint, lines: 3, autofocus: true),
      const SizedBox(height: 16),
      CapsuleButton(
        label: LettersWords.save,
        expand: true,
        onPressed: () => Navigator.of(context).maybePop(_field.text),
      ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------ PPAGE

class LiveProPage extends StatefulWidget {
  const LiveProPage({super.key});

  @override
  State<LiveProPage> createState() => _LiveProPageState();
}

class _LiveProPageState extends State<LiveProPage> with _AfterRead<LiveProPage> {
  String? _said;
  String? _drafted;

  String? get _key => pro?.after.pageKey;

  @override
  Future<void> load() async {
    final p = pro!;
    final key = _key;
    if (key == null) {
      outcome(const MAnswer.no('not_your_patient'));
      return;
    }
    final r = await p.after.service.page(key);
    if (r.value case final v?) p.after.pages[key] = v;
    outcome(r);
  }

  Future<void> _note(PageReport o) async {
    final words = await showPorcelainSheet<String>(
      context,
      title: LiveAfterWords.noteTitle,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(LiveAfterWords.noteLine, style: PorcelainText.body.copyWith(color: Porcelain.of(context).colors.muted)),
          const SizedBox(height: 12),
          const _BlankSheet(text: '', hint: PageWords.noteHint),
        ],
      ),
    );
    if (words == null || words.trim().length < 2 || !mounted) return;
    final r = await pro!.doctorLabs.note(o.id, words.trim());
    if (!mounted) return;
    if (r.ok) {
      await again();
    } else {
      setState(() => _said = LetterCopy.refused(r.word));
    }
  }

  Future<void> _write(PageVisit v) async {
    final got = await showPorcelainSheet<(LetterKind, String)>(
      context,
      title: LiveAfterWords.writeTitle,
      builder: (context) => const _WriteSheet(),
    );
    if (got == null || !mounted) return;
    final r = await pro!.after.service.draft(v.id, got.$1, got.$2);
    if (!mounted) return;
    setState(() {
      if (r.value case final l?) {
        pro!.after.letters = [l, ...?pro!.after.letters];
        _drafted = v.id;
        _said = null;
      } else {
        _said = LetterCopy.refused(r.word);
      }
    });
  }

  Widget _event({
    required String pill,
    required PorcelainKind kind,
    required String date,
    required String title,
    String? line,
    Widget? child,
  }) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              KindPill(label: pill, palette: kind.palette(c)),
              Txt.label(date, muted: true),
            ],
          ),
          const SizedBox(height: 10),
          Txt.sub(title, bold: true),
          if (line != null && line.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(line, style: PorcelainText.body.copyWith(color: c.muted)),
          ],
          if (child != null) ...[const SizedBox(height: 12), child],
        ],
      ),
    );
  }

  Widget _visit(PageVisit v) {
    final seen = v.status == 'done' || v.status == 'in_room';
    return _event(
      pill: 'Visit',
      kind: PorcelainKind.visit,
      date: LiveAfterWords.visitTitle(v),
      title: LiveAfterWords.status(v.status),
      line: [
        if (v.reason != null) LiveAfterWords.words(v.reason!),
        if (v.signedAt != null && LiveAfterWords.plan(v).isNotEmpty) 'Your plan: ${LiveAfterWords.plan(v)}',
        if (v.checkin != null) LiveAfterWords.checkin(v),
      ].join('\n'),
      child: !seen
          ? null
          : Align(
              alignment: Alignment.centerLeft,
              child: _drafted == v.id
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(liveRegion: true, child: const TakenPill(label: LiveAfterWords.drafted)),
                        const SizedBox(height: 8),
                        CapsuleButton(
                          label: LiveAfterWords.openLetters,
                          tone: CapsuleTone.white,
                          onPressed: () => to(context, 'LETTERS'),
                        ),
                      ],
                    )
                  : CapsuleButton(label: LiveAfterWords.write, tone: CapsuleTone.white, onPressed: () => _write(v)),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final key = _key;
    final page = key == null ? null : pro?.after.pages[key];
    if (page == null) {
      return DetailScaffold(
        title: PageWords.yours,
        onBack: () => back(context),
        sections: [
          waiting(LiveAfterWords.reading, refusedTitle: LiveAfterWords.gone, refusedLine: LiveAfterWords.goneLine),
        ],
      );
    }
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    final open = page.visits
        .where(
          (v) =>
              const {'booked', 'checked_in', 'called', 'in_room'}.contains(v.status) &&
              DateTime(v.day.year, v.day.month, v.day.day) == today,
        )
        .firstOrNull;
    return DetailScaffold(
      title: page.name,
      onBack: () => back(context),
      band: Container(
        width: double.infinity,
        color: c.stack1,
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
        child: Txt.label(LiveAfterWords.band(page), color: c.ink, bold: true),
      ),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PatientMark(page.name),
              const SizedBox(width: 12),
              Expanded(child: Txt.sub(LiveAfterWords.since(page), muted: true)),
            ],
          ),
          if (open != null) ...[
            const SizedBox(height: 14),
            CapsuleButton(
              label: PageWords.brief,
              onPressed: () {
                pro?.visitId = open.id;
                to(context, 'PBRIEF');
              },
            ),
          ],
        ],
      ),
      sections: [
        if (failed) const Txt.label(LivePlistWords.stale, muted: true),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.label(s, color: c.warningDeep, bold: true)),
        if (key != null) PatientTools(patientKey: key, name: page.name),
        if (page.card case final card?)
          Section(
            LiveAfterWords.card,
            child: ListCard(
              children: [
                if (card.allergies.isEmpty)
                  ListRow(
                    title: LiveAfterWords.noAllergy,
                    leading: const ProIconCircle(RisoGlyph.allergy),
                    chevron: false,
                  ),
                for (final a in card.allergies)
                  ListRow(
                    title: a,
                    subtitle: PageWords.allergy,
                    leading: const ProIconCircle(RisoGlyph.allergy),
                    chevron: false,
                  ),
                for (final x in card.conditions)
                  ListRow(title: x, leading: const ProIconCircle(RisoGlyph.records), chevron: false),
              ],
            ),
          ),
        if (page.reviewOn != null || page.reports.isNotEmpty || page.dosesDue > 0)
          Section(
            PageWords.timeline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (page.reviewOn case final d?) ...[
                  _event(
                    pill: LivePlistWords.review,
                    kind: PorcelainKind.later,
                    date: LiveAfterWords.dm(d),
                    title: LivePlistWords.reviewLine(d),
                  ),
                  const SizedBox(height: 12),
                ],
                for (final o in page.reports) ...[
                  _event(
                    pill: 'Report',
                    kind: PorcelainKind.report,
                    date: LiveAfterWords.dm(o.signedAt),
                    title: o.lab,
                    line: LiveAfterWords.reportLine,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final x in o.results)
                          LabValue(x.name, [x.value, ?x.unit].join(' '), range: x.range, mark: x.flag),
                        const SizedBox(height: 4),
                        if (o.note case final n?)
                          Text(LiveAfterWords.yourNote(n), style: PorcelainText.body.copyWith(color: c.ink))
                        else
                          Align(
                            alignment: Alignment.centerLeft,
                            child: CapsuleButton(label: PageWords.note, onPressed: () => _note(o)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (page.dosesDue > 0)
                  _event(
                    pill: 'Doses',
                    kind: PorcelainKind.now,
                    date:
                        '${LiveAfterWords.dm(today.subtract(const Duration(days: 13)))} – ${LiveAfterWords.dm(today)}',
                    title: LiveAfterWords.doses(page),
                    child: DoseGrid(page.grid(today)),
                  ),
              ],
            ),
          ),
        Section(
          LiveAfterWords.visits,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, v) in page.visits.indexed) ...[if (i > 0) const SizedBox(height: 12), _visit(v)],
            ],
          ),
        ),
        const Txt.label(PageWords.notShared, muted: true),
      ],
    );
  }
}

/// Which letter and who it's to; the sheet owns its field and gives back what was chosen.
class _WriteSheet extends StatefulWidget {
  const _WriteSheet();

  @override
  State<_WriteSheet> createState() => _WriteSheetState();
}

class _WriteSheetState extends State<_WriteSheet> {
  var _kind = LetterKind.referral;
  final _to = TextEditingController();

  @override
  void dispose() {
    _to.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final to = _to.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(LiveAfterWords.writeLine, style: PorcelainText.body.copyWith(color: c.muted)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in LetterKind.values)
              ChoiceCapsule(
                label: LetterCopy.kind(k),
                expand: false,
                selected: _kind == k,
                onTap: () => setState(() {
                  _kind = k;
                  if (_to.text.trim().isEmpty) _to.text = LetterCopy.toDefault(k);
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Txt.label(LiveAfterWords.to, bold: true),
        const SizedBox(height: 6),
        PzInput(controller: _to, hint: LiveAfterWords.toHint, onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        CapsuleButton(
          label: LiveAfterWords.draft,
          expand: true,
          onPressed: to.length < 2 ? null : () => Navigator.of(context).maybePop((_kind, to)),
        ),
      ],
    );
  }
}
