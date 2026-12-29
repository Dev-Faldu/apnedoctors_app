// JOIN, the welcome for doctors and partners (JOIN-01–JOIN-04): what it says and where it goes, every size and text,
// day and night, motion and none.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/welcome/pz_join.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _join({VoidCallback? onJoin, VoidCallback? onBack, bool night = false, double text = 1, bool still = false}) =>
    phone(
      PorcelainScope(
        mode: night ? PorcelainMode.night : PorcelainMode.day,
        child: PzJoin(onJoin: onJoin, onBack: onBack),
      ),
      textScale: text,
      reducedMotion: still,
    );

void main() {
  setUpAll(loadAppFonts);

  testWidgets('JOIN-01 Join opens joining, and both backs go back', (tester) async {
    setPhone(tester, const Size(390, 844));
    var joined = 0, back = 0;
    await tester.pumpWidget(_join(onJoin: () => joined++, onBack: () => back++));
    await tester.pump(const Duration(seconds: 4));
    await tester.tap(find.text(JoinCopy.join));
    expect(joined, 1);
    await tester.tap(find.text(JoinCopy.back).last);
    await tester.tap(find.byType(BackCircle));
    expect(back, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('JOIN-02 a screen reader hears who it is for in one line, never the rolling word alone', (tester) async {
    setPhone(tester, const Size(390, 844));
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_join(onJoin: () {}, onBack: () {}));
    await tester.pump(const Duration(seconds: 6));
    expect(find.bySemanticsLabel(JoinCopy.heard), findsOneWidget);
    expect(find.bySemanticsLabel('pharmacies.'), findsNothing);
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('JOIN-03 the headline rolls through every kind, and every word is one the ring shows', (tester) async {
    setPhone(tester, const Size(390, 844));
    expect(JoinCopy.words.length, joinKinds.length);
    await tester.pumpWidget(_join(onJoin: () {}, onBack: () {}));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('doctors.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4200));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('pharmacies.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('JOIN-05 between two words, the moving threads and beads redraw no words and only their own layers', (
    tester,
  ) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_join(onJoin: () {}, onBack: () {}));
    for (var i = 0; i < 31; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    var objects = 0;
    final words = <String>[];
    debugOnProfilePaint = (o) {
      objects++;
      if (o is RenderParagraph) words.add(o.text.toPlainText());
    };
    try {
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
    } finally {
      debugOnProfilePaint = null;
    }
    expect(words, isEmpty);
    expect(objects, lessThanOrEqualTo(60));
    await tester.pumpWidget(const SizedBox());
  });

  for (final (size, text, night, still) in [
    (const Size(360, 640), 1.0, false, false),
    (const Size(360, 640), 2.0, true, false),
    (const Size(390, 844), 2.0, false, true),
    (const Size(390, 844), 1.0, true, true),
  ]) {
    testWidgets('JOIN-04 ${size.width.toInt()}×${size.height.toInt()}, text ×$text, ${night ? 'night' : 'day'}'
        '${still ? ', reduced motion' : ''}: whole, nothing overflows, Join always reachable', (tester) async {
      setPhone(tester, size);
      await tester.pumpWidget(_join(onJoin: () {}, onBack: () {}, night: night, text: text, still: still));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull);
      if (find.byType(Scrollable).evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(find.text(JoinCopy.join), 200, scrollable: find.byType(Scrollable).first);
      }
      expect(find.text(JoinCopy.join).hitTestable(), findsOneWidget);
      if (still) expect(find.text('doctors.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
