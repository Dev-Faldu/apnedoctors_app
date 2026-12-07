// G7 your name, BM born, GN gender and G12 under 13, in Porcelain (boards SignName and SignBorn; 6a), in each state,
// at 360x640 and 390x844, text at 100% and 200% (GI-60). Reduced motion, so every frame is exact. Regenerate after an
// approved design change:
//   flutter test --update-goldens test/goldens/about_you_golden_test.dart

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/about_you/pz_about.dart';

import '../support/about_driver.dart';
import '../support/fonts.dart';
import '../support/harness.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

DateTime get _today => istToday(clock.now());

Future<void> _pump(WidgetTester tester, Size size, double scale, GlobalKey key, {BasicsDraft? draft}) =>
    pumpAboutYou(tester, size: size, textScale: scale, key: key, draft: draft);

Future<void> _named(WidgetTester tester, Size size, double scale, GlobalKey key, String name) async {
  await _pump(tester, size, scale, key);
  await tester.enterText(nameInput, name);
  await tester.pump();
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _tap(WidgetTester tester, String text) async {
  final f = find.text(text, skipOffstage: false);
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

const _born = BasicsDraft(step: 'birth', first: 'Priya', month: 3, year: 2005);

final Map<String, _Setup> _states = {
  // just arrived: the field waits, Today's greeting without a name
  'name_empty': (tester, size, scale, key) => _pump(tester, size, scale, key),
  // the board: Good morning, Priya
  'name': (tester, size, scale, key) => _named(tester, size, scale, key, 'Priya'),
  // G7: titles dropped, the first name used, Change offered
  'name_short': (tester, size, scale, key) => _named(tester, size, scale, key, 'Dr. Priya Sharma'),
  'name_change': (tester, size, scale, key) async {
    await _named(tester, size, scale, key, 'Priya Sharma');
    await _tap(tester, PzAboutCopy.change);
  },
  // G7: Mary or Mary Ann?
  'name_asks': (tester, size, scale, key) => _named(tester, size, scale, key, 'Mary Ann Joseph'),
  // G7-02
  'name_letters': (tester, size, scale, key) => _named(tester, size, scale, key, 'Priya2'),
  // G7-04: help, never an echo
  'name_help': (tester, size, scale, key) => _named(tester, size, scale, key, 'i want to die'),
  // the board: March 2005
  'birth': (tester, size, scale, key) => _pump(tester, size, scale, key, draft: _born),
  // GI-40
  'birth_this_year': (tester, size, scale, key) => _pump(
    tester,
    size,
    scale,
    key,
    draft: BasicsDraft(step: 'birth', first: 'Priya', month: 1, year: _today.year),
  ),
  // GI-42: asked before it's kept
  'confirm': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, draft: _born);
    await _tap(tester, PzAboutCopy.next);
    await tester.pump(const Duration(milliseconds: 400));
  },
  // BM-02
  'confirm_over_100': (tester, size, scale, key) async {
    await _pump(
      tester,
      size,
      scale,
      key,
      draft: BasicsDraft(step: 'birth', first: 'Ba', month: 1, year: _today.year - 104),
    );
    await _tap(tester, PzAboutCopy.next);
    await tester.pump(const Duration(milliseconds: 400));
  },
  // GI-46: only your age, for adults
  'age': (tester, size, scale, key) => _pump(
    tester,
    size,
    scale,
    key,
    draft: const BasicsDraft(step: 'age', first: 'Ba', ageOnly: true, age: 52),
  ),
  'gender': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, draft: _born);
    await _tap(tester, PzAboutCopy.next);
    await _tap(tester, PzAboutCopy.yes);
  },
  'gender_chosen': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, draft: _born);
    await _tap(tester, PzAboutCopy.next);
    await _tap(tester, PzAboutCopy.yes);
    await _tap(tester, Gender.woman.label);
  },
  // a beat of Saved on the capsule
  'saved': (tester, size, scale, key) async {
    await _pump(tester, size, scale, key, draft: _born);
    await _tap(tester, PzAboutCopy.next);
    await _tap(tester, PzAboutCopy.yes);
    await _tap(tester, Gender.woman.label);
    await tester.tap(find.text(PzAboutCopy.next, skipOffstage: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
  },
};

void main() {
  setUpAll(loadAppFonts);

  Future<void> shoot(WidgetTester tester, GlobalKey key, String file) async {
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await expectLater(find.byKey(key), matchesGoldenFile('about_you/$file.png'));
    // let the screen's timers run out before the test ends
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  for (final MapEntry(key: state, value: setUp) in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('About you golden $state ${_name(size, scale)}', (tester) async {
          debugDisableShadows = false;
          final key = GlobalKey();
          await setUp(tester, size, scale, key);
          await shoot(tester, key, '${state}_${_name(size, scale)}');
          debugDisableShadows = true;
        });
      }
    }
  }

  // G12: See you at 13, a full moment
  for (final size in _sizes) {
    for (final scale in _scales) {
      testWidgets('About you golden see_you_at_13 ${_name(size, scale)}', (tester) async {
        debugDisableShadows = false;
        final key = GlobalKey();
        setPhone(tester, size);
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: phone(
              const PorcelainScope(mode: PorcelainMode.day, child: PzSeeYouAt13()),
              reducedMotion: true,
              textScale: scale,
            ),
          ),
        );
        await tester.pump();
        await shoot(tester, key, 'see_you_at_13_${_name(size, scale)}');
        debugDisableShadows = true;
      });
    }
  }
}
