import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_screen.dart';

import 'harness.dart';

/// Stands in for the server's side of a space: answers [result] and remembers what was asked.
class FakeSpaceService implements SpaceService {
  FakeSpaceService({this.result = const SpaceSaved('health')});
  SpaceResult result;
  final opened = <(SpaceKind, HerStage?, List<SpaceTopic>)>[];
  int skipped = 0;

  @override
  Future<SpaceResult> open(SpaceKind kind, {HerStage? stage, List<SpaceTopic> topics = const []}) async {
    opened.add((kind, stage, topics));
    return result;
  }

  @override
  Future<SpaceResult> skip() async {
    skipped++;
    return result;
  }
}

/// Opens a space welcome on its own; the symbol has opened and the a sits in it.
Future<({MemoryLaunchStore store, FakeSpaceService service, List<String> done})> pumpSpace(
  WidgetTester tester, {
  SpaceKind kind = SpaceKind.her,
  bool teen = false,
  Size size = const Size(390, 844),
  FakeSpaceService? service,
  bool reduced = true,
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final store = MemoryLaunchStore();
  final s = service ?? FakeSpaceService();
  final done = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        SpaceScreen(kind: kind, teen: teen, firstName: teen ? 'Meera' : 'Priya', onDone: done.add),
        overrides: [spaceServiceProvider.overrideWithValue(s), launchStoreProvider.overrideWithValue(store)],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 2000));
  return (store: store, service: s, done: done);
}

Future<void> tapAndSettle(WidgetTester tester, Finder f, [Duration d = const Duration(milliseconds: 1200)]) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(d);
}

/// A space welcome with a name, for renders.
Widget spaceScreenFor(SpaceKind kind) => SpaceScreen(kind: kind, firstName: kind == SpaceKind.his ? 'Arjun' : 'Sam');
