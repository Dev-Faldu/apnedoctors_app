// Pro, getting in (plan/deep/11-pro-getting-in-and-the-day.md).
// P1, the switch into Pro: the moment ends in Pro with Pro's bar, the two sides kept apart said plainly (P1-01);
// nothing can be tapped until the switch has landed (P1-02); back to her own health is one tap, the same moment in
// reverse (P1-03).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/screens/pro/pro1_getting_in.dart';

import '../support/fonts.dart';
import '../support/harness.dart';
import '../support/pro_harness.dart';

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('P1-01: the switch lands in Pro, with Pro’s bar and the two sides kept apart', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSwitch()));
    await tester.pumpAndSettle();

    expect(find.text(SwitchWords.inPro), findsOneWidget);
    expect(find.text(SwitchWords.apart), findsOneWidget);
    for (final tab in ['Today', 'Patients', 'Inbox', 'Studio']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    expect(find.text('Discover'), findsNothing);
    await _tap(tester, SwitchWords.openToday);
    expect(find.text('opened P5'), findsOneWidget);
  });

  testWidgets('P1-02: nothing can be tapped until the switch has landed', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSwitch(), reduced: false));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text(SwitchWords.toPro), findsOneWidget);
    expect(find.text(SwitchWords.inPro), findsNothing);
    await tester.tap(find.text(SwitchWords.openToday), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('opened P5'), findsNothing);

    await tester.pump(ProSwitch.length);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(SwitchWords.inPro), findsOneWidget);
    await tester.tap(find.text(SwitchWords.openToday));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('opened P5'), findsOneWidget);
  });

  testWidgets('P1-03: back to her own health is one tap, the same moment in reverse', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(proPage(const ProSwitch(toPro: false)));
    await tester.pumpAndSettle();

    expect(find.text(SwitchWords.inYou), findsOneWidget);
    for (final tab in ['Today', 'Discover', 'Fam', 'Care']) {
      expect(find.text(tab), findsOneWidget, reason: tab);
    }
    expect(find.text('Patients'), findsNothing);
    await _tap(tester, SwitchWords.backToPro);
    expect(find.text('opened P1'), findsOneWidget);
  });
}
