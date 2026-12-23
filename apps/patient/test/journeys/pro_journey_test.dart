// Journeys J-80 … J-86: a doctor's Pro in the real app, through the production routes, against stand-ins that keep the
// server's rules (FakeProService, FakeDoctorService, FakeBookService). The founder, 2026-12-23: "i have doubt that
// everythign is not coneect dtafbase backend with the frontend". Applying in Porcelain saves for real (P3 → S1 → P3c →
// P3d → P4); refusals are said in words; one thing to fix opens only that; approved opens the day (P5) from `my_day`,
// whose tokens move for real (call in, here, seen, didn't come only once their time has come); pausing and "Here for
// patients"; not approved yet; the old doctor routes land on Porcelain; both phone sizes at 100% and 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/features/book/book.dart' show DayVisit, VisitStatus, istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProReview, LiveProWords, RegWords;
import 'package:apnedoctors/screens/pro/pro2_the_day.dart' show LiveDayWords, LiveProToday;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

MemoryLaunchStore doctorStore() => _doctor();
List<DayVisit> tuesdayTokens() => _tuesdayTokens();

MemoryLaunchStore _doctor() => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = 'doctor'
  ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false});

final _today = istDay(bookNow);

DateTime _at(int h, int m) =>
    DateTime.utc(_today.year, _today.month, _today.day, h, m).subtract(const Duration(hours: 5, minutes: 30));

DayVisit _visit(String id, int token, int h, int m, String name, VisitStatus s, {String? reason, int? age}) => DayVisit(
  id: id,
  token: token,
  startsAt: _at(h, m),
  endsAt: _at(h, m + 15),
  visitorName: name,
  visitorAge: age,
  reason: reason,
  status: s,
);

/// Asha Rao's Tuesday: Ravi seen at 9:45, Meera checked in for 10:00, Kiran booked for 10:30.
List<DayVisit> _tuesdayTokens() => [
  _visit('v-ravi', 1, 9, 45, 'Ravi Patel', VisitStatus.done, age: 61),
  _visit('v-meera', 2, 10, 0, 'Meera Joshi', VisitStatus.checkedIn, reason: 'Sore throat for 3 days', age: 29),
  _visit('v-kiran', 3, 10, 30, 'Kiran Shah', VisitStatus.booked, age: 34),
];

Future<AppFlow> _open(
  WidgetTester tester, {
  required FakeProService pro,
  FakeDoctorService? doctor,
  FakeBookService? book,
  FakePicker? picker,
  Size size = const Size(390, 844),
  double textScale = 1,
  String initial = '/',
}) async {
  final f = await pumpFlow(
    tester,
    initial: initial,
    restore: initial == '/',
    signedIn: true,
    store: _doctor(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    pro: pro,
    doctor: doctor ?? FakeDoctorService(verified: false),
    book: book ?? FakeBookService(day: _tuesdayTokens(), now: bookNow),
    picker: picker ?? FakePicker(file: pdf, photo: jpg),
  );
  await play(tester, 2);
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Finder _field(String hint) => find.widgetWithText(TextField, hint);

void main() {
  _journey('J-80 a doctor applies in Porcelain, and every step saves to the server', (tester) async {
    final pro = FakeProService();
    final picker = FakePicker(file: pdf, photo: jpg);
    final f = await _open(tester, pro: pro, picker: picker);
    // the doctor's kind on this phone opens where their application stands: nothing yet
    expect(where(f), '/s/P4');
    expect(find.byType(LiveProReview), findsOneWidget);
    expect(find.text(LiveProWords.draftTitle), findsWidgets);
    await _tap(tester, find.text(LiveProWords.finish));
    await play(tester, 2);
    expect(where(f), '/s/P3');

    // their registration, as printed; the name comes from the account
    await _tap(tester, find.text(RegWords.national));
    await tester.enterText(_field(RegWords.number), 'G-28411');
    await tester.enterText(_field(LiveProWords.year), '2014');
    await tester.pump();
    expect(find.text('Asha Rao'), findsWidgets);
    await _tap(tester, find.text(LiveProWords.go));
    await play(tester, 2);
    expect(pro.saves.last, {
      'full_name': 'Asha Rao',
      'council': RegWords.nmc,
      'registration_number': 'G-28411',
      'registration_year': '2014',
    });
    expect(f.store.proKind, 'doctor');
    expect(where(f), '/s/S1');

    // their specialty, from their highest qualification; a person checks it against the degree
    await _tap(tester, find.text('MD (General Medicine)'));
    expect(find.text(LiveProWords.specAs('a general physician')), findsOneWidget);
    await _tap(tester, find.text(LiveProWords.go));
    await play(tester, 2);
    expect(pro.saves.last, {'speciality': 'General medicine'});
    expect(where(f), '/s/P3c');

    // two papers: nothing moves on until both are attached
    await _tap(tester, find.text(LiveProWords.go));
    expect(where(f), '/s/P3c');
    await _tap(tester, find.text('Take a photo'));
    await play(tester, 1);
    expect(pro.uploads.last, (ProDoc.certificate, 'IMG_2041.jpg'));
    await _tap(tester, find.text('Choose a file').last);
    await play(tester, 1);
    expect(pro.uploads.last, (ProDoc.governmentId, 'registration.pdf'));
    await _tap(tester, find.text(LiveProWords.go));
    await play(tester, 2);
    expect(where(f), '/s/P3d');

    // the selfie with the front camera, then it goes for checking once
    await _tap(tester, find.text(LiveProWords.takeSelfie));
    await play(tester, 1);
    expect(picker.fronts.last, isTrue);
    expect(pro.uploads.last.$1, ProDoc.selfie);
    await _tap(tester, find.text(LiveProWords.send));
    await play(tester, 2);
    expect(pro.submits, 1);
    expect(where(f), '/s/P4');
    expect(find.text(LiveProWords.waitTitle), findsWidgets);
  });

  _journey('J-81 what the server refuses is said in words, and nothing pretends it went', (tester) async {
    final pro = FakeProService(saveRefusal: const ProSaveRefused('registration_taken'));
    final f = await _open(tester, pro: pro);
    await _tap(tester, find.text(LiveProWords.finish));
    await play(tester, 2);
    await _tap(tester, find.text(RegWords.national));
    await tester.enterText(_field(RegWords.number), 'G-28411');
    await tester.enterText(_field(LiveProWords.year), '2014');
    await _tap(tester, find.text(LiveProWords.go));
    await play(tester, 1);
    expect(where(f), '/s/P3');
    expect(find.text(RegWords.takenTitle), findsOneWidget);

    // sending without the selfie: the server names what's missing
    pro
      ..saveRefusal = null
      ..app = doctorApp(documents: {ProDoc.certificate, ProDoc.governmentId})
      ..submitRefusal = const ProSubmitRefused('document_missing', what: 'selfie');
    f.router.go('/s/P3d');
    await play(tester, 2);
    // the selfie isn't attached, so Send waits for it
    await _tap(tester, find.text(LiveProWords.send));
    expect(pro.submits, 0);

    // the account can't be reached: where it stands says so, with Try again
    pro
      ..app = null
      ..unreachable = true;
    f.router.go('/s/P4');
    await play(tester, 2);
    // what was read last stays, with a line that says so (cache-first)
    expect(find.text(LiveProWords.readFail), findsWidgets);
    expect(find.text(LiveProWords.draftTitle), findsWidgets);
    pro.unreachable = false;
    await _tap(tester, find.text(LiveProWords.finish));
    await play(tester, 2);
    expect(where(f), '/s/P3');
  });

  _journey('J-82 one thing to fix opens only that, in the reviewer\'s words', (tester) async {
    final pro = FakeProService(
      app: doctorApp(
        status: ProStatus.needsChanges,
        documents: {ProDoc.certificate, ProDoc.governmentId, ProDoc.selfie},
        fixFields: ['certificate'],
        reason: 'The certificate is cut off at the bottom.',
      ),
    );
    final f = await _open(tester, pro: pro);
    expect(where(f), '/s/P4');
    expect(find.text(LiveProWords.fixTitle), findsWidgets);
    expect(find.text('The certificate is cut off at the bottom.'), findsOneWidget);
    await _tap(tester, find.text(LiveProWords.fixGo));
    await play(tester, 2);
    expect(where(f), '/s/P3c');
  });

  _journey('J-83 approved: the day from my_day, each token moved for real', (tester) async {
    final pro = FakeProService(app: doctorApp(status: ProStatus.approved));
    final doctor = FakeDoctorService();
    final book = FakeBookService(day: _tuesdayTokens(), now: bookNow);
    final f = await _open(tester, pro: pro, doctor: doctor, book: book);
    expect(find.text(LiveProWords.yesName('Asha Rao')), findsWidgets);
    await _tap(tester, find.text(LiveProWords.yesGo));
    await play(tester, 2);
    expect(where(f), '/s/P5');
    expect(find.byType(LiveProToday), findsOneWidget);
    expect(find.text(LiveDayWords.greeting(10, 'Rao')), findsOneWidget);
    expect(find.text(LiveDayWords.dayLine(3, 1, 2)), findsOneWidget);
    expect(find.text('Rao Clinic'), findsOneWidget);

    // Meera checked in first: her own words are in the card; call her in, she's here, seen
    expect(find.text('Meera Joshi, 29'), findsOneWidget);
    expect(find.textContaining('Sore throat for 3 days'), findsWidgets);
    await _tap(tester, find.text('Call in'));
    await play(tester, 1);
    expect(book.advanced.last, ('v-meera', VisitStatus.called));
    expect(find.textContaining(LiveDayWords.calledLine('Meera', null)), findsOneWidget);
    await _tap(tester, find.text('Meera’s here'));
    await play(tester, 1);
    expect(book.advanced.last, ('v-meera', VisitStatus.inRoom));
    await _tap(tester, find.text('Seen'));
    await play(tester, 1);
    expect(book.advanced.last, ('v-meera', VisitStatus.done));
    expect(find.text(LiveDayWords.seenLine('Meera Joshi')), findsOneWidget);

    // Kiran's 10:30 hasn't come: called in, "didn't come" waits for their time
    expect(find.text('Kiran Shah, 34'), findsOneWidget);
    await _tap(tester, find.text('Call in'));
    await play(tester, 1);
    await _tap(tester, find.text('Didn’t come'));
    expect(find.text(LiveDayWords.tooEarly), findsOneWidget);
    expect(book.advanced.last, ('v-kiran', VisitStatus.called));

    // pause new bookings till the end of today; here for patients
    await _tap(tester, find.text('Pause new bookings'));
    await play(tester, 1);
    expect(book.paused.last, _at(23, 45));
    expect(find.text('Paused. People already booked keep their tokens.'), findsOneWidget);
    await _tap(tester, find.text(LiveDayWords.here));
    await play(tester, 1);
    expect(doctor.sent, [true]);

    // a token's brief opens the live brief for that token (every token today sits above the desk: scroll back up)
    final row = find.text(LiveDayWords.row(_tuesdayTokens()[2]));
    if (row.evaluate().isEmpty) {
      await tester.scrollUntilVisible(row, -200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
    }
    await _tap(tester, row);
    await play(tester, 2);
    expect(where(f), Routes.brief);
  });

  _journey('J-84 not approved yet: the day says so and points to where it stands', (tester) async {
    final pro = FakeProService(app: doctorApp(status: ProStatus.checking));
    final f = await _open(tester, pro: pro, initial: Routes.myDay);
    // the old doctor's day lands on Porcelain's
    expect(where(f), '/s/P5');
    expect(find.text(LiveDayWords.waitTitle), findsOneWidget);
    await _tap(tester, find.text(LiveDayWords.waitGo));
    await play(tester, 2);
    expect(where(f), '/s/P4');
    expect(find.text(LiveProWords.waitTitle), findsWidgets);
  });

  _journey('J-85 back to their own health forgets Pro on this phone, the application stays', (tester) async {
    final pro = FakeProService(app: doctorApp(status: ProStatus.submitted));
    final f = await _open(tester, pro: pro);
    expect(where(f), '/s/P4');
    await _tap(tester, find.text('Use ApneDoctors as a patient'));
    await play(tester, 2);
    expect(f.store.proKind, isNull);
    expect(pro.app?.status, ProStatus.submitted);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0), (const Size(360, 640), 1.0)]) {
    _journey('J-86 Pro on the live services at ${size.width.toInt()}×${size.height.toInt()}, text ${scale * 100}%', (
      tester,
    ) async {
      final pro = FakeProService();
      final f = await _open(tester, pro: pro, doctor: FakeDoctorService(), size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      for (final id in ['P3', 'S1', 'P3c', 'P3d']) {
        f.router.go('/s/$id');
        await play(tester, 2);
        expect(tester.takeException(), isNull, reason: id);
      }
      pro.app = doctorApp(status: ProStatus.approved);
      f.router.go('/s/P5');
      await play(tester, 3);
      expect(tester.takeException(), isNull, reason: 'P5');
      expect(find.byType(LiveProToday), findsOneWidget);
    });
  }
}
