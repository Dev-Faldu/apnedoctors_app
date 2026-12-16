// The agent's core (plan/deep/19): open loops, the signals that open, move and close them, how they're ranked, when and
// how loudly the agent speaks, and what it may do on its own. Pure Dart: no screen, no network. Screens draw what it
// decides; the server feeds it real signals once the backend layer is wired (until then, the sample world).

/// Whose a loop is: you, or someone you look after. Every card and every done line names it (AG-01).
final class Whose {
  const Whose(this.id, this.name, {this.me = false});

  final String id;
  final String name;
  final bool me;

  /// "Your" or "Ba’s".
  String get possessive => me ? 'Your' : '$name’s';

  @override
  bool operator ==(Object other) => other is Whose && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => name;
}

/// The kinds of open loop (deep 19 §5).
enum LoopKind {
  dose,
  visit,
  report,
  test,
  followUp,
  refill,
  papers,
  claim,
  promise,
  goal,
  okay,
  prove,
  vaccine,
  checkIn,
}

enum LoopState { open, done, letGo }

/// Who the next step belongs to: you, the agent (it's working on it), or someone else (a lab, a clinic, Ba).
enum Owner { you, agent, someone }

/// What happens if it waits.
enum Stakes { low, medium, high }

/// Anything started and not finished. The agent's whole job is to close loops (deep 19 §5).
final class Loop {
  const Loop({
    required this.id,
    required this.kind,
    required this.whose,
    required this.title,
    required this.line,
    required this.when,
    required this.why,
    required this.next,
    required this.opened,
    required this.lock,
    this.private = const [],
    this.goes,
    this.due,
    this.notBefore,
    this.hours,
    this.owner = Owner.you,
    this.waitsOn,
    this.stakes = Stakes.medium,
    this.taps = 1,
    this.urgent = false,
    this.state = LoopState.open,
  });

  final String id;
  final LoopKind kind;
  final Whose whose;

  /// What, in under 10 words ("Your morning dose").
  final String title;

  /// One line under it ("1 capsule, as Dr Mehta wrote").
  final String line;

  /// The small label beside its pill ("9:00, after breakfast").
  final String when;

  /// Where it came from ("Dr Mehta’s plan has a morning dose after breakfast.").
  final String why;

  /// The next step, as its button says it ("Mark as taken").
  final String next;

  /// The screen the next step opens; null when it's done in place.
  final String? goes;

  final DateTime opened;

  /// When it's due: the dose's time, when to leave, the date a doctor gave, the day the strips run out.
  final DateTime? due;

  /// It can't be done before this (a dose later today).
  final DateTime? notBefore;

  /// The hours it can be done in, as minutes of the day (a pharmacy open 9:00 to 21:00).
  final (int, int)? hours;

  final Owner owner;

  /// Who it waits on when the owner is someone else or the agent ("Neuberg Supratech", "Ba").
  final String? waitsOn;

  final Stakes stakes;

  /// How much of you it needs: 1 is one tap.
  final int taps;

  /// Safety first, whatever the time: a worse check-in, a report the doctor released as urgent.
  final bool urgent;

  final LoopState state;

  /// The words for the lock screen: never a medicine, a doctor, a place or a test (RE, G16).
  final String lock;

  /// Words that must never reach the lock screen: the medicine, the doctor, the place, the lab, the test.
  final List<String> private;

  bool get live => state == LoopState.open;

  /// Can its next step be done at [now]?
  bool readyAt(DateTime now) {
    if (notBefore case final t? when now.isBefore(t)) return false;
    if (hours case (final from, final to)) {
      final m = now.hour * 60 + now.minute;
      if (m < from || m >= to) return false;
    }
    return true;
  }

  Loop copyWith({
    String? title,
    String? line,
    String? why,
    String? next,
    String? goes,
    DateTime? due,
    Owner? owner,
    String? waitsOn,
    bool clearWaitsOn = false,
    bool? urgent,
    LoopState? state,
    String? lock,
  }) => Loop(
    id: id,
    kind: kind,
    whose: whose,
    title: title ?? this.title,
    line: line ?? this.line,
    when: when,
    why: why ?? this.why,
    next: next ?? this.next,
    goes: goes ?? this.goes,
    opened: opened,
    due: due ?? this.due,
    notBefore: notBefore,
    hours: hours,
    owner: owner ?? this.owner,
    waitsOn: clearWaitsOn ? null : (waitsOn ?? this.waitsOn),
    stakes: stakes,
    taps: taps,
    urgent: urgent ?? this.urgent,
    state: state ?? this.state,
    lock: lock ?? this.lock,
    private: private,
  );

  @override
  String toString() => 'Loop($id, $owner, $state)';
}

/// Something done for you or by your people, for the rolling line ("Ba’s 9:00 dose: taken.").
final class News {
  const News(this.at, this.whose, this.words);
  final DateTime at;
  final Whose whose;
  final String words;
}
