import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/space/space_screen.dart';

import 'harness.dart';

/// Stands in for the server's side of a space: answers [result] and remembers what was asked.
class FakeSpaceService implements SpaceService {
  FakeSpaceService({
    this.result = const SpaceSaved('health'),
    this.check = const GenderCheck(checked: true, woman: true),
    this.womanResult = WomanResult.woman,
  });
  SpaceResult result;

  /// What my_gender_check answers (null: couldn't check); confirmed women by default.
  GenderCheck? check;
  WomanResult womanResult;
  final confirms = <(int, String)>[];

  @override
  Future<GenderCheck?> genderCheck() async => check;

  @override
  Future<WomanResult> confirmWoman(Uint8List zip, String shareCode) async {
    confirms.add((zip.length, shareCode));
    if (womanResult == WomanResult.woman) check = const GenderCheck(checked: true, woman: true);
    return womanResult;
  }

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
        overrides: [
          spaceServiceProvider.overrideWithValue(s),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          kycPickerProvider.overrideWithValue(() async => (name: 'offlineaadhaar.zip', bytes: Uint8List(1200))),
        ],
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
