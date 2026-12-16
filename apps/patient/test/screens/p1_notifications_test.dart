// G16, notifications. Tomorrow plays on a lock screen from waking to sleep; nothing on it names a medicine, a doctor
// or a place; quiet hours are your night from your day (MD17), never a fixed 10 to 7. The phone is asked once, after
// the preview: a no stays a no (G16-01); a night shift's quiet falls in the day (G16-02); in quiet hours a medicine
// time comes silently and the rest waits (G16-03); an older Android has nothing to ask (G16-04); every kind off and
// the phone is never asked (G16-05). The same for everyone (plan/deep/01-getting-in.md, G16).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_notifications.dart';
import 'package:apnedoctors/screens/patient/p1_your_day.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {double text = 1}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(mode: PorcelainMode.day, child: child),
    ),
  ),
  reducedMotion: true,
  textScale: text,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

String _words(WidgetTester tester) =>
    [for (final t in tester.widgetList<Text>(find.byType(Text))) t.data ?? t.textSpan?.toPlainText() ?? ''].join(' | ');

NotificationsState _state(WidgetTester tester) => tester.state<NotificationsState>(find.byType(NotificationsFlow));

/// How many cards on the lock screen say [text] (not the place-holder that keeps its height).
int _lock(WidgetTester tester, String text) =>
    find.text(text).evaluate().length -
    find.descendant(of: find.byKey(nfSizer), matching: find.text(text)).evaluate().length;

Future<void> _open(WidgetTester tester, Widget w) async {
  // tall enough that the whole list is built at once (the real sizes are checked by every_screen_test)
  setPhone(tester, const Size(390, 1900));
  await tester.pumpWidget(_page(w));
  await tester.pump(const Duration(seconds: 2));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _switch(WidgetTester tester, String label) =>
    _tap(tester, find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}\$')));

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    const day = DaySky();

    test('tomorrow is placed on your day: medicines at breakfast and dinner, newest last', () {
      final notes = nfTomorrow(day);
      expect(
        [for (final n in notes) dayClock(n.at)],
        ['8:00 am', '9:30 am', '11:00 am', '6:00 pm', '7:30 pm', '8:30 pm'],
      );
      expect(notes.first.line, 'Your 8:00 one.');
      expect(notes.last.line, 'Your 8:30 one.');
      expect(notes.where((n) => n.canTake).length, 2);
    });

    test('nothing on the lock screen names a medicine, a doctor or a place', () {
      const named = ['Dr', 'Doctor', 'mg', 'tablet', 'Amoxicillin', 'Paracetamol', 'Clinic', 'Hospital', 'Shalby'];
      for (final d in const [DaySky(), DaySky(wake: 960, lunch: 30, sleep: 480)]) {
        for (final n in nfTomorrow(d)) {
          for (final w in named) {
            expect(RegExp('\\b$w\\b', caseSensitive: false).hasMatch(n.line), isFalse, reason: '${n.line} has $w');
          }
        }
      }
    });

    test('a private note always says "A note for you."; say less makes every one say it', () {
      for (final n in nfTomorrow(day)) {
        expect(nfLine(n, sayLess: true), NfWords.privateNote);
        if (n.kind == null) expect(nfLine(n, sayLess: false), NfWords.privateNote);
      }
    });

    test('quiet hours are your night from your day, never a fixed 10 to 7', () {
      expect(nfQuiet(day, 1410), isTrue); // 11:30 pm, sleep
      expect(nfQuiet(day, 419), isTrue);
      expect(nfQuiet(day, 420), isFalse); // 7:00 am, waking
      expect(nfQuiet(day, 1320), isFalse); // 10 pm is not quiet for someone who sleeps at 11:30
      const late = DaySky(wake: 465, sleep: 45);
      expect(nfQuiet(late, 30), isFalse);
      expect(nfQuiet(late, 45), isTrue);
      expect(nfQuiet(late, 460), isTrue);
    });

    test('G16-02 a night shift: quiet falls in the day, and nothing comes then', () {
      const night = DaySky(wake: 960, lunch: 30, sleep: 480);
      expect(nfQuiet(night, 600), isTrue); // 10 am
      expect(nfQuiet(night, 1320), isFalse); // 10 pm
      for (final n in nfTomorrow(night)) {
        expect(nfQuiet(night, n.at), isFalse, reason: dayClock(n.at));
      }
      expect(NfWords.quiet(night), 'Quiet 8:00 am to 4:00 pm');
    });

    test('G16-03 in quiet hours a medicine time comes silently; the rest waits till you wake', () {
      const dose = NfNote(at: 120, kind: NfKind.medicines, line: 'Your 2:00 one.');
      const fam = NfNote(at: 120, kind: NfKind.fam, line: NfWords.fam);
      const note = NfNote(at: 120, kind: null, line: NfWords.privateNote);
      expect(nfArrive(day, dose), NfArrive.silent);
      expect(nfArrive(day, fam), NfArrive.held);
      expect(nfArrive(day, note), NfArrive.held);
      for (final n in nfTomorrow(day)) {
        expect(nfArrive(day, n), NfArrive.sound);
      }
    });

    test('the phone is asked once, and only when something is on', () {
      expect(nfDock(NfPhone.notAsked, anyOn: true), NfDock.ask);
      expect(nfDock(NfPhone.notAsked, anyOn: false), NfDock.without); // G16-05
      expect(nfDock(NfPhone.no, anyOn: true), NfDock.cont); // G16-01: never asked again
      expect(nfDock(NfPhone.noAsk, anyOn: true), NfDock.cont); // G16-04
      expect(nfDock(NfPhone.yes, anyOn: false), NfDock.cont);
    });
  });

  group('the screen', () {
    testWidgets('tomorrow settles at sleep: the moon comes up, newest on top, older in "3 earlier"', (tester) async {
      await _open(tester, const NotificationsFlow());
      expect(_lock(tester, 'Quiet till 7:00 am'), 1);
      expect(find.text('11:30 pm'), findsNWidgets(2)); // the clock and the day line's end
      expect(_lock(tester, 'Your 8:30 one.'), 1);
      expect(_lock(tester, NfWords.privateNote), 1);
      expect(_lock(tester, NfWords.handled), 1);
      expect(_lock(tester, '3 earlier'), 1);
      expect(_lock(tester, NfWords.fam), 0);
      expect(find.text(NfWords.turnOn), findsOneWidget);
      expect(find.text(NfWords.notNow), findsOneWidget);
      expect(find.text('Quiet 11:30 pm to 7:00 am'), findsOneWidget);
    });

    testWidgets('turning a kind off folds its cards away on the lock screen', (tester) async {
      await _open(tester, const NotificationsFlow());
      await _switch(tester, NfKind.medicines.label);
      expect(_state(tester).kinds[NfKind.medicines], isFalse);
      expect(_lock(tester, 'Your 8:30 one.'), 0);
      expect(_lock(tester, NfWords.fam), 1);
      expect(_lock(tester, '1 earlier'), 1); // only the token is folded now
      await _switch(tester, NfKind.medicines.label);
      expect(_lock(tester, 'Your 8:30 one.'), 1);
    });

    testWidgets('say less: every card reads "A note for you." and Taken goes', (tester) async {
      await _open(tester, const NotificationsFlow());
      expect(_lock(tester, NfWords.taken), 1);
      await _switch(tester, NfWords.sayLess);
      expect(_state(tester).sayLess, isTrue);
      expect(_lock(tester, NfWords.privateNote), 3);
      expect(_lock(tester, NfWords.taken), 0);
      expect(_lock(tester, 'Your 8:30 one.'), 0);
    });

    testWidgets('Taken right on the lock screen, with Undo', (tester) async {
      await _open(tester, const NotificationsFlow());
      await _tap(tester, find.bySemanticsLabel(RegExp('^${NfWords.taken}')));
      expect(_lock(tester, NfWords.takenLine), 1);
      await _tap(tester, find.bySemanticsLabel(RegExp('^${NfWords.undo}')));
      expect(_lock(tester, 'Your 8:30 one.'), 1);
    });

    testWidgets('drag the day line: the clock goes to that time', (tester) async {
      await _open(tester, const NotificationsFlow());
      expect(find.text('7:00 am'), findsOneWidget); // the day line's start only
      final line = tester.getRect(find.bySemanticsLabel(RegExp('^${NfWords.tomorrow}')).last);
      await tester.tapAt(Offset(line.left + 4, line.top + 10));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('7:00 am'), findsNWidgets(2));
      expect(_lock(tester, 'Your 8:30 one.'), 0);
      expect(_lock(tester, 'Your 8:00 one.'), 0);
    });

    testWidgets('asked once, after the preview: yes, then Continue', (tester) async {
      await _open(tester, const NotificationsFlow());
      await _tap(tester, find.text(NfWords.turnOn));
      expect(_state(tester).phone, NfPhone.yes);
      expect(_state(tester).asks, 1);
      expect(find.text(NfWords.on(480)), findsOneWidget);
      expect(find.text(NfWords.cont), findsOneWidget);
      expect(find.text(NfWords.turnOn), findsNothing);
    });

    testWidgets('G16-01 the phone said no: they wait in Today, settings, never asked again', (tester) async {
      await _open(tester, const NotificationsFlow(phoneSays: NfPhone.no));
      await _tap(tester, find.text(NfWords.turnOn));
      expect(_state(tester).phone, NfPhone.no);
      expect(find.text(NfWords.no), findsOneWidget);
      expect(find.text(NfWords.settings), findsOneWidget);
      expect(find.text(NfWords.turnOn), findsNothing);
      expect(find.text(NfWords.cont), findsOneWidget);
      expect(_state(tester).asks, 1);
    });

    testWidgets('G16-02 a night shift: quiet hours in the day, the clock runs into the morning', (tester) async {
      await _open(tester, const NotificationsFlow(at: NfAt.night));
      expect(find.text('Quiet 8:00 am to 4:00 pm'), findsOneWidget);
      expect(_lock(tester, 'Quiet till 4:00 pm'), 1);
      expect(_lock(tester, 'Your 5:00 one.'), 1);
    });

    testWidgets('G16-04 an older Android: on already, nothing to ask', (tester) async {
      await _open(tester, const NotificationsFlow(at: NfAt.old));
      expect(find.text(NfWords.onAlready), findsOneWidget);
      expect(find.text(NfWords.turnOn), findsNothing);
      expect(find.text(NfWords.cont), findsOneWidget);
      expect(_state(tester).asks, 0);
    });

    testWidgets('G16-05 every kind off: continue without them, and the phone is never asked', (tester) async {
      await _open(tester, const NotificationsFlow());
      for (final k in NfKind.values) {
        await _switch(tester, k.label);
      }
      expect(find.text(NfWords.without), findsOneWidget);
      expect(find.text(NfWords.withoutLine), findsOneWidget);
      expect(_lock(tester, NfWords.nothing), 1);
      expect(find.text(NfWords.turnOn), findsNothing);
      await _tap(tester, find.text(NfWords.without));
      expect(_state(tester).asks, 0);
      expect(_state(tester).phone, NfPhone.notAsked);
    });

    testWidgets('the same for women and men: no word about who you are', (tester) async {
      await _open(tester, const NotificationsFlow());
      final words = _words(tester);
      for (final bad in ['she', 'her', 'he', 'his', 'him', 'woman', 'man', 'girl', 'boy']) {
        expect(RegExp('\\b$bad\\b', caseSensitive: false).hasMatch(words), isFalse, reason: bad);
      }
    });

    testWidgets('200% text on a small phone: nothing overflows', (tester) async {
      setPhone(tester, const Size(360, 640));
      await tester.pumpWidget(_page(const NotificationsFlow(), text: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });
}
