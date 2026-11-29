// You (docs/product/specs/you.md): the top (your profile card, your card), the middle (your rules, notifications,
// the assistant), the bottom (your data, account), when the account can't be reached, and Ask on Today with the
// assistant turned off; at 360x640 and 390x844, text 100% and 200% (YOU-13). Reduced motion, so every frame is exact.
//   flutter test --update-goldens test/goldens
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/features/you/you.dart';

import '../support/card_driver.dart' show fullCard;
import '../support/fonts.dart';
import '../support/returning_driver.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];
const _priya = Remembered(first: 'Priya', national: '9876543210');

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

MemoryLaunchStore _store({bool off = false}) => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'})
  ..emergencyCard = fullCard.encode()
  ..assistantOff = off;

final _data = YouData(
  lastName: 'Shah',
  since: DateTime.utc(2026, 11, 29, 6),
  careSince: DateTime.utc(2026, 11, 29, 6),
  improve: true,
  notify: const NotifyChoices(family: false),
  osAllowed: true,
);

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Future<void> _open(
  WidgetTester tester,
  Size size,
  double scale,
  GlobalKey key, {
  YouData? data,
  bool loaded = true,
}) async {
  await pumpFlow(
    tester,
    initial: Routes.today,
    store: _store(),
    remembered: _priya,
    you: FakeYouService(data: loaded ? (data ?? _data) : null),
    size: size,
    textScale: scale,
    key: key,
  );
  await play(tester, 2);
  await tester.tap(find.bySemanticsLabel(TodayCopy.you));
  await play(tester, 2);
}

Future<void> _scrollTo(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
}

final Map<String, _Setup> _states = {
  'top': (tester, size, scale, key) async => _open(tester, size, scale, key),
  'rules': (tester, size, scale, key) async {
    await _open(tester, size, scale, key);
    await _scrollTo(tester, find.text(YouCopy.rules.toUpperCase()));
  },
  'assistant': (tester, size, scale, key) async {
    await _open(tester, size, scale, key);
    await _scrollTo(tester, find.text(YouCopy.assistant.toUpperCase()));
  },
  'bottom': (tester, size, scale, key) async {
    await _open(tester, size, scale, key);
    await _scrollTo(tester, find.text(YouCopy.emergency));
  },
  'not_loaded': (tester, size, scale, key) async {
    await _open(tester, size, scale, key, loaded: false);
    await _scrollTo(tester, find.text(YouCopy.rules.toUpperCase()));
  },
  'assistant_off': (tester, size, scale, key) async {
    await pumpFlow(
      tester,
      initial: Routes.today,
      store: _store(off: true),
      remembered: _priya,
      size: size,
      textScale: scale,
      key: key,
    );
    await play(tester, 2);
    await tester.tap(find.bySemanticsLabel('Ask ApneDoctors'));
    await play(tester, 1);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('you ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('you/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
