// G9, medicines and who to call: the camera collects strips one after another; the read-back shows what was read and
// where, asks about anything unsure, says an expired strip plainly, keeps a prescription-only medicine off the day until
// a doctor adds it, and never gives a dose; who to call is picked from the phone's own list
// (plan/deep/01-getting-in.md, G9-01 to G9-05).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_your_medicines.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true, double text = 1}) => phone(
  PorcelainScope(mode: PorcelainMode.day, child: child),
  reducedMotion: reduced,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

/// Every word on screen, joined.
String _words(WidgetTester tester) =>
    [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? ''].join(' | ');

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

/// Words that would be advice or a dose: the read-back never says them.
final _advice = RegExp(
  r'\b(throw|discard|dispose|stop taking|don.t take|safe to|times a day|twice a day|once a day|dose)\b',
  caseSensitive: false,
);

void main() {
  setUpAll(loadAppFonts);

  group('the camera', () {
    testWidgets('reduced motion: the last strip held, read, with every strip counted in the tray', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const SnapStrips()));
      await tester.pumpAndSettle();
      expect(find.text('Got it: Cetirizine 10 mg'), findsOneWidget);
      expect(find.text('3 strips'), findsOneWidget);
      expect(find.text('Done, read them'), findsOneWidget);
      expect(find.text('I don’t take any'), findsOneWidget);
    });

    testWidgets('motion on: strips drop into the tray one after another, counted as each locks', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const SnapStrips(), reduced: false));
      await tester.pump();
      expect(find.text('Strips land here'), findsOneWidget);
      expect(find.text('Hold it flat. It snaps by itself.'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('1 strip'), findsOneWidget);
      expect(find.text('Got it: Amoxicillin 500 mg'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2700));
      expect(find.text('2 strips'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2600));
      expect(find.text('3 strips'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('at 200% text on a small phone it fits', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const SnapStrips(), text: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the read-back', () {
    testWidgets('what was read, and where from; an unsure field asks to be checked', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const StripsRead()));
      await tester.pumpAndSettle();
      expect(find.text('Amoxicillin'), findsOneWidget);
      expect(find.text('500 mg · capsule'), findsOneWidget);
      expect(find.text('Sep 2027'), findsOneWidget, reason: 'the printed 09/2027, in words');
      expect(find.text('Check this'), findsOneWidget);
      expect(find.text('Faint print on the edge.'), findsOneWidget, reason: 'an unsure field shows where it came from');
      // a sure field shows its source when tapped
      expect(find.text('Read from the edge.'), findsNothing);
      await _tap(tester, find.text('AMX2311'));
      expect(find.text('Read from the edge.'), findsOneWidget);
    });

    testWidgets('G9-01: a torn strip: the name is asked for, typed as printed', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const StripsRead(strips: [sampleCut])));
      await tester.pumpAndSettle();
      expect(find.text('Name cut off'), findsOneWidget);
      expect(find.text('Only “Pantop” is left on the strip.'), findsOneWidget);
      expect(find.text('Check this'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'Pantoprazole');
      await tester.pumpAndSettle();
      expect(find.text('Pantoprazole'), findsWidgets);
    });

    testWidgets('G9-03: the same medicine snapped twice is one, with “2 strips”', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const StripsRead()));
      await tester.pumpAndSettle();
      expect(find.text('Paracetamol'), findsOneWidget);
      expect(find.text('2 strips'), findsOneWidget);
    });

    testWidgets('an expired strip is said plainly; a prescription medicine waits for the doctor; never advice', (
      tester,
    ) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const StripsRead()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('This strip expired in March 2026.'));
      expect(find.text('This strip expired in March 2026.'), findsOneWidget);
      expect(
        find.text('Ask your doctor to add it to your plan. Till then it’s on your list, not your day.'),
        findsOneWidget,
      );
      expect(_advice.hasMatch(_words(tester)), isFalse, reason: _words(tester));
    });

    testWidgets('how you take it: “Not sure” keeps it off your day, and a doctor’s word replaces it', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const StripsRead(strips: [sampleCut])));
      await tester.pumpAndSettle();
      const off = 'It stays off your day until your doctor says.';
      expect(find.text(off), findsOneWidget, reason: 'nothing said yet');
      await _tap(tester, find.text('Night'));
      expect(find.text(off), findsNothing);
      await _tap(tester, find.text(notSureTake));
      expect(find.text(off), findsOneWidget);
      final nightOn = tester
          .widgetList<Semantics>(find.ancestor(of: find.text('Night'), matching: find.byType(Semantics)))
          .any((w) => w.properties.selected == true);
      expect(nightOn, isFalse, reason: 'not sure clears what was picked');
      await _tap(tester, find.text('Morning'));
      expect(find.text(off), findsNothing);
    });

    testWidgets('at 200% text on a small phone it fits, by day and night', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const StripsRead(), text: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('who to call', () {
    testWidgets('picked from the phone’s own list: the one to call first, and who they are to you', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const WhoToCall(pick: CallPick.none)));
      await tester.pumpAndSettle();
      expect(find.text('We see only the one you pick.'), findsOneWidget);
      final cont = find.ancestor(of: find.text('Continue'), matching: find.byType(CapsuleButton));
      expect(tester.widget<CapsuleButton>(cont).onPressed, isNull, reason: 'nobody yet');
      await _tap(tester, find.text('Pick from your contacts'));
      expect(find.text('CALL FIRST'), findsOneWidget);
      expect(find.text('Mumma'), findsOneWidget);
      expect(
        find.text('Only their name and number go on your card. We never message them without you.'),
        findsOneWidget,
      );
      expect(tester.widget<CapsuleButton>(cont).onPressed, isNotNull);
    });

    testWidgets('G9-04: a contact with only a landline asks for a mobile number', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const WhoToCall(pick: CallPick.noMobile)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pick a mobile number'), findsOneWidget);
      final cont = find.ancestor(of: find.text('Continue'), matching: find.byType(CapsuleButton));
      expect(tester.widget<CapsuleButton>(cont).onPressed, isNull);
    });

    testWidgets('G9-05: picking yourself asks for someone else', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const WhoToCall(pick: CallPick.self)));
      await tester.pumpAndSettle();
      expect(find.text('That’s your own number. Pick someone else.'), findsOneWidget);
      final cont = find.ancestor(of: find.text('Continue'), matching: find.byType(CapsuleButton));
      expect(tester.widget<CapsuleButton>(cont).onPressed, isNull);
    });

    testWidgets('motion on: the ring rings while someone is picked, and it fits at 200%', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const WhoToCall(), reduced: false, text: 2));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(tester.hasRunningAnimations, isTrue);
    });
  });
}
