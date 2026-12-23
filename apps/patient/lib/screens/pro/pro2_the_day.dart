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
      brief: '1 thing since last visit: the next-morning check-in said Same.',
      checkedIn: '10:36',
    ),
    (
      name: 'Rakesh Patel',
      age: 58,
      time: '11:10',
      token: 17,
      visit: 'Follow-up from 2 Dec',
      brief: '1 thing since last visit: doses taken 14 of 14 days.',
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
        CapsuleButton(label: ProTodayWords.firstGo, expand: true, onPressed: () => to(context, 'SCHED')),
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
