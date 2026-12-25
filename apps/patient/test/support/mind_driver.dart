import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/book/book.dart' show Department;
import 'package:apnedoctors/features/her/her.dart' show herClockProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/mind/mind.dart';
import 'package:apnedoctors/features/mind/mind_screens.dart';
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_home.dart';
import 'package:apnedoctors/features/space/space_home_screen.dart';

import 'harness.dart';
import 'her_driver.dart' show herDay;

/// Stands in for the server's side of ApneDoctors Mind (`supabase/migrations/20261205090000_mind_and_his_space.sql`).
class FakeMindService implements MindService {
  FakeMindService({this.teen = false, Map<DateTime, MindCheckin>? checkins, this.loads = true})
    : checkins = {...?checkins};
  bool teen;
  Map<DateTime, MindCheckin> checkins;
  bool loads;
  String? refuse;
  final calls = <String>[];

  @override
  Future<MindView?> view() async {
    calls.add('view');
    return loads ? MindView(today: herDay, teen: teen, checkins: {...checkins}) : null;
  }

  @override
  Future<String?> checkIn(Mood mood, Set<About> about) async {
    calls.add(
      'checkin ${mood.server} ${[for (final a in About.values)
        if (about.contains(a)) a.server].join(',')}',
    );
    if (refuse != null) return refuse;
    checkins[herDay] = MindCheckin(day: herDay, mood: mood, about: about);
    return null;
  }

  @override
  Future<String?> forget() async {
    calls.add('forget');
    if (refuse != null) return refuse;
    checkins = {};
    return null;
  }
}

/// Stands in for the server's side of his space.
class FakeSpaceHomeService implements SpaceHomeService {
  FakeSpaceHomeService({
    this.kind = SpaceKind.his,
    this.topics = const {},
    Map<DateTime, SpaceDay>? days,
    this.quit,
    this.loads = true,
  }) : days = {...?days};
  SpaceKind kind;
  Set<SpaceTopic> topics;
  Map<DateTime, SpaceDay> days;
  QuitPlan? quit;
  bool loads;
  String? refuse;
  final calls = <String>[];

  @override
  Future<SpaceHome?> home() async {
    calls.add('home');
    return loads ? SpaceHome(today: herDay, kind: kind, topics: topics, days: {...days}, quit: quit) : null;
  }

  @override
  Future<String?> logDay(DateTime day, {SleepWord? sleep, StressWord? stress, MovedWord? moved}) async {
    calls.add('day ${sleep?.server} ${stress?.server} ${moved?.server}');
    if (refuse != null) return refuse;
    days[day] = SpaceDay(day: day, sleep: sleep, stress: stress, moved: moved);
    return null;
  }

  @override
  Future<String?> setQuit(Set<QuitUse> uses, DateTime quitOn) async {
    final d = quitOn;
    calls.add(
      'quit ${[for (final u in QuitUse.values)
        if (uses.contains(u)) u.server].join(',')} '
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
    );
    if (refuse != null) return refuse;
    quit = QuitPlan(uses: uses, quitOn: quitOn);
    return null;
  }

  @override
  Future<String?> quitAgain() async {
    calls.add('again');
    if (refuse != null) return refuse;
    quit = QuitPlan(uses: quit!.uses, quitOn: herDay);
    return null;
  }

  @override
  Future<String?> clear() async {
    calls.add('clear');
    if (refuse != null) return refuse;
    days = {};
    quit = null;
    return null;
  }
}

typedef MindRun = ({
  FakeMindService mind,
  FakeSpaceHomeService space,
  MemoryJournalStore journal,
  List<Uri> opened,
  List<String> went,
});

/// Opens one screen of ApneDoctors Mind or his space, settled. [screen] builds it from a callback that records where it went.
Future<MindRun> pumpMindScreen(
  WidgetTester tester,
  Widget Function(void Function(String) went) screen, {
  FakeMindService? mind,
  FakeSpaceHomeService? space,
  MemoryJournalStore? journal,
  bool teen = false,
  Size size = const Size(390, 844),
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final m = mind ?? FakeMindService(teen: teen);
  final s = space ?? FakeSpaceHomeService();
  final j = journal ?? MemoryJournalStore();
  final opened = <Uri>[];
  final went = <String>[];
  final store = MemoryLaunchStore()
    ..openedBefore = true
    ..onboardingStep = 'done'
    ..savedBasics = jsonEncode({'first': 'Arjun', 'gender': 'man', 'teen': teen, 'space': 'his'});
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        screen(went.add),
        overrides: [
          mindServiceProvider.overrideWithValue(m),
          spaceHomeServiceProvider.overrideWithValue(s),
          journalStoreProvider.overrideWithValue(j),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          openerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        reducedMotion: true,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  return (mind: m, space: s, journal: j, opened: opened, went: went);
}

Widget mindScreen(MindPart part, void Function(String) went) => MindScreen(
  part: part,
  onBack: () => went('back'),
  onOpen: (p) => went('mind ${p.name}'),
  onFind: () => went('find mind'),
);

Widget spaceHomeScreen(void Function(String) went) => SpaceHomeScreen(
  onBack: () => went('back'),
  onQuit: () => went('quit'),
  onMind: (p) => went('mind ${p.name}'),
  onFind: (Department? d) => went('find ${d?.key ?? 'any'}'),
);

Widget quitScreen(void Function(String) went) =>
    QuitScreen(onBack: () => went('back'), onBreathe: () => went('mind breathe'));

/// Taps something on the page, scrolled into view, and lets it settle.
Future<void> mindTap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

DateTime ago(int d) => herDay.subtract(Duration(days: d));
