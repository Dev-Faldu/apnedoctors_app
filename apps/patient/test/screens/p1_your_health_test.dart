// G8, your health: the medical ID builds as you answer. "No known allergies" is kept as said, an allergy not on the
// list is kept as typed, a slip of the keys is asked about and never changed without a yes, and what a doctor told you
// stays in their words (plan/deep/01-getting-in.md, G8-01 and G8-02).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_your_health.dart';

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

/// A widget by the label it gives a screen reader (a Semantics label, or a Pressable's).
Finder _label(String label) => find.byWidgetPredicate(
  (w) => (w is Semantics && w.properties.label == label) || (w is Pressable && w.semanticLabel == label),
);

/// Everything written on the medical ID card.
Finder _onCard(Finder f) => find.descendant(of: _label('Your medical ID').first, matching: f);

Future<void> _type(WidgetTester tester, String text, {bool last = false}) async {
  final field = last ? find.byType(EditableText).last : find.byType(EditableText).first;
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('didYouMean', () {
    test('a slip of the keys is asked about', () {
      expect(didYouMean('penicilin'), 'Penicillin');
      expect(didYouMean('pencillin'), 'Penicillin');
      expect(didYouMean('asprin'), 'Aspirin');
      expect(didYouMean('peanuts '), isNull, reason: 'exactly on the list');
      expect(didYouMean('Peanutz'), 'Peanuts');
    });

    test('never guesses at short words, prefixes or words far from the list', () {
      expect(didYouMean('pen'), isNull, reason: 'under four letters');
      expect(didYouMean('peni'), isNull, reason: 'still being typed');
      expect(didYouMean('mango'), isNull);
      expect(didYouMean('paracetamol'), isNull);
      expect(didYouMean(''), isNull);
    });
  });

  testWidgets('the blood group lands on the card, and Not sure says so', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourHealth()));
    await tester.pumpAndSettle();
    expect(_onCard(find.text('?')), findsOneWidget);
    expect(_onCard(find.text('Add any you have')), findsOneWidget);

    await _tap(tester, _label('Blood group B positive'));
    expect(_onCard(find.text('B+')), findsOneWidget);
    expect(_onCard(find.text('BLOOD')), findsOneWidget);

    await _tap(tester, find.text('Not sure'));
    expect(_onCard(find.text('B+')), findsNothing);
    expect(_onCard(find.text('NOT SURE')), findsOneWidget);
  });

  testWidgets('allergies autocomplete from the list; tapping one on the card takes it off', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourHealth()));
    await tester.pumpAndSettle();

    await _type(tester, 'pea');
    expect(_label('Peanuts, food'), findsWidgets);
    await _tap(tester, _label('Peanuts, food'));
    expect(_onCard(find.text('Peanuts')), findsOneWidget);
    expect((tester.widget<EditableText>(find.byType(EditableText).first)).controller.text, isEmpty);

    // a name already on the card isn't offered again
    await _type(tester, 'pea');
    expect(_label('Peanuts, food'), findsNothing);
    await _type(tester, '');

    await _tap(tester, _label('Peanuts. Tap to take it off'));
    expect(_onCard(find.text('Peanuts')), findsNothing);
    expect(_onCard(find.text('Add any you have')), findsOneWidget);
  });

  testWidgets('a misspelling is asked about: Yes puts the list’s word on the card', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourHealth()));
    await tester.pumpAndSettle();
    await _type(tester, 'penicilin');
    expect(find.text('Did you mean penicillin?', findRichText: true), findsOneWidget);
    expect(_onCard(find.text('Penicillin')), findsNothing, reason: 'never changed without a yes');
    await _tap(tester, find.text('Yes, Penicillin'));
    expect(_onCard(find.text('Penicillin')), findsOneWidget);
    expect(find.text('Did you mean penicillin?', findRichText: true), findsNothing);
  });

  testWidgets('G8-02: an allergy not on the list is kept as typed (Keep, and Add)', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourHealth()));
    await tester.pumpAndSettle();

    // said no to the guess: what was typed stays theirs
    await _type(tester, 'penicilin');
    await _tap(tester, find.text('Keep “penicilin”'));
    expect(_onCard(find.text('Penicilin')), findsOneWidget);
    expect(_onCard(find.text('Penicillin')), findsNothing);

    // nothing on the list fits: Add keeps it exactly, capitals and all
    await _type(tester, 'Mango skin');
    expect(find.text('Add “Mango skin”'), findsOneWidget);
    await _tap(tester, find.text('Add “Mango skin”'));
    expect(_onCard(find.text('Mango skin')), findsOneWidget);
  });

  testWidgets('G8-01: “No known allergies” is kept as said, and clears the others', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourHealth(allergies: ['Peanuts', 'Dust'])));
    await tester.pumpAndSettle();
    expect(_onCard(find.text('Peanuts')), findsOneWidget);

    await _tap(tester, find.text(noKnownAllergies));
    expect(_onCard(find.text(noKnownAllergies)), findsOneWidget);
    expect(_onCard(find.text('Peanuts')), findsNothing);
    expect(_onCard(find.text('Dust')), findsNothing);
    expect(_onCard(find.textContaining(RegExp('none', caseSensitive: false))), findsNothing);

    // adding one afterwards replaces it: you can't have both
    await _type(tester, 'dus');
    await _tap(tester, _label('Dust, around you'));
    expect(_onCard(find.text('Dust')), findsOneWidget);
    expect(_onCard(find.text(noKnownAllergies)), findsNothing);
  });

  testWidgets('what a doctor told you appears on the card in their words, in quotes', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourHealth()));
    await tester.pumpAndSettle();
    expect(_onCard(find.text('IN MY WORDS')), findsNothing);
    await _type(tester, '  I get breathless when it’s dusty. ', last: true);
    expect(_onCard(find.text('“I get breathless when it’s dusty.”')), findsOneWidget);
    expect(_onCard(find.text('IN MY WORDS')), findsOneWidget);
    expect(find.text('Only your words. We never pick it from a list.'), findsOneWidget);
  });

  testWidgets('motion on: the card leans in as each answer lands, and settles', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const YourHealth(), reduced: false));
    await tester.pumpAndSettle();
    await tester.ensureVisible(_label('Blood group O negative').first);
    await tester.pumpAndSettle();
    await tester.tap(_label('Blood group O negative').first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(_onCard(find.text('O−')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('at 200% text on a small phone the card and its choices fit', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(
      _page(
        const YourHealth(blood: 'AB+', allergies: ['Penicillin', 'Sulfa medicines'], words: 'Asthma since school.'),
        text: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_onCard(find.text('AB+')), findsOneWidget);
    expect(_onCard(find.text('Sulfa medicines')), findsOneWidget);
  });
}
