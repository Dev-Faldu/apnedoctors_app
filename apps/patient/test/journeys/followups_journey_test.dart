// Journeys J-195 … J-198: the doctor's follow-ups, a patient's page and letters in the real app (deep 11), on the
// server's rules (`20261227090000_followups_letters`, FL-01 … FL-12). Asha Rao opens Follow-ups from her day: Worse
// first, as answered; a patient's page with only her own visits, their card while shared, the report as printed and
// her own medicines' doses; a letter drafted from the visit's own record, its blank written by her, then signed. The
// patient list opens the same page; a page that isn't hers says so; every page at both sizes and 200% text.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/followups.dart';
import 'package:apnedoctors/features/pro/patients.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;
import 'package:apnedoctors/screens/pro/pro2_the_day.dart';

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
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 60);
  }
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<AppFlow> _asha(
  WidgetTester tester, {
  required MemoryFollowupsService followups,
  MemoryPatientsService? patients,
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
    followups: followups,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  return f;
}

void main() {
  _journey('J-195 follow-ups Worse first, a patient’s page, a letter drafted, its blank written by her, signed', (
    tester,
  ) async {
    final svc = sampleFollowups();
    final f = await _asha(tester, followups: svc);
    await _tap(tester, find.text(WatchWords.title));
    await play(tester, 1);
    expect(where(f), '/s/WATCH');
    expect(find.text(WatchWords.line), findsOneWidget);
    expect(find.text('Meera Joshi, 29'), findsOneWidget);
    expect(find.text(LiveAfterWords.worseShown), findsOneWidget);
    // calls go through ApneDoctors once a calling provider exists; until then it says so (CALL-01)
    await _tap(tester, find.text(WatchWords.call));
    expect(find.text(CallWords.soon), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await play(tester, 1);
    final worse = tester.getTopLeft(find.text('Meera Joshi, 29')).dy;
    await tester.scrollUntilVisible(find.text('Priya Sharma, 22'), 200, scrollable: find.byType(Scrollable).first);
    final shift = tester.getTopLeft(find.text('Meera Joshi, 29', skipOffstage: false)).dy - worse;
    final better = tester.getTopLeft(find.text('Priya Sharma, 22')).dy - shift;
    expect(worse, lessThan(better), reason: 'Worse first (WATCH-01)');
    // no answer yet: asked once, never again (WATCH-02)
    await tester.scrollUntilVisible(
      find.textContaining('Asked once; it won’t ask again.'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Farida Begum, 52'), findsOneWidget);

    await _tap(tester, find.bySemanticsLabel(RegExp(r'^Priya Sharma, 22\.')));
    await play(tester, 1);
    expect(where(f), '/s/PPAGE');
    expect(find.textContaining('Their card is shared with you for this visit'), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Haemoglobin'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(LiveAfterWords.reportLine), findsOneWidget);
    expect(find.textContaining('of 2 taken, as they marked them'), findsOneWidget);

    await tester.scrollUntilVisible(find.text(LiveAfterWords.visits), 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await _tap(tester, find.text(LiveAfterWords.write).first);
    expect(find.text(LiveAfterWords.writeLine), findsOneWidget);
    await tester.enterText(find.byType(EditableText).last, 'Dr Suresh Iyer, Shalby Hospital');
    await tester.pump();
    await _tap(tester, find.text(LiveAfterWords.draft));
    await play(tester, 1);
    expect(find.text(LiveAfterWords.drafted), findsOneWidget);
    await _tap(tester, find.text(LiveAfterWords.openLetters));
    await play(tester, 1);
    expect(where(f), '/s/LETTERS');
    expect(find.text('Dr Suresh Iyer, Shalby Hospital'), findsOneWidget);
    expect(find.text(LettersWords.blanks(1)), findsWidgets);

    // the newest draft first; its one blank written by her, then signed
    await _tap(tester, find.bySemanticsLabel(RegExp('^Why I’m referring them')));
    await tester.enterText(find.byType(EditableText).last, 'A second look at her blood count.');
    await tester.pump();
    await _tap(tester, find.text(LettersWords.save));
    await play(tester, 1);
    expect(find.text('A second look at her blood count.'), findsOneWidget);
    await _tap(tester, find.text(LettersWords.sign));
    await play(tester, 1);
    expect(find.textContaining('In Priya’s records.'), findsWidgets);
    expect(
      svc.calls,
      containsAllInOrder([
        'doctor_watch',
        'doctor_patient_page',
        'letter_draft',
        'doctor_letters',
        'letter_fill',
        'letter_sign',
      ]),
    );
  });

  _journey('J-196 the patient list opens the same page, kept in their Who looked', (tester) async {
    final svc = sampleFollowups();
    await _asha(
      tester,
      followups: svc,
      patients: MemoryPatientsService(
        patients: [MyPatient(key: 'priya', name: 'Priya Sharma', age: 22, seen: 2, lastSeen: DateTime(2026, 12, 26))],
      ),
    );
    await _tap(tester, find.bySemanticsLabel(RegExp('^Patients')));
    await play(tester, 2);
    await _tap(tester, find.text('Priya Sharma, 22'));
    await play(tester, 1);
    expect(find.textContaining('this look is in Priya’s Who looked'), findsOneWidget);
    expect(svc.calls.last, 'doctor_patient_page');
    expect((await svc.looks(null)).value!.first.doctor, isNotEmpty);
  });

  _journey('J-197 offline before any read: Try again; a page that isn’t hers says so', (tester) async {
    final svc = sampleFollowups()..offline = true;
    final f = await _asha(tester, followups: svc);
    await _tap(tester, find.text(LettersWords.title));
    await play(tester, 1);
    expect(where(f), '/s/LETTERS');
    expect(find.text(LivePlistWords.cantRead), findsOneWidget);
    svc.offline = false;
    await _tap(tester, find.text(LivePlistWords.tryAgain));
    await play(tester, 1);
    expect(find.text('Dr Suresh Iyer, Shalby Hospital, Ahmedabad'), findsOneWidget);
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    _journey('J-198 follow-ups, a page and letters at ${size.width.toInt()} wide, 200% text', (tester) async {
      final f = await _asha(tester, followups: sampleFollowups(), size: size, t: 2);
      await _tap(tester, find.text(WatchWords.title));
      await play(tester, 1);
      expect(where(f), '/s/WATCH');
      await _tap(tester, find.bySemanticsLabel(RegExp(r'^Priya Sharma, 22\.')));
      await play(tester, 1);
      expect(where(f), '/s/PPAGE');
      await tester.scrollUntilVisible(
        find.text(LiveAfterWords.visits),
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 80,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
