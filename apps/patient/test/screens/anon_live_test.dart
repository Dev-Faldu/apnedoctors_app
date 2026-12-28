// ANON, ANSWER, DOC, Discover and H7 in the real app (AQL-01 … AQL-08): the question as the doctor will read it before
// it goes, what was taken out, sent once; crisis words get the numbers first; a teen never shares or sees an adult
// topic; answers as the doctor wrote them, marked seen, deleted after asking; a doctor's page and Book; Discover's
// shared answers; her space asks a woman doctor and keeps the answer there; every page at both sizes, 200%, day and
// night.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/anon/anon.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p4_anon_live.dart';

import '../support/harness.dart';

class _World {
  _World(this.service, {this.teen = false});
  final MemoryAnonService service;
  final bool teen;
  final saved = <LiveSave>[];
  final opened = <String>[];
  late final anon = LiveAnon(() => service);

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Priya', full: 'Priya Sharma', gender: 'woman', teen: teen),
      setup: LiveSetup(),
      save: (s) async {
        saved.add(s);
        return null;
      },
      go: (context, id) {
        opened.add(id);
        return true;
      },
      anon: anon,
      child: Navigator(
        key: ValueKey('$id-$textScale-$mode'),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => PorcelainScope(
            mode: mode,
            child: Builder(builder: screenById(id)!.build),
          ),
        ),
      ),
    ),
    textScale: textScale,
  );
}

Future<void> _open(WidgetTester tester, _World w, String id, {Size size = const Size(390, 844), double t = 1}) async {
  setPhone(tester, size);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(w.at(id, textScale: t));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1500));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _see(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('AQL-01 the question as the doctor will read it, what was taken out, sent once (AQ-01, AQ-02)', (
    tester,
  ) async {
    final w = _World(MemoryAnonService());
    await _open(tester, w, 'ANON');
    expect(find.text(AnonCopy.pickTopic), findsOneWidget, reason: 'nothing is sent before a topic is picked');
    await _tap(tester, find.text('Skin'));
    await tester.enterText(
      find.byType(TextField),
      'I’m 22 and my number is 98765 43210. Priya here. Is acne normal before exams?',
    );
    await tester.pump();
    expect(
      find.text('“I’m [age] and my number is [number]. [name] here. Is acne normal before exams?”'),
      findsOneWidget,
    );
    expect(find.text(AnonCopy.takenOut(['a number', 'your age', 'your name'])), findsOneWidget);
    await _see(tester, find.text(AnonCopy.share));
    expect(find.text(AnonCopy.share), findsOneWidget);
    await _tap(tester, find.text(AnonCopy.send));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(AnonCopy.sentLine), findsOneWidget);
    final mine = (await w.service.mine()).value!;
    expect(mine.single.text, 'I’m [age] and my number is [number]. [name] here. Is acne normal before exams?');
    expect((mine.single.share, mine.single.crisis), (false, false), reason: 'sharing is off unless turned on');
    expect(w.service.calls.where((c) => c == 'anon_ask').length, 1);
  });

  testWidgets('AQL-02 crisis words get the numbers first; the question can still go, flagged', (tester) async {
    final w = _World(MemoryAnonService());
    await _open(tester, w, 'ANON');
    await _tap(tester, find.text('Mind'));
    await tester.enterText(find.byType(TextField), 'I want to end my life and I do not know who to tell');
    await tester.pump();
    await _tap(tester, find.text(AnonCopy.send));
    expect(find.text(AnonCopy.crisisFirst), findsOneWidget, reason: 'the numbers take the page, never below the fold');
    expect(find.text('Call 14416'), findsOneWidget);
    expect(find.text(AnonCopy.topic), findsNothing);
    expect(w.service.calls, isNot(contains('anon_ask')), reason: 'nothing goes before the numbers are shown');
    await _tap(tester, find.text('Call 14416'));
    expect((w.saved.single as OpenLink).uri.toString(), 'tel:14416');
    await _tap(tester, find.text(AnonCopy.sendToo));
    await tester.pump(const Duration(milliseconds: 600));
    expect((await w.service.mine()).value!.single.crisis, isTrue);
  });

  testWidgets('AQL-03 a teen never shares and never sees the adult topics (AQ-04)', (tester) async {
    final w = _World(MemoryAnonService(teen: true), teen: true);
    await _open(tester, w, 'ANON');
    expect(find.text(AnonCopy.share), findsNothing);
    expect(find.text('Sexual health'), findsNothing);
    expect(find.text('Pregnancy'), findsNothing);
    expect(find.text('Periods'), findsOneWidget);
  });

  testWidgets('AQL-04 answers as the doctor wrote them, marked seen; deleted only after asking (AQ-07, AQ-08)', (
    tester,
  ) async {
    final w = _World(sampleAnon());
    await _open(tester, w, 'ANSWER');
    expect(find.text('Dr Meera Shah'), findsOneWidget);
    expect(find.text('Gujarat Medical Council G-31204'), findsOneWidget);
    expect(find.textContaining('Stress and sleep changes around exams'), findsOneWidget);
    expect(find.text(AnonCopy.waiting), findsOneWidget);
    expect(w.service.calls, contains('anon_seen'));
    await _tap(tester, find.text(AnonCopy.delete).last);
    expect(find.text(AnonCopy.deleteAsk), findsOneWidget);
    expect(w.service.calls, isNot(contains('anon_delete')), reason: 'asked first');
    await _tap(tester, find.text(AnonCopy.deleteYes));
    await tester.pump(const Duration(milliseconds: 600));
    expect(w.service.calls, contains('anon_delete'));
    expect(find.text('Dr Meera Shah'), findsNothing);
  });

  testWidgets('AQL-05 a doctor’s page: their verified facts, their shared answers, Book (AQ-11)', (tester) async {
    final w = _World(sampleAnon())..anon.doctorOpen = 'd-meera';
    await _open(tester, w, 'DOC');
    expect(find.text('Dr Meera Shah'), findsOneWidget);
    expect(find.text('Dermatology · Gujarat Medical Council G-31204'), findsOneWidget);
    expect(find.text('“Is sunscreen needed indoors?”'), findsOneWidget);
    await _see(tester, find.text(AnonCopy.follow));
    expect(find.text(AnonCopy.follow), findsOneWidget, reason: 'following says soon');
    await _tap(tester, find.text(AnonCopy.bookThem));
    expect(w.opened, ['F5']);
    // a doctor who isn't there says so
    final gone = _World(sampleAnon())..anon.doctorOpen = 'nobody';
    await _open(tester, gone, 'DOC');
    expect(find.text(AnonCopy.gone), findsOneWidget);
  });

  testWidgets('AQL-06 Discover shows today’s shared answers and opens their doctor’s page (AQ-12)', (tester) async {
    final w = _World(sampleAnon());
    await _open(tester, w, 'DISCOVER');
    expect(find.text('Answers from verified doctors'), findsOneWidget);
    expect(find.text('“Is sunscreen needed indoors?”'), findsOneWidget);
    await _tap(tester, find.text('“Is sunscreen needed indoors?”'));
    expect(w.opened, ['DOC']);
    expect(w.anon.doctorOpen, 'd-meera');
    // shorts are real now; only live Q&A says soon, on its own tab, never a sample
    expect(find.textContaining('switch on soon'), findsNothing);
    await tester.scrollUntilVisible(find.text('Live'), -200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
    await _tap(tester, find.text('Live'));
    await _see(tester, find.text('Live Q&A switches on soon'));
    expect(find.text('Live Q&A switches on soon'), findsOneWidget);
  });

  testWidgets('AQL-07 her space asks a woman doctor; never shared; the answer stays in her space (AQ-05)', (
    tester,
  ) async {
    final w = _World(MemoryAnonService());
    await _open(tester, w, 'H7');
    expect(find.text(AnonCopy.herTitle), findsOneWidget);
    expect(find.text(AnonCopy.share), findsNothing);
    await _tap(tester, find.text('Periods'));
    await tester.enterText(find.byType(TextField), 'My periods have been 40 days apart since March. Worth a check?');
    await tester.pump();
    await _tap(tester, find.text(AnonCopy.send));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(AnonCopy.herSent), findsOneWidget);
    await _see(tester, find.text(AnonCopy.herYours));
    expect(find.text(AnonCopy.herYours), findsOneWidget);
    final q = (await w.service.mine()).value!.single;
    expect((q.via, q.share), (AnonVia.her, false));
    // and it never lists among Discover's questions
    await _open(tester, w, 'ANSWER');
    expect(find.text(AnonCopy.none), findsOneWidget);
  });

  testWidgets('AQL-08 every page at both sizes, 200% text, day and night; offline says what to do', (tester) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      for (final mode in const [PorcelainMode.day, PorcelainMode.night]) {
        for (final id in const ['ANON', 'ANSWER', 'DOC', 'DISCOVER', 'H7']) {
          final w = _World(sampleAnon())..anon.doctorOpen = 'd-meera';
          setPhone(tester, size);
          await tester.pumpWidget(w.at(id, textScale: 2, mode: mode));
          await tester.pump(const Duration(milliseconds: 1500));
          expect(tester.takeException(), isNull, reason: '$id at $size, $mode');
        }
      }
    }
    final off = _World(sampleAnon()..offline = true);
    await _open(tester, off, 'ANSWER');
    expect(find.text(AnonCopy.cantRead), findsOneWidget);
  });
}
