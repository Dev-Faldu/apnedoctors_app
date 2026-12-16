// When the agent speaks, and how loudly (deep 19 §7). It speaks rarely, at the right moment, in private words: a budget
// of nudges a day, quiet hours, never the same thing twice, and the lock screen never names a medicine, a doctor, a
// place or a test. Anything that can wait goes into the brief instead.

import 'loops.dart';

/// How loudly: waits for Today's brief, sits in Updates, one private notification, the lock screen's live view, or a
/// sound through quiet hours.
enum Loud { none, brief, inbox, nudge, live, ring }

/// What happened to the loop that might be worth saying.
enum Moment { opened, due, notMarked, moved, yourTurn, released, found, answered }

/// The person's choices (G16), with the agent's defaults.
final class VoiceRules {
  const VoiceRules({
    this.nudgesADay = 3,
    this.quietFrom = 22 * 60 + 30,
    this.quietTo = 6 * 60 + 30,
    this.sayLess = false,
    this.ringThrough = const {},
  });

  /// Nudges a day beyond doses, your turn and what you asked for.
  final int nudgesADay;

  /// Quiet hours, minutes of the day (from MD17's sleep and wake).
  final int quietFrom;
  final int quietTo;

  /// "Say less on the lock screen": every notification reads "A note for you." (G16).
  final bool sayLess;

  /// Kinds the person lets through quiet hours.
  final Set<LoopKind> ringThrough;

  bool quiet(DateTime t) {
    final m = t.hour * 60 + t.minute;
    return quietFrom > quietTo ? (m >= quietFrom || m < quietTo) : (m >= quietFrom && m < quietTo);
  }
}

/// What the agent will do with one moment, and why (for the tests and the log).
final class Said {
  const Said(this.loud, {this.lock, required this.because});
  final Loud loud;

  /// The lock screen's words, when it notifies.
  final String? lock;

  /// "base", "budget", "quiet", "twice".
  final String because;
}

/// One person's voice through a day: remembers what it said so it never says it twice, and counts the nudges.
final class Voice {
  Voice([this.rules = const VoiceRules()]);

  final VoiceRules rules;
  final _said = <String>{};
  final _nudges = <DateTime>[];

  /// How loud each moment is before the rules (deep 19 §4).
  static Loud base(LoopKind k, Moment m) => switch ((k, m)) {
    (LoopKind.dose, Moment.due) => Loud.nudge,
    (LoopKind.dose, Moment.notMarked) => Loud.nudge,
    (LoopKind.visit, Moment.opened) => Loud.inbox,
    (LoopKind.visit, Moment.due) => Loud.nudge,
    (LoopKind.visit, Moment.moved) => Loud.live,
    (LoopKind.visit, Moment.yourTurn) => Loud.ring,
    (LoopKind.report, Moment.released) => Loud.nudge,
    (LoopKind.checkIn, Moment.due) => Loud.nudge,
    (LoopKind.okay, Moment.answered) => Loud.nudge,
    (LoopKind.claim, Moment.answered) => Loud.nudge,
    (LoopKind.papers, _) => Loud.inbox,
    (_, Moment.opened) => Loud.brief,
    (_, Moment.found) => Loud.brief,
    _ => Loud.brief,
  };

  /// Free of the budget: doses, your turn and what you asked for (the leave-by of a visit you booked, a rule you made
  /// about someone you look after).
  static bool free(LoopKind k, Moment m) =>
      k == LoopKind.dose || (k == LoopKind.visit && (m == Moment.due || m == Moment.yourTurn || m == Moment.moved));

  /// Decides one moment at [now], and remembers it.
  Said speak(Loop loop, Moment m, DateTime now) {
    final key = '${loop.id}|${m.name}|${loop.line}';
    if (_said.contains(key)) return const Said(Loud.none, because: 'twice');
    _said.add(key);
    var loud = base(loop.kind, m);
    var because = 'base';
    if (rules.quiet(now) && loud != Loud.ring && loud.index > Loud.brief.index) {
      if (!rules.ringThrough.contains(loop.kind)) {
        loud = Loud.brief;
        because = 'quiet';
      }
    }
    if (loud == Loud.nudge && !free(loop.kind, m)) {
      final today = _nudges.where((t) => t.year == now.year && t.month == now.month && t.day == now.day).length;
      if (today >= rules.nudgesADay) {
        loud = Loud.brief;
        because = 'budget';
      } else {
        _nudges.add(now);
      }
    }
    final notifies = loud == Loud.nudge || loud == Loud.live || loud == Loud.ring;
    return Said(
      loud,
      lock: notifies ? lockWords(loop, m, sayLess: rules.sayLess) : null,
      because: because,
    );
  }

  /// The lock screen's words: never a medicine, a doctor, a place or a test (RE-01, G16).
  static String lockWords(Loop loop, Moment m, {required bool sayLess}) {
    if (sayLess) return 'A note for you.';
    if (m == Moment.yourTurn) return 'It’s your turn.';
    return loop.lock;
  }
}
