// G13–14, ABHA: your records come home. Find it by mobile (a code from ABDM; several ABHAs on one number are told apart
// by name and year of birth only, G13-01) or make one with Aadhaar (checked on the phone, sent once with a yes, then
// forgotten; the code goes to the number on Aadhaar, G13-02). The address is claimed like a username, with its rules
// said in words; with a yes the papers from the chosen places come home, counted. A teen waits for a parent's okay
// (G13-03); ABDM not answering never stops setup (G13-04). The same for everyone (plan/deep/01-getting-in.md, G13–14).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_abha.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true, double text = 1}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  reducedMotion: reduced,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

String _words(WidgetTester tester) =>
    [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? ''].join(' | ');

/// What the picture says to a screen reader.
String _picture(WidgetTester tester) => tester
    .widgetList<Semantics>(find.byType(Semantics))
    .map((s) => s.properties.label ?? '')
    .firstWhere((l) => l.startsWith('Your ABHA') || l.startsWith('Your papers'));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).first, text);
  await tester.pump();
}

/// Six digits; ABDM checks them, then the next step arrives.
Future<void> _code(WidgetTester tester) async {
  await _type(tester, '482913');
  await tester.pump(const Duration(milliseconds: 1000));
  await tester.pump(const Duration(milliseconds: 600));
}

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, label)).onPressed != null;

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    test('an Aadhaar number ends in UIDAI’s Verhoeff check digit: one typo or two swapped digits are caught', () {
      expect(verhoeffOk('234567890124'), isTrue);
      expect(verhoeffOk('987654321012'), isTrue);
      expect(verhoeffOk('234568890124'), isFalse, reason: 'one digit wrong');
      expect(verhoeffOk('234657890124'), isFalse, reason: 'two neighbours swapped');
    });

    test('what’s wrong with an Aadhaar number is said in words; unfinished isn’t wrong', () {
      expect(aadhaarIssue(''), isNull);
      expect(aadhaarIssue('2345'), isNull);
      expect(aadhaarProgress('2345'), '12 digits. 4 so far.');
      expect(aadhaarIssue('0123'), 'An Aadhaar number never starts with 0 or 1.');
      expect(aadhaarIssue('1'), 'An Aadhaar number never starts with 0 or 1.');
      expect(aadhaarIssue('234567890125'), 'That isn’t an Aadhaar number. Check the 12 digits.');
      expect(aadhaarReady('234567890124'), isTrue);
      expect(aadhaarReady('23456789012'), isFalse);
      expect(aadhaarGrouped('234567890124'), '2345 6789 0124');
      expect(aadhaarGrouped('23456'), '2345 6');
    });

    test('an address: 4 to 32 letters or numbers, one dot and one underscore at most, never first or last', () {
      expect(handleIssue(''), isNull);
      expect(handleIssue('pri'), 'At least 4 characters.');
      expect(handleIssue('priya sharma'), 'Only letters, numbers, a dot or an underscore.');
      expect(handleIssue('priya-sharma'), 'Only letters, numbers, a dot or an underscore.');
      expect(handleIssue('.priya'), 'A dot or underscore can’t start or end it.');
      expect(handleIssue('priya_'), 'A dot or underscore can’t start or end it.');
      expect(handleIssue('p.r.iya'), 'One dot and one underscore at most.');
      expect(handleIssue('priya.sharma_04'), isNull);
      expect(handleIssue('a' * 32), isNull);
      expect(handleIssue('a' * 33), 'At most 32 characters.');
    });

    test('free address ideas come from the name and the year, and all follow the rules', () {
      expect(handleIdeas('Priya Sharma', 2004), [
        'priya.sharma04',
        'priyasharma2004',
        'sharma.priya04',
        'priya_sharma04',
      ]);
      expect(handleIdeas('Rohan', 2009), ['rohan09', 'rohan2009', 'rohan.2009']);
      expect(handleIdeas('Mary-Ann D’Souza', 1999).first, 'maryann.dsouza99');
      expect(handleIdeas('  ', 2000), isEmpty);
      for (final i in handleIdeas('Kamla Ben Sharma', 1951)) {
        expect(handleReady(i), isTrue, reason: i);
      }
    });

    test('G13-01 an ABHA found on a shared number shows only its first two and last four digits', () {
      expect(abhaPriya.masked, '91-••••-••••-3456');
      expect(abhaAsha.masked, '91-••••-••••-7741');
    });

    test('papers are counted the way people say it', () {
      expect(papersFrom(11, 3), '11 papers from 3 places');
      expect(papersFrom(1, 1), '1 paper from 1 place');
    });
  });

  group('the screens', () {
    testWidgets('find by mobile: the code, pick yourself (G13-01), your address, then your records come home', (
      tester,
    ) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow()));
      await tester.pumpAndSettle();
      expect(find.text('Bring your records home'), findsOneWidget);
      expect(_picture(tester), contains('an empty place for your ABHA'));

      await _tap(tester, find.text('Find my ABHA'));
      expect(find.text('Enter the code'), findsOneWidget);
      expect(find.text('ABDM sent it to +91 98••• ••210.'), findsOneWidget);

      await _code(tester);
      expect(find.text('Which one is you?'), findsOneWidget);
      expect(_words(tester), contains('Born 2004  ·  91-••••-••••-3456'));
      expect(_words(tester), contains('Born 1979  ·  91-••••-••••-7741'));
      expect(_words(tester), isNot(contains('4823')), reason: 'G13-01: nobody’s full number is shown');
      expect(_words(tester), isNot(contains('6602')));
      expect(_enabled(tester, 'This is me'), isFalse, reason: 'nothing is picked for you');

      await _tap(tester, find.text('Priya Sharma'));
      expect(_enabled(tester, 'This is me'), isTrue);
      await _tap(tester, find.text('This is me'));
      expect(find.text('Your ABHA address'), findsOneWidget);
      expect(find.text('Already yours.'), findsOneWidget);
      expect(_picture(tester), contains('priya.sharma04@abdm'));
      expect(_picture(tester), contains('Priya Sharma, born 2004'));

      await _tap(tester, find.text('Next'));
      expect(find.text('Bring them in?'), findsOneWidget);
      await _tap(tester, find.text('CIMS Hospital'));
      await _tap(tester, find.text('Bring them in'));
      await tester.pumpAndSettle();
      expect(find.text('Your records are home'), findsOneWidget);
      expect(find.text('10 papers from 2 places. Check each one next.'), findsOneWidget);
      expect(find.text('CIMS Hospital'), findsNothing, reason: 'a place not chosen sends nothing');
      expect(_picture(tester), contains('10 papers from 2 places home'));
      expect(find.text('Look through them'), findsOneWidget);
    });

    testWidgets('Neither is me makes a new one instead', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.pick)));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Neither is me'));
      expect(find.text('Your Aadhaar number'), findsOneWidget);
    });

    testWidgets('make with Aadhaar: checked on the phone, a yes first, sent once and forgotten, the code to the '
        'number on Aadhaar (G13-02), then the address claimed', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow()));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Make my ABHA'));
      expect(find.text('Your Aadhaar number'), findsOneWidget);
      expect(find.text('12 digits. 0 so far.'), findsOneWidget);
      expect(_enabled(tester, 'Send the code'), isFalse);

      await _type(tester, '0123');
      expect(find.text('An Aadhaar number never starts with 0 or 1.'), findsOneWidget);
      await _type(tester, '2345 6789 0125');
      expect(find.text('That isn’t an Aadhaar number. Check the 12 digits.'), findsOneWidget);
      await _type(tester, '23456789012455');
      expect(find.text('2345 6789 0124'), findsOneWidget, reason: 'grouped as printed, never more than 12 digits');
      expect(find.text('Looks right.'), findsOneWidget);
      expect(_enabled(tester, 'Send the code'), isFalse, reason: 'ABDM asks for a yes before Aadhaar is used');

      await _tap(tester, find.text('I agree to share my Aadhaar with ABDM to make my ABHA.'));
      expect(_enabled(tester, 'Send the code'), isTrue);
      await _tap(tester, find.text('Send the code'));
      expect(find.text('Sent to the number on your Aadhaar, ending 47.'), findsOneWidget);
      expect(
        find.text('Not the number you signed up with? That’s fine: it’s the one on your Aadhaar.'),
        findsOneWidget,
      );
      expect(_words(tester), isNot(contains('2345')));

      await _code(tester);
      expect(find.text('Pick your ABHA address'), findsOneWidget);
      expect(_words(tester), isNot(contains('2345')), reason: 'the Aadhaar number is gone once the code is sent');
      for (final i in ['priya.sharma04', 'priyasharma2004', 'sharma.priya04', 'priya_sharma04']) {
        expect(find.text(i), findsOneWidget, reason: i);
      }
      expect(_enabled(tester, 'Make it mine'), isFalse);

      await _type(tester, 'priya.sharma');
      expect(find.text('Checking it’s free…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Taken. Try one below.'), findsOneWidget);
      expect(_enabled(tester, 'Make it mine'), isFalse);

      await _tap(tester, find.text('priya.sharma04'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Yours to take.'), findsOneWidget);
      expect(_picture(tester), contains('priya.sharma04@abdm'), reason: 'the address is written on the pass');
      await _tap(tester, find.text('Make it mine'));
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      expect(find.text('Your ABHA is ready'), findsOneWidget);
      expect(_picture(tester), contains('priya.sharma04@abdm'));
    });

    testWidgets('back from the code finds the Aadhaar number forgotten', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.aadhaar, aadhaar: '234567890124', agreed: true)));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Send the code'));
      await _tap(tester, find.byType(BackCircle));
      expect(find.text('Your Aadhaar number'), findsOneWidget);
      expect(find.text('12 digits. 0 so far.'), findsOneWidget);
      expect(_enabled(tester, 'Send the code'), isFalse, reason: 'the yes is asked again too');
    });

    testWidgets('an address’s rules are said in words as it’s typed', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.handle, pass: abhaNew)));
      await tester.pumpAndSettle();
      expect(find.text('4 to 32 letters or numbers. A dot or underscore can sit inside.'), findsOneWidget);
      await _type(tester, 'pri');
      expect(find.text('At least 4 characters.'), findsOneWidget);
      await _type(tester, '_priya');
      expect(find.text('A dot or underscore can’t start or end it.'), findsOneWidget);
      await _type(tester, 'PRIYA.S');
      expect(find.text('priya.s'), findsOneWidget, reason: 'typed in capitals, kept small');
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Yours to take.'), findsOneWidget);
    });

    testWidgets('choosing what comes: no place or no kind, nothing comes', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.records, pass: abhaPriya)));
      await tester.pumpAndSettle();
      expect(find.text('This yes lasts a year. Take it back any time in You.'), findsOneWidget);
      expect(find.text('Only you see them here. A doctor sees one only when you share it.'), findsOneWidget);
      for (final p in ['Shalby Hospital', 'Neuberg Supratech', 'CIMS Hospital']) {
        await _tap(tester, find.text(p));
      }
      expect(find.text('Choose a place'), findsOneWidget);
      expect(_enabled(tester, 'Choose a place'), isFalse);
      await _tap(tester, find.text('Shalby Hospital'));
      expect(_enabled(tester, 'Bring them in'), isTrue);
      for (final k in abhaKinds) {
        await _tap(tester, find.text(k));
      }
      expect(_enabled(tester, 'Bring them in'), isFalse);
    });

    testWidgets('G13-03 a teen: a parent’s okay first, and setup goes on', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.teen)));
      await tester.pumpAndSettle();
      expect(find.text('First, a parent’s okay'), findsOneWidget);
      expect(find.text('Under 18, ABHA waits for a parent’s yes. Everything else keeps going.'), findsOneWidget);
      expect(find.text('Ask a parent'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(find.text('Find my ABHA'), findsNothing);
    });

    testWidgets('G13-04 ABHA isn’t answering: setup goes on, and Try again starts over', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.down)));
      await tester.pumpAndSettle();
      expect(find.text('ABHA isn’t answering'), findsOneWidget);
      expect(find.text('Try later. Setup goes on without it.'), findsOneWidget);
      expect(find.text('Go on without it'), findsOneWidget);
      await _tap(tester, find.text('Try again'));
      expect(find.text('Bring your records home'), findsOneWidget);
    });

    testWidgets('the same for everyone: no gendered word on any step', (tester) async {
      setPhone(tester, const Size(390, 844));
      final gendered = RegExp(r'\b(she|he|her|his|him|woman|women|man|men|girl|boy|wife|husband)\b');
      for (final s in AbhaStep.values) {
        await tester.pumpWidget(_page(AbhaFlow(key: ValueKey(s), step: s, pass: abhaPriya)));
        await tester.pumpAndSettle();
        expect(gendered.hasMatch(_words(tester).toLowerCase()), isFalse, reason: s.name);
      }
    });

    testWidgets('motion: the papers fly home one by one and the count rolls up', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const AbhaFlow(step: AbhaStep.records, pass: abhaPriya), reduced: false));
      await tester.pump(const Duration(seconds: 2));
      await tester.tap(find.text('Bring them in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('11 papers home'), findsNothing, reason: 'still flying');
      await tester.pump(const Duration(milliseconds: 2200));
      expect(find.text('11 papers home'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('motion: YOURS comes down on the pass when the address is claimed', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(
        _page(const AbhaFlow(step: AbhaStep.handle, pass: abhaNew, handle: 'priya.sharma04'), reduced: false),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Yours to take.'), findsOneWidget);
      await tester.tap(find.text('Make it mine'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('YOURS'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Your ABHA is ready'), findsOneWidget);
      expect(find.text('YOURS'), findsOneWidget, reason: 'the stamp stays on the ready pass');
    });

    for (final size in const [Size(360, 640), Size(390, 844)]) {
      testWidgets('at 200% text every step fits (${size.width.toInt()})', (tester) async {
        setPhone(tester, size);
        for (final s in AbhaStep.values) {
          await tester.pumpWidget(_page(AbhaFlow(key: ValueKey(s), step: s, pass: abhaPriya), text: 2));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: s.name);
        }
      });
    }
  });
}
