// PP, the parent's phone: what the parent can and can't do on the page they open from the teen's text
// (plan/deep/01-getting-in.md, PP-01, PP-02).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_parent_page.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page({bool reduced = true}) => phone(
  const PorcelainScope(mode: PorcelainMode.day, child: ParentPage()),
  reducedMotion: reduced,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

Finder get _codeField => find.descendant(of: find.byType(CodeTiles), matching: find.byType(EditableText));

void main() {
  setUpAll(loadAppFonts);

  testWidgets('PP: agreeing waits for who they are; their word is written on the slip and on the button', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    expect(find.text('A slip from Rohan'), findsOneWidget);
    expect(find.text('Stays his'), findsOneWidget);

    // never a dead button: it points at the choice instead of moving on
    await tester.tap(find.text('I agree'));
    await tester.pumpAndSettle();
    expect(find.text('tap below'), findsOneWidget);
    expect(find.text('Check it’s you'), findsNothing);

    await tester.tap(find.text('Father'));
    await tester.pumpAndSettle();
    expect(find.text('Father'), findsNWidgets(2), reason: 'on the capsule and written on the slip');
    expect(find.text('I’m his father. I agree'), findsOneWidget);

    await tester.tap(find.text('Guardian'));
    await tester.pumpAndSettle();
    expect(find.text('I’m his legal guardian. I agree'), findsOneWidget);
  });

  testWidgets('PP-01: the okay is stamped only once the code sent to this number is in', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mother'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I’m his mother. I agree'));
    await tester.pumpAndSettle();
    expect(find.text('Check it’s you'), findsOneWidget);
    expect(find.text('SIGN WITH THE CODE'), findsOneWidget);
    expect(find.text('OKAY'), findsNothing, reason: 'no stamp');

    await tester.enterText(_codeField, '48291');
    await tester.pumpAndSettle();
    expect(find.text('Check it’s you'), findsOneWidget, reason: 'five digits sign nothing');

    await tester.enterText(_codeField, '482913');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Thank you.\nRohan can start.'), findsOneWidget);
    expect(find.text('OKAYED AT 10:31'), findsOneWidget);
    expect(find.textContaining('that you’re his mother'), findsOneWidget);
  });

  testWidgets('PP-02: not this time is calm, keeps nothing open, and can be taken back', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not this time'));
    await tester.pumpAndSettle();
    expect(find.text('Okay, not this time'), findsOneWidget);
    expect(find.textContaining('ask again tomorrow'), findsOneWidget);
    expect(find.text('Nothing opens for him till a parent says okay.'), findsOneWidget);
    expect(find.text('OKAY'), findsNothing, reason: 'no stamp');

    await tester.tap(find.text('I tapped this by mistake'));
    await tester.pumpAndSettle();
    expect(find.text('A slip from Rohan'), findsOneWidget);
  });

  testWidgets('PP: with motion on, the stamp comes down and the page settles', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(reduced: false));
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Mother'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('I’m his mother. I agree'));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(_codeField, '482913');
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('OKAY'), findsOneWidget, reason: 'the stamp came down');
    expect(find.text('OKAYED AT 10:31'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
