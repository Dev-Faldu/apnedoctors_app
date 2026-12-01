// Medicines: your day on a sun arc (docs/product/specs/medicines.md): the arc with breakfast due, a prescription
// arriving, taken into the katori, later, still open from yesterday, when needed, nothing yet, one medicine, your day,
// add one in your doctor's words, two weeks, course done, large type, Today's dose card and the doctor's brief.
// At 360x640 and 390x844, text 100% and 200%. Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pad/rx.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

final _today = istDay(bookNow);
final _yesterday = _today.subtract(const Duration(days: 1));
final _ors = docMed(orsItem);
final _cet = docMed(cetItem, stock: const Stock(count: 5, left: 4));
final _para = docMed(paraItem);

Dose _dose(Medicine m, DateTime day, Slot s, DoseStatus st, {int h = 9, int min = 0, String id = 'd'}) => Dose(
  id: '$id-${m.key}-${day.day}-${s.name}',
  key: m.key,
  day: day,
  slot: s,
  status: st,
  at: atMinute(day, h * 60 + min),
);

/// Yesterday as it was: every dose taken but lunch, which was skipped.
List<Dose> _yesterdayDone() => [
  _dose(_ors, _yesterday, Slot.morning, DoseStatus.taken, h: 8, min: 40),
  _dose(_ors, _yesterday, Slot.afternoon, DoseStatus.skipped, h: 14),
  _dose(_ors, _yesterday, Slot.night, DoseStatus.taken, h: 20, min: 45),
  _dose(_cet, _yesterday, Slot.night, DoseStatus.taken, h: 20, min: 45),
];

FakeMedsService _meds({
  List<Medicine>? medicines,
  List<Dose>? doses,
  bool day = true,
  List<Arrived> arrived = const [],
  List<MedNote> notes = const [],
  DateTime? now,
}) => FakeMedsService(
  medicines: medicines ?? [_ors, _cet],
  doses: doses ?? _yesterdayDone(),
  days: day ? {null: MedDay.defaults} : const {},
  arrived: arrived,
  notes: notes,
  now: now,
  people: const [MedPerson(id: 'p-ba', name: 'Savitaben Shah')],
);

Future<void> _open(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key,
  String initial, {
  Object? extra,
  FakeMedsService? meds,
  DateTime? clock,
}) async {
  await pumpFlow(
    tester,
    initial: initial,
    extra: extra,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'}),
    remembered: const Remembered(first: 'Priya', national: '9876543210'),
    book: FakeBookService(),
    bookClock: clock,
    meds: meds ?? _meds(),
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await play(tester, 2);
}

Future<void> _top(WidgetTester tester) async {
  for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (s.position.axis == Axis.vertical) s.position.jumpTo(0);
  }
  await tester.pump();
}

final Map<String, _Setup> _states = {
  'due': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.medicines),
  'arrived': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.medicines,
    meds: _meds(
      doses: const [],
      day: false,
      medicines: [docMed(orsItem, daysAgo: 0, startMinute: 580), docMed(cetItem, daysAgo: 0, startMinute: 580)],
      arrived: const [Arrived(prescriptionId: 'rx-1', doctor: 'Asha Rao', medicines: 2)],
    ),
  ),
  'moment': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.medicines);
    await tester.ensureVisible(find.bySemanticsLabel(MedCopy.later).first);
    await play(tester, 1);
  },
  'taken': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.medicines);
    await _tap(tester, find.bySemanticsLabel(MedCopy.taken));
    await _top(tester);
  },
  'later': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.medicines);
    await _tap(tester, find.bySemanticsLabel(MedCopy.later));
  },
  'missed': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.medicines, meds: _meds(doses: const []));
    await _tap(tester, find.textContaining('still open').first);
  },
  'needed': (tester, size, scale, key) async {
    await _open(
      tester,
      size,
      scale,
      key,
      Routes.medicines,
      meds: _meds(
        medicines: [_ors, _para],
        doses: [
          ..._yesterdayDone().where((d) => d.key == _ors.key),
          _dose(_para, _today, Slot.needed, DoseStatus.taken, h: 7, min: 10),
        ],
      ),
    );
    await tester.ensureVisible(find.text(MedCopy.tookOne));
    await play(tester, 1);
  },
  'empty': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.medicines,
    meds: _meds(medicines: const [], doses: const []),
  ),
  'medicine': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.medicine, extra: (_cet.key, null)),
  'day': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.medDay, extra: (null, MedDay.defaults)),
  'add': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.medAdd);
    final f = find.descendant(of: find.bySemanticsLabel(MedCopy.name), matching: find.byType(EditableText));
    await tester.enterText(f, 'Amlodipine 5 mg');
    await tester.pump();
    await _tap(tester, find.bySemanticsLabel('Morning'));
    await _top(tester);
  },
  'report': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.medReport,
    meds: _meds(
      notes: [MedNote(key: _cet.key, text: 'A bit sleepy after the night one.', at: bookNow)],
    ),
  ),
  'done': (tester, size, scale, key) async {
    final ending = docMed(orsItem, daysAgo: 2);
    final clock = atMinute(_today, 21 * 60);
    await _open(
      tester,
      size,
      scale,
      key,
      Routes.medicines,
      clock: clock,
      meds: _meds(
        medicines: [ending],
        now: clock,
        doses: [
          for (var i = 2; i >= 1; i--)
            for (final s in Slot.fixed) _dose(ending, _today.subtract(Duration(days: i)), s, DoseStatus.taken),
          _dose(ending, _today, Slot.morning, DoseStatus.taken, h: 8, min: 40),
          _dose(ending, _today, Slot.afternoon, DoseStatus.taken, h: 13, min: 50),
        ],
      ),
    );
    await _tap(tester, find.bySemanticsLabel(MedCopy.taken));
  },
  'large': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.medLarge),
  'today_card': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.today),
  'brief_taking': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.brief,
      extra: 'visit-1',
      store: MemoryLaunchStore()
        ..openedBefore = true
        ..proKind = 'doctor',
      signedIn: true,
      pad: FakePadService(
        brief_: const Brief(
          visitId: 'visit-1',
          token: 3,
          name: 'Meera Shah',
          age: 34,
          status: 'in_room',
          reason: 'Fever still there on day 4',
          taking: Taking(
            due: 53,
            taken: 51,
            skipped: 2,
            skippedAt: {'afternoon': 2},
            notes: [('Cetirizine 10 mg', 'A bit sleepy after the night one. Fine by morning.')],
          ),
        ),
      ),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
    await tester.ensureVisible(find.text('51 of 53 taken, as they marked them.'));
    await play(tester, 1);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('meds ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('meds/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
