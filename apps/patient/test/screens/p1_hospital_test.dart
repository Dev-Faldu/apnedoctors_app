// G18, Hospital landing (deep 01 G18): scanning a hospital's poster opens that place, not the app's front door. Its
// doctors in today are ranked once, shortest wait first, and the waits move as the desk calls people in. Booking
// needs a doctor picked first, said in words, never a dead button. Nobody in today (G18-01) or a poster from the old
// address (G18-02) is said plainly, with the emergency desk and 112 always one tap away.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_hospital.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, List<String> called, {bool reduced = false, double text = 1}) => phone(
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
    diallerProvider.overrideWithValue((n) async => called.add(n)),
  ],
);

Future<void> _settle(WidgetTester tester) async {
  for (var t = 0; t < 20; t++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

double _top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G18 the poster opens the place: its doctors in today, shortest wait first', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalLanding(), []));
    await _settle(tester);
    expect(find.text(HlWords.fromPoster), findsOneWidget);
    expect(find.text('Shalby Hospital'), findsOneWidget);
    expect(find.text(HlWords.open), findsOneWidget);
    expect(find.text(HlWords.inToday(6)), findsOneWidget);
    expect(find.text(HlWords.board), findsOneWidget);
    // Shortest wait first: Dr Kavya Shah (1 ahead, 10 min a visit) before Dr Arjun Bhatt (2 ahead, 12 min).
    expect(_top(tester, 'Dr Kavya Shah'), lessThan(_top(tester, 'Dr Arjun Bhatt')));
    expect(find.text(HlWords.wait(10, 15)), findsOneWidget);
    expect(find.text(HlWords.ahead(1)), findsOneWidget);
    expect(find.text(HlWords.moving), findsOneWidget);
    expect(find.text(HlWords.token), findsOneWidget);
    expect(find.text(HlWords.emergency), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G18 Book before picking says what to do; picking names the doctor', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalLanding(), []));
    await _settle(tester);
    expect(find.text(HlWords.signUpLine), findsOneWidget);
    await tester.tap(find.text(HlWords.book));
    await _settle(tester);
    expect(find.text(HlWords.pickFirst), findsOneWidget);

    await tester.tap(find.text('Dr Kavya Shah'));
    await _settle(tester);
    expect(find.text(HlWords.bookWith('Dr Kavya Shah')), findsOneWidget);
    expect(find.text(HlWords.signUpWith('Dr Kavya Shah')), findsOneWidget);
    expect(find.text(HlWords.pickFirst), findsNothing);

    // A second tap puts the doctor back.
    await tester.tap(find.text('Dr Kavya Shah'));
    await _settle(tester);
    expect(find.text(HlWords.book), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G18 the waits move as the desk calls people in; the rows never jump', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalLanding(), []));
    await _settle(tester);
    final shah = _top(tester, 'Dr Kavya Shah');
    final bhatt = _top(tester, 'Dr Arjun Bhatt');
    await tester.pump(const Duration(seconds: 6));
    await _settle(tester);
    // The desk called Dr Shah's one person in: the next one is you.
    expect(find.text(HlWords.ahead(0)), findsOneWidget);
    expect(find.text(HlWords.noWait), findsOneWidget);
    expect(find.text(HlWords.wait(10, 15)), findsNothing);
    expect(_top(tester, 'Dr Kavya Shah'), shah);
    expect(_top(tester, 'Dr Arjun Bhatt'), bhatt);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G18-01 nobody in today: said plainly, the emergency desk, care open now, and 112', (tester) async {
    setPhone(tester, const Size(390, 844));
    final called = <String>[];
    await tester.pumpWidget(_page(const HospitalLanding(at: HlAt.closed), called));
    await _settle(tester);
    expect(find.text(HlWords.closed), findsOneWidget);
    expect(find.text(HlWords.closedWhen), findsOneWidget);
    expect(find.text(HlWords.desk), findsOneWidget);
    expect(find.text(HlWords.findOpen), findsOneWidget);
    expect(find.text(HlWords.tomorrow), findsOneWidget);
    expect(find.text(HlWords.board), findsNothing);
    expect(find.text(HlWords.book), findsNothing);
    await tester.tap(find.text(HlWords.emergency));
    await tester.pump();
    expect(called, contains('112'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G18-02 a poster from the old address says where the place is now, with directions', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalLanding(at: HlAt.moved), []));
    await _settle(tester);
    expect(find.text(HlWords.moved), findsOneWidget);
    expect(find.text(HlWords.movedLine), findsOneWidget);
    expect(find.text(HlWords.directions), findsOneWidget);
    expect(_top(tester, HlWords.moved), lessThan(_top(tester, 'Shalby Hospital')));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G18 large text: Book sits at the foot of the page, never over the board', (tester) async {
    setPhone(tester, const Size(360, 640));
    await tester.pumpWidget(_page(const HospitalLanding(), [], text: 2));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text(HlWords.book), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text(HlWords.book), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G18 reduced motion: everything in place at once', (tester) async {
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(_page(const HospitalLanding(), [], reduced: true));
    await tester.pump();
    expect(find.text('Shalby Hospital'), findsOneWidget);
    expect(find.text(HlWords.book), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
