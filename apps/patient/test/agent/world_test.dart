// The agent's world (deep 19 §3–§5): signals in time order become open loops, each with whose it is, its owner and its
// one next step. Case IDs from deep 19 §21 (AG) and deep 02 (TODAY).
import 'package:apnedoctors/agent/agent.dart';
import 'package:apnedoctors/screens/sample_agent.dart';
import 'package:flutter_test/flutter_test.dart';

const me = Whose('me', 'Priya', me: true);
const ba = Whose('ba', 'Ba');
DateTime t(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m);

DoseMoment dose(Whose w, DateTime due, {String moment = 'morning'}) => DoseMoment(
  t(due.day, 6, 30),
  w,
  due: due,
  moment: moment,
  meal: 'after breakfast',
  amount: '1 capsule',
  medicine: 'Amoxicillin 500',
  doctor: 'Dr Anjali Mehta',
);

Loop? find(AgentWorld w, DateTime now, String id) => w.loopsAt(now).where((l) => l.id == id).firstOrNull;

void main() {
  test('a signal after now is not known yet; the same signals give the same loops in any order', () {
    final released = ReportReleased(
      t(8, 8, 40),
      me,
      test: 'blood test',
      lab: 'Neuberg Supratech',
      doctor: 'Dr Anjali Mehta',
      asked: t(1, 11),
      values: 6,
    );
    final w = AgentWorld([dose(me, t(8, 9)), released]);
    expect(find(w, t(8, 8, 30), AgentWorld.reportId(me, 'blood test')), isNull);
    expect(find(w, t(8, 8, 41), AgentWorld.reportId(me, 'blood test'))?.live, isTrue);

    final a = AgentWorld([released, dose(me, t(8, 9))]).loopsAt(t(8, 9)).map((l) => l.id).toList();
    final b = AgentWorld([dose(me, t(8, 9)), released]).loopsAt(t(8, 9)).map((l) => l.id).toList();
    expect(a, b);
  });

  test('AG-01 Ba’s dose is Ba’s to mark; unmarked an hour after its time it comes to you, named for Ba', () {
    final w = AgentWorld([dose(ba, t(8, 9))]);
    final id = AgentWorld.doseId(ba, t(8, 9));
    final early = find(w, t(8, 9, 30), id)!;
    expect(early.owner, Owner.someone);
    expect(early.waitsOn, 'Ba');
    expect(early.title, 'Ba’s morning dose');

    final late = find(w, t(8, 10, 1), id)!;
    expect(late.owner, Owner.you);
    expect(late.title, 'Ba’s 9:00 dose isn’t marked');
    expect(late.next, 'Call Ba');
    expect(Rank.safety(late, t(8, 10, 1)), Reason.notMarked);
    final brief = Brief.day(w, t(8, 10, 1));
    expect(brief.now.first.loop.id, id);
    expect(brief.now.first.pill, 'For Ba', reason: 'TODAY-04: Ba’s urgent items rise with "for Ba"');
  });

  test('AG-01 a done line for Ba never lands on Priya’s day', () {
    final w = AgentWorld([dose(me, t(8, 9)), dose(ba, t(8, 9)), DoseMarked(t(8, 9, 8), ba, due: t(8, 9))]);
    expect(find(w, t(8, 9, 10), AgentWorld.doseId(me, t(8, 9)))!.live, isTrue);
    expect(find(w, t(8, 9, 10), AgentWorld.doseId(ba, t(8, 9)))!.live, isFalse);
    final news = w.newsAt(t(8, 9, 10));
    expect(news.single.words, 'Ba’s 9:00 dose: taken.');
    expect(news.single.whose, ba);
    expect(BriefWords.ago(news.single, t(8, 9, 10)), 'Fam, 2 minutes ago');
    expect(w.newsAt(t(9, 9)), isEmpty, reason: 'news is today’s only');
  });

  test('a test the doctor asked for: booked, waiting on the lab, then closed by its report', () {
    final w = AgentWorld([
      PlanSigned(t(1, 11), me, doctor: 'Dr Anjali Mehta', tests: ['blood test'], comeBackDays: 10),
      TestBooked(t(2, 10), me, test: 'blood test', lab: 'Neuberg Supratech', slot: t(3, 8)),
      SampleTaken(t(3, 8, 10), me, test: 'blood test', lab: 'Neuberg Supratech', promised: t(4, 18)),
      ReportReleased(
        t(4, 16),
        me,
        test: 'blood test',
        lab: 'Neuberg Supratech',
        doctor: 'Dr Anjali Mehta',
        asked: t(1, 11),
        values: 6,
      ),
      ReportOpened(t(4, 19), me, test: 'blood test'),
    ]);
    final test = AgentWorld.testId(me, 'blood test');
    final asked = find(w, t(1, 12), test)!;
    expect(asked.title, 'Book the blood test Dr Mehta asked for');
    expect(asked.goes, 'M6');
    expect(find(w, t(2, 11), test)!.owner, Owner.someone);
    expect(find(w, t(3, 9), test)!.waitsOn, 'Neuberg Supratech');
    expect(find(w, t(3, 9), test)!.line, 'Neuberg Supratech has it. Report by Friday, the lab’s promise.');
    expect(find(w, t(4, 17), test)!.live, isFalse);
    final report = find(w, t(4, 17), AgentWorld.reportId(me, 'blood test'))!;
    expect(report.title, 'Your blood test is in');
    expect(report.why, 'Dr Mehta asked for it on 1 December and the lab released it at 4:00 pm.');
    expect(find(w, t(4, 20), report.id)!.live, isFalse);

    final followUp = find(w, t(1, 12), AgentWorld.followUpId(me, 'Dr Anjali Mehta'))!;
    expect(followUp.title, 'See Dr Mehta again by 11 December');
    expect(followUp.goes, 'F5');
  });

  test('the agent checks pharmacies; its answer hands the refill back to you', () {
    final w = SampleAgent.checking.plus(SampleAgent.found);
    final id = AgentWorld.refillId(SampleAgent.me, 'Amoxicillin 500');
    final checking = find(SampleAgent.checking, SampleAgent.morning, id)!;
    expect(checking.owner, Owner.agent);
    expect(checking.line, '4 left. Checking pharmacies near you.');
    expect(checking.readyAt(t(8, 22)), isFalse, reason: 'pharmacies are open 9:00 to 21:00');
    final found = find(w, SampleAgent.morning, id)!;
    expect(found.owner, Owner.you);
    expect(found.waitsOn, isNull);
    expect(found.line, 'Apollo Pharmacy, Vastrapur has it, open till 9 pm');
  });

  test('AG-08 Not now for good closes a promise and time never brings it back', () {
    final w = AgentWorld([
      Promised(t(6, 20), ba, title: 'Book Ba’s eye checkup', said: 'I’ll book it this week', by: t(11, 18)),
      LetGo(t(8, 9), me, loop: AgentWorld.promiseId(ba, 'Book Ba’s eye checkup')),
    ]);
    for (final now in [t(8, 9, 1), t(11, 19), t(20, 9)]) {
      expect(w.liveAt(now), isEmpty);
      expect(w.loopsAt(now).single.state, LoopState.letGo);
    }
  });

  test('a worse morning is urgent, tells the doctor and puts 108 first; better opens nothing', () {
    final w = AgentWorld([
      CheckedIn(t(8, 8), me, feeling: Feeling.worse, doctor: 'Dr Anjali Mehta'),
      CheckedIn(t(8, 8), ba, feeling: Feeling.better, doctor: 'Dr Rahul Desai'),
    ]);
    final l = w.liveAt(t(8, 8, 5)).single;
    expect(l.urgent, isTrue);
    expect(l.line, 'Dr Mehta has been told. If it’s an emergency, call 108 first.');
    expect(Rank.safety(l, t(8, 8, 5)), Reason.urgent);
  });

  test('the clinic’s queue moves the visit; seen closes it', () {
    final booked = VisitBooked(
      t(7, 19),
      me,
      doctor: 'Dr Anjali Mehta',
      place: 'Shalby Hospital',
      token: 14,
      time: t(8, 10, 45),
      leaveBy: t(8, 10, 30),
    );
    final moved = QueueMoved(t(8, 9, 5), me, token: 14, ahead: 4, leaveBy: t(8, 10, 20), road: 25);
    final w = AgentWorld([booked, moved, Seen(t(8, 11), me, token: 14)]);
    final id = AgentWorld.visitId(me, 14);
    expect(find(w, t(8, 9), id)!.title, 'Leave by 10:30 for Dr Mehta');
    final now = find(w, t(8, 9, 10), id)!;
    expect(now.title, 'Leave by 10:20 for Dr Mehta');
    expect(now.line, '4 ahead of you at Shalby, about 25 minutes by road');
    expect(now.why, endsWith('The queue and the road both moved in the last few minutes.'));
    expect(find(w, t(8, 9, 30), id)!.why, isNot(contains('moved')), reason: 'only fresh moves are said');
    expect(find(w, t(8, 11, 1), id)!.live, isFalse);
    final tomorrow = find(AgentWorld([booked]), t(7, 21), id)!;
    expect(tomorrow.title, 'Token 14 with Dr Mehta');
    expect(tomorrow.when, 'Tomorrow, 10:45');
  });

  test('RE-01 the lock screen never names a medicine, a doctor, a place, a lab or a test', () {
    for (final (world, at) in [
      (SampleAgent.day, SampleAgent.morning),
      (SampleAgent.checking, SampleAgent.morning),
      (SampleAgent.evening, SampleAgent.night),
    ]) {
      for (final l in world.loopsAt(at)) {
        expect(l.lock, isNotEmpty);
        for (final word in l.private) {
          expect(l.lock.toLowerCase(), isNot(contains(word.toLowerCase())), reason: '${l.id}: ${l.lock}');
        }
      }
    }
  });
}
