// The agent's picture of a life at a moment (deep 19 §3, §5): signals in time order become open loops, each with its
// one next step, its owner and its date. Deterministic: the same signals and the same moment give the same loops, so
// the phone, the server and the tests always agree.

import 'loops.dart';
import 'signals.dart';

/// Words the loops are written in. Fixed sentences, so Today never depends on a model (deep 02, TODAY).
abstract final class AgentWords {
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  /// "9:00", "10:45", "9:30" (a meal or "tonight" beside it says which half of the day).
  static String hm(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')}';
  }

  /// "8:40 am", "4:00 pm": where nothing beside it says which half of the day.
  static String time(DateTime t) => '${hm(t)} ${t.hour < 12 ? 'am' : 'pm'}';

  static String day(DateTime t) => _days[t.weekday - 1];

  /// "1 December".
  static String date(DateTime t) => '${t.day} ${_months[t.month - 1]}';

  /// "Dr Anjali Mehta" → "Dr Mehta".
  static String doctor(String full) {
    final parts = full.split(' ');
    return parts.length > 2 && parts.first == 'Dr' ? 'Dr ${parts.last}' : full;
  }

  /// "Shalby Hospital" → "Shalby".
  static String place(String full) => full.split(' ').first;

  /// The first letter big, for a sentence that starts with a name ("your doctor’s plan" → "Your doctor’s plan").
  static String cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  static bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Every signal so far, and the loops they make at any moment.
final class AgentWorld {
  AgentWorld(Iterable<Signal> signals)
    : signals = List.unmodifiable([...signals]..sort((a, b) => a.at.compareTo(b.at)));

  final List<Signal> signals;

  /// A new world with one more signal (a tap, an answer from a lab).
  AgentWorld plus(Signal s) => AgentWorld([...signals, s]);

  /// Every loop as it stands at [now]. A signal after [now] isn't known yet.
  List<Loop> loopsAt(DateTime now) {
    final loops = <String, Loop>{};
    final visits = <String, VisitBooked>{};
    for (final s in signals) {
      if (s.at.isAfter(now)) break;
      _apply(loops, visits, s, now);
    }
    return [for (final l in loops.values) _watch(l, now)];
  }

  /// Open loops only.
  List<Loop> liveAt(DateTime now) => [
    for (final l in loopsAt(now))
      if (l.live) l,
  ];

  /// What was done for you or by your people today, newest first.
  List<News> newsAt(DateTime now) => [
    for (final s in signals.reversed)
      if (!s.at.isAfter(now) && AgentWords.sameDay(s.at, now))
        if (_news(s) case final words?) News(s.at, s.whose, words),
  ];

  /// What was done for you or by your people after `since`, up to now, newest first (G5's count, across days).
  List<News> newsSince(DateTime since, DateTime now) => [
    for (final s in signals.reversed)
      if (s.at.isAfter(since) && !s.at.isAfter(now))
        if (_news(s) case final words?) News(s.at, s.whose, words),
  ];

  static String? _news(Signal s) => switch (s) {
    DoseMarked(:final whose, :final due) when !whose.me => '${whose.possessive} ${AgentWords.hm(due)} dose: taken.',
    _ => null,
  };

  // ------------------------------------------------------------------------------------------------- signal → loop

  static String doseId(Whose w, DateTime due) => 'dose:${w.id}:${due.toIso8601String()}';
  static String visitId(Whose w, int token) => 'visit:${w.id}:$token';
  static String testId(Whose w, String test) => 'test:${w.id}:$test';
  static String reportId(Whose w, String test) => 'report:${w.id}:$test';
  static String refillId(Whose w, String medicine) => 'refill:${w.id}:$medicine';
  static String followUpId(Whose w, String doctor) => 'followup:${w.id}:$doctor';
  static String promiseId(Whose w, String title) => 'promise:${w.id}:$title';
  static String checkInId(Whose w, DateTime at) => 'checkin:${w.id}:${AgentWords.date(at)}';

  static void _apply(Map<String, Loop> loops, Map<String, VisitBooked> visits, Signal s, DateTime now) {
    final w = s.whose;
    void close(String id, [LoopState state = LoopState.done]) {
      if (loops[id] case final l?) loops[id] = l.copyWith(state: state);
    }

    switch (s) {
      case DoseMoment():
        final doc = AgentWords.doctor(s.doctor);
        final hm = AgentWords.hm(s.due);
        loops[doseId(w, s.due)] = Loop(
          id: doseId(w, s.due),
          kind: LoopKind.dose,
          whose: w,
          title: '${w.possessive} ${s.moment} dose',
          line: '${s.amount}, as $doc wrote',
          when: '$hm, ${s.meal}',
          why: w.me
              ? AgentWords.cap('$doc’s plan has a ${s.moment} dose ${s.meal}.')
              : '${w.name} shares medicines with you.',
          next: w.me ? 'Mark as taken' : '${w.possessive} day',
          goes: w.me ? null : 'MEMBER',
          opened: s.at,
          due: s.due,
          notBefore: s.due.subtract(const Duration(minutes: 30)),
          // Someone else's dose is theirs to mark; it comes to you only if it isn't marked (the watch below).
          owner: w.me ? Owner.you : Owner.someone,
          waitsOn: w.me ? null : w.name,
          stakes: Stakes.high,
          lock: w.me ? 'Your $hm one.' : '${w.possessive} $hm one.',
          private: [s.medicine, s.doctor, doc],
        );
      case DoseMarked():
        close(doseId(w, s.due));
      case VisitBooked():
        visits[visitId(w, s.token)] = s;
        final doc = AgentWords.doctor(s.doctor);
        final today = AgentWords.sameDay(s.time, now);
        final tomorrow = AgentWords.sameDay(s.time, now.add(const Duration(days: 1)));
        loops[visitId(w, s.token)] = Loop(
          id: visitId(w, s.token),
          kind: LoopKind.visit,
          whose: w,
          title: today
              ? '${s.road ? 'Leave' : 'Be there'} by ${AgentWords.hm(s.leaveBy)} for $doc'
              : 'Token ${s.token} with $doc',
          line: today
              ? 'At ${s.place}'
              : (s.road
                    ? 'Leave by ${AgentWords.hm(s.leaveBy)}. We’ll check the road in the morning.'
                    : 'Be there by ${AgentWords.hm(s.leaveBy)}, at ${s.place}.'),
          when: today
              ? 'Token ${s.token} at ${AgentWords.hm(s.time)}'
              : '${tomorrow ? 'Tomorrow' : AgentWords.day(s.time)}, ${AgentWords.hm(s.time)}',
          why: 'You booked token ${s.token} for ${today ? 'today' : (tomorrow ? 'tomorrow' : AgentWords.day(s.time))}.',
          next: today ? 'Your place in line' : 'See it',
          goes: 'V6',
          opened: s.at,
          due: s.leaveBy,
          stakes: Stakes.high,
          lock: 'Token ${s.token} at ${AgentWords.hm(s.time)}.',
          private: [s.doctor, doc, s.place, AgentWords.place(s.place)],
        );
      case QueueMoved():
        if ((loops[visitId(w, s.token)], visits[visitId(w, s.token)]) case (final l?, final v?)) {
          final place = AgentWords.place(v.place);
          final doc = AgentWords.doctor(v.doctor);
          final fresh = now.difference(s.at).inMinutes <= 10;
          loops[l.id] = l.copyWith(
            title: 'Leave by ${AgentWords.hm(s.leaveBy)} for $doc',
            line: '${s.ahead} ahead of you at $place, about ${s.road} minutes by road',
            why: fresh ? '${l.why} The queue and the road both moved in the last few minutes.' : l.why,
            due: s.leaveBy,
          );
        }
      case Seen():
        close(visitId(w, s.token));
      case PlanSigned():
        final doc = AgentWords.doctor(s.doctor);
        for (final t in s.tests) {
          loops[testId(w, t)] = Loop(
            id: testId(w, t),
            kind: LoopKind.test,
            whose: w,
            title: 'Book the $t $doc asked for',
            line: 'Labs near you, and ones that come home.',
            when: 'From $doc, ${AgentWords.date(s.at)}',
            why: '$doc asked for it when the plan was signed. We never pick a test for you.',
            next: 'Find a lab',
            goes: 'M6',
            opened: s.at,
            due: s.at.add(const Duration(days: 7)),
            stakes: Stakes.high,
            taps: 2,
            lock: 'A test to book.',
            private: [t, s.doctor, doc],
          );
        }
        if (s.comeBackDays case final d?) {
          final by = s.at.add(Duration(days: d));
          loops[followUpId(w, s.doctor)] = Loop(
            id: followUpId(w, s.doctor),
            kind: LoopKind.followUp,
            whose: w,
            title: 'See $doc again by ${AgentWords.date(by)}',
            line: '$doc asked to see you in $d days.',
            when: 'By ${AgentWords.day(by)}',
            why: 'It’s in $doc’s plan from ${AgentWords.date(s.at)}.',
            next: 'Find a time',
            goes: 'F5',
            opened: s.at,
            due: by,
            stakes: Stakes.high,
            taps: 2,
            lock: 'A visit to book.',
            private: [s.doctor, doc],
          );
        }
      case TestBooked():
        if (loops[testId(w, s.test)] case final l?) {
          loops[l.id] = l.copyWith(
            title: '${w.possessive} ${s.test}, ${AgentWords.day(s.slot)}',
            line: '${s.lab}, at ${AgentWords.hm(s.slot)}',
            next: 'See it',
            due: s.slot,
            owner: Owner.someone,
            waitsOn: s.lab,
          );
        }
      case SampleTaken():
        if (loops[testId(w, s.test)] case final l?) {
          loops[l.id] = l.copyWith(
            line: '${s.lab} has it. Report by ${AgentWords.day(s.promised)}, the lab’s promise.',
            due: s.promised,
            owner: Owner.someone,
            waitsOn: s.lab,
          );
        }
      case ReportReleased():
        close(testId(w, s.test));
        final doc = AgentWords.doctor(s.doctor);
        loops[reportId(w, s.test)] = Loop(
          id: reportId(w, s.test),
          kind: LoopKind.report,
          whose: w,
          title: '${w.possessive} ${s.test} is in',
          line: '${s.values} values, with the lab’s own ranges. $doc has it too.',
          when: s.lab,
          why: '$doc asked for it on ${AgentWords.date(s.asked)} and the lab released it at ${AgentWords.time(s.at)}.',
          next: 'Open it',
          goes: 'R4',
          opened: s.at,
          stakes: Stakes.high,
          lock: 'Something new is in.',
          private: [s.test, s.lab, s.doctor, doc],
        );
      case ReportOpened():
        close(reportId(w, s.test));
      case StripLow():
        final doc = AgentWords.doctor(s.doctor);
        loops[refillId(w, s.medicine)] = Loop(
          id: refillId(w, s.medicine),
          kind: LoopKind.refill,
          whose: w,
          title: 'Refill ${s.medicine}',
          line: '${s.left} left. Checking pharmacies near you.',
          when: '${s.left} left',
          why: 'Your strip has ${s.left} left and $doc’s plan needs ${s.more} more.',
          next: 'See it',
          goes: 'MD10',
          opened: s.at,
          due: s.runsOut,
          hours: (9 * 60, 21 * 60),
          owner: Owner.agent,
          waitsOn: 'pharmacies near you',
          lock: 'A refill to sort.',
          private: [s.medicine, s.doctor, doc],
        );
      case PharmacyFound():
        if (loops[refillId(w, s.medicine)] case final l?) {
          loops[l.id] = l.copyWith(
            line: '${s.pharmacy} has it, ${s.openTill}',
            next: 'See where',
            owner: Owner.you,
            clearWaitsOn: true,
          );
        }
      case Promised():
        loops[promiseId(w, s.title)] = Loop(
          id: promiseId(w, s.title),
          kind: LoopKind.promise,
          whose: w,
          title: s.title,
          line: 'By ${AgentWords.day(s.by)}, as you said on ${AgentWords.day(s.at)}.',
          when: 'You said it ${AgentWords.day(s.at)}',
          why: 'You said “${s.said}” on ${AgentWords.day(s.at)}.',
          next: 'Find a time',
          goes: s.goes,
          opened: s.at,
          due: s.by,
          taps: 2,
          lock: 'Something you said you’d do.',
        );
      case CheckedIn():
        if (s.feeling == Feeling.worse) {
          final doc = AgentWords.doctor(s.doctor);
          loops[checkInId(w, s.at)] = Loop(
            id: checkInId(w, s.at),
            kind: LoopKind.checkIn,
            whose: w,
            title: 'You said you feel worse',
            line: '$doc has been told. If it’s an emergency, call 108 first.',
            when: 'This morning',
            why: 'You answered Worse to this morning’s check-in.',
            next: 'Book an earlier visit',
            goes: 'F5',
            opened: s.at,
            stakes: Stakes.high,
            urgent: true,
            lock: 'How are you today?',
            private: [s.doctor, doc],
          );
        }
      case Acted():
        close(s.loop);
      case LetGo():
        close(s.loop, LoopState.letGo);
    }
  }

  /// What time alone changes (the Watch ability): someone you look after hasn't marked a dose an hour after its time,
  /// so it comes to you (AG-01, TODAY-04).
  static Loop _watch(Loop l, DateTime now) {
    if (l.kind == LoopKind.dose && !l.whose.me && l.live && l.owner == Owner.someone) {
      final due = l.due!;
      if (now.isAfter(due.add(const Duration(hours: 1)))) {
        return l.copyWith(
          title: '${l.whose.possessive} ${AgentWords.hm(due)} dose isn’t marked',
          next: 'Call ${l.whose.name}',
          owner: Owner.you,
          clearWaitsOn: true,
          why: 'It isn’t marked an hour after its time. ${l.whose.name} shares medicines with you.',
        );
      }
    }
    return l;
  }
}
