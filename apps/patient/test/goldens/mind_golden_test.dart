// ApneDoctors Mind and his space (MN, HM): every screen at 360x640 and 390x844, text at 100% and 200%. Reduced motion, so
// every frame is exact. Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens/mind_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/mind/mind.dart';
import 'package:apnedoctors/features/mind/mind_screens.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_home.dart';

import '../support/fonts.dart';
import '../support/mind_driver.dart';
import '../support/today_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

Future<void> _top(WidgetTester tester) async {
  tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
  await tester.pump();
}

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Map<DateTime, SpaceDay> _days() => {
  for (final (d, s, t, m) in [
    (1, SleepWord.rested, StressWord.some, MovedWord.walked),
    (2, SleepWord.okay, StressWord.calm, MovedWord.rest),
    (3, SleepWord.rough, StressWord.aLot, null),
    (5, SleepWord.rested, null, MovedWord.workout),
  ])
    ago(d): SpaceDay(day: ago(d), sleep: s, stress: t, moved: m),
};

final Map<String, _Setup> _states = {
  'today_his': (tester, size, scale, key) async {
    await pumpToday(tester, kind: SpaceKind.his, spaces: true, size: size, textScale: scale, key: key);
    await tester.ensureVisible(find.bySemanticsLabel('${MindCopy.tileTitle}. ${MindCopy.tileLine}'));
    await tester.pump();
  },
  'mind_home': (tester, size, scale, key) async {
    await pumpMindScreen(tester, (w) => mindScreen(MindPart.home, w), size: size, textScale: scale, key: key);
  },
  'mind_low': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.home, w),
      mind: FakeMindService(
        checkins: {
          ago(0): MindCheckin(day: ago(0), mood: Mood.low, about: {About.work, About.sleep}),
          ago(2): MindCheckin(day: ago(2), mood: Mood.good),
          ago(3): MindCheckin(day: ago(3), mood: Mood.okay),
        },
      ),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'mind_really_low_teen': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.home, w),
      mind: FakeMindService(
        teen: true,
        checkins: {ago(0): MindCheckin(day: ago(0), mood: Mood.reallyLow)},
      ),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'mind_heavy_week': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.home, w),
      mind: FakeMindService(
        checkins: {
          for (final (d, m) in [(1, Mood.low), (2, Mood.reallyLow), (4, Mood.low), (5, Mood.great)])
            ago(d): MindCheckin(day: ago(d), mood: m),
        },
      ),
      size: size,
      textScale: scale,
      key: key,
    );
    await tester.ensureVisible(find.text(MindCopy.heavyWeek(3)));
    await tester.pump();
  },
  'mind_breathe': (tester, size, scale, key) async {
    await pumpMindScreen(tester, (w) => mindScreen(MindPart.breathe, w), size: size, textScale: scale, key: key);
  },
  'mind_journal': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.journal, w),
      journal: MemoryJournalStore([
        JournalEntry(at: DateTime.utc(2026, 11, 29, 4), text: 'Exams next week. Scared but okay.'),
        JournalEntry(at: DateTime.utc(2026, 11, 26, 16), text: 'Long walk with Riya. Felt lighter after.'),
      ]),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'mind_journal_help': (tester, size, scale, key) async {
    await pumpMindScreen(tester, (w) => mindScreen(MindPart.journal, w), size: size, textScale: scale, key: key);
    await tester.enterText(find.byType(EditableText), 'some nights i want to die');
    await tester.pump();
    await mindTap(tester, find.text(MindCopy.journalSave));
    await _top(tester);
  },
  'mind_talk_teen': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      (w) => mindScreen(MindPart.talk, w),
      teen: true,
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'his_home': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      spaceHomeScreen,
      space: FakeSpaceHomeService(days: _days()),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'his_head_full': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      spaceHomeScreen,
      space: FakeSpaceHomeService(
        days: {
          ..._days(),
          ago(0): SpaceDay(day: ago(0), sleep: SleepWord.rough, stress: StressWord.aLot),
        },
        quit: QuitPlan(uses: {QuitUse.cigarettes}, quitOn: ago(12)),
      ),
      size: size,
      textScale: scale,
      key: key,
    );
    await tester.ensureVisible(find.text(SpaceHomeCopy.headFull));
    await tester.pump();
  },
  'your_home': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      spaceHomeScreen,
      space: FakeSpaceHomeService(kind: SpaceKind.your, topics: {SpaceTopic.mind, SpaceTopic.periods}, days: _days()),
      size: size,
      textScale: scale,
      key: key,
    );
    await tester.ensureVisible(find.text(SpaceHomeCopy.moreLabel));
    await tester.pump();
  },
  'his_clear': (tester, size, scale, key) async {
    await pumpMindScreen(tester, spaceHomeScreen, size: size, textScale: scale, key: key);
    await mindTap(tester, find.text(SpaceHomeCopy.clear));
  },
  'quit_ask': (tester, size, scale, key) async {
    await pumpMindScreen(tester, quitScreen, size: size, textScale: scale, key: key);
    await mindTap(tester, find.text('Cigarettes'));
    await _top(tester);
  },
  'quit_plan': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      quitScreen,
      space: FakeSpaceHomeService(
        quit: QuitPlan(uses: {QuitUse.cigarettes, QuitUse.chewing}, quitOn: ago(12)),
      ),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'quit_had_one': (tester, size, scale, key) async {
    await pumpMindScreen(
      tester,
      quitScreen,
      space: FakeSpaceHomeService(
        quit: QuitPlan(uses: {QuitUse.vape}, quitOn: ago(3)),
      ),
      size: size,
      textScale: scale,
      key: key,
    );
    await mindTap(tester, find.text(SpaceHomeCopy.hadOne));
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('mind ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('mind/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
