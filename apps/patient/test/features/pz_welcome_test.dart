// OP2 · Welcome in Porcelain (board WelcomeD): how it arrives, what it says, where each door goes.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/welcome/doctors_online.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/shared/widgets/living_a.dart';

import '../support/fonts.dart';
import '../support/porcelain_samples.dart';

void main() {
  setUpAll(loadAppFonts);

  group('arriving', () {
    testWidgets('OP1 → OP2 first open: the a alone on its disc, then Welcome builds round it and counts as opened', (
      tester,
    ) async {
      var settled = 0;
      await pumpPorcelain(tester, PzWelcome(onSettled: () => settled++), motion: true);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.bySemanticsLabel('ApneDoctors'), findsOneWidget); // the a on its disc
      expect(settled, 0);
      await tester.pump(const Duration(milliseconds: 4500)); // 6 s: settled
      await tester.pump();
      expect(settled, 1);
      expect(find.text(PzWelcomeCopy.getStarted), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(settled, 1); // told once, never again
      await tester.pumpWidget(const SizedBox());
    });

    for (final start in [PzWelcomeStart.full, PzWelcomeStart.returning]) {
      testWidgets('OP0 ${start.name}: the first frame draws the a where the native splash left it, as big', (
        tester,
      ) async {
        await pumpPorcelain(tester, PzWelcome(start: start), motion: true);
        final a = tester.getRect(find.byType(LivingA));
        // LivingA is as wide as the a's bounds; their centre is 69 of its 122 units down (room for a hop above)
        expect(a.width, moreOrLessEquals(PzWelcome.splashA, epsilon: .01));
        expect(a.left + a.width / 2, moreOrLessEquals(390 / 2, epsilon: .01));
        expect(a.top + a.width * 69 / 125, moreOrLessEquals(844 / 2, epsilon: .01));
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('GI-03 opened before: the lockup is already there; settled in under 3 s', (tester) async {
      var settled = 0;
      await pumpPorcelain(tester, PzWelcome(start: PzWelcomeStart.returning, onSettled: () => settled++), motion: true);
      await tester.pump(const Duration(milliseconds: 3000));
      await tester.pump();
      expect(settled, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('GI-62 reduced motion: the settled frame at once, and nothing keeps ticking', (tester) async {
      var settled = 0;
      await pumpPorcelain(tester, PzWelcome(start: PzWelcomeStart.settled, onSettled: () => settled++));
      await tester.pump();
      expect(settled, 1);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(find.text(PzWelcomeCopy.getStarted), findsOneWidget);
    });

    testWidgets('GI-62 reduced motion switched on mid-way jumps to the settled frame', (tester) async {
      var settled = 0;
      final motion = ValueNotifier(true);
      addTearDown(motion.dispose);
      await pumpPorcelain(
        tester,
        ValueListenableBuilder<bool>(
          valueListenable: motion,
          builder: (context, on, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: !on),
            child: PzWelcome(onSettled: () => settled++),
          ),
        ),
        motion: true,
      );
      await tester.pump(const Duration(milliseconds: 800));
      expect(settled, 0);
      motion.value = false;
      await tester.pump();
      await tester.pump();
      expect(settled, 1);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('what it says', () {
    testWidgets('the headline is read whole, once, by a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPorcelain(tester, const PzWelcome(start: PzWelcomeStart.settled));
      await tester.pump();
      expect(find.bySemanticsLabel('Health that feels like home.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the last words roll, one every 2.6 s, and come back round', (tester) async {
      await pumpPorcelain(tester, const PzWelcome(start: PzWelcomeStart.returning), motion: true);
      bool shown(String w) => tester.widgetList<Text>(find.text(w)).isNotEmpty;
      await tester.pump(const Duration(milliseconds: 3000)); // t = 5.9
      expect(shown('home.'), isTrue);
      await tester.pump(const Duration(milliseconds: 2600)); // t = 8.5: a deep breath.
      expect(shown('a deep breath.'), isTrue);
      await tester.pump(const Duration(milliseconds: 2600 * 4)); // round again to home.
      expect(shown('home.'), isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    for (final (online, words) in <(DoctorsOnline?, String?)>[
      (null, null),
      (const DoctorsOnline(count: 0), null),
      (const DoctorsOnline(count: 1), '1 doctor online now'),
      (boardDoctorsOnline, '14 doctors online now'),
    ]) {
      testWidgets('EC-COPY-01 no made-up number: ${online?.count ?? 'unknown'} online → ${words ?? 'no capsule'}', (
        tester,
      ) async {
        await pumpPorcelain(tester, PzWelcome(start: PzWelcomeStart.settled, doctorsOnline: online));
        await tester.pump();
        if (words == null) {
          expect(find.textContaining('online now'), findsNothing);
        } else {
          expect(find.text(words), findsOneWidget);
        }
      });
    }
  });

  group('the doors', () {
    testWidgets('Get started, I already have an account, Join here and the Privacy Policy each go their way', (
      tester,
    ) async {
      final taps = <String>[];
      await pumpPorcelain(
        tester,
        PzWelcome(
          start: PzWelcomeStart.settled,
          onGetStarted: () => taps.add('start'),
          onSignIn: () => taps.add('sign in'),
          onForDoctors: () => taps.add('doctors'),
          onPrivacy: () => taps.add('privacy'),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(PzWelcomeCopy.getStarted));
      await tester.tap(find.text(PzWelcomeCopy.signIn));
      await tester.tap(find.bySemanticsLabel('Join as a doctor or partner'));
      await tester.tapOnText(find.textRange.ofSubstring(PzWelcomeCopy.privacy));
      expect(taps, ['start', 'sign in', 'doctors', 'privacy']);
    });

    testWidgets('on the first open nothing is a door before it can be seen', (tester) async {
      final taps = <String>[];
      await pumpPorcelain(
        tester,
        PzWelcome(onGetStarted: () => taps.add('start'), onForDoctors: () => taps.add('doctors')),
        motion: true,
      );
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.bySemanticsLabel('Join as a doctor or partner'), findsNothing); // not read out yet either
      await tester.tapAt(tester.getCenter(find.text(PzWelcomeCopy.partnerJoin)));
      await tester.pump(const Duration(milliseconds: 4500));
      expect(taps, isEmpty);
      await tester.tap(find.bySemanticsLabel('Join as a doctor or partner'));
      expect(taps, ['doctors']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('every door is at least 44 px tall', (tester) async {
      await pumpPorcelain(tester, const PzWelcome(start: PzWelcomeStart.settled), size: const Size(360, 640));
      await tester.pump();
      for (final label in [PzWelcomeCopy.getStarted, PzWelcomeCopy.signIn]) {
        final door = find.ancestor(of: find.text(label), matching: find.byType(Pressable)).first;
        expect(tester.getSize(door).height, greaterThanOrEqualTo(44), reason: label);
      }
      final partner = find.ancestor(of: find.text(PzWelcomeCopy.partnerJoin), matching: find.byType(Pressable)).first;
      expect(tester.getSize(partner).height, greaterThanOrEqualTo(44));
    });

    testWidgets('360×640 at 200% text: nothing overflows and every door stays reachable', (tester) async {
      await pumpPorcelain(
        tester,
        const PzWelcome(start: PzWelcomeStart.settled, doctorsOnline: boardDoctorsOnline),
        size: const Size(360, 640),
        textScale: 2,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final sheetTop = tester.getTopLeft(find.text(PzWelcomeCopy.getStarted)).dy;
      expect(sheetTop, lessThan(640));
      expect(tester.getBottomLeft(find.text(PzWelcomeCopy.signIn)).dy, lessThanOrEqualTo(640));
    });
  });
}
