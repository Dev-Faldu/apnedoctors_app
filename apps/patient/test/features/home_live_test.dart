// Home and Ask on the account (UPD-01 … UPD-04): the inbox as threads (T3), where each opens, and the kinds of doctor a
// search finds from our own words (T4).
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show Department;
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/screens/patient/p1_home_live.dart';

InboxMoment _m(
  String id,
  AutoKind kind,
  String title, {
  Map<String, Object?> data = const {},
  int minutesAgo = 0,
  bool seen = true,
  String? body,
  String? person,
}) => InboxMoment(
  id: id,
  kind: kind,
  personId: person,
  title: title,
  body: body,
  data: data,
  at: DateTime.utc(2026, 12, 25, 6).subtract(Duration(minutes: minutesAgo)),
  seen: seen,
);

void main() {
  test('UPD-01 one visit is one thread: its plan, tomorrow’s token and the next morning’s question', () {
    final t = updateThreads([
      _m('1', AutoKind.visitTomorrow, 'Tomorrow: token 4 with Asha Rao.', data: {'visit_id': 'v1'}, minutesAgo: 600),
      _m('2', AutoKind.newPlan, 'Asha Rao’s plan is here.', data: {'visit_id': 'v1', 'prescription_id': 'p1'}),
      _m('3', AutoKind.checkinDue, 'How are you feeling today?', data: {'visit_id': 'v1'}, minutesAgo: 5),
    ]);
    expect(t, hasLength(1));
    expect((t.single.title, t.single.count, t.single.kind), ('Asha Rao’s plan is here.', 3, AutoKind.newPlan));
    expect(updateOpens(t.single), 'CARE');
  });

  test('UPD-02 the same words twice show once; newest first; unseen is marked', () {
    final t = updateThreads([
      _m('1', AutoKind.stockLow, 'ORS sachet: 2 left.', data: {'key': 'k1'}, minutesAgo: 60, body: 'Time to get more.'),
      _m('2', AutoKind.stockLow, 'ORS sachet: 2 left.', data: {'key': 'k1'}, minutesAgo: 30, body: 'Time to get more.'),
      _m('3', AutoKind.okayMissing, 'Papa hasn’t said I’m okay yet today.', data: {'link_id': 'l1'}, seen: false),
    ]);
    expect([for (final x in t) x.title], ['Papa hasn’t said I’m okay yet today.', 'ORS sachet: 2 left.']);
    expect((t[1].count, t[1].unseen, t[0].unseen), (1, false, true));
    expect(updateOpens(t[0]), 'FAMHOME');
    expect(updateOpens(t[1]), 'MD1');
  });

  test('UPD-03 T3-01: someone you manage keeps their own thread, in the server’s own words with their name', () {
    final t = updateThreads([
      _m('1', AutoKind.doseMissed, 'Ba’s 9:00 tablets aren’t marked.', data: {'day': '2026-12-25'}, person: 'ba'),
      _m('2', AutoKind.doseMissed, 'Your 9:00 tablets aren’t marked.', data: {'day': '2026-12-25'}),
    ]);
    expect(t, hasLength(2));
    expect(t.map((x) => x.title), contains('Ba’s 9:00 tablets aren’t marked.'));
  });

  test('UPD-04 T4: kinds of doctor from our own words only, three letters or more; nothing typed finds none', () {
    expect(kindsFor('skin'), [Department.skin]);
    expect(kindsFor('my tooth hurts'), [Department.teeth], reason: '“tooth” is one of our everyday words for teeth');
    expect(kindsFor('teeth'), [Department.teeth]);
    expect(kindsFor('and the'), isEmpty, reason: 'filler words find nothing (F3-01)');
    expect(kindsFor('skin rash and fever'), [Department.general, Department.skin]);
    expect(kindsFor('ab'), isEmpty);
    expect(kindsFor(''), isEmpty);
  });
}
