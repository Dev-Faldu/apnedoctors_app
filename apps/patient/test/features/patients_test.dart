// PLIST's list on the phone (deep 11): what the server sends, needs first, search (PL-01–PL-03 on the phone).
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/patients.dart';

void main() {
  final raw = [
    {'key': 'a', 'name': 'Kamla Sharma', 'age': 61, 'seen': 2, 'last_seen': '2026-12-10', 'review_on': '2026-12-20'},
    {'key': 'b', 'name': 'Meera Joshi', 'age': 29, 'seen': 1, 'last_seen': '2026-12-22', 'worse_on': '2026-12-23'},
    {'key': 'c', 'name': 'Ravi Patel', 'age': null, 'seen': 0, 'today_token': 7, 'today_status': 'checked_in'},
    {'key': 'd', 'name': 'Savitaben Shah', 'age': 78, 'next': '2026-12-27T04:30:00+00:00'},
    {'name': 'no key'},
  ];

  test('PLIST-P1 what the server sends, read as sent; a row without a key or name is left out', () {
    final got = patientsFrom(raw);
    expect(got.map((p) => p.key), ['a', 'b', 'c', 'd']);
    expect(got[0].who, 'Kamla Sharma, 61');
    expect(got[2].who, 'Ravi Patel');
    expect((got[2].todayToken, got[2].todayStatus), (7, 'checked_in'));
    expect(got[3].next, DateTime.utc(2026, 12, 27, 4, 30));
    expect(patientsFrom(null), isEmpty);
  });

  test('PLIST-P2 a Worse before a review due, then everyone else as sent', () {
    final split = patientsByNeed(patientsFrom(raw));
    expect(split.needs.map((p) => p.name), ['Meera Joshi', 'Kamla Sharma']);
    expect(split.needs.map((p) => p.need), [PatientNeed.worse, PatientNeed.review]);
    expect(split.rest.map((p) => p.name), ['Ravi Patel', 'Savitaben Shah']);
  });

  test('PLIST-P3 search by any word of the name, any case, or today’s token as typed', () {
    final all = patientsFrom(raw);
    List<String> find(String q) => [
      for (final p in all)
        if (patientMatches(p, q)) p.name,
    ];
    expect(find('sha'), ['Kamla Sharma', 'Savitaben Shah']);
    expect(find('MEE'), ['Meera Joshi']);
    expect(find('7'), ['Ravi Patel']);
    expect(find('007'), ['Ravi Patel']);
    expect(find('12'), isEmpty);
    expect(find(''), hasLength(4));
  });
}
