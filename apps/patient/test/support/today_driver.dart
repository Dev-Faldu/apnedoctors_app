import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/book/book.dart' show bookServiceProvider, locationSourceProvider;
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/space/space.dart' show SpaceKind;
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/today/today_screen.dart';

import 'book_driver.dart' show FakeBookService, FakeLocation;
import 'card_driver.dart' show fullCard;
import 'harness.dart';
import 'her_driver.dart';

/// Stands in for the assistant: answers [answer] (or each in turn from [answers]) and remembers what it was sent.
class FakeAskService implements AskService {
  FakeAskService({
    this.answer = const AskReply('That sounds rough. How long has it been? A general physician can help.'),
  });
  AskAnswer answer;
  final sent = <List<AskTurn>>[];

  @override
  Future<AskAnswer> chat(List<AskTurn> turns) async {
    sent.add(turns);
    return answer;
  }

  @override
  Future<AskAnswer> act(List<AskTurn> turns) async {
    sent.add(turns);
    return answer;
  }
}

/// The UTC moment that is [hour]:[minute] in India on 29 November 2026.
DateTime indiaAt(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 11, 29, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

/// Opens Today on its own, settled.
Future<({FakeAskService ask, List<String> went, List<Uri> dialled})> pumpToday(
  WidgetTester tester, {
  SpaceKind kind = SpaceKind.her,
  String name = 'Priya',
  int hour = 20,
  EmergencyCard? card = fullCard,
  FakeHerService? her,
  FakeAskService? ask,
  bool doors = false,
  Size size = const Size(390, 844),
  bool reduced = true,
  double textScale = 1,
  Key? key,
  bool spaces = false,
}) async {
  setPhone(tester, size);
  final went = <String>[];
  final dialled = <Uri>[];
  final a = ask ?? FakeAskService();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        TodayScreen(
          kind: kind,
          firstName: name,
          doors: doors,
          onOpenHer: () => went.add('her'),
          onOpenSpace: spaces ? () => went.add('space') : null,
          onOpenMind: spaces ? () => went.add('mind') : null,
          onOpenCard: () => went.add('card'),
          onMakeCard: () => went.add('make card'),
        ),
        overrides: [
          askServiceProvider.overrideWithValue(a),
          todayClockProvider.overrideWithValue(() => indiaAt(hour, 30)),
          launchStoreProvider.overrideWithValue(MemoryLaunchStore()..emergencyCard = card?.encode()),
          porcelainHomeProvider.overrideWithValue(false),
          herServiceProvider.overrideWithValue(her ?? herWithCycles()),
          bookServiceProvider.overrideWithValue(FakeBookService()),
          locationSourceProvider.overrideWithValue(FakeLocation()),
          openerProvider.overrideWithValue((uri) async {
            dialled.add(uri);
            return true;
          }),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 2400));
  return (ask: a, went: went, dialled: dialled);
}

Future<void> tapToday(WidgetTester tester, Finder f, [Duration d = const Duration(milliseconds: 900)]) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(d);
}
