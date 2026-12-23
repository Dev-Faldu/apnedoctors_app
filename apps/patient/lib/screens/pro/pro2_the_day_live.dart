part of 'pro2_the_day.dart';

// P5 on the live server (founder, 2026-12-23: "everythign is not coneect dtafbase backend with the frontend"): the
// doctor's day from `my_day`, the very tokens patients book, moved with `advance_visit` (call in, here, didn't come,
// seen) and paused with `set_bookings_paused`; "Here for patients" through `set_doctor_presence`. Board ProToday's
// shape, with only what the server knows: no drafted replies, reports or arrivals are made up.

/// The words of the live day.
abstract final class LiveDayWords {
  static const network = 'Doctors and partners';
  static const networkLine = 'Verified doctors, pharmacies and labs. Patients never see this.';
  static const referralsLine = 'To you and from you, by where each stands.';

  static String greeting(int hour, String? surname) {
    final part = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return surname == null ? part : '$part, Dr\u00A0$surname';
  }

  static const taking = 'Taking bookings';
  static const paused = 'Bookings paused';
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
    _pro?.visitId = v.id;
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
        if (drafts.isNotEmpty)
          Section(
            ProTodayWords.needsYou,
            child: ListCard(
              children: [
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
