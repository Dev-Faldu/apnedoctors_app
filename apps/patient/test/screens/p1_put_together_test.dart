// HT, your health, put together. What came in through ABHA is read one paper at a time; nothing joins your records
// until you say it's right (HT-08). Exact copies arrive merged with every place they came from, copies that differ stay
// apart (HT-01, HT-02); another name on a paper asks first (HT-03); Fix makes it match the paper and keeps the paper's
// words for your doctor (HT-04); nothing came in starts the timeline from your own words (HT-05); a medicine goes to
// your records, never your day (HT-06); Remove sets aside, never deletes (HT-07). The same for everyone
// (plan/deep/01-getting-in.md, HT).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/patient/p1_put_together.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _page(Widget child, {bool reduced = true, double text = 1}) => phone(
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

PutTogetherState _state(WidgetTester tester) => tester.state<PutTogetherState>(find.byType(PutTogetherFlow));

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.text(label);
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, label)).onPressed != null;

void main() {
  setUpAll(loadAppFonts);

  group('the rules', () {
    test('HT-01 exact copies of one paper arrive as one, with every place they came from', () {
      expect(htPapers, hasLength(8));
      expect(htSample, hasLength(7));
      final count = htSample.firstWhere((i) => i.title == 'Blood count');
      expect(count.copies, 2);
      expect(count.cameFrom, ['Neuberg Supratech', 'Shalby Hospital']);
      expect(HtWords.from(count.cameFrom), 'From Neuberg Supratech and Shalby Hospital');
      expect(HtWords.from(['Neuberg Supratech']), 'Both from Neuberg Supratech');
    });

    test('HT-02 copies that differ in anything are never merged', () {
      final a = htPapers.firstWhere((i) => i.id == 'count-1');
      final b = htPapers.firstWhere((i) => i.id == 'count-2');
      final changed = b.copyWith(values: [b.values.first.withValue('13.1 g/dL'), ...b.values.skip(1)]);
      expect(mergeCopies([a, changed]), hasLength(2), reason: 'one value differs');
      final otherDay = HtItem(
        id: 'x',
        kind: a.kind,
        title: a.title,
        madeBy: a.madeBy,
        date: DateTime(2026, 3, 15),
        values: a.values,
      );
      expect(mergeCopies([a, otherDay]), hasLength(2), reason: 'another day');
      expect(mergeCopies([a, b]), hasLength(1));
    });

    test('HT-03 the name on a paper is yours only when it has your words, in any order', () {
      for (final yes in ['Priya Sharma', 'Sharma Priya', 'MS. PRIYA SHARMA', 'Kumari Priya Sharma', 'priya  sharma']) {
        expect(nameOnPaperIsYours(yes, 'Priya Sharma'), isTrue, reason: yes);
      }
      for (final no in ['Priya Shah', 'P Sharma', 'Priya', 'Priya R Sharma']) {
        expect(nameOnPaperIsYours(no, 'Priya Sharma'), isFalse, reason: no);
      }
    });

    test('HT-04 a fix keeps what the paper said, the first time, and only for what changed', () {
      final count = htSample.firstWhere((i) => i.title == 'Blood count');
      final once = count.fixed({'v0': '12.3 g/dL', 'title': 'Blood count', 'v1': '  '});
      expect(once.values.first.value, '12.3 g/dL');
      expect(once.values.first.range, '12.0–15.5', reason: 'the lab’s range is never changed by a fix');
      expect(once.changed, {'v0': '12.8 g/dL'});
      expect(once.values[1].value, '2.10 lakh/cumm', reason: 'blank never replaces what was printed');
      final twice = once.fixed({'v0': '12.4 g/dL'});
      expect(twice.changed, {'v0': '12.8 g/dL'}, reason: 'the paper’s own words, not the last fix');
      expect(count.fixed({}).changed, isEmpty);
    });

    test('the timeline: newest first, in months; the same day keeps the order things were checked', () {
      final groups = byMonth(htSample);
      expect([for (final g in groups) g.$1], ['March 2026', 'September 2025', 'June 2025', 'January 2025']);
      expect(
        [for (final i in groups.first.$2) i.heading],
        ['Blood count', 'Visit with Dr Anjali Mehta', 'Penicillin', 'Paracetamol 650'],
      );
      expect(htDate(DateTime(2026, 3, 12)), '12 Mar 2026');
    });
  });

  group('the screen', () {
    // A tall phone, so the whole page (deck, timeline, set aside) is built at once.
    void tall(WidgetTester tester) => setPhone(tester, const Size(390, 2400));

    testWidgets('HT-08 nothing joins until it’s right; It’s right puts it on the timeline, Undo takes it back', (
      tester,
    ) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow()));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_state(tester).kept, isEmpty);
      expect(_state(tester).deck, hasLength(7));
      expect(find.text('1 of 7'), findsOneWidget);
      expect(find.text(HtWords.empty), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(find.text(HtWords.via), findsOneWidget);

      await _tap(tester, HtWords.right);
      expect(_state(tester).kept.single.heading, 'Visit with Dr Anjali Mehta');
      expect(find.text('Visit with Dr Anjali Mehta is on your timeline.'), findsOneWidget);
      expect(find.text('2 of 7'), findsOneWidget);
      expect(_words(tester), contains('Shalby Hospital · 12 Mar 2026'));

      await _tap(tester, HtWords.undo);
      expect(_state(tester).kept, isEmpty);
      expect(_state(tester).deck.first.heading, 'Visit with Dr Anjali Mehta');
      expect(find.text('1 of 7'), findsOneWidget);
    });

    testWidgets('HT-09 Undo pressed while a paper is still flying off: the right paper moves, nothing lands twice', (
      tester,
    ) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow(), reduced: false));
      await tester.pump(const Duration(milliseconds: 900));
      await _tap(tester, HtWords.right); // the visit, kept
      await tester.pump(const Duration(milliseconds: 900));
      // the next paper starts flying; Undo (for the visit) is pressed before it lands, then It's right again, twice
      await tester.tap(find.text(HtWords.right).first);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.text(HtWords.undo).first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.text(HtWords.right).first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 900));
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text(HtWords.right).first, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 900));
      }
      expect(tester.takeException(), isNull);
      final s = _state(tester);
      final ids = [for (final i in s.kept) i.heading];
      expect(ids.toSet(), hasLength(ids.length), reason: 'a paper is on the timeline twice: $ids');
      for (final k in s.kept) {
        expect(s.deck.where((d) => d.heading == k.heading), isEmpty, reason: '${k.heading} is kept and still waiting');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('HT-07 Remove sets it aside, never deleted: it stays where it came from and comes back', (
      tester,
    ) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow()));
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, HtWords.remove);
      expect(_state(tester).aside.single.heading, 'Visit with Dr Anjali Mehta');
      expect(find.text('Visit with Dr Anjali Mehta set aside. It stays at Shalby Hospital.'), findsOneWidget);
      expect(find.text('It stays at Shalby Hospital.'), findsOneWidget);
      await _tap(tester, HtWords.bringBack);
      expect(_state(tester).aside, isEmpty);
      expect(_state(tester).deck.first.heading, 'Visit with Dr Anjali Mehta');
    });

    testWidgets('HT-06 a medicine from an old prescription goes to the records, never onto the day', (tester) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow()));
      await tester.pump(const Duration(milliseconds: 600));
      await _tap(tester, HtWords.right);
      await _tap(tester, HtWords.right);
      expect(_state(tester).deck.first.kind, HtKind.medicine);
      expect(find.text(HtWords.medNote), findsOneWidget);
      expect(_words(tester), contains('1 tablet only if the fever is over 100°F'), reason: 'as the doctor wrote it');
    });

    testWidgets('HT-01 the merged blood count says so, with both places, and its values as printed', (tester) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow(at: HtAt.merge)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('4 of 7'), findsOneWidget);
      expect(find.text('2 copies, merged'), findsOneWidget);
      expect(find.text('From Neuberg Supratech and Shalby Hospital'), findsOneWidget);
      expect(find.text('12.8 g/dL'), findsOneWidget);
      expect(find.text('Lab’s range 12.0–15.5'), findsOneWidget);
      expect(find.text('4 more values'), findsOneWidget);
      expect(_words(tester).toLowerCase(), isNot(contains('normal')), reason: 'no verdicts of ours');
    });

    testWidgets('HT-04 Fix: match the paper; empty can’t be saved; saved, it says Changed by you', (tester) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow(at: HtAt.fix)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(HtWords.fixLine), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(7), reason: 'the test’s name and its six values');
      await tester.enterText(find.byType(TextField).at(1), '');
      await tester.pump();
      expect(_enabled(tester, HtWords.save), isFalse);
      await tester.enterText(find.byType(TextField).at(1), '12.3 g/dL');
      await tester.pump();
      expect(_enabled(tester, HtWords.save), isTrue);
      await _tap(tester, HtWords.save);
      expect(find.text(HtWords.changed), findsOneWidget);
      expect(find.text(HtWords.fixedNow), findsOneWidget);
      expect(_state(tester).deck.first.changed, {'v0': '12.8 g/dL'});
      await _tap(tester, HtWords.right);
      expect(_words(tester), contains('Changed by you'));
    });

    testWidgets('HT-03 another name on the paper asks first: Not mine sets it aside, It’s mine keeps the name', (
      tester,
    ) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow(at: HtAt.name)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('This paper says Priya Shah'), findsOneWidget);
      expect(find.text(HtWords.fix), findsNothing);
      expect(_words(tester), contains('Lab’s range 30–100 · Lab marked Low'), reason: 'the lab’s own mark');
      await _tap(tester, HtWords.notMine);
      expect(find.text('Not yours. It stays at Neuberg Supratech and won’t join your records.'), findsOneWidget);
      expect(_state(tester).aside.single.title, 'Vitamin D');
      await _tap(tester, HtWords.undo);
      await _tap(tester, HtWords.mine);
      expect(_state(tester).kept.last.title, 'Vitamin D');
      expect(_words(tester), contains('Name on the paper: Priya Shah'));
    });

    testWidgets('through every paper: all in one place, drawn as one line to today, then Continue', (tester) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow()));
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 7; i++) {
        await _tap(tester, i == 4 ? HtWords.mine : HtWords.right);
      }
      expect(find.text(HtWords.doneTitle), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text(HtWords.onTimeline), findsOneWidget);
      expect(find.text('January 2025 to today'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text(HtWords.right), findsNothing);
    });

    testWidgets('done with one set aside says so and can bring it back', (tester) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow(at: HtAt.done)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('6'), findsOneWidget);
      expect(find.text('June 2025 to today · 1 set aside'), findsOneWidget);
      expect(find.text('Chest X-ray'), findsOneWidget);
      await _tap(tester, HtWords.bringBack);
      expect(find.text(HtWords.title), findsOneWidget, reason: 'back to checking');
      expect(_state(tester).deck.single.title, 'Chest X-ray');
    });

    testWidgets('HT-05 nothing came in: the timeline starts from your own words', (tester) async {
      tall(tester);
      await tester.pumpWidget(_page(const PutTogetherFlow(at: HtAt.none)));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(HtWords.noneTitle), findsOneWidget);
      for (final t in ['Your medical ID', 'Your medicines', 'Who to call', HtWords.noneSlot, HtWords.snap]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('Later'), findsNothing);
    });

    testWidgets('the same for everyone: no gendered word in any state', (tester) async {
      tall(tester);
      final gendered = RegExp(r'\b(she|her|hers|he|his|him|woman|women|man|men|girl|boy)\b', caseSensitive: false);
      for (final at in HtAt.values) {
        await tester.pumpWidget(_page(PutTogetherFlow(key: ValueKey(at), at: at)));
        await tester.pump(const Duration(milliseconds: 600));
        expect(gendered.hasMatch(_words(tester)), isFalse, reason: '$at: ${gendered.firstMatch(_words(tester))}');
      }
    });

    testWidgets('motion: It’s right drops the paper and its row lands on the timeline', (tester) async {
      await tester.pumpWidget(_page(const PutTogetherFlow(), reduced: false));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.tap(find.text(HtWords.right));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_state(tester).kept, isEmpty, reason: 'still falling');
      await tester.pump(const Duration(milliseconds: 400));
      expect(_state(tester).kept, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Visit with Dr Anjali Mehta is on your timeline.'), findsOneWidget);
    });

    for (final size in const [Size(360, 640), Size(390, 844)]) {
      testWidgets('at 200% text the actions move under the paper and every state fits (${size.width.toInt()})', (
        tester,
      ) async {
        setPhone(tester, size);
        for (final at in HtAt.values) {
          await tester.pumpWidget(_page(PutTogetherFlow(key: ValueKey(at), at: at), text: 2));
          await tester.pump(const Duration(milliseconds: 600));
          expect(tester.takeException(), isNull, reason: '$at');
        }
        await tester.pumpWidget(_page(const PutTogetherFlow(key: ValueKey('again')), text: 2));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.scrollUntilVisible(find.text(HtWords.remove), 200, scrollable: find.byType(Scrollable).first);
        await tester.pump();
        final right = tester.getRect(find.text(HtWords.right));
        final fix = tester.getRect(find.text(HtWords.fix));
        final remove = tester.getRect(find.text(HtWords.remove));
        expect(fix.top, greaterThan(right.bottom));
        expect(remove.top, greaterThan(fix.bottom), reason: 'stacked, so no word breaks');
      });
    }
  });
}
