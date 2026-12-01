// Your records (RC): every screen at 360x640 and 390x844, text at 100% and 200%. Reduced motion, so every frame is
// exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens/records_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/records/records.dart';
import 'package:apnedoctors/features/records/records_screens.dart';

import '../support/book_driver.dart';
import '../support/fonts.dart';
import '../support/records_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Visit _seen() {
  final b = FakeBookService();
  final at = DateTime.utc(2026, 11, 24, 6);
  return Visit(
    id: 'v1',
    token: 4,
    startsAt: at,
    endsAt: at.add(const Duration(minutes: 15)),
    forSelf: true,
    visitorName: 'Priya Sharma',
    feeRupees: 500,
    status: VisitStatus.done,
    doctor: const VisitDoctor(id: 'doc-asha', fullName: 'Asha Rao'),
    place: b.doctors.first.place,
    plan: 'signed',
  );
}

Widget _records(void Function(String) went) => RecordsScreen(
  onPaper: (p) async {},
  onAdd: () async {},
  onVaccines: () async {},
  onReadings: () {},
  onHealthId: () {},
);

final _vaccines = [
  Vaccine(id: 'x1', name: 'HPV', dose: 1, of: 3, givenOn: DateTime.utc(2026, 11, 4), place: 'Dr Shah'),
  Vaccine(id: 'x2', name: 'HPV', dose: 2, of: 3, dueOn: DateTime.utc(2027, 1, 4)),
  Vaccine(id: 'x3', name: 'Hepatitis B', dose: 3, of: 3, givenOn: DateTime.utc(2015, 3, 2)),
];

final _readings = [
  for (final (d, a, b) in [(1, 118, 76), (4, 124, 80), (8, 121, 79), (12, 130, 84), (16, 119, 77)])
    Reading(id: 'r$d', kind: ReadingKind.bp, a: a, b: b, at: DateTime.utc(2026, 11, 29 - d, 3)),
];

final Map<String, _Setup> _states = {
  'records': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      _records,
      records: FakeRecordsService(records: samplePapers(), vaccines: _vaccines),
      book: FakeBookService(visits: [_seen()]),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'records_search': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      _records,
      records: FakeRecordsService(records: samplePapers(), vaccines: _vaccines),
      size: size,
      textScale: scale,
      key: key,
    );
    await tester.enterText(find.byType(EditableText), 'that BP report from summer');
    await tester.pump();
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pump();
  },
  'records_empty': (tester, size, scale, key) async {
    await pumpRecords(tester, _records, size: size, textScale: scale, key: key);
  },
  'add_paper': (tester, size, scale, key) async {
    await pumpRecords(tester, (w) => const AddPaperScreen(), size: size, textScale: scale, key: key);
    await tester.enterText(find.byType(EditableText).first, 'Blood test · CBC');
    await tester.pump();
  },
  'paper': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      (w) => PaperScreen(paper: samplePapers().first),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'vaccines': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      (w) => const VaccinesScreen(),
      records: FakeRecordsService(vaccines: _vaccines),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'vaccines_add': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      (w) => const VaccinesScreen(),
      records: FakeRecordsService(vaccines: _vaccines),
      size: size,
      textScale: scale,
      key: key,
    );
    await recTap(tester, find.text(RecordsCopy.addVaccine));
  },
  'readings': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      (w) => const ReadingsScreen(),
      records: FakeRecordsService(readings: _readings),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'readings_add': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      (w) => const ReadingsScreen(),
      records: FakeRecordsService(readings: _readings),
      size: size,
      textScale: scale,
      key: key,
    );
    await recTap(tester, find.text(RecordsCopy.addReading));
  },
  'health_id': (tester, size, scale, key) async {
    await pumpRecords(
      tester,
      (w) => const HealthIdScreen(),
      card: EmergencyCard(
        blood: BloodGroup.bPos,
        allergies: const ['Penicillin'],
        conditions: const ['Asthma'],
      ).encode(),
      size: size,
      textScale: scale,
      key: key,
    );
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('records ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('records/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
