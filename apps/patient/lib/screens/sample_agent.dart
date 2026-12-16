// The sample world as the agent senses it (deep 19 §4): Priya's Tuesday, 8 December 2026, as signals. Today draws its
// brief from these through the agent's core (lib/agent) until the backend layer feeds it real ones. Every line is
// something a doctor wrote, a lab released, a clinic or pharmacy said, or Priya said: nothing is made up for the card.

import '../agent/agent.dart';
import 'sample.dart';

abstract final class SampleAgent {
  static const me = Whose('me', Sample.me, me: true);
  static const ba = Whose('ba', Sample.ba);

  static final _mehta = Sample.doctors.first.name;
  static final _desai = Sample.doctors[1].name;
  static final _amox = Sample.meds.first;

  /// Tuesday morning, 9:10: Priya hasn't marked her 9:00 dose, her token is in an hour, the lab released her blood
  /// test, the agent found her refill, and Ba marked her own dose.
  static final morning = DateTime(2026, 12, 8, 9, 10);

  /// When Priya last had the app open, the night before (G5 counts what changed since).
  static final lastSeen = DateTime(2026, 12, 7, 22);

  /// 9:50 that night: tonight's dose and an early token tomorrow.
  static final night = DateTime(2026, 12, 8, 21, 50);

  static DateTime _t(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m);

  static final List<Signal> _day = [
    VisitBooked(
      _t(7, 19, 30),
      me,
      doctor: _mehta,
      place: Sample.places.first.name,
      token: 14,
      time: _t(8, 10, 45),
      leaveBy: _t(8, 10, 30),
    ),
    Promised(
      _t(6, 20),
      ba,
      title: 'Book Ba’s eye checkup',
      said: 'I’ll book Ba’s eye checkup this week',
      by: _t(11, 18),
      goes: 'F1',
    ),
    DoseMoment(
      _t(8, 6, 30),
      me,
      due: _t(8, 9),
      moment: 'morning',
      meal: 'after breakfast',
      amount: _amox.amount,
      medicine: _amox.name,
      doctor: _amox.by,
    ),
    DoseMoment(
      _t(8, 6, 30),
      me,
      due: _t(8, 21, 30),
      moment: 'night',
      meal: 'after dinner',
      amount: _amox.amount,
      medicine: _amox.name,
      doctor: _amox.by,
    ),
    DoseMoment(
      _t(8, 6, 30),
      ba,
      due: _t(8, 9),
      moment: 'morning',
      meal: 'after breakfast',
      amount: '1 tablet',
      medicine: 'Morning tablets',
      doctor: _desai,
    ),
    StripLow(_t(8, 6, 30), me, medicine: _amox.name, doctor: _amox.by, left: 4, more: 6, runsOut: _t(10, 9)),
    ReportReleased(
      _t(8, 8, 40),
      me,
      test: 'blood test',
      lab: Sample.labs.first,
      doctor: _mehta,
      asked: _t(1, 11),
      values: 6,
    ),
    QueueMoved(_t(8, 9, 5), me, token: 14, ahead: 4, leaveBy: _t(8, 10, 20), road: 25),
    DoseMarked(_t(8, 9, 8), ba, due: _t(8, 9)),
  ];

  /// The pharmacy's answer to the agent's check (`stock.answer`).
  static final found = PharmacyFound(
    _t(8, 9, 9),
    me,
    medicine: _amox.name,
    pharmacy: Sample.pharmacies.first,
    openTill: 'open till 9 pm',
  );

  /// Priya's day with the pharmacy's answer in.
  static final day = AgentWorld([..._day, found]);

  /// The same morning a moment earlier: the agent is still checking pharmacies (TODAY-arriving).
  static final checking = AgentWorld(_day);

  /// That night: the night dose is still to come, and an early token with Dr Desai tomorrow.
  static final evening = AgentWorld([
    DoseMoment(
      _t(8, 6, 30),
      me,
      due: _t(8, 22, 30),
      moment: 'night',
      meal: 'after dinner',
      amount: _amox.amount,
      medicine: _amox.name,
      doctor: _amox.by,
    ),
    VisitBooked(
      _t(5, 12),
      me,
      doctor: _desai,
      place: Sample.places[1].name,
      token: 2,
      time: _t(9, 8, 15),
      leaveBy: _t(9, 7, 50),
    ),
  ]);
}
