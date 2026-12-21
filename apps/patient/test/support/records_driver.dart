import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/her/her.dart' show herClockProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/pro/pro.dart' show DocPicker, PickedDoc, docPickerProvider;
import 'package:apnedoctors/features/records/records.dart';

import 'harness.dart';
import 'her_driver.dart' show herDay;
import 'book_driver.dart' show FakeBookService;

/// Stands in for the server's side of your records (`supabase/migrations/20261206090000_records.sql`) and the records
/// bucket: keeps papers, vaccines, readings and uploaded files, and remembers every call.
class FakeRecordsService implements RecordsService {
  FakeRecordsService({List<PaperRecord>? records, List<Vaccine>? vaccines, List<Reading>? readings, this.loads = true})
    : records = [...?records],
      vaccines = [...?vaccines],
      readings = [...?readings];
  List<PaperRecord> records;
  List<Vaccine> vaccines;
  List<Reading> readings;
  bool loads;
  String? refuse;
  final files = <String, int>{};
  final calls = <String>[];

  @override
  Future<RecordsView?> view({String? personId}) async {
    calls.add('view ${personId ?? 'me'}');
    return loads
        ? RecordsView(
            today: herDay,
            records: [...records]..sort((a, b) => b.on.compareTo(a.on)),
            vaccines: [...vaccines],
            readings: [...readings]..sort((a, b) => b.at.compareTo(a.at)),
          )
        : null;
  }

  @override
  Future<String?> upload(String recordId, int n, String name, Uint8List bytes) async {
    calls.add('upload $n $name');
    if (refuse != null) return null;
    final path = 'me/$recordId-$n.${name.split('.').last}';
    files[path] = bytes.length;
    return path;
  }

  @override
  Future<String?> saveRecord(PaperRecord r) async {
    calls.add('save ${r.kind.server} ${r.title} ${r.values.length} ${r.files.length}');
    if (refuse != null) return refuse;
    records = [...records.where((x) => x.id != r.id), r];
    return null;
  }

  @override
  Future<String?> deleteRecord(String id) async {
    calls.add('delete $id');
    if (refuse != null) return refuse;
    final gone = records.where((x) => x.id == id).expand((x) => x.files).toList();
    records = records.where((x) => x.id != id).toList();
    for (final f in gone) {
      files.remove(f);
    }
    return null;
  }

  @override
  Future<String?> saveVaccine(Vaccine v, {String? personId}) async {
    calls.add('vaccine ${v.name} ${v.dose}/${v.of} ${v.givenOn != null ? 'given' : 'due'}');
    if (refuse != null) return refuse;
    vaccines = [...vaccines, v];
    return null;
  }

  @override
  Future<String?> deleteVaccine(String id) async => null;

  @override
  Future<String?> addReading(ReadingKind kind, int a, int? b, SugarWhen? when, DateTime at, {String? personId}) async {
    calls.add('reading ${kind.server} $a ${b ?? '-'} ${when?.server ?? '-'}');
    if (refuse != null) return refuse;
    readings = [...readings, Reading(id: 'r${readings.length}', kind: kind, a: a, b: b, when: when, at: at.toUtc())];
    return null;
  }

  @override
  Future<String?> deleteReading(String id) async => null;

  @override
  Future<String?> photoLink(String path) async => 'https://example.test/$path?token=1';
}

/// A phone that hands back the same small photo.
class FakePicker implements DocPicker {
  int asked = 0;

  @override
  Future<PickedDoc?> chooseFile() async {
    asked++;
    return PickedDoc(name: 'report.pdf', bytes: Uint8List.fromList(List.filled(2048, 1)));
  }

  @override
  Future<PickedDoc?> takePhoto({bool front = false}) async {
    asked++;
    return PickedDoc(name: 'photo.jpg', bytes: Uint8List.fromList(List.filled(4096, 2)));
  }
}

typedef RecordsRun = ({FakeRecordsService records, List<Uri> opened, List<String> went, FakePicker picker});

Future<RecordsRun> pumpRecords(
  WidgetTester tester,
  Widget Function(void Function(String) went) screen, {
  FakeRecordsService? records,
  FakeBookService? book,
  String? card,
  Size size = const Size(390, 844),
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final r = records ?? FakeRecordsService();
  final opened = <Uri>[];
  final went = <String>[];
  final picker = FakePicker();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        screen(went.add),
        overrides: [
          recordsServiceProvider.overrideWithValue(r),
          bookServiceProvider.overrideWithValue(book ?? FakeBookService()),
          docPickerProvider.overrideWithValue(picker),
          launchStoreProvider.overrideWithValue(MemoryLaunchStore()..emergencyCard = card),
          porcelainHomeProvider.overrideWithValue(false),
          herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          openerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        reducedMotion: true,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  return (records: r, opened: opened, went: went, picker: picker);
}

Future<void> recTap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

DateTime recAgo(int d) => herDay.subtract(Duration(days: d));

/// A blood test as the lab printed it, and a prescription.
List<PaperRecord> samplePapers() => [
  PaperRecord(
    id: 'p1',
    kind: RecordKind.report,
    title: 'Blood test · CBC',
    place: 'City Lab',
    on: DateTime.utc(2026, 6, 2),
    values: const [
      RecordValue(name: 'Haemoglobin', value: '11.8', unit: 'g/dL', range: '12–15', flag: 'low'),
      RecordValue(name: 'BP', value: '128/84', unit: 'mmHg'),
      RecordValue(name: 'Platelets', value: '210000', unit: '/µL', range: '150000–450000'),
    ],
    files: const ['me/p1-1.jpg'],
  ),
  PaperRecord(
    id: 'p2',
    kind: RecordKind.prescription,
    title: 'Prescription',
    doctor: 'Dr P. Joshi',
    place: 'Joshi Clinic',
    on: DateTime.utc(2026, 11, 20),
  ),
];
