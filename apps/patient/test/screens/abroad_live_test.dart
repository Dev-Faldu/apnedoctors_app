// Care in India from abroad in the real app (ABL-01 … ABL-06): where you live picks the home and India keeps the
// ordinary app; a case starts in your own words and crisis words get help first; quotes in the order they arrived with
// both fees on each and the lines as written; a plan's yes is asked first and gives the care pass; the hospital's desk
// sends a quote only once every part is written; the case manager takes a waiting case. Every page at both sizes, 200%
// text, day and night.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/abroad/abroad.dart';
import 'package:apnedoctors/features/abroad/abroad_memory.dart';
import 'package:apnedoctors/screens/apnedoctors_os/os4_abroad.dart' show DeskCopy;
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p5_abroad_live.dart';
import 'package:apnedoctors/screens/trust/trust2_abroad.dart' show CmCopy;

import '../support/harness.dart';

class _World {
  _World(this.service);
  final MemoryAbroadService service;
  final opened = <String>[];
  late final abroad = LiveAbroad(() => service, sampleFees: true);

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Maya', full: 'Maya Patel', born: 'March 1992', phone: '+1 •••• ••12', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      abroad: abroad,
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

Future<void> _open(WidgetTester tester, _World w, String id, {Size size = const Size(390, 844)}) async {
  setPhone(tester, size);
  await tester.pumpWidget(const SizedBox()); // a fresh page, never the last one's state
  await tester.pumpWidget(w.at(id));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText).first, text);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.last);
  await tester.pump();
  await tester.tap(f.last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('ABL-01 AB0-02 AB0-07 where you live: the answer wins, India keeps the ordinary app', (tester) async {
    final s = MemoryAbroadService(fees: (fee: 2500000, share: 0.08));
    final w = _World(s);
    await _open(tester, w, 'AB0');
    expect(find.text(AbCopy.whereTitle), findsOneWidget);
    await _tap(tester, find.text('United States'));
    await _tap(tester, find.text('Continue'));
    expect(s.home, 'US');
    expect(w.opened.last, 'AB1');

    final india = MemoryAbroadService(home: 'US', fees: (fee: 1, share: 0.1));
    final w2 = _World(india);
    await _open(tester, w2, 'AB0');
    await _tap(tester, find.text('India'));
    await _tap(tester, find.text('Continue'));
    expect(india.home, 'IN');
    expect(w2.opened.last, 'TODAY');
  });

  testWidgets('ABL-02 a case starts in your words, only after what your doctor told you; crisis words get help first', (
    tester,
  ) async {
    final s = MemoryAbroadService(home: 'US', fees: (fee: 2500000, share: 0.08));
    final w = _World(s);
    // a tall phone, so the words field is built with the rest
    const tall = Size(390, 3000);
    await _open(tester, w, 'AB1-new', size: tall);
    await _tap(tester, find.text(AbCopy.startButton));
    expect(find.text(AbCopy.pickWhat), findsOneWidget, reason: 'nothing is picked for them');
    expect((await s.mine()).value!.kase, isNull);

    await _tap(tester, find.text(AbTreatment.values.first.group.label));
    await _tap(tester, find.text(AbTreatment.values.first.label));
    await _type(tester, 'I don’t want to live anymore');
    await _tap(tester, find.text(AbCopy.startButton));
    expect(find.text(AbCopy.crisisFirst), findsOneWidget);
    expect(find.textContaining('14416'), findsWidgets);
    expect((await s.mine()).value!.kase, isNull, reason: 'nothing is sent before the numbers are seen');

    await _open(tester, w, 'AB1-new', size: tall);
    await _tap(tester, find.text(AbTreatment.values.first.group.label));
    await _tap(tester, find.text(AbTreatment.values.first.label));
    await _type(tester, 'My dentist said I need all my teeth done');
    await _tap(tester, find.text(AbCopy.startButton));
    final k = (await s.mine()).value!.kase!;
    expect((k.treatment, k.words), (AbTreatment.values.first, 'My dentist said I need all my teeth done'));
    expect(w.opened.last, 'AB3');
  });

  testWidgets('ABL-03 quotes in the order they arrived, both fees on each, the lines as the hospital wrote them', (
    tester,
  ) async {
    final s = MemoryAbroadService.sample(stage: AbStage.quotes);
    final w = _World(s);
    // a tall phone, so every hospital on the page is built at once
    await _open(tester, w, 'AB7', size: const Size(390, 4000));
    expect(find.text(AbroadWords.order), findsOneWidget);
    final k = (await s.mine()).value!.kase!;
    final hospitals = [
      for (final r in k.requests)
        if (r.current != null) r,
    ]..sort((a, b) => a.current!.sentAt!.compareTo(b.current!.sentAt!));
    final ys = [for (final r in hospitals) tester.getTopLeft(find.text(r.hospital).first).dy];
    expect(ys, [...ys]..sort(), reason: 'first in, first on the page');

    final first = hospitals.first.current!;
    w.abroad.quoteOpen = first.id;
    await _open(tester, w, 'AB7-one', size: const Size(390, 844));
    for (final l in first.lines) {
      await tester.scrollUntilVisible(
        find.textContaining(l.what).first,
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.scrollUntilVisible(
      find.textContaining('The same for every hospital'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('never added to what you pay'), findsOneWidget);
    expect(find.text(AbCopy.sample), findsWidgets, reason: 'the atlas’s fees are marked as samples');
    expect(find.textContaining(RegExp(r'\bsave\b|saving|cheaper', caseSensitive: false)), findsNothing);
  });

  testWidgets('ABL-04 a plan’s yes is asked first and gives the care pass', (tester) async {
    final s = MemoryAbroadService.sample(stage: AbStage.plan);
    final w = _World(s);
    await _open(tester, w, 'AB8');
    await _tap(tester, find.text(AbCopy.yes));
    expect(find.text(AbCopy.yesAsk), findsOneWidget);
    await _tap(tester, find.text(AbCopy.notNow));
    expect((await s.mine()).value!.kase!.plan!.answer, isNull, reason: 'Not now changes nothing');

    await _tap(tester, find.text(AbCopy.yes));
    await _tap(tester, find.text(AbCopy.yes));
    final p = (await s.mine()).value!.kase!.plan!;
    expect(p.answer, 'yes');
    expect(p.code, isNotNull);
    expect(w.opened.last, 'AB11');

    await _open(tester, w, 'AB11');
    expect(find.text(AbCopy.passTitle), findsWidgets);
    expect(find.textContaining('${p.code!.substring(0, 3)} · ${p.code!.substring(3)}'), findsOneWidget);
  });

  testWidgets('ABL-05 the hospital’s desk: a quote goes only once every part is written', (tester) async {
    final s = MemoryAbroadService.sample(stage: AbStage.asked);
    final w = _World(s);
    await _open(tester, w, 'OS27');
    expect(find.text(DeskCopy.title), findsWidgets);
    final req = (await s.desk('o-sabarmati')).value!.requests.first;
    w.abroad.deskOpen = req.id;
    await _open(tester, w, 'OS27-quote');
    await tester.scrollUntilVisible(find.text(DeskCopy.send), 200, scrollable: find.byType(Scrollable).first);
    await _tap(tester, find.text(DeskCopy.send));
    // nothing went: the request is still waiting for a quote
    expect((await s.deskRequest('o-sabarmati', req.id)).value!.lastSent, isNull);
  });

  testWidgets('ABL-06 the case manager takes a waiting case and sees it as theirs', (tester) async {
    final s = MemoryAbroadService.sample(stage: AbStage.file, manager: false)..asManager = 'cm-ritika';
    if (s.managers.isEmpty) s.managers.add((id: 'cm-ritika', name: 'Ritika'));
    final w = _World(s);
    await _open(tester, w, 'TS16');
    final before = (await s.cmCases()).value!;
    if (before.waiting.isNotEmpty) {
      await _tap(tester, find.text(CmCopy.take));
      final after = (await s.cmCases()).value!;
      expect(after.waiting.length, before.waiting.length - 1);
      expect(after.mine.length, before.mine.length + 1);
    } else {
      expect(find.text(CmCopy.yours), findsOneWidget);
    }
    expect(find.textContaining('Never medical advice'), findsWidgets);
  });

  testWidgets('ABL-07 every live page at both sizes, 200% text, day and night', (tester) async {
    for (final id in [
      'AB0', 'AB1', 'AB1-new', 'AB2', 'AB3', 'AB4', 'AB4-send', 'AB5', 'AB7', 'AB7-one', 'AB8', 'AB11', //
      'OS27', 'OS27-one', 'OS27-quote', 'TS16', 'TS16-one',
    ]) {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        for (final mode in const [PorcelainMode.day, PorcelainMode.night]) {
          final w = _World(MemoryAbroadService.sample(stage: AbStage.plan));
          w.abroad.quoteOpen = (await w.service.mine()).value?.kase?.requests.firstOrNull?.current?.id;
          setPhone(tester, size);
          await tester.pumpWidget(w.at(id, textScale: 2, mode: mode));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: '$id $size $mode');
        }
      }
    }
  });
}
