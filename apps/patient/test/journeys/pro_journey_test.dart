// Journeys J-80 … J-90: a doctor's Pro in the real app, through the production routes, against the stand-in desk that
// keeps the server's rules (SampleProDesk: refusals, the document set, asking back once, signing once). Signing up from
// the switch to "with a person" (PRO-15); approved, then how they practise and their tools (PRO-16); the day: call in,
// the pad, sign, sent, seen (PRO-17); a stated allergy word in a medicine (PRO-18, P19); fixing only what a person named
// (PRO-19); a red flag in the inbox, asked back once (PRO-20, PRO-12); the desk out of reach, nothing kept (PRO-21) and
// after a read (PRO-22); a small phone at 200% (PRO-23); back to the patient side (PRO-24).
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/features/book/book.dart' show VisitStatus, istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pro/pro_words.dart';
import 'package:apnedoctors/screens/pro/pro_kit.dart' show resetProSamples;
import 'package:apnedoctors/screens/pro/pro_sample.dart';

import '../support/returning_driver.dart';

/// India's clock from 10:00 am on Tuesday 1 December 2026, running with the test's fake time.
Clock _from(DateTime start) {
  final fake = clock;
  final at = fake.now();
  return Clock(() => start.add(fake.now().difference(at)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) => testWidgets(name, (tester) async {
  resetProSamples();
  await withClock(_from(bookNow), () => body(tester));
});

MemoryLaunchStore _doctor() => MemoryLaunchStore()
  ..openedBefore = true
  ..proKind = 'doctor';

/// The app reopened by a signed-in doctor: the switch into Pro, then where they stand.
Future<AppFlow> _reopen(
  WidgetTester tester,
  SampleProDesk desk, {
  MemoryLaunchStore? store,
  Size size = const Size(390, 844),
  double text = 1,
  String initial = '/',
}) async {
  final f = await pumpFlow(
    tester,
    initial: initial,
    store: store ?? _doctor(),
    signedIn: true,
    restore: initial == '/',
    proDesk: desk,
    picker: FakePicker(file: pdf, photo: jpg),
    size: size,
    textScale: text,
  );
  await play(tester, 4);
  return f;
}

/// The page's own vertical scroll.
Finder _page() => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// Scrolls the page down until [f] is built (a long page builds what's below as it comes into view).
Future<void> _reveal(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
    final s = _page();
    if (s.evaluate().isEmpty) return;
    await tester.drag(s, const Offset(0, -220), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _sees(WidgetTester tester, Finder f, [Matcher m = findsWidgets]) async {
  await _reveal(tester, f);
  expect(f, m);
}

Future<void> _tap(WidgetTester tester, String text, {int at = 0}) async {
  final f = find.text(text);
  await _reveal(tester, f);
  expect(f, findsWidgets, reason: '“$text” on screen');
  await tester.ensureVisible(f.at(at));
  await tester.pump();
  await tester.tap(f.at(at), warnIfMissed: false);
  await play(tester, 2);
}

/// Types into the field showing [hint].
Future<void> _type(WidgetTester tester, String hint, String value) async {
  final f = find.widgetWithText(TextField, hint);
  await _reveal(tester, f);
  expect(f, findsOneWidget, reason: 'a field for “$hint”');
  await tester.ensureVisible(f);
  await tester.enterText(f, value);
  await tester.pump();
}

/// Asks the stand-in desk directly, moving the test's clock on while its reply comes (it answers after 120 ms).
Future<T> _ask<T>(WidgetTester tester, Future<T> call) async {
  late T value;
  var done = false;
  unawaited(
    call.then((v) {
      value = v;
      done = true;
    }),
  );
  for (var i = 0; i < 20 && !done; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(done, isTrue, reason: 'the desk answered');
  return value;
}

/// Ends the journey with nothing left running.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  _journey('J-80 PRO-15 a doctor signs up in Pro: the switch, what they practise, the registration, papers, selfie, '
      'with a person', (tester) async {
    final desk = SampleProDesk(ProStage.fresh);
    final f = await _reopen(tester, desk);
    expect(where(f), '/s/P2', reason: 'the switch, then nothing yet: what they practise');
    expect(find.text('What do you practise?'), findsOneWidget);

    // nothing chosen: said, nothing saved
    await _tap(tester, 'Continue');
    expect(find.text('Choose what you practise.'), findsOneWidget);
    expect(desk.calls.where((c) => c == 'save'), isEmpty);

    await _tap(tester, 'Doctor');
    await _tap(tester, 'Continue');
    expect(where(f), '/s/P3');
    expect(desk.app?.details['profession'], 'doctor');

    // a state council: the state is asked, and the council's own name is kept
    await _tap(tester, 'A state medical council');
    await _tap(tester, 'Gujarat');
    await _type(tester, 'G-12345', 'G-28411');
    await _type(tester, '2014', '2014');
    await _type(tester, 'Dr is added for you', 'Asha Rao');
    await _type(tester, Profession.doctor.degrees, 'MBBS, MD (Medicine)');
    final found = specialtiesFrom('MBBS, MD (Medicine)', Profession.doctor);
    expect(
      find.text(found.map((s) => s.label).join(', ')),
      findsOneWidget,
      reason: 'read from the degrees, never chosen',
    );
    await _tap(tester, 'Continue');
    expect(where(f), '/s/P3b');
    expect(desk.app?.details['council'], councilName(Profession.doctor, 'A state medical council', state: 'Gujarat'));
    expect(desk.app?.details['speciality'], specialityField(found));

    await _tap(tester, 'This is right');
    expect(where(f), '/s/P3c');
    // three papers, each a file
    for (var i = 0; i < 3; i++) {
      await _tap(tester, 'Choose a file', at: i);
    }
    expect(desk.calls.where((c) => c.startsWith('upload:')), [
      'upload:certificate',
      'upload:degree',
      'upload:government_id',
    ]);
    await _sees(tester, find.text('Attached. A person reads it.'), findsNWidgets(3));
    await _tap(tester, 'Continue');
    expect(where(f), '/s/P3d');
    await _tap(tester, 'Take the selfie');
    await _tap(tester, 'Send for checking');
    expect(where(f), '/s/P4');
    expect(find.text('With a person now'), findsOneWidget);
    expect(desk.calls.where((c) => c == 'submit'), hasLength(1), reason: 'sent once');
    expect(desk.app?.status, ProStatus.submitted);
    await _end(tester);
  });

  _journey('J-81 PRO-16 approved: what was read from the register, how they practise, their tools, their Pro', (
    tester,
  ) async {
    final desk = SampleProDesk(ProStage.approved);
    final f = await _reopen(tester, desk);
    expect(where(f), '/s/S1');
    expect(find.text('You’re verified'), findsOneWidget);
    await _tap(tester, 'Continue');
    expect(where(f), '/s/S2');
    await _tap(tester, 'Video visits');
    await _tap(tester, 'Continue');
    expect(where(f), '/s/S3');
    await _tap(tester, '9:00 am');
    await _tap(tester, 'Open my Pro');
    expect(where(f), '/s/P5');
    final me = await _ask(tester, desk.me());
    expect(me?.setup?.briefAt, '09:00');
    expect(me?.setup?.practises, containsAll(['opd', 'video']));
    await _end(tester);
  });

  _journey('J-82 PRO-17 the day: the patient in the room, the pad, check it once, sign, sent, seen, the next one', (
    tester,
  ) async {
    final desk = SampleProDesk(ProStage.verified);
    final f = await _reopen(tester, desk);
    expect(where(f), '/s/P5');
    expect(find.text('Kamla Sharma, 61'), findsWidgets);

    await _tap(tester, 'Write prescription');
    expect(where(f), '/s/P12');
    expect(find.text('Allergy: Penicillin (their card, shared today)'), findsOneWidget);

    // nothing written: Check it once says what to add, nothing is signed
    await _tap(tester, 'Check it once');
    expect(find.text('Add a medicine, a test or advice'), findsOneWidget);

    await _tap(tester, 'Add a medicine');
    expect(where(f), '/s/P17');
    await _type(tester, 'Paracetamol 500 mg', 'Paracetamol 500 mg');
    // no time of day: said, nothing saved
    await _tap(tester, 'Done');
    expect(find.text('Pick at least one time of day.'), findsWidgets);
    await _tap(tester, 'Morning');
    await _tap(tester, 'Night');
    await _tap(tester, '3 days');
    expect(
      find.textContaining('Take 1 tablet every morning and night'),
      findsWidgets,
      reason: 'how Kamla will read it',
    );
    await _tap(tester, 'Done');
    expect(where(f), '/s/P12');
    expect(find.text('Paracetamol 500 mg'), findsOneWidget);

    await _tap(tester, 'Check it once');
    expect(where(f), '/s/P21');
    await _tap(tester, 'Sign and send');
    expect(where(f), '/s/P22');
    await _tap(tester, 'See where it went');
    expect(where(f), '/s/P23');
    expect(find.text('Kamla’s phone'), findsOneWidget);
    await _tap(tester, 'Seen, back to Today');
    expect(where(f), '/s/P5');
    final day = await _ask(tester, desk.day(istDay(clock.now())));
    expect(day.visits.singleWhere((v) => v.id == 'v2').status, VisitStatus.done);
    expect(desk.calls.where((c) => c == 'pad_sign'), hasLength(1), reason: 'signed once');
    // Today read again at once, not at its next 20-second read: Kamla seen, the next patient up (Ravi, already here)
    expect(find.text('2 of 5 seen'), findsOneWidget);
    await tester.fling(_page(), const Offset(0, 3000), 4000);
    await play(tester, 2);
    expect(find.text('Ravi Patel, 47'), findsWidgets);
    expect(find.text('Call in'), findsOneWidget);
    await _end(tester);
  });

  _journey('J-83 PRO-18 a medicine with their stated allergy word: choose another, or keep it noted', (tester) async {
    final desk = SampleProDesk(ProStage.verified);
    final f = await _reopen(tester, desk);
    await _tap(tester, 'Write prescription');
    await _tap(tester, 'Add a medicine');
    await _type(tester, 'Paracetamol 500 mg', 'Penicillin V 250 mg');
    await _tap(tester, 'Morning');
    await _tap(tester, 'Done');
    expect(where(f), '/s/P19');
    expect(find.text('Check their allergy'), findsOneWidget);
    await _tap(tester, 'Choose another');
    expect(where(f), '/s/P12');
    expect(find.text('Penicillin V 250 mg'), findsNothing, reason: 'taken off the pad');

    await _tap(tester, 'Add a medicine');
    await _type(tester, 'Paracetamol 500 mg', 'Penicillin V 250 mg');
    await _tap(tester, 'Morning');
    await _tap(tester, 'Done');
    await _tap(tester, 'Keep it, I’ve checked');
    expect(where(f), '/s/P12');
    expect(find.text('Kept by the doctor despite a stated allergy'), findsOneWidget);
    await _end(tester);
  });

  _journey('J-84 PRO-19 fixing only what a person named, then sent again', (tester) async {
    final desk = SampleProDesk(ProStage.fix);
    final f = await _reopen(tester, desk);
    expect(where(f), '/s/P4b');
    expect(find.text('2 things to fix'), findsOneWidget);

    // sending before the new degree: says what's still needed
    await _tap(tester, 'Send it again');
    await _sees(tester, find.text('Still needed: a new degree.'), findsOneWidget);
    expect(desk.calls.where((c) => c == 'submit'), isEmpty);

    await _tap(tester, 'Your degree');
    expect(where(f), '/s/P3c');
    expect(find.text('Kept as you sent it.'), findsNWidgets(2), reason: 'only the degree opens');
    await _tap(tester, 'Take a photo');
    await _tap(tester, 'Continue');
    expect(where(f), '/s/P4b', reason: 'back to the list of fixes');
    expect(find.text('New one sent'), findsOneWidget);

    await _tap(tester, 'Year of registration');
    expect(where(f), '/s/P3');
    expect(find.widgetWithText(TextField, 'G-12345'), findsNothing, reason: 'the number is kept as sent');
    final year = find.widgetWithText(TextField, '2012');
    await _reveal(tester, year);
    await tester.ensureVisible(year);
    await tester.enterText(year, '2014');
    await _tap(tester, 'Continue');
    expect(where(f), '/s/P4b');
    await _tap(tester, 'Send it again');
    expect(where(f), '/s/P4');
    expect(desk.app?.status, ProStatus.submitted);
    await _end(tester);
  });

  _journey('J-85 PRO-20 PRO-12 a red flag in the inbox, never drafted: asked back once', (tester) async {
    final desk = SampleProDesk(ProStage.verified);
    final f = await _reopen(tester, desk, initial: '/s/INBOX');
    expect(where(f), '/s/INBOX');
    expect(find.text('RED FLAG'), findsOneWidget);
    expect(find.textContaining('We never draft a reply to a red flag.'), findsOneWidget);
    await _tap(tester, 'Ask them to come back sooner');
    await _tap(tester, 'Send the note');
    expect(find.textContaining('has a note with a way to book you'), findsOneWidget);
    expect(find.text('Ask them to come back sooner'), findsNothing, reason: 'once per visit');
    expect(desk.calls.where((c) => c == 'ask_back'), hasLength(1));
    expect(await _ask(tester, desk.askBack('p-kamla')), 'asked_already', reason: 'the server says the same');
    await _end(tester);
  });

  _journey('J-86 PRO-21 the desk out of reach with nothing kept: said so, Try again, then their Pro', (tester) async {
    final desk = SampleProDesk(ProStage.verified)..off = true;
    final f = await _reopen(tester, desk);
    expect(where(f), '/s/P0');
    expect(find.text(ProWords.cantReach), findsOneWidget);
    expect(find.text(ProWords.asPatient), findsOneWidget, reason: 'the patient side is always a tap away');
    desk.off = false;
    await _tap(tester, ProWords.tryAgain);
    expect(where(f), '/s/P5');
    await _end(tester);
  });

  _journey('J-87 PRO-22 Today read once, then out of reach: what was read stays, said as last read', (tester) async {
    final desk = SampleProDesk(ProStage.verified);
    final f = await _reopen(tester, desk);
    expect(where(f), '/s/P5');
    desk.off = true;
    await tester.pump(const Duration(seconds: 21));
    await play(tester, 2);
    expect(find.text(ProWords.stale), findsOneWidget);
    expect(find.text('Kamla Sharma, 61'), findsWidgets, reason: 'the queue as last read');
    await _end(tester);
  });

  _journey('J-88 PRO-23 a small phone at 200%: Today, the pad, a medicine, check it once', (tester) async {
    final desk = SampleProDesk(ProStage.verified);
    final f = await _reopen(tester, desk, size: const Size(360, 640), text: 2);
    expect(where(f), '/s/P5');
    await _tap(tester, 'Write prescription');
    await _tap(tester, 'Add a medicine');
    await _type(tester, 'Paracetamol 500 mg', 'Paracetamol 500 mg');
    await _tap(tester, 'Morning');
    await _tap(tester, 'Done');
    await _tap(tester, 'Check it once');
    expect(where(f), '/s/P21');
    await _end(tester);
  });

  _journey('J-89 PRO-24 back to the patient side: the Pro side stays on the server', (tester) async {
    final desk = SampleProDesk(ProStage.verified);
    final store = _doctor();
    final f = await _reopen(tester, desk, store: store, initial: '/s/PROSET');
    await _tap(tester, ProWords.asPatient);
    expect(store.proKind, isNull);
    // out of Pro: their patient side, at its own first step (this account never set it up)
    expect(where(f), Routes.aboutYou);
    await _end(tester);
  });

  _journey('J-90 PRO-25 patients by who needs them: a worse check-in first, their page only what they share', (
    tester,
  ) async {
    final desk = SampleProDesk(ProStage.verified);
    final f = await _reopen(tester, desk, initial: '/s/PLIST');
    expect(find.text('NEEDS YOU'), findsOneWidget);
    await _tap(tester, 'Kamla Sharma, 61');
    expect(where(f), '/s/PPAGE');
    expect(find.textContaining('Only what they share with you'), findsOneWidget);
    expect(find.text('Allergies: Penicillin'), findsOneWidget);
    expect(desk.calls.where((c) => c == 'page'), hasLength(1), reason: 'one look, logged');
    await _end(tester);
  });
}
