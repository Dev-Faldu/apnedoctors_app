// S8 on the account (GRL-01 … GRL-07): a child's growth with each z-score on the WHO table it names; the first visit
// asks for the date of birth before anything is worked out; a measurement added (a length says how it was taken); a
// mistake struck from the entry's own sheet, its reason kept; a dose recorded as on the card, and the card asked for
// once; a child's page lists her tools that are on, and S8 opens for that child; opened without one, it says where.
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/growth.dart';
import 'package:apnedoctors/features/pro/iap_2023.dart';
import 'package:apnedoctors/features/pro/tools.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/pro/pro15_tools.dart';

import '../support/harness.dart';

final _now = DateTime.utc(2026, 12, 28, 5); // 10:30 am in India

class _World {
  _World(this.service) {
    tools = LiveTools(() => service)
      ..patientKey = 'myra'
      ..patientName = 'Myra Joshi';
  }

  final MemoryToolsService service;
  late final LiveTools tools;
  final opened = <String>[];

  Widget at(Widget page, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Neha', full: 'Neha Patel', born: 'May 1986', phone: '+91 98••• ••331', gender: 'woman'),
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
  t.view.physicalSize = const Size(390, 3200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('GRL-01: each measurement with its z-score on the table it names, every kind', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.growth());
      await t.pumpWidget(w.at(LiveGrowth(sample: w.tools)));
      await _settle(t);
      expect(find.text('Myra Joshi · 1 year 6 months · girls’ chart'), findsOneWidget);
      expect(find.text('9.8\u00A0kg'), findsOneWidget);
      expect(find.text('z\u00A0−0.4'), findsOneWidget);
      expect(find.text('WHO Child Growth Standards (2006), girls, weight for age, 0–5 years'), findsOneWidget);
      expect(find.text(GrowthWords.formula), findsOneWidget);
      await _tap(t, find.text(GrowthWords.length));
      expect(find.text('79\u00A0cm'), findsOneWidget);
      expect(find.text('WHO Child Growth Standards (2006), girls, length for age, 0–2 years'), findsOneWidget);
      await _tap(t, find.text(GrowthWords.head));
      expect(find.text('45.6\u00A0cm'), findsOneWidget);
      expect(find.textContaining('head circumference for age'), findsOneWidget);
      expect(find.text(GrowthWords.iapTitle), findsOneWidget, reason: 'her timetable, from its source');
      expect(find.text('From 18-19 mo'), findsOneWidget);
      expect(find.textContaining('Hepatitis A-2, Varicella-2'), findsOneWidget);
      expect(find.text('From 4-6 y'), findsOneWidget, reason: 'the next row');
      expect(find.text(GrowthWords.iapNot), findsOneWidget);
      expect(find.text(iap2023Source), findsOneWidget);
      expect(find.text('Pentavalent, dose 3'), findsOneWidget);
      for (final w in ['underweight', 'normal', 'stunted', 'healthy']) {
        expect(find.textContaining(w), findsNothing, reason: 'nothing says what a number means');
      }
    });
  });

  testWidgets('GRL-02: a first visit asks for the date of birth before anything is worked out', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.growth(first: true));
      await t.pumpWidget(w.at(LiveGrowth(sample: w.tools)));
      await _settle(t);
      expect(find.text(GrowthWords.setBornLine), findsOneWidget);
      expect(find.text(GrowthWords.measure), findsNothing, reason: 'nothing to set a measurement against yet');
      await _tap(t, find.text(GrowthWords.setBorn).last);
      await _tap(t, find.text(GrowthWords.save));
      expect(find.text(GrowthWords.born), findsOneWidget, reason: 'Save waits for the chart');
      await _tap(t, find.text(GrowthWords.girls));
      await _tap(t, find.text(GrowthWords.save));
      final kept = (await w.service.entries('myra', 'S8')).value!.single;
      expect(kept.kind, 'child');
      expect(kept.data, {'born_on': '2026-12-28', 'chart': 'girls'});
      expect(find.text('Myra Joshi · born today · girls’ chart'), findsOneWidget);
      expect(find.text(GrowthWords.measure), findsOneWidget);
    });
  });

  testWidgets('GRL-03: a measurement added; a length says whether lying or standing', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.growth(one: true));
      await t.pumpWidget(w.at(LiveGrowth(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text(GrowthWords.measure));
      await _tap(t, find.text(GrowthWords.save));
      expect(find.text(GrowthWords.atLeastOne), findsOneWidget);
      await t.enterText(find.byType(EditableText).at(0), '10.1');
      await t.enterText(find.byType(EditableText).at(1), '80.5');
      await _tap(t, find.text(GrowthWords.save));
      expect(find.text(GrowthWords.howTaken), findsOneWidget);
      await _tap(t, find.text(GrowthWords.standing));
      await _tap(t, find.text(GrowthWords.save));
      final kept = (await w.service.entries('myra', 'S8')).value!.where((e) => e.data['weight_kg'] == 10.1);
      expect(kept.single.data, {'weight_kg': 10.1, 'length_cm': 80.5, 'how': 'standing'}, reason: 'as she typed it');
      expect(find.text('10.1\u00A0kg'), findsOneWidget);
      await _tap(t, find.text(GrowthWords.length));
      expect(find.text(GrowthWords.addedLying), findsOneWidget, reason: 'WHO’s 0.7 cm, said');
    });
  });

  testWidgets('GRL-04: a mistake struck from the entry’s own sheet, its reason kept', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.growth(one: true));
      await t.pumpWidget(w.at(LiveGrowth(sample: w.tools)));
      await _settle(t);
      await _tap(t, find.text('28 Dec 2026'));
      expect(find.textContaining('length for age, 0–2 years'), findsWidgets, reason: 'the entry in full first');
      await _tap(t, find.text(GrowthWords.notRight));
      await t.enterText(find.byType(EditableText).first, 'Wrong child');
      await t.pump();
      await _tap(t, find.text(GrowthWords.strikeIt));
      expect(find.text(GrowthWords.struck), findsOneWidget);
      expect(find.textContaining('Wrong child'), findsOneWidget);
      expect(find.text(GrowthWords.none), findsOneWidget, reason: 'struck, and out of every measurement');
    });
  });

  testWidgets('GRL-05: a dose as on the card; the card asked for once', (t) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.growth(one: true));
      await t.pumpWidget(w.at(LiveGrowth(sample: w.tools)));
      await _settle(t);
      expect(find.text(GrowthWords.noDoses), findsOneWidget);
      await _tap(t, find.text(GrowthWords.askCard));
      expect(find.textContaining('please bring Myra’s vaccination card'), findsOneWidget);
      await _tap(t, find.text(GrowthWords.send));
      expect(w.service.sent.single.$2, contains('Myra’s vaccination card'));
      expect(find.text(GrowthWords.asked('Today, 10:30 am')), findsOneWidget);
      expect(find.text(GrowthWords.askCard), findsNothing, reason: 'asked once');
      await _tap(t, find.text(GrowthWords.recordDose));
      await _tap(t, find.text(GrowthWords.save));
      expect(find.text(GrowthWords.nameShort), findsOneWidget);
      await t.enterText(find.byType(EditableText).first, 'MR, dose 2');
      await _tap(t, find.text(GrowthWords.save));
      expect(find.text('MR, dose 2'), findsOneWidget);
      expect(find.text('28 Dec 2026 · from their card'), findsOneWidget);
    });
  });

  testWidgets('GRL-06: a child’s page lists her tools that are on; S8 opens for that child; none without one', (
    t,
  ) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService(speciality: 'Paediatrics'));
      await t.pumpWidget(
        w.at(
          PlainPage(
            title: 'Aarav Joshi',
            children: [PatientTools(patientKey: 'aarav', name: 'Aarav Joshi', sample: w.tools)],
          ),
        ),
      );
      await _settle(t);
      await _tap(t, find.text('Growth and vaccines'));
      expect(w.opened, ['S8']);
      expect((w.tools.patientKey, w.tools.patientName), ('aarav', 'Aarav Joshi'));

      final gp = _World(MemoryToolsService());
      await t.pumpWidget(
        gp.at(
          PlainPage(
            title: 'Aarav Joshi',
            children: [PatientTools(patientKey: 'aarav', name: 'Aarav Joshi', sample: gp.tools)],
          ),
        ),
      );
      await _settle(t);
      expect(find.text('Growth and vaccines'), findsNothing, reason: 'off for a general physician');

      final none = _World(MemoryToolsService(speciality: 'Paediatrics'));
      none.tools.patientKey = null;
      await t.pumpWidget(none.at(LiveGrowth(sample: none.tools)));
      await _settle(t);
      await _tap(t, find.text(GrowthWords.openPatients));
      expect(none.opened, ['PLIST']);
    });
  });

  testWidgets('GRL-07: the timetable she follows, kept on the server; the national one says soon; the whole of IAP’s', (
    t,
  ) async {
    _tall(t);
    await withClock(Clock.fixed(_now), () async {
      final w = _World(MemoryToolsService.growth()..prefs.clear());
      await t.pumpWidget(w.at(LiveGrowth(sample: w.tools)));
      await _settle(t);
      expect(find.text(GrowthWords.schedulePick), findsOneWidget, reason: 'asked, never assumed');
      await _tap(t, find.text(GrowthWords.uipChip));
      expect(w.service.prefs['S8'], {'schedule': 'uip'});
      expect(find.text(GrowthWords.uipSoon), findsOneWidget, reason: 'nothing typed from memory');
      expect(find.text(GrowthWords.iapTitle), findsNothing);
      await _tap(t, find.text(GrowthWords.timetable));
      expect(w.service.prefs['S8'], {'schedule': 'iap2023'});
      expect(find.text(GrowthWords.iapTitle), findsOneWidget);
      await _tap(t, find.text(GrowthWords.iapAll));
      for (final r in iap2023) {
        expect(find.text(GrowthWords.iapAge(r.age)), findsWidgets, reason: r.age);
      }
      expect(find.textContaining('Begins 28 Jun 2041'), findsOneWidget, reason: 'Td at 16 years, for her');
    });
  });
}
