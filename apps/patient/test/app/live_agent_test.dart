// The agent's world from a real account (lib/app/live_agent.dart): visits, today's medicine moments and running plans
// become the agent's signals, with nothing made up (TODAY-01 … TODAY-05, AG-01, AG-21).
import 'package:apnedoctors/agent/agent.dart';
import 'package:apnedoctors/app/live_agent.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pad/rx.dart' show RunningPlan;
import 'package:flutter_test/flutter_test.dart';

import '../support/book_driver.dart';
import '../support/meds_driver.dart';
import '../support/pad_driver.dart' show rxOf;

void main() {
  // 10:00 am in India
  final now = bookNow;
  final india = ist(now);
  Loop only(LiveAgentRead r, String id) => r.world.liveAt(india).singleWhere((l) => l.id == id);

  test('LA-01 a token today says when to be there (15 minutes before, never a made-up leaving time) and where; '
      'tomorrow, the token and day', () {
    final me = const Whose('me', 'Priya', me: true);
    final r = liveAgentFrom(
      now: now,
      first: 'Priya',
      visits: [
        visitOf(ashaRao(), now.add(const Duration(hours: 2)), token: 7),
        visitOf(kiranDesai(), now.add(const Duration(days: 1, hours: 8)), id: 'v2', token: 3),
        visitOf(ashaRao(), now.subtract(const Duration(days: 1)), id: 'v3', token: 9, status: VisitStatus.done),
        visitOf(kiranDesai(), now.add(const Duration(days: 2)), id: 'v4', token: 4, status: VisitStatus.cancelled),
      ],
    );
    final today = only(r, AgentWorld.visitId(me, 7));
    expect(today.title, 'Be there by 11:45 for Asha Rao', reason: 'no map service: no road time is worked out');
    expect(today.line, 'At ${raoClinic.name}');
    expect(today.when, 'Token 7 at 12:00');
    final tomorrow = only(r, AgentWorld.visitId(me, 3));
    expect(tomorrow.title, 'Token 3 with Kiran Desai');
    expect(tomorrow.when, startsWith('Tomorrow, '));
    expect(tomorrow.line, 'Be there by 5:45, at Desai Skin Care.');
    expect(
      r.world.liveAt(india).where((l) => l.kind == LoopKind.visit),
      hasLength(2),
      reason: 'seen and cancelled: gone',
    );
    expect(r.visits[today.id]?.id, 'visit-1', reason: 'the card opens that very visit');
    expect(today.lock, isNot(contains('Rao')), reason: 'the lock screen never names a doctor or place');
  });

  test('LA-02 a token for someone you manage is theirs, by name', () {
    final r = liveAgentFrom(
      now: now,
      first: 'Priya',
      visits: [visitOf(ashaRao(), now.add(const Duration(hours: 1)), token: 5, personId: 'p-ba', name: 'Kamla')],
    );
    final l = r.world.liveAt(india).single;
    expect(l.whose.me, isFalse);
    expect(l.whose.name, 'Kamla');
  });

  test('LA-03 today’s medicines: a card per moment in the doctor’s words, never named on the lock screen', () async {
    final meds = FakeMedsService(medicines: [docMed(orsItem)]);
    final r = liveAgentFrom(now: now, first: 'Priya', meds: await meds.view());
    final doses = r.world.liveAt(india).where((l) => l.kind == LoopKind.dose).toList();
    expect(doses, hasLength(3), reason: 'ORS three times a day: breakfast, lunch, dinner');
    for (final l in doses) {
      expect(l.line, '1 sachet, as Asha Rao wrote');
      expect(l.why, startsWith('Asha Rao’s plan has a '));
      expect(l.lock, isNot(contains('ORS')));
      expect(l.private, contains('ORS sachet'));
      final d = r.doses[l.id]!;
      expect(d.keys, ['rx:i-ors']);
      expect(d.day, istDay(now));
    }
    // breakfast marked: that card is done, the others stay
    await meds.log('rx:i-ors', istDay(now), Slot.morning, DoseStatus.taken, at: now);
    final again = liveAgentFrom(now: now, first: 'Priya', meds: await meds.view());
    expect(again.world.liveAt(india).where((l) => l.kind == LoopKind.dose), hasLength(2));
  });

  test(
    'LA-04 two medicines at one moment from two doctors: “2 medicines, as your doctor wrote”, a capital to start',
    () async {
      final meds = FakeMedsService(
        medicines: [
          docMed(orsItem),
          docMed(cetItem, doctor: 'Kiran Desai'),
        ],
      );
      final r = liveAgentFrom(now: now, first: 'Priya', meds: await meds.view());
      final night = r.world.liveAt(india).singleWhere((l) => l.kind == LoopKind.dose && l.title.contains('night'));
      expect(night.line, '2 medicines, as your doctor wrote');
      expect(night.why, 'Your doctor’s plan has a night dose any time around dinner.');
      expect(r.doses[night.id]!.keys, unorderedEquals(['rx:i-ors', 'rx:i-cet']));
    },
  );

  test('LA-04b two medicines with different food rules: the meal alone, never one medicine’s rule for both', () async {
    final meds = FakeMedsService(
      medicines: [
        docMed(cetItem),
        docMed(paraItem.copyWith(schedule: 'fixed', night: true)),
      ],
    );
    final r = liveAgentFrom(now: now, first: 'Priya', meds: await meds.view());
    final night = r.world.liveAt(india).singleWhere((l) => l.kind == LoopKind.dose && l.title.contains('night'));
    expect(night.when, endsWith(', around dinner'));
  });

  test('LA-05 later: the moment waits till then; a when-needed medicine never makes a card', () async {
    final meds = FakeMedsService(medicines: [docMed(cetItem), docMed(paraItem)]);
    await meds.log('rx:i-cet', istDay(now), Slot.night, DoseStatus.later, at: now.add(const Duration(minutes: 30)));
    final r = liveAgentFrom(now: now, first: 'Priya', meds: await meds.view());
    final doses = r.world.loopsAt(india).where((l) => l.kind == LoopKind.dose).toList();
    expect(doses, hasLength(1), reason: 'paracetamol is when needed: no card');
    expect(doses.single.due, india.add(const Duration(minutes: 30)));
  });

  test('LA-06 a signed plan: the test to book and the visit by its day; booked again with that doctor, it closes', () {
    final signed = now.subtract(const Duration(days: 2));
    final seen = visitOf(ashaRao(), signed.subtract(const Duration(hours: 1)), status: VisitStatus.done);
    final plan = (
      RunningPlan(visitId: 'visit-1', signedAt: signed, doctor: 'Asha Rao'),
      rxOf(tests: const ['CBC'], reviewDays: 7, signedAt: signed),
    );
    final r = liveAgentFrom(now: now, first: 'Priya', visits: [seen], plans: [plan]);
    final me = const Whose('me', 'Priya', me: true);
    expect(only(r, AgentWorld.testId(me, 'CBC')).title, 'Book the CBC Asha Rao asked for');
    final follow = only(r, AgentWorld.followUpId(me, 'Asha Rao'));
    expect(follow.title, startsWith('See Asha Rao again by'));
    expect(r.doctors[follow.id], 'doc-asha', reason: 'Find a time opens that doctor');

    final again = liveAgentFrom(
      now: now,
      first: 'Priya',
      visits: [
        seen,
        visitOf(ashaRao(), now.add(const Duration(days: 3)), id: 'v9', token: 2),
      ],
      plans: [plan],
    );
    expect(again.world.liveAt(india).where((l) => l.kind == LoopKind.followUp), isEmpty);
  });

  test('LA-07 nothing real yet: an empty world, and Today says nothing needs you', () {
    final r = liveAgentFrom(now: now, first: 'Priya');
    expect(r.world.liveAt(india), isEmpty);
    expect(BriefWords.count(Brief.day(r.world, india, adult: true)), 'Nothing needs you yet.');
  });
}
