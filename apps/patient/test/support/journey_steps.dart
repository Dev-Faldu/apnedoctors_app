import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/screens/live.dart';
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p1_your_rules.dart';

import 'about_driver.dart' show nameInput;
import 'code_driver.dart' show codeInput;
import 'companion_driver.dart';
import 'returning_driver.dart';

/// The steps people take on their way in, shared by the journey tests (test/journeys): the real app through its
/// production routes, against one stand-in account ([JourneyServer]).

/// A clock that reads 10:30 am on 16 December 2026 when the test starts and then runs with the test's own fake time,
/// so a step's 400 ms beat (StepPace) passes as the pumps pass, and the day is the same on every run.
Clock morning() {
  final fake = clock;
  final start = fake.now();
  final anchor = DateTime(2026, 12, 16, 10, 30);
  return Clock(() => anchor.add(fake.now().difference(start)));
}

/// One journey through the real app, on [morning]'s clock.
void journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => withClock(morning(), () => body(tester)));

/// The real app as people get it: Porcelain's Today, the live setup, one stand-in account.
Future<AppFlow> startApp(
  WidgetTester tester,
  JourneyServer server, {
  MemoryLaunchStore? store,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool reduced = true,
  FakeMedsService? meds,
  FakeCompanionService? companion,
  List<String>? dialled,
}) => pumpFlow(
  tester,
  server: server,
  store: store ?? (MemoryLaunchStore()..openedBefore = true),
  porcelainHome: true,
  size: size,
  textScale: textScale,
  reduced: reduced,
  meds: meds,
  companion: companion,
  dialled: dialled,
);

/// Closes the app and opens it again: the same phone (its store and remembered account), the same server.
Future<AppFlow> reopen(WidgetTester tester, AppFlow before, JourneyServer server, int n) => pumpFlow(
  tester,
  server: server,
  store: before.store,
  remembered: before.memory.value,
  signedIn: server.signedIn,
  porcelainHome: true,
  restore: true,
  key: ValueKey('launch $n'),
);

// ---- getting in --------------------------------------------------------------------------------------------------

/// Taps what [f] finds (scrolled into view first) and lets the move play.
Future<void> go(WidgetTester tester, Finder f, [int ms = 900]) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> welcomeToNumber(WidgetTester tester, AppFlow f) async {
  await go(tester, find.text(PzWelcomeCopy.getStarted));
  await play(tester, 2);
  expect(where(f), Routes.getStarted);
}

Future<void> sendCode(WidgetTester tester, AppFlow f, String number) async {
  await tester.enterText(find.byType(EditableText).first, number);
  await tester.pump();
  await go(tester, find.text(PzNumberCopy.send));
  await play(tester, 2);
}

Future<void> typeCode(WidgetTester tester, String code) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.enterText(codeInput, code);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1700));
  await play(tester, 4);
}

/// About you: the name, the born wheels rolled to [yearsAgo] (March), Yes on the sheet, the gender, saved.
Future<void> aboutYou(WidgetTester tester, {required String name, required Gender gender, int yearsAgo = 22}) async {
  await tester.enterText(nameInput, name);
  await tester.pump(const Duration(milliseconds: 300));
  await go(tester, find.text(PzAboutCopy.next), 700);
  await rollYearTo(tester, clock.now().year - yearsAgo);
  await go(tester, find.text(PzAboutCopy.next), 700);
  await go(tester, find.text(PzAboutCopy.yes), 700);
  if (gender == Gender.another || gender == Gender.undisclosed) {
    await go(tester, find.text(PzAboutCopy.otherGenders), 700);
  }
  await go(tester, find.text(gender.label), 600);
  await go(tester, find.text(PzAboutCopy.next), 500);
  await play(tester, 3);
}

/// Rolls the year wheel one row at a time until it reads [year].
Future<void> rollYearTo(WidgetTester tester, int year) async {
  for (var i = 0; i < 6 && find.bySemanticsLabel(PzAboutCopy.year).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
  int now() => int.parse(tester.getSemantics(find.bySemanticsLabel(PzAboutCopy.year)).value);
  final wheel = find.byType(ListWheelScrollView).last;
  for (var i = 0; i < 120 && now() != year; i++) {
    await tester.drag(wheel, Offset(0, now() < year ? -44 : 44));
    await tester.pumpAndSettle();
  }
  expect(now(), year);
}

/// Your rules: I agree, the name signs, Continue.
Future<void> agreeToRules(WidgetTester tester) async {
  await signRules(tester);
  await go(tester, find.text('Continue'));
  await play(tester, 2);
}

/// Your rules: I agree, and the name signs (Continue not yet pressed).
Future<void> signRules(WidgetTester tester) async {
  await tester.drag(find.byType(YourRules), const Offset(0, -900));
  await tester.pump(const Duration(milliseconds: 900));
  await go(tester, find.text('I agree'));
  await waitFor(tester, find.text('Continue')); // the name signs, then each number ticks
}

/// Pumps until [f] finds something (at most [seconds]); fails if it never does.
Future<void> waitFor(WidgetTester tester, Finder f, {int seconds = 6}) async {
  for (var i = 0; i < seconds * 4 && f.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(f, findsWidgets);
}

/// The text field whose hint says [hint].
Finder field(String hint) => find.widgetWithText(TextField, hint);

// ---- the plan's setup, after your rules (deep 01) ----------------------------------------------------------------

/// G8 your health: a blood group if given ([blood] as spoken, "B positive"), then Continue to G9.
Future<void> yourHealth(WidgetTester tester, AppFlow f, {String? blood}) async {
  expect(where(f), '/s/G8');
  if (blood != null) await go(tester, find.bySemanticsLabel('Blood group $blood'), 500);
  await go(tester, find.text('Continue'));
  await play(tester, 2);
  expect(where(f), '/s/G9');
}

/// G9 medicines: one strip typed as printed (the camera's reading waits for the private endpoint), or none.
Future<void> yourMedicines(WidgetTester tester, AppFlow f, {String? strip, String? strength}) async {
  expect(where(f), '/s/G9');
  if (strip == null) {
    await go(tester, find.text('I don’t take any'));
  } else {
    await tester.enterText(field('Name, as printed'), strip);
    if (strength != null) await tester.enterText(field('Strength, like 500 mg (if it says)'), strength);
    await tester.pump();
    await go(tester, find.text('Add to my list'), 500);
    await go(tester, find.text('These are right'));
  }
  await play(tester, 2);
  expect(where(f), '/s/G9-call');
}

/// G9 who to call: typed, with who they are to you; Continue saves the medical ID (on to MD17 once it's saved).
Future<void> whoToCall(
  WidgetTester tester, {
  required String name,
  required String phone,
  String relation = 'Mumma',
}) async {
  await tester.enterText(field('Their name'), name);
  await tester.enterText(field('Their mobile number'), phone);
  await tester.pump();
  await go(tester, find.text(relation), 400);
  await go(tester, find.text('Continue'), 1200);
  await play(tester, 2);
}

/// MD17 your day: the guesses kept, then Looks right.
Future<void> yourDay(WidgetTester tester, AppFlow f) async {
  expect(where(f), '/s/MD17');
  for (var i = 0; i < 3; i++) {
    await go(tester, find.text('Next'), 700);
  }
  await go(tester, find.text('Looks right'), 1200);
  await play(tester, 2);
  expect(where(f), '/s/G13');
}

/// G13 ABHA (waits for ABDM: Later), HT, G15 (Later), AP, and G16: notifications turned on, or Not now. Ends at EN.
Future<void> restOfSetup(WidgetTester tester, AppFlow f, {bool notifications = true}) async {
  expect(where(f), '/s/G13');
  await go(tester, find.text('Later'));
  expect(where(f), '/s/HT');
  await go(tester, find.text('Continue'));
  expect(where(f), '/s/G15');
  await go(tester, find.text('Later'));
  expect(where(f), '/s/AP');
  await go(tester, find.text('Continue'), 1200);
  expect(where(f), '/s/G16');
  if (notifications) {
    await go(tester, find.text('Turn on notifications'), 1200);
    await waitFor(tester, find.text('Continue'));
    await go(tester, find.text('Continue'), 1200);
  } else {
    await go(tester, find.text('Not now'), 1200);
  }
  await play(tester, 2);
  expect(where(f), '/s/EN');
}

/// EN does the real work, then the first Today (G17): with motion the a glides into Today by itself; with reduced
/// motion Open Today waits once everything is ready (EN-04).
Future<void> enterToday(WidgetTester tester, AppFlow f) async {
  expect(where(f), '/s/EN');
  for (var i = 0; i < 120 && where(f) == '/s/EN'; i++) {
    if (find.text('Open Today').evaluate().isNotEmpty) {
      await go(tester, find.text('Open Today'), 2000);
      break;
    }
    await tester.pump(const Duration(milliseconds: 250));
  }
  await play(tester, 4);
  // with motion Today rises inside EN itself, and the phone notes it, so opened again it opens on Today
  if (where(f) == '/s/EN') {
    expect(LiveSetup.decode(f.store.setupDraft).at, 'G17');
  } else {
    expect(where(f), '/s/G17');
  }
  expect(find.byType(TodayHome), findsOneWidget);
}
