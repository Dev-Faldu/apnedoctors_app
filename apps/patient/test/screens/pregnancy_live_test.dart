// S9 on the account (PGL-01 … PGL-07): Sneha's line at 26 weeks 3 days from the due date, a stop past its weeks first
// with what was already sent; Remind in her words, once in three days; Offer a time with her own free token; a stop
// added (a word that could tell the baby's sex refused), marked done with what was filed, the mark struck with her
// reason; a line not dated yet asks for the dating first (Naegele's rule from the last period); the line closed, asked
// first; a patient's page lists S9 for an OB-GYN and opens it for them.
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/growth.dart';
import 'package:apnedoctors/features/pro/pregnancy.dart';
import 'package:apnedoctors/features/pro/tools.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/pro/pro15_tools.dart';

import '../support/harness.dart';

final _now = DateTime.utc(2026, 12, 28, 5); // 10:30 am in India

class _World {
  _World(this.service) {
    tools = LiveTools(() => service)
      ..patientKey = 'sneha'
      ..patientName = 'Sneha Desai';
  }

  final MemoryToolsService service;
  late final LiveTools tools;
  final opened = <String>[];

  Widget at(Widget page) => phone(
    LiveWorld(
      me: LiveMe(first: 'Farah', full: 'Farah Khan', born: 'Mar 1984', phone: '+91 98••• ••402', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      child: PorcelainScope(
        mode: PorcelainMode.day,
        child: Navigator(
          key: UniqueKey(),
          onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (context, _, _) => page),
        ),
      ),
    ),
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
  t.view.physicalSize = const Size(390, 3400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('PGL-01: the weeks from her due date, every stop at its week, a stop past its weeks first', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.pregnancy());
      await t.pumpWidget(w.at(LivePregnancy(sample: w.tools)));
      await _settle(t);
      expect(find.text('26 weeks 3 days today'), findsOneWidget);
      expect(find.text('Dated by a scan on 21 Aug 2026 · due 2 Apr 2027'), findsWidgets);
      expect(find.text(PregnancyWords.formula), findsOneWidget, reason: 'the formula named');
      expect(find.text(PregnancyWords.passedTitle), findsOneWidget);
      expect(find.text('Week 24 ended 17 Dec.'), findsOneWidget);
      expect(find.text('You wrote to Sneha on 24 Dec.'), findsOneWidget, reason: 'what was already done');
      expect(find.text('Ended 17 Dec · not marked done'), findsOneWidget);
      expect(find.text('Weeks 24–28 · Glucose test'), findsOneWidget);
      expect(find.text('Now, to 14 Jan'), findsOneWidget);
      expect(find.text('Done 21 Aug 2026 · Due date set from it'), findsOneWidget, reason: 'as filed');
      expect(find.text(PregnancyWords.law), findsOneWidget);
      for (final word in ['Missed', 'missed', 'overdue', 'abnormal', 'Boy', 'Girl']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });
  });

  testWidgets('PGL-02: Remind sends her words to Sneha’s conversation, then waits three days', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.pregnancy());
      await t.pumpWidget(w.at(LivePregnancy(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(PregnancyWords.remind));
      await _tap(t, find.text(GrowthWords.send));
      expect(w.service.sent, [
        (
          'sneha',
          'Namaste Sneha, the visit at week 24 on your plan hasn’t happened yet, as far as I know. Please book a time '
              'with me in the app. Dr Khan',
        ),
      ]);
      expect(find.text('Reminder sent to Sneha at 10:30 am'), findsOneWidget);

      await t.pumpWidget(w.at(LivePregnancy(key: UniqueKey(), sample: w.tools)));
      await _settle(t);
      expect(find.text(PregnancyWords.remind), findsNothing, reason: 'once in three days');
      expect(find.text('One note in three days: you can write again from 31 Dec.'), findsOneWidget);
    });
  });

  testWidgets('PGL-03: Offer a time puts one of her own free tokens in her words; nothing is held', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.pregnancy());
      await t.pumpWidget(w.at(LivePregnancy(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(PregnancyWords.offer));
      expect(find.text(LiveReviewWords.offerLine), findsOneWidget);
      await _tap(t, find.text(GrowthWords.send));
      expect(w.service.sent.single.$2, contains('11:10 am is free, or pick any time in the app.'));
    });
  });

  testWidgets('PGL-04: a stop added (a word that could tell the sex refused), marked done, the mark struck', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.pregnancy());
      await t.pumpWidget(w.at(LivePregnancy(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(PregnancyWords.addStop));
      await _tap(t, find.text('A scan'));
      await _tap(t, find.text(PregnancyWords.window));
      await t.enterText(find.byType(EditableText).last, 'Boy or girl scan');
      await _tap(t, find.text(PregnancyWords.save));
      expect(find.text(PregnancyWords.sexRefused), findsOneWidget, reason: 'PCPNDT, before anything is sent');
      await t.enterText(find.byType(EditableText).last, 'Cervical length scan');
      await _tap(t, find.text(PregnancyWords.save));
      expect(find.text('Weeks 27–28 · Cervical length scan'), findsOneWidget);

      await _tap(t, find.text('Weeks 24–28 · Glucose test'));
      await _tap(t, find.text(PregnancyWords.markDone));
      await t.enterText(find.byType(EditableText).last, 'Report filed by CIMS lab');
      await _tap(t, find.text(PregnancyWords.save));
      expect(find.text('Done 28 Dec 2026 · Report filed by CIMS lab'), findsOneWidget);

      await _tap(t, find.text('Weeks 24–28 · Glucose test'));
      await _tap(t, find.text(PregnancyWords.doneWrong));
      await t.enterText(find.byType(EditableText).last, 'Another patient’s report');
      await _tap(t, find.text(GrowthWords.strikeIt));
      expect(find.text('Now, to 14 Jan'), findsOneWidget, reason: 'struck, the stop stands again');
      final struck = (await w.service.entries('sneha', 'S9')).value!.where((e) => e.struck);
      expect(struck.single.struckReason, 'Another patient’s report', reason: 'kept with her reason');
    });
  });

  testWidgets('PGL-05: a line not dated yet asks for it first; from the last period, Naegele’s due date', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.pregnancy(first: true));
      await t.pumpWidget(w.at(LivePregnancy(sample: w.tools)));
      await _settle(t);
      expect(find.text(PregnancyWords.setTitle), findsOneWidget);
      expect(find.textContaining('weeks today'), findsNothing, reason: 'nothing worked out before the dating');
      await _tap(t, find.text(PregnancyWords.addDating));
      await _tap(t, find.text(PregnancyWords.byLmp));
      expect(find.text(PregnancyWords.dueByRule(DateTime.utc(2027, 8, 9))), findsOneWidget);
      await _tap(t, find.text(PregnancyWords.save));
      expect(find.text('8 weeks today'), findsOneWidget);
      expect(find.text(PregnancyWords.byRule), findsOneWidget);
    });
  });

  testWidgets('PGL-06: the line closed, asked first, no reason asked; a new line can start', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.pregnancy());
      await t.pumpWidget(w.at(LivePregnancy(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(PregnancyWords.close));
      expect(find.text(PregnancyWords.closeLine), findsOneWidget);
      await _tap(t, find.text(PregnancyWords.closeIt));
      expect(find.text('This line was closed on 28 Dec 2026.'), findsOneWidget);
      expect(find.text(PregnancyWords.newLine), findsOneWidget);
      expect(find.textContaining('weeks today'), findsNothing);
    });
  });

  testWidgets('PGL-07: an OB-GYN’s patient page lists the pregnancy line and opens it for them', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService(speciality: 'Obstetrics and Gynaecology'));
      await t.pumpWidget(
        w.at(
          PlainPage(
            title: 'Riya Shah',
            children: [PatientTools(patientKey: 'riya', name: 'Riya Shah', sample: w.tools)],
          ),
        ),
      );
      await _settle(t);
      await _tap(t, find.text(toolInfo('S9')!.name));
      expect(w.opened, ['S9']);
      expect((w.tools.patientKey, w.tools.patientName), ('riya', 'Riya Shah'));
    });
  });
}
