import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/consent_screen.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';

import 'harness.dart';

/// Stands in for `public.agree_to_care`. With [next] set, every call answers with that; with [hold], calls wait until
/// the test completes [pending].
class FakeConsentSaver implements ConsentSaver {
  FakeConsentSaver({this.next, this.hold = false});
  ConsentResult? next;
  bool hold;
  final calls = <({String version, bool improve, bool research})>[];
  Completer<ConsentResult>? pending;

  @override
  Future<ConsentResult> agree({required String noticeVersion, required bool improve, required bool research}) {
    calls.add((version: noticeVersion, improve: improve, research: research));
    if (hold) {
      pending = Completer<ConsentResult>();
      return pending!.future;
    }
    // what the live server answers after your rules since the setup order changed (2026-11-29): your space
    return Future.value(next ?? const Agreed('space'));
  }
}

/// Opens Your health, your rules on its own.
Future<({MemoryLaunchStore store, FakeConsentSaver saver, List<String> done, List<String> events})> pumpConsent(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeConsentSaver? saver,
  bool reduced = true,
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final store = MemoryLaunchStore();
  final s = saver ?? FakeConsentSaver();
  final done = <String>[];
  final events = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        ConsentScreen(
          onDone: done.add,
          onNeedsParent: () => events.add('parent'),
          onReadNotice: () => events.add('notice'),
        ),
        overrides: [consentSaverProvider.overrideWithValue(s), launchStoreProvider.overrideWithValue(store)],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  return (store: store, saver: s, done: done, events: events);
}

/// Taps something and lets it settle.
Future<void> tapAndSettle(WidgetTester tester, Finder f, {Duration settle = const Duration(milliseconds: 700)}) async {
  await tester.tap(f);
  await tester.pump();
  await tester.pump(settle);
}
