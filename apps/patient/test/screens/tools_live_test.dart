// S3 and S7 on the account (TLL-01 … TLL-06): her specialty's tools as the server has them, each switch saved and put
// back when it isn't; another specialty's tool added; kept while a person checks her; the core always on. S7: the
// reviews she set, past first; Remind sends her words once; Offer a time puts one of her free tokens in them; P5's Your
// tools opens S7 and S3; every live page at 200% on a small phone by day and night.
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/tools.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/pro/pro15_tools.dart';

import '../support/harness.dart';

final _now = DateTime.utc(2026, 12, 28, 5); // 10:30 am in India

class _World {
  _World({String speciality = 'General medicine', bool approved = true, bool none = false})
    : service = MemoryToolsService.sample(none: none)
        ..speciality = speciality
        ..approved = approved {
    tools = LiveTools(() => service);
  }

  final MemoryToolsService service;
  late final LiveTools tools;
  final opened = <String>[];

  Widget at(Widget page, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Anjali', full: 'Anjali Mehta', born: 'March 1984', phone: '+91 98••• ••214', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      child: PorcelainScope(
        mode: mode,
        child: Navigator(
          key: UniqueKey(),
          onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (context, _, _) => page),
        ),
      ),
    ),
    textScale: textScale,
    reducedMotion: true,
  );
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await t.pump();
  await t.tap(f.first);
  await _settle(t);
}

void _tall(WidgetTester t) {
  t.view.physicalSize = const Size(390, 2600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('TLL-01: her specialty’s tools as the server has them; a switch is saved, and put back when it isn’t', (
    t,
  ) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World();
      await t.pumpWidget(w.at(LiveProBuilt(sample: w.tools)));
      await _settle(t);
      expect(find.text('For general medicine'), findsOneWidget);
      expect(find.text('Reviews you set, overdue'), findsOneWidget);
      expect(find.text('Always on'), findsNWidgets(5), reason: 'the core');
      expect(find.text(LiveBuiltWords.rule), findsOneWidget);
      // S7-01: a switch the whole row flips, saved on the server
      await _tap(t, find.text('Reviews you set, overdue'));
      expect(w.service.choices['S7'], isFalse);
      expect(w.tools.mine!.isOn('S7'), isFalse);
      // can't be saved: put back, and said in words
      w.service.unreachable = true;
      await _tap(t, find.text('Reviews you set, overdue'));
      expect(w.tools.mine!.isOn('S7'), isFalse, reason: 'put back');
      expect(find.text(ToolWords.refusal('failed')), findsOneWidget);
      w.service.unreachable = false;
      await _tap(t, find.text(LiveBuiltWords.open));
      expect(w.opened, ['P5']);
    });
  });

  testWidgets('TLL-02: another specialty’s tool is added; her specialty stays as the register says', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World();
      await t.pumpWidget(w.at(LiveProBuilt(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(LiveBuiltWords.add));
      expect(find.text(LiveBuiltWords.addNote), findsOneWidget);
      await _tap(t, find.text('Endocrinology: 14 days of glucose as one day'));
      expect(w.service.choices['S11'], isTrue);
      await t.tapAt(const Offset(20, 20));
      await _settle(t);
      expect(find.text(LiveBuiltWords.addedTitle), findsOneWidget);
      expect(find.text('14 days of glucose as one day'), findsOneWidget);
      expect(
        find.text('From a glucose monitor, your target range · switches on soon'),
        findsOneWidget,
        reason: 'a tool not on the live server yet says so',
      );
      expect(find.text('General medicine'), findsOneWidget, reason: 'her specialty’s pill is unchanged');
    });
  });

  testWidgets('TLL-03: kept while a person checks her; a specialty with no tools has the core', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(speciality: 'Paediatrics', approved: false);
      await t.pumpWidget(w.at(LiveProBuilt(sample: w.tools)));
      await _settle(t);
      expect(find.text('For paediatrics'), findsOneWidget);
      expect(find.text('Growth and vaccines'), findsOneWidget);
      expect(find.text(LiveBuiltWords.waiting), findsOneWidget);
      await _tap(t, find.text(LiveBuiltWords.backToReview));
      expect(w.opened, ['P4']);

      final core = _World(speciality: 'Sexual health');
      await t.pumpWidget(core.at(LiveProBuilt(sample: core.tools)));
      await _settle(t);
      expect(find.text(ToolWords.coreOnly), findsOneWidget);
      expect(find.text('Always on'), findsNWidgets(5));
    });
  });

  testWidgets('TLL-04: S7, past first; Remind sends her words once; the next one is too soon', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World();
      await t.pumpWidget(w.at(LiveReviews(sample: w.tools)));
      await _settle(t);
      expect(find.text('2 patients are past the review you set. 1 coming up this fortnight.'), findsOneWidget);
      expect(find.text(LiveReviewWords.past), findsOneWidget);
      expect(find.text('Kamla Devi, 67'), findsOneWidget);
      expect(find.text('You wrote “See again in 3 months” on 8 Sep'), findsOneWidget);
      expect(find.text('Due 7 Dec · 21 days past'), findsOneWidget);
      expect(find.text(LiveReviewWords.closed), findsOneWidget);
      expect(find.text('Booked for 30 Dec.'), findsOneWidget);
      // Arvind was reminded 13 days ago: it says so, and he can be reminded again
      expect(find.textContaining('You reminded Arvind'), findsOneWidget);
      await _tap(t, find.text(LiveReviewWords.remind));
      expect(find.text(LiveReviewWords.yourWords), findsOneWidget);
      expect(find.textContaining('Namaste Kamla, it’s time for the review I asked for on 8 Sep.'), findsOneWidget);
      await _tap(t, find.text(LiveReviewWords.send));
      expect(w.service.sent.single.$1, 'kamla');
      expect(w.service.sent.single.$2, startsWith('Namaste Kamla'));
      expect(find.text('Reminder sent to Kamla at 10:30 am'), findsOneWidget);
      expect(find.text(LiveReviewWords.rule), findsOneWidget);
    });
  });

  testWidgets('TLL-05: Offer a time puts one of her free tokens in her words; they book it themselves', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World();
      await t.pumpWidget(w.at(LiveReviews(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(LiveReviewWords.book));
      expect(find.text(LiveReviewWords.offerLine), findsOneWidget);
      expect(find.textContaining('Tomorrow at 11:10 am is free right now'), findsOneWidget);
      await _tap(t, find.text('Tomorrow, 11:25 am'));
      expect(find.textContaining('Tomorrow at 11:25 am is free right now'), findsOneWidget);
      await _tap(t, find.text(LiveReviewWords.send));
      expect(w.service.sent.single.$2, contains('Tomorrow at 11:25 am'));
      // nobody past: said in words
      final none = _World(none: true);
      await t.pumpWidget(none.at(LiveReviews(sample: none.tools)));
      await _settle(t);
      expect(find.text(LiveReviewWords.noneTitle), findsOneWidget);
      expect(find.text(LiveReviewWords.soon), findsOneWidget);
    });
  });

  testWidgets('TLL-06: P5’s Your tools opens S7 and S3; every page at 200% on a small phone, day and night', (t) async {
    await withClock(Clock.fixed(_now), () async {
      final w = _World();
      _tall(t);
      await t.pumpWidget(
        w.at(
          PlainPage(
            title: 'Today',
            children: [DayTools(sample: w.tools)],
          ),
        ),
      );
      await _settle(t);
      await _tap(t, find.text('Reviews you set, overdue'));
      await _tap(t, find.text(ToolWords.manage));
      expect(w.opened, ['S7', 'S3']);
      t.view.reset();
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      for (final mode in [PorcelainMode.day, PorcelainMode.night]) {
        for (final page in [LiveProBuilt(sample: w.tools), LiveReviews(sample: w.tools)]) {
          await t.pumpWidget(w.at(page, textScale: 2, mode: mode));
          await _settle(t);
          expect(t.takeException(), isNull);
        }
      }
    });
  });
}
