// Medicines: your day on a sun arc (docs/product/specs/medicines.md: MD-01–MD-14). The server's own rules are tested in
// supabase/tests/test_meds.py; here, what people see and do, against a fake with the same rules.
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/meds/sun_arc.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/pad/rx_paper.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';
import 'book_test.dart' show careStore, priya, tapIt, typeInto;

final today = istDay(bookNow);
final yesterday = today.subtract(const Duration(days: 1));

DateTime ist(DateTime day, int h, [int m = 0]) => atMinute(day, h * 60 + m);

Dose dose(Medicine m, DateTime day, Slot s, DoseStatus st, {DateTime? at, String id = 'd'}) =>
    Dose(id: '$id-${m.key}-${day.day}-${s.name}', key: m.key, day: day, slot: s, status: st, at: at ?? ist(day, 9));

Future<AppFlow> openMeds(
  WidgetTester tester,
  FakeMedsService meds, {
  String route = Routes.medicines,
  Object? extra,
}) async {
  final f = await pumpFlow(
    tester,
    initial: route,
    extra: extra,
    store: careStore(),
    remembered: priya,
    book: FakeBookService(),
    meds: meds,
  );
  await play(tester, 2);
  return f;
}

void main() {
  setUpAll(loadAppFonts);

  final ors = docMed(orsItem);
  final cet = docMed(cetItem);
  final para = docMed(paraItem);

  group('rules', () {
    test('MD-02 moments sit at your meals; the first day starts after the signing', () {
      final v = MedsView(today: today, medicines: [ors]);
      final ms = momentsOn(v, today, bookNow); // 10:00 am
      expect(
        [for (final m in ms) (m.slot, m.minute, m.state)],
        [
          (Slot.morning, 510, MomentState.due),
          (Slot.afternoon, 810, MomentState.upcoming),
          (Slot.night, 1230, MomentState.upcoming),
        ],
      );
      // a later lunch moves the afternoon dose with it
      final late = MedsView(
        today: today,
        medicines: [ors],
        day: const MedDay(wake: 360, breakfast: 480, lunch: 870, dinner: 1260, sleep: 1380),
      );
      expect(momentsOn(late, today, bookNow)[1].minute, 870);
      // signed at 11:41 today: breakfast's isn't due on the first day
      final fresh = MedsView(today: today, medicines: [docMed(orsItem, daysAgo: 0, startMinute: 701)]);
      expect([for (final m in momentsOn(fresh, today, bookNow)) m.slot], [Slot.afternoon, Slot.night]);
    });

    test('MD-03 MD-04 MD-12 taken, later and still open read as they are', () {
      final done = MedsView(today: today, medicines: [ors], doses: [dose(ors, today, Slot.morning, DoseStatus.taken)]);
      final ms = momentsOn(done, today, bookNow);
      expect(ms.first.state, MomentState.done);
      expect(focusOf(ms)!.slot, Slot.afternoon);
      expect(MedCopy.headline(focusOf(ms), ms, done.dayOrDefault, null), 'done till\n1:30 pm.');
      final later = MedsView(
        today: today,
        medicines: [ors],
        doses: [dose(ors, today, Slot.morning, DoseStatus.later, at: bookNow.add(const Duration(minutes: 30)))],
      );
      expect(momentsOn(later, today, bookNow).first.state, MomentState.later);
      // yesterday's three, never marked: still open
      final open = MedsView(today: today, medicines: [ors]);
      expect(
        [for (final (d, m) in earlierOpen(open, bookNow)) (d, m.slot)],
        [(yesterday, Slot.morning), (yesterday, Slot.afternoon), (yesterday, Slot.night)],
      );
      expect(
        MedCopy.headline(
          focusOf(momentsOn(open, today, bookNow)),
          momentsOn(open, today, bookNow),
          MedDay.defaults,
          'Ba',
        ),
        'Ba’s breakfast\nis due.',
      );
    });

    test('MD-08 the strip against the course; the notation as prescriptions write it', () {
      expect(notation(orsItem), '1–1–1');
      expect(notation(cetItem), '0–0–1');
      expect(notation(paraItem), 'when needed');
      Medicine withLeft(num left) => docMed(cetItem, stock: Stock(count: 5, left: left));
      expect(daysLeft(withLeft(5)), 5);
      expect(stockState(withLeft(5), today), StockState.enough); // 4 days of the course left
      expect(stockState(withLeft(4), today), StockState.exact);
      expect(stockState(withLeft(2), today), StockState.low);
      expect(stockState(cet, today), StockState.unknown);
      expect(daysLeft(docMed(paraItem, stock: const Stock(count: 10, left: 10))), isNull);
    });

    test('MD-15 two weeks: taken, late, skipped, open; and the tally the doctor sees', () {
      final v = MedsView(
        today: today,
        medicines: [ors],
        doses: [
          dose(ors, yesterday, Slot.morning, DoseStatus.taken, at: ist(yesterday, 8, 40)),
          dose(ors, yesterday, Slot.afternoon, DoseStatus.skipped),
          dose(ors, yesterday, Slot.night, DoseStatus.taken, at: ist(yesterday, 23, 45)),
        ],
      );
      final rows = twoWeeks(v, bookNow);
      expect(rows.length, 14);
      expect(rows[12].$2, {Slot.morning: GridCell.taken, Slot.afternoon: GridCell.skipped, Slot.night: GridCell.late});
      expect(rows[13].$2, {Slot.morning: GridCell.open, Slot.afternoon: GridCell.none, Slot.night: GridCell.none});
      final (due, taken, skipped) = tally(v, bookNow);
      expect((due, taken), (4, 2));
      expect(skipped, {Slot.afternoon: 1});
      expect(MedCopy.skippedLine(skipped), 'One skipped, at lunch.');
    });

    test('MD-14 MD-16 a course is complete only when every dose is marked', () {
      final ended = docMed(orsItem, daysAgo: 3);
      final all = [
        for (var i = 3; i >= 1; i--)
          for (final s in Slot.fixed) dose(ended, today.subtract(Duration(days: i)), s, DoseStatus.taken),
      ];
      expect(courseComplete(MedsView(today: today, medicines: [ended], doses: all), ended), isTrue);
      expect(courseComplete(MedsView(today: today, medicines: [ended], doses: all.sublist(1)), ended), isFalse);
      expect(courseTally(MedsView(today: today, medicines: [ended], doses: all), ended), (9, 9, 0));
      expect(ended.doneBy(today), isTrue);
      expect(courseComplete(MedsView(today: today, medicines: [para]), para), isFalse);
    });

    test('what the server sends is read carefully', () {
      final v = medsViewFrom({
        'today': '2026-12-01',
        'day': {'wake': 420, 'breakfast': 510, 'lunch': 810, 'dinner': 1230, 'sleep': 1380},
        'people': [
          {'id': 'p1', 'name': 'Savitaben Shah'},
          {'name': 'no id'},
        ],
        'medicines': [
          {
            'key': 'rx:1',
            'source': 'doctor',
            'doctor': 'Asha Rao',
            'start_day': '2026-11-30',
            'start_minute': 701,
            'end_day': '2026-12-02',
            'item': {'id': '1', 'name': 'ORS sachet', 'amount': '1', 'unit': 'sachet', 'morning': true},
            'stock': {'count': 10, 'left': 8.0},
          },
          {'key': 'rx:2'},
        ],
        'doses': [
          {
            'id': 'x',
            'key': 'rx:1',
            'day': '2026-11-30',
            'slot': 'night',
            'status': 'taken',
            'at': '2026-11-30T15:10:00Z',
          },
          {'id': 'y', 'key': 'rx:1', 'day': '2026-11-30', 'slot': 'lunchish', 'status': 'taken', 'at': 'x'},
        ],
        'arrived': [
          {'prescription_id': 'rx', 'doctor': 'Asha Rao', 'medicines': 3},
        ],
      }, today);
      expect(v.people.single.first, 'Savitaben');
      expect(v.medicines.single.stock!.left, 8.0);
      expect(v.medicines.single.startMinute, 701);
      expect(v.doses.single.slot, Slot.night);
      expect(v.arrived.single.medicines, 3);
      expect(v.day, MedDay.defaults);
    });
  });

  group('MD the arc, taken and later', () {
    testWidgets('MD-01 MD-02 the arc: breakfast is due; the a rides it; the doses as the doctor wrote them', (
      tester,
    ) async {
      await openMeds(tester, FakeMedsService(medicines: [ors, cet]));
      expect(find.bySemanticsLabel('breakfast is due.'), findsOneWidget);
      expect(find.byType(SunArc), findsOneWidget);
      expect(find.text('ORS sachet'), findsOneWidget);
      expect(find.text(MedCopy.tellDay), findsOneWidget); // the day isn't saved yet: defaults meanwhile
      expect(find.text(MedCopy.doseRule), findsOneWidget);
    });

    testWidgets('MD-03 Taken: into the katori, the next moment named, Undo', (tester) async {
      final meds = FakeMedsService(medicines: [ors]);
      await openMeds(tester, meds);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.taken));
      expect(meds.doses.single.status, DoseStatus.taken);
      expect(find.textContaining(MedCopy.doneLine(Slot.morning, bookNow)), findsOneWidget);
      expect(find.textContaining('Next: lunch at 1:30 pm'), findsOneWidget);
      await tapIt(tester, find.text(MedCopy.undo));
      expect(meds.doses, isEmpty);
    });

    testWidgets('MD-04 Later: half an hour, and nobody else is told', (tester) async {
      final meds = FakeMedsService(medicines: [ors]);
      await openMeds(tester, meds);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.later));
      expect(find.text(MedCopy.laterNote), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.laterIn(30)));
      expect(meds.doses.single.status, DoseStatus.later);
      expect(find.text(MedCopy.laterLine(bookNow.add(const Duration(minutes: 30)))), findsOneWidget);
    });

    testWidgets('MD-12 still open from yesterday: the doctor’s own note; I took it, roughly when', (tester) async {
      final meds = FakeMedsService(medicines: [cet]);
      await openMeds(tester, meds);
      await tapIt(tester, find.textContaining('still open').first);
      expect(find.text('“${cetItem.missedNote}”'), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.tookIt).last);
      await tapIt(tester, find.textContaining(MedCopy.atMoment));
      final d = meds.doses.single;
      expect((d.day, d.slot, d.status, d.at), (yesterday, Slot.night, DoseStatus.taken, ist(yesterday, 20, 30)));
    });

    testWidgets('MD-12 no note from the doctor: the pharmacist; Skip keeps it as skipped', (tester) async {
      final meds = FakeMedsService(medicines: [ors]);
      await openMeds(tester, meds);
      await tapIt(tester, find.textContaining('still open').first);
      expect(find.text(MedCopy.noNote('Asha Rao')), findsWidgets);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.skip));
      expect(meds.doses.single.status, DoseStatus.skipped);
    });

    testWidgets('MD-06 when needed: one tap records one; the doctor’s limit is shown, never enforced', (tester) async {
      final meds = FakeMedsService(
        medicines: [para],
        doses: [
          dose(para, today, Slot.needed, DoseStatus.taken, at: ist(today, 1), id: 'a'),
          dose(para, today, Slot.needed, DoseStatus.taken, at: ist(today, 7), id: 'b'),
        ],
      );
      await openMeds(tester, meds);
      expect(find.textContaining('Asha Rao wrote at most 3 a day, 6 hours apart.'), findsOneWidget);
      await tapIt(tester, find.text(MedCopy.tookOne));
      expect(meds.doses.length, 3);
      expect(find.text(MedCopy.overLimit('Asha Rao')), findsOneWidget);
      await tapIt(tester, find.text(MedCopy.tookOne));
      expect(meds.doses.length, 4);
    });

    testWidgets('MD-13 a new prescription arrives placed; Looks right closes it', (tester) async {
      final meds = FakeMedsService(
        medicines: [ors, cet],
        arrived: const [Arrived(prescriptionId: 'rx-1', doctor: 'Asha Rao', medicines: 2)],
      );
      await openMeds(tester, meds);
      expect(find.text(MedCopy.arrived(meds.arrived.single)), findsOneWidget);
      await tapIt(tester, find.text(MedCopy.looksRight));
      expect(meds.seenRx, ['rx-1']);
      expect(find.text(MedCopy.looksRight), findsNothing);
    });

    testWidgets('MD-07 MD11 Ba’s medicines, through you', (tester) async {
      final meds = FakeMedsService(
        medicines: [ors],
        forPeople: {
          'p-ba': [docMed(cetItem, doctor: 'Kiran Desai')],
        },
        people: const [MedPerson(id: 'p-ba', name: 'Savitaben Shah')],
      );
      await openMeds(tester, meds);
      expect(find.text('ORS sachet'), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel('Savitaben'));
      expect(find.text('ORS sachet'), findsNothing);
      expect(find.textContaining('still open'), findsWidgets);
    });

    testWidgets('MD-16 the last dose of a course: done, as it was', (tester) async {
      final ending = docMed(orsItem, daysAgo: 2); // ends today
      final meds = FakeMedsService(
        medicines: [ending],
        doses: [
          for (var i = 2; i >= 1; i--)
            for (final s in Slot.fixed) dose(ending, today.subtract(Duration(days: i)), s, DoseStatus.taken),
          dose(ending, today, Slot.morning, DoseStatus.taken, at: ist(today, 8, 40)),
          dose(ending, today, Slot.afternoon, DoseStatus.taken, at: ist(today, 9, 50)),
        ],
        now: ist(today, 21),
      );
      final f = await pumpFlow(
        tester,
        initial: Routes.medicines,
        store: careStore(),
        remembered: priya,
        book: FakeBookService(),
        bookClock: ist(today, 21),
        meds: meds,
      );
      await play(tester, 2);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.taken));
      expect(where(f), Routes.medDone);
      expect(find.bySemanticsLabel('ORS, done.'), findsOneWidget);
      expect(find.text('3 days, 9 of 9.'), findsOneWidget);
    });

    testWidgets('nothing yet: says where medicines come from, and how to add one', (tester) async {
      await openMeds(tester, FakeMedsService());
      expect(find.bySemanticsLabel('no medicines right now.'), findsOneWidget);
      expect(find.text(MedCopy.addOne), findsOneWidget);
    });

    testWidgets('can’t reach the server: what to do, and Try again', (tester) async {
      await openMeds(tester, FakeMedsService(unreachable: true));
      expect(find.text(MedCopy.couldNotLoad), findsOneWidget);
    });
  });

  group('MD one medicine, your day, add one, two weeks, large type', () {
    testWidgets('MD-05 MD-08 MD-11 one medicine: the doctor’s words, the strip counted, how it’s going', (
      tester,
    ) async {
      final meds = FakeMedsService(medicines: [cet]);
      await openMeds(tester, meds, route: Routes.medicine, extra: (cet.key, null));
      expect(find.text(cetItem.howToRead), findsOneWidget);
      expect(find.text(MedCopy.notationLine(cetItem)), findsOneWidget);
      expect(find.textContaining(cetItem.missedNote!), findsOneWidget);
      await tapIt(tester, find.text(MedCopy.setCount));
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(meds.stockSet[cet.key], (10, 0));
      await typeInto(tester, MedCopy.yourWords, 'A bit sleepy after the night one.');
      await tapIt(tester, find.text(MedCopy.send));
      expect(meds.notes.single.text, 'A bit sleepy after the night one.');
      expect(find.text(MedCopy.sent), findsOneWidget);
      // a doctor's medicine can't be stopped here
      expect(find.text(MedCopy.stop), findsNothing);
    });

    testWidgets('MD-01 your day: a quarter hour at a time; each after the one before', (tester) async {
      final meds = FakeMedsService(medicines: [ors]);
      await openMeds(tester, meds, route: Routes.medDay, extra: (null, null));
      expect(find.text(MedCopy.dayLede), findsOneWidget);
      // lunch, two quarter hours later (the third row's +)
      for (var n = 0; n < 2; n++) {
        await tapIt(tester, find.text('+').at(2));
      }
      expect(find.text('2:00 pm'), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.saveDay));
      expect(meds.days[null]!.lunch, 840);
    });

    testWidgets('MD-09 a medicine you take, in your doctor’s words; nothing filled in', (tester) async {
      final meds = FakeMedsService();
      await openMeds(tester, meds, route: Routes.medAdd);
      expect(find.text(MedCopy.addLede), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.add));
      expect(find.text(RxCopy.field('name')), findsOneWidget);
      await typeInto(tester, MedCopy.name, 'Amlodipine 5 mg');
      await tapIt(tester, find.bySemanticsLabel(MedCopy.add));
      expect(find.text(RxCopy.field('times')), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(RxCopy.morning));
      await typeInto(tester, MedCopy.toldByLabel, 'Dr Iyer');
      await tapIt(tester, find.bySemanticsLabel(MedCopy.add));
      final (person, item, by) = meds.added.single;
      expect((person, item.name, item.morning, item.days, by), (null, 'Amlodipine 5 mg', true, null, 'Dr Iyer'));
    });

    testWidgets('MD-15 two weeks: the count, the grid, your notes; the doctor sees exactly this', (tester) async {
      final meds = FakeMedsService(
        medicines: [ors],
        doses: [dose(ors, yesterday, Slot.afternoon, DoseStatus.skipped)],
        notes: [MedNote(key: ors.key, text: 'Hard to drink after lunch.', at: bookNow)],
      );
      final f = await openMeds(tester, meds, route: Routes.medReport);
      expect(find.textContaining('0 of 4 taken in 2 weeks.'), findsOneWidget);
      expect(find.text('“Hard to drink after lunch.”'), findsOneWidget);
      expect(find.text(MedCopy.sees), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.shareIt));
      expect(f.sharedText.single, contains('0 of 4 taken in 2 weeks.'));
    });

    testWidgets('MD13 large type: one moment, one big button', (tester) async {
      final meds = FakeMedsService(medicines: [ors]);
      await openMeds(tester, meds, route: Routes.medLarge);
      expect(find.bySemanticsLabel(MedCopy.largeTitle(null, Slot.morning)), findsOneWidget);
      await tapIt(tester, find.bySemanticsLabel(MedCopy.tookItBig));
      expect(meds.doses.single.slot, Slot.morning);
    });
  });

  group('MD Today, Care and the doctor', () {
    testWidgets('Today: a dose due now has the care card, and opens your medicines', (tester) async {
      final f = await pumpFlow(
        tester,
        initial: Routes.today,
        store: careStore(),
        remembered: priya,
        book: FakeBookService(),
        meds: FakeMedsService(medicines: [ors]),
      );
      await play(tester, 2);
      expect(find.text(RxCopy.todayDose), findsOneWidget);
      await tapIt(tester, find.text('Breakfast · 8:30 am'));
      expect(where(f), Routes.medicines);
    });

    testWidgets('Care opens your medicines', (tester) async {
      final f = await openMeds(tester, FakeMedsService(medicines: [ors]), route: Routes.visits);
      await tapIt(tester, find.text(BookCopy.yourMedicines));
      expect(where(f), Routes.medicines);
    });

    testWidgets('MD-12 the doctor’s brief: two weeks as they marked them, and their words', (tester) async {
      await pumpFlow(
        tester,
        initial: Routes.brief,
        extra: 'visit-1',
        signedIn: true,
        pad: FakePadService(
          brief_: const Brief(
            visitId: 'visit-1',
            token: 3,
            name: 'Meera Shah',
            status: 'in_room',
            taking: Taking(
              due: 53,
              taken: 51,
              skipped: 2,
              skippedAt: {'afternoon': 2},
              notes: [('Cetirizine 10 mg', 'A bit sleepy after the night one.')],
            ),
          ),
        ),
      );
      await play(tester, 2);
      expect(find.text('51 of 53 taken, as they marked them.'), findsOneWidget);
      expect(find.text('Skipped: 2 at lunch.'), findsOneWidget);
      expect(find.text('“A bit sleepy after the night one.”'), findsOneWidget);
      expect(find.text(RxCopy.takingNote), findsOneWidget);
    });

    testWidgets('MD-10 the pad: the doctor’s own words for a missed dose', (tester) async {
      final pad = FakePadService();
      await pumpFlow(tester, initial: Routes.pad, extra: 'visit-1', signedIn: true, pad: pad);
      await play(tester, 2);
      await tapIt(tester, find.text(RxCopy.addMedicine));
      await typeInto(tester, RxCopy.name, 'Cetirizine 10 mg');
      await typeInto(tester, RxCopy.missedLabel, 'Skip it and take the next one at night.');
      await tapIt(tester, find.bySemanticsLabel(RxCopy.done));
      expect(pad.rx['visit-1']!.items.single.missedNote, 'Skip it and take the next one at night.');
    });
  });
}
