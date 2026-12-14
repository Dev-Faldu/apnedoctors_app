// MD17, tell us your day: three wheels set the arc your medicines sit on; breakfast and dinner are guessed (an hour
// after waking; three hours before sleep, India's weekday dinner averaging 8:14 pm in 2026) and yours to change or skip;
// a night shift crosses midnight (MD17-01); the phone's sleep is read once with a yes, the wheels if it has none
// (MD17-02), and a night that looks unlikely is asked about, never used (MD17-03). The same for women and men: no
// gendered word, and sleep is never counted or judged (plan/deep/01-getting-in.md, MD17).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_your_day.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true, double text = 1}) => phone(
  // a navigator, for the sheets (the yes to read the phone's sleep, a meal's wheel)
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

/// What the sky card says to a screen reader.
String _sky(WidgetTester tester) => tester
    .widgetList<Semantics>(find.byType(Semantics))
    .map((s) => s.properties.label ?? '')
    .firstWhere((l) => l.startsWith('Your day.'));

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

const _h = 60;

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    test('times are said the way people say them', () {
      expect(dayClock(0), '12:00 am');
      expect(dayClock(7 * _h), '7:00 am');
      expect(dayClock(12 * _h + 30), '12:30 pm');
      expect(dayClock(23 * _h + 45), '11:45 pm');
      expect(dayClock(24 * _h + 30), '12:30 am', reason: 'past midnight wraps');
    });

    test('breakfast is guessed an hour after waking, or halfway to an early lunch', () {
      expect(DaySky.guessBreakfast(7 * _h, 13 * _h + 30), 8 * _h);
      expect(DaySky.guessBreakfast(12 * _h, 12 * _h + 45), 12 * _h + 15);
    });

    test('dinner is guessed three hours before sleep, kept after lunch and before sleep', () {
      expect(DaySky.guessDinner(7 * _h, 13 * _h + 30, 23 * _h + 30), 20 * _h + 30, reason: '8:30 pm');
      expect(DaySky.guessDinner(9 * _h, 14 * _h, 60), 22 * _h, reason: 'asleep at 1 am: dinner at 10 pm');
      // a short afternoon: halfway between lunch and sleep
      expect(DaySky.guessDinner(7 * _h, 18 * _h, 21 * _h), 19 * _h + 30);
    });

    test('MD17-01 a night shift crosses midnight and the arc still runs wake to sleep', () {
      const d = DaySky(wake: 16 * _h, lunch: 30, sleep: 8 * _h);
      expect(d.crossesMidnight, isTrue);
      expect(d.span, 16 * _h);
      expect(d.t(16 * _h), 0);
      expect(d.t(8 * _h), 1);
      expect(d.t(0), .5, reason: 'midnight is halfway through this day');
      expect(d.dinnerAt, 5 * _h, reason: 'three hours before an 8 am sleep');
      expect(const DaySky().crossesMidnight, isFalse);
    });

    test('MD17-02 and MD17-03: no sleep saved, and a night that looks unlikely', () {
      expect(const PhoneSleep.none().hours, isNull);
      expect(const PhoneSleep(wake: 360, sleep: 180, hours: 3).unlikely, isTrue);
      expect(const PhoneSleep(wake: 465, sleep: 45, hours: 7).unlikely, isFalse);
      expect(const PhoneSleep(wake: 600, sleep: 1380, hours: 14).unlikely, isTrue);
    });
  });

  group('the screen', () {
    testWidgets('wake, lunch, sleep: the sun follows each wheel, the guessed meals drop in, then the day is drawn', (
      tester,
    ) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay()));
      await tester.pumpAndSettle();
      expect(find.text('When do you wake?'), findsWidgets);
      expect(_sky(tester), 'Your day. Up at 7:00 am');

      await _tap(tester, find.text('7:15 am'));
      expect(_sky(tester), 'Your day. Up at 7:15 am');

      await _tap(tester, find.text('Next'));
      expect(find.text('When’s lunch?'), findsWidgets);
      expect(_sky(tester), contains('breakfast 8:15 am, guessed'));

      await _tap(tester, find.text('Next'));
      expect(find.text('When do you sleep?'), findsWidgets);
      expect(find.text('After midnight is fine too.'), findsOneWidget);
      expect(_sky(tester), contains('dinner 8:30 pm, guessed'));
      expect(_sky(tester), contains('asleep at 11:30 pm'));

      // the wheel shows three rows on this phone: roll one, then the next comes into view
      await _tap(tester, find.text('11:45 pm'));
      await _tap(tester, find.text('12:00 am'));
      expect(_sky(tester), contains('asleep at 12:00 am'));
      expect(_sky(tester), contains('dinner 9:00 pm, guessed'));

      await _tap(tester, find.text('Next'));
      expect(find.text('Your day, drawn'), findsOneWidget);
      expect(find.text('Guessed'), findsNWidgets(2));
      expect(find.text('Looks right'), findsOneWidget);
      expect(find.text('Quiet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('back walks the steps back', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay(step: DayStep.sleep)));
      await tester.pumpAndSettle();
      await _tap(tester, find.bySemanticsLabel('Back').hitTestable());
      expect(find.text('When’s lunch?'), findsWidgets);
    });

    testWidgets('a guessed meal can be changed, and breakfast can be usually skipped', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay(step: DayStep.done)));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Dinner'));
      expect(find.text('Set dinner'), findsOneWidget);
      expect(find.text('I usually skip it'), findsNothing, reason: 'only breakfast is skippable here');
      await _tap(tester, find.text('9:00 pm'));
      await _tap(tester, find.text('Set dinner'));
      expect(find.text('Guessed'), findsOneWidget, reason: 'dinner is set now');
      expect(find.text('9:00 pm'), findsOneWidget);

      await _tap(tester, find.text('Breakfast'));
      await _tap(tester, find.text('I usually skip it'));
      expect(find.text('Usually skipped'), findsOneWidget);
      expect(find.text('Morning medicines sit at when you wake instead.'), findsOneWidget);
      expect(find.text('Guessed'), findsNothing);
      expect(_sky(tester), contains('breakfast usually skipped'));
    });

    testWidgets('the phone’s sleep: asked once, then lunch is the only question left', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay()));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Use my phone’s sleep'));
      expect(find.text('Read your sleep once?'), findsOneWidget);
      expect(find.textContaining('the last 14 nights. Nothing else, and only now.'), findsOneWidget);
      await _tap(tester, find.text('Read once'));
      expect(find.text('When’s lunch?'), findsWidgets);
      expect(find.text('From your phone: up about 7:45 am, asleep about 12:45 am.'), findsOneWidget);
      await _tap(tester, find.text('Next'));
      expect(find.text('Your day, drawn'), findsOneWidget, reason: 'the sleep question is skipped');
    });

    testWidgets('Not now reads nothing', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay()));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Use my phone’s sleep'));
      await _tap(tester, find.text('Not now'));
      expect(find.text('When do you wake?'), findsWidgets);
      expect(_sky(tester), 'Your day. Up at 7:00 am');
    });

    testWidgets('MD17-02 nothing saved on the phone: the wheel instead', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay(phone: PhoneSleep.none())));
      await tester.pumpAndSettle();
      expect(find.text('Your phone has no sleep saved yet. Roll the wheel instead.'), findsOneWidget);
      await _tap(tester, find.text('Next'));
      expect(find.text('When’s lunch?'), findsWidgets);
    });

    testWidgets('MD17-03 an unlikely night is asked about first, and used only on a yes', (tester) async {
      setPhone(tester, const Size(390, 844));
      const odd = PhoneSleep(wake: 360, sleep: 180, hours: 3);
      await tester.pumpWidget(_page(const YourDay(phone: odd)));
      await tester.pumpAndSettle();
      expect(find.text('Your phone says asleep 3:00 am, up 6:00 am.'), findsOneWidget);
      expect(find.text('Is that your usual night? We use it only if you say so.'), findsOneWidget);
      expect(_sky(tester), 'Your day. Up at 7:00 am', reason: 'not used yet');
      await _tap(tester, find.text('Yes, use it'));
      expect(find.text('From your phone: up about 6:00 am, asleep about 3:00 am.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_page(const YourDay(phone: odd)));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('I’ll set them'));
      expect(find.text('Use my phone’s sleep'), findsOneWidget);
      expect(_sky(tester), 'Your day. Up at 7:00 am');
    });

    testWidgets('MD17-01 a night shift: the day crosses midnight and says so', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(
        _page(
          const YourDay(
            step: DayStep.done,
            day: DaySky(wake: 16 * _h, lunch: 30, sleep: 8 * _h),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your day crosses midnight. Medicines follow it.'), findsOneWidget);
      expect(_sky(tester), contains('Up at 4:00 pm'));
      expect(_sky(tester), contains('asleep at 8:00 am'));
    });

    testWidgets('the same for everyone: no gendered word, and sleep is never counted', (tester) async {
      setPhone(tester, const Size(390, 844));
      for (final w in const [
        YourDay(),
        YourDay(step: DayStep.lunch),
        YourDay(step: DayStep.sleep),
        YourDay(step: DayStep.done),
        YourDay(phone: PhoneSleep(wake: 360, sleep: 180, hours: 3)),
      ]) {
        await tester.pumpWidget(_page(w));
        await tester.pumpAndSettle();
        final words = _words(tester).toLowerCase();
        expect(words, isNot(matches(RegExp(r'\b(she|her|he|his|woman|women|man|men|girl|boy|ladies)\b'))));
        expect(words, isNot(matches(RegExp(r'\d+(\.\d+)? ?(h|hrs|hours)\b'))), reason: 'no sleep count');
        expect(words, isNot(matches(RegExp(r'\b(should|too late|not enough|healthy)\b'))), reason: 'no judging');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('motion on: the arc draws in, and the day plays once on the drawn step', (tester) async {
      setPhone(tester, const Size(390, 844));
      await tester.pumpWidget(_page(const YourDay(step: DayStep.done), reduced: false));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.text('Your day, drawn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final w in const [
      YourDay(),
      YourDay(step: DayStep.done),
      YourDay(phone: PhoneSleep(wake: 360, sleep: 180, hours: 3)),
    ]) {
      testWidgets('at 200% text on a small phone it fits (${w.step.name}${w.phone == null ? '' : ', phone'})', (
        tester,
      ) async {
        setPhone(tester, const Size(360, 640));
        await tester.pumpWidget(_page(w, text: 2));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
