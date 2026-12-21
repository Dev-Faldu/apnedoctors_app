import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_deep.dart';
import 'package:apnedoctors/features/her/her_deep_screens.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/pad/plan_screens.dart' show textSharerProvider;
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/reminders/reminders.dart';
import 'package:apnedoctors/features/space/space.dart' show HerStage;

import 'harness.dart';
import 'her_driver.dart';

/// Stands in for the server's side of her space in depth: keeps her logs and dates as the real functions would
/// (`supabase/migrations/20261204090000_her_space_deep.sql`), refuses an adult part for a teen, and remembers every call.
class FakeHerDeepService implements HerDeepService {
  FakeHerDeepService({
    this.stage = HerStage.periods,
    this.teen = false,
    Map<DateTime, HerLog>? logs,
    this.life = const HerLife(),
    this.loads = true,
  }) : logs = {...?logs};

  HerStage? stage;
  bool teen;
  Map<DateTime, HerLog> logs;
  HerLife life;
  bool loads;

  /// When set, every change is refused with this word.
  String? refuse;
  final calls = <String>[];

  HerLog _log(DateTime day) => logs[day] ?? HerLog(day: day);

  String? _check({bool adult = false}) => refuse ?? (adult && teen ? 'not_for_age' : null);

  @override
  Future<HerMore?> more() async {
    calls.add('more');
    return loads ? HerMore(today: herDay, stage: stage, teen: teen, logs: {...logs}, life: life) : null;
  }

  @override
  Future<String?> logBody(DateTime day, {HerFlow? flow, Pain? pain, Product? product, TestResult? test}) async {
    calls.add('body ${dayWord(day)} ${flow?.server} ${pain?.server} ${product?.server} ${test?.server}');
    final no = _check(adult: test != null);
    if (no != null) return no;
    final was = _log(day);
    logs[day] = HerLog(
      day: day,
      flow: flow,
      pain: pain,
      product: product,
      cupAt: product == Product.cup ? (was.product == Product.cup ? was.cupAt : DateTime.utc(2026, 11, 29, 6)) : null,
      test: test,
      change: was.change,
      afterMood: was.afterMood,
    );
    return null;
  }

  @override
  Future<String?> logChange(DateTime day, Map<Change, int> levels) async {
    calls.add('change ${dayWord(day)} ${[for (final c in Change.values) levels[c]].join(',')}');
    final no = _check(adult: true);
    if (no != null) return no;
    final was = _log(day);
    logs[day] = HerLog(
      day: day,
      flow: was.flow,
      pain: was.pain,
      product: was.product,
      cupAt: was.cupAt,
      test: was.test,
      change: {...levels},
      afterMood: was.afterMood,
    );
    return null;
  }

  @override
  Future<String?> afterMood(AfterMood mood) async {
    calls.add('after ${mood.server}');
    final no = _check(adult: true);
    if (no != null) return no;
    final was = _log(herDay);
    logs[herDay] = HerLog(day: herDay, flow: was.flow, pain: was.pain, product: was.product, afterMood: mood);
    return null;
  }

  @override
  Future<String?> setLife({DateTime? dueOn, DateTime? bornOn}) async {
    calls.add('life ${dueOn == null ? '-' : dayWord(dueOn)} ${bornOn == null ? '-' : dayWord(bornOn)}');
    final no = _check(adult: true);
    if (no != null) return no;
    life = HerLife(dueOn: dueOn, bornOn: bornOn, lossOn: dueOn != null ? null : life.lossOn);
    return null;
  }

  @override
  Future<String?> lostPregnancy() async {
    calls.add('lost');
    final no = _check(adult: true);
    if (no != null) return no;
    life = HerLife(bornOn: life.bornOn, lossOn: herDay);
    stage = HerStage.justCare;
    return null;
  }

  @override
  Future<String?> clearAll() async {
    calls.add('clear');
    if (refuse != null) return refuse;
    logs = {};
    life = const HerLife();
    return null;
  }

  @override
  Future<String?> setStage(HerStage s) async {
    calls.add('stage ${s.server}');
    if (refuse != null) return refuse;
    stage = s;
    return null;
  }
}

/// Counts reminder syncs instead of reading the server.
class CountingSync extends ReminderSync {
  CountingSync(super.ref);
  int syncs = 0;

  @override
  Future<void> sync() async => syncs++;
}

typedef HerDeepRun = ({
  FakeHerDeepService service,
  FakeHerService her,
  MemoryLaunchStore store,
  List<Uri> opened,
  List<String> shared,
  List<HerPart> parts,
  List<HerPart> switched,
  int Function() finds,
  int Function() syncs,
});

/// Opens one part of her space in depth on its own, settled.
Future<HerDeepRun> pumpHerDeep(
  WidgetTester tester,
  HerPart part, {
  FakeHerDeepService? service,
  FakeHerService? her,
  bool teen = false,
  Size size = const Size(390, 844),
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final s = service ?? FakeHerDeepService(teen: teen);
  final h = her ?? FakeHerService(teen: teen);
  final store = MemoryLaunchStore()
    ..openedBefore = true
    ..onboardingStep = 'done'
    ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': teen, 'space': 'her'});
  final opened = <Uri>[];
  final shared = <String>[];
  final parts = <HerPart>[];
  final switched = <HerPart>[];
  var finds = 0;
  CountingSync? sync;
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        HerDeepScreen(part: part, onBack: () {}, onOpen: parts.add, onSwitch: switched.add, onFindWomen: () => finds++),
        overrides: [
          herDeepServiceProvider.overrideWithValue(s),
          herServiceProvider.overrideWithValue(h),
          herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          reminderSyncProvider.overrideWith((ref) => sync = CountingSync(ref)),
          openerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
          textSharerProvider.overrideWithValue((text) async {
            shared.add(text);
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
  return (
    service: s,
    her: h,
    store: store,
    opened: opened,
    shared: shared,
    parts: parts,
    switched: switched,
    finds: () => finds,
    syncs: () => sync?.syncs ?? 0,
  );
}

/// Taps something on the page, scrolled into view, and lets it settle.
Future<void> herTap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}
