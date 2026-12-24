// Journeys J-115 … J-118: the doctor's machines in the real app (deep 20), from PROSET's Your machines: a box and
// its machines as `my_bridges` sends them; one machine named and confirmed once; a held result released only after
// asking; its code mapped to LOINC; a one-time code to pair a box; unreachable said in words, never a sample box.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/machines.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro9_machines.dart' show MachineWords;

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

Future<AppFlow> _asha(
  WidgetTester tester, {
  required MemoryMachinesService machines,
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
    machines: machines,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  await _tap(tester, find.bySemanticsLabel('Your profile'));
  await play(tester, 2);
  expect(where(f), '/s/PROSET');
  await _tap(tester, find.text(MachineWords.title));
  await play(tester, 2);
  expect(where(f), '/s/MC1');
  return f;
}

Future<void> _sheetYes(WidgetTester tester, String yes) async {
  await play(tester, 1);
  await tester.tap(find.text(yes).last);
  await play(tester, 2);
}

void main() {
  _journey('J-115 the box and its machines, a held one counted; a held result released only after asking', (
    tester,
  ) async {
    final svc = MemoryMachinesService.sample();
    final f = await _asha(tester, machines: svc);
    expect(find.text(MachineWords.line(2, 1, 1)), findsOneWidget);
    expect(find.text('Clinic bench box'), findsOneWidget);
    expect(find.text(MachineWords.held(1)), findsOneWidget);
    await _tap(tester, find.text('Chemistry analyser'));
    await play(tester, 2);
    expect(where(f), '/s/MC2');
    expect(find.text(MachineWords.heldTitle), findsOneWidget);
    expect(find.text('7.9 g/dL · range 12.0-15.5 · flag L'), findsOneWidget, reason: 'as the machine printed it');
    await _tap(tester, find.text(MachineWords.release));
    await play(tester, 1);
    expect(find.text(MachineWords.releaseWhy), findsOneWidget);
    await _sheetYes(tester, MachineWords.notNow);
    expect(svc.calls.where((c) => c == 'release'), isEmpty, reason: 'Not now leaves it held');
    await _tap(tester, find.text(MachineWords.release));
    await _sheetYes(tester, MachineWords.yesRelease);
    expect(svc.calls.where((c) => c == 'release'), hasLength(1));
    expect(find.text(MachineWords.heldTitle), findsNothing);
  });

  _journey('J-116 a new machine named and confirmed once; its code mapped to LOINC', (tester) async {
    final svc = MemoryMachinesService.sample();
    final f = await _asha(tester, machines: svc);
    await _tap(tester, find.text('ECG12 · ClinicRoom2'));
    await play(tester, 2);
    expect(where(f), '/s/MC2');
    await _tap(tester, find.text(MachineWords.confirm));
    expect(find.text(MachineWords.word('kind_needed')), findsOneWidget);
    await _tap(tester, find.text(MachineKind.ecg.label));
    await _tap(tester, find.text(MachineWords.confirm));
    expect(find.text(MachineWords.word('name_needed')), findsOneWidget);
    final name = find.widgetWithText(TextField, MachineWords.nameAsk);
    await tester.scrollUntilVisible(name, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(name, 'ECG, room 2');
    await _tap(tester, find.text(MachineWords.confirm));
    await play(tester, 2);
    expect(find.text('ECG, room 2'), findsWidgets);
    expect(find.text(MachineWords.confirmTitle), findsNothing);
    await _tap(tester, find.text('HR'));
    await play(tester, 1);
    await tester.enterText(find.widgetWithText(TextField, MachineWords.loinc).last, '8867-4');
    await _sheetYes(tester, MachineWords.save);
    expect(find.text(MachineWords.codeLine(const MachineCode(code: 'HR', loinc: '8867-4'))), findsOneWidget);
  });

  _journey('J-117 a one-time code to pair a box, with the command for the box', (tester) async {
    final f = await _asha(tester, machines: MemoryMachinesService.sample());
    await _tap(tester, find.text(MachineWords.connect));
    await play(tester, 2);
    expect(where(f), '/s/MC3');
    await _tap(tester, find.text(MachineWords.makeCode));
    await play(tester, 1);
    expect(find.text('KM7Q 1H3P'), findsOneWidget);
    expect(find.text(MachineWords.typeIt('KM7Q1H3P')), findsOneWidget);
  });

  _journey('J-118 unreachable before any read: said in words with Try again, never a sample box', (tester) async {
    final svc = MemoryMachinesService(offline: true);
    await _asha(tester, machines: svc);
    expect(find.text(MachineWords.cantRead), findsOneWidget);
    expect(find.text('Clinic bench box'), findsNothing);
    svc.offline = false;
    await _tap(tester, find.text(MachineWords.tryAgain));
    await play(tester, 1);
    expect(find.text(MachineWords.none), findsOneWidget);
  });

  for (final (size, t) in [(const Size(360, 640), 2.0), (const Size(390, 844), 2.0)]) {
    _journey('J-118b the machines at ${size.width.toInt()}×${size.height.toInt()}, text ${(t * 100).toInt()}%', (
      tester,
    ) async {
      await _asha(tester, machines: MemoryMachinesService.sample(), size: size, t: t);
      expect(find.text('Clinic bench box'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
