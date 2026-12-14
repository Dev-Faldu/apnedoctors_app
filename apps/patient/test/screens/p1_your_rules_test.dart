// G10, your rules: each rule says what it means in the notice's own words, the yes signs the card, and asking about
// the notice answers only from it (plan/deep/01-getting-in.md, G10-01 to G10-03).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_your_rules.dart';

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

final _headings = {for (final s in Notice.sections) s.heading};

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G10-01: every “What does this mean?” opens in place and names the part of the notice it comes from', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourRules()));
    await tester.pumpAndSettle();
    final links = find.text('What does this mean?');
    expect(links, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      await tester.ensureVisible(links.at(i));
      await tester.tap(links.at(i));
      await tester.pumpAndSettle();
    }
    final sources = tester
        .widgetList<Text>(find.textContaining('From the notice: '))
        .map((t) => t.data!.replaceFirst('From the notice: ', ''))
        .toList();
    expect(sources, hasLength(4));
    for (final s in sources) {
      expect(_headings, contains(s), reason: 'a meaning comes only from the notice');
    }
    // tapped again, it folds away
    await tester.ensureVisible(links.first);
    await tester.pumpAndSettle();
    await tester.tap(links.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('From the notice: '), findsNWidgets(3));
  });

  testWidgets('G10-02: the yes signs the card: the name on the line, a tick for each rule, then Continue', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const YourRules(), reduced: false));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('YOUR YES'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);

    await tester.tap(find.text('I agree'));
    await tester.pump(const Duration(milliseconds: 600)); // the page glides to the lines
    expect(find.text('Signing'), findsOneWidget, reason: 'a second tap can’t sign twice');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Priya Sharma'), findsOneWidget);
    expect(find.text('SIGNED 10:12'), findsOneWidget);
    expect(find.byKey(const ValueKey('tick')), findsNWidgets(4));
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Signed today at 10:12. Change it any time in You.'), findsOneWidget);
  });

  testWidgets('G10-02: with motion off it is signed at once', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const YourRules()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I agree'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tick')), findsNWidgets(4));
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('G10: with large words the version line moves into the page, so the dock stays small', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const YourRules(), text: 2));
    await tester.pumpAndSettle();
    final version = find.text('Privacy notice, version 3, 30 November 2026.');
    expect(version, findsOneWidget);
    expect(find.ancestor(of: version, matching: find.byType(Scrollable)), findsOneWidget);
  });

  testWidgets('G10-03: asking about the notice answers from it, names the part, and says when it doesn’t say', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const RulesAsk()));
    await tester.pumpAndSettle();
    expect(find.text('From the notice: Your space'), findsOneWidget);
    expect(_headings, contains('Your space'));
    expect(find.textContaining('The notice doesn’t say.'), findsOneWidget);
  });
}
