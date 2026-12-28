// S9, OB-GYN's pregnancy line, on the live server (`20261229110000_pro_tool_pregnancy`, PG-01 … PG-07): how she
// dated the pregnancy, forty week beads with today's, every stop on her plan at its week, a stop past its weeks and not
// marked done first with Remind or Offer a time (her words, once in three days), a stop marked done on its day with
// what was filed, a mistake struck with her reason, the line closed without a reason asked. Under the PCPNDT Act no
// tool records or shows the baby's sex: no field for it, and words that would tell it are refused.

part of 'pro15_tools.dart';

/// S9 for one patient, opened from their page.
class LivePregnancy extends StatefulWidget {
  const LivePregnancy({super.key, this.sample});

  final LiveTools? sample;

  @override
  State<LivePregnancy> createState() => _LivePregnancyState();
}

class _LivePregnancyState extends State<LivePregnancy> with _ToolRead<LivePregnancy> {
  String? _said;
  String? _sent;
  var _busy = false;

  @override
  LiveTools? get sample => widget.sample;

  String? get _key => tools?.patientKey;

  @override
  Future<void> load() async {
    final t = tools!;
    final key = _key;
    if (key == null) return;
    final r = await t.service.entries(key, 'S9');
    if (r.value case final v?) t.entries[(key, 'S9')] = v;
    final n = await t.service.lastNote(key, 'S9');
    if (n.value case final v?) t.notes[(key, 'S9')] = v.at;
    outcome(r);
  }

  /// Keeps one entry, then reads the line again; a refusal is said where she's looking.
  Future<bool> _add(String kind, Map<String, Object?> data, DateTime at) async {
    final t = tools!;
    setState(() => _busy = true);
    final r = await t.service.add(_key!, 'S9', kind, data, at);
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _said = r.ok ? null : ToolWords.refusal(r.word);
    });
    if (r.ok) await again();
    return r.ok;
  }

  Future<void> _date(PregDating? now) async {
    final today = istDay(clock.now());
    final got = await showPorcelainSheet<Map<String, Object?>>(
      context,
      title: PregnancyWords.setTitle,
      builder: (context) => _DatingSheet(today: today, initial: now),
    );
    if (got == null || !mounted) return;
    await _add('pregnancy', got, clock.now());
  }

  /// A stop on her plan, starting at the week after today's.
  Future<void> _addStop(int? days) async {
    final got = await showPorcelainSheet<Map<String, Object?>>(
      context,
      title: PregnancyWords.addStop,
      builder: (context) => _StopSheet(start: days == null ? 12 : (days ~/ 7 + 1).clamp(4, 42)),
    );
    if (got == null || !mounted) return;
    await _add('stop', got, clock.now());
  }

  /// One stop, read in full; Mark it done, or strike from there.
  Future<void> _openStop(PregnancyRecord rec, PregStop s, StopState st) async {
    final done = rec.done[s.id];
    final pick = await showPorcelainSheet<String>(
      context,
      title: PregnancyWords.stopTitle(s),
      builder: (context) => Stacked([
        Txt.sub(PregnancyWords.kindWord(s.kind)),
        Txt.sub(PregnancyWords.stopLine(s, st, rec)),
        if (done == null)
          CapsuleButton(
            label: PregnancyWords.markDone,
            expand: true,
            onPressed: () => Navigator.of(context).pop('done'),
          ),
        CapsuleButton(
          label: done == null ? PregnancyWords.stopWrong : PregnancyWords.doneWrong,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(context).pop(done == null ? 'stop' : 'unmark'),
        ),
      ], gap: 10),
    );
    if (!mounted) return;
    switch (pick) {
      case 'done':
        await _markDone(rec, s);
      case 'stop':
        await _strike(s.id, PregnancyWords.stopTitle(s));
      case 'unmark':
        await _strike(done!.id, PregnancyWords.stopLine(s, st, rec));
    }
  }

  Future<void> _markDone(PregnancyRecord rec, PregStop s) async {
    final today = istDay(clock.now());
    final first = rec.dating?.datedOn ?? today.subtract(const Duration(days: 320));
    final got = await showPorcelainSheet<(DateTime, String?)>(
      context,
      title: PregnancyWords.stopTitle(s),
      builder: (context) => _DoneSheet(today: today, first: first),
    );
    if (got == null || !mounted) return;
    await _add('done', {'stop': s.id, 'filed': ?got.$2}, _atFor(got.$1, today));
  }

  Future<void> _strike(String id, String what) async {
    final reason = await showPorcelainSheet<String>(
      context,
      title: GrowthWords.strikeTitle,
      builder: (context) => _ReasonSheet(what: what),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final r = await tools!.service.strike(id, reason);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok ? null : ToolWords.refusal(r.word);
    });
    if (r.ok) await again();
  }

  Future<void> _close() async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: PregnancyWords.closeAsk,
      builder: (context) => Stacked([
        const Txt.sub(PregnancyWords.closeLine),
        CapsuleButton(label: PregnancyWords.closeIt, expand: true, onPressed: () => Navigator.of(context).pop(true)),
      ], gap: 12),
    );
    if (yes == true && mounted) await _add('closed', const {}, clock.now());
  }

  /// Her note about the stops passed, to their conversation with her; with Offer a time, one of her own free tokens.
  Future<void> _write(List<PregStop> passed, String first, {required bool offer}) async {
    final t = tools!;
    final world = LiveWorld.maybeOf(context);
    final doctor = world?.pro?.me?.fullName ?? world?.me.full ?? '';
    final surname = doctor.trim().split(' ').where((w) => w.isNotEmpty).lastOrNull;
    if (offer && t.free == null) {
      setState(() => _busy = true);
      final f = await t.service.freeTokens();
      if (!mounted) return;
      setState(() => _busy = false);
      t.free = f.value;
    }
    if (!mounted) return;
    final text = await showPorcelainSheet<String>(
      context,
      title: '${offer ? PregnancyWords.offer : PregnancyWords.remind} $first',
      builder: (context) => _PregNoteSheet(
        first: first,
        passed: passed,
        doctor: surname == null ? null : 'Dr $surname',
        free: offer ? (t.free ?? const []) : null,
      ),
    );
    if (text == null || !mounted) return;
    final key = _key!;
    setState(() => _busy = true);
    final r = await t.service.note(key, 'S9', text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.value case final at?) {
        t.notes[(key, 'S9')] = at;
        _said = null;
        _sent = LiveReviewWords.sentAt(first, at);
      } else {
        _said = r.word == 'too_soon' ? GrowthWords.tooSoon : ToolWords.refusal(r.word);
      }
    });
  }

  Widget _noKey(BuildContext context) => DetailScaffold(
    title: PregnancyWords.title,
    onBack: () => back(context),
    hero: const Txt.sub(PregnancyWords.openLine, muted: true),
    sections: [
      Align(
        alignment: Alignment.centerLeft,
        child: CapsuleButton(label: GrowthWords.openPatients, onPressed: () => to(context, 'PLIST')),
      ),
    ],
  );

  Widget _law(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RisoIcon(RisoGlyph.lock, size: 22, color: c.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Text(PregnancyWords.law, style: PorcelainText.body.copyWith(color: c.ink)),
          ),
        ],
      ),
    );
  }

  static Check _check(StopState s) => switch (s) {
    StopState.done => Check.done,
    StopState.passed => Check.missing,
    _ => Check.waiting,
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final key = _key;
    if (tools != null && key == null) return _noKey(context);
    final entries = key == null ? null : tools?.entries[(key, 'S9')];
    if (entries == null) {
      return DetailScaffold(
        title: PregnancyWords.title,
        onBack: () => back(context),
        sections: [waiting(PregnancyWords.reading)],
      );
    }
    final rec = PregnancyRecord.from(entries);
    final today = istDay(clock.now());
    final name = tools!.patientName ?? PregnancyWords.thisPatient;
    final first = name.split(' ').first;
    final d = rec.dating;
    final noted = tools!.notes[(key, 'S9')];
    final canWrite = noted == null || clock.now().difference(noted) >= const Duration(days: 3);
    final said = [
      if (failed) const Txt.label(ToolWords.cantRead, muted: true),
      if (_said case final s?) Semantics(liveRegion: true, child: Txt.label(s, color: c.warningDeep, bold: true)),
    ];
    if (rec.closedOn case final closed?) {
      return DetailScaffold(
        title: PregnancyWords.title,
        onBack: () => back(context),
        hero: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Txt.sub(name, bold: true), Txt.sub(PregnancyWords.closedOn(closed), muted: true)],
        ),
        sections: [
          ...said,
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(label: PregnancyWords.newLine, onPressed: _busy ? null : () => _date(null)),
          ),
          _law(context),
        ],
      );
    }
    final passed = rec.passed(today);
    final days = d?.days(today);
    final checks = <int, Check>{};
    for (final s in rec.stops) {
      final ch = _check(rec.stateOf(s, today));
      final had = checks[s.week];
      // a stop past its weeks shows over one to come, and one to come over one done
      if (had == null || ch.index > had.index) checks[s.week] = ch;
    }
    return DetailScaffold(
      title: PregnancyWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.sub(name, bold: true),
          if (d != null && days != null) ...[
            Text(PregnancyWords.weeks(days), style: PorcelainText.display.copyWith(color: c.ink)),
            Txt.caption(PregnancyWords.dated(d)),
          ],
        ],
      ),
      sections: [
        ...said,
        if (d == null || days == null)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.calendar),
              const Txt.title(PregnancyWords.setTitle),
              const Txt.label(PregnancyWords.setLine, muted: true),
              CapsuleButton(label: PregnancyWords.addDating, onPressed: _busy ? null : () => _date(null)),
            ], gap: 10),
          )
        else ...[
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  label:
                      'Week ${(days ~/ 7).clamp(0, 42)} of 40. ${[for (final s in rec.stops) '${PregnancyWords.stopTitle(s)}: ${PregnancyWords.stopLine(s, rec.stateOf(s, today), rec)}'].join('. ')}',
                  child: ExcludeSemantics(
                    child: SizedBox(
                      height: 120,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: PregnancyBeadsPainter(
                            now: (days ~/ 7).clamp(1, 40),
                            stops: checks,
                            ink: c.ink,
                            ring: c.hairlineStrong,
                            past: c.muted,
                            warn: c.warning,
                            warnDeep: c.warningDeep,
                            brand: c.brand,
                            card: c.card,
                            text: MediaQuery.textScalerOf(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Txt.caption(PregnancyWords.key),
                const Txt.caption(PregnancyWords.formula),
                Txt.caption(d.byNaegele ? PregnancyWords.byRule : PregnancyWords.asSet),
              ],
            ),
          ),
          if (passed.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(PorcelainSpace.s4),
              decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.label(PregnancyWords.passedTitle, color: c.warningDeep, bold: true),
                  for (final s in passed) ...[
                    const SizedBox(height: 6),
                    Txt.sub(PregnancyWords.stopTitle(s), bold: true),
                    Text(PregnancyWords.passedLine(s, d), style: PorcelainText.body.copyWith(color: c.ink)),
                  ],
                  if (noted != null) ...[
                    const SizedBox(height: 6),
                    Text(PregnancyWords.wrote(first, noted), style: PorcelainText.body.copyWith(color: c.ink)),
                  ],
                  const SizedBox(height: 10),
                  if (_sent case final s?)
                    Semantics(liveRegion: true, child: TakenPill(label: s))
                  else if (!canWrite)
                    Txt.label(PregnancyWords.writeAgain(noted), color: c.warningDeep)
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CapsuleButton(
                          label: PregnancyWords.remind,
                          onPressed: _busy ? null : () => _write(passed, first, offer: false),
                        ),
                        CapsuleButton(
                          label: PregnancyWords.offer,
                          tone: CapsuleTone.white,
                          onPressed: _busy ? null : () => _write(passed, first, offer: true),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          Section(
            PregnancyWords.plan,
            child: rec.stops.isEmpty
                ? const Txt.label(PregnancyWords.noStops, muted: true)
                : ListCard(
                    children: [
                      for (final s in rec.stops)
                        ListRow(
                          title: PregnancyWords.stopTitle(s),
                          subtitle: PregnancyWords.stopLine(s, rec.stateOf(s, today), rec),
                          leading: CheckBead(_check(rec.stateOf(s, today))),
                          onTap: _busy ? null : () => _openStop(rec, s, rec.stateOf(s, today)),
                        ),
                    ],
                  ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: PregnancyWords.addStop,
              tone: passed.isNotEmpty && canWrite && _sent == null ? CapsuleTone.white : CapsuleTone.ink,
              onPressed: _busy ? null : () => _addStop(days),
            ),
          ),
          ListCard(
            children: [
              ListRow(
                title: PregnancyWords.dating,
                subtitle: PregnancyWords.dated(d),
                trailing: Txt.label(PregnancyWords.change, color: c.ink, bold: true),
                chevron: false,
                onTap: _busy ? null : () => _date(d),
              ),
              ListRow(title: PregnancyWords.close, onTap: _busy ? null : _close),
            ],
          ),
        ],
        _law(context),
        const Txt.label(PregnancyWords.rule, muted: true),
      ],
    );
  }
}

/// How she dated the pregnancy: the first day of the last period (the due date by Naegele's rule, hers to move) or a
/// dating scan (the due date as it gave it).
class _DatingSheet extends StatefulWidget {
  const _DatingSheet({required this.today, this.initial});

  final DateTime today;
  final PregDating? initial;

  @override
  State<_DatingSheet> createState() => _DatingSheetState();
}

class _DatingSheetState extends State<_DatingSheet> {
  late bool? _scan = widget.initial?.byScan;
  late var _dated = widget.initial?.datedOn ?? widget.today.subtract(const Duration(days: 56));
  late var _due = widget.initial?.dueOn ?? naegele(widget.today.subtract(const Duration(days: 56)));
  late var _dueSet = widget.initial != null;
  String? _wrong;

  void _datedTo(DateTime d) => setState(() {
    _dated = d;
    if (!_dueSet && _scan == false) _due = naegele(d);
  });

  Map<String, Object?> get _data => {
    'dated_by': _scan! ? 'scan' : 'lmp',
    'dated_on': _isoDay(_dated),
    'due_on': _isoDay(_due),
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = widget.today;
    return Stacked([
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (scan, label) in [(false, PregnancyWords.byLmp), (true, PregnancyWords.byScan)])
            ChoiceCapsule(
              label: label,
              selected: _scan == scan,
              expand: false,
              onTap: () => setState(() {
                _scan = scan;
                if (!scan && !_dueSet) _due = naegele(_dated);
              }),
            ),
        ],
      ),
      if (_scan != null) ...[
        Txt.label(_scan! ? PregnancyWords.scanDay : PregnancyWords.lmpDay, bold: true),
        _DayWheels(first: t.subtract(const Duration(days: 320)), last: t, value: _dated, onChanged: _datedTo),
        const Txt.label(PregnancyWords.dueDay, bold: true),
        _DayWheels(
          first: t.subtract(const Duration(days: 60)),
          last: t.add(const Duration(days: 310)),
          value: _due,
          onChanged: (d) => setState(() {
            _due = d;
            _dueSet = true;
          }),
        ),
        if (!_scan! && _due == naegele(_dated))
          Txt.label(PregnancyWords.dueByRule(_due), muted: true)
        else if (!_scan!)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: PregnancyWords.useRule,
              tone: CapsuleTone.white,
              onPressed: () => setState(() => _due = naegele(_dated)),
            ),
          ),
      ],
      if (_wrong case final w?) Semantics(liveRegion: true, child: Txt.label(w, color: c.warningDeep, bold: true)),
      CapsuleButton(
        label: PregnancyWords.save,
        expand: true,
        onPressed: _scan == null
            ? null
            : () {
                if (!pregnancyEntryOk('pregnancy', _data, t)) {
                  setState(() => _wrong = PregnancyWords.dueWrong);
                  return;
                }
                Navigator.of(context).pop(_data);
              },
      ),
    ], gap: 12);
  }
}

/// A stop on her plan: a visit, a scan or a test, at a week or a window of weeks, in her words.
class _StopSheet extends StatefulWidget {
  const _StopSheet({required this.start});

  final int start;

  @override
  State<_StopSheet> createState() => _StopSheetState();
}

class _StopSheetState extends State<_StopSheet> {
  final _what = TextEditingController();
  StopKind? _kind;
  late var _week = widget.start;
  int? _until;
  String? _wrong;

  @override
  void dispose() {
    _what.dispose();
    super.dispose();
  }

  void _save() {
    final what = _what.text.trim();
    if (tellsSex(what)) {
      setState(() => _wrong = PregnancyWords.sexRefused);
      return;
    }
    final data = {'week': _week, 'until_week': ?_until, 'kind': _kind!.name, 'what': what};
    if (!pregnancyEntryOk('stop', data, DateTime.now())) {
      setState(() => _wrong = PregnancyWords.whatShort);
      return;
    }
    Navigator.of(context).pop(data);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Stacked([
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final k in StopKind.values)
            ChoiceCapsule(
              label: PregnancyWords.kindWord(k),
              selected: _kind == k,
              expand: false,
              onTap: () => setState(() => _kind = k),
            ),
        ],
      ),
      const Txt.label(PregnancyWords.atWeek, bold: true),
      WheelPicker(
        count: 39,
        selected: _week - 4,
        label: (i) => '${i + 4}',
        onChanged: (i) => setState(() {
          _week = i + 4;
          if (_until != null && _until! <= _week) _until = _week < 42 ? _week + 1 : null;
        }),
        semanticLabel: PregnancyWords.atWeek,
        tabular: true,
      ),
      if (_week < 42)
        ChoiceCapsule(
          label: PregnancyWords.window,
          selected: _until != null,
          expand: false,
          onTap: () => setState(() => _until = _until == null ? _week + 1 : null),
        ),
      if (_until != null) ...[
        const Txt.label(PregnancyWords.untilWeek, bold: true),
        WheelPicker(
          count: 42 - _week,
          selected: _until! - _week - 1,
          label: (i) => '${_week + 1 + i}',
          onChanged: (i) => setState(() => _until = _week + 1 + i),
          semanticLabel: PregnancyWords.untilWeek,
          tabular: true,
        ),
      ],
      const Txt.label(PregnancyWords.what, bold: true),
      PzInput(controller: _what, hint: PregnancyWords.whatHint, onChanged: (_) => setState(() => _wrong = null)),
      if (_wrong case final w?) Semantics(liveRegion: true, child: Txt.label(w, color: c.warningDeep, bold: true)),
      CapsuleButton(
        label: PregnancyWords.save,
        expand: true,
        onPressed: _kind == null || _what.text.trim().isEmpty ? null : _save,
      ),
    ], gap: 12);
  }
}

/// A stop done: the day it happened, and what was filed, as filed.
class _DoneSheet extends StatefulWidget {
  const _DoneSheet({required this.today, required this.first});

  final DateTime today;
  final DateTime first;

  @override
  State<_DoneSheet> createState() => _DoneSheetState();
}

class _DoneSheetState extends State<_DoneSheet> {
  final _filed = TextEditingController();
  late var _on = widget.today;
  String? _wrong;

  @override
  void dispose() {
    _filed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Stacked([
      const Txt.label(PregnancyWords.doneOn, bold: true),
      _DayWheels(first: widget.first, last: widget.today, value: _on, onChanged: (d) => setState(() => _on = d)),
      const Txt.label(PregnancyWords.filed, bold: true),
      PzInput(controller: _filed, hint: PregnancyWords.filedHint, lines: 3, onChanged: (_) => setState(() {})),
      if (_wrong case final w?) Semantics(liveRegion: true, child: Txt.label(w, color: c.warningDeep, bold: true)),
      CapsuleButton(
        label: PregnancyWords.save,
        expand: true,
        onPressed: () {
          final f = _filed.text.trim();
          if (tellsSex(f)) {
            setState(() => _wrong = PregnancyWords.sexRefused);
            return;
          }
          if (f.length > 300) {
            setState(() => _wrong = PregnancyWords.filedLong);
            return;
          }
          Navigator.of(context).pop((_on, f.isEmpty ? null : f));
        },
      ),
    ], gap: 10);
  }
}

/// Her note about the stops passed, drafted from her own words and hers to change; with Offer a time, one of her own
/// free tokens (they book it themselves).
class _PregNoteSheet extends StatefulWidget {
  const _PregNoteSheet({required this.first, required this.passed, this.doctor, this.free});

  final String first;
  final List<PregStop> passed;
  final String? doctor;
  final List<FreeToken>? free;

  @override
  State<_PregNoteSheet> createState() => _PregNoteSheetState();
}

class _PregNoteSheetState extends State<_PregNoteSheet> {
  late FreeToken? _offer = widget.free?.firstOrNull;
  late final _words = TextEditingController(text: _draft());

  String _draft() {
    final o = _offer;
    final now = clock.now();
    return PregnancyWords.draft(
      widget.first,
      widget.passed,
      widget.doctor,
      offer: o == null ? null : '${BookCopy.day(o.at, now)} at ${BookCopy.time(o.at)}',
    );
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    return Stacked([
      if (widget.free case final free?) ...[
        const Txt.sub(LiveReviewWords.offerTitle, bold: true),
        const Txt.label(LiveReviewWords.offerLine, muted: true),
        if (free.isEmpty)
          const Txt.label(LiveReviewWords.noFree, muted: true)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in free)
                PzChip(
                  '${BookCopy.day(f.at, now)}, ${BookCopy.time(f.at)}',
                  on: _offer == f,
                  onTap: () => setState(() {
                    _offer = f;
                    _words.text = _draft();
                  }),
                ),
            ],
          ),
      ],
      const Txt.label(GrowthWords.noteLine, muted: true),
      PzInput(controller: _words, lines: 5, onChanged: (_) => setState(() {})),
      CapsuleButton(
        label: GrowthWords.send,
        expand: true,
        onPressed: _words.text.trim().isEmpty ? null : () => Navigator.of(context).pop(_words.text.trim()),
      ),
    ], gap: 10);
  }
}
