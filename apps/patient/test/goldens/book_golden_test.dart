// Find and book (docs/product/specs/book.md, FB1–FB5) and the doctor's day (PR10): find a doctor (doctors, and none
// yet), the doctor's page with a time picked, book (for you; for someone else with what's missing), booked, your
// visits, one visit and its cancel sheet, the doctor's home tile and their day. At 360x640 and 390x844, text 100% and
// 200%. Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/book/day_screen.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/pro.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';
import '../support/review_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

const _approved = ProApplication(
  id: 'app-1',
  kind: ProKind.doctor,
  status: ProStatus.approved,
  documents: {ProDoc.certificate, ProDoc.governmentId, ProDoc.selfie},
  details: {'full_name': 'Asha Rao', 'council': 'Gujarat Medical Council', 'registration_number': 'G-28411'},
);

final _day = [
  DayVisit(
    id: 'k',
    startsAt: indiaTime(1, 9),
    endsAt: indiaTime(1, 9, 15),
    visitorName: 'Kamla Sharma',
    visitorAge: 62,
    reason: 'Knee pain when climbing stairs',
    status: VisitStatus.arrived,
  ),
  DayVisit(
    id: 'r',
    startsAt: indiaTime(1, 11),
    endsAt: indiaTime(1, 11, 15),
    visitorName: 'Ravi Patel',
    visitorAge: 34,
    status: VisitStatus.booked,
  ),
  DayVisit(
    id: 'c',
    startsAt: indiaTime(1, 12),
    endsAt: indiaTime(1, 12, 15),
    visitorName: 'Neha Shah',
    visitorAge: 27,
    status: VisitStatus.cancelled,
    cancelledBy: 'patient',
  ),
];

List<Visit> _visits() => [
  visitOf(kiranDoc, indiaTime(2, 17), id: 'v1', reason: 'A rash on my arm for a week'),
  visitOf(ashaDoc, indiaTime(4, 9, 30), id: 'v2', forSelf: false, name: 'Kamla Sharma', age: 62),
  visitOf(ashaDoc, indiaTime(1, 9).subtract(const Duration(days: 5)), id: 'v3', status: VisitStatus.done),
];

Future<void> _open(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key,
  String initial, {
  Object? extra,
  FakeBookService? book,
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
    book: book ?? FakeBookService(),
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await play(tester, 2);
}

Future<void> _top(WidgetTester tester) async {
  for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (s.position.axis == Axis.vertical) s.position.jumpTo(0);
  }
  await tester.pump();
}

Future<void> _booking(WidgetTester tester, Size size, double scale, GlobalKey key) async {
  await _open(tester, size, scale, key, Routes.find);
  await _tap(tester, find.text('Asha Rao'));
  await _tap(tester, find.bySemanticsLabel('10:30 am'));
  await _tap(tester, find.text(BookCopy.bookAt(indiaTime(1, 10, 30), bookNow)));
}

final Map<String, _Setup> _states = {
  'find': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.find),
  'find_none': (tester, size, scale, key) =>
      _open(tester, size, scale, key, Routes.find, book: FakeBookService(doctors: [])),
  'doctor': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.find);
    await _tap(tester, find.text('Asha Rao'));
    await _tap(tester, find.bySemanticsLabel('11:00 am'));
    await _top(tester);
  },
  'doctor_practice': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.find);
    await _tap(tester, find.text('Asha Rao'));
    await tester.ensureVisible(find.text(BookCopy.week));
    await play(tester, 1);
  },
  'book': (tester, size, scale, key) async {
    await _booking(tester, size, scale, key);
    await _top(tester);
  },
  'book_someone_else': (tester, size, scale, key) async {
    await _booking(tester, size, scale, key);
    await _tap(tester, find.text(BookCopy.someoneElse));
    await _tap(tester, find.text(BookCopy.book));
    await tester.ensureVisible(find.text(BookCopy.nameNeeded));
    await play(tester, 1);
  },
  'booked': (tester, size, scale, key) async {
    await _booking(tester, size, scale, key);
    await _tap(tester, find.text(BookCopy.book));
    await _top(tester);
  },
  'visits': (tester, size, scale, key) =>
      _open(tester, size, scale, key, Routes.visits, book: FakeBookService(visits: _visits())),
  'visits_none': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.visits),
  'visit': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.visit,
    extra: _visits().first,
    book: FakeBookService(visits: _visits()),
  ),
  'visit_cancel': (tester, size, scale, key) async {
    await _open(
      tester,
      size,
      scale,
      key,
      Routes.visit,
      extra: _visits().first,
      book: FakeBookService(visits: _visits()),
    );
    await _tap(tester, find.text(BookCopy.cancel));
  },
  'doctor_home': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.application,
      store: MemoryLaunchStore()
        ..openedBefore = true
        ..proKind = 'doctor',
      signedIn: true,
      pro: FakeProService(app: _approved),
      practice: FakePracticeService(),
      book: FakeBookService(day: _day),
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
    await tester.ensureVisible(find.text(DayCopy.open));
    await play(tester, 1);
  },
  'day': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.myDay, book: FakeBookService(day: _day)),
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('book ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('book/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
