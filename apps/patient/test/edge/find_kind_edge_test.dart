// Edge cases on F3, which kind of doctor (deep 03): F3-01 two kinds fit ("skin rash and fever"): both shown, general
// medicine first, and a filler word like "and" matches nothing; F3-02 a mind phrase that isn't a crisis: the kind of
// doctor for it and Tele-MANAS to talk to now (a crisis still gets the crisis numbers first); F3-03 a private topic: only
// women doctors, a choice kept on this phone, said on the place page with Show every doctor.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayLiveWords;
import 'package:apnedoctors/screens/patient/p2_book_live.dart' show LiveDepartment;
import 'package:apnedoctors/features/pro/practice.dart' show HoursRange;

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _case(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(_tuesday(), () => body(tester)));

final _all = [for (final d in Department.values) DepartmentCount(d, doctors: 1)];
List<Department> _kinds(String typed) => [for (final d in LiveDepartment.matching(_all, typed)) d.department];

Future<AppFlow> _f3(WidgetTester tester, FakeBookService book, {bool teen = false}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': teen}),
    porcelainHome: true,
    book: book,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya', teen: teen)),
    ),
  );
  await play(tester, 2);
  await tester.tap(find.text(TodayLiveWords.findDoctor));
  await play(tester, 2);
  expect(where(f), '/s/F3');
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  test('F3-01 two kinds fit: both, general medicine first; a filler word matches nothing', () {
    expect(_kinds('skin rash and fever'), [Department.general, Department.skin]);
    expect(_kinds('and the with'), hasLength(Department.values.length), reason: 'filler words alone are nothing typed');
    expect(_kinds('tooth pain'), [Department.teeth]);
    expect(_kinds('knees hurt'), contains(Department.bones), reason: 'a plain plural reads as its word');
    expect(_kinds(''), hasLength(Department.values.length), reason: 'nothing typed shows every kind');
  });

  test('F3-02 F3-03 the mind words and the private topics are ours, never a condition', () {
    expect(_kinds('feeling anxious and lonely'), [Department.mind]);
    expect(LiveDepartment.privateTopic('my periods are late'), isTrue);
    expect(LiveDepartment.privateTopic('skin rash'), isFalse);
    expect(BookCopy.mindLine, contains('Tele-MANAS'));
    for (final w in ['depression', 'disorder', 'diagnos']) {
      expect(BookCopy.mindLine.toLowerCase(), isNot(contains(w)));
    }
  });

  _case('F3-01 typed in the app: both kinds, general medicine first', (tester) async {
    await _f3(tester, FakeBookService());
    await tester.enterText(find.byType(TextField).first, 'skin rash and fever');
    await tester.pump();
    final general = tester.getTopLeft(find.text('General medicine')).dy;
    final skin = tester.getTopLeft(find.text('Skin')).dy;
    expect(general, lessThan(skin));
    expect(find.text('Teeth'), findsNothing, reason: '“and” matched every kind before');
  });

  _case('F3-02 a mind phrase: the kind for it and Tele-MANAS; a crisis gets the crisis numbers first', (tester) async {
    await _f3(tester, FakeBookService());
    await tester.enterText(find.byType(TextField).first, 'so stressed and anxious lately');
    await tester.pump();
    await play(tester, 1);
    expect(find.text(BookCopy.mindLine), findsOneWidget);
    expect(find.text('Call 14416, Tele-MANAS'), findsOneWidget);
    expect(find.text('Mind'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'I want to end my life');
    await tester.pump();
    await play(tester, 1);
    expect(find.text(BookCopy.mindLine), findsNothing, reason: 'a crisis is answered by the crisis screen first');
    expect(find.text('Call 14416'), findsWidgets);
  });

  _case('F3-03 a teen, a private topic: only women doctors, kept on this phone, said on the place', (tester) async {
    final man = FakeDoctor(
      id: 'doc-ravi',
      name: 'Ravi Mehta',
      department: Department.women,
      place: kiranDesai().place,
      hours: [for (var d = 1; d <= 6; d++) HoursRange(d, 9 * 60, 13 * 60)],
    );
    final woman = FakeDoctor(
      id: 'doc-neha',
      name: 'Neha Shah',
      department: Department.women,
      place: kiranDesai().place,
      hours: [for (var d = 1; d <= 6; d++) HoursRange(d, 9 * 60, 13 * 60)],
      woman: true,
    );
    final book = FakeBookService(doctors: [man, woman]);
    final f = await _f3(tester, book, teen: true);
    await tester.enterText(find.byType(TextField).first, 'period pain');
    await tester.pump();
    await play(tester, 1);
    expect(find.text(BookCopy.womenOnly), findsOneWidget);
    expect(find.text(BookCopy.womenOnlyTeen), findsOneWidget);
    await _tap(tester, find.text(BookCopy.womenOnly));
    await _tap(tester, find.text('Women’s health'));
    await play(tester, 1);
    expect(where(f), '/s/F1-list');
    await _tap(tester, find.text(kiranDesai().place.name));
    await play(tester, 1);
    expect(where(f), '/s/F2');
    expect(find.text(BookCopy.womenOnlyOn), findsOneWidget);
    expect(find.text('Neha Shah'), findsOneWidget);
    expect(find.text('Ravi Mehta'), findsNothing);
    await _tap(tester, find.text(BookCopy.showEveryone));
    await play(tester, 1);
    expect(find.text('Ravi Mehta'), findsOneWidget);
  });
}
