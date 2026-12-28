part of 'pro2_the_day.dart';

// P5 on the live server (founder, 2026-12-23: "everythign is not coneect dtafbase backend with the frontend"): the
// doctor's day from `my_day`, the very tokens patients book, moved with `advance_visit` (call in, here, didn't come,
// seen) and paused with `set_bookings_paused`; "Here for patients" through `set_doctor_presence`. Board ProToday's
// shape, with only what the server knows: no drafted replies, reports or arrivals are made up.

/// The words of the live day.
abstract final class LiveDayWords {
  static const network = 'Doctors and partners';
  static const after = 'After the visit';
  static const watchLine = 'The next morning’s check-ins, worse first.';
  static const lettersLine = 'Referrals and certificates, signed by you.';
  static const networkLine = 'Verified doctors, pharmacies and labs. Patients never see this.';
  static const referralsLine = 'To you and from you, by where each stands.';

  static String greeting(int hour, String? surname) {
    final part = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return surname == null ? part : '$part, Dr\u00A0$surname';
  }

  static const taking = 'Taking bookings';
  static const paused = 'Bookings paused';

  // V6-01, V6-02: what everyone waiting reads on their live place
  static const steppedOut = 'I’ve stepped out';
  static const steppedOutOff = 'Tell everyone waiting. Their times wait until you’re back.';
  static String steppedOutOn(String at) => 'Since $at. It ends when you call someone in.';
  static const emergency = 'An emergency came in';
  static const emergencyOff = 'Tell everyone waiting that times have moved. Never who or why.';
  static String emergencyOn(String at) => 'Since $at. It ends by itself after 90 minutes.';
  static const noPlace = 'No practice yet';
  static const reading = 'Reading your day…';
  static const nobody = 'No patients booked today.';
  static const nobodyLine = 'Patients book tokens inside your hours. They show here the moment they do.';
  static const nobodyPill = 'Today';
  static String done(int seen, int missed) =>
      missed == 0 ? '$seen seen. That’s everyone.' : '$seen seen, $missed didn’t come. That’s everyone.';
  static String dayLine(int total, int seen, int waiting) =>
      seen == 0 ? '$total booked today. $waiting to see.' : '$total booked today. $seen seen, $waiting to see.';
  static String beads(int seen, int missed, int toSee) =>
      [if (seen > 0 || missed == 0) '$seen seen', if (missed > 0) '$missed didn’t come', '$toSee to see'].join(' · ');
  static const followUp = 'Follow-up';
  static const first = 'First visit';
  static const late = 'running late';
  static const notIn = 'not checked in yet';
  static const theirWords = 'In their words.';
  static const noWords = 'Before you see them.';
  static const noWordsLine = 'They didn’t write why they’re coming.';
  static const shared = ' Their card is shared for today.';
  static const draft = ' A prescription is started.';
  static String calledLine(String first, String? at) =>
      '${at == null ? '' : 'Called at $at. '}$first’s phone shows it’s their turn.';
  static String roomSince(String t) => 'With you since $t.';
  static String seenLine(String name) => '$name, seen';
  static String missedLine(String name) => '$name didn’t come';
  static const tooEarly = 'You can mark that once their time has come.';
  static const failed = 'That didn’t go through. Try again in a moment.';
  static const offline = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const cantRead = 'Can’t reach ApneDoctors right now.';
  static const cantReadLine = 'Your day reads again the moment it can.';
  static const tryAgain = 'Try again';

  // not approved yet, and no practice yet
  static const waitPill = 'Not yet';
  static const waitTitle = 'Your day opens once you’re approved';
  static const waitLine = 'A person at ApneDoctors checks your registration first.';
  static const waitGo = 'See where it stands';
  static const placeTitle = 'Set up your practice';
  static const placeLine = 'Your clinic, fee and hours. Patients can book once they’re set.';
  static const placeGo = 'Set up my practice';

  // needs you, and the whole day
  static String finish(String name) => 'Finish ${name.split(' ').first}’s prescription';
  static const finishLine = 'Started, not signed. Nothing reaches them until you sign.';
  static const tokens = 'Every token today';
  static String row(DayVisit v) => '${v.token}. ${v.visitorName}';
  static String rowSub(DayVisit v) => '${BookCopy.time(v.startsAt)} · ${status(v.status)}';
  static String status(VisitStatus s) => switch (s) {
    VisitStatus.booked => 'Booked',
    VisitStatus.checkedIn => 'Checked in',
    VisitStatus.called => 'Called in',
    VisitStatus.inRoom => 'In the room',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t come',
    VisitStatus.cancelled => 'Cancelled',
  };

  // the desk
  static const noCode = 'No desk code yet';
  static const noCodeLine = 'It comes with your practice.';
  static const pauseLine = 'Till the end of today. People already booked keep their tokens.';
  static const here = 'Here for patients';
  static const hereLine = 'Counted on ApneDoctors’ welcome while this is open.';
  static const hereOff = 'Off. Nobody sees you as here.';
}

/// P5 in the real app: the doctor's day, read every 15 seconds while it's open, kept when the server can't be reached.
class LiveProToday extends StatefulWidget {
  const LiveProToday({super.key});

  @override
  State<LiveProToday> createState() => _LiveProTodayState();
}

class _LiveProTodayState extends State<LiveProToday> with WidgetsBindingObserver {
  LivePro? _pro;
  Timer? _tick;
  int _ticks = 0;
  bool _reading = false;
  bool _readOnce = false;
  bool _failed = false;
  bool _busy = false;
  bool _here = false;
  String? _said;
  var _page = 0;

  /// The token just finished here, for its pill (and Undo, for didn't come).
  (DayVisit, bool seen)? _last;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro != null || pro == null) return;
    _pro = pro;
    _readOnce = pro.today != null;
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      _ticks++;
      unawaited(_read());
      // "I'm here" again every minute while it's on (PR-35)
      if (_here && _ticks % 4 == 0) unawaited(pro.doctor.here(true));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final pro = _pro;
    if (pro == null) return;
    // away at once when the app goes to the background; here again when it comes back (PR-36)
    if (state == AppLifecycleState.paused && _here) unawaited(pro.doctor.here(false));
    if (state == AppLifecycleState.resumed) {
      if (_here) unawaited(pro.doctor.here(true));
      unawaited(_read());
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (_here) unawaited(_pro?.doctor.here(false));
    super.dispose();
  }

  Future<void> _read() async {
    final pro = _pro;
    if (pro == null || _reading) return;
    _reading = true;
    var failed = false;
    try {
      pro.me ??= await pro.doctor.me();
      if (pro.me != null) pro.today = await pro.day.day(istDay(clock.now()));
    } catch (_) {
      failed = true;
    }
    // a lab's critical value for her patient, and reports waiting for her note (Needs you, first)
    if (pro.me != null) {
      final c = await pro.doctorLabs.myCriticals();
      if (c.value case final got?) pro.criticalsKept = got;
      final r = await pro.doctorLabs.myReports();
      if (r.value case final got?) pro.reportsKept = got;
    }
    _reading = false;
    if (!mounted) return;
    setState(() {
      _readOnce = true;
      _failed = failed;
      _here = _here || (pro.me?.online ?? false);
    });
  }

  Future<void> _move(DayVisit v, VisitStatus to) async {
    final pro = _pro;
    if (pro == null || _busy) return;
    if (!nextFor(v, clock.now()).contains(to)) {
      setState(() => _said = LiveDayWords.tooEarly);
      return;
    }
    setState(() {
      _busy = true;
      _said = null;
    });
    final word = await pro.day.advance(v.id, to);
    if (word == null) {
      await _read();
      pro.onChanged?.call();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word != null) {
        _said = LiveDayWords.failed;
      } else if (to == VisitStatus.done || to == VisitStatus.missed) {
        _last = (v, to == VisitStatus.done);
        _page = 0;
      } else if (to == VisitStatus.called && _last?.$1.id == v.id) {
        _last = null;
      }
    });
  }

  Future<void> _pause(bool on) async {
    final pro = _pro;
    if (pro == null || _busy) return;
    final today = istDay(clock.now());
    // till 23:45 in India, today
    final end = DateTime.utc(
      today.year,
      today.month,
      today.day,
      23,
      45,
    ).subtract(const Duration(hours: 5, minutes: 30));
    setState(() => _busy = true);
    final word = await pro.day.pause(on ? end : null);
    if (word == null) await _read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = word == null ? null : LiveDayWords.failed;
    });
  }

  /// V6-01, V6-02: tell everyone waiting, or take it back.
  Future<void> _note(QueueNoteKind kind, bool on) async {
    final pro = _pro;
    if (pro == null || _busy) return;
    setState(() => _busy = true);
    final word = await pro.day.queueNote(on ? kind : null);
    if (word == null) await _read();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = word == null ? null : LiveDayWords.failed;
    });
  }

  Future<void> _setHere(bool on) async {
    final pro = _pro;
    if (pro == null) return;
    setState(() => _here = on);
    final ok = await pro.doctor.here(on);
    if (!ok && mounted) {
      setState(() {
        _here = !on;
        _said = LiveDayWords.failed;
      });
    }
  }

  void _open(DayVisit v, String id) {
    _pro?.pad.open(v.id);
    to(context, id);
  }

  void _desk(String? code) => showPorcelainSheet<void>(
    context,
    title: ProTodayWords.deskSheet,
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (code == null) ...[
            Text(
              LiveDayWords.noCode,
              textAlign: TextAlign.center,
              style: PorcelainText.title.copyWith(color: c.ink),
            ),
            const SizedBox(height: 8),
            Text(
              LiveDayWords.noCodeLine,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
          ] else ...[
            QrArt(size: 180, seed: code.hashCode),
            const SizedBox(height: 14),
            Text(
              code,
              textAlign: TextAlign.center,
              style: PorcelainText.title.copyWith(color: c.ink, letterSpacing: 2),
            ),
            const SizedBox(height: 8),
            Text(
              ProTodayWords.deskSheetLine,
              textAlign: TextAlign.center,
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
            const SizedBox(height: 16),
            const SoonCard(title: ProTodayWords.printSoon, line: ProTodayWords.printLine),
          ],
        ],
      );
    },
  );

  /// The tokens still to see, in the order the doctor meets them: in the room, called in, then by token.
  static List<DayVisit> _queue(List<DayVisit> all) {
    final open = [
      for (final v in all)
        if (v.status == VisitStatus.booked ||
            v.status == VisitStatus.checkedIn ||
            v.status == VisitStatus.called ||
            v.status == VisitStatus.inRoom)
          v,
    ];
    int rank(DayVisit v) => switch (v.status) {
      VisitStatus.inRoom => 0,
      VisitStatus.called => 1,
      VisitStatus.checkedIn => 2,
      _ => 3,
    };
    open.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.token.compareTo(b.token);
    });
    return open;
  }

  static ProPatient _patient(DayVisit v) {
    final words = v.reason?.trim();
    final extra = '${v.shared ? LiveDayWords.shared : ''}${v.plan == 'draft' ? LiveDayWords.draft : ''}';
    final notes = [
      v.followUp ? LiveDayWords.followUp : LiveDayWords.first,
      if (v.status == VisitStatus.booked) LiveDayWords.notIn,
      if (v.runningLate) LiveDayWords.late,
    ];
    return (
      name: v.visitorName,
      age: v.visitorAge ?? 0,
      time: BookCopy.time(v.startsAt),
      token: v.token,
      visit: notes.join(', '),
      brief: words == null || words.isEmpty ? '${LiveDayWords.noWordsLine}$extra' : '“$words”$extra',
      // the doctor knows who's in the waiting room: Call in works whether or not they checked in by the code
      checkedIn: 'here',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pro = _pro;
    final me = pro?.me;
    final d = pro?.today;
    final now = indiaTime(clock.now());
    final names = me?.fullName.trim().split(RegExp(r'\s+')) ?? const <String>[];
    final surname = names.isEmpty || names.first.isEmpty ? null : names.last;
    final initials = names.isEmpty || names.first.isEmpty
        ? ''
        : '${names.first[0]}${names.length > 1 ? names.last[0] : ''}'.toUpperCase();
    final all = [
      for (final v in d?.visits ?? const <DayVisit>[])
        if (v.status != VisitStatus.cancelled) v,
    ]..sort((a, b) => a.token.compareTo(b.token));
    final queue = _queue(all);
    final seen = all.where((v) => v.status == VisitStatus.done).length;
    final missed = all.where((v) => v.status == VisitStatus.missed).length;
    final paused = d?.pausedUntil?.isAfter(clock.now()) ?? false;
    final noPlace = d != null && d.placeName.trim().isEmpty;
    final drafts = all.where((v) => v.plan == 'draft').toList();
    final waitingApproval = _readOnce && me == null && !_failed;
    final line = switch (true) {
      _ when !_readOnce => LiveDayWords.reading,
      _ when d == null => LiveDayWords.cantRead,
      _ when all.isEmpty => LiveDayWords.nobody,
      _ when queue.isEmpty => LiveDayWords.done(seen, missed),
      _ => LiveDayWords.dayLine(all.length, seen, queue.length),
    };
    Widget card(String pill, String title, String sub, String go, VoidCallback onGo, {bool ink = true}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KindPill(label: pill, palette: p.palette),
        const SizedBox(height: 8),
        Txt.title(title),
        Txt.sub(sub, muted: true),
        const SizedBox(height: 16),
        CapsuleButton(label: go, expand: true, tone: ink ? CapsuleTone.ink : CapsuleTone.white, onPressed: onGo),
      ],
    );
    final List<Widget> cards = switch (true) {
      _ when !_readOnce => [const Skeleton(label: LiveDayWords.reading, child: SkeletonBlock(height: 190))],
      _ when waitingApproval => [
        card(
          LiveDayWords.waitPill,
          LiveDayWords.waitTitle,
          LiveDayWords.waitLine,
          LiveDayWords.waitGo,
          () => to(context, 'P4'),
        ),
      ],
      _ when d == null => [
        card(LiveDayWords.waitPill, LiveDayWords.cantRead, LiveDayWords.cantReadLine, LiveDayWords.tryAgain, _read),
      ],
      _ when noPlace => [
        card(
          ProTodayWords.firstPill,
          LiveDayWords.placeTitle,
          LiveDayWords.placeLine,
          LiveDayWords.placeGo,
          () => to(context, 'SCHED-hours'),
        ),
      ],
      _ when all.isEmpty => [
        card(
          LiveDayWords.nobodyPill,
          LiveDayWords.nobody,
          LiveDayWords.nobodyLine,
          LiveDayWords.placeGo,
          () => to(context, 'SCHED-hours'),
          ink: false,
        ),
      ],
      _ when queue.isEmpty => [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            KindPill(label: ProTodayWords.donePill, palette: PorcelainKind.report.palette(c)),
            const SizedBox(height: 8),
            const Txt.title(ProTodayWords.doneTitle),
            Txt.sub(LiveDayWords.done(seen, missed), muted: true),
          ],
        ),
      ],
      _ => [
        for (final (i, v) in queue.indexed)
          _PatientCard(
            patient: _patient(v),
            index: seen + missed + i + 1,
            total: all.length,
            turn: switch (v.status) {
              VisitStatus.inRoom => ProTurn.room,
              VisitStatus.called => ProTurn.called,
              _ => ProTurn.waiting,
            },
            front: i == 0,
            briefTitle: (v.reason?.trim() ?? '').isEmpty ? LiveDayWords.noWords : LiveDayWords.theirWords,
            calledLine: LiveDayWords.calledLine(
              v.visitorName.split(' ').first,
              v.calledAt == null ? null : BookCopy.time(v.calledAt!),
            ),
            roomLine: v.inRoomAt == null ? null : LiveDayWords.roomSince(BookCopy.time(v.inRoomAt!)),
            onCall: _busy ? null : () => _move(v, VisitStatus.called),
            onHere: () => _move(v, VisitStatus.inRoom),
            onMissed: () => _move(v, VisitStatus.missed),
            onSeen: () => _move(v, VisitStatus.done),
            onBrief: () => _open(v, 'PBRIEF'),
            onWrite: () => _open(v, 'P12'),
          ),
      ],
    };
    final last = _last;
    final labNeeds = [
      for (final x in _pro?.criticalsKept ?? const <LabCritical>[])
        if (x.open)
          ListRow(
            title: '${ProLabWords.flag}: ${x.forName}',
            subtitle: ProLabWords.flagLine(x),
            leading: const ProIconCircle(RisoGlyph.bell),
            trailing: StatePill(ProLabWords.flag, tone: Tone.error),
            onTap: () => to(context, 'INBOX'),
          ),
      for (final r in _pro?.reportsKept ?? const <LabReport>[])
        if (r.waitsForNote)
          ListRow(
            title: '${ProLabWords.report}: ${r.forName}',
            subtitle: ProLabWords.reportSub(r, now),
            leading: const ProIconCircle(RisoGlyph.tube),
            onTap: () {
              _pro?.reportOpen = r.id;
              to(context, 'INBOX-report');
            },
          ),
    ];
    return PorcelainHomeScaffold(
      topLeft: _ClinicPill(
        state: noPlace ? LiveDayWords.noPlace : (paused ? LiveDayWords.paused : LiveDayWords.taking),
        live: !noPlace && !paused && d != null,
        name: d == null || d.placeName.trim().isEmpty ? ProTodayWords.pro : d.placeName,
      ),
      topRight: initials.isEmpty
          ? const SizedBox.shrink()
          : Container(
              height: 52,
              padding: const EdgeInsets.all(4),
              decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
              child: Pressable(
                onTap: () => to(context, 'PROSET'),
                semanticLabel: 'Your profile',
                child: _Initials(initials: initials),
              ),
            ),
      dateLine: Row(
        children: [
          KindPill(label: ProTodayWords.pro, palette: p.palette),
          const SizedBox(width: 8),
          Flexible(child: Txt.label(dayLine(now), muted: true)),
        ],
      ),
      greeting: LiveDayWords.greeting(now.hour, surname),
      rolling: Semantics(
        liveRegion: true,
        child: Text(line, style: PorcelainText.body.copyWith(color: c.muted)),
      ),
      stack: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failed && d != null) ...[
            Text(LiveDayWords.offline, style: PorcelainText.body.copyWith(color: c.muted)),
            const SizedBox(height: 8),
          ],
          if (_said case final said?) ...[
            Semantics(
              liveRegion: true,
              child: Text(said, style: PorcelainText.body.copyWith(color: c.warningDeep)),
            ),
            const SizedBox(height: 8),
          ],
          if (last != null && queue.isNotEmpty) ...[
            TakenPill(
              label: last.$2
                  ? LiveDayWords.seenLine(last.$1.visitorName)
                  : LiveDayWords.missedLine(last.$1.visitorName),
              // a token marked seen stays seen; didn't come can be called in again
              onUndo: last.$2 ? null : () => _move(last.$1.withStatus(VisitStatus.missed), VisitStatus.called),
            ),
            const SizedBox(height: 6),
          ],
          FloatStack(page: _page, onPage: (i) => setState(() => _page = i), cards: cards),
        ],
      ),
      sections: [
        if (drafts.isNotEmpty || labNeeds.isNotEmpty)
          Section(
            ProTodayWords.needsYou,
            child: ListCard(
              children: [
                ...labNeeds,
                for (final v in drafts)
                  ListRow(
                    title: LiveDayWords.finish(v.visitorName),
                    subtitle: LiveDayWords.finishLine,
                    leading: const ProIconCircle(RisoGlyph.records),
                    onTap: () => _open(v, 'P12'),
                  ),
              ],
            ),
          ),
        if (all.isNotEmpty)
          Section(
            ProTodayWords.yourDay,
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DayBeads(
                    total: all.length,
                    seen: seen,
                    missed: missed,
                    inRoom: queue.isNotEmpty && queue.first.status == VisitStatus.inRoom,
                    waiting: queue.where((v) => v.status != VisitStatus.inRoom).length,
                  ),
                  const SizedBox(height: 12),
                  Txt.label(LiveDayWords.beads(seen, missed, queue.length), muted: true),
                ],
              ),
            ),
          ),
        if (all.isNotEmpty)
          Section(
            LiveDayWords.tokens,
            child: ListCard(
              children: [
                for (final v in all)
                  ListRow(
                    title: LiveDayWords.row(v),
                    subtitle: LiveDayWords.rowSub(v),
                    leading: const ProIconCircle(RisoGlyph.ticket),
                    onTap: () => _open(v, 'PBRIEF'),
                  ),
              ],
            ),
          ),
        if (d != null && !noPlace && me != null)
          Section(
            ProTodayWords.desk,
            child: ListCard(
              children: [
                ListRow(
                  title: ProTodayWords.deskCode,
                  subtitle: d.deskCode ?? LiveDayWords.noCode,
                  leading: const ProIconCircle(RisoGlyph.ticket),
                  onTap: () => _desk(d.deskCode),
                ),
                ListRow(
                  title: ProTodayWords.pause,
                  subtitle: paused ? ProTodayWords.pausedLine : LiveDayWords.pauseLine,
                  leading: const ProIconCircle(RisoGlyph.clock),
                  trailing: PzToggle(on: paused, label: ProTodayWords.pause, onChanged: _busy ? null : _pause),
                  onTap: _busy ? null : () => _pause(!paused),
                  chevron: false,
                ),
                for (final (kind, title, off, on) in [
                  (
                    QueueNoteKind.steppedOut,
                    LiveDayWords.steppedOut,
                    LiveDayWords.steppedOutOff,
                    LiveDayWords.steppedOutOn,
                  ),
                  (
                    QueueNoteKind.emergency,
                    LiveDayWords.emergency,
                    LiveDayWords.emergencyOff,
                    LiveDayWords.emergencyOn,
                  ),
                ])
                  ListRow(
                    title: title,
                    subtitle: d.note?.kind == kind ? on(BookCopy.time(d.note!.at)) : off,
                    leading: ProIconCircle(kind == QueueNoteKind.steppedOut ? RisoGlyph.clock : RisoGlyph.heart),
                    trailing: PzToggle(
                      on: d.note?.kind == kind,
                      label: title,
                      onChanged: _busy ? null : (x) => _note(kind, x),
                    ),
                    onTap: _busy ? null : () => _note(kind, d.note?.kind != kind),
                    chevron: false,
                  ),
                ListRow(
                  title: LiveDayWords.here,
                  subtitle: _here ? LiveDayWords.hereLine : LiveDayWords.hereOff,
                  leading: const ProIconCircle(RisoGlyph.heart),
                  trailing: PzToggle(on: _here, label: LiveDayWords.here, onChanged: _setHere),
                  onTap: () => _setHere(!_here),
                  chevron: false,
                ),
              ],
            ),
          ),
        // her specialty tools (deep 12): the ones that run on the live server, and S3 to switch them
        if (me != null) const DayTools(),
        // after the visit: the next morning's check-ins and her letters (WATCH, LETTERS)
        if (me != null)
          Section(
            LiveDayWords.after,
            child: ListCard(
              children: [
                ListRow(
                  title: WatchWords.title,
                  subtitle: LiveDayWords.watchLine,
                  leading: const ProIconCircle(RisoGlyph.heart),
                  onTap: () => to(context, 'WATCH'),
                ),
                ListRow(
                  title: LettersWords.title,
                  subtitle: LiveDayWords.lettersLine,
                  leading: const ProIconCircle(RisoGlyph.records),
                  onTap: () => to(context, 'LETTERS'),
                ),
              ],
            ),
          ),
        // the network (deep 20): only once approved, like everything else here
        if (me != null)
          Section(
            LiveDayWords.network,
            child: ListCard(
              children: [
                ListRow(
                  title: NetWords.messages,
                  subtitle: LiveDayWords.networkLine,
                  leading: const ProIconCircle(RisoGlyph.chat),
                  onTap: () => to(context, 'NET2'),
                ),
                ListRow(
                  title: NetWords.referrals,
                  subtitle: LiveDayWords.referralsLine,
                  leading: const ProIconCircle(RisoGlyph.forward),
                  onTap: () => to(context, 'NET6'),
                ),
                ListRow(
                  title: XmWords.row,
                  subtitle: XmWords.rowLine,
                  leading: const ProIconCircle(RisoGlyph.drop),
                  onTap: () => to(context, 'XM1'),
                ),
                ListRow(
                  title: NetWords.refer,
                  subtitle: NetWords.referWhoLine,
                  leading: const ProIconCircle(RisoGlyph.patients),
                  onTap: () {
                    LiveWorld.read(context)?.net
                      ?..visitId = null
                      ..referTo = null;
                    to(context, 'NET5');
                  },
                ),
              ],
            ),
          ),
      ],
      caughtUp: ProTodayWords.caughtUp,
      bar: PorcelainBar(
        tabs: proTabs,
        current: 0,
        orbLabel: ProTodayWords.orb,
        onTab: (i) => to(context, proTabIds[i]),
        onAsk: () => to(context, 'PAI1'),
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PLIST

abstract final class LivePlistWords {
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String dm(DateTime d) => '${d.day} ${months[d.month - 1]}';
  static String line(int needs, int all) => needs == 0
      ? (all == 1 ? '1 patient in all.' : '$all in all.')
      : '$needs need${needs == 1 ? 's' : ''} you. $all in all.';
  static const worse = 'Worse';
  static const review = 'Review due';
  static String worseLine(DateTime d) => 'Said Worse in the next morning’s check-in, ${dm(d)}.';
  static String reviewLine(DateTime d) => 'You asked to see them again. It was due ${dm(d)}, and nothing is booked.';
  static String today(int token, String? status) =>
      'Today, token $token${switch (status) {
        'checked_in' || 'called' => ' · here',
        'in_room' => ' · in your room',
        'done' => ' · seen',
        'missed' => ' · didn’t come',
        _ => '',
      }}';
  static String next(DateTime d) => 'Next visit ${dm(d)}';
  static String last(DateTime d, int seen) => 'Last seen ${dm(d)} · ${seen == 1 ? '1 visit' : '$seen visits'}';
  static const first = 'First visit';
  static const reading = 'Reading your patients';
  static const stale = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const cantRead = 'Can’t reach ApneDoctors';
  static const cantReadLine = 'Your patients show here once it answers.';
  static const tryAgain = 'Try again';
  static const notYet = 'Patients show here once you’re approved';
  static const never = 'Never their phone number. Only what they brought to you.';
}

/// PLIST in the real app: her own patients from `my_patients`, what needs her first (a Worse, then a review due), then
/// everyone with search by name or today's token. Cache-first: the last read shows at once, read fresh each opening.
class LiveProPatients extends StatefulWidget {
  const LiveProPatients({super.key});

  @override
  State<LiveProPatients> createState() => _LiveProPatientsState();
}

class _LiveProPatientsState extends State<LiveProPatients> {
  LivePro? _pro;
  final _search = TextEditingController();
  final _searchKey = GlobalKey();
  bool _failed = false;
  bool _refused = false;
  bool _reading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro != null || pro == null) return;
    _pro = pro;
    unawaited(_read());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final pro = _pro;
    if (pro == null || _reading) return;
    setState(() => _reading = true);
    try {
      final got = await pro.patients.mine();
      if (!mounted) return;
      setState(() {
        pro.patientsRead = got;
        _failed = false;
        _refused = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _refused = '$e'.contains('not_a_verified_doctor');
      });
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  String _lineOf(MyPatient p) {
    if (p.todayToken case final t?) return LivePlistWords.today(t, p.todayStatus);
    if (p.next case final n?) return LivePlistWords.next(n);
    if (p.lastSeen case final l?) return LivePlistWords.last(l, p.seen);
    return LivePlistWords.first;
  }

  Widget _row(MyPatient p) => ListRow(
    title: p.who,
    subtitle: _lineOf(p),
    leading: PatientMark(p.name),
    onTap: () {
      _pro?.after.pageKey = p.key;
      to(context, 'PPAGE');
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final all = _pro?.patientsRead;
    final q = _search.text.trim();
    final List<Widget> sections;
    if (all == null) {
      sections = [
        if (_failed)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.fam),
              Txt.title(_refused ? LivePlistWords.notYet : LivePlistWords.cantRead),
              if (!_refused) ...[
                const Txt.sub(LivePlistWords.cantReadLine, muted: true),
                Align(
                  alignment: Alignment.centerLeft,
                  child: CapsuleButton(
                    label: LivePlistWords.tryAgain,
                    tone: CapsuleTone.white,
                    busy: _reading,
                    onPressed: _read,
                  ),
                ),
              ],
            ], gap: 8),
          )
        else
          Semantics(
            label: LivePlistWords.reading,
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
          ),
      ];
    } else if (all.isEmpty) {
      sections = [
        PorcelainCard(
          child: Stacked([
            const ProIconCircle(RisoGlyph.fam),
            const Txt.title(PlistWords.firstTitle),
            const Txt.sub(PlistWords.firstLine, muted: true),
          ], gap: 8),
        ),
        const Txt.label(LivePlistWords.never, muted: true),
      ];
    } else {
      final split = patientsByNeed(all);
      final found = q.isEmpty
          ? split.rest
          : [
              for (final x in all)
                if (patientMatches(x, q)) x,
            ];
      sections = [
        if (_failed) Semantics(liveRegion: true, child: const Txt.sub(LivePlistWords.stale, muted: true)),
        if (q.isEmpty && split.needs.isNotEmpty)
          Section(
            PlistWords.needs,
            child: ListCard(
              children: [
                for (final n in split.needs)
                  ListRow(
                    title: n.who,
                    subtitle: n.need == PatientNeed.worse
                        ? LivePlistWords.worseLine(n.worseOn!)
                        : LivePlistWords.reviewLine(n.reviewOn!),
                    leading: PatientMark(n.name),
                    chevron: false,
                    below: Align(
                      alignment: Alignment.centerLeft,
                      child: KindPill(
                        label: n.need == PatientNeed.worse ? LivePlistWords.worse : LivePlistWords.review,
                        palette: n.need == PatientNeed.worse
                            ? RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep)
                            : PorcelainKind.later.palette(c),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Section(
          q.isEmpty ? (split.needs.isEmpty ? PlistWords.label : PlistWords.everyone) : PlistWords.found(found.length),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KeyedSubtree(
                key: _searchKey,
                child: PzInput(
                  hint: PlistWords.hint,
                  icon: RisoGlyph.search,
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 12),
              if (found.isEmpty && q.isNotEmpty)
                Semantics(
                  liveRegion: true,
                  child: Text(PlistWords.none(q), style: PorcelainText.body.copyWith(color: c.muted)),
                )
              else if (found.isNotEmpty)
                ListCard(children: [for (final x in found) _row(x)]),
              const SizedBox(height: 10),
              const Txt.label(LivePlistWords.never, muted: true),
            ],
          ),
        ),
      ];
    }
    final needs = all == null ? 0 : patientsByNeed(all).needs.length;
    return PorcelainHomeScaffold(
      topLeft: Pressable(
        onTap: () {
          final at = _searchKey.currentContext;
          if (at != null) Scrollable.ensureVisible(at, duration: PorcelainTimes.glide, alignment: 0.2);
        },
        semanticLabel: PlistWords.search,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              RisoIcon(RisoGlyph.search, size: 20, color: c.muted),
              const SizedBox(width: 10),
              const Flexible(child: Txt.sub(PlistWords.search, muted: true)),
            ],
          ),
        ),
      ),
      topRight: Pressable(
        onTap: () => to(context, 'PROSET'),
        child: _Initials(initials: _initials(context)),
      ),
      dateLine: Row(
        children: [
          KindPill(label: 'Pro', palette: p.palette),
          const SizedBox(width: 8),
          const Flexible(child: Txt.label(PlistWords.label, muted: true)),
        ],
      ),
      greeting: PlistWords.title,
      rolling: all == null || all.isEmpty
          ? null
          : Semantics(
              liveRegion: true,
              child: Text(LivePlistWords.line(needs, all.length), style: PorcelainText.body.copyWith(color: c.muted)),
            ),
      sections: sections,
      caughtUp: null,
      bar: PorcelainBar(
        tabs: proTabs,
        current: 1,
        waiting: 0,
        orbLabel: ProTodayWords.orb,
        onTab: (i) => to(context, proTabIds[i]),
        onAsk: () => to(context, 'PAI1'),
      ),
    );
  }

  String _initials(BuildContext context) {
    final w = LiveWorld.maybeOf(context);
    final name = _pro?.me?.fullName ?? w?.me.full ?? '';
    final parts = name.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }
}
