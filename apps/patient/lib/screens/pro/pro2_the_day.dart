// Pro, the day (plan "Pro", deep 11 P5–LETTERS; look 6e): what a doctor's day is made of, one screen at a time.
//
// P5, Today: built exactly from board ProToday. The chrome pill (OPD open, her clinic, the live dot), the bell with
// its new dot and her initials; the Pro pill and the date; "Good morning, Dr Mehta" and the day's line ("14 patients
// today. 3 are waiting."); the float stack with the next patient's card in front and the brief inside it (Open brief,
// Call in); "Needs you" (replies drafted, reports to sign). Below the fold: who just checked in by the desk code (a live
// row), the day as beads, the desk code and pausing new bookings. Call in is one tap; the card follows the patient
// in place (called, here, in the room, seen or didn't come) and each step has Undo (P5-01). Arrivals by the desk code
// land as a live row while Today is open, never reordering the stack under her finger (P5-02). Paused, people already
// booked keep their tokens (P5-03). Nothing on Today names a condition or suggests a medicine: the brief counts what
// changed and where it came from (P5-04).
//
// MBRIEF, the morning brief: a sheet over Today at the time she chose. Anyone worse on top with a warning pill;
// reports waiting for her note, each with its release clock; today's patients with what changed since their last
// visit as chips; when it comes. Built only from structured events, each row opening where it came from; never a
// diagnosis or a treatment (MBRIEF-01). Unsigned reports still reach the patient on time, as printed (MBRIEF-02).
// Nothing new says so in words, never an empty sheet (MBRIEF-03).
//
// SCHED, schedule and hours: today as a time column, each token a white card; "Likely to miss" as a lilac capsule
// from her own clinic's history, never a number about a person, with why and Ask them to confirm (SCHED-01); a free
// slot is a dashed card: Fill from waitlist offers it to people booked later (they choose; the first yes gets it and
// frees their later token) or Open for walk-ins; never a double booking (SCHED-02). Her hours by day; changing them
// never moves anyone already booked (SCHED-03).

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'The day';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

final List<ScreenEntry> proDayScreens = [
  _e('P5', 'Today', (c) => const ProToday()),
  _e('P5-called', 'Today: called in', (c) => const ProToday(stage: ProTurn.called)),
  _e('P5-room', 'Today: in the room', (c) => const ProToday(stage: ProTurn.room)),
  _e('P5-paused', 'Today: new bookings paused', (c) => const ProToday(paused: true)),
  _e('P5-first', 'Today: the first day', (c) => const ProToday(day: ProDayKind.first)),
  _e('P5-done', 'Today: everyone seen', (c) => const ProToday(day: ProDayKind.done)),
  _e('MBRIEF', 'Morning brief', (c) => const ProMorningBrief()),
  _e('MBRIEF-quiet', 'Morning brief: nothing new', (c) => const ProMorningBrief(quiet: true)),
  _e('SCHED', 'Schedule and hours', (c) => const ProSchedule()),
  _e('SCHED-offered', 'Schedule: a free slot offered', (c) => const ProSchedule(offered: true)),
  _e('SCHED-hours', 'Schedule: your hours', (c) => const ProHours()),
  _e('PLIST', 'Patient list', (c) => const ProPatients()),
  _e('PLIST-none', 'Patient list: nobody found', (c) => const ProPatients(query: 'Zoya')),
  _e('PLIST-first', 'Patient list: no patients yet', (c) => const ProPatients(first: true)),
  _e('PPAGE', 'A patient’s page: shared for today', (c) => const ProPatientPage()),
  _e('PPAGE-standing', 'A patient’s page: a standing grant', (c) => const ProPatientPage(share: PageShare.standing)),
  _e('PPAGE-ended', 'A patient’s page: sharing stopped', (c) => const ProPatientPage(share: PageShare.ended)),
  _e('PBRIEF', 'Patient brief', (c) => const ProBrief()),
  _e('PBRIEF-first', 'Patient brief: a first visit', (c) => const ProBrief(who: BriefWho.first)),
  _e('PBRIEF-unshared', 'Patient brief: card not shared', (c) => const ProBrief(who: BriefWho.unshared)),
  _e('ROOM', 'Consult room', (c) => const ProRoom()),
  _e('ROOM-pad', 'Consult room: the pad', (c) => const ProRoom(tab: RoomTab.pad)),
  _e('SCRIBE-P', 'Scribe, live', (c) => const ProRoom(tab: RoomTab.scribe)),
  _e(
    'SCRIBE-P-wait',
    'Scribe: waiting for their yes',
    (c) => const ProRoom(tab: RoomTab.scribe, scribe: Scribe.waiting),
  ),
  _e('SCRIBE-P-no', 'Scribe: they said no', (c) => const ProRoom(tab: RoomTab.scribe, scribe: Scribe.no)),
  _e('SIGN', 'Review and sign', (c) => const ProSign()),
  _e('SIGN-signed', 'Review and sign: signed', (c) => const ProSign(signed: true)),
  _e('PVIDEO', 'Video consult: confirm who this is', (c) => const ProVideo()),
  _e('PVIDEO-call', 'Video consult: in the call', (c) => const ProVideo(confirmed: true)),
  _e('PVIDEO-pad', 'Video consult: the pad for video', (c) => const ProVideoPad()),
  _e('INBOX', 'Inbox', (c) => const ProInbox()),
  _e('INBOX-clear', 'Inbox: nothing waiting', (c) => const ProInbox(clear: true)),
  _e('WATCH', 'Follow-up watchlist', (c) => const ProWatch()),
  _e('WATCH-quiet', 'Follow-up watchlist: nobody worse', (c) => const ProWatch(quiet: true)),
  _e('LETTERS', 'Letters and certificates', (c) => const ProLetters()),
  _e('LETTERS-none', 'Letters: nothing waiting', (c) => const ProLetters(none: true)),
];

// ------------------------------------------------------------------------------------------------------- the sample day

/// One patient on her day: when, their token, what kind of visit, the brief's counted line, and whether they've
/// checked in by the desk code.
typedef ProPatient = ({String name, int age, String time, int token, String visit, String brief, String? checkedIn});

abstract final class ProDaySample {
  static const total = 14;
  static const queue = <ProPatient>[
    (
      name: 'Priya Sharma',
      age: 22,
      time: '10:40',
      token: 14,
      visit: 'Follow-up from 18 Nov',
      brief: '3 things since last visit: blood test in, 2 values out of range, doses taken 13 of 14 days.',
      checkedIn: '10:31',
    ),
    (
      name: 'Ananya Iyer',
      age: 34,
      time: '10:50',
      token: 15,
      visit: 'First visit',
      brief: 'Their own words, and the card they shared for today: one allergy.',
      checkedIn: '10:38',
    ),
    (
      name: 'Meera Joshi',
      age: 29,
      time: '11:00',
      token: 16,
      visit: 'Follow-up from 25 Nov',
      brief: '1 thing since last visit: the next-morning check-in said Worse.',
      checkedIn: '10:36',
    ),
    (
      name: 'Rakesh Patel',
      age: 58,
      time: '11:10',
      token: 17,
      visit: 'Follow-up from 2 Dec',
      brief: '2 things since last visit: a report in, a new medicine from another doctor, shared.',
      checkedIn: null,
    ),
  ];
  static const replies = 5;
  static const reports = 2;
  static const deskCode = 'MEHT · 4X';
}

/// Where the next patient is: waiting, called in (their phone says it's their turn), or in the room with her.
enum ProTurn { waiting, called, room }

/// What kind of day: an ordinary one, her first (nobody booked yet), or the end of it (everyone seen).
enum ProDayKind { ordinary, first, done }

abstract final class ProTodayWords {
  static const open = 'OPD open';
  static const closed = 'OPD closed';
  static const paused = 'Bookings paused';
  static const pro = 'Pro';
  // a no-break space keeps her name whole when the greeting wraps ("Good morning, / Dr Mehta", never "Dr / Mehta")
  static String greeting(ProDayKind d) =>
      d == ProDayKind.done ? 'Good evening, Dr\u00A0Mehta' : 'Good morning, Dr\u00A0Mehta';
  static String dayLine(int total, int seen, int waiting) {
    if (seen == 0) return '$total patients today. $waiting ${waiting == 1 ? 'is' : 'are'} waiting.';
    return '$total patients today. $seen seen, $waiting waiting.';
  }

  static const firstLine = 'No patients booked yet.';
  static const doneLine = '14 patients today. All seen.';
  static const next = 'Next';
  static const called = 'Called in';
  static const room = 'In the room';
  static const later = 'Later';
  static String when(ProPatient p) => '${p.time}, token ${p.token}';
  static String count(int i) => '$i of ${ProDaySample.total}';
  static const briefReady = 'Brief ready.';
  static const openBrief = 'Open brief';
  static const callIn = 'Call in';
  static String calledLine(String first) => 'Called at 10:41. $first’s phone shows it’s their turn.';
  static String here(String first) => '$first’s here';
  static const didntCome = 'Didn’t come';
  static const roomLine = 'With you since 10:42.';
  static const write = 'Write prescription';
  static const seen = 'Seen';
  static String seenAt(String name) => '$name, seen at 10:52';
  static String missed(String name) => '$name didn’t come';
  static const notHere = 'Not here yet';
  static const needsYou = 'Needs you';
  static String replies(int n) => '$n replies drafted';
  static const repliesLine = 'Check and send. Red-flag messages are yours to write.';
  static String reports(int n) => '$n reports to sign';
  static const reportsLine = 'Out of range. Released in 22 h if not signed.';
  static const justNow = 'Just now';
  static String arrived(String name) => '$name checked in';
  static String byDesk(String t) => 'By the desk code at $t';
  static const yourDay = 'Your day';
  static String beadsLine(int seen, int waiting, int toCome) => '$seen seen · $waiting waiting · $toCome to come';
  static const wholeList = 'See the whole list';
  static const desk = 'Your desk';
  static const deskCode = 'The desk code';
  static const deskLine = 'Patients scan it or type it to check in.';
  static const deskSheet = 'Your desk code';
  static const deskSheetLine = 'Put it where patients wait. It checks people in, nothing else.';
  static const printSoon = 'A poster to print switches on soon';
  static const printLine = 'Until then, patients type the code at the desk, or scan it from this phone.';
  static const pause = 'Pause new bookings';
  static const pauseLine = 'People already booked keep their tokens.';
  static const pausedLine = 'Paused. People already booked keep their tokens.';
  static const firstPill = 'Start here';
  static const firstTitle = 'Set your OPD hours';
  static const firstSub = 'Patients can book you once your hours are set.';
  static const firstGo = 'Set my hours';
  static const donePill = 'Done';
  static const doneTitle = 'That’s everyone';
  static const doneSub = '13 seen, 1 didn’t come. Tomorrow: 11 booked from 10:30.';
  static const tomorrow = 'See tomorrow';
  static const caughtUp = 'That’s everything for today.';
  static const orb = 'Assistant';
}

// ----------------------------------------------------------------------------------------------------------------- P5

/// P5. Her day, from board ProToday: the next patient in front with the brief inside, what needs her, and the desk.
class ProToday extends StatefulWidget {
  const ProToday({super.key, this.stage = ProTurn.waiting, this.paused = false, this.day = ProDayKind.ordinary});

  final ProTurn stage;
  final bool paused;
  final ProDayKind day;

  @override
  State<ProToday> createState() => _ProTodayState();
}

class _ProTodayState extends State<ProToday> {
  late var _turn = widget.stage;
  late var _paused = widget.paused;
  var _page = 0;

  /// Patients done today (seen or didn't come), newest last; the last one can be undone.
  final _done = <(ProPatient, bool seen)>[];

  List<ProPatient> get _queue => [
    for (final p in ProDaySample.queue)
      if (!_done.any((d) => d.$1.token == p.token)) p,
  ];

  void _finish({required bool seen}) {
    final p = _queue.first;
    setState(() {
      _done.add((p, seen));
      _turn = ProTurn.waiting;
      _page = 0;
    });
  }

  void _undo() => setState(() {
    _done.removeLast();
    _turn = ProTurn.room;
    _page = 0;
  });

  void _desk() => showPorcelainSheet<void>(
    context,
    title: ProTodayWords.deskSheet,
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const QrArt(size: 180, seed: 14),
          const SizedBox(height: 14),
          Text(
            ProDaySample.deskCode,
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
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final day = widget.day;
    final queue = _queue;
    final seen = _done.where((d) => d.$2).length;
    final ordinary = day == ProDayKind.ordinary;
    final waiting = queue.where((q) => q.checkedIn != null).length;
    final line = switch (day) {
      ProDayKind.first => ProTodayWords.firstLine,
      ProDayKind.done => ProTodayWords.doneLine,
      ProDayKind.ordinary => ProTodayWords.dayLine(ProDaySample.total, seen, waiting),
    };
    final last = _done.lastOrNull;
    return PorcelainHomeScaffold(
      topLeft: _ClinicPill(
        state: _paused ? ProTodayWords.paused : (ordinary ? ProTodayWords.open : ProTodayWords.closed),
        live: ordinary && !_paused,
      ),
      topRight: Container(
        height: 52,
        padding: const EdgeInsets.all(4),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Pressable(onTap: () => to(context, 'INBOX'), semanticLabel: 'Updates, 2 new', child: const _Bell()),
            const SizedBox(width: 2),
            Pressable(onTap: () => to(context, 'PROSET'), semanticLabel: 'Your profile', child: const _Initials()),
          ],
        ),
      ),
      dateLine: Row(
        children: [
          KindPill(label: ProTodayWords.pro, palette: p.palette),
          const SizedBox(width: 8),
          Flexible(child: Txt.label(ProSample.today, muted: true)),
        ],
      ),
      greeting: ProTodayWords.greeting(day),
      rolling: Semantics(
        liveRegion: true,
        child: Text(line, style: PorcelainText.body.copyWith(color: c.muted)),
      ),
      stack: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ordinary && last != null) ...[
            TakenPill(
              label: last.$2 ? ProTodayWords.seenAt(last.$1.name) : ProTodayWords.missed(last.$1.name),
              onUndo: _undo,
            ),
            const SizedBox(height: 6),
          ],
          FloatStack(
            page: _page,
            onPage: (i) => setState(() => _page = i),
            cards: switch (day) {
              ProDayKind.first => [const _FirstCard()],
              ProDayKind.done => [const _DoneCard()],
              ProDayKind.ordinary => [
                for (final (i, q) in queue.indexed)
                  _PatientCard(
                    patient: q,
                    index: _done.length + i + 1,
                    turn: i == 0 ? _turn : ProTurn.waiting,
                    front: i == 0,
                    onCall: i == 0 ? () => setState(() => _turn = ProTurn.called) : null,
                    onHere: () => setState(() => _turn = ProTurn.room),
                    onMissed: () => _finish(seen: false),
                    onSeen: () => _finish(seen: true),
                  ),
              ],
            },
          ),
        ],
      ),
      sections: [
        if (day != ProDayKind.first)
          Section(
            ProTodayWords.needsYou,
            child: ListCard(
              children: [
                if (ordinary)
                  ListRow(
                    title: ProTodayWords.replies(ProDaySample.replies),
                    subtitle: ProTodayWords.repliesLine,
                    leading: const ProIconCircle(RisoGlyph.chat),
                    onTap: () => to(context, 'INBOX'),
                  ),
                ListRow(
                  title: ProTodayWords.reports(ProDaySample.reports),
                  subtitle: ProTodayWords.reportsLine,
                  leading: const ProIconCircle(RisoGlyph.tube, kind: PorcelainKind.report),
                  onTap: () => to(context, 'MBRIEF'),
                ),
              ],
            ),
          ),
        if (ordinary)
          Section(
            ProTodayWords.justNow,
            child: ListCard(
              children: [
                ListRow(
                  title: ProTodayWords.arrived('Ananya Iyer'),
                  subtitle: ProTodayWords.byDesk('10:38'),
                  live: true,
                  leading: const ProIconCircle(RisoGlyph.ticket),
                  onTap: () {
                    final i = queue.indexWhere((q) => q.name == 'Ananya Iyer');
                    if (i >= 0) setState(() => _page = i);
                  },
                ),
              ],
            ),
          ),
        if (day != ProDayKind.first)
          Section(
            ProTodayWords.yourDay,
            child: PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DayBeads(
                    seen: day == ProDayKind.done ? 13 : seen,
                    missed: day == ProDayKind.done ? 1 : _done.length - seen,
                    inRoom: ordinary && _turn == ProTurn.room,
                    waiting: day == ProDayKind.done ? 0 : waiting,
                  ),
                  const SizedBox(height: 12),
                  Txt.label(
                    day == ProDayKind.done
                        ? ProTodayWords.beadsLine(13, 0, 0)
                        : ProTodayWords.beadsLine(seen, waiting, ProDaySample.total - _done.length - waiting),
                    muted: true,
                  ),
                  const SizedBox(height: 8),
                  TextLink(label: ProTodayWords.wholeList, onPressed: () => to(context, 'PLIST')),
                ],
              ),
            ),
          ),
        if (day != ProDayKind.done)
          Section(
            ProTodayWords.desk,
            child: ListCard(
              children: [
                ListRow(
                  title: ProTodayWords.deskCode,
                  subtitle: ProTodayWords.deskLine,
                  leading: const ProIconCircle(RisoGlyph.ticket),
                  onTap: _desk,
                ),
                ListRow(
                  title: ProTodayWords.pause,
                  subtitle: _paused ? ProTodayWords.pausedLine : ProTodayWords.pauseLine,
                  leading: const ProIconCircle(RisoGlyph.clock),
                  trailing: PzToggle(
                    on: _paused,
                    label: ProTodayWords.pause,
                    onChanged: (v) => setState(() => _paused = v),
                  ),
                  onTap: () => setState(() => _paused = !_paused),
                  chevron: false,
                ),
              ],
            ),
          ),
      ],
      caughtUp: ProTodayWords.caughtUp,
      bar: PorcelainBar(
        tabs: proTabs,
        current: 0,
        waiting: 1,
        orbLabel: ProTodayWords.orb,
        onTab: (i) => to(context, proTabIds[i]),
        onAsk: () => to(context, 'PAI1'),
      ),
    );
  }
}

/// The board's chrome pill: the live dot, the clinic's state small and its name.
class _ClinicPill extends StatelessWidget {
  const _ClinicPill({required this.state, required this.live});

  final String state;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: ShapeDecoration(shape: const StadiumBorder(), color: c.card, shadows: p.shadows.floatChrome),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live)
            const LiveDot()
          else
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: c.dotIdle, shape: BoxShape.circle),
            ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(state, style: PorcelainText.caption.copyWith(color: c.muted, height: 1.15)),
                Text(
                  ProSample.clinic,
                  style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600, height: 1.15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The bell, its new dot ringed in the card's colour (two updates since she last looked).
class _Bell extends StatelessWidget {
  const _Bell();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        children: [
          const Center(child: RisoIcon(RisoGlyph.bell, size: 22)),
          Positioned(
            top: 10,
            right: 11,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
              child: const ExcludeSemantics(child: NewDot()),
            ),
          ),
        ],
      ),
    );
  }
}

/// Her initials on Pro's indigo, as the board draws the profile button.
class _Initials extends StatelessWidget {
  const _Initials();

  @override
  Widget build(BuildContext context) {
    final pro = Porcelain.of(context).palette;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 44,
        child: DecoratedBox(
          decoration: BoxDecoration(color: pro.fill, shape: BoxShape.circle),
          child: Center(
            child: MediaQuery.withNoTextScaling(
              child: Text(
                ProSample.initials,
                style: PorcelainText.sub.copyWith(color: pro.deep, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The front card: the patient, the brief inside, and the one next step for where they are.
class _PatientCard extends StatelessWidget {
  const _PatientCard({
    required this.patient,
    required this.index,
    required this.turn,
    required this.front,
    required this.onCall,
    required this.onHere,
    required this.onMissed,
    required this.onSeen,
  });

  final ProPatient patient;
  final int index;
  final ProTurn turn;
  final bool front;
  final VoidCallback? onCall;
  final VoidCallback onHere;
  final VoidCallback onMissed;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final q = patient;
    final first = q.name.split(' ').first;
    final big = MediaQuery.textScalerOf(context).scale(16) > 22;
    Widget two(Widget a, Widget b) => big
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), b])
        : Row(
            children: [
              Expanded(child: a),
              const SizedBox(width: 10),
              b,
            ],
          );
    final (pill, at) = switch (turn) {
      ProTurn.waiting => (front ? ProTodayWords.next : ProTodayWords.later, ProTodayWords.when(q)),
      ProTurn.called => (ProTodayWords.called, ProTodayWords.when(q)),
      ProTurn.room => (ProTodayWords.room, ProTodayWords.when(q)),
    };
    final note = switch (turn) {
      ProTurn.called => Text.rich(
        TextSpan(text: ProTodayWords.calledLine(first)),
        style: PorcelainText.label.copyWith(color: c.ink),
      ),
      _ => Text.rich(
        TextSpan(
          children: [
            const TextSpan(
              text: '${ProTodayWords.briefReady} ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: q.brief),
          ],
        ),
        style: PorcelainText.label.copyWith(color: c.ink),
      ),
    };
    final actions = switch (turn) {
      ProTurn.waiting => two(
        CapsuleButton(label: ProTodayWords.openBrief, expand: true, onPressed: () => to(context, 'PBRIEF')),
        q.checkedIn == null
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Txt.label(ProTodayWords.notHere, muted: true),
              )
            : CapsuleButton(
                label: ProTodayWords.callIn,
                tone: CapsuleTone.white,
                expand: big,
                onPressed: onCall ?? () => to(context, 'PLIST'),
              ),
      ),
      ProTurn.called => two(
        CapsuleButton(label: ProTodayWords.here(first), expand: true, onPressed: onHere),
        CapsuleButton(label: ProTodayWords.didntCome, tone: CapsuleTone.white, expand: big, onPressed: onMissed),
      ),
      ProTurn.room => two(
        CapsuleButton(label: ProTodayWords.write, expand: true, onPressed: () => to(context, 'P12')),
        CapsuleButton(label: ProTodayWords.seen, tone: CapsuleTone.white, expand: big, onPressed: onSeen),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _TurnPill(label: pill, turn: turn),
                  Txt.label(at, muted: true),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(ProTodayWords.count(index), style: PorcelainText.caption.copyWith(color: c.muted)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        FitText('${q.name}, ${q.age}', style: PorcelainText.title.copyWith(color: c.ink)),
        Txt.sub(turn == ProTurn.room ? ProTodayWords.roomLine : q.visit, muted: true),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: front,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(18)),
            child: note,
          ),
        ),
        const SizedBox(height: 14),
        actions,
      ],
    );
  }
}

/// The card's pill: Next in Pro's indigo; called in with the live dot; in the room with the Now dot.
class _TurnPill extends StatelessWidget {
  const _TurnPill({required this.label, required this.turn});

  final String label;
  final ProTurn turn;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    if (turn != ProTurn.called) return KindPill(label: label, palette: p.palette, now: turn == ProTurn.room);
    return Container(
      constraints: const BoxConstraints(minHeight: 26),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: PorcelainKind.report.palette(c).fill,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LiveDot(),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              style: PorcelainText.caption.copyWith(
                color: PorcelainKind.report.palette(c).deep,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Her first day: nobody can book until her hours are set.
class _FirstCard extends StatelessWidget {
  const _FirstCard();

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KindPill(label: ProTodayWords.firstPill, palette: p.palette),
        const SizedBox(height: 8),
        const Txt.title(ProTodayWords.firstTitle),
        const Txt.sub(ProTodayWords.firstSub, muted: true),
        const SizedBox(height: 16),
        CapsuleButton(label: ProTodayWords.firstGo, expand: true, onPressed: () => to(context, 'SCHED-hours')),
      ],
    );
  }
}

/// The end of the day: everyone seen, tomorrow at a glance.
class _DoneCard extends StatelessWidget {
  const _DoneCard();

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KindPill(label: ProTodayWords.donePill, palette: PorcelainKind.report.palette(c)),
        const SizedBox(height: 8),
        const Txt.title(ProTodayWords.doneTitle),
        const Txt.sub(ProTodayWords.doneSub, muted: true),
        const SizedBox(height: 16),
        CapsuleButton(
          label: ProTodayWords.tomorrow,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => to(context, 'SCHED'),
        ),
      ],
    );
  }
}

/// The day as beads on a thread, one per token: seen mint, didn't come hollow, in the room ink, waiting in Pro's
/// indigo, to come faint. A screen reader hears the counts.
class _DayBeads extends StatelessWidget {
  const _DayBeads({required this.seen, required this.missed, required this.inRoom, required this.waiting});

  final int seen;
  final int missed;
  final bool inRoom;
  final int waiting;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final beads = <Widget>[];
    for (var i = 0; i < ProDaySample.total; i++) {
      final done = i < seen + missed;
      final isMissed = done && i >= seen;
      final room = !done && inRoom && i == seen + missed;
      final wait = !done && !room && i < seen + missed + (inRoom ? 1 : 0) + waiting;
      beads.add(
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: switch (true) {
              _ when isMissed => const Color(0x00000000),
              _ when done => c.mintDeep,
              _ when room => c.ink,
              _ when wait => p.palette.deep,
              _ => c.dotIdle,
            },
            border: isMissed ? Border.all(color: c.dotIdle, width: 1.6) : null,
          ),
        ),
      );
    }
    return ExcludeSemantics(
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(left: 7, right: 7, child: Container(height: 1.5, color: c.hairlineStrong)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: beads),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- MBRIEF

/// One report waiting for her note before it reaches the patient.
typedef ProReport = ({String patient, String test, String lab, String marked, String clock});

abstract final class BriefWords {
  static const title = 'Your morning brief';
  static const line = '7:30 am, as you chose. 14 patients today, and what changed since each one’s last visit.';
  static const quietLine = '7:30 am, as you chose. 9 patients today.';
  static const worse = 'Anyone worse';
  static const worsePill = 'Worse';
  static const worseLine = 'Said Worse in the next-morning check-in, 7 Dec. Booked today, 11:00.';
  static const reports = 'Reports waiting for your note';
  static const waiting = <ProReport>[
    (
      patient: 'Priya Sharma, 22',
      test: 'Complete blood count',
      lab: 'Sterling Lab',
      marked: '2 values outside the lab’s range',
      clock: 'Goes to Priya in 22 h',
    ),
    (
      patient: 'Rakesh Patel, 58',
      test: 'Urine routine',
      lab: 'Shalby Lab',
      marked: '1 value outside the lab’s range',
      clock: 'Goes to Rakesh in 30 h',
    ),
  ];
  static const releaseRule =
      'Unsigned reports still go to the patient on time, as printed. Sign first to add your note.';
  static const today = 'Since their last visit';
  static const newReport = 'New report';
  static const firstVisit = 'First visit';
  static const worseCheckIn = 'Worse check-in';
  static const doses = 'Doses 13 of 14 days';
  static const newMedicine = 'New medicine, another doctor';
  static const more = '10 more';
  static const moreLine = 'Nothing new since their last visit';
  static const quiet = 'Nothing new since anyone’s last visit';
  static const quietBody = 'No reports waiting and nobody worse. Your day is on Today.';
  static const quietMore = '9 patients';
  static const when = 'When it comes';
  static const times = ['6:30 am', '7:30 am', '8:30 am', 'Only on Today'];
  static const source =
      'Built only from visits, reports, check-ins and doses, each from where it came. It never suggests a diagnosis or a '
      'treatment.';
  static const start = 'Start my day';
}

/// MBRIEF. The morning brief, a sheet over Today at the time she chose.
class ProMorningBrief extends StatefulWidget {
  const ProMorningBrief({super.key, this.quiet = false});

  /// Nothing new for anyone.
  final bool quiet;

  @override
  State<ProMorningBrief> createState() => _ProMorningBriefState();
}

class _ProMorningBriefState extends State<ProMorningBrief> {
  var _time = BriefWords.times[1];

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final warn = RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep);
    Widget chips(List<(String, RolePalette)> list) => Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [for (final (t, pal) in list) KindPill(label: t, palette: pal)],
    );
    ListRow patient(String name, String time, List<(String, RolePalette)> since) => ListRow(
      title: name,
      subtitle: time,
      leading: _Who(name),
      below: chips(since),
      onTap: () => to(context, 'PBRIEF'),
    );
    final report = PorcelainKind.report.palette(c);
    return SheetScreen(
      title: BriefWords.title,
      behind: const ProToday(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub(widget.quiet ? BriefWords.quietLine : BriefWords.line, muted: true),
          if (widget.quiet) ...[
            const SizedBox(height: 16),
            const ProNote(title: BriefWords.quiet, body: BriefWords.quietBody, glyph: RisoGlyph.check),
            Section(
              BriefWords.today,
              child: ListCard(
                children: [
                  ListRow(
                    title: BriefWords.quietMore,
                    subtitle: BriefWords.moreLine,
                    leading: const ProIconCircle(RisoGlyph.patients),
                    onTap: () => to(context, 'PLIST'),
                  ),
                ],
              ),
            ),
          ] else ...[
            Section(
              BriefWords.worse,
              child: ListCard(
                children: [
                  ListRow(
                    title: 'Meera Joshi, 29',
                    subtitle: BriefWords.worseLine,
                    leading: const _Who('Meera Joshi'),
                    below: KindPill(label: BriefWords.worsePill, palette: warn),
                    onTap: () => to(context, 'PBRIEF'),
                  ),
                ],
              ),
            ),
            Section(
              BriefWords.reports,
              child: ListCard(
                children: [
                  for (final r in BriefWords.waiting)
                    ListRow(
                      title: r.patient,
                      subtitle: '${r.test} · ${r.lab} · ${r.marked}',
                      leading: const ProIconCircle(RisoGlyph.tube, kind: PorcelainKind.report),
                      below: _Clock(r.clock),
                      onTap: () => to(context, 'PPAGE'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Txt.label(BriefWords.releaseRule, muted: true),
            Section(
              BriefWords.today,
              child: ListCard(
                children: [
                  patient('Priya Sharma, 22', '10:40', [
                    (BriefWords.newReport, report),
                    (BriefWords.doses, PorcelainKind.later.palette(c)),
                  ]),
                  patient('Ananya Iyer, 34', '10:50', [(BriefWords.firstVisit, PorcelainKind.visit.palette(c))]),
                  patient('Meera Joshi, 29', '11:00', [(BriefWords.worseCheckIn, warn)]),
                  patient('Rakesh Patel, 58', '11:10', [
                    (BriefWords.newReport, report),
                    (BriefWords.newMedicine, PorcelainKind.now.palette(c)),
                  ]),
                  ListRow(
                    title: BriefWords.more,
                    subtitle: BriefWords.moreLine,
                    leading: const ProIconCircle(RisoGlyph.patients),
                    onTap: () => to(context, 'PLIST'),
                  ),
                ],
              ),
            ),
          ],
          Section(
            BriefWords.when,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // one choice: each chip is keyed by the current time, so picking one redraws the rest unpicked
                for (final t in BriefWords.times)
                  PzChip(
                    t,
                    key: ValueKey('$t/$_time'),
                    on: t == _time,
                    palette: p.palette,
                    onTap: () => setState(() => _time = t),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Txt.label(BriefWords.source, muted: true),
          const SizedBox(height: 18),
          CapsuleButton(label: BriefWords.start, large: true, expand: true, onPressed: () => back(context)),
        ],
      ),
    );
  }
}

/// A patient's initials on Pro's indigo.
class _Who extends StatelessWidget {
  const _Who(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final pro = Porcelain.of(context).palette;
    final initials = [for (final w in name.split(' ').take(2)) w[0]].join();
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 40,
        child: DecoratedBox(
          decoration: BoxDecoration(color: pro.fill, shape: BoxShape.circle),
          child: Center(
            child: MediaQuery.withNoTextScaling(
              child: Text(
                initials,
                style: PorcelainText.label.copyWith(color: pro.deep, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A release clock: when an unsigned report reaches the patient.
class _Clock extends StatelessWidget {
  const _Clock(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 26),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RisoIcon(RisoGlyph.clock, size: 16, color: c.muted, printed: false),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: PorcelainText.caption.copyWith(color: c.ink, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- SCHED

/// A token on her schedule: its time, who (null for a free slot), what kind of visit, here, likely to miss.
typedef ProSlot = ({String time, String? name, String visit, bool here, bool likely});

abstract final class SchedWords {
  static const title = 'Today’s schedule';
  static const day = 'Tuesday, 8 December';
  static const summary = '14 booked · 2 free';
  static const hours = 'OPD 10:30 to 1:30 and 5:00 to 8:00';
  static const changeHours = 'Change your hours';
  static const morning = 'Morning';
  static const evening = 'Evening';
  static const here = 'Here';
  static const likely = 'Likely to miss';
  static const free = 'Free';
  static const fill = 'Fill from waitlist';
  static const walkIn = 'Keep it for walk-ins';
  static const walkInOn = 'Open for walk-ins. The desk can give it to someone who walks in.';
  static String offered(int n) => 'Offered to $n. The first yes gets it.';
  static String more(int n, String till) => '$n more till $till';
  static const morningSlots = <ProSlot>[
    (time: '10:40', name: 'Priya Sharma', visit: 'Follow-up', here: true, likely: false),
    (time: '10:50', name: 'Ananya Iyer', visit: 'First visit', here: true, likely: false),
    (time: '11:00', name: 'Meera Joshi', visit: 'Follow-up', here: true, likely: false),
    (time: '11:10', name: 'Rakesh Patel', visit: 'Follow-up', here: false, likely: false),
    (time: '11:20', name: null, visit: '', here: false, likely: false),
    (time: '11:30', name: 'Sunil Verma', visit: 'First visit', here: false, likely: true),
    (time: '11:40', name: 'Nisha Kapoor', visit: 'Follow-up', here: false, likely: false),
  ];
  static const eveningSlots = <ProSlot>[
    (time: '5:00', name: 'Arjun Nair', visit: 'Follow-up', here: false, likely: false),
    (time: '5:10', name: null, visit: '', here: false, likely: false),
    (time: '5:20', name: 'Farida Begum', visit: 'Follow-up', here: false, likely: true),
  ];
  static const likelyTitle = 'Why likely to miss';
  static const likelyWhy =
      'From your own clinic’s history: booked well ahead, a first visit, and visits missed here before. Never shown to '
      'them, and never a number about a person.';
  static const confirm = 'Ask them to confirm';
  static const confirmed = 'Asked. They can confirm or free the slot; you’ll see which here.';
  static String fillTitle(String t) => 'Fill $t from the waitlist';
  static const fillLine = 'Two people booked later today asked for an earlier token if one frees up.';
  static const waitlist = [('Kiran Shah', 'Booked 6:10 pm'), ('Sana Shaikh', 'Booked 7:30 pm')];
  static String offer(String t) => 'Offer $t to both';
  static const fillRule = 'They choose. The first yes gets it and frees their later token. Nobody is double-booked.';
  static const rule = 'Changing your hours never moves anyone already booked.';
}

/// SCHED. Today as a time column: tokens as white cards, free slots dashed, likely to miss in lilac.
class ProSchedule extends StatefulWidget {
  const ProSchedule({super.key, this.offered = false});

  /// The morning's free slot already offered to the waitlist.
  final bool offered;

  @override
  State<ProSchedule> createState() => _ProScheduleState();
}

class _ProScheduleState extends State<ProSchedule> {
  late final _offered = <String>{if (widget.offered) '11:20'};
  final _walkIn = <String>{};
  final _asked = <String>{};

  Future<void> _why(String name) => showPorcelainSheet<void>(
    context,
    title: SchedWords.likelyTitle,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheet) {
        final c = Porcelain.of(context).colors;
        final asked = _asked.contains(name);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Txt.sub(name, bold: true),
            const SizedBox(height: 6),
            Text(SchedWords.likelyWhy, style: PorcelainText.body.copyWith(color: c.muted)),
            const SizedBox(height: 16),
            if (asked)
              Semantics(liveRegion: true, child: TakenPill(label: SchedWords.confirmed))
            else
              CapsuleButton(
                label: SchedWords.confirm,
                expand: true,
                onPressed: () {
                  setState(() => _asked.add(name));
                  setSheet(() {});
                },
              ),
          ],
        );
      },
    ),
  );

  Future<void> _fill(String time) => showPorcelainSheet<void>(
    context,
    title: SchedWords.fillTitle(time),
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(SchedWords.fillLine, style: PorcelainText.body.copyWith(color: c.muted)),
          const SizedBox(height: 12),
          ListCard(
            children: [
              for (final (n, booked) in SchedWords.waitlist)
                ListRow(title: n, subtitle: booked, leading: _Who(n), chevron: false),
            ],
          ),
          const SizedBox(height: 12),
          Txt.label(SchedWords.fillRule, muted: true),
          const SizedBox(height: 16),
          CapsuleButton(
            label: SchedWords.offer(time),
            expand: true,
            onPressed: () {
              setState(() => _offered.add(time));
              Navigator.of(context).maybePop();
            },
          ),
        ],
      );
    },
  );

  Widget _slot(ProSlot s) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final name = s.name;
    final Widget card;
    if (name == null) {
      final offered = _offered.contains(s.time);
      final walkIn = _walkIn.contains(s.time);
      card = DashedBox(
        child: Padding(
          padding: const EdgeInsets.all(PorcelainSpace.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.sub(SchedWords.free, bold: true),
              const SizedBox(height: 8),
              if (offered)
                Row(
                  children: [
                    const LiveDot(),
                    const SizedBox(width: 8),
                    Expanded(child: Txt.label(SchedWords.offered(SchedWords.waitlist.length), muted: true)),
                  ],
                )
              else if (walkIn)
                Txt.label(SchedWords.walkInOn, muted: true)
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CapsuleButton(label: SchedWords.fill, onPressed: () => _fill(s.time)),
                    TextLink(label: SchedWords.walkIn, onPressed: () => setState(() => _walkIn.add(s.time))),
                  ],
                ),
            ],
          ),
        ),
      );
    } else {
      card = PorcelainCard(
        padding: const EdgeInsets.symmetric(horizontal: PorcelainSpace.s4, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Txt.sub(name, bold: true),
            Txt.label(s.visit, muted: true),
            if (s.here || s.likely) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (s.here) KindPill(label: SchedWords.here, palette: p.palette),
                  if (s.likely)
                    Pressable(
                      onTap: () => _why(name),
                      semanticLabel: '${SchedWords.likely}, why',
                      child: KindPill(label: SchedWords.likely, palette: PorcelainKind.later.palette(c)),
                    ),
                ],
              ),
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              // a time stays whole: at large text it shrinks to its column, never "10:4 / 0"
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  s.time,
                  style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          Expanded(child: card),
        ],
      ),
    );
  }

  Widget _column(String title, List<ProSlot> slots, String more) {
    final c = Porcelain.of(context).colors;
    return Section(
      title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in slots) _slot(s),
          Padding(
            padding: const EdgeInsets.only(left: 52),
            child: Text(more, style: PorcelainText.label.copyWith(color: c.muted)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: SchedWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Txt.label(SchedWords.day, muted: true),
          const SizedBox(height: 4),
          const Txt.title(SchedWords.summary),
          const SizedBox(height: 2),
          Text(SchedWords.hours, style: PorcelainText.body.copyWith(color: c.muted)),
          const SizedBox(height: 6),
          TextLink(label: SchedWords.changeHours, onPressed: () => to(context, 'SCHED-hours')),
        ],
      ),
      sections: [
        _column(SchedWords.morning, SchedWords.morningSlots, SchedWords.more(3, '1:30')),
        _column(SchedWords.evening, SchedWords.eveningSlots, SchedWords.more(3, '8:00')),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------- SCHED-hours

/// How a day runs: morning and evening, one of them, or closed.
enum OpdDay {
  both('Morning and evening', '10:30 to 1:30, 5:00 to 8:00'),
  morning('Morning only', '10:30 to 1:30'),
  evening('Evening only', '5:00 to 8:00'),
  closed('Closed', 'No tokens');

  const OpdDay(this.title, this.times);
  final String title;
  final String times;
}

abstract final class HoursWords {
  static const title = 'Your hours';
  static const where = 'OPD at Mehta Clinic';
  static const length = 'Each visit 10 minutes';
  static const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const same = 'Same every weekday';
  static const save = 'Save my hours';
}

/// SCHED-hours. Her week: each day morning and evening, one of them, or closed.
class ProHours extends StatefulWidget {
  const ProHours({super.key});

  @override
  State<ProHours> createState() => _ProHoursState();
}

class _ProHoursState extends State<ProHours> {
  final _week = [OpdDay.both, OpdDay.both, OpdDay.both, OpdDay.both, OpdDay.both, OpdDay.morning, OpdDay.closed];

  Future<void> _pick(int i) => showPorcelainSheet<void>(
    context,
    title: HoursWords.days[i],
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in OpdDay.values) ...[
          ChoiceCapsule(
            label: '${d.title}: ${d.times}',
            selected: _week[i] == d,
            onTap: () {
              setState(() => _week[i] = d);
              Navigator.of(context).maybePop();
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: HoursWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Txt.title(HoursWords.where),
          Text(HoursWords.length, style: PorcelainText.body.copyWith(color: c.muted)),
        ],
      ),
      sections: [
        ListCard(
          children: [
            for (var i = 0; i < 7; i++)
              ListRow(
                title: HoursWords.days[i],
                subtitle: _week[i] == OpdDay.closed ? OpdDay.closed.title : _week[i].times,
                leading: ProIconCircle(_week[i] == OpdDay.closed ? RisoGlyph.moon : RisoGlyph.clock),
                onTap: () => _pick(i),
              ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextLink(
            label: HoursWords.same,
            onPressed: () => setState(() {
              for (var i = 1; i < 5; i++) {
                _week[i] = _week[0];
              }
            }),
          ),
        ),
        Txt.label(SchedWords.rule, muted: true),
      ],
      action: CapsuleButton(label: HoursWords.save, large: true, expand: true, onPressed: () => back(context)),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PLIST

/// Why someone needs her, in the plan's order (PLIST-01).
enum NeedKind { worse, report, review, message }

typedef ProNeed = ({String name, int age, NeedKind kind, String line});
typedef ProPerson = ({String name, int age, String line, String? token});

abstract final class PlistWords {
  static const title = 'Patients';
  static const label = 'Your patients';
  static const search = 'Search your patients';
  static const hint = 'Name or token';
  static String line(int needs, int all) => '$needs need you. $all in all.';
  static const needs = 'Needs you';
  static const everyone = 'Everyone else';
  static const pills = {
    NeedKind.worse: 'Worse',
    NeedKind.report: 'Report',
    NeedKind.review: 'Review due',
    NeedKind.message: 'Message',
  };
  static const needList = <ProNeed>[
    (
      name: 'Meera Joshi',
      age: 29,
      kind: NeedKind.worse,
      line: 'Said Worse in this morning’s check-in, the day after her visit.',
    ),
    (
      name: 'Priya Sharma',
      age: 22,
      kind: NeedKind.report,
      line: 'Blood test in from Sterling Lab: 2 values outside the lab’s range. Goes to her in 22 h.',
    ),
    (
      name: 'Kamla Devi',
      age: 67,
      kind: NeedKind.review,
      line: 'You asked to see her again in 2 weeks. That was 1 December.',
    ),
    (name: 'Rohit Malhotra', age: 41, kind: NeedKind.message, line: 'Asked you a question 2 days ago.'),
  ];
  static const people = <ProPerson>[
    (name: 'Ananya Iyer', age: 34, line: 'Today 10:50 · first visit', token: '15'),
    (name: 'Rakesh Patel', age: 58, line: 'Today 11:10 · last seen 2 Dec', token: '17'),
    (name: 'Sunil Verma', age: 45, line: 'Today 11:30 · first visit', token: '19'),
    (name: 'Nisha Kapoor', age: 31, line: 'Last seen 28 Nov', token: null),
    (name: 'Arjun Nair', age: 38, line: 'Last seen 24 Nov', token: null),
    (name: 'Farida Begum', age: 52, line: 'Last seen 20 Nov', token: null),
    (name: 'Kiran Shah', age: 27, line: 'Last seen 16 Nov', token: null),
    (name: 'Sana Shaikh', age: 24, line: 'Last seen 9 Nov', token: null),
  ];
  static const all = 312;
  static String showing(int n, int of) => 'The most recent $n of $of. Search finds anyone.';
  static String found(int n) => switch (n) {
    0 => 'Search',
    1 => '1 found',
    _ => '$n found',
  };
  static String none(String q) => RegExp(r'^\d+$').hasMatch(q)
      ? 'No token $q today. Try their name.'
      : 'Nobody called “$q”. Try part of their name, or today’s token.';
  static const only = 'Only people who’ve seen you or shared their records with you.';
  static const firstTitle = 'No patients yet';
  static const firstLine = 'Everyone you see shows here, with what needs you first.';
  static const firstGo = 'Set my hours';
}

/// PLIST. Pro's Patients tab: what needs her first, then everyone, with search.
class ProPatients extends StatefulWidget {
  const ProPatients({super.key, this.query = '', this.first = false});

  /// What's typed in the search to start with.
  final String query;

  /// Her first day: nobody yet.
  final bool first;

  @override
  State<ProPatients> createState() => _ProPatientsState();
}

class _ProPatientsState extends State<ProPatients> {
  late final _search = TextEditingController(text: widget.query);
  final _searchKey = GlobalKey();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  RolePalette _palette(NeedKind k, PorcelainColors c) => switch (k) {
    NeedKind.worse => RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep),
    NeedKind.report => PorcelainKind.report.palette(c),
    NeedKind.review => PorcelainKind.later.palette(c),
    NeedKind.message => PorcelainKind.visit.palette(c),
  };

  /// Any case, any part of the name, or today's token (PLIST-02).
  List<ProPerson> _found(String q) {
    final t = q.trim().toLowerCase();
    final everyone = [
      for (final n in PlistWords.needList) (name: n.name, age: n.age, line: n.line, token: null as String?),
      ...PlistWords.people,
    ];
    return [
      for (final p in everyone)
        if (p.name.toLowerCase().split(' ').any((w) => w.startsWith(t)) ||
            p.name.toLowerCase().startsWith(t) ||
            (p.token != null && p.token == t.replaceFirst(RegExp(r'^0+'), '')))
          p,
    ];
  }

  Widget _person(ProPerson p) =>
      ListRow(title: '${p.name}, ${p.age}', subtitle: p.line, leading: _Who(p.name), onTap: () => to(context, 'PPAGE'));

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final q = _search.text.trim();
    final first = widget.first;
    final List<Widget> sections;
    if (first) {
      sections = [
        PorcelainCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ProIconCircle(RisoGlyph.fam),
              const SizedBox(height: 12),
              const Txt.title(PlistWords.firstTitle),
              const SizedBox(height: 4),
              Text(PlistWords.firstLine, style: PorcelainText.body.copyWith(color: c.muted)),
              const SizedBox(height: 16),
              CapsuleButton(label: PlistWords.firstGo, onPressed: () => to(context, 'SCHED-hours')),
            ],
          ),
        ),
        Txt.label(PlistWords.only, muted: true),
      ];
    } else {
      final found = q.isEmpty ? const <ProPerson>[] : _found(q);
      sections = [
        if (q.isEmpty)
          Section(
            PlistWords.needs,
            child: ListCard(
              children: [
                for (final n in PlistWords.needList)
                  ListRow(
                    title: '${n.name}, ${n.age}',
                    subtitle: n.line,
                    leading: _Who(n.name),
                    below: Align(
                      alignment: Alignment.centerLeft,
                      child: KindPill(label: PlistWords.pills[n.kind]!, palette: _palette(n.kind, c)),
                    ),
                    onTap: () => to(context, n.kind == NeedKind.message ? 'INBOX' : 'PPAGE'),
                  ),
              ],
            ),
          ),
        Section(
          q.isEmpty ? PlistWords.everyone : PlistWords.found(found.length),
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
              if (q.isEmpty)
                ListCard(children: [for (final person in PlistWords.people) _person(person)])
              else if (found.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Text(PlistWords.none(q), style: PorcelainText.body.copyWith(color: c.muted)),
                )
              else
                ListCard(children: [for (final person in found) _person(person)]),
              const SizedBox(height: 10),
              Txt.label(
                q.isEmpty
                    ? PlistWords.showing(PlistWords.people.length, PlistWords.all - PlistWords.needList.length)
                    : PlistWords.only,
                muted: true,
              ),
            ],
          ),
        ),
      ];
    }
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
      topRight: Pressable(onTap: () => to(context, 'PROSET'), child: const _Initials()),
      dateLine: Row(
        children: [
          KindPill(label: 'Pro', palette: p.palette),
          const SizedBox(width: 8),
          const Flexible(child: Txt.label(PlistWords.label, muted: true)),
        ],
      ),
      greeting: PlistWords.title,
      rolling: first
          ? null
          : Semantics(
              liveRegion: true,
              child: Text(
                PlistWords.line(PlistWords.needList.length, PlistWords.all),
                style: PorcelainText.body.copyWith(color: c.muted),
              ),
            ),
      sections: sections,
      caughtUp: null,
      bar: PorcelainBar(
        tabs: proTabs,
        current: 1,
        waiting: 1,
        orbLabel: ProTodayWords.orb,
        onTab: (i) => to(context, proTabIds[i]),
        onAsk: () => to(context, 'PAI1'),
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PPAGE

/// How the patient shares with her: for today (checked in), a standing grant, or stopped.
enum PageShare { today, standing, ended }

abstract final class PageWords {
  static String band(PageShare s, String first) => switch (s) {
    PageShare.today => 'Shared for today, until midnight · this look is in $first’s Who looked',
    PageShare.standing => 'Shared with you since 1 October, until $first stops it · this look is in their Who looked',
    PageShare.ended => '$first stopped sharing on 9 December',
  };
  static const card = 'Their card, as they wrote it';
  static const allergy = 'Allergy';
  static const blood = 'Blood group';
  static const timeline = 'What they share';
  static const yours = 'Your visits with them';
  static const notShared =
      'Anything they haven’t chosen to share never shows here: their private space, other doctors’ notes, papers '
      'they keep to themselves.';
  static const ended = 'Your own visits and what you wrote stay. Nothing new shows unless they share again.';
  static const note = 'Add your note';
  static const noteTitle = 'Your note for Priya';
  static const noteLine = 'It goes with the report, exactly as you write it, signed by you.';
  static const noteHint = 'In your words, for Priya';
  static const send = 'Sign and send';
  static const sent = 'Signed at 10:46. Sent with your note.';
  static const brief = 'Open brief';
  static const askBook = 'Ask Kamla to book';
  static const asked = 'Asked. Kamla can book a token on your next day; you’ll see it here.';
  static const source = 'From';
}

typedef ProEvent = ({String date, PorcelainKind kind, String pill, String title, String line, String from});

/// PPAGE. A patient's page: what they share with her, never more; every look in their Who looked.
class ProPatientPage extends StatefulWidget {
  const ProPatientPage({super.key, this.share = PageShare.today});

  final PageShare share;

  @override
  State<ProPatientPage> createState() => _ProPatientPageState();
}

class _ProPatientPageState extends State<ProPatientPage> {
  var _signed = false;
  var _asked = false;

  Future<void> _note() => showPorcelainSheet<void>(
    context,
    title: PageWords.noteTitle,
    builder: (context) {
      final c = Porcelain.of(context).colors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(PageWords.noteLine, style: PorcelainText.body.copyWith(color: c.muted)),
          const SizedBox(height: 12),
          const PzInput(hint: PageWords.noteHint, lines: 3),
          const SizedBox(height: 16),
          CapsuleButton(
            label: PageWords.send,
            expand: true,
            onPressed: () {
              setState(() => _signed = true);
              Navigator.of(context).maybePop();
            },
          ),
        ],
      );
    },
  );

  Widget _event(ProEvent e, {Widget? child}) {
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
              KindPill(label: e.pill, palette: e.kind.palette(c)),
              Txt.label(e.date, muted: true),
            ],
          ),
          const SizedBox(height: 10),
          Txt.sub(e.title, bold: true),
          const SizedBox(height: 2),
          Text(e.line, style: PorcelainText.body.copyWith(color: c.muted)),
          if (child != null) ...[const SizedBox(height: 12), child],
          const SizedBox(height: 10),
          Txt.caption('${PageWords.source} ${e.from}'),
        ],
      ),
    );
  }

  List<Widget> _priya() {
    final report = (
      date: '8 Dec',
      kind: PorcelainKind.report,
      pill: 'Report',
      title: 'Complete blood count',
      line: '2 values outside the lab’s range. Goes to Priya in 22 h, with or without your note.',
      from: 'Sterling Lab, shared by Priya',
    );
    final today = widget.share == PageShare.today;
    return [
      if (today) ...[
        Section(
          PageWords.card,
          child: ListCard(
            children: [
              ListRow(
                title: 'Penicillin',
                subtitle: PageWords.allergy,
                leading: const ProIconCircle(RisoGlyph.allergy),
                chevron: false,
              ),
              ListRow(
                title: 'B+',
                subtitle: PageWords.blood,
                leading: const ProIconCircle(RisoGlyph.drop),
                chevron: false,
              ),
            ],
          ),
        ),
        Section(
          PageWords.timeline,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _event(
                report,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LabValue('Haemoglobin', '10.9 g/dL', range: '12.0–15.5', mark: 'L'),
                    const LabValue('Ferritin', '9 ng/mL', range: '15–150', mark: 'L'),
                    const LabValue('Platelets', '2.4 lakh/µL', range: '1.5–4.1'),
                    const SizedBox(height: 4),
                    if (_signed)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Semantics(liveRegion: true, child: TakenPill(label: PageWords.sent)),
                      )
                    else
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CapsuleButton(label: PageWords.note, onPressed: _note),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _event(
                (
                  date: '25 Nov – 8 Dec',
                  kind: PorcelainKind.now,
                  pill: 'Doses',
                  title: '13 of 14 days, as she marked them',
                  line: 'Morning and night, as Dr Rao wrote them. One late, one not marked.',
                  from: 'her medicines, marked by Priya',
                ),
                child: const DoseGrid([
                  ('Morning', [1, 1, 1, 2, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1]),
                  ('Night', [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]),
                ]),
              ),
              const SizedBox(height: 12),
              _event((
                date: '19 Nov',
                kind: PorcelainKind.later,
                pill: 'Check-in',
                title: 'The next morning: Better',
                line: 'Your question after her visit, answered once.',
                from: 'her check-in',
              )),
            ],
          ),
        ),
      ],
      Section(
        PageWords.yours,
        child: _event((
          date: '18 Nov',
          kind: PorcelainKind.visit,
          pill: 'Visit',
          title: 'Follow-up, token 9',
          line: 'Your plan: ORS for 3 days, a blood test, see again in 3 weeks.',
          from: 'your pad, signed by you',
        )),
      ),
    ];
  }

  List<Widget> _kamla() => [
    Section(
      PageWords.timeline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _event(
            (
              date: '1 Dec',
              kind: PorcelainKind.later,
              pill: 'Review due',
              title: 'You asked to see her again in 2 weeks',
              line: 'That was 1 December. She hasn’t booked yet.',
              from: 'your pad, 17 Nov',
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: _asked
                  ? Semantics(liveRegion: true, child: TakenPill(label: PageWords.asked))
                  : CapsuleButton(label: PageWords.askBook, onPressed: () => setState(() => _asked = true)),
            ),
          ),
          const SizedBox(height: 12),
          _event(
            (
              date: '1–7 Dec',
              kind: PorcelainKind.report,
              pill: 'Readings',
              title: 'Blood pressure, as she typed it',
              line: 'Seven mornings, before breakfast.',
              from: 'her readings, typed by Kamla',
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabValue('7 Dec, morning', '146/90'),
                LabValue('4 Dec, morning', '138/86'),
                LabValue('1 Dec, morning', '142/88'),
              ],
            ),
          ),
        ],
      ),
    ),
    Section(
      PageWords.yours,
      child: _event((
        date: '17 Nov',
        kind: PorcelainKind.visit,
        pill: 'Visit',
        title: 'Follow-up, token 4',
        line: 'Your plan: see again in 2 weeks, readings each morning.',
        from: 'your pad, signed by you',
      )),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final share = widget.share;
    final kamla = share == PageShare.standing;
    final name = kamla ? 'Kamla Devi' : 'Priya Sharma';
    final first = name.split(' ').first;
    return DetailScaffold(
      title: name,
      onBack: () => back(context),
      band: Container(
        width: double.infinity,
        color: c.stack1,
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, MediaQuery.paddingOf(context).top + 6, PorcelainSpace.s5, 8),
        child: Txt.label(PageWords.band(share, first), color: c.ink, bold: true),
      ),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Who(name),
              const SizedBox(width: 12),
              Expanded(
                child: Txt.sub(
                  kamla ? '67 · your patient since August' : '22 · your patient since 18 November',
                  muted: true,
                ),
              ),
            ],
          ),
          if (share == PageShare.today) ...[
            const SizedBox(height: 14),
            CapsuleButton(label: PageWords.brief, onPressed: () => to(context, 'PBRIEF')),
          ],
          if (share == PageShare.ended) ...[
            const SizedBox(height: 12),
            Text(PageWords.ended, style: PorcelainText.body.copyWith(color: c.muted)),
          ],
        ],
      ),
      sections: [...kamla ? _kamla() : _priya(), Txt.label(PageWords.notShared, muted: true)],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- PBRIEF

/// Whose brief: a follow-up (Priya), a first visit (Ananya), or someone who hasn't shared their card today (Rakesh).
enum BriefWho { follow, first, unshared }

/// One line of the brief and where it came from (a screen to open it).
typedef BriefLine = ({String text, String source, String opens});

abstract final class PbriefWords {
  static const read = 'Read in 20 seconds';
  static String allergy(String a) => 'Allergy: $a · from their card, shared for today';
  static const noCard = 'Card not shared today. No allergy shown is not “no allergies”: ask them.';
  static const lines = 'Since their last visit';
  static const firstLines = 'What they told you';
  static const asked = 'Before the visit, they answered';
  static const askedLine = 'Questions from your approved list. Their answers, as they gave them.';
  static const doses = 'Two weeks of doses';
  static const nothingBefore = 'First visit: nothing before today with you.';
  static const rule =
      'Written only from their words, the records shared today and their doses. Each line says where it’s from. It '
      'never names a condition.';
  static const callIn = 'Call in';
  static const page = 'Their page';
  static const notHere = 'Not here yet';
}

class _BriefData {
  const _BriefData({
    required this.name,
    required this.age,
    required this.meta,
    required this.allergy,
    required this.lines,
    required this.answers,
    required this.doses,
    required this.here,
  });

  final String name;
  final int age;
  final String meta;
  final String? allergy;
  final List<BriefLine> lines;
  final List<(String, String)> answers;
  final List<(String, List<int>)>? doses;
  final bool here;
}

const _briefs = {
  BriefWho.follow: _BriefData(
    name: 'Priya Sharma',
    age: 22,
    meta: 'Token 14 · 10:40 · follow-up from 18 Nov · checked in 10:31',
    allergy: 'Penicillin',
    lines: [
      (
        text: 'Came in because: “Still tired most afternoons, and dizzy when I stand up fast.”',
        source: 'Her words',
        opens: 'PPAGE',
      ),
      (
        text: 'Blood test, 8 Dec: 2 values outside the lab’s range, both marked L by the lab.',
        source: 'Sterling Lab',
        opens: 'PPAGE',
      ),
      (text: 'Doses taken 13 of 14 days; one morning not marked.', source: 'Her doses', opens: 'PPAGE'),
      (text: 'The morning after 18 Nov, she said Better.', source: 'Her check-in', opens: 'PPAGE'),
      (
        text: 'Your plan, 18 Nov: ORS for 3 days, a blood test, see again in 3 weeks.',
        source: 'Your pad',
        opens: 'P25',
      ),
    ],
    answers: [
      ('Since when?', 'About 3 weeks'),
      ('When is it worse?', 'Afternoons'),
      ('Any new medicine since your last visit?', 'Yes, from Dr Rao on 25 Nov. Shared.'),
    ],
    doses: [
      ('Morning', [1, 1, 1, 2, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1]),
      ('Night', [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]),
    ],
    here: true,
  ),
  BriefWho.first: _BriefData(
    name: 'Ananya Iyer',
    age: 34,
    meta: 'Token 15 · 10:50 · first visit · checked in 10:38',
    allergy: 'Sulfa',
    lines: [
      (
        text: 'Came in because: “A rash on both arms for 5 days. It itches more at night.”',
        source: 'Her words',
        opens: 'PPAGE',
      ),
      (text: 'Her card, shared for today: one allergy, nothing else.', source: 'Her card', opens: 'PPAGE'),
    ],
    answers: [
      ('Since when?', '5 days'),
      ('Taken anything for it?', 'A cream from the chemist. She has the tube with her.'),
    ],
    doses: null,
    here: true,
  ),
  BriefWho.unshared: _BriefData(
    name: 'Rakesh Patel',
    age: 58,
    meta: 'Token 17 · 11:10 · follow-up from 2 Dec · not checked in yet',
    allergy: null,
    lines: [
      (
        text: 'A report in: urine routine, 1 value outside the lab’s range, marked H by the lab.',
        source: 'Shalby Lab',
        opens: 'PPAGE',
      ),
      (
        text: 'A new medicine from another doctor, 5 Dec, shared with you.',
        source: 'Dr Shah’s prescription',
        opens: 'PPAGE',
      ),
      (text: 'Your plan, 2 Dec: a urine test, see again in a week.', source: 'Your pad', opens: 'P25'),
    ],
    answers: [],
    doses: null,
    here: false,
  ),
};

/// PBRIEF. The brief, read in 20 seconds before each patient: every line with where it came from.
class ProBrief extends StatelessWidget {
  const ProBrief({super.key, this.who = BriefWho.follow});

  final BriefWho who;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final b = _briefs[who]!;
    final allergy = b.allergy;
    final doses = b.doses;
    return SheetScreen(
      title: '${b.name}, ${b.age}',
      behind: const ProToday(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.label(b.meta, muted: true),
          const SizedBox(height: 12),
          _AllergyBand(allergy),
          const SizedBox(height: 18),
          // the heading and the reading time share a line only while both fit (never "Sin / ce" at 200%)
          Wrap(
            spacing: 12,
            runSpacing: 2,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Txt.sub(who == BriefWho.first ? PbriefWords.firstLines : PbriefWords.lines, bold: true),
              Txt.label(PbriefWords.read, muted: true),
            ],
          ),
          const SizedBox(height: 8),
          for (final l in b.lines) _BriefLine(l),
          if (who == BriefWho.first) ...[const SizedBox(height: 4), Txt.label(PbriefWords.nothingBefore, muted: true)],
          if (b.answers.isNotEmpty) ...[
            const SizedBox(height: 18),
            Txt.sub(PbriefWords.asked, bold: true),
            const SizedBox(height: 2),
            Txt.label(PbriefWords.askedLine, muted: true),
            const SizedBox(height: 8),
            PorcelainCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var k = 0; k < b.answers.length; k++) ...[
                    if (k > 0)
                      Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                    Txt.label(b.answers[k].$1, muted: true),
                    const SizedBox(height: 2),
                    Txt.sub(b.answers[k].$2),
                  ],
                ],
              ),
            ),
          ],
          if (doses != null) ...[
            const SizedBox(height: 18),
            Txt.sub(PbriefWords.doses, bold: true),
            const SizedBox(height: 10),
            DoseGrid(doses),
          ],
          const SizedBox(height: 16),
          Txt.caption(PbriefWords.rule),
          const SizedBox(height: 16),
          if (b.here)
            CapsuleButton(
              label: PbriefWords.callIn,
              large: true,
              expand: true,
              onPressed: () => to(context, 'P5-called'),
            )
          else
            Center(child: Txt.label(PbriefWords.notHere, muted: true)),
          const SizedBox(height: 4),
          Center(
            child: TextLink(label: PbriefWords.page, onPressed: () => to(context, 'PPAGE')),
          ),
        ],
      ),
    );
  }
}

/// The allergy band: only from a card shared for today; not shared is said as not shared, never as none (PBRIEF-02).
class _AllergyBand extends StatelessWidget {
  const _AllergyBand(this.allergy);

  final String? allergy;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final a = allergy;
    final ink = a == null ? c.ink : c.warningDeep;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: a == null ? c.stack1 : c.warning,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RisoIcon(RisoGlyph.allergy, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(child: Txt.label(a == null ? PbriefWords.noCard : PbriefWords.allergy(a), color: ink, bold: true)),
        ],
      ),
    );
  }
}

/// One line of a brief with its source as a capsule; tapped, it opens where it came from (PBRIEF-01).
class _BriefLine extends StatelessWidget {
  const _BriefLine(this.line);

  final BriefLine line;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Pressable(
      onTap: () => to(context, line.opens),
      semanticLabel: '${line.text} From ${line.source}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line.text, style: PorcelainText.body.copyWith(color: c.ink)),
            const SizedBox(height: 6),
            KindPill(
              label: line.source,
              palette: RolePalette(fill: c.stack1, deep: c.ink, print: c.ink),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------- ROOM, SCRIBE-P

enum RoomTab { brief, scribe, pad }

/// The scribe: listening (with their yes), waiting for their yes, or they said no.
enum Scribe { on, waiting, no }

/// One drafted line: the part of the note, who said it, and the words.
typedef ScribeLine = ({String part, bool hers, String words});

abstract final class RoomWords {
  static const since = 'In the room since 10:42';
  static const tabs = {RoomTab.brief: 'Brief', RoomTab.scribe: 'Scribe', RoomTab.pad: 'Pad'};
  static const listening = 'Listening, with Priya’s yes';
  static const pause = 'Pause';
  static const paused = 'Paused. Nothing is heard until you go on.';
  static const goOn = 'Go on';
  static const waiting = 'Waiting for Priya’s yes';
  static const waitingLine =
      'Asked on her phone at 10:42. The scribe starts only if she says yes; your pad works as always.';
  static const no = 'Priya said no to the scribe';
  static const noLine = 'Nothing is heard or kept. Write on the pad as always.';
  static const keep = 'Keep';
  static const kept = 'Kept';
  static const priyaSaid = 'Priya said';
  static const youSaid = 'You said';
  static const rule =
      'It writes down your words and hers, nothing else. It never adds a diagnosis, a test or a dose. The audio is '
      'deleted when you sign.';
  static const draft = <ScribeLine>[
    (
      part: 'What brings her',
      hers: true,
      words: 'Tired most afternoons for about three weeks, dizzy when I stand up fast.',
    ),
    (part: 'History', hers: true, words: 'Eating less breakfast since my exams started.'),
    (part: 'Examination', hers: false, words: 'Looks pale. Pulse 92, regular. Blood pressure 104 over 66, sitting.'),
    (part: 'Assessment', hers: false, words: 'Her blood test fits what she describes.'),
    (part: 'Plan', hers: false, words: 'Keep taking what Dr Rao started. Blood test again in six weeks.'),
  ];
  static const fromScribe = 'From what you said';
  static const padLines = 'On the pad';
  static const unchecked = 'Not checked';
  static const checkedPill = 'Checked';
  static const openPad = 'Open the pad';
  static const sign = 'Review and sign';
  static String toCheck(int n) => n == 1 ? '1 line to check before you sign' : '$n lines to check before you sign';
  static const check = 'Check it';
}

typedef PadLine = ({String text, String from, bool scribe});

const _padLines = <PadLine>[
  (text: 'Dr Rao’s prescription of 25 Nov, kept as written', from: 'From what you said', scribe: true),
  (text: 'Complete blood count, in 6 weeks', from: 'Written by you', scribe: false),
  (text: 'See again in 6 weeks', from: 'Written by you', scribe: false),
];

/// The scribe's mark: a small indigo dot with rings going out while it listens; still with reduced motion.
class _Listening extends StatefulWidget {
  const _Listening({required this.on});

  final bool on;

  @override
  State<_Listening> createState() => _ListeningState();
}

class _ListeningState extends State<_Listening> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Listening old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final go = widget.on && porcelainMotion(context);
    if (go && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!go && _loop.isAnimating) {
      _loop.stop();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pro = Porcelain.of(context).palette;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: 28,
          child: CustomPaint(painter: _RingsPainter(pro.deep, _loop, moving: _loop.isAnimating)),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.colour, this.loop, {required this.moving}) : super(repaint: loop);

  final Color colour;
  final Animation<double> loop;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(o, r * .32, Paint()..color = colour);
    for (final phase in const [0.0, .5]) {
      final t = moving ? (loop.value + phase) % 1 : phase + .25;
      canvas.drawCircle(
        o,
        r * (.4 + .6 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = colour.withValues(alpha: (1 - t) * .7),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.colour != colour || old.moving != moving;
}

/// ROOM (and SCRIBE-P inside it). The brief, the scribe and the pad: tabs on a phone, side by side on a tablet.
class ProRoom extends StatefulWidget {
  const ProRoom({super.key, this.tab = RoomTab.brief, this.scribe = Scribe.on});

  final RoomTab tab;
  final Scribe scribe;

  @override
  State<ProRoom> createState() => _ProRoomState();
}

class _ProRoomState extends State<ProRoom> {
  late var _tab = widget.tab;
  var _paused = false;
  final _kept = <int>{0, 1};
  final _checked = <int>{1, 2};

  Widget _card(Widget child) => PorcelainCard(child: child);

  Widget _brief() {
    final b = _briefs[BriefWho.follow]!;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_AllergyBand(b.allergy), const SizedBox(height: 12), for (final l in b.lines) _BriefLine(l)],
      ),
    );
  }

  Widget _scribe() {
    final c = Porcelain.of(context).colors;
    final sc = widget.scribe;
    if (sc != Scribe.on) {
      final waiting = sc == Scribe.waiting;
      return _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (waiting) ...[const LiveDot(), const SizedBox(width: 10)],
                Expanded(child: Txt.sub(waiting ? RoomWords.waiting : RoomWords.no, bold: true)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              waiting ? RoomWords.waitingLine : RoomWords.noLine,
              style: PorcelainText.body.copyWith(color: c.muted),
            ),
          ],
        ),
      );
    }
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Listening(on: !_paused),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Txt.sub(_paused ? RoomWords.paused : RoomWords.listening, bold: true),
                    ),
                    TextLink(
                      label: _paused ? RoomWords.goOn : RoomWords.pause,
                      onPressed: () => setState(() => _paused = !_paused),
                    ),
                  ],
                ),
              ),
            ],
          ),
          for (var i = 0; i < RoomWords.draft.length; i++) ...[
            Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Txt.label(RoomWords.draft[i].part, bold: true),
                Txt.label(RoomWords.draft[i].hers ? RoomWords.priyaSaid : RoomWords.youSaid, muted: true),
              ],
            ),
            const SizedBox(height: 4),
            // muted until she keeps it
            Text(
              RoomWords.draft[i].words,
              style: PorcelainText.body.copyWith(color: _kept.contains(i) ? c.ink : c.muted),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: _kept.contains(i)
                  ? KindPill(label: RoomWords.kept, palette: PorcelainKind.report.palette(c))
                  : CapsuleButton(
                      label: RoomWords.keep,
                      tone: CapsuleTone.white,
                      onPressed: () => setState(() => _kept.add(i)),
                    ),
            ),
          ],
          const SizedBox(height: 14),
          Txt.caption(RoomWords.rule),
        ],
      ),
    );
  }

  Widget _pad() {
    final c = Porcelain.of(context).colors;
    final warn = RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep);
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Txt.sub(RoomWords.padLines, bold: true),
          for (var i = 0; i < _padLines.length; i++) ...[
            Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
            Txt.sub(_padLines[i].text),
            const SizedBox(height: 2),
            Txt.label(_padLines[i].from, muted: true),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_checked.contains(i))
                  KindPill(label: RoomWords.checkedPill, palette: PorcelainKind.report.palette(c))
                else ...[
                  KindPill(label: RoomWords.unchecked, palette: warn),
                  CapsuleButton(
                    label: RoomWords.check,
                    tone: CapsuleTone.white,
                    onPressed: () => setState(() => _checked.add(i)),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink(label: RoomWords.openPad, onPressed: () => to(context, 'P12')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final left = _padLines.length - _checked.length;
    return DetailScaffold(
      title: 'Priya Sharma, 22',
      onBack: () => back(context),
      hero: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NowDot(),
              SizedBox(width: 10),
              Flexible(child: Txt.sub(RoomWords.since)),
            ],
          ),
          KindPill(label: 'Token 14', palette: p.palette),
        ],
      ),
      sections: [
        LayoutBuilder(
          builder: (context, box) {
            // a tablet or a desktop: all three side by side (ROOM-01)
            if (box.maxWidth >= 840) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (t, w) in [
                    (RoomTab.brief, _brief()),
                    (RoomTab.scribe, _scribe()),
                    (RoomTab.pad, _pad()),
                  ]) ...[
                    if (t != RoomTab.brief) const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [Txt.sub(RoomWords.tabs[t]!, bold: true), const SizedBox(height: 10), w],
                      ),
                    ),
                  ],
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedCapsule<RoomTab>(
                  options: [for (final t in RoomTab.values) (t, RoomWords.tabs[t]!)],
                  selected: _tab,
                  onChanged: (t) => setState(() => _tab = t),
                ),
                const SizedBox(height: 16),
                switch (_tab) {
                  RoomTab.brief => _brief(),
                  RoomTab.scribe => _scribe(),
                  RoomTab.pad => _pad(),
                },
              ],
            );
          },
        ),
      ],
      // a phone's width on a tablet too: one button, never a bar across the screen
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (left > 0) ...[
            Center(child: Txt.label(RoomWords.toCheck(left), color: c.warningDeep, bold: true)),
            const SizedBox(height: 8),
          ],
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: CapsuleButton(
                label: RoomWords.sign,
                large: true,
                expand: true,
                onPressed: left > 0 ? null : () => to(context, 'SIGN'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- SIGN

abstract final class SignWords {
  static const title = 'Review and sign';
  static const who = 'Priya Sharma, 22 · token 14 · 8 December';
  static const drafted = 'Drafted from what you said. Change anything before you sign.';
  static const note = 'The note';
  static const lines = 'The prescription';
  static const edit = 'Change';
  static const changed = 'Changed by you';
  static const save = 'Save';
  static const sign = 'Sign';
  static const howTitle = 'How you sign';
  static const esign = 'Aadhaar eSign';
  static const esignLine = 'A legal digital signature with your Aadhaar. Switches on soon.';
  static const cert = 'Your signing certificate';
  static const certLine = 'If you already have one. Switches on soon.';
  static const seal = 'Sign with my seal';
  static const sealLine = 'Until eSign switches on, your ApneDoctors seal signs, as it does today.';
  static const signedTitle = 'Signed';
  static const by = 'Signed by Dr Anjali Mehta';
  static const council = 'Gujarat Medical Council · G-24518';
  static const at = '10:51 am, 8 December 2026 · with your ApneDoctors seal';
  static const sent = 'Sent to Priya. Her pharmacy and lab get it when she chooses one.';
  static const audio = 'The scribe’s audio is deleted.';
  static const today = 'Back to Today';
}

/// SIGN. The note and the lines drafted from what she said; she changes anything, then signs.
class ProSign extends StatefulWidget {
  const ProSign({super.key, this.signed = false});

  final bool signed;

  @override
  State<ProSign> createState() => _ProSignState();
}

class _ProSignState extends State<ProSign> with SingleTickerProviderStateMixin {
  late var _signed = widget.signed;
  late final _note = [for (final l in RoomWords.draft) l.words];
  final _changed = <int>{};
  late final _stamp = AnimationController(vsync: this, duration: PorcelainTimes.glide, value: widget.signed ? 1 : 0);

  @override
  void dispose() {
    _stamp.dispose();
    super.dispose();
  }

  Future<void> _edit(int i) => showPorcelainSheet<void>(
    context,
    title: RoomWords.draft[i].part,
    builder: (context) => _EditPart(
      text: _note[i],
      onSave: (t) {
        if (t.isNotEmpty && t != _note[i]) {
          setState(() {
            _note[i] = t;
            _changed.add(i);
          });
        }
      },
    ),
  );

  Future<void> _how() => showPorcelainSheet<void>(
    context,
    title: SignWords.howTitle,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SoonCard(title: SignWords.esign, line: SignWords.esignLine),
        const SizedBox(height: 10),
        const SoonCard(title: SignWords.cert, line: SignWords.certLine),
        const SizedBox(height: 16),
        Txt.label(SignWords.sealLine, muted: true),
        const SizedBox(height: 12),
        CapsuleButton(
          label: SignWords.seal,
          expand: true,
          onPressed: () {
            Navigator.of(context).maybePop();
            setState(() => _signed = true);
            if (porcelainMotion(context)) {
              _stamp.forward(from: 0);
            } else {
              _stamp.value = 1;
            }
          },
        ),
      ],
    ),
  );

  Widget _seal() {
    final pro = Porcelain.of(context).palette;
    // stamps once: down from a little larger, landing in place
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _stamp,
        builder: (context, child) {
          final t = Curves.easeOutBack.transform(_stamp.value.clamp(0, 1));
          return Opacity(
            opacity: _stamp.value.clamp(0, 1),
            child: Transform.scale(scale: 1.35 - .35 * t, child: child),
          );
        },
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: pro.fill,
            border: Border.all(color: pro.deep, width: 3),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AMark(size: 30),
                const SizedBox(height: 2),
                MediaQuery.withNoTextScaling(
                  child: Text(
                    'SIGNED',
                    style: PorcelainText.label.copyWith(
                      color: pro.deep,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    if (_signed) {
      return DetailScaffold(
        title: SignWords.signedTitle,
        onBack: () => back(context),
        hero: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _seal(),
            const SizedBox(height: 16),
            const Txt.title(SignWords.by),
            const SizedBox(height: 2),
            Txt.sub(SignWords.council, muted: true),
            Txt.label(SignWords.at, muted: true),
          ],
        ),
        sections: [
          Semantics(
            liveRegion: true,
            child: ListCard(
              children: [
                ListRow(title: SignWords.sent, leading: const ProIconCircle(RisoGlyph.chat), chevron: false),
                ListRow(title: SignWords.audio, leading: const ProIconCircle(RisoGlyph.lock), chevron: false),
              ],
            ),
          ),
        ],
        action: CapsuleButton(label: SignWords.today, large: true, expand: true, onPressed: () => to(context, 'P5')),
      );
    }
    return DetailScaffold(
      title: SignWords.title,
      onBack: () => back(context),
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Txt.sub(SignWords.who, bold: true),
          const SizedBox(height: 4),
          Text(SignWords.drafted, style: PorcelainText.body.copyWith(color: c.muted)),
        ],
      ),
      sections: [
        Section(
          SignWords.note,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _note.length; i++) ...[
                  if (i > 0) Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Txt.label(RoomWords.draft[i].part, bold: true),
                      if (_changed.contains(i)) Txt.label(SignWords.changed, muted: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(_note[i], style: PorcelainText.body.copyWith(color: c.ink)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextLink(label: SignWords.edit, onPressed: () => _edit(i)),
                  ),
                ],
              ],
            ),
          ),
        ),
        Section(
          SignWords.lines,
          child: ListCard(
            children: [
              for (final l in _padLines)
                ListRow(
                  title: l.text,
                  subtitle: l.from,
                  chevron: false,
                  below: Align(
                    alignment: Alignment.centerLeft,
                    child: KindPill(label: RoomWords.checkedPill, palette: PorcelainKind.report.palette(c)),
                  ),
                ),
            ],
          ),
        ),
      ],
      action: CapsuleButton(label: SignWords.sign, large: true, expand: true, onPressed: _how),
    );
  }
}

/// One part of the note in a sheet: its words to change. The sheet owns its field, so nothing is thrown away while the
/// sheet is still sliding out (the monkey found that).
class _EditPart extends StatefulWidget {
  const _EditPart({required this.text, required this.onSave});

  final String text;
  final ValueChanged<String> onSave;

  @override
  State<_EditPart> createState() => _EditPartState();
}

class _EditPartState extends State<_EditPart> {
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
      PzInput(controller: _field, lines: 3),
      const SizedBox(height: 16),
      CapsuleButton(
        label: SignWords.save,
        expand: true,
        onPressed: () {
          widget.onSave(_field.text.trim());
          Navigator.of(context).maybePop();
        },
      ),
    ],
  );
}

// ------------------------------------------------------------------------------------------------------------- PVIDEO

abstract final class VideoWords {
  static const who = 'Ritu Verma · 4:12';
  static const kind = 'Video visit · token 21';
  static const confirm = 'Confirm who this is';
  static const confirmLine =
      'Before anything clinical, the telemedicine guidelines ask you to check who you’re speaking with.';
  static const name = 'Name on the booking';
  static const age = 'Age';
  static const bookedBy = 'Booked by';
  static const yes = 'Yes, it’s Ritu';
  static const someoneElse = 'It’s someone else';
  static const elseLine =
      'Ask who you’re speaking with. Go on only if it’s Ritu, or Ritu is there and says yes on camera; otherwise end the '
      'call.';
  static const speaker = 'Ritu';
  static const caption = '“It started on Sunday, after the wedding food. Since then, six or seven times a day.”';
  static const captionsOn = 'Captions and the scribe, with Ritu’s yes';
  static const mute = 'Mute';
  static const camera = 'Camera';
  static const pad = 'The pad';
  static const end = 'End the call';
  static const padTitle = 'The pad, for a video visit';
  static const padLine = 'For video, the pad follows the telemedicine guidelines’ lists of what may be prescribed.';
  static const allowed = 'ORS, 1 sachet after each loose stool, for 3 days';
  static const allowedFrom = 'Written by you';
  static const prohibited = 'Alprazolam 0.25 mg';
  static const notAllowed = 'Not allowed by video';
  static const notAllowedLine = 'On the guidelines’ prohibited list. If you decide on it, prescribe it in person.';
  static const remove = 'Take it off';
  static const removed = 'Taken off the pad.';
  static const askIn = 'Ask Ritu to come in';
  static const asked = 'Asked. Ritu can book a token at your clinic.';
  static const rule = 'Lists from the Telemedicine Practice Guidelines (2020). The pad never suggests a medicine.';
}

/// PVIDEO. The video call in VCALL's look: confirm who this is first, then captions and the scribe with their yes.
class ProVideo extends StatefulWidget {
  const ProVideo({super.key, this.confirmed = false});

  final bool confirmed;

  @override
  State<ProVideo> createState() => _ProVideoState();
}

class _ProVideoState extends State<ProVideo> {
  late var _confirmed = widget.confirmed;
  var _else = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    Widget control(RisoGlyph g, String label, VoidCallback onTap, {bool end = false}) => Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(shape: BoxShape.circle, color: end ? c.sos : c.card),
        child: Center(child: RisoIcon(g, size: 24, color: end ? c.inkOn : c.ink)),
      ),
    );
    final Widget bottom;
    if (!_confirmed) {
      bottom = PorcelainCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Txt.title(VideoWords.confirm),
            const SizedBox(height: 4),
            Text(VideoWords.confirmLine, style: PorcelainText.body.copyWith(color: c.muted)),
            const SizedBox(height: 12),
            for (final (k, v) in const [
              (VideoWords.name, 'Ritu Verma'),
              (VideoWords.age, '31, born March 1995'),
              (VideoWords.bookedBy, 'Ritu, from her own phone'),
            ]) ...[Txt.label(k, muted: true), Txt.sub(v, bold: true), const SizedBox(height: 8)],
            if (_else) ...[
              Semantics(
                liveRegion: true,
                child: Text(VideoWords.elseLine, style: PorcelainText.body.copyWith(color: c.warningDeep)),
              ),
              const SizedBox(height: 10),
            ],
            CapsuleButton(label: VideoWords.yes, expand: true, onPressed: () => setState(() => _confirmed = true)),
            if (!_else)
              Center(
                child: TextLink(label: VideoWords.someoneElse, onPressed: () => setState(() => _else = true)),
              ),
          ],
        ),
      );
    } else {
      bottom = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _Listening(on: true),
                    const SizedBox(width: 8),
                    Expanded(child: Txt.label(VideoWords.captionsOn, muted: true)),
                  ],
                ),
                const SizedBox(height: 8),
                Txt.label(VideoWords.speaker, bold: true),
                const Txt.sub(VideoWords.caption),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              control(RisoGlyph.mic, VideoWords.mute, () {}),
              control(RisoGlyph.camera, VideoWords.camera, () {}),
              control(RisoGlyph.records, VideoWords.pad, () => to(context, 'PVIDEO-pad')),
              control(RisoGlyph.close, VideoWords.end, () => back(context), end: true),
            ],
          ),
        ],
      );
    }
    // a call is dark at every hour (the ink colour turns light at night)
    final night = Porcelain.of(context).night;
    final ground = night ? c.surface : c.ink;
    final onGround = night ? c.ink : c.inkOn;
    return ColoredBox(
      color: ground,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, mq.padding.top + 16, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub(VideoWords.who, color: onGround, bold: true),
                      Txt.label(VideoWords.kind, color: onGround),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 96,
                  height: 128,
                  decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
                  child: const Center(child: _Initials()),
                ),
              ],
            ),
          ),
          // below the header: the caller in the middle, the card and controls at the foot, never over the name
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  const Center(child: Initial('Ritu', kind: PorcelainKind.visit, size: 140)),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: mq.padding.bottom + 24,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: math.max(0, box.maxHeight - mq.padding.bottom - 24)),
                      // the confirm card opens at its title; the call keeps the captions by the controls
                      child: SingleChildScrollView(reverse: _confirmed, child: bottom),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// PVIDEO-pad. The pad over the call: what may be prescribed by video, and what may not.
class ProVideoPad extends StatefulWidget {
  const ProVideoPad({super.key});

  @override
  State<ProVideoPad> createState() => _ProVideoPadState();
}

class _ProVideoPadState extends State<ProVideoPad> {
  var _removed = false;
  var _asked = false;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final grey = RolePalette(fill: c.stack1, deep: c.muted, print: c.muted);
    return SheetScreen(
      title: VideoWords.padTitle,
      behind: const ProVideo(confirmed: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(VideoWords.padLine, style: PorcelainText.body.copyWith(color: c.muted)),
          const SizedBox(height: 12),
          ListCard(
            children: [
              ListRow(
                title: VideoWords.allowed,
                subtitle: VideoWords.allowedFrom,
                chevron: false,
                below: Align(
                  alignment: Alignment.centerLeft,
                  child: KindPill(label: RoomWords.checkedPill, palette: PorcelainKind.report.palette(c)),
                ),
              ),
              if (_removed)
                ListRow(title: VideoWords.removed, chevron: false)
              else
                // a grey row: it can't be signed by video
                ColoredBox(
                  color: c.stack1,
                  child: ListRow(
                    title: VideoWords.prohibited,
                    subtitle: VideoWords.notAllowedLine,
                    chevron: false,
                    below: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        KindPill(label: VideoWords.notAllowed, palette: grey),
                        TextLink(label: VideoWords.remove, onPressed: () => setState(() => _removed = true)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_asked)
            Semantics(liveRegion: true, child: TakenPill(label: VideoWords.asked))
          else
            CapsuleButton(
              label: VideoWords.askIn,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => setState(() => _asked = true),
            ),
          const SizedBox(height: 12),
          Txt.caption(VideoWords.rule),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- INBOX

typedef ProMessage = ({String name, int age, String when, String words, String draft});

abstract final class InboxWords {
  static const title = 'Inbox';
  static String line(int flags, int drafts) {
    final d = switch (drafts) {
      0 => 'Every message answered.',
      1 => '1 reply drafted for you.',
      _ => '$drafts replies drafted for you.',
    };
    return flags == 0 ? d : '${flags == 1 ? '1 red flag' : '$flags red flags'}. $d';
  }

  static const flag = 'Red flag';
  static const flagWords = '“The pain is much worse since last night and I fainted in the bathroom.”';
  static const flagWho = 'Meera Joshi, 29 · 7:42 am';
  static const flagShown =
      'Meera was shown the emergency screen with 112 and 108 when she sent it. No reply is drafted.';
  static const call = 'Call Meera';
  static const page = 'Her page';
  static const messages = 'Messages';
  static const drafted = 'Drafted in your voice, from your own past replies';
  static const edit = 'Edit';
  static const send = 'Send';
  static String sent(String first) => 'Sent to $first at 10:48';
  static const rule =
      'Drafts learn only from your own past replies and never make the clinical call. Nothing goes without you. Red '
      'flags never get a draft.';
  static const clearTitle = 'Nothing waiting';
  static const clearLine = 'Every message is answered. New ones land here, red flags first.';
  static const list = <ProMessage>[
    (
      name: 'Rohit Malhotra',
      age: 41,
      when: '2 days ago',
      words: '“Is my report normal? I got it yesterday.”',
      draft:
          'Hi Rohit, thanks for sending it. I’d like to go over it with you in person. Thursday at 11:10 is free; would '
          'that suit you? Dr Mehta',
    ),
    (
      name: 'Nisha Kapoor',
      age: 31,
      when: 'Yesterday',
      words: '“My gym is asking for a fitness certificate. Can you give me one?”',
      draft: 'Hi Nisha, yes. Come in for a short visit so I can check and sign it. Tomorrow at 10:40 is free. Dr Mehta',
    ),
    (
      name: 'Sana Shaikh',
      age: 24,
      when: 'This morning',
      words: '“Thank you doctor, I’m much better now!”',
      draft: 'So glad to hear it, Sana. Take care. Dr Mehta',
    ),
  ];
}

/// INBOX. Pro's Inbox tab: red flags first with no draft, then each message with a reply drafted in her voice.
class ProInbox extends StatefulWidget {
  const ProInbox({super.key, this.clear = false});

  /// Nothing waiting.
  final bool clear;

  @override
  State<ProInbox> createState() => _ProInboxState();
}

class _ProInboxState extends State<ProInbox> {
  late final _drafts = [for (final m in InboxWords.list) m.draft];
  final _sent = <int>{};

  Future<void> _edit(int i) => showPorcelainSheet<void>(
    context,
    title: 'Reply to ${InboxWords.list[i].name.split(' ').first}',
    builder: (context) => _EditReply(
      text: _drafts[i],
      onSend: (t) => setState(() {
        if (t.isNotEmpty) _drafts[i] = t;
        _sent.add(i);
      }),
    ),
  );

  Widget _flag() {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(PorcelainSpace.s4),
      decoration: BoxDecoration(color: c.sosSoft, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c.sos, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(child: Txt.label(InboxWords.flag, color: c.ink, bold: true)),
            ],
          ),
          const SizedBox(height: 8),
          Txt.label(InboxWords.flagWho, color: c.ink),
          const SizedBox(height: 4),
          Txt.sub(InboxWords.flagWords, color: c.ink),
          const SizedBox(height: 8),
          Txt.label(InboxWords.flagShown, color: c.ink),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CapsuleButton(
                label: InboxWords.call,
                icon: RisoGlyph.phone,
                onPressed: () => _callSoon(context, 'Meera', flagged: true),
              ),
              TextLink(label: InboxWords.page, onPressed: () => to(context, 'PPAGE')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _message(int i) {
    final c = Porcelain.of(context).colors;
    final m = InboxWords.list[i];
    final first = m.name.split(' ').first;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Who(m.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Txt.sub('${m.name}, ${m.age}', bold: true), Txt.label(m.when, muted: true)],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Txt.sub(m.words),
          const SizedBox(height: 10),
          if (_sent.contains(i))
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                liveRegion: true,
                child: TakenPill(label: InboxWords.sent(first), onUndo: () => setState(() => _sent.remove(i))),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.chip)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Txt.label(InboxWords.drafted, muted: true),
                  const SizedBox(height: 4),
                  Text(_drafts[i], style: PorcelainText.body.copyWith(color: c.ink)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      CapsuleButton(label: InboxWords.send, onPressed: () => setState(() => _sent.add(i))),
                      TextLink(label: InboxWords.edit, onPressed: () => _edit(i)),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final clear = widget.clear;
    final waiting = InboxWords.list.length - _sent.length;
    return PorcelainHomeScaffold(
      topLeft: const _ClinicPill(state: 'OPD open', live: true),
      topRight: Pressable(onTap: () => to(context, 'PROSET'), child: const _Initials()),
      dateLine: Row(
        children: [
          KindPill(label: 'Pro', palette: p.palette),
          const SizedBox(width: 8),
          const Flexible(child: Txt.label(ProSample.today, muted: true)),
        ],
      ),
      greeting: InboxWords.title,
      rolling: clear
          ? null
          : Semantics(
              liveRegion: true,
              child: Text(InboxWords.line(1, waiting), style: PorcelainText.body.copyWith(color: c.muted)),
            ),
      sections: clear
          ? [
              PorcelainCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ProIconCircle(RisoGlyph.chat),
                    const SizedBox(height: 12),
                    const Txt.title(InboxWords.clearTitle),
                    const SizedBox(height: 4),
                    Text(InboxWords.clearLine, style: PorcelainText.body.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ]
          : [
              _flag(),
              Section(
                InboxWords.messages,
                child: PorcelainCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < InboxWords.list.length; i++) ...[
                        if (i > 0)
                          Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 14)),
                        _message(i),
                      ],
                    ],
                  ),
                ),
              ),
              Txt.label(InboxWords.rule, muted: true),
            ],
      caughtUp: null,
      bar: PorcelainBar(
        tabs: proTabs,
        current: 2,
        waiting: 1,
        orbLabel: ProTodayWords.orb,
        onTab: (i) => to(context, proTabIds[i]),
        onAsk: () => to(context, 'PAI1'),
      ),
    );
  }
}

/// A drafted reply in a sheet, hers to change before it goes; the sheet owns its field.
class _EditReply extends StatefulWidget {
  const _EditReply({required this.text, required this.onSend});

  final String text;
  final ValueChanged<String> onSend;

  @override
  State<_EditReply> createState() => _EditReplyState();
}

class _EditReplyState extends State<_EditReply> {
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
      PzInput(controller: _field, lines: 4),
      const SizedBox(height: 16),
      CapsuleButton(
        label: InboxWords.send,
        expand: true,
        onPressed: () {
          widget.onSend(_field.text.trim());
          Navigator.of(context).maybePop();
        },
      ),
    ],
  );
}

// -------------------------------------------------------------------------------------------------------------- calls

abstract final class CallWords {
  static String title(String first) => 'Call $first';
  static const soon = 'Calls switch on soon';
  static const soonLine = 'Calls go through ApneDoctors, so their number stays private. That needs a calling provider.';
  static String meanwhile(String first) => 'Until then, message $first; they can call the clinic.';
  static String flagged(String first) => 'Until then, message $first. They were shown 112 and 108 when they wrote.';
  static const message = 'Message instead';
}

/// Call: through ApneDoctors so numbers stay private; until a calling provider, said honestly (CALL-01).
Future<void> _callSoon(BuildContext context, String first, {bool flagged = false}) => showPorcelainSheet<void>(
  context,
  title: CallWords.title(first),
  builder: (context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SoonCard(title: CallWords.soon, line: CallWords.soonLine),
        const SizedBox(height: 12),
        Text(
          flagged ? CallWords.flagged(first) : CallWords.meanwhile(first),
          style: PorcelainText.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: 16),
        CapsuleButton(
          label: CallWords.message,
          expand: true,
          onPressed: () {
            Navigator.of(context).maybePop();
            to(context, 'INBOX');
          },
        ),
      ],
    );
  },
);

// -------------------------------------------------------------------------------------------------------------- WATCH

/// How they said they were, in their own tap: Worse, Same, Better, or no answer yet.
enum Checked { worse, same, better, none }

typedef ProWatched = ({String name, int age, Checked said, String line});

abstract final class WatchWords {
  static const title = 'Follow-ups';
  static const line = 'Everyone your Care agent checked on since your visits, worse first.';
  static const quietLine = 'Nobody worse. 6 checked on since Monday, every answer Better or Same.';
  static const pills = {
    Checked.worse: 'Worse',
    Checked.same: 'Same',
    Checked.better: 'Better',
    Checked.none: 'No answer',
  };
  static const sections = {
    Checked.worse: 'Worse',
    Checked.same: 'Same',
    Checked.better: 'Better',
    Checked.none: 'No answer yet',
  };
  static const call = 'Call';
  static const message = 'Message';
  static const earlier = 'Book earlier';
  static String offered(String first) => 'Offered $first 11:20 today, the free token. They choose.';
  static const yourQuestions = 'Your questions';
  static const question = 'Your question for Nisha: “Has the rash gone?”';
  static const answer = '“Mostly. A small patch is left on my wrist.”';
  static const answerWhen = 'Nisha Kapoor, 31 · answered 7 Dec';
  static const rule =
      'The next-morning check-in asks once, in your words, and never again. Their answers are shown as they gave them; '
      'nothing says what they mean.';
  static const list = <ProWatched>[
    (name: 'Meera Joshi', age: 29, said: Checked.worse, line: 'Said Worse this morning, the day after her visit.'),
    (name: 'Arjun Nair', age: 38, said: Checked.same, line: 'Said Same on 7 Dec, three days after his visit.'),
    (name: 'Kiran Shah', age: 27, said: Checked.better, line: 'Said Better on 6 Dec.'),
    (name: 'Sana Shaikh', age: 24, said: Checked.better, line: 'Said Better on 5 Dec.'),
    (
      name: 'Farida Begum',
      age: 52,
      said: Checked.none,
      line: 'Asked yesterday morning. Asked once; it won’t ask again.',
    ),
  ];
}

/// WATCH. Everyone the Care agent checked on, worse first, with Call, Message and Book earlier.
class ProWatch extends StatefulWidget {
  const ProWatch({super.key, this.quiet = false});

  final bool quiet;

  @override
  State<ProWatch> createState() => _ProWatchState();
}

class _ProWatchState extends State<ProWatch> {
  final _offered = <String>{};

  RolePalette _palette(Checked k, PorcelainColors c) => switch (k) {
    Checked.worse => RolePalette(fill: c.warning, deep: c.warningDeep, print: c.warningDeep),
    Checked.same => PorcelainKind.later.palette(c),
    Checked.better => PorcelainKind.report.palette(c),
    Checked.none => RolePalette(fill: c.stack1, deep: c.muted, print: c.muted),
  };

  Widget _row(ProWatched w) {
    final c = Porcelain.of(context).colors;
    final first = w.name.split(' ').first;
    final act = w.said == Checked.worse || w.said == Checked.same;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Pressable(
            onTap: () => to(context, 'PPAGE'),
            semanticLabel: '${w.name}, ${w.age}. ${w.line}',
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Who(w.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Txt.sub('${w.name}, ${w.age}', bold: true),
                      Text(w.line, style: PorcelainText.body.copyWith(color: c.muted)),
                      const SizedBox(height: 6),
                      KindPill(label: WatchWords.pills[w.said]!, palette: _palette(w.said, c)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (act) ...[
            const SizedBox(height: 12),
            if (_offered.contains(w.name))
              Semantics(liveRegion: true, child: TakenPill(label: WatchWords.offered(first)))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CapsuleButton(
                    label: WatchWords.call,
                    icon: RisoGlyph.phone,
                    onPressed: () => _callSoon(context, first),
                  ),
                  CapsuleButton(
                    label: WatchWords.message,
                    tone: CapsuleTone.white,
                    onPressed: () => to(context, 'INBOX'),
                  ),
                  CapsuleButton(
                    label: WatchWords.earlier,
                    tone: CapsuleTone.white,
                    onPressed: () => setState(() => _offered.add(w.name)),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final quiet = widget.quiet;
    final shown = [
      for (final w in WatchWords.list)
        if (!quiet || w.said != Checked.worse) w,
    ];
    return DetailScaffold(
      title: WatchWords.title,
      onBack: () => back(context),
      hero: Text(quiet ? WatchWords.quietLine : WatchWords.line, style: PorcelainText.body.copyWith(color: c.ink)),
      sections: [
        for (final k in Checked.values)
          if (shown.any((w) => w.said == k))
            Section(
              WatchWords.sections[k]!,
              child: PorcelainCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (n, w) in shown.where((w) => w.said == k).indexed) ...[
                      if (n > 0)
                        Container(height: 1, color: c.hairline, margin: const EdgeInsets.symmetric(vertical: 12)),
                      _row(w),
                    ],
                  ],
                ),
              ),
            ),
        Section(
          WatchWords.yourQuestions,
          child: PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Txt.label(WatchWords.question, muted: true),
                const SizedBox(height: 6),
                const Txt.sub(WatchWords.answer),
                const SizedBox(height: 4),
                Txt.label(WatchWords.answerWhen, muted: true),
              ],
            ),
          ),
        ),
        Txt.label(WatchWords.rule, muted: true),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ LETTERS

/// One line of a letter: its words and where they came from, or a blank only she fills ([blank] is its label).
typedef LetterLine = ({String text, String source, String? blank});

typedef ProLetter = ({String kind, String to, String re, List<LetterLine> lines, String sent});

abstract final class LettersWords {
  static const title = 'Letters';
  static const line =
      'Drafted from the visit’s record and your own words, on your letterhead. Every judgement is left blank for you.';
  static const head = 'Dr Anjali Mehta · MBBS, MD (General Medicine)';
  static const headMore = 'Gujarat Medical Council G-24518 · Mehta Clinic, Ahmedabad';
  static const fill = 'Fill in';
  static const forYou = 'For you to write';
  static String blanks(int n) => n == 1 ? '1 blank to fill before you sign' : '$n blanks to fill before you sign';
  static const sign = 'Review and sign';
  static const save = 'Save';
  static const discharge = 'Discharge summaries';
  static const dischargeLine = 'They come with hospital stays, through ApneOS. Switches on soon.';
  static const rule = 'A letter states only what you confirm. Nothing is filled in for you.';
  static const noneTitle = 'No letters waiting';
  static const noneLine = 'A draft lands here after a visit that needs a referral or a certificate.';
  static const list = <ProLetter>[
    (
      kind: 'Referral',
      to: 'To Dr Suresh Iyer, Shalby Hospital, Ahmedabad',
      re: 'About Priya Sharma, 22',
      lines: [
        (text: 'I saw Priya Sharma, 22, on 18 November and 8 December.', source: 'Your visits', blank: null),
        (
          text:
              'Her blood test of 8 December, as printed: haemoglobin 10.9 g/dL (the lab’s range 12.0–15.5, marked L), '
              'ferritin 9 ng/mL (15–150, marked L).',
          source: 'Sterling Lab',
          blank: null,
        ),
        (
          text: 'She takes a medicine Dr Rao prescribed on 25 November, shared with me.',
          source: 'Dr Rao’s prescription',
          blank: null,
        ),
        (text: '', source: '', blank: 'Why I’m referring her'),
        (
          text: 'With her yes, this letter and her report reach you through ApneDoctors.',
          source: 'Her yes, 8 Dec',
          blank: null,
        ),
      ],
      sent: 'Signed with your seal at 11:02. Sent to Dr Iyer, and to Priya’s records.',
    ),
    (
      kind: 'Fitness certificate',
      to: 'For Arjun Nair’s employer',
      re: 'About Arjun Nair, 38',
      lines: [
        (text: 'I saw Arjun Nair, 38, on 4 December.', source: 'Your visit', blank: null),
        (text: '', source: '', blank: 'Fit to return to work from'),
        (text: '', source: '', blank: 'Restrictions, if any'),
        (text: 'Asked for by Arjun, for his employer, on 7 December.', source: 'His request', blank: null),
      ],
      sent: 'Signed with your seal at 11:04. In Arjun’s records, for him to share.',
    ),
  ];
}

/// LETTERS. Referrals and certificates drafted on her letterhead; every judgement blank until she writes it.
class ProLetters extends StatefulWidget {
  const ProLetters({super.key, this.none = false});

  final bool none;

  @override
  State<ProLetters> createState() => _ProLettersState();
}

class _ProLettersState extends State<ProLetters> {
  final _filled = <String, String>{};
  final _signed = <int>{};

  Future<void> _fill(String key, String label) => showPorcelainSheet<void>(
    context,
    title: label,
    builder: (context) => _EditPart(
      text: _filled[key] ?? '',
      onSave: (t) {
        if (t.isNotEmpty) setState(() => _filled[key] = t);
      },
    ),
  );

  Widget _letter(int i) {
    final c = Porcelain.of(context).colors;
    final l = LettersWords.list[i];
    final source = RolePalette(fill: c.stack1, deep: c.ink, print: c.ink);
    final open = [
      for (final (k, line) in l.lines.indexed)
        if (line.blank != null && !_filled.containsKey('$i/$k')) k,
    ];
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: KindPill(label: l.kind, palette: Porcelain.of(context).palette),
          ),
          const SizedBox(height: 12),
          // her letterhead
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.hairlineStrong)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [const Txt.label(LettersWords.head, bold: true), Txt.caption(LettersWords.headMore)],
            ),
          ),
          const SizedBox(height: 10),
          Txt.label(l.to, muted: true),
          Txt.sub(l.re, bold: true),
          for (final (k, line) in l.lines.indexed) ...[
            const SizedBox(height: 12),
            if (line.blank case final label?)
              Pressable(
                onTap: _signed.contains(i) ? null : () => _fill('$i/$k', label),
                semanticLabel: '$label. ${_filled['$i/$k'] ?? LettersWords.fill}',
                child: DashedBox(
                  radius: PorcelainRadius.chip,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Txt.label('$label:', bold: true),
                        const SizedBox(height: 2),
                        if (_filled['$i/$k'] case final v?)
                          Text(v, style: PorcelainText.body.copyWith(color: c.ink))
                        else
                          Txt.label(LettersWords.fill, muted: true),
                        const SizedBox(height: 6),
                        KindPill(label: LettersWords.forYou, palette: PorcelainKind.later.palette(c)),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              Text(line.text, style: PorcelainText.body.copyWith(color: c.ink)),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: KindPill(label: line.source, palette: source),
              ),
            ],
          ],
          const SizedBox(height: 16),
          if (_signed.contains(i))
            Semantics(liveRegion: true, child: TakenPill(label: l.sent))
          else ...[
            if (open.isNotEmpty) ...[
              Txt.label(LettersWords.blanks(open.length), color: c.warningDeep, bold: true),
              const SizedBox(height: 8),
            ],
            CapsuleButton(
              label: LettersWords.sign,
              expand: true,
              onPressed: open.isEmpty ? () => setState(() => _signed.add(i)) : null,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: LettersWords.title,
      onBack: () => back(context),
      hero: Text(LettersWords.line, style: PorcelainText.body.copyWith(color: c.ink)),
      sections: [
        if (widget.none)
          PorcelainCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ProIconCircle(RisoGlyph.records),
                const SizedBox(height: 12),
                const Txt.title(LettersWords.noneTitle),
                const SizedBox(height: 4),
                Text(LettersWords.noneLine, style: PorcelainText.body.copyWith(color: c.muted)),
              ],
            ),
          )
        else
          for (var i = 0; i < LettersWords.list.length; i++) _letter(i),
        const SoonCard(title: LettersWords.discharge, line: LettersWords.dischargeLine),
        Txt.label(LettersWords.rule, muted: true),
      ],
    );
  }
}
