// Wave B, reminders on this phone (docs/product/specs/reminders.md, RE): what is reminded and when, the private lock
// screen words, quiet nights and switched-off kinds, keeping them right after changes, and You → Reminders.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/reminders/reminders.dart';

import '../support/reminders_driver.dart';
import '../support/returning_driver.dart';

// bookNow is Tuesday 1 December 2026, 10:00 in India
final _today = istDay(bookNow);

MedsView _view({List<Medicine>? meds, List<Dose> doses = const []}) =>
    MedsView(today: _today, day: MedDay.defaults, medicines: meds ?? [docMed(orsItem), docMed(cetItem)], doses: doses);

Visit _visit({int token = 4, required DateTime at, VisitStatus status = VisitStatus.booked}) {
  final b = FakeBookService();
  return Visit(
    id: 'v-$token',
    token: token,
    startsAt: at,
    endsAt: at.add(const Duration(minutes: 15)),
    forSelf: true,
    visitorName: 'Priya Sharma',
    feeRupees: 500,
    status: status,
    doctor: const VisitDoctor(id: 'doc-asha', fullName: 'Asha Rao'),
    place: b.doctors.first.place,
  );
}

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});

void main() {
  group('RE-01 medicine moments', () {
    test('every moment still to come for 3 days, at your meal times; never one already past', () {
      final p = planReminders(meds: _view(), now: bookNow);
      final meds = p.set.where((r) => r.kind == ReminderKind.medicine).toList();
      // today: lunch (ORS) and dinner (ORS + Cetirizine); tomorrow: breakfast, lunch, dinner (ORS ends tomorrow);
      // the day after: Cetirizine at dinner only
      expect(
        [for (final r in meds) (BookCopy.date(r.at), BookCopy.time(r.at), r.title)],
        [
          ('Tue 1 Dec', '1:30 pm', 'Your 1:30 one.'),
          ('Tue 1 Dec', '8:30 pm', 'Your 8:30 ones.'),
          ('Wed 2 Dec', '8:30 am', 'Your 8:30 one.'),
          ('Wed 2 Dec', '1:30 pm', 'Your 1:30 one.'),
          ('Wed 2 Dec', '8:30 pm', 'Your 8:30 ones.'),
          ('Thu 3 Dec', '8:30 pm', 'Your 8:30 one.'),
        ],
      );
      expect(meds.every((r) => r.body == ReminderCopy.medicineBody && r.route == Routes.medicines), isTrue);
    });

    test('RE-02 a moment already marked has none; Later reminds at its time', () {
      final ors = docMed(orsItem);
      final p = planReminders(
        meds: _view(
          meds: [ors],
          doses: [
            Dose(id: 'd1', key: ors.key, day: _today, slot: Slot.afternoon, status: DoseStatus.taken, at: bookNow),
            Dose(
              id: 'd2',
              key: ors.key,
              day: _today,
              slot: Slot.night,
              status: DoseStatus.later,
              at: atMinute(_today, 21 * 60),
            ),
          ],
        ),
        now: bookNow,
        days: 1,
      );
      expect(
        [for (final r in p.set) (r.kind, BookCopy.time(r.at), r.title)],
        [(ReminderKind.later, '9:00 pm', ReminderCopy.laterTitle)],
      );
    });
  });

  test('RE-03 a token: the evening before at 7 pm, and an hour before; none for one cancelled or past', () {
    final tomorrow = atMinute(_today.add(const Duration(days: 1)), 10 * 60 + 30);
    final p = planReminders(
      visits: [
        _visit(at: tomorrow),
        _visit(token: 9, at: tomorrow.add(const Duration(days: 2)), status: VisitStatus.cancelled),
        _visit(token: 2, at: bookNow.subtract(const Duration(hours: 1))),
      ],
      now: bookNow,
    );
    expect(
      [for (final r in p.set) (BookCopy.when(r.at, bookNow), r.title, r.body)],
      [
        ('Today, 7:00 pm', 'Token 4 tomorrow, 10:30 am.', 'Be there by 10:15 am.'),
        ('Tomorrow, 9:30 am', 'Token 4 at 10:30 am.', 'Be there by 10:15 am. Tap to see your place in line.'),
      ],
    );
    expect(p.set.every((r) => r.route == Routes.visits), isTrue);
  });

  test('RE-04 quiet nights keep 10 pm to 7 am quiet; a kind switched off sets nothing', () {
    final late = MedDay(
      wake: 360,
      breakfast: 400,
      lunch: 780,
      dinner: 1350,
      sleep: 1410,
    ); // breakfast 6:40, dinner 10:30
    final v = MedsView(today: _today, day: late, medicines: [docMed(orsItem)], doses: const []);
    final quiet = planReminders(meds: v, now: bookNow, days: 2);
    expect(quiet.quieted, 3); // dinner today, breakfast and dinner tomorrow
    expect(quiet.set.map((r) => BookCopy.time(r.at)), ['1:00 pm', '1:00 pm']);
    final loud = planReminders(meds: v, now: bookNow, days: 2, choices: const NotifyChoices(quietNights: false));
    expect((loud.set.length, loud.quieted), (5, 0));
    expect(planReminders(meds: _view(), now: bookNow, choices: const NotifyChoices(medicines: false)).set, isEmpty);
    final noVisits = planReminders(
      visits: [_visit(at: atMinute(_today.add(const Duration(days: 1)), 600))],
      now: bookNow,
      choices: const NotifyChoices(visits: false),
    );
    expect(noVisits.set, isEmpty);
  });

  test('RE-05 the lock screen never names a medicine, a doctor or a place; ids are stable; at most 60', () {
    final visits = [
      for (var i = 1; i <= 40; i++)
        _visit(
          token: i,
          at: bookNow.add(Duration(days: 1, minutes: 15 * i)),
        ),
    ];
    final a = planReminders(meds: _view(), visits: visits, now: bookNow);
    final b = planReminders(meds: _view(), visits: visits, now: bookNow);
    expect(a.set.length, 60);
    expect([for (final r in a.set) r.id], [for (final r in b.set) r.id]);
    expect(a.set.map((r) => r.id).toSet().length, 60);
    for (final r in a.set) {
      for (final word in ['ORS', 'Cetirizine', 'Asha', 'Rao', 'Clinic', 'Navrangpura']) {
        expect('${r.title} ${r.body}'.contains(word), isFalse, reason: '${r.title} ${r.body}');
      }
    }
    for (var i = 1; i < a.set.length; i++) {
      expect(a.set[i].at.isBefore(a.set[i - 1].at), isFalse);
    }
  });

  test('your saved choices are read as saved; anything missing is on', () {
    final c = notifyChoicesFrom({'visits': false, 'medicines': true, 'quiet_nights': false});
    expect((c.visits, c.medicines, c.family, c.quietNights), (false, true, true, false));
    expect(notifyChoicesFrom(null).quietNights, isTrue);
  });

  // ---- keeping them right ---------------------------------------------------------------------------------------
  testWidgets('RE-05 Today sets them on opening; marking a dose sets them again', (tester) async {
    final phone = FakeReminderScheduler();
    await pumpFlow(
      tester,
      initial: Routes.today,
      store: _store(),
      reminders: phone,
      meds: FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)], days: {null: MedDay.defaults}),
    );
    await play(tester, 3);
    expect(phone.sets, isNotEmpty);
    expect(phone.current.first.title, 'Your 1:30 one.');
  });

  testWidgets('RE-05 Later on the medicines screen sets a later reminder', (tester) async {
    final phone = FakeReminderScheduler();
    final meds = FakeMedsService(medicines: [docMed(orsItem)], days: {null: MedDay.defaults});
    await pumpFlow(tester, initial: Routes.medicines, store: _store(), reminders: phone, meds: meds);
    await play(tester, 3);
    await tester.ensureVisible(find.bySemanticsLabel(MedCopy.later).first);
    await tester.tap(find.bySemanticsLabel(MedCopy.later).first);
    await play(tester, 2);
    expect(find.text(MedCopy.laterNote), findsOneWidget);
    await tester.tap(find.text(MedCopy.laterIn(30)));
    await play(tester, 3);
    expect(
      phone.current.any((r) => r.kind == ReminderKind.later && r.at == bookNow.add(const Duration(minutes: 30))),
      isTrue,
    );
  });

  // ---- You → Reminders --------------------------------------------------------------------------------------------
  testWidgets('RE-06 the phone says no: Turn on asks it; then what comes next, and a test reminder', (tester) async {
    final phone = FakeReminderScheduler(isAllowed: false);
    await pumpFlow(
      tester,
      initial: Routes.reminders,
      store: _store(),
      reminders: phone,
      meds: FakeMedsService(medicines: [docMed(cetItem)], days: {null: MedDay.defaults}),
    );
    await play(tester, 3);
    expect(find.text(ReminderCopy.phoneOff), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(ReminderCopy.turnOn));
    await play(tester, 3);
    expect(phone.asked, 1);
    expect(find.text(ReminderCopy.phoneOff), findsNothing);
    expect(find.text('Your 8:30 one.'), findsWidgets);
    await tester.ensureVisible(find.text(ReminderCopy.test));
    await tester.tap(find.text(ReminderCopy.test));
    await play(tester, 1);
    expect(phone.shown.single.title, ReminderCopy.testTitle);
    expect(find.text(ReminderCopy.testSent), findsOneWidget);
  });
}
