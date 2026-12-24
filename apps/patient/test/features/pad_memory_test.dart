// The pad's rules in memory (`MemoryPadService`), case by case against the server's own (migration
// `20261201150000_consult`, spec docs/product/specs/consult.md PD-01–PD-06). The atlas, the screen tests and the pad
// journeys run on this stand-in, so it must refuse exactly what the server refuses, in the same words. Nothing here
// suggests a medicine or fills a dose: every line is the doctor's.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pad/pad_memory.dart';
import 'package:apnedoctors/features/pad/rx.dart';

/// 11:00 am in India on Wednesday 23 December 2026.
final _now = DateTime.utc(2026, 12, 23, 5, 30);

T _at<T>(T Function() body) => withClock(Clock.fixed(_now), body);

const _cetirizine = RxItem(name: 'Cetirizine 10 mg', night: true, days: 5, purpose: 'for the runny nose');

Future<Prescription> _open(MemoryPadService s, [String visit = PadSample.priya]) async {
  final r = await s.open(visit);
  expect(r.word, isNull);
  return r.rx!;
}

void main() {
  group('PD-01 a prescription opens only for a token called, in the room or seen, today or yesterday', () {
    test(
      'in the room today: a new draft, the same one each time',
      () => _at(() async {
        final s = PadSample.pad();
        final a = await _open(s);
        final b = await _open(s);
        expect(b.id, a.id);
        expect(a.signed, isFalse);
        expect(a.patient.name, 'Priya Sharma');
        expect(a.patient.allergies, ['Penicillin']);
      }),
    );

    test(
      'called opens; booked does not (visit_not_open)',
      () => _at(() async {
        final s = PadSample.pad();
        expect((await s.open(PadSample.ananya)).word, isNull);
        expect((await s.open(PadSample.rakesh)).word, 'visit_not_open');
      }),
    );

    test(
      'a token from 35 days ago opens what was signed then, never a new draft',
      () => _at(() async {
        final s = PadSample.pad();
        final r = await s.open(PadSample.priyaBefore);
        expect(r.rx!.signed, isTrue);
        expect(r.rx!.items.single.name, 'ORS');
      }),
    );

    test(
      'a token seen two days ago and never written for: visit_not_open',
      () => _at(() async {
        final s = MemoryPadService(
          visits: {'old': PadVisit(token: 3, name: 'Kiran Shah', status: 'done', day: DateTime.utc(2026, 12, 21))},
        );
        expect((await s.open('old')).word, 'visit_not_open');
      }),
    );

    test(
      'the day the journey keeps wins over the sample (statusOf)',
      () => _at(() async {
        final s = MemoryPadService(statusOf: (id) => id == PadSample.rakesh ? 'called' : null);
        expect((await s.open(PadSample.rakesh)).word, isNull);
      }),
    );

    test(
      'offline: every step says failed, every read throws, nothing is recorded',
      () => _at(() async {
        final s = PadSample.pad(offline: true);
        expect((await s.open(PadSample.priya)).word, 'failed');
        expect(s.calls, isEmpty);
        await expectLater(s.brief(PadSample.priya), throwsStateError);
        await expectLater(s.words(), throwsStateError);
        await expectLater(s.templates(), throwsStateError);
        await expectLater(s.history(), throwsStateError);
      }),
    );
  });

  group('PD-02 a medicine line: every field checked, in the server\'s order', () {
    test(
      'a good line is kept as written, nothing added',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final r = await s.saveItem(rx.id, _cetirizine);
        final line = r.rx!.items.single;
        expect(line.name, 'Cetirizine 10 mg');
        expect(line.amount, 1);
        expect(line.unit, 'tablet');
        expect((line.morning, line.afternoon, line.night), (false, false, true));
        expect(line.days, 5);
        expect(line.purpose, 'for the runny nose');
        expect(line.missedNote, isNull);
        expect(line.checked, isTrue);
      }),
    );

    final bad = <String, RxItem>{
      'name': const RxItem(name: 'C', night: true),
      'amount': const RxItem(name: 'Cetirizine', amount: .1, night: true),
      'unit': const RxItem(name: 'Cetirizine', unit: 'spoon', night: true),
      'times': const RxItem(name: 'Cetirizine'),
      'when_needed': const RxItem(name: 'Paracetamol', schedule: 'needed', whenNeeded: 'x'),
      'food': const RxItem(name: 'Cetirizine', night: true, food: 'with tea'),
      'purpose': const RxItem(name: 'Cetirizine', night: true, purpose: 'x'),
      'missed_note': const RxItem(name: 'Cetirizine', night: true, missedNote: 'x'),
      'max_per_day': const RxItem(name: 'Paracetamol', schedule: 'needed', whenNeeded: 'fever', maxPerDay: 13),
      'gap_hours': const RxItem(name: 'Paracetamol', schedule: 'needed', whenNeeded: 'fever', gapHours: 25),
      'days': const RxItem(name: 'Cetirizine', night: true, days: 91),
    };
    for (final MapEntry(key: what, value: item) in bad.entries) {
      test(
        'refused, naming $what',
        () => _at(() async {
          final s = PadSample.pad();
          final rx = await _open(s);
          final r = await s.saveItem(rx.id, item);
          expect((r.word, r.what), ('field_invalid', what));
        }),
      );
    }

    test(
      'when needed keeps its condition, limit and gap and drops the times',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final r = await s.saveItem(
          rx.id,
          const RxItem(
            name: 'Paracetamol 500 mg',
            schedule: 'needed',
            whenNeeded: 'fever above 100',
            maxPerDay: 3,
            gapHours: 6,
            morning: true,
          ),
        );
        final line = r.rx!.items.single;
        expect(line.morning, isFalse);
        expect((line.whenNeeded, line.maxPerDay, line.gapHours), ('fever above 100', 3, 6));
      }),
    );

    test(
      'at most 20 lines (too_many)',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        for (var i = 0; i < 20; i++) {
          expect((await s.saveItem(rx.id, RxItem(name: 'Medicine $i', night: true))).word, isNull);
        }
        expect((await s.saveItem(rx.id, _cetirizine)).word, 'too_many');
      }),
    );

    test(
      'changing a line keeps its place; removing takes it off',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final first = (await s.saveItem(rx.id, _cetirizine)).rx!.items.single;
        final changed = await s.saveItem(
          rx.id,
          RxItem(id: first.id, name: 'Cetirizine 10 mg', night: true, days: 3, purpose: 'for the runny nose'),
        );
        expect(changed.rx!.items.single.days, 3);
        expect(changed.rx!.items.single.id, first.id);
        expect((await s.removeItem(first.id!)).rx!.items, isEmpty);
      }),
    );
  });

  group('PD-03 repeat last and templates copy the doctor\'s own lines, each unchecked', () {
    test(
      'repeat last copies the last signed one for the same person, unchecked',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final r = await s.repeatLast(rx.id);
        expect(r.rx!.items.single.name, 'ORS');
        expect(r.rx!.items.single.checked, isFalse);
      }),
    );

    test(
      'nobody else\'s prescription is repeated (nothing_to_repeat)',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s, PadSample.ananya);
        expect((await s.repeatLast(rx.id)).word, 'nothing_to_repeat');
      }),
    );

    test(
      'a template copies its lines unchecked and fills only what is empty; used goes up',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        await s.saveRest(rx.id, advice: const ['Rest for two days'], tests: const [], comeBackIf: const []);
        final t = (await s.templates()).single;
        final r = await s.useTemplate(rx.id, t.id);
        expect(r.rx!.items.single.checked, isFalse);
        expect(r.rx!.advice, ['Rest for two days']);
        expect((await s.templates()).single.used, t.used + 1);
      }),
    );

    test(
      'saving a template keeps the rest too, and the same name replaces it',
      () => _at(() async {
        final s = PadSample.pad(empty: true);
        final rx = await _open(s);
        await s.saveItem(rx.id, _cetirizine);
        await s.saveRest(rx.id, advice: const ['Steam twice a day'], tests: const ['CBC'], comeBackIf: const ['Fever']);
        expect(await s.saveTemplate(rx.id, 'Cold'), isNull);
        expect(await s.saveTemplate(rx.id, 'C'), 'field_invalid');
        await s.saveItem(rx.id, const RxItem(name: 'Paracetamol 500 mg', schedule: 'needed', whenNeeded: 'fever'));
        expect(await s.saveTemplate(rx.id, 'Cold'), isNull);
        final all = await s.templates();
        expect(all.single.medicines, 2);
        expect(all.single.tests, 1);

        final next = await _open(s, PadSample.ananya);
        final used = await s.useTemplate(next.id, all.single.id);
        expect(used.rx!.advice, ['Steam twice a day']);
        expect(used.rx!.comeBackIf, ['Fever']);
        expect(used.rx!.items.every((i) => !i.checked), isTrue);
      }),
    );

    test(
      'checking a copied line once makes it the doctor\'s',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final line = (await s.repeatLast(rx.id)).rx!.items.single;
        expect((await s.checkItem(line.id!)).rx!.items.single.checked, isTrue);
      }),
    );
  });

  group('PD-04 the allergy: shown, matched by its own word, kept with a note', () {
    test('the word inside the name is caught; other names pass', () {
      expect(allergyClash('Penicillin V 250 mg', ['Penicillin']), 'Penicillin');
      expect(allergyClash('Amoxicillin 500 mg', ['Penicillin']), isNull);
      expect(allergyClash('Cetirizine 10 mg', ['Penicillin']), isNull);
    });

    test(
      'kept, the medicine is on the prescription\'s note',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final r = await s.keepAllergy(rx.id, 'Penicillin V 250 mg');
        expect(r.rx!.allergyKept, ['Penicillin V 250 mg']);
      }),
    );

    test(
      'not shared for today: the pad never sees their allergies',
      () => _at(() async {
        final s = MemoryPadService(
          visits: {
            'v': PadVisit(
              token: 4,
              name: 'Rakesh Gupta',
              day: DateTime.utc(2026, 12, 23),
              shared: false,
              allergies: const ['Sulfa'],
            ),
          },
        );
        final rx = await _open(s, 'v');
        expect(rx.patient.allergies, isEmpty);
        expect((await s.brief('v'))!.shared, isFalse);
      }),
    );
  });

  group('PD-05 sign: something on it, every line checked, then locked', () {
    test(
      'nothing on it: nothing_to_sign',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        expect((await s.sign(rx.id)).word, 'nothing_to_sign');
      }),
    );

    test(
      'advice alone signs',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        await s.saveRest(rx.id, advice: const ['Drink plenty of water'], tests: const [], comeBackIf: const []);
        expect((await s.sign(rx.id)).rx!.signed, isTrue);
      }),
    );

    test(
      'a copied line unchecked: lines_unchecked; checked, it signs',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final line = (await s.repeatLast(rx.id)).rx!.items.single;
        expect((await s.sign(rx.id)).word, 'lines_unchecked');
        await s.checkItem(line.id!);
        final r = await s.sign(rx.id);
        expect(r.rx!.signedAt, _now);
      }),
    );

    test(
      'signed, nothing changes it (already_signed)',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        final line = (await s.saveItem(rx.id, _cetirizine)).rx!.items.single;
        await s.sign(rx.id);
        expect((await s.saveItem(rx.id, _cetirizine)).word, 'already_signed');
        expect((await s.removeItem(line.id!)).word, 'already_signed');
        expect((await s.sign(rx.id)).word, 'already_signed');
        expect(
          (await s.saveRest(rx.id, advice: const ['x y'], tests: const [], comeBackIf: const [])).word,
          'already_signed',
        );
        expect((await s.repeatLast(rx.id)).word, 'already_signed');
        expect(s.calls.where((c) => c == 'pad_sign'), hasLength(2));
      }),
    );

    test(
      'the rest: review 1–90 days, a note to 600, the same line once',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        expect(
          (await s.saveRest(rx.id, advice: const [], tests: const [], comeBackIf: const [], reviewDays: 91)).what,
          'review_days',
        );
        expect(
          (await s.saveRest(rx.id, advice: const [], tests: const [], comeBackIf: const [], note: 'x' * 601)).what,
          'note',
        );
        final r = await s.saveRest(rx.id, advice: const ['Rest', ' Rest ', ''], tests: const [], comeBackIf: const []);
        expect(r.rx!.advice, ['Rest']);
      }),
    );
  });

  group('PD-06 every prescription signed, newest first, opened or not', () {
    test(
      'signed ones only, newest first',
      () => _at(() async {
        final s = PadSample.pad();
        final rx = await _open(s);
        await s.saveItem(rx.id, _cetirizine);
        await s.sign(rx.id);
        await _open(s, PadSample.ananya); // a draft: not in the history
        final rows = await s.history();
        expect(rows.map((r) => r.visitId), [PadSample.priya, PadSample.priyaBefore]);
        expect(rows.first.opened, isFalse);
        expect(rows.last.opened, isTrue);
      }),
    );
  });
}
