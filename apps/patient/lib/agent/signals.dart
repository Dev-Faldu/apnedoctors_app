// What the agent senses (deep 19 §4). A signal is one thing that happened, with when and whose; the world (world.dart)
// turns the signals into open loops. Every field is something a doctor wrote, a lab printed, a clinic or pharmacy said,
// or the person said or did: nothing here is guessed.

import 'loops.dart';

sealed class Signal {
  const Signal(this.at, this.whose);
  final DateTime at;
  final Whose whose;
}

/// A dose moment on the day, as the doctor wrote it, laid out when the day's brief is written (MD17, MD1).
final class DoseMoment extends Signal {
  const DoseMoment(
    super.at,
    super.whose, {
    required this.due,
    required this.moment,
    required this.meal,
    required this.amount,
    required this.medicine,
    required this.doctor,
  });

  final DateTime due;

  /// "morning", "night".
  final String moment;

  /// "after breakfast".
  final String meal;

  /// "1 capsule", as written.
  final String amount;
  final String medicine;
  final String doctor;
}

/// A dose marked taken, on this phone or theirs.
final class DoseMarked extends Signal {
  const DoseMarked(super.at, super.whose, {required this.due});
  final DateTime due;
}

final class VisitBooked extends Signal {
  const VisitBooked(
    super.at,
    super.whose, {
    required this.doctor,
    required this.place,
    required this.token,
    required this.time,
    required this.leaveBy,
    this.road = true,
  });

  final String doctor;
  final String place;
  final int token;
  final DateTime time;
  final DateTime leaveBy;

  /// Whether [leaveBy] counts the road. Without a map service it's the clinic's own "be there by", and the agent says
  /// that instead (never a leaving time nobody worked out).
  final bool road;
}

/// The clinic's agent: the queue and the road moved (`queue.update`, deep 19 §10).
final class QueueMoved extends Signal {
  const QueueMoved(
    super.at,
    super.whose, {
    required this.token,
    required this.ahead,
    required this.leaveBy,
    required this.road,
  });
  final int token;
  final int ahead;
  final DateTime leaveBy;

  /// Minutes by road.
  final int road;
}

final class Seen extends Signal {
  const Seen(super.at, super.whose, {required this.token});
  final int token;
}

/// The doctor signed a plan: each test asked for and "come back in" becomes a loop of its own.
final class PlanSigned extends Signal {
  const PlanSigned(super.at, super.whose, {required this.doctor, this.tests = const [], this.comeBackDays});
  final String doctor;
  final List<String> tests;
  final int? comeBackDays;
}

final class TestBooked extends Signal {
  const TestBooked(super.at, super.whose, {required this.test, required this.lab, required this.slot});
  final String test;
  final String lab;
  final DateTime slot;
}

final class SampleTaken extends Signal {
  const SampleTaken(super.at, super.whose, {required this.test, required this.lab, required this.promised});
  final String test;
  final String lab;

  /// The lab's own promise for the report.
  final DateTime promised;
}

/// The lab's report, released (after the pathologist; a critical value goes to the doctor first).
final class ReportReleased extends Signal {
  const ReportReleased(
    super.at,
    super.whose, {
    required this.test,
    required this.lab,
    required this.doctor,
    required this.asked,
    required this.values,
  });

  final String test;
  final String lab;
  final String doctor;
  final DateTime asked;
  final int values;
}

final class ReportOpened extends Signal {
  const ReportOpened(super.at, super.whose, {required this.test});
  final String test;
}

/// A strip running low against what the doctor's plan still needs (only then: MD-11).
final class StripLow extends Signal {
  const StripLow(
    super.at,
    super.whose, {
    required this.medicine,
    required this.doctor,
    required this.left,
    required this.more,
    required this.runsOut,
  });

  final String medicine;
  final String doctor;
  final int left;

  /// How many more the course still needs, by the plan.
  final int more;
  final DateTime runsOut;
}

/// The agent's own check finished: a pharmacy near you has it (`stock.answer`).
final class PharmacyFound extends Signal {
  const PharmacyFound(super.at, super.whose, {required this.medicine, required this.pharmacy, required this.openTill});
  final String medicine;
  final String pharmacy;
  final String openTill;
}

/// Something the person said they'd do, understood from their words (deep 19 §4 I).
final class Promised extends Signal {
  const Promised(super.at, super.whose, {required this.title, required this.said, required this.by, this.goes});
  final String title;

  /// Their words, as said.
  final String said;
  final DateTime by;
  final String? goes;
}

/// The next morning's check-in after a visit (CI).
enum Feeling { better, same, worse }

final class CheckedIn extends Signal {
  const CheckedIn(super.at, super.whose, {required this.feeling, required this.doctor});
  final Feeling feeling;
  final String doctor;
}

/// The person did a loop's next step.
final class Acted extends Signal {
  const Acted(super.at, super.whose, {required this.loop});
  final String loop;
}

/// Not now, for good. Logged, never brought back (AG-08).
final class LetGo extends Signal {
  const LetGo(super.at, super.whose, {required this.loop});
  final String loop;
}
