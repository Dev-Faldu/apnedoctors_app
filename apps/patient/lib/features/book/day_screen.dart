import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart' show AMood;
import '../../shared/widgets/primary_button.dart';
import '../pro/pro_art.dart';
import '../pro/pro_kit.dart';
import 'book.dart';
import 'book_kit.dart' show CarePill, CareSheet, Mala, MalaBead;

/// The words of the doctor's Today (P5, PT-01–PT-06).
abstract final class DayCopy {
  static const label = 'APNEDOCTORS FOR PARTNERS';
  static String titleFor(DateTime day, DateTime now) => switch (day.difference(istDay(now)).inDays) {
    0 => 'today’s\npatients.',
    1 => 'tomorrow’s\npatients.',
    -1 => 'yesterday’s\npatients.',
    _ => 'patients,\n${BookCopy.date(day).toLowerCase()}.',
  };
  static String stillToSee(List<DayVisit> v) {
    final left = v.where((x) => x.status.open).length;
    if (v.where((x) => x.status != VisitStatus.cancelled).isEmpty) return 'Nobody booked yet.';
    return left == 0
        ? 'Everyone’s been seen.'
        : (left == 1 ? '1 patient still to see.' : '$left patients still to see.');
  }

  static String seen(List<DayVisit> v) {
    final booked = v.where((x) => x.status != VisitStatus.cancelled).length;
    final seen = v.where((x) => x.status == VisitStatus.done).length;
    return '$seen of $booked seen';
  }

  static const taking = 'Taking patients';
  static const paused = 'Paused';
  static const next = 'NEXT';
  static const rest = 'THE DAY';
  static const none = 'No tokens this day. Patients book your free times from your page.';
  static const couldNotLoad = 'Your day couldn’t load. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static String person(DayVisit v) => '${v.visitorName}${v.visitorAge == null ? '' : ', ${v.visitorAge}'}';
  static String status(DayVisit v) => switch (v.status) {
    VisitStatus.booked => 'Booked',
    VisitStatus.checkedIn => 'Checked in',
    VisitStatus.called => 'Called in',
    VisitStatus.inRoom => 'With you',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t come',
    VisitStatus.cancelled => v.cancelledBy == 'doctor' ? 'Cancelled' : 'They cancelled',
  };
  static String action(VisitStatus s) => switch (s) {
    VisitStatus.called => 'Call them in',
    VisitStatus.inRoom => 'Start the consult',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t come',
    _ => '',
  };
  static const calledLine = 'Called. Their app shows it’s their turn when they look at it.';
  static const runningLate = 'Running late';
  static const checkedIn = 'Checked in';
  static const followUp = 'Free follow-up';
  static const theirWords = 'In their words';
  static const shared = 'Card shared';
  static const signed = 'Prescription sent';
  static const brief = 'Read the brief';
  static String pad(String? plan) => switch (plan) {
    'signed' => 'See the prescription',
    'draft' => 'Keep writing',
    _ => 'Write prescription',
  };
  static String refused(String word) => switch (word) {
    'not_today' => 'Only on the day of the visit.',
    'not_yet' => 'Only once its time has come.',
    'visit_not_open' => 'This token has moved on already. Pick the day again to see where it stands.',
    _ => 'That didn’t save. Check your connection, then try again.',
  };

  static const pause = 'Pause new bookings';
  static const pauseTitle = 'pause new\nbookings?';
  static const pauseWhy = 'People already booked still see you. Patients see when you’re taking bookings again.';
  static const halfHour = 'For 30 minutes';
  static const hour = 'For an hour';
  static const restOfToday = 'For the rest of today';
  static String pausedLine(int booked, DateTime until) =>
      'New bookings are paused. The $booked ${booked == 1 ? 'person' : 'people'} already booked still see you. '
      'Patients see “back at ${BookCopy.time(until)}”.';
  static const resume = 'Take patients again';
  static const deskCode = 'YOUR DESK CODE';
  static String deskLine(String code) =>
      'Print $code on a card at reception. Patients type it to check in; it never asks for money.';

  // the tile on the doctor's home
  static const tile = 'TODAY’S PATIENTS';
  static String tileLine(List<DayVisit> v, DateTime now) {
    final booked = v.where((x) => x.status != VisitStatus.cancelled).length;
    if (booked == 0) return 'Nobody booked today yet.';
    final coming = v.where((x) => x.status.open && x.status != VisitStatus.inRoom).toList();
    final next = coming.isEmpty
        ? ''
        : ' Next: token ${coming.first.token}, ${BookCopy.time(coming.first.startsAt)}, ${coming.first.visitorName}.';
    return '$booked booked today.$next';
  }

  static const open = 'See your day';
}

/// The next token to act on: who's with the doctor, then who's called, then the earliest still waiting (today only).
DayVisit? nextPatient(List<DayVisit> v) {
  for (final s in [VisitStatus.inRoom, VisitStatus.called]) {
    final x = v.where((d) => d.status == s);
    if (x.isNotEmpty) return x.first;
  }
  final waiting = v.where((d) => d.status == VisitStatus.booked || d.status == VisitStatus.checkedIn);
  return waiting.isEmpty ? null : waiting.first;
}

/// P5 · the doctor's Today (PT-01–PT-06): the place and whether new bookings are paused, how many still to see, the day
/// as a mala, the next patient (their words, checked in, running late) with Call them in → Start the consult → Seen,
/// and Didn't come once its time has come; pause new bookings; the desk code; the rest of the day.
class DayScreen extends ConsumerStatefulWidget {
  const DayScreen({super.key, required this.onBack, this.onBrief, this.onPad});
  final VoidCallback onBack;

  /// P15, P16: the brief and the pad for a token; the day is read again when they come back.
  final Future<void> Function(String visitId)? onBrief;
  final Future<void> Function(String visitId)? onPad;

  @override
  ConsumerState<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends ConsumerState<DayScreen> {
  late DateTime _day = istDay(_now);
  MyDay? _data;
  bool _failed = false;
  bool _loading = false;
  final _busy = <String>{};
  String? _refused;
  String? _called;
  bool _pausing = false;
  int _asked = 0;

  DateTime get _now => ref.read(bookClockProvider)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ask = ++_asked;
    setState(() {
      _loading = true;
      _failed = false;
      _refused = null;
    });
    try {
      final d = await ref.read(bookServiceProvider).day(_day);
      if (mounted && ask == _asked) setState(() => _data = d);
    } catch (_) {
      if (mounted && ask == _asked) setState(() => _failed = true);
    } finally {
      if (mounted && ask == _asked) setState(() => _loading = false);
    }
  }

  void _pick(DateTime d) {
    setState(() {
      _day = d;
      _data = null;
      _called = null;
    });
    _load();
  }

  Future<void> _advance(DayVisit v, VisitStatus s) async {
    setState(() {
      _busy.add(v.id);
      _refused = null;
    });
    final word = await ref.read(bookServiceProvider).advance(v.id, s);
    if (!mounted) return;
    setState(() {
      _busy.remove(v.id);
      if (word == null) {
        HapticFeedback.selectionClick();
        _called = s == VisitStatus.called ? v.id : null;
        final d = _data!;
        _data = d.copyWith(visits: [for (final x in d.visits) x.id == v.id ? x.withStatus(s) : x]);
      } else {
        _refused = DayCopy.refused(word);
      }
    });
  }

  /// The brief, while the token is still open today.
  VoidCallback? _opener(Future<void> Function(String)? open, DayVisit v) =>
      open == null || !v.status.open || v.status == VisitStatus.booked
      ? null
      : () async {
          await open(v.id);
          if (mounted) _load();
        };

  /// The pad: once they're in the room, and after (to finish, or to see what was signed), today or the day after.
  VoidCallback? _padOpener(DayVisit v, DateTime now) {
    final open = widget.onPad;
    final day = istDay(v.startsAt), today = istDay(now);
    final inTime = !day.isAfter(today) && !day.isBefore(today.subtract(const Duration(days: 1)));
    if (open == null) return null;
    if (v.plan == null && !(inTime && (v.status == VisitStatus.inRoom || v.status == VisitStatus.done))) return null;
    return () async {
      await open(v.id);
      if (mounted) _load();
    };
  }

  Future<void> _pause(DateTime? until) async {
    setState(() => _refused = null);
    final word = await ref.read(bookServiceProvider).pause(until);
    if (!mounted) return;
    setState(() {
      _pausing = false;
      if (word == null) {
        _data = until == null ? _data?.copyWith(clearPause: true) : _data?.copyWith(pausedUntil: until);
      } else {
        _refused = DayCopy.refused(word);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final today = istDay(now);
    final isToday = _day == today;
    final days = [for (var i = -1; i < 7; i++) today.add(Duration(days: i))];
    final d = _data;
    final visits = d?.visits ?? const <DayVisit>[];
    final next = isToday ? nextPatient(visits) : null;
    final paused = d?.pausedUntil;
    final endOfToday = DateTime.utc(
      today.year,
      today.month,
      today.day,
      23,
      45,
    ).subtract(const Duration(hours: 5, minutes: 30));
    return ProPage(
      label: DayCopy.label,
      onBack: widget.onBack,
      overlay: _pausing
          ? CareSheet(
              title: DayCopy.pauseTitle,
              onClose: () => setState(() => _pausing = false),
              children: [
                const SizedBox(height: 10),
                Text(DayCopy.pauseWhy, style: ProType.body),
                const SizedBox(height: 18),
                for (final (label, until) in <(String, DateTime)>[
                  (DayCopy.halfHour, now.add(const Duration(minutes: 30))),
                  (DayCopy.hour, now.add(const Duration(hours: 1))),
                  if (endOfToday.isAfter(now.add(const Duration(hours: 1)))) (DayCopy.restOfToday, endOfToday),
                ]) ...[
                  PrimaryButton(label: label, onPressed: () => _pause(until), tone: ButtonTone.pro),
                  const SizedBox(height: 10),
                ],
              ],
            )
          : null,
      body: (context, time) => ProScroll(
        top: [
          if (d != null && d.placeName.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text([d.placeName, d.city].where((s) => s.isNotEmpty).join(', '), style: ProType.tileSub),
                CarePill(
                  paused == null ? DayCopy.taking : DayCopy.paused,
                  fill: paused == null ? AdColors.okFill : AdColors.lockedFill,
                  ink: paused == null ? AdColors.okText : AdColors.muted,
                  dot: paused == null ? AdColors.green : null,
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          ProHeadline(DayCopy.titleFor(_day, now)),
          const SizedBox(height: 10),
          Text(d == null ? ' ' : DayCopy.stillToSee(visits), style: ProType.lede),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final x in days) ...[
                  _DayTab(label: BookCopy.day(x, now), on: x == _day, onTap: () => _pick(x)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_refused != null) ...[
            Semantics(liveRegion: true, child: Text(_refused!, style: ProType.bad)),
            const SizedBox(height: 10),
          ],
          if (_failed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(liveRegion: true, child: Text(DayCopy.couldNotLoad, style: ProType.bad)),
                ProQuiet(label: DayCopy.tryAgain, onTap: _loading ? null : _load),
              ],
            )
          else if (d == null)
            const SizedBox(
              height: 120,
              child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
            )
          else ...[
            if (visits.any((x) => x.status != VisitStatus.cancelled)) ...[
              _DayMala(visits: visits, time: time),
              const SizedBox(height: 14),
            ],
            if (isToday && paused != null) ...[
              _Banner(
                text: DayCopy.pausedLine(visits.where((x) => x.status.open).length, paused),
                action: DayCopy.resume,
                onTap: () => _pause(null),
              ),
              const SizedBox(height: 14),
            ],
            if (next != null) ...[
              Text(DayCopy.next, style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo)),
              const SizedBox(height: 8),
              _PatientCard(
                visit: next,
                big: true,
                actions: nextFor(next, now),
                busy: _busy.contains(next.id),
                calledLine: _called == next.id ? DayCopy.calledLine : null,
                onAct: (s) => _advance(next, s),
                onBrief: _opener(widget.onBrief, next),
                onPad: _padOpener(next, now),
              ),
              const SizedBox(height: 16),
            ],
            if (visits.isEmpty)
              Text(DayCopy.none, style: ProType.body)
            else ...[
              Text(DayCopy.rest, style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo)),
              const SizedBox(height: 8),
              for (final x in visits)
                if (x.id != next?.id) ...[
                  _PatientCard(
                    visit: x,
                    actions: nextFor(x, now),
                    busy: _busy.contains(x.id),
                    onAct: (s) => _advance(x, s),
                    onBrief: _opener(widget.onBrief, x),
                    onPad: _padOpener(x, now),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
            if (isToday && paused == null) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: ProQuiet(label: DayCopy.pause, onTap: () => setState(() => _pausing = true)),
              ),
            ],
            if (d.deskCode != null) ...[const SizedBox(height: 12), _DeskCode(code: d.deskCode!)],
          ],
        ],
      ),
    );
  }
}

class _DayTab extends StatelessWidget {
  const _DayTab({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: on ? AdColors.proIndigo : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(99)),
          border: Border.all(color: on ? AdColors.proIndigo : AdColors.fieldBorder, width: 1.5),
        ),
        child: Text(label, style: AdType.chip.copyWith(color: on ? AdColors.white : AdColors.ink)),
      ),
    ),
  );
}

/// The day as a mala on a white card, with how many are seen.
class _DayMala extends StatelessWidget {
  const _DayMala({required this.visits, required this.time});
  final List<DayVisit> visits;
  final ValueListenable<double> time;

  @override
  Widget build(BuildContext context) {
    final beads = [
      for (final v in visits)
        if (v.status != VisitStatus.cancelled)
          (
            v.token,
            switch (v.status) {
              VisitStatus.done => MalaBead.seen,
              VisitStatus.inRoom || VisitStatus.called => MalaBead.now,
              VisitStatus.missed => MalaBead.gone,
              _ => MalaBead.waiting,
            },
          ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: const BoxDecoration(
        color: AdColors.white,
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: AdShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(DayCopy.seen(visits), style: ProType.tileTitle),
          const SizedBox(height: 6),
          Mala(beads: beads, time: time, perRow: 10, label: DayCopy.seen(visits)),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.action, required this.onTap});
  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    decoration: const BoxDecoration(color: AdColors.proWash, borderRadius: BorderRadius.all(Radius.circular(18))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: ProType.body.copyWith(color: AdColors.ink)),
        ProQuiet(label: action, onTap: onTap),
      ],
    ),
  );
}

class _DeskCode extends StatelessWidget {
  const _DeskCode({required this.code});
  final String code;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: const BoxDecoration(
      color: AdColors.white,
      borderRadius: BorderRadius.all(Radius.circular(22)),
      boxShadow: AdShadow.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(DayCopy.deskCode, style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo)),
        const SizedBox(height: 6),
        Semantics(
          label: code.split('').join(' '),
          child: Text(code, style: KpType.ticketTime.copyWith(color: AdColors.ink, letterSpacing: 4)),
        ),
        const SizedBox(height: 4),
        Text(DayCopy.deskLine(code), style: ProType.help),
      ],
    ),
  );
}

/// One token on the day: time and token, name and age, their words, checked in, running late, a free follow-up, where
/// it stands, and what can be done now.
class _PatientCard extends StatelessWidget {
  const _PatientCard({
    required this.visit,
    required this.actions,
    required this.busy,
    required this.onAct,
    this.big = false,
    this.calledLine,
    this.onBrief,
    this.onPad,
  });
  final DayVisit visit;
  final List<VisitStatus> actions;
  final bool busy;
  final ValueChanged<VisitStatus> onAct;
  final bool big;
  final String? calledLine;
  final VoidCallback? onBrief;
  final VoidCallback? onPad;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final off = v.status == VisitStatus.cancelled || v.status == VisitStatus.missed;
    final (fill, ink) = switch (v.status) {
      VisitStatus.booked => (AdColors.proWash, AdColors.proIndigo),
      VisitStatus.checkedIn || VisitStatus.called || VisitStatus.inRoom => (AdColors.tileOn, AdColors.ink),
      VisitStatus.done => (AdColors.okFill, AdColors.okText),
      VisitStatus.missed || VisitStatus.cancelled => (AdColors.lockedFill, AdColors.muted),
    };
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: big ? AdShadow.deep : AdShadow.card,
          border: big ? Border.all(color: AdColors.proIndigo, width: 2) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 92,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        BookCopy.time(v.startsAt),
                        style: ProType.tileTitle.copyWith(color: off ? AdColors.muted : AdColors.proIndigo),
                      ),
                      Text('token ${v.token}', style: ProType.help),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DayCopy.person(v),
                        style: ProType.tileTitle.copyWith(
                          color: off ? AdColors.muted : AdColors.ink,
                          decoration: v.status == VisitStatus.cancelled ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          CarePill(DayCopy.status(v), fill: fill, ink: ink),
                          if (v.runningLate && v.status.open)
                            const CarePill(DayCopy.runningLate, fill: AdColors.noteFill),
                          if (v.followUp) const CarePill(DayCopy.followUp, fill: AdColors.cream),
                          if (v.shared) const CarePill(DayCopy.shared, fill: AdColors.okFill, ink: AdColors.okText),
                          if (v.plan == 'signed')
                            const CarePill(DayCopy.signed, fill: AdColors.proWash, ink: AdColors.proIndigo),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (v.reason != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: const BoxDecoration(
                  color: AdColors.paper,
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(DayCopy.theirWords, style: ProType.label),
                    const SizedBox(height: 2),
                    Text('“${v.reason}”', style: ProType.body.copyWith(color: AdColors.ink)),
                  ],
                ),
              ),
            ],
            if (calledLine != null) ...[
              const SizedBox(height: 10),
              Semantics(liveRegion: true, child: Text(calledLine!, style: ProType.good)),
            ],
            if (actions.isNotEmpty || onPad != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (onPad != null)
                    _ActButton(label: DayCopy.pad(v.plan), main: v.plan != 'signed', onTap: busy ? null : onPad),
                  for (final s in actions)
                    _ActButton(
                      label: DayCopy.action(s),
                      main: s != VisitStatus.missed && onPad == null,
                      onTap: busy ? null : () => onAct(s),
                    ),
                ],
              ),
            ],
            if (onBrief != null)
              Align(
                alignment: Alignment.centerLeft,
                child: ProQuiet(label: DayCopy.brief, onTap: onBrief),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActButton extends StatelessWidget {
  const _ActButton({required this.label, required this.main, required this.onTap});
  final String label;
  final bool main;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: main ? AdColors.proIndigo : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(99)),
          border: Border.all(color: main ? AdColors.proIndigo : AdColors.fieldBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (main) ...[
              const AdIcon(AdGlyph.check, size: 16, color: AdColors.white, weight: 2.6),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                style: AdType.chip.copyWith(
                  color: onTap == null
                      ? AdColors.muted
                      : main
                      ? AdColors.white
                      : AdColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// PR10 on the verified doctor's home: how many booked today, and who's next. Hidden until it has loaded.
class TodaysPatientsTile extends ConsumerStatefulWidget {
  const TodaysPatientsTile({super.key, required this.onOpen});
  final Future<void> Function() onOpen;

  @override
  ConsumerState<TodaysPatientsTile> createState() => _TodaysPatientsTileState();
}

class _TodaysPatientsTileState extends ConsumerState<TodaysPatientsTile> {
  MyDay? _today;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await ref.read(bookServiceProvider).day(istDay(ref.read(bookClockProvider)()));
      if (mounted) setState(() => _today = v);
    } catch (_) {
      // the tile waits; the day itself says when it can't load
    }
  }

  Future<void> _open() async {
    await widget.onOpen();
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _today;
    if (d == null) return const SizedBox.shrink();
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                DayCopy.tile,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              DayCopy.tileLine(d.visits, ref.read(bookClockProvider)()),
              style: ProType.body.copyWith(color: AdColors.ink),
            ),
            ProQuiet(label: DayCopy.open, onTap: _open),
          ],
        ),
      ),
    );
  }
}
