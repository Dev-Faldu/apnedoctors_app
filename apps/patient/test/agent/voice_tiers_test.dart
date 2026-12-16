// When the agent speaks (deep 19 §7) and what it may do on its own (deep 19 §14, AP).
import 'package:apnedoctors/agent/agent.dart';
import 'package:flutter_test/flutter_test.dart';

const me = Whose('me', 'Priya', me: true);
DateTime t(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m);

Loop loop(String id, LoopKind kind, {String line = '', String lock = 'Something new is in.'}) => Loop(
  id: id,
  kind: kind,
  whose: me,
  title: id,
  line: line,
  when: '',
  why: '',
  next: '',
  opened: t(8, 6),
  lock: lock,
  private: const ['blood test', 'Neuberg Supratech', 'Dr Mehta'],
);

void main() {
  group('the voice', () {
    test('three counted nudges a day, then the brief; doses never count against it', () {
      final v = Voice();
      final reports = [for (var i = 0; i < 5; i++) v.speak(loop('r$i', LoopKind.report), Moment.released, t(8, 10, i))];
      expect([for (final s in reports) s.loud], [Loud.nudge, Loud.nudge, Loud.nudge, Loud.brief, Loud.brief]);
      expect(reports.last.because, 'budget');
      for (var i = 0; i < 5; i++) {
        expect(v.speak(loop('d$i', LoopKind.dose), Moment.due, t(8, 12, i)).loud, Loud.nudge);
      }
      expect(v.speak(loop('next day', LoopKind.report), Moment.released, t(9, 10)).loud, Loud.nudge);
    });

    test('never the same thing twice; a new line is a new thing', () {
      final v = Voice();
      final visit = loop('v', LoopKind.visit, line: '6 ahead');
      expect(v.speak(visit, Moment.moved, t(8, 9)).loud, Loud.live);
      final again = v.speak(visit, Moment.moved, t(8, 9, 1));
      expect(again.loud, Loud.none);
      expect(again.because, 'twice');
      expect(v.speak(visit.copyWith(line: '4 ahead'), Moment.moved, t(8, 9, 5)).loud, Loud.live);
    });

    test('AG-16 quiet hours send it to the brief; your turn still rings; only kinds let through sound', () {
      final v = Voice(const VoiceRules(ringThrough: {LoopKind.dose}));
      final night = t(8, 23, 15);
      final report = v.speak(loop('r', LoopKind.report), Moment.released, night);
      expect(report.loud, Loud.brief);
      expect(report.because, 'quiet');
      expect(report.lock, isNull, reason: 'nothing on the lock screen when it waits for the brief');
      expect(v.speak(loop('v', LoopKind.visit), Moment.yourTurn, night).loud, Loud.ring);
      expect(v.speak(loop('d', LoopKind.dose), Moment.due, night).loud, Loud.nudge);
      expect(Voice().speak(loop('d', LoopKind.dose), Moment.due, night).loud, Loud.brief);
      expect(const VoiceRules().quiet(t(8, 6, 29)), isTrue);
      expect(const VoiceRules().quiet(t(8, 6, 30)), isFalse);
    });

    test('RE-01 G16 the lock screen: private words only, "A note for you." when asked to say less', () {
      final report = loop('r', LoopKind.report);
      final said = Voice().speak(report, Moment.released, t(8, 10));
      expect(said.lock, 'Something new is in.');
      for (final w in report.private) {
        expect(said.lock!.toLowerCase(), isNot(contains(w.toLowerCase())));
      }
      expect(Voice.lockWords(report, Moment.released, sayLess: true), 'A note for you.');
      expect(Voice.lockWords(loop('v', LoopKind.visit), Moment.yourTurn, sayLess: false), 'It’s your turn.');
      expect(Voice.lockWords(loop('v', LoopKind.visit), Moment.yourTurn, sayLess: true), 'A note for you.');
    });

    test('how loud each moment is before the rules', () {
      expect(Voice.base(LoopKind.visit, Moment.opened), Loud.inbox);
      expect(Voice.base(LoopKind.visit, Moment.moved), Loud.live);
      expect(Voice.base(LoopKind.visit, Moment.yourTurn), Loud.ring);
      expect(Voice.base(LoopKind.refill, Moment.found), Loud.brief);
      expect(Voice.base(LoopKind.papers, Moment.answered), Loud.inbox);
      expect(Voice.base(LoopKind.promise, Moment.due), Loud.brief);
    });
  });

  group('the tiers', () {
    test('reading and preparing, and your own easy-to-undo steps, simply run', () {
      for (final a in [Act.rank, Act.find, Act.draft, Act.hold, Act.putTogether, Act.markDose, Act.remind]) {
        expect(Tiers.decide(a), Verdict.run, reason: a.name);
      }
    });

    test('tier 2 follows AP: Ask first asks, Allowed runs, Off never; a job you set to repeat runs', () {
      expect(Tiers.decide(Act.book), Verdict.ask);
      expect(Tiers.decide(Act.book, levels: {Job.book: Level.allowed}), Verdict.run);
      expect(Tiers.decide(Act.book, levels: {Job.book: Level.off}), Verdict.never);
      expect(Tiers.decide(Act.move, scheduled: true), Verdict.run);
      expect(Tiers.decide(Act.readRecords, levels: {Job.read: Level.off}, scheduled: true), Verdict.never);
    });

    test('AP-01 a teen books at Ask first at most, whatever the setting', () {
      expect(Tiers.decide(Act.book, teen: true, levels: {Job.book: Level.allowed}), Verdict.ask);
      expect(Tiers.decide(Act.book, teen: true, scheduled: true), Verdict.ask);
    });

    test('sharing, messaging a doctor and money always ask; a teen needs a parent’s okay first', () {
      const all = {Job.read: Level.allowed, Job.pay: Level.allowed, Job.message: Level.allowed};
      for (final a in [Act.share, Act.messageDoctor, Act.pay, Act.order, Act.cancelWithFee]) {
        expect(Tiers.decide(a, levels: all), Verdict.ask, reason: a.name);
        expect(Tiers.decide(a, levels: all, teen: true), Verdict.needsParent, reason: a.name);
        expect(Tiers.decide(a, levels: all, teen: true, parentOkay: true), Verdict.ask, reason: a.name);
      }
      expect(Tiers.decide(Act.pay, levels: {Job.pay: Level.off}), Verdict.never);
    });

    test('AG-17 a scheduled job stops before a tier 3 or 4 step and asks', () {
      expect(Tiers.decide(Act.sendRx, scheduled: true), Verdict.ask);
      expect(Tiers.decide(Act.pay, scheduled: true), Verdict.ask);
    });

    test('clinical and forever things are never the agent’s, and nothing runs for someone who hasn’t agreed', () {
      for (final a in [Act.writeMedicine, Act.changeDose, Act.diagnose, Act.deleteRecords, Act.sign]) {
        expect(Tiers.of(a), 5);
        expect(
          Tiers.decide(a, levels: {for (final j in Job.values) j: Level.allowed}, scheduled: true),
          Verdict.never,
          reason: a.name,
        );
      }
      expect(Tiers.decide(Act.markDose, agreed: false), Verdict.never);
      expect(Tiers.decide(Act.book, agreed: false, levels: {Job.book: Level.allowed}), Verdict.never);
    });

    test('every action has a tier and AP starts at Ask first everywhere', () {
      for (final a in Act.values) {
        expect(Tiers.of(a), inInclusiveRange(0, 5));
      }
      expect(Tiers.askFirstEverywhere.values.toSet(), {Level.askFirst});
      expect(Tiers.askFirstEverywhere.keys.toSet(), Job.values.toSet());
    });
  });
}
