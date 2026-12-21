import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';

import 'harness.dart';

/// Stands in for `public.set_basics`: counts the age the way the server does and answers like it. With [next] set,
/// every save answers with that instead; with [hold], saves wait until the test completes [pending].
class FakeSaver implements BasicsSaver {
  FakeSaver({this.next, this.hold = false});
  SaveResult? next;
  bool hold;
  final saved = <Basics>[];
  int signOuts = 0;
  Completer<SaveResult>? pending;

  @override
  Future<SaveResult> save(Basics basics) {
    saved.add(basics);
    if (hold) {
      pending = Completer<SaveResult>();
      return pending!.future;
    }
    final n = next;
    if (n != null) return Future.value(n);
    final years = ageFrom(basics.birth, istToday(clock.now()));
    if (years < AgeRules.minimum) return Future.value(const TooYoung());
    if (basics.firstName == null) return Future.value(const SaveRefused(Refusal.nameNeeded));
    final teen = years < 18;
    return Future.value(Saved(nextStep: teen ? 'parent' : 'data_consent', teen: teen));
  }

  @override
  Future<void> signOut() async => signOuts++;
}

/// Opens About you on its own, as if the code was just verified.
Future<({MemoryLaunchStore store, FakeSaver saver, List<String> calls, List<(Saved, AboutHandOff)> done})> pumpAboutYou(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeSaver? saver,
  bool reduced = true,
  double textScale = 1,
  BasicsDraft? draft,
  Key? key,
  MemoryLaunchStore? store,
}) async {
  setPhone(tester, size);
  final st = store ?? MemoryLaunchStore();
  final s = saver ?? FakeSaver();
  final calls = <String>[];
  final done = <(Saved, AboutHandOff)>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        // the app's routes give About you a Navigator, for the sheet that asks and Show a grown-up
        Navigator(
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => PorcelainScope(
              mode: PorcelainMode.day,
              child: PzAboutScreen(draft: draft, onDone: (saved, handOff) => done.add((saved, handOff))),
            ),
          ),
        ),
        overrides: [
          basicsSaverProvider.overrideWithValue(s),
          launchStoreProvider.overrideWithValue(st),
          porcelainHomeProvider.overrideWithValue(false),
          diallerProvider.overrideWithValue((n) async => calls.add(n)),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  return (store: st, saver: s, calls: calls, done: done);
}

Finder get nameInput => find.descendant(of: find.byType(PzAboutScreen), matching: find.byType(EditableText)).first;

/// Taps Next and lets the step change settle.
Future<void> tapNext(WidgetTester tester) async {
  await tester.tap(find.text(PzAboutCopy.next));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

/// Taps Next on the born step and Yes on the sheet that asks.
Future<void> confirmBirth(WidgetTester tester) async {
  await tapNext(tester);
  await tester.tap(find.text(PzAboutCopy.yes));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}
