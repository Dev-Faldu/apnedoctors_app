// Smooth and clear of the phone's edges, on every screen.
//
// SM-01: a still screen redraws (almost) nothing. Every loop (an icon's one move, the Now dot, a card floating, the
// Ask orb's ring, a caret) moves on its own layer without rebuilding the page, so a frame where nothing new happens
// redraws no words and at most a few small pieces. Getting in is a run of one-time moments that play on purpose, and
// the arriving demos move on purpose; every other screen is held to it.
// SM-02: nothing readable or tappable sits under the island, the notch or a punch-hole camera, and nothing fixed sits
// under the home bar or the three-button bar: on an iPhone with the island and an Android with a camera hole and
// buttons, at 100% and 200% text.
// SM-03: the frame meter says what the phone's own timings say. SM-04: the status bar reads on every ground.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/frame_meter.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/scaffolds.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/atlas.dart';

import '../support/fonts.dart';
import '../support/harness.dart';

Widget _open(ScreenEntry e, {double text = 1, bool reduced = false}) => phone(
  Navigator(
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => PorcelainScope(
        mode: PorcelainMode.day,
        child: Builder(builder: e.build),
      ),
    ),
  ),
  textScale: text,
  reducedMotion: reduced,
  overrides: [
    onlineProvider.overrideWith((ref) => Stream.value(true)),
    launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
  ],
);

/// One-time moments that play on purpose, and the demos of something arriving.
bool _playsOnPurpose(ScreenEntry e) =>
    e.part == 'Opening and getting in' || e.id.endsWith('-loading') || e.id.endsWith('-arriving');

/// One-time moments longer than the usual wait: the check waits them out, then holds them to the same rule.
const _longMoments = {'P1', 'P1-back', 'P4', 'P4-flag', 'P4-video', 'P4-late', 'P4-yes'};

/// Drawn and seen: not under something fully faded out or put offstage (a text field's selection handles wait there).
bool _seen(RenderObject o) {
  for (RenderObject? p = o; p != null; p = p.parent) {
    if (p is RenderOpacity && p.opacity == 0) return false;
    if (p is RenderAnimatedOpacity && p.opacity.value == 0) return false;
    if (p is RenderOffstage && p.offstage) return false;
  }
  return true;
}

/// The scrolling list it's in, if any (what scrolls past a list's edge is clipped by it, so never seen).
RenderBox? _scrolls(RenderObject o) {
  for (RenderObject? p = o.parent; p != null; p = p.parent) {
    if (p is RenderAbstractViewport) return p as RenderBox;
  }
  return null;
}

/// Words and tap targets inside the system bars: under the top inset at all, or fixed under the bottom one.
List<String> _underBars(WidgetTester tester, Size screen, EdgeInsets bars) {
  final found = <String>[];
  void visit(RenderObject o) {
    if (o is RenderBox && o.attached && o.hasSize) {
      final words = o is RenderParagraph;
      // a tap target smaller than the page (a page-wide detector isn't a button)
      final tap = o is RenderPointerListener && o.size.width < screen.width - 8;
      if ((words || tap) && _seen(o)) {
        var r = MatrixUtils.transformRect(o.getTransformTo(null), Offset.zero & o.size);
        final list = _scrolls(o);
        if (list != null) {
          r = r.intersect(MatrixUtils.transformRect(list.getTransformTo(null), Offset.zero & list.size));
        }
        final onScreen =
            r.width > 1 &&
            r.height > 1 &&
            r.right > 0 &&
            r.left < screen.width &&
            r.bottom > 1 &&
            r.top < screen.height;
        if (onScreen) {
          final what = words ? '"${o.text.toPlainText()}"' : 'a ${r.width.round()}×${r.height.round()} tap';
          if (r.top < bars.top - .5) found.add('$what at y ${r.top.round()}, under the top ${bars.top.round()}');
          if (r.bottom > screen.height - bars.bottom + .5 && list == null) {
            found.add('$what down to y ${r.bottom.round()}, under the bottom ${bars.bottom.round()}');
          }
        }
      }
    }
    o.visitChildren(visit);
  }

  tester.binding.renderViews.first.visitChildren(visit);
  return found;
}

void main() {
  setUpAll(loadAppFonts);

  group('SM-01 a still screen redraws almost nothing', () {
    for (final e in allScreens.where((e) => !_playsOnPurpose(e))) {
      testWidgets('${e.id} ${e.name}', (tester) async {
        setPhone(tester, const Size(390, 844));
        await tester.pumpWidget(_open(e));
        for (var i = 0; i < (_longMoments.contains(e.id) ? 10 : 5); i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }
        var objects = 0;
        final words = <String>[];
        debugOnProfilePaint = (o) {
          objects++;
          if (o is RenderParagraph) words.add(o.text.toPlainText());
        };
        try {
          await tester.pump(const Duration(milliseconds: 16));
          await tester.pump(const Duration(milliseconds: 16));
        } finally {
          debugOnProfilePaint = null;
        }
        expect(words, isEmpty, reason: '${e.id} redrew its words in a still frame: $words');
        expect(objects, lessThanOrEqualTo(60), reason: '${e.id} redrew $objects things in two still frames');
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  group('SM-02 clear of the island, notch, camera and home bar', () {
    const phones = [
      // an iPhone with the island and the home bar
      ('iPhone island', Size(390, 844), EdgeInsets.only(top: 59, bottom: 34), 1.0),
      // an Android with a punch-hole camera in the status bar and the three-button bar, large text
      ('Android camera hole', Size(360, 640), EdgeInsets.only(top: 32, bottom: 48), 2.0),
    ];
    for (final e in allScreens) {
      testWidgets('${e.id} ${e.name}', (tester) async {
        for (final (name, size, bars, text) in phones) {
          setPhone(tester, size);
          tester.view.padding = FakeViewPadding(top: bars.top, bottom: bars.bottom);
          tester.view.viewPadding = FakeViewPadding(top: bars.top, bottom: bars.bottom);
          // with reduced motion everything is in its settled place at once
          await tester.pumpWidget(_open(e, text: text, reduced: true));
          await tester.pump(const Duration(milliseconds: 400));
          final under = _underBars(tester, size, bars);
          expect(under, isEmpty, reason: '${e.id} on the $name, text ${(text * 100).round()}%:\n${under.join('\n')}');
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  });

  test('SM-03 the frame meter says what the timings say', () {
    const ms = Duration(milliseconds: 1);
    expect(frameMeterLine(const [], 120), '120 Hz · still, nothing to draw');
    final frames = [
      for (var i = 0; i < 9; i++) (build: ms * 3, raster: ms * 5),
      (build: ms * 4, raster: ms * 14), // over 8.3 ms at 120 Hz
    ];
    expect(frameMeterLine(frames, 120), '120 Hz · 90% on time · slowest 14.0 ms');
    expect(frameMeterLine(frames, 60), '60 Hz · 100% on time · slowest 14.0 ms');
  });

  test('SM-04 the status bar reads on every ground: dark icons by day, light at night', () {
    for (final ground in [PorcelainColors.day.surface, PorcelainColors.day.card]) {
      final s = statusBarFor(ground);
      expect(s.statusBarIconBrightness, Brightness.dark);
      expect(s.statusBarBrightness, Brightness.light);
      expect(s.systemNavigationBarIconBrightness, Brightness.dark);
    }
    final night = statusBarFor(PorcelainColors.night.surface);
    expect(night.statusBarIconBrightness, Brightness.light);
    expect(night.statusBarBrightness, Brightness.dark);
    expect(night.systemNavigationBarIconBrightness, Brightness.light);
    expect(night.statusBarColor, const Color(0x00000000), reason: 'drawn edge to edge, under the island');
  });
}
