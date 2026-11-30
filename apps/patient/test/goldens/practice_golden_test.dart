// PR9 · a verified doctor's practice and hours (docs/product/specs/book.md): the home with its practice card (not
// set up, and set up), your practice (empty, and with a field that doesn't fit), and your hours (a morning and an
// evening on Monday, the same every weekday). At 360x640 and 390x844, text 100% and 200% (PR-51). Reduced motion.
//   flutter test --update-goldens test/goldens
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/launch/launch_state.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/practice.dart';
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
  details: {
    'full_name': 'Asha Rao',
    'council': 'Gujarat Medical Council',
    'registration_number': 'G-28411',
    'registration_year': '2014',
    'speciality': 'General medicine',
  },
);

const _week = [
  HoursRange(1, 600, 780),
  HoursRange(1, 1020, 1230),
  HoursRange(2, 600, 780),
  HoursRange(3, 600, 780),
  HoursRange(4, 600, 780),
  HoursRange(5, 600, 780),
  HoursRange(6, 600, 720),
];

Future<void> _home(WidgetTester tester, Size size, double scale, GlobalKey key, FakePracticeService practice) async {
  await pumpFlow(
    tester,
    initial: Routes.application,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor',
    signedIn: true,
    pro: FakeProService(app: _approved),
    practice: practice,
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
    s.position.jumpTo(0);
  }
  await tester.pump();
}

final Map<String, _Setup> _states = {
  'home_not_set_up': (tester, size, scale, key) async {
    await _home(tester, size, scale, key, FakePracticeService());
    await tester.ensureVisible(find.text(PracticeCopy.setUp));
    await play(tester, 1);
  },
  'home_set_up': (tester, size, scale, key) async {
    await _home(
      tester,
      size,
      scale,
      key,
      FakePracticeService(
        mine: const MyPractice(practice: ashaPractice, hours: _week),
      ),
    );
    await tester.ensureVisible(find.text(PracticeCopy.change));
    await play(tester, 1);
  },
  'practice_empty': (tester, size, scale, key) async {
    await _home(tester, size, scale, key, FakePracticeService());
    await _tap(tester, find.text(PracticeCopy.setUp));
    await _top(tester);
  },
  'practice_filled': (tester, size, scale, key) async {
    await _home(tester, size, scale, key, FakePracticeService(mine: const MyPractice(practice: ashaPractice)));
    await _tap(tester, find.text(PracticeCopy.change));
    final pin = find.bySemanticsLabel('PIN code');
    await tester.ensureVisible(pin);
    await tester.enterText(find.descendant(of: pin, matching: find.byType(EditableText)), '08000');
    await tester.pump();
    await _tap(tester, find.text(PracticeCopy.next));
    await tester.ensureVisible(find.text('A PIN code is 6 digits.'));
    await play(tester, 1);
  },
  'hours': (tester, size, scale, key) async {
    await _home(
      tester,
      size,
      scale,
      key,
      FakePracticeService(
        mine: const MyPractice(practice: ashaPractice, hours: _week),
      ),
    );
    await _tap(tester, find.text(PracticeCopy.change));
    await _tap(tester, find.text(PracticeCopy.next));
    await _top(tester);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('practice ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('practice/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
