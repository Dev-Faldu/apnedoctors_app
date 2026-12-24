// Journeys J-111 … J-114: PLIST in the real app (deep 11), on the doctor's own patients as `my_patients` sends them.
// Asha Rao opens Patients from P5's bar: a Worse and a review due first, from their sources; everyone else with
// today's token and where it stands; search by name or token; the last read kept offline; nobody yet said so.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/patients.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro2_the_day.dart' show LivePlistWords, PlistWords;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';
import 'pro_journey_test.dart' show tuesdayTokens;

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

final _sent = [
  MyPatient(
    key: 'k',
    name: 'Kamla Sharma',
    age: 61,
    seen: 2,
    lastSeen: DateTime(2026, 11, 20),
    reviewOn: DateTime(2026, 12, 4),
  ),
  MyPatient(
    key: 'm',
    name: 'Meera Joshi',
    age: 29,
    seen: 1,
    lastSeen: DateTime(2026, 11, 30),
    worseOn: DateTime(2026, 12, 1),
  ),
  const MyPatient(key: 'r', name: 'Ravi Patel', age: 61, seen: 3, todayToken: 1, todayStatus: 'done'),
  MyPatient(key: 's', name: 'Savitaben Shah', age: 78, next: DateTime(2026, 12, 5)),
];

Future<AppFlow> _asha(
  WidgetTester tester, {
  required MemoryPatientsService patients,
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = 'doctor'
      ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
    doctor: FakeDoctorService(),
    book: FakeBookService(day: tuesdayTokens(), now: bookNow),
    patients: patients,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  await _tap(tester, find.bySemanticsLabel(RegExp('^Patients')));
  await play(tester, 2);
  expect(where(f), '/s/PLIST');
  return f;
}

void main() {
  _journey('J-111 a Worse and a review due first, from their sources; then everyone with today’s token', (
    tester,
  ) async {
    final svc = MemoryPatientsService(patients: _sent);
    await _asha(tester, patients: svc);
    expect(svc.reads, 1);
    expect(find.text(LivePlistWords.line(2, 4)), findsOneWidget);
    expect(find.text(PlistWords.needs), findsOneWidget);
    expect(find.text(LivePlistWords.worseLine(DateTime(2026, 12, 1))), findsOneWidget);
    expect(find.text(LivePlistWords.reviewLine(DateTime(2026, 12, 4))), findsOneWidget);
    // a Worse comes before a review (PLIST-01)
    final worse = tester.getTopLeft(find.text(LivePlistWords.worseLine(DateTime(2026, 12, 1)))).dy;
    final review = tester.getTopLeft(find.text(LivePlistWords.reviewLine(DateTime(2026, 12, 4)))).dy;
    expect(worse, lessThan(review));
    await tester.scrollUntilVisible(find.text('Savitaben Shah, 78'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(LivePlistWords.today(1, 'done')), findsOneWidget);
    expect(find.text(LivePlistWords.next(DateTime(2026, 12, 5))), findsOneWidget);
    expect(find.textContaining('Kiran'), findsNothing, reason: 'never a sample patient in the real app');
  });

  _journey('J-112 search by name, any case, or today’s token; nothing found said in words', (tester) async {
    await _asha(tester, patients: MemoryPatientsService(patients: _sent));
    final box = find.widgetWithText(TextField, PlistWords.hint);
    await tester.scrollUntilVisible(box, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(box, 'SAV');
    await tester.pump();
    expect(find.text(PlistWords.found(1)), findsOneWidget);
    expect(find.text('Savitaben Shah, 78'), findsOneWidget);
    await tester.enterText(box, '1');
    await tester.pump();
    expect(find.text('Ravi Patel, 61'), findsOneWidget);
    await tester.enterText(box, '99');
    await tester.pump();
    expect(find.text(PlistWords.none('99')), findsOneWidget);
  });

  _journey('J-113 offline before any read: Try again; then it reads', (tester) async {
    final svc = MemoryPatientsService(patients: _sent, offline: true);
    await _asha(tester, patients: svc);
    expect(find.text(LivePlistWords.cantRead), findsOneWidget);
    svc.offline = false;
    await _tap(tester, find.text(LivePlistWords.tryAgain));
    await play(tester, 1);
    expect(find.text(LivePlistWords.line(2, 4)), findsOneWidget);
  });

  _journey('J-114 nobody yet is said so', (tester) async {
    await _asha(tester, patients: MemoryPatientsService());
    expect(find.text(PlistWords.firstTitle), findsOneWidget);
    expect(find.text(LivePlistWords.never), findsOneWidget);
  });

  for (final (size, t) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-114b the list at ${size.width.toInt()}×${size.height.toInt()}, text ${(t * 100).toInt()}%', (
      tester,
    ) async {
      await _asha(
        tester,
        patients: MemoryPatientsService(patients: _sent),
        size: size,
        t: t,
      );
      expect(find.text(PlistWords.needs), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
