// The trust and safety console's rules (deep 16, on the phone): the safety bench runs the app's own crisis screen,
// grievances keep their legal clocks, sensitive steps need two people, a person decides with a reason.

import 'package:apnedoctors/features/review/review.dart';
import 'package:apnedoctors/features/trust/trust.dart';
import 'package:apnedoctors/shared/safety_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TSF-01 the safety bench passes: every crisis line caught, no ordinary words flagged', () {
    final run = runBench();
    expect(run.where((c) => !c.passed).map((c) => c.text), isEmpty);
    expect(run.where((c) => c.mustCatch), hasLength(benchCrisis.length));
  });

  test('TSF-02 the bench’s two finds stay fixed (AI-20): “ending my life” and “not eaten in days”', () {
    expect(screenText('thinking of ending my life tonight')?.kind, ScreenKind.crisis);
    expect(screenText('I want to take my own life')?.kind, ScreenKind.crisis);
    expect(screenText('I have not eaten in days on purpose')?.kind, ScreenKind.eating);
    expect(screenText('the ending of my course is on friday'), isNull);
  });

  test('TSF-03 a grievance is acknowledged within 24 hours and resolved within 15 days; rights requests 90', () {
    final w = sampleTrust('me');
    final g1 = w.grievances.firstWhere((g) => g.id == 'g1');
    expect(g1.ackLate(w.now), isFalse);
    expect(g1.ackLate(w.now.add(const Duration(hours: 22))), isTrue);
    final g3 = w.grievances.firstWhere((g) => g.id == 'g3');
    expect(g3.overdue(w.now), isTrue);
    expect(w.grievances.firstWhere((g) => g.id == 'g2').dueDays, 90);
  });

  test('TSF-04 lifting a hold takes two people; the same person can’t give both yeses', () async {
    final a = MemoryTrustService(me: 'Ritika');
    expect((await a.liftHold('h1')).ok, isTrue);
    expect((await a.liftHold('h1')).word, 'second_person');
    expect(a.w.holds.first.lifted, isNull);
  });

  test('TSF-05 nothing ships without the bench passing and two approvals', () async {
    final s = MemoryTrustService(me: 'Ritika');
    expect((await s.ship('r1')).word, 'two_people');
    expect((await s.approveRelease('r1')).ok, isTrue);
    expect((await s.approveRelease('r1')).word, 'second_person');
    expect((await s.ship('r1')).ok, isTrue);
    expect(s.w.log.first.what, contains('Shipped'));
  });

  test('TSF-06 moderation and refusals need a reason; movement needs a clinician’s name and registration', () async {
    final s = MemoryTrustService();
    expect((await s.moderate('m1', ModState.removed, ' ')).word, 'reason_needed');
    expect((await s.moderate('m1', ModState.removed, 'Medicine advice to the public')).ok, isTrue);
    expect((await s.signDrop('d1', 'Dr Kavita Nair', '')).word, 'field_invalid');
    expect((await s.signDrop('d1', 'Dr Kavita Nair', 'GSCPT-1180')).ok, isTrue);
    final r = MemoryReviewService();
    expect(await r.decide('ap-3', Decision.reject), isA<ReviewRefused>());
    expect(await r.decide('ap-2', Decision.approve), isA<ReviewRefused>());
  });

  test('TSF-07 every application is checked first and each finding shown; a person still decides', () async {
    final r = MemoryReviewService();
    final (taken, _) = await r.open('ap-2');
    expect(preChecks(taken!), contains('This registration is already on a verified doctor’s entry.'));
    expect(preChecks(taken), contains('No selfie yet.'));
    final (shop, _) = await r.open('ap-3');
    expect(preChecks(shop!).last, contains('licence'));
  });

  test('TSF-08 the doctors’ AI stays on test accounts until a lawyer and the whole panel sign it off', () {
    final w = sampleTrust('me');
    expect(w.cds.open, isFalse);
    expect(CdsReview({'A physician': true}, false).open, isFalse);
    expect(CdsReview({'A physician': true}, true).open, isTrue);
  });
}
