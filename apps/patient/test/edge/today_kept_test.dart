// TODAY-02 (plan/deep/02-home-and-ask.md): the brief can't be read now (offline, a phone just reopened): Today shows the
// last read kept on this phone, marked with its time, never an empty "nothing needs you". What's kept is exactly what the
// server sent, only for the person on this phone, and goes on sign out.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/kept_reads.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/today/today.dart';

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

/// Your morning ORS, as `my_medicines` sends it, read at 9:10 am in India.
const _medicines = {
  'today': '2026-12-01',
  'day': {'wake': 420, 'breakfast': 510, 'lunch': 810, 'dinner': 1230, 'sleep': 1380},
  'medicines': [
    {
      'key': 'rx:1',
      'source': 'doctor',
      'doctor': 'Asha Rao',
      'start_day': '2026-11-30',
      'start_minute': 600,
      'end_day': '2026-12-03',
      'item': {'id': '1', 'name': 'ORS sachet', 'amount': '1', 'unit': 'sachet', 'morning': true},
    },
  ],
  'doses': [],
};

class _Unreachable extends FakeMedsService {
  @override
  Future<MedsView> view({String? personId}) async => throw Exception('no connection');
}

void main() {
  test('TODAY-02 a read is kept exactly as sent, with when, and only your own medicines', () async {
    final store = MemoryLaunchStore();
    final kept = KeptReads(store, now: () => DateTime.utc(2026, 12, 1, 3, 40));
    final calls = <String>[];
    final meds = SupabaseMedsService.withRpc((fn, params) async {
      calls.add(fn);
      return _medicines;
    }, kept: kept);
    await meds.view();
    expect(kept.get('my_medicines')?.raw, _medicines);
    expect(kept.get('my_medicines')?.at, DateTime.utc(2026, 12, 1, 3, 40));
    // someone you manage: never kept as yours
    await store.setKeptReads(null);
    await meds.view(personId: 'ba');
    expect(kept.get('my_medicines'), isNull);
    final book = SupabaseBookService.withRpc((fn, params) async => <Object?>[], kept: kept);
    await book.visits();
    expect(kept.get('my_visits')?.raw, <Object?>[]);
    // sign out takes it all off the phone
    await clearPhone(store);
    expect(store.keptReads, isNull);
    expect(calls, ['my_medicines', 'my_medicines']);
  });

  test('TODAY-02 the line says from when: today, yesterday, or the day, in India’s time', () {
    final now = DateTime.utc(2026, 12, 1, 4, 30); // 10:00 am in India
    expect(TodayCopy.offlineAsOf(null, now), TodayCopy.offline);
    expect(
      TodayCopy.offlineAsOf(DateTime.utc(2026, 12, 1, 3, 40), now),
      'Can’t reach ApneDoctors right now. Showing what was read at 9:10 am.',
    );
    expect(
      TodayCopy.offlineAsOf(DateTime.utc(2026, 11, 30, 16, 0), now),
      'Can’t reach ApneDoctors right now. Showing what was read yesterday at 9:30 pm.',
    );
    expect(
      TodayCopy.offlineAsOf(DateTime.utc(2026, 11, 26, 6, 0), now),
      'Can’t reach ApneDoctors right now. Showing what was read on 26 Nov at 11:30 am.',
    );
  });

  testWidgets('TODAY-02 reopened offline: Today shows the dose from the last read, marked with its time', (
    tester,
  ) async {
    await withClock(_tuesday(), () async {
      final store = MemoryLaunchStore()
        ..openedBefore = true
        ..onboardingStep = 'done'
        ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false})
        ..keptReads = jsonEncode({
          'my_medicines': {'at': '2026-12-01T03:40:00Z', 'raw': _medicines},
        });
      await pumpFlow(
        tester,
        restore: true,
        signedIn: true,
        store: store,
        porcelainHome: true,
        meds: _Unreachable(),
        account: FakeAccountService(
          answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
        ),
      );
      await play(tester, 3);
      expect(find.text('Your morning dose'), findsOneWidget);
      expect(find.text('Can’t reach ApneDoctors right now. Showing what was read at 9:10 am.'), findsOneWidget);
      expect(find.text('Nothing needs you yet.'), findsNothing);
    });
  });
}
