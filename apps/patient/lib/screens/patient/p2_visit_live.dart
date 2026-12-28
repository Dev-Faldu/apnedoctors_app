// The visit day and Care in the real app (plan/deep/04-visit-day-and-care.md), on the live booking and plan services:
// the same Porcelain screens as the atlas, with the person's own token, queue, plan and doctors. The visit day reads
// its token again every 10 seconds while it's today and open; what it can't read stays on screen with when it was
// read. Every medicine and dose on the plan is the doctor's; the app phrases their own fields and adds nothing.
part of 'p2_book_live.dart';

/// The visit day's token, as it stands (V6, and its states V3, X4, V5, V10, V11, V12, X6, V20): one screen that changes
/// as the clinic moves the token along, so nobody has to find the next page.
class LiveVisitDay extends StatefulWidget {
  const LiveVisitDay({super.key});

  /// How often the token is read again while it's today and open (VD-03). Tests set their own.
  static Duration every = const Duration(seconds: 10);

  @override
  State<LiveVisitDay> createState() => _LiveVisitDayState();
}

class _LiveVisitDayState extends State<LiveVisitDay> {
  late final LiveBook _book = _bookOf(context);
  late Visit? _visit = _book.following;
  Timer? _tick;
  var _busy = false;

  /// What just happened (mint), and what didn't with what to do next.
  String? _note;
  String? _refused;

  /// The last read didn't reach the account: the place stays, with when it was read.
  var _stale = false;

  /// V5 answered here (true: shared), and what came of it.
  bool? _shareSaid;
  String? _shareNote;

  /// V12: the plan's lines while the doctor writes them.
  Prescription? _draft;

  /// V10's "I'm going in": the room page, before the doctor starts.
  var _goingIn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_read());
      _tick = Timer.periodic(LiveVisitDay.every, (_) => _read());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// What a step just said sits at the top of the page: bring it back into view, wherever the step was tapped.
  final _scroll = ScrollController();

  void _toTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) {
      for (final p in _scroll.positions) {
        p.jumpTo(0);
      }
    } else {
      unawaited(_scroll.animateTo(0, duration: PorcelainTimes.glide, curve: Curves.easeOutCubic));
    }
  });

  /// Read while it's today and still moving: open, or seen with the plan still to come.
  bool _moving(Visit v, DateTime now) =>
      v.isToday(now) && (v.status.open || (v.status == VisitStatus.done && v.plan == 'draft'));

  Future<void> _read() async {
    final v = _visit;
    if (v == null || !mounted || !_moving(v, clock.now())) return;
    try {
      final next = await _book.service.live(v.id);
      if (!mounted || next == null) return;
      if (next.status == VisitStatus.called && v.status != VisitStatus.called) HapticFeedback.heavyImpact();
      if (next.plan == 'signed' && v.plan != 'signed') HapticFeedback.mediumImpact();
      _book.following = next;
      setState(() {
        _visit = next;
        _stale = false;
      });
      // PL-01: the draft's lines while the doctor writes (a signed plan is opened only by the person, PL-03)
      if (next.plan == 'draft' && (next.status == VisitStatus.inRoom || next.status == VisitStatus.called)) {
        final rx = await _book.plans.plan(next.id);
        if (mounted && rx != null) setState(() => _draft = rx);
      }
    } catch (_) {
      if (mounted) setState(() => _stale = true);
    }
  }

  /// A step the clinic kept: the token as it now stands, and Today and the reminders read again.
  void _apply(BookResult r, String good) {
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.mediumImpact();
        _book.following = visit;
        _book.onBooked?.call(visit);
        setState(() {
          _visit = visit;
          _note = good;
          _refused = null;
        });
        _toTop();
      case BookRefused(:final word):
        setState(() {
          _note = null;
          _refused = BookCopy.refused(word);
        });
        _toTop();
    }
  }

  Future<void> _step(Future<BookResult> Function(String id) call, String good) async {
    final v = _visit;
    if (v == null || _busy) return;
    setState(() => _busy = true);
    BookResult r;
    try {
      r = await call(v.id);
    } catch (_) {
      r = const BookRefused('failed');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _apply(r, good);
  }

  Future<void> _share(bool share) async {
    final v = _visit;
    if (v == null || _busy) return;
    setState(() => _busy = true);
    try {
      final shared = await _book.plans.share(v.id, share: share);
      if (!mounted) return;
      HapticFeedback.selectionClick();
      setState(() {
        _busy = false;
        _shareSaid = share;
        _shareNote = !share ? null : (shared ? RxCopy.shared : RxCopy.nothingShared);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _refused = RxCopy.notSaved;
        });
      }
    }
  }

  Future<void> _move() async {
    if (_busy) return;
    final moved = await GoRouter.of(context).push<Visit>('/s/MOVE');
    if (!mounted || moved == null) return;
    setState(() {
      _visit = moved;
      _note = 'Moved. Your new token is below.';
      _refused = null;
    });
  }

  void _bookAgain(Visit v) {
    _book
      ..startOver()
      ..doctorId = v.doctor.id;
    to(context, 'F5');
  }

  void _open(Uri uri) => LiveWorld.read(context)?.save(OpenLink(uri));

  Future<void> _checkIn(Visit v) async {
    final r = await showPorcelainSheet<BookResult>(
      context,
      title: 'Type the desk code',
      builder: (_) => _CheckInSheet(visit: v, service: _book.service),
    );
    if (r != null && mounted) _apply(r, 'Checked in. Your place is live below.');
  }

  Future<void> _late(Visit v) async {
    final pick = await showPorcelainSheet<String>(
      context,
      title: 'Running late?',
      builder: (c) => Stacked([
        Txt.sub(
          'We’ll show ${v.doctor.fullName} you’re running late. If you can’t make your token’s time, move it instead.',
          muted: true,
        ),
        CapsuleButton(label: 'Tell the doctor', large: true, expand: true, onPressed: () => Navigator.pop(c, 'late')),
        if (v.canMove(clock.now()))
          CapsuleButton(
            label: 'Move it instead',
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            onPressed: () => Navigator.pop(c, 'move'),
          ),
      ]),
    );
    if (!mounted) return;
    if (pick == 'late') await _step(_book.service.runningLate, BookCopy.toldLate);
    if (pick == 'move') await _move();
  }

  Future<void> _cancel(Visit v) async {
    final yes = await showPorcelainSheet<bool>(
      context,
      title: 'Cancel this token?',
      builder: (c) => Stacked([
        Txt.sub(BookCopy.cancelWhy(v, clock.now()), muted: true),
        const Txt.sub(BookCopy.cancelNothingPaid, muted: true),
        CapsuleButton(label: BookCopy.yesCancel, large: true, expand: true, onPressed: () => Navigator.pop(c, true)),
        CapsuleButton(
          label: BookCopy.keep,
          tone: CapsuleTone.white,
          large: true,
          expand: true,
          onPressed: () => Navigator.pop(c, false),
        ),
      ]),
    );
    if (yes == true && mounted) await _step(_book.service.cancel, BookCopy.cancelled);
  }

  String get _first {
    final v = _visit;
    if (v == null) return '';
    if (!v.forSelf) return v.visitorName.split(' ').first;
    return LiveWorld.read(context)?.me.first ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    final now = clock.now();
    if (v == null) {
      return FullMoment(
        hero: const ACircle(child: AMark(size: 72, asleep: true)),
        title: 'No token to follow',
        line: 'Book one, and your place in line shows here, live.',
        onClose: () => back(context),
        actions: [dock('Find care', () => to(context, 'F3'))],
      );
    }
    return switch (v.status) {
      VisitStatus.called when !_goingIn => _yourTurn(v),
      VisitStatus.called || VisitStatus.inRoom => _inRoom(v, now),
      VisitStatus.done => _seen(v, now),
      VisitStatus.missed || VisitStatus.cancelled => _ended(v, now),
      _ => _waiting(v, now),
    };
  }

  // ---- V10 it's your turn

  Widget _yourTurn(Visit v) {
    final c = Porcelain.of(context).colors;
    final room = v.doctor.room;
    final first = _first;
    return FullMoment(
      hero: ACircle(
        size: 160,
        ring: c.sky,
        child: RisoIcon(RisoGlyph.care, size: 72, color: c.skyDeep),
      ),
      title: room == null ? v.doctor.fullName : '$room, ${v.doctor.fullName}',
      line: 'It’s your turn${first.isEmpty ? '' : ', $first'}. ${v.place.name}.',
      onClose: () => back(context),
      actions: [dock(BookCopy.goingIn, () => setState(() => _goingIn = true))],
    );
  }

  // ---- V11 with the doctor, V12 the plan arriving

  Widget _inRoom(Visit v, DateTime now) {
    final c = Porcelain.of(context).colors;
    final since = v.inRoomAt == null ? 0 : now.difference(v.inRoomAt!).inMinutes.clamp(0, 600);
    final words = v.reason;
    final rx = v.plan == null ? null : _draft;
    final signed = v.plan == 'signed';
    return PlainPage(
      controller: _scroll,
      title: 'With ${v.doctor.fullName}',
      action: signed ? dock(RxCopy.seePlan, () => to(context, 'V13')) : null,
      children: [
        PorcelainCard(
          color: c.ink,
          hero: true,
          child: Stacked([
            Row(
              children: [
                const AMark(size: 40, asleep: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Txt.sub(
                    v.status == VisitStatus.inRoom
                        ? [?v.doctor.room, RxCopy.minutes(since)].join(' · ')
                        : (v.doctor.room ?? 'Going in'),
                    color: c.inkOn,
                  ),
                ),
              ],
            ),
            if (words != null) ...[
              Txt.title('“$words”', color: c.inkOn),
              Txt.label('Your words, big, so you can show the doctor', color: c.inkOn),
            ] else
              Txt.title(RxCopy.quiet, color: c.inkOn),
          ], gap: 10),
        ),
        const SizedBox(height: 14),
        if (v.shared) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: StatePill(RxCopy.shared, tone: Tone.done),
          ),
          const SizedBox(height: 10),
        ],
        const Txt.caption('Nothing is recorded.'),
        const SizedBox(height: 18),
        PorcelainCard(
          child: Stacked([
            Row(
              children: [
                if (signed)
                  const StatePill('Signed', tone: Tone.done)
                else ...[
                  const LiveDot(),
                  const SizedBox(width: 8),
                  Expanded(child: Txt.sub('${v.doctor.fullName} is writing your plan')),
                ],
              ],
            ),
            if (rx == null || !rx.hasSomething)
              Txt.sub(
                signed ? 'Your plan is ready.' : 'Each part appears the moment ${v.doctor.fullName} adds it.',
                muted: true,
              )
            else ...[
              for (final (i, m) in rx.items.indexed)
                Entrance(
                  index: i,
                  child: kindRow(m.name, sub: m.howToRead, glyph: RisoGlyph.capsule, kind: PorcelainKind.now),
                ),
              for (final (i, t) in rx.tests.indexed)
                Entrance(
                  index: rx.items.length + i,
                  child: kindRow(t, glyph: RisoGlyph.tube, kind: PorcelainKind.report),
                ),
            ],
            Txt.caption(RxCopy.onlyDoctor(v.doctor.fullName)),
          ], gap: 10),
        ),
      ],
    );
  }

  // ---- V20 seen

  Widget _seen(Visit v, DateTime now) {
    final signed = v.plan == 'signed';
    final again = v.doctor.followUpDays > 0 ? BookCopy.bookAgainFree(v.doctor.followUpDays) : BookCopy.bookAgain;
    return PlainPage(
      controller: _scroll,
      title: 'All done. Go rest.',
      action: signed ? dock(RxCopy.seePlan, () => to(context, 'V13')) : dock(again, () => _bookAgain(v)),
      children: [
        _ticket(v, now),
        const SizedBox(height: 14),
        Txt.sub(
          signed
              ? 'Your plan is in Care. We’ll ask how you are tomorrow morning.'
              : 'If ${v.doctor.fullName} writes a plan, it arrives here.',
          muted: true,
        ),
        if (signed) ...[
          const SizedBox(height: 14),
          ListCard(
            children: [
              kindRow(again, glyph: RisoGlyph.calendar, kind: PorcelainKind.visit, onTap: () => _bookAgain(v)),
            ],
          ),
        ],
      ],
    );
  }

  // ---- X6 missed, cancelled

  Widget _ended(Visit v, DateTime now) {
    final missed = v.status == VisitStatus.missed;
    return PlainPage(
      controller: _scroll,
      title: missed ? 'Your turn went by' : 'Cancelled',
      action: dock(BookCopy.bookAgain, () => _bookAgain(v)),
      children: [
        if (_note case final n?) ...[_said(n), const SizedBox(height: 12)],
        _ticket(v, now, faded: true),
        const SizedBox(height: 14),
        Txt.sub(
          missed
              ? BookCopy.missedLine
              : (v.cancelledBy == 'doctor' ? BookCopy.doctorCancelled : 'The token is free for someone else now.'),
          muted: true,
        ),
      ],
    );
  }

  // ---- V6 your place, live (and the token before its day)

  Widget _waiting(Visit v, DateTime now) {
    final live = v.live;
    final today = v.isToday(now);
    final ask = today && v.askToShare && _shareSaid == null;
    final String title;
    if (!today || live == null) {
      title = 'Token ${v.token}';
    } else if (live.ahead == 0) {
      title = live.nowSeeing == null ? 'Not started yet' : 'You’re next';
    } else {
      title = live.ahead == 1 ? '1 ahead of you' : '${live.ahead} ahead of you';
    }
    return PlainPage(
      controller: _scroll,
      title: title,
      action: v.status == VisitStatus.booked && today ? dock(BookCopy.imHere, _busy ? null : () => _checkIn(v)) : null,
      children: [
        if (_note case final n?) ...[_said(n), const SizedBox(height: 12)],
        if (_refused case final r?) ...[
          Semantics(liveRegion: true, child: Txt.sub(r, color: Porcelain.of(context).colors.errorDeep)),
          const SizedBox(height: 12),
        ],
        if (ask) ...[_shareAsk(v), const SizedBox(height: 14)],
        if (_shareNote != null || (v.shared && _shareSaid == null)) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: StatePill(_shareNote ?? RxCopy.shared, tone: Tone.done),
          ),
          const SizedBox(height: 12),
        ],
        if (today && live != null) _place(v, live) else _ticket(v, now),
        if (_stale) ...[
          const SizedBox(height: 12),
          OfflinePill(
            label: live == null
                ? 'Can’t reach ApneDoctors right now.'
                : 'Can’t reach ApneDoctors. Showing your place as of ${BookCopy.time(live.asOf)}.',
          ),
        ],
        const SizedBox(height: 14),
        ListCard(
          children: [
            if (!today || live == null)
              kindRow(
                'Be there by ${BookCopy.time(live?.beThereBy ?? v.startsAt.subtract(const Duration(minutes: 15)))}',
                sub: BookCopy.keptLine,
                glyph: RisoGlyph.clock,
                kind: PorcelainKind.now,
              ),
            kindRow(
              v.place.name,
              sub: '${BookCopy.directions} · ${v.place.where}',
              glyph: RisoGlyph.pin,
              kind: PorcelainKind.visit,
              onTap: () => _open(v.place.directions),
            ),
            if (v.status == VisitStatus.booked && today && !v.runningLate)
              kindRow(
                BookCopy.runningLate,
                glyph: RisoGlyph.clock,
                kind: PorcelainKind.later,
                onTap: _busy ? null : () => _late(v),
              ),
            if (v.status == VisitStatus.booked || v.status == VisitStatus.checkedIn)
              kindRow(
                BookCopy.saveFor(v.doctor.fullName),
                glyph: RisoGlyph.chat,
                kind: PorcelainKind.later,
                onTap: () => to(context, 'READY'),
              ),
            if (v.canMove(now))
              kindRow(BookCopy.change, glyph: RisoGlyph.calendar, kind: PorcelainKind.visit, onTap: _move),
            if (v.canCancel(now))
              kindRow(BookCopy.cancel, glyph: RisoGlyph.close, kind: PorcelainKind.later, onTap: () => _cancel(v)),
          ],
        ),
        if (v.reason case final words?) ...[
          const SizedBox(height: 14),
          Section('In your words', child: PorcelainCard(child: Txt.sub('“$words”'))),
        ],
        const SizedBox(height: 10),
        const Txt.caption('${BookCopy.bring}: ${BookCopy.bringList}.'),
      ],
    );
  }

  Widget _place(Visit v, QueueLive live) {
    final seeing = live.nowSeeing;
    final room = v.doctor.room;
    final out = live.note?.kind == QueueNoteKind.steppedOut ? live.note : null;
    final emergency = live.note?.kind == QueueNoteKind.emergency;
    return Semantics(
      container: true,
      liveRegion: true,
      child: PorcelainCard(
        hero: true,
        child: Stacked([
          Row(
            children: [
              const LiveDot(),
              const SizedBox(width: 8),
              Expanded(child: Txt.sub(['Live', v.doctor.fullName, ?room].join(' · '))),
            ],
          ),
          // V6-01: stepped out, the clock pauses (no countdown while they're away)
          Txt.display(
            out != null
                ? BookCopy.steppedOutTitle
                : (live.waitMinutes <= 0 ? 'Any minute' : 'About ${live.waitMinutes} min'),
            tabular: out == null,
          ),
          if (out != null) ...[
            Txt.row(BookCopy.steppedOut(v.doctor.fullName, out.at)),
            const Txt.sub(BookCopy.steppedOutLine, muted: true),
          ],
          if (emergency) ...[const Txt.row(BookCopy.emergency), const Txt.sub(BookCopy.emergencyLine, muted: true)],
          Txt.sub(
            seeing == null
                ? 'The doctor hasn’t started yet. Yours is ${v.token}.'
                : 'Now seeing token $seeing. Yours is ${v.token}.',
            muted: true,
          ),
          _LiveBeads(live.beads, mine: v.token),
          if (doctorLateBy(v, live) case final m?) ...[
            Txt.row(BookCopy.doctorLate(v.doctor.fullName, m)),
            Txt.sub(BookCopy.doctorLateLine, muted: true),
          ],
          Wrapped([
            if (v.status == VisitStatus.checkedIn) const StatePill('Checked in', tone: Tone.done),
            if (v.runningLate) const StatePill('The doctor knows you’re late', tone: Tone.waiting),
            if (out == null) StatePill('Your turn about ${BookCopy.time(live.turnAt)}', tone: Tone.info),
          ]),
          Txt.caption(
            '${BookCopy.liveAsOf(live.asOf)}. From how fast the doctor is seeing people today, never earlier than '
            'your token’s time.',
          ),
        ], gap: 10),
      ),
    );
  }

  Widget _shareAsk(Visit v) => PorcelainCard(
    child: Stacked([
      Txt.title('${v.doctor.fullName} would like to prepare'),
      kindRow(RxCopy.shareWhat, sub: RxCopy.shareWhatLine, glyph: RisoGlyph.allergy, kind: PorcelainKind.report),
      kindRow(RxCopy.shareWhy, sub: RxCopy.shareWhyLine, glyph: RisoGlyph.care, kind: PorcelainKind.visit),
      kindRow(RxCopy.shareHow, sub: RxCopy.shareHowLine, glyph: RisoGlyph.clock, kind: PorcelainKind.later),
      const Txt.caption(RxCopy.shareNo),
      CapsuleButton(
        label: RxCopy.shareYes,
        large: true,
        expand: true,
        busy: _busy,
        onPressed: _busy ? null : () => _share(true),
      ),
      CapsuleButton(
        label: RxCopy.shareNotNow,
        tone: CapsuleTone.white,
        large: true,
        expand: true,
        onPressed: _busy ? null : () => _share(false),
      ),
    ], gap: 10),
  );

  Widget _said(String line) => Semantics(
    liveRegion: true,
    child: Align(
      alignment: Alignment.centerLeft,
      child: TakenPill(label: line),
    ),
  );

  /// The token as a ticket (F8's), for a day still to come and for what's over.
  Widget _ticket(Visit v, DateTime now, {bool faded = false}) {
    final c = Porcelain.of(context).colors;
    final card = Semantics(
      label: 'Token ${v.token}, ${v.doctor.fullName}, ${BookCopy.when(v.startsAt, now)}',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        decoration: BoxDecoration(color: c.sky, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
        child: Column(
          children: [
            Txt.label(BookCopy.tokenLabel, color: c.skyDeep, bold: true),
            Txt.display('${v.token}', color: c.skyDeep, tabular: true),
            Txt.label('${v.doctor.fullName} · ${BookCopy.time(v.startsAt)}', color: c.skyDeep),
            Txt.label(BookCopy.day(v.startsAt, now), color: c.skyDeep),
            if (!v.forSelf) Txt.label('For ${v.visitorName}', color: c.skyDeep),
          ],
        ),
      ),
    );
    return faded ? Opacity(opacity: .55, child: card) : card;
  }
}

/// The day's tokens as beads, from the clinic's own line: seen ink, now live, yours sky and ringed, gone faint.
class _LiveBeads extends StatelessWidget {
  const _LiveBeads(this.beads, {required this.mine});

  final List<booking.Bead> beads;
  final int mine;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return ExcludeSemantics(
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final b in beads)
            Container(
              width: b.state == BeadState.you ? 18 : 12,
              height: b.state == BeadState.you ? 18 : 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (b.state) {
                  BeadState.seen => c.ink,
                  BeadState.now => c.live,
                  BeadState.you => c.sky,
                  BeadState.gone => c.surface,
                  BeadState.waiting => c.hairline,
                },
                border: switch (b.state) {
                  BeadState.you => Border.all(color: c.skyDeep, width: 2),
                  BeadState.gone => Border.all(color: c.hairline),
                  _ => null,
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// V3 without the camera (it switches on soon): the desk's code typed, once. Codes only ever check you in.
class _CheckInSheet extends StatefulWidget {
  const _CheckInSheet({required this.visit, required this.service});

  final Visit visit;
  final BookService service;

  @override
  State<_CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends State<_CheckInSheet> {
  final _code = TextEditingController();
  var _busy = false;
  String? _wrong;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Read the way it was meant (V4-01): any case, spaces and dashes dropped.
  static String _clean(String s) => s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  Future<void> _send() async {
    final code = _clean(_code.text);
    if (code.length != 6) {
      setState(() => _wrong = 'Six letters and numbers, as on the card at the desk.');
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    BookResult r;
    try {
      r = await widget.service.checkIn(widget.visit.id, code);
    } catch (_) {
      r = const BookRefused('failed');
    }
    if (!mounted) return;
    switch (r) {
      case BookDone():
        Navigator.pop(context, r);
      case BookRefused(:final word):
        var says = BookCopy.refused(word);
        // X7: a code from another place's desk says whose desk it is, and where the token is
        if (word == 'wrong_code') {
          try {
            if (await widget.service.lookupCode(code) case CodeFound(:final place)
                when place.id != widget.visit.place.id) {
              says = BookCopy.otherDesk(place.name, widget.visit.place.name);
            }
          } catch (_) {
            // can't ask: the plain refusal stands
          }
          if (!mounted) return;
        }
        setState(() {
          _busy = false;
          _wrong = says;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Stacked([
      Txt.sub(BookCopy.checkInLede(widget.visit.place.name), muted: true),
      PzInput(hint: 'SHAL7K', big: true, autofocus: true, controller: _code, onChanged: (_) => setState(() {})),
      if (_wrong case final w?) Semantics(liveRegion: true, child: Txt.sub(w, color: c.errorDeep)),
      CapsuleButton(
        label: _busy ? BookCopy.checkingIn : BookCopy.checkIn,
        large: true,
        expand: true,
        busy: _busy,
        onPressed: _busy ? null : _send,
      ),
      const Txt.caption('${BookCopy.codeHint} Scanning the code with the camera switches on soon.'),
    ]);
  }
}

// ------------------------------------------------------------------------------------------------------ MOVE

/// Move a token to another of the same doctor's free tokens (CR-02): the old one goes back to others.
class LiveMove extends StatefulWidget {
  const LiveMove({super.key});

  @override
  State<LiveMove> createState() => _LiveMoveState();
}

class _LiveMoveState extends State<LiveMove> {
  late final LiveBook _book = _bookOf(context);
  late final Visit? _visit = _book.following;
  late final DateTime _now = clock.now();
  late final List<DateTime> _days = bookingDays(_now);
  late DateTime _day = switch (_visit) {
    final v? => istDay(v.startsAt),
    null => _days.first,
  };
  TokenTime? _pick;
  var _busy = false;
  String? _refused;

  Future<void> _move() async {
    final v = _visit, t = _pick;
    if (v == null || t == null || _busy) return;
    setState(() {
      _busy = true;
      _refused = null;
    });
    BookResult r;
    try {
      r = await _book.service.move(v.id, t.at);
    } catch (_) {
      r = const BookRefused('failed');
    }
    if (!mounted) return;
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.mediumImpact();
        _book.following = visit;
        _book.onBooked?.call(visit);
        Navigator.of(context).pop(visit);
      case BookRefused(:final word):
        setState(() {
          _busy = false;
          _refused = BookCopy.refused(word);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    if (v == null) {
      return DetailScaffold(
        title: 'Move a token',
        onBack: () => back(context),
        hero: const Txt.sub('No token picked. Open it from Care, then move it.'),
      );
    }
    final pick = _pick;
    return DetailScaffold(
      title: 'Move your token',
      onBack: () => back(context),
      action: dock(
        pick == null ? BookCopy.pickATime : BookCopy.moveTo(pick, _now),
        pick == null || _busy ? null : _move,
        busy: _busy,
      ),
      hero: Txt.sub(
        'Token ${v.token} with ${v.doctor.fullName}, ${BookCopy.when(v.startsAt, _now)}. Pick a new time; the old one '
        'goes back to other patients.',
        muted: true,
      ),
      sections: [
        if (_refused case final r?)
          Semantics(liveRegion: true, child: Txt.sub(r, color: Porcelain.of(context).colors.errorDeep)),
        Section(
          'Tokens',
          child: Stacked([
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final day in _days)
                    _choice(
                      day == _days.first ? 'Today' : '${BookCopy.chipWeekday(day, _now)} ${day.day}',
                      on: day == _day,
                      onTap: () => setState(() => _day = day),
                    ),
                ],
              ),
            ),
            _Read<List<TokenTime>>(
              key: ValueKey(_day),
              read: () => _book.service.tokens(v.doctor.id, _day),
              skeleton: Skeleton(
                label: 'Finding free tokens',
                child: Wrapped([
                  for (var i = 0; i < 6; i++) const SizedBox(width: 96, child: SkeletonLine(style: PorcelainText.row)),
                ]),
              ),
              builder: (context, tokens, _) {
                final free = [
                  for (final t in tokens)
                    if (t.at != v.startsAt) t,
                ];
                if (tokens.isEmpty) return const Txt.sub(BookCopy.closedThatDay);
                if (!free.any((t) => t.free)) return const Txt.sub(BookCopy.noTimesThatDay);
                return Wrapped([
                  for (final t in free)
                    _choice(
                      '${t.token} · ${BookCopy.time(t.at)}',
                      on: pick?.token == t.token && pick?.at == t.at,
                      faded: !t.free,
                      onTap: () => setState(() => _pick = t),
                    ),
                ]);
              },
            ),
            const Txt.caption(BookCopy.indiaTime),
          ], gap: 12),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------ V13

/// Your plan (V13): exactly what the doctor signed, in plain words made only from their own fields.
class LivePlan extends StatefulWidget {
  const LivePlan({super.key});

  @override
  State<LivePlan> createState() => _LivePlanState();
}

class _LivePlanState extends State<LivePlan> {
  late final LiveBook _book = _bookOf(context);
  late final Visit? _visit = _book.following;
  String? _heard;
  String? _note;

  Future<void> _share(Prescription rx) async {
    final wrong = await LiveWorld.read(context)?.save(ShareText(planText(rx)));
    if (mounted && wrong != null) setState(() => _note = wrong);
  }

  /// The signed prescription as a PDF made on the phone (PDF-01), for the chemist, family or another doctor.
  Future<void> _pdf(Prescription rx) async {
    final doc = prescriptionDoc(rx);
    if (doc == null) return;
    final wrong = await LiveWorld.read(context)?.save(SharePdf(doc));
    if (mounted && wrong != null) setState(() => _note = wrong);
  }

  Future<void> _sayHeard(String h) async {
    final v = _visit;
    if (v == null) return;
    setState(() => _heard = h);
    final wrong = await _book.plans.heard(v.id, h);
    if (mounted && wrong != null) {
      setState(() {
        _heard = null;
        _note = RxCopy.notSaved;
      });
    }
  }

  void _followUp(Visit v) {
    _book
      ..startOver()
      ..doctorId = v.doctor.id;
    to(context, 'F5');
  }

  void _dial108() => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: '108')));

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    if (v == null) {
      return DetailScaffold(
        title: 'Your plan',
        onBack: () => back(context),
        hero: const Txt.sub('Open a visit from Care to see its plan.'),
      );
    }
    return _Read<Prescription?>(
      read: () => _book.plans.plan(v.id),
      skeleton: DetailScaffold(
        title: 'Your plan',
        onBack: () => back(context),
        hero: const _CardSkeleton(label: 'Opening your plan'),
      ),
      builder: (context, rx, _) {
        if (rx == null || !rx.signed) {
          return DetailScaffold(
            title: 'Your plan',
            onBack: () => back(context),
            hero: Txt.sub('Your plan arrives here when ${v.doctor.fullName} signs it.', muted: true),
          );
        }
        return _plan(v, rx);
      },
    );
  }

  Widget _plan(Visit v, Prescription rx) {
    final c = Porcelain.of(context).colors;
    final doctor = rx.doctor.fullName.isEmpty ? v.doctor.fullName : rx.doctor.fullName;
    final at = rx.signedAt!;
    final review = rx.reviewDays == null ? null : istDay(at).add(Duration(days: rx.reviewDays!));
    return DetailScaffold(
      title: 'Your plan',
      onBack: () => back(context),
      topRight: CapsuleButton(label: RxCopy.share, tone: CapsuleTone.white, onPressed: () => _pdf(rx)),
      action: rx.items.isEmpty ? null : dock(RxCopy.inYourDay, () => to(context, 'MD1')),
      hero: Stacked([
        Txt.title(doctor),
        Txt.sub(
          [?(rx.doctor.speciality ?? v.doctor.speciality), v.place.name, BookCopy.date(at)].join(' · '),
          muted: true,
        ),
        if (!v.forSelf) Txt.label('For ${v.visitorName}', muted: true),
      ], gap: 4),
      sections: [
        if (_note case final n?) Semantics(liveRegion: true, child: Txt.sub(n, color: c.errorDeep)),
        if (rx.items.isNotEmpty)
          Section(
            'Medicines',
            child: Stacked([
              ListCard(
                children: [
                  for (final m in rx.items)
                    kindRow(
                      m.name,
                      sub: [m.howToRead, if (m.purpose case final p?) '“$p”'].join(' '),
                      glyph: RisoGlyph.capsule,
                      kind: PorcelainKind.now,
                    ),
                ],
              ),
              Txt.caption(RxCopy.dosesOnly(doctor)),
              if (rx.allergyKept.isNotEmpty) Txt.caption('${RxCopy.allergyNoted}: ${rx.allergyKept.join(', ')}.'),
              // V15: send it to one pharmacy, picked by the patient
              if (LiveWorld.maybeOf(context)?.orders case final orders?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: 'Get them from a pharmacy',
                    tone: CapsuleTone.white,
                    icon: RisoGlyph.capsule,
                    onPressed: () {
                      orders
                        ..sending = (
                          id: rx.id,
                          doctor: doctor,
                          forName: v.visitorName,
                          forSelf: v.forSelf,
                          medicines: [for (final m in rx.items) m.name],
                        )
                        ..open = null;
                      to(context, 'V15');
                    },
                  ),
                ),
            ], gap: 8),
          ),
        if (rx.tests.isNotEmpty)
          Section(
            'Tests',
            child: Stacked([
              ListCard(
                children: [for (final t in rx.tests) kindRow(t, glyph: RisoGlyph.tube, kind: PorcelainKind.report)],
              ),
              // M6: send them to one lab, picked by the patient
              if (LiveWorld.maybeOf(context)?.labs case final labs?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: 'Book these tests',
                    tone: CapsuleTone.white,
                    icon: RisoGlyph.tube,
                    onPressed: () {
                      labs
                        ..sending = (
                          id: rx.id,
                          doctor: doctor,
                          forName: v.visitorName,
                          forSelf: v.forSelf,
                          tests: List.of(rx.tests),
                        )
                        ..open = null;
                      to(context, 'M6');
                    },
                  ),
                )
              else
                const Txt.caption(RxCopy.testsLater),
              // SCAN: a scan the doctor wrote, at the one centre picked (only the centre's own words match)
              if (LiveWorld.maybeOf(context)?.scans case final scans?)
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: 'Book a scan',
                    tone: CapsuleTone.white,
                    icon: RisoGlyph.camera,
                    onPressed: () {
                      scans
                        ..sending = (id: rx.id, doctor: doctor, forName: v.visitorName, written: List.of(rx.tests))
                        ..open = null;
                      to(context, 'SCAN');
                    },
                  ),
                ),
            ], gap: 8),
          ),
        if (rx.advice.isNotEmpty)
          Section('Advice', child: PorcelainCard(child: Stacked([for (final a in rx.advice) Txt.sub(a)], gap: 8))),
        // HCARE: care at home from an agency the patient picks; the doctor's advice goes only if they turn it on
        if (LiveWorld.maybeOf(context)?.homeCare case final home?)
          Align(
            alignment: Alignment.centerLeft,
            child: CapsuleButton(
              label: 'Care at home',
              tone: CapsuleTone.white,
              icon: RisoGlyph.heart,
              onPressed: () {
                home
                  ..sending = (id: rx.id, doctor: doctor, forName: v.visitorName, advice: List.of(rx.advice))
                  ..open = null;
                to(context, 'HCARE');
              },
            ),
          ),
        if (rx.comeBackIf.isNotEmpty)
          Section(
            'Come back straight away if',
            child: PorcelainCard(
              color: c.sosSoft,
              child: Stacked([
                for (final s in rx.comeBackIf) Txt.sub(s, color: c.sos),
                CapsuleButton(label: 'Call 108', icon: RisoGlyph.phone, onPressed: _dial108),
              ], gap: 8),
            ),
          ),
        if (review != null)
          Section(
            'Next visit',
            child: Stacked([
              Txt.sub(RxCopy.followUp(review)),
              CapsuleButton(label: RxCopy.bookFollowUp(review), tone: CapsuleTone.white, onPressed: () => _followUp(v)),
            ], gap: 8),
          ),
        if (rx.note case final n?) Section('The doctor’s note', child: PorcelainCard(child: Txt.sub('“$n”'))),
        Section(
          RxCopy.heardQuestion,
          child: Stacked([
            Wrapped([
              for (final (key, label) in const [
                ('yes', RxCopy.heardYes),
                ('somewhat', RxCopy.heardSomewhat),
                ('no', RxCopy.heardNo),
              ])
                _choice(label, on: _heard == key, onTap: () => _sayHeard(key)),
            ]),
            Txt.caption(_heard == null ? RxCopy.heardPrivate : RxCopy.heardThanks),
          ], gap: 8),
        ),
        Txt.caption(RxCopy.signedBy(rx.doctor, at)),
        Wrapped([
          CapsuleButton(label: PaperWords.shareAsPdf, tone: CapsuleTone.white, onPressed: () => _pdf(rx)),
          CapsuleButton(label: RxCopy.shareAsText, tone: CapsuleTone.white, onPressed: () => _share(rx)),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------ V21

/// The next morning (CI-01): the doctor's one question, once. Worse: the doctor sees it, 108 first, and an earlier
/// visit with the same doctor.
class LiveNextMorning extends StatefulWidget {
  const LiveNextMorning({super.key});

  @override
  State<LiveNextMorning> createState() => _LiveNextMorningState();
}

class _LiveNextMorningState extends State<LiveNextMorning> {
  late final LiveBook _book = _bookOf(context);
  String? _answer;
  var _busy = false;
  String? _wrong;

  Future<void> _say(Checkin c, String a) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _wrong = null;
    });
    String? wrong;
    try {
      wrong = await _book.plans.answer(c.visitId, a);
    } catch (_) {
      wrong = 'failed';
    }
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = false;
      if (wrong == null) {
        _answer = a;
      } else {
        _wrong = RxCopy.notSaved;
      }
    });
  }

  @override
  Widget build(BuildContext context) => _Read<List<Checkin>>(
    read: () => _book.plans.checkins(),
    skeleton: const FullMoment(
      hero: ACircle(child: AMark(size: 72)),
      title: 'Opening…',
      actions: [
        Skeleton(
          label: 'Reading the question',
          child: SkeletonLine(style: PorcelainText.row),
        ),
      ],
    ),
    builder: (context, all, _) {
      if (all.isEmpty) {
        return FullMoment(
          hero: const ACircle(child: AMark(size: 72, asleep: true)),
          title: 'Nothing to answer now',
          line: 'When a doctor asks how you are, the question waits here.',
          onClose: () => back(context),
          actions: [dock('Back to Today', () => to(context, 'TODAY'))],
        );
      }
      final following = _book.following?.id;
      final c = all.firstWhere((c) => c.visitId == following, orElse: () => all.first);
      final first = c.forSelf ? (LiveWorld.read(context)?.me.first ?? '') : c.visitorName.split(' ').first;
      final a = _answer;
      if (a != null) return _thanks(c, a);
      return FullMoment(
        hero: const ACircle(child: RisoIcon(RisoGlyph.sun, size: 64, alive: true)),
        title: 'How are you feeling${first.isEmpty ? '' : ', $first'}?',
        line: RxCopy.checkinLede(c.doctor),
        onClose: () => back(context),
        actions: [
          for (final (key, label) in const [('better', RxCopy.better), ('same', RxCopy.same), ('worse', RxCopy.worse)])
            CapsuleButton(
              label: label,
              tone: key == 'better' ? CapsuleTone.ink : CapsuleTone.white,
              large: true,
              expand: true,
              onPressed: _busy ? null : () => _say(c, key),
            ),
          if (_wrong case final w?)
            Semantics(liveRegion: true, child: Txt.sub(w, color: Porcelain.of(context).colors.errorDeep)),
          Txt.caption('Worse? ${c.doctor} will see it. If it’s hard to breathe, call 108 first.'),
        ],
      );
    },
  );

  Widget _thanks(Checkin c, String a) {
    final worse = a == 'worse';
    return FullMoment(
      hero: ACircle(child: AMark(size: 72, asleep: !worse)),
      title: switch (a) {
        'better' => 'Good to hear',
        'same' => 'Thanks for telling us',
        _ => '${c.doctor} will see this',
      },
      line: switch (a) {
        'better' => RxCopy.thanksBetter,
        'same' => RxCopy.thanksSame,
        _ => RxCopy.thanksWorse(c.doctor),
      },
      onClose: () => to(context, 'TODAY'),
      actions: [
        if (worse) ...[
          CapsuleButton(
            label: RxCopy.call108,
            icon: RisoGlyph.phone,
            large: true,
            expand: true,
            onPressed: () => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: '108'))),
          ),
          if (c.doctorId.isNotEmpty)
            CapsuleButton(
              label: RxCopy.bookEarlier,
              tone: CapsuleTone.white,
              large: true,
              expand: true,
              onPressed: () {
                _book
                  ..startOver()
                  ..doctorId = c.doctorId;
                to(context, 'F5');
              },
            ),
        ],
        CapsuleButton(
          label: 'Back to Today',
          tone: worse ? CapsuleTone.white : CapsuleTone.ink,
          large: true,
          expand: true,
          onPressed: () => to(context, 'TODAY'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------ CARE

/// What Care reads: the visits, the plans still running, and the questions waiting.
typedef _CareRead = ({List<Visit> visits, List<RunningPlan> plans, List<Checkin> checkins, List<Referral> referrals});

/// Care (CARE): what needs you first in the float stack (a question waiting, the next token, a plan running), then
/// your doctors and past visits, from the account. Nothing here is a sample.
class LiveCare extends StatelessWidget {
  const LiveCare({super.key});

  static Future<_CareRead> _readAll(LiveBook book, LiveNet? net) async {
    final (visits, plans, checkins) = await (book.service.visits(), book.plans.plans(), book.plans.checkins()).wait;
    // referrals (deep 20): read alongside, kept when the network can't be reached
    var referrals = net?.mine ?? const <Referral>[];
    if (net != null) {
      final a = await net.service.mine();
      if (a.ok) referrals = net.mine = a.value!;
    }
    return (visits: visits, plans: plans, checkins: checkins, referrals: referrals);
  }

  void _openReferral(BuildContext context, Referral r) {
    LiveWorld.read(context)?.net?.referral = r;
    to(context, r.status == RefStatus.waitingPatient ? 'REFYES' : 'REF');
  }

  void _follow(BuildContext context, Visit v, String id) {
    _bookOf(context).following = v;
    to(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final book = _bookOf(context);
    return _Read<_CareRead>(
      read: () => _readAll(book, LiveWorld.read(context)?.net),
      skeleton: _home(context, sections: [_skeletons('Reading your care')]),
      builder: (context, r, again) => _home(context, stack: _stack(context, r), sections: _sections(context, r)),
    );
  }

  Widget _home(BuildContext context, {Widget? stack, List<Widget> sections = const []}) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final me = LiveWorld.read(context)?.me.first ?? '';
    return PorcelainHomeScaffold(
      topLeft: Pressable(
        onTap: () => to(context, 'F3'),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
          child: Row(
            children: [
              RisoIcon(RisoGlyph.search, size: 20, color: c.muted),
              const SizedBox(width: 10),
              // on one line in its pill; at a large text size it fades at the pill's edge, never past it
              Expanded(
                child: Text(
                  'Find a doctor',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: PorcelainText.sub.copyWith(color: c.muted),
                ),
              ),
            ],
          ),
        ),
      ),
      topRight: Pressable(
        onTap: () => to(context, 'YOU'),
        semanticLabel: 'You',
        child: Initial(me.isEmpty ? 'You' : me, size: 48),
      ),
      dateLine: const Row(
        children: [RisoIcon(RisoGlyph.care, size: 18), SizedBox(width: 7), Txt.label('Your care', muted: true)],
      ),
      greeting: 'Care',
      rolling: RollingText(
        style: PorcelainText.body.copyWith(color: c.muted),
        lines: [('What needs you first.', c.skyPrint)],
      ),
      stack: stack,
      sections: sections,
      caughtUp: stack == null ? null : 'That’s everything in your care.',
      bar: PorcelainBar(
        current: 3,
        onTab: (i) {
          if (i != 3) to(context, const ['TODAY', 'DISCOVER', 'FAMHOME', 'CARE'][i]);
        },
        onAsk: () => to(context, 'AI2'),
      ),
    );
  }

  static Visit? _visit(List<Visit> all, String id) {
    for (final v in all) {
      if (v.id == id) return v;
    }
    return null;
  }

  Widget? _stack(BuildContext context, _CareRead r) {
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    final upcoming = [
      for (final v in r.visits)
        if (v.upcoming(now)) v,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final cards = <Widget>[
      for (final f in r.referrals)
        if (f.status == RefStatus.waitingPatient)
          Stacked([
            KindPill(label: 'Your yes', palette: PorcelainKind.later.palette(c), now: true),
            Txt.title(f.forSelf ? NetWords.wantsToRefer(f.from) : NetWords.wantsToReferFor(f.from, f.patientFirst)),
            Txt.sub('To ${f.to.shown}${f.to.place == null ? '' : ', ${f.to.place}'}', muted: true),
            CapsuleButton(label: 'See what goes', onPressed: () => _openReferral(context, f)),
          ], gap: 6),
      for (final q in r.checkins)
        Stacked([
          KindPill(label: 'A quick question', palette: PorcelainKind.later.palette(c)),
          Txt.title(RxCopy.checkinCard(q.doctor)),
          if (!q.forSelf) Txt.sub('For ${q.visitorName}', muted: true),
          CapsuleButton(
            label: 'Answer',
            onPressed: () {
              final v = _visit(r.visits, q.visitId);
              if (v != null) _bookOf(context).following = v;
              to(context, 'V21');
            },
          ),
        ], gap: 6),
      if (upcoming.firstOrNull case final v?)
        Stacked([
          KindPill(
            label: v.isToday(now) ? 'Today' : 'Coming up',
            palette: PorcelainKind.visit.palette(c),
            now: v.isToday(now),
          ),
          Txt.title('Token ${v.token}, ${BookCopy.when(v.startsAt, now)}'),
          Txt.sub([v.doctor.fullName, v.place.name, if (!v.forSelf) 'for ${v.visitorName}'].join(' · '), muted: true),
          CapsuleButton(
            label: v.isToday(now) ? BookCopy.followPlace : 'Your token',
            onPressed: () => _follow(context, v, 'V6'),
          ),
        ], gap: 6),
      for (final p in r.plans)
        if (_visit(r.visits, p.visitId) case final v?)
          Stacked([
            KindPill(label: 'Running', palette: PorcelainKind.now.palette(c)),
            Txt.title('Your plan from ${p.doctor}'),
            Txt.sub(
              p.items.isEmpty ? 'Signed ${BookCopy.date(p.signedAt)}' : p.items.map((i) => i.name).join(', '),
              muted: true,
            ),
            CapsuleButton(label: 'Your plan', onPressed: () => _follow(context, v, 'V13')),
          ], gap: 6),
    ];
    return cards.isEmpty ? null : FloatStack(cards: cards);
  }

  List<Widget> _sections(BuildContext context, _CareRead r) {
    final now = clock.now();
    final upcoming = [
      for (final v in r.visits)
        if (v.upcoming(now)) v,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final past = [
      for (final v in r.visits)
        if (!v.upcoming(now)) v,
    ]..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    final doctors = <String, Visit>{};
    for (final v in [...r.visits]..sort((a, b) => b.startsAt.compareTo(a.startsAt))) {
      doctors.putIfAbsent(v.doctor.id, () => v);
    }
    String status(Visit v) => switch (v.status) {
      VisitStatus.done => v.plan == 'signed' ? 'Seen · plan' : 'Seen',
      VisitStatus.missed => 'Didn’t come',
      VisitStatus.cancelled => 'Cancelled',
      _ => 'Token ${v.token}',
    };
    return [
      if (r.visits.isEmpty)
        PorcelainCard(
          child: Stacked([
            const Txt.title('Nothing here yet'),
            const Txt.sub('Book a token and your visits, plans and doctors collect here.', muted: true),
            CapsuleButton(label: 'Find a doctor', onPressed: () => to(context, 'F3')),
          ], gap: 8),
        ),
      if (upcoming.length > 1)
        Section(
          'Coming up',
          child: ListCard(
            children: [
              for (final v in upcoming.skip(1))
                kindRow(
                  '${v.doctor.fullName} · ${BookCopy.when(v.startsAt, now)}',
                  sub: ['Token ${v.token}', v.place.name, if (!v.forSelf) 'for ${v.visitorName}'].join(' · '),
                  glyph: RisoGlyph.ticket,
                  kind: PorcelainKind.visit,
                  onTap: () => _follow(context, v, 'V6'),
                ),
            ],
          ),
        ),
      if (r.referrals.where((f) => f.status != RefStatus.waitingPatient).toList() case final running
          when running.isNotEmpty)
        Section(
          NetWords.referrals,
          child: ListCard(
            children: [
              for (final f in running)
                kindRow(
                  'To ${f.to.shown}',
                  sub: '${NetWords.patientStatus(f)} · from ${f.from.shown}',
                  glyph: RisoGlyph.forward,
                  kind: PorcelainKind.visit,
                  onTap: () => _openReferral(context, f),
                ),
            ],
          ),
        ),
      // READY: questions saved for your doctor, read in your brief at the next visit; MSG: messages with a doctor
      // who has seen you
      if (doctors.isNotEmpty)
        ListCard(
          children: [
            kindRow(
              BookCopy.readyTitle,
              sub: BookCopy.readyLine,
              glyph: RisoGlyph.chat,
              kind: PorcelainKind.later,
              onTap: () {
                final next = upcoming.isEmpty ? null : upcoming.first;
                if (next == null) return to(context, 'READY');
                _follow(context, next, 'READY');
              },
            ),
            kindRow(
              MsgCopy.title,
              sub: MsgCopy.line,
              glyph: RisoGlyph.chat,
              kind: PorcelainKind.visit,
              onTap: () {
                _bookOf(context).msgPerson = null;
                to(context, 'MSG');
              },
            ),
            // CT: one thread per doctor and per person you manage, worked out from these same visits
            kindRow(
              ThreadWords.title,
              sub: ThreadWords.lede,
              glyph: RisoGlyph.care,
              kind: PorcelainKind.visit,
              onTap: () => to(context, 'CT'),
            ),
          ],
        ),
      if (doctors.isNotEmpty)
        Section(
          'Your doctors',
          child: ListCard(
            children: [
              for (final v in doctors.values)
                personRow(
                  v.doctor.fullName,
                  sub: [?(v.doctor.speciality ?? v.doctor.department?.label), v.place.name].join(' · '),
                  kind: PorcelainKind.visit,
                  onTap: () {
                    _bookOf(context)
                      ..startOver()
                      ..doctorId = v.doctor.id;
                    to(context, 'F5');
                  },
                ),
            ],
          ),
        ),
      if (past.isNotEmpty)
        Section(
          'Past visits',
          child: ListCard(
            children: [
              for (final v in past.take(12))
                kindRow(
                  '${v.doctor.fullName} · ${BookCopy.date(v.startsAt)}',
                  sub: [status(v), if (!v.forSelf) 'for ${v.visitorName}'].join(' · '),
                  glyph: RisoGlyph.ticket,
                  kind: PorcelainKind.visit,
                  onTap: () => _follow(context, v, v.plan == 'signed' ? 'V13' : 'V6'),
                ),
            ],
          ),
        ),
      ListCard(
        children: [
          kindRow('Your medicines', glyph: RisoGlyph.capsule, kind: PorcelainKind.now, onTap: () => to(context, 'MD1')),
          kindRow('Your records', glyph: RisoGlyph.records, kind: PorcelainKind.report, onTap: () => to(context, 'R1')),
          kindRow(
            'Care at home',
            glyph: RisoGlyph.heart,
            kind: PorcelainKind.fam,
            onTap: () {
              LiveWorld.maybeOf(context)?.homeCare
                ?..sending = null
                ..open = null;
              to(context, 'HCARE');
            },
          ),
          kindRow(
            'Equipment at home',
            glyph: RisoGlyph.pressure,
            kind: PorcelainKind.visit,
            onTap: () {
              LiveWorld.maybeOf(context)?.equipment?.open = null;
              to(context, 'EQUIP');
            },
          ),
          // care in India from abroad: where you live picks the home, asked once (AB0)
          kindRow(
            'Care in India, from abroad',
            sub: switch (LiveWorld.maybeOf(context)?.abroad?.kept) {
              final h? when h.kase != null => 'Your case: ${AbroadWords.stage(h.kase!.stage).toLowerCase()}',
              _ => 'For people who live outside India',
            },
            glyph: RisoGlyph.pin,
            kind: PorcelainKind.later,
            onTap: () {
              final h = LiveWorld.maybeOf(context)?.abroad?.kept;
              // never read yet: AB1 reads it and asks where you live when it doesn't know
              to(context, h != null && (h.home == null || h.home == 'IN') ? 'AB0' : 'AB1');
            },
          ),
          // quit tobacco, for anyone (founder, 2026-12-27: his space's useful parts are in the app for everyone)
          kindRow(
            'Quit tobacco',
            sub: 'Your quit day, and the free quit line',
            glyph: RisoGlyph.heart,
            kind: PorcelainKind.now,
            onTap: () => to(context, 'QUIT'),
          ),
          // a stay already read says whether it needs them; nothing is read from here
          kindRow(
            'A hospital stay',
            sub: switch (LiveWorld.maybeOf(context)?.stays?.kept) {
              final k? when k.any((x) => x.needsYou) => 'Something needs you',
              final k? when k.any((x) => !x.home) => 'Where things are, step by step',
              _ => 'Link one with the code from the desk',
            },
            glyph: RisoGlyph.care,
            kind: PorcelainKind.later,
            onTap: () => to(context, 'Y7'),
          ),
          // a desk token already read says where it stands; nothing is read from here
          kindRow(
            'A token from a hospital’s desk',
            sub: switch (LiveWorld.maybeOf(context)?.opd?.openToken) {
              final t? when t.move?.asked ?? false => 'A doctor can see you sooner',
              final t? when t.open => 'Token ${t.token} · ${t.doctor}',
              _ => 'Follow your place with the code on your slip',
            },
            glyph: RisoGlyph.ticket,
            kind: PorcelainKind.visit,
            onTap: () => to(context, LiveWorld.maybeOf(context)?.opd?.openToken?.open ?? false ? 'G19-yours' : 'G19'),
          ),
        ],
      ),
    ];
  }
}
