import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/notify/notify_screen.dart';

import 'harness.dart';

/// Stands in for the server's side: answers [result] and remembers every save.
class FakeNotifyService implements NotifyService {
  FakeNotifyService({this.result = const NotifySaved('done')});
  NotifyResult result;
  final saved = <(NotifyChoices, bool)>[];

  @override
  Future<NotifyResult> save(NotifyChoices c, {required bool osAllowed}) async {
    saved.add((c, osAllowed));
    return result;
  }
}

/// Opens notifications on its own, at 9:41 pm in India on 29 November 2026.
Future<({MemoryLaunchStore store, FakeNotifyService service, List<String> done, List<int> asked})> pumpNotify(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeNotifyService? service,
  bool phoneSaysYes = true,
  bool reduced = true,
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final store = MemoryLaunchStore();
  final s = service ?? FakeNotifyService();
  final done = <String>[];
  final asked = <int>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        NotifyScreen(firstName: 'Priya', onDone: done.add),
        overrides: [
          notifyServiceProvider.overrideWithValue(s),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          notifyClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 16, 11)),
          notifyAskerProvider.overrideWithValue(() async {
            asked.add(1);
            return phoneSaysYes;
          }),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 1200));
  return (store: store, service: s, done: done, asked: asked);
}

Future<void> tapNotify(WidgetTester tester, Finder f, [Duration d = const Duration(milliseconds: 900)]) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(d);
}
