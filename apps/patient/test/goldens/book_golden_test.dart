// The care journey, as the canvas has it (docs/product/specs/book.md): which kind of doctor, places near you, the
// place, the doctor and their tokens, who it's for, confirm, your token, your place live, check in, your turn, seen,
// your care, and the doctor's Today. At 360x640 and 390x844, text 100% and 200%. Reduced motion.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';

import '../support/fonts.dart';
import '../support/returning_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Visit _today([VisitStatus s = VisitStatus.booked]) =>
    visitOf(ashaRao(), indiaTime(1, 10, 30), token: 14, status: s, reason: 'Fever for three days, worse at night');

final _day = [
  DayVisit(
    id: 'a',
    token: 1,
    startsAt: indiaTime(1, 9),
    endsAt: indiaTime(1, 9, 15),
    visitorName: 'Meera Shah',
    visitorAge: 34,
    status: VisitStatus.done,
  ),
  DayVisit(
    id: 'k',
    token: 3,
    startsAt: indiaTime(1, 9, 30),
    endsAt: indiaTime(1, 9, 45),
    visitorName: 'Kamla Sharma',
    visitorAge: 62,
    reason: 'Knee pain when climbing stairs',
    status: VisitStatus.checkedIn,
  ),
  DayVisit(
    id: 'r',
    token: 9,
    startsAt: indiaTime(1, 11),
    endsAt: indiaTime(1, 11, 15),
    visitorName: 'Ravi Patel',
    visitorAge: 34,
    status: VisitStatus.booked,
    runningLate: true,
  ),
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
      ..proKind = initial == Routes.myDay ? 'doctor' : null
      ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'}),
    remembered: const Remembered(first: 'Priya', national: '9876543210'),
    book: book ?? FakeBookService(),
    location: FakeLocation(const Here(23.02, 72.57)),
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

Future<void> _toWho(WidgetTester tester, Size size, double scale, GlobalKey key) async {
  await _open(tester, size, scale, key, Routes.doctor, extra: const DoctorArgs('doc-asha'));
  await _tap(tester, find.bySemanticsLabel('10:30 am, token 7'));
  await _tap(tester, find.text(BookCopy.takeToken(7)));
}

final Map<String, _Setup> _states = {
  'which_kind': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.find),
  'places': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.places);
    await _tap(tester, find.text(BookCopy.nearest));
    await _top(tester);
  },
  'places_none': (tester, size, scale, key) =>
      _open(tester, size, scale, key, Routes.places, book: FakeBookService(doctors: [])),
  'place': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.place, extra: ('place-rao', null)),
  'doctor': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.doctor, extra: const DoctorArgs('doc-asha'));
    await _tap(tester, find.bySemanticsLabel('10:30 am, token 7'));
    await _top(tester);
  },
  'doctor_tokens': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, Routes.doctor, extra: const DoctorArgs('doc-asha'));
    await _tap(tester, find.bySemanticsLabel('10:30 am, token 7'));
  },
  'who': (tester, size, scale, key) async {
    await _toWho(tester, size, scale, key);
    await _top(tester);
  },
  'add_person': (tester, size, scale, key) async {
    await _toWho(tester, size, scale, key);
    await _tap(tester, find.text(BookCopy.addSomeone));
  },
  'confirm': (tester, size, scale, key) async {
    await _toWho(tester, size, scale, key);
    await _tap(tester, find.text(BookCopy.continueWith('Priya')));
    await _top(tester);
  },
  'token': (tester, size, scale, key) async {
    await _toWho(tester, size, scale, key);
    await _tap(tester, find.text(BookCopy.continueWith('Priya')));
    await _tap(tester, find.text(BookCopy.getToken(7)));
    await _top(tester);
  },
  'live': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.visit,
    extra: _today(),
    book: FakeBookService(visits: [_today()]),
  ),
  'check_in': (tester, size, scale, key) async {
    await _open(
      tester,
      size,
      scale,
      key,
      Routes.visit,
      extra: _today(),
      book: FakeBookService(visits: [_today()]),
    );
    await _tap(tester, find.text(BookCopy.imHere));
  },
  'your_turn': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.visit,
    extra: _today(VisitStatus.called),
    book: FakeBookService(visits: [_today(VisitStatus.called)]),
  ),
  'seen': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.visit, extra: _today(VisitStatus.done)),
  'care': (tester, size, scale, key) => _open(
    tester,
    size,
    scale,
    key,
    Routes.visits,
    book: FakeBookService(
      visits: [
        visitOf(ashaRao(), indiaTime(2, 9, 30), id: 'v1', token: 3),
        visitOf(kiranDesai(), indiaTime(4, 17), id: 'v2', token: 1, personId: 'p-ba', name: 'Savitaben Shah', age: 78),
        visitOf(ashaRao(), indiaTime(1, 9).subtract(const Duration(days: 5)), id: 'v3', status: VisitStatus.done),
      ],
    ),
  ),
  'care_none': (tester, size, scale, key) => _open(tester, size, scale, key, Routes.visits),
  'doctor_today': (tester, size, scale, key) =>
      _open(tester, size, scale, key, Routes.myDay, book: FakeBookService(day: [..._day])),
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('care ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('care/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
