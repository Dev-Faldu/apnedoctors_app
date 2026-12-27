// What the agent knows of a real person (deep 19 §3): their own visits, today's medicine moments and their doctors'
// running plans, read from the account and turned into the agent's signals. Pure: the same reads at the same moment give
// the same world, so Today, the tests and a second phone agree. Nothing is made up: no road minutes without a map
// service, no "checking pharmacies" without pharmacies, no dose a doctor didn't write.
//
// Times: the agent reads `.hour` and `.day`, so every instant becomes India's wall clock (`ist`, UTC-flagged) before it
// goes in, and Today asks the agent at India's now (`indiaTime`).
import '../agent/agent.dart';
import '../features/book/book.dart' show Visit, VisitStatus, ist, istDay;
import '../features/meds/meds.dart';
import '../features/pad/rx.dart' show Prescription, RunningPlan;

/// The doses one of Today's dose cards stands for, so Taken, Later and Undo keep exactly those (TODAY-05).
class LiveDose {
  const LiveDose({required this.keys, required this.day, required this.slot});

  /// The medicines of this moment still to mark.
  final List<String> keys;

  /// The India day and the moment.
  final DateTime day;
  final Slot slot;
}

/// The agent's world, and where each of its loops leads in the real app.
class LiveAgentRead {
  const LiveAgentRead(
    this.world, {
    this.doses = const {},
    this.visits = const {},
    this.doctors = const {},
    this.wake,
    this.sleep,
  });

  /// Nothing known yet, or nothing real: Today's brief stays empty and says so.
  static final empty = LiveAgentRead(AgentWorld(const []));

  final AgentWorld world;

  /// A dose loop's id → the doses it marks.
  final Map<String, LiveDose> doses;

  /// A visit loop's id → the visit (its live place in line).
  final Map<String, Visit> visits;

  /// A follow-up loop's id → the doctor to book again.
  final Map<String, String> doctors;

  /// Your own day's wake and sleep, minutes from midnight (MD17), when you've set it: Today's night follows it.
  final int? wake;
  final int? sleep;
}

/// The person's own reads at [now], as the agent's signals.
LiveAgentRead liveAgentFrom({
  required DateTime now,
  required String first,
  List<Visit> visits = const [],
  MedsView? meds,
  List<(RunningPlan, Prescription?)> plans = const [],
}) {
  final at = ist(now);
  final me = Whose('me', first.isEmpty ? 'You' : first, me: true);
  final signals = <Signal>[];
  final doses = <String, LiveDose>{};
  final byVisit = <String, Visit>{};
  final doctors = <String, String>{};

  Whose whoseOf({required bool self, String? id, required String name}) =>
      self ? me : Whose(id ?? 'someone:$name', name.isEmpty ? 'Them' : name);

  // ---- visits still to come: the token at its own time, and when to be there (the server's own rule: 15 minutes
  // before); no map service yet, so no leaving time (`road: false`) and no QueueMoved
  for (final v in visits) {
    if (!v.upcoming(now)) continue;
    final w = whoseOf(self: v.forSelf, id: v.personId, name: v.visitorName);
    final by = v.live?.beThereBy ?? v.startsAt.subtract(const Duration(minutes: 15));
    signals.add(
      VisitBooked(
        at,
        w,
        doctor: v.doctor.fullName,
        place: v.place.name,
        token: v.token,
        time: ist(v.startsAt),
        leaveBy: ist(by),
        road: false,
      ),
    );
    byVisit[AgentWorld.visitId(w, v.token)] = v;
  }

  // ---- today's medicine moments: one card a moment, naming only what the doctor wrote
  if (meds != null) {
    final day = istDay(now);
    for (final m in momentsOn(meds, day, now)) {
      if (m.state == MomentState.done || m.slot == Slot.needed) continue;
      final open = [
        for (final (med, dose) in m.meds)
          if (dose == null || dose.status == DoseStatus.later) med,
      ];
      if (open.isEmpty) continue;
      final due = ist(m.state == MomentState.later && m.until != null ? m.until! : atMinute(day, m.minute));
      final item0 = open.first.item;
      final doctorsHere = {for (final med in open) ?med.by};
      signals.add(
        DoseMoment(
          at,
          me,
          due: due,
          moment: switch (m.slot) {
            Slot.morning => 'morning',
            Slot.afternoon => 'afternoon',
            _ => 'night',
          },
          // each medicine's own food rule; two with different rules: the meal alone (each card says its own)
          meal: open.every((med) => med.item.food == item0.food)
              ? MedCopy.foodWord(item0.food, m.slot)
              : 'around ${MedCopy.mealLower(m.slot)}',
          // a dose in steps: that day's step (MD7)
          amount: open.length == 1 ? open.first.doseOn(day) : '${open.length} medicines',
          medicine: [for (final med in open) med.item.name].join(', '),
          doctor: doctorsHere.length == 1 ? doctorsHere.first : 'your doctor',
        ),
      );
      doses[AgentWorld.doseId(me, due)] = LiveDose(keys: [for (final med in open) med.key], day: day, slot: m.slot);
    }
  }

  // ---- what the doctor asked for when they signed: a test to book, a visit by a day
  for (final (p, rx) in plans) {
    final w = whoseOf(self: p.forSelf, id: 'plan:${p.visitorName}', name: p.visitorName);
    final signed = ist(p.signedAt);
    if (signed.isAfter(at)) continue;
    signals.add(PlanSigned(signed, w, doctor: p.doctor, tests: rx?.tests ?? const [], comeBackDays: rx?.reviewDays));
    if (rx?.reviewDays == null) continue;
    final loop = AgentWorld.followUpId(w, p.doctor);
    final from = [
      for (final v in visits)
        if (v.id == p.visitId) v,
    ];
    if (from.isEmpty) continue;
    final doctorId = from.first.doctor.id;
    doctors[loop] = doctorId;
    // booked again with the same doctor after they signed: that follow-up is done
    final again = visits.any(
      (v) => v.doctor.id == doctorId && v.startsAt.isAfter(p.signedAt) && v.status != VisitStatus.cancelled,
    );
    if (again) signals.add(Acted(at, w, loop: loop));
  }

  return LiveAgentRead(
    AgentWorld(signals),
    doses: doses,
    visits: byVisit,
    doctors: doctors,
    wake: meds?.day?.wake,
    sleep: meds?.day?.sleep,
  );
}

/// India's wall clock for a moment, as the agent reads it.
DateTime indiaNow(DateTime now) => ist(now);
