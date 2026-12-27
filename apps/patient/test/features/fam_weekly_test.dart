// WEEKLY (FWF-01 … FWF-03): the call names the deployed function with exactly its arguments; what the server sends is
// read as it sends it; a week of doses is counted with the two weeks' own rules, numbers only.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/fam/fam.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pad/rx.dart' show RxItem;

import '../support/meds_driver.dart';
import '../support/returning_driver.dart' show bookNow;

void main() {
  test('FWF-01 the week is read from the deployed fam_weekly, with no arguments', () {
    final migration = File('../../supabase/migrations/20261227110000_fam_weekly.sql').readAsStringSync();
    expect(migration, contains('create function public.fam_weekly()'));
    expect(migration, contains('grant execute on function public.fam_weekly() to authenticated'));
    final app = File('lib/features/fam/fam.dart').readAsStringSync();
    expect(RegExp(r"_rpc\('fam_weekly'\)").hasMatch(app), isTrue, reason: 'called with nothing else');
  });

  test('FWF-02 what fam_weekly sends, read as it sends it', () {
    final w = FamWeek.fromReply({
      'today': '2026-12-27',
      'from': '2026-12-21',
      'people': [
        {
          'kind': 'shares',
          'id': 'l1',
          'name': 'Papa',
          'relation': 'father',
          'shares': ['okay', 'records'],
          'okay_days': 5,
          'visits': null,
          'medicines': null,
          'records': {'added': 2},
        },
        {
          'kind': 'managed',
          'id': 'p1',
          'name': 'Ba',
          'relation': 'grandmother',
          'visits': {
            'seen': 1,
            'next': {'starts_at': '2026-12-29T05:00:00Z', 'doctor': 'Asha Rao'},
          },
          'medicines': {'today': '2026-12-27', 'day': null, 'medicines': <Object?>[], 'doses': <Object?>[]},
          'records': {'added': 0},
        },
        {'kind': 'shares', 'id': 'l2', 'name': 'Kiran', 'relation': 'friend', 'shares': <Object?>[]},
        'not a person',
      ],
    }, fallbackToday: DateTime.utc(2026, 1, 1))!;
    expect((w.from, w.today), (DateTime.utc(2026, 12, 21), DateTime.utc(2026, 12, 27)));
    expect(w.people.length, 3);
    final papa = w.people[0];
    expect((papa.managed, papa.okayDays, papa.papersAdded, papa.visitsSeen, papa.meds), (false, 5, 2, null, null));
    final ba = w.people[1];
    expect((ba.managed, ba.visitsSeen, ba.next?.doctor, ba.papersAdded, ba.okayDays), (true, 1, 'Asha Rao', 0, null));
    expect(ba.meds!.medicines, isEmpty);
    expect(w.people[2].empty, isTrue, reason: 'shares none of what the week reads');
  });

  test('FWF-03 a week of doses counted as the two weeks draws them: taken, later, skipped, not marked', () {
    const item = RxItem(id: 'i1', name: 'Amlodipine 5 mg', morning: true);
    final m = docMed(item, daysAgo: 10);
    final today = istDay(bookNow);
    final d = MedDay.defaults;
    DateTime on(int ago, int late) => atMinute(today.subtract(Duration(days: ago)), d.moment(Slot.morning) + late);
    Dose dose(int ago, DoseStatus s, {int late = 0}) => Dose(
      id: 'd$ago',
      key: m.key,
      day: today.subtract(Duration(days: ago)),
      slot: Slot.morning,
      status: s,
      at: on(ago, late),
    );
    final v = MedsView(
      today: today,
      day: d,
      medicines: [m],
      doses: [
        dose(1, DoseStatus.taken),
        dose(2, DoseStatus.taken, late: 180),
        dose(3, DoseStatus.skipped),
        dose(9, DoseStatus.taken), // outside the week
      ],
    );
    final now = atMinute(today, d.moment(Slot.night) + 60);
    final w = weekCount(v, now);
    expect(w, (taken: 1, late: 1, skipped: 1, open: 4), reason: 'today and three more days not marked');
    expect(twoWeeks(v, now, days: 7).length, 7);
    expect(twoWeeks(v, now).length, 14, reason: 'the two weeks still two weeks');
  });
}
