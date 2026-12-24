// P10a, your practice by week: what the app reads from `my_practice_weeks` (PI-01–PI-04 on the server) and how a week
// is said. Counts only: there is no field for a patient, and the words never name one.
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/insights.dart';
import 'package:apnedoctors/screens/pro/pro6_account.dart' show AccountWords;

void main() {
  test('PI-01 the server’s weeks read as sent, oldest first, a missing wait kept as none', () {
    final weeks = practiceWeeksFrom([
      {
        'week': '2026-12-14',
        'booked': 12,
        'seen': 10,
        'missed': 1,
        'cancelled_by_patient': 1,
        'cancelled_by_you': 0,
        'follow_ups': 3,
        'wait_minutes': 14,
      },
      {'week': '2026-12-21', 'booked': 0, 'seen': 0, 'missed': 0, 'wait_minutes': null},
    ]);
    expect(weeks, hasLength(2));
    expect(weeks.first.week, DateTime(2026, 12, 14));
    expect((weeks.first.seen, weeks.first.missed, weeks.first.followUps, weeks.first.waitMinutes), (10, 1, 3, 14));
    expect(weeks.last.waitMinutes, isNull);
    expect(weeks.last.quiet, isTrue);
  });

  test('PI-02 anything that isn’t a week is dropped, never guessed', () {
    expect(practiceWeeksFrom(null), isEmpty);
    expect(practiceWeeksFrom('weeks'), isEmpty);
    expect(
      practiceWeeksFrom([
        {'week': 'soon'},
        {'seen': 4},
        7,
      ]),
      isEmpty,
    );
  });

  test('PI-03 a week is said in counts only', () {
    final w = PracticeWeek(
      week: DateTime(2026, 12, 21),
      booked: 9,
      seen: 6,
      missed: 1,
      cancelledByPatient: 1,
      cancelledByYou: 1,
      followUps: 1,
      waitMinutes: 11,
    );
    expect(
      AccountWords.weekLine(w),
      '6 seen · 1 didn’t come · 1 cancelled · 1 cancelled by you · 1 follow-up · wait about 11 min',
    );
    expect(AccountWords.weekLine(PracticeWeek(week: DateTime(2026, 12, 21), booked: 3, seen: 3)), '3 seen');
    expect(AccountWords.weekOf(DateTime(2026, 12, 21)), 'Week of 21 Dec');
    expect(AccountWords.waitMin(null), 'not yet');
  });

  test('PI-04 the memory stand-in gives the last weeks asked for, and fails like the server when offline', () async {
    final all = [for (var i = 0; i < 10; i++) PracticeWeek(week: DateTime(2026, 10, 19).add(Duration(days: 7 * i)))];
    final m = MemoryInsightsService(weeks: all);
    final got = await m.weeks(count: 4);
    expect(got.map((w) => w.week), all.sublist(6).map((w) => w.week));
    m.offline = true;
    await expectLater(m.weeks(), throwsA(isA<StateError>()));
    expect(m.reads, 2);
  });
}
