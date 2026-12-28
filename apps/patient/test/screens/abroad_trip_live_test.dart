// Care from abroad, part 2, in the real app (ABTL-01 … ABTL-05): a check-in that isn't okay with crisis words shows the
// numbers first and sends only when asked; a follow-up is marked done by the person; "I'm home" is asked first, also
// before fit to fly; fit to fly and records for home are the treating doctor's alone at the desk, and nothing is offered
// to decline once agreed; the case manager writes the landing. Every page at both sizes, 200% text, day and night.
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/abroad/abroad.dart';
import 'package:apnedoctors/features/abroad/abroad_memory.dart';
import 'package:apnedoctors/screens/apnedoctors_os/os4_abroad.dart' show DeskCopy, DeskTripCopy;
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p5_abroad_live.dart';
import 'package:apnedoctors/screens/trust/trust2_abroad.dart' show CmCopy;

import '../support/harness.dart';

final _now = DateTime.utc(2027, 1, 12, 6, 30); // noon in India

class _World {
  _World(this.service, {LiveAbroad? abroad}) : abroad = abroad ?? LiveAbroad(() => service, sampleFees: true);

  /// The world the atlas gives a page: the case manager signed in for TS16, the hospital's request open for OS27.
  factory _World.sample(AbStage stage, {bool manager = false, bool desk = false}) {
    final l = LiveAbroad.sample(stage: stage, manager: manager, deskFirst: desk);
    return _World(l.service as MemoryAbroadService, abroad: l);
  }

  final MemoryAbroadService service;
  final opened = <String>[];
  final LiveAbroad abroad;

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Maya', full: 'Maya Patel', born: 'March 1992', phone: '+1 •••• ••12', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      abroad: abroad,
      child: Navigator(
        key: ValueKey('$id-$textScale-$mode'),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => PorcelainScope(
            mode: mode,
            child: Builder(builder: screenById(id)!.build),
          ),
        ),
      ),
    ),
    textScale: textScale,
  );
}

Future<void> _open(WidgetTester tester, _World w, String id, {Size size = const Size(390, 844), double t = 1}) async {
  setPhone(tester, size);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(w.at(id, textScale: t));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  f = find.descendant(of: find.byType(Navigator).first, matching: f, skipOffstage: false);
  await tester.ensureVisible(f.last);
  await tester.pump();
  await tester.tap(f.last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<AbJourney> _journey(MemoryAbroadService s) async => (await s.mine()).value!.kase!.journey;

void main() {
  testWidgets('ABTL-01 AB-20 not okay with crisis words: the numbers first, sent only when asked', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final s = MemoryAbroadService.sample(stage: AbStage.inIndia);
      final w = _World(s);
      await _open(tester, w, 'AB12');
      expect(find.text('Call 112', skipOffstage: false), findsWidgets);
      await _tap(tester, find.text(TripWords.notOkay));
      await tester.enterText(find.byType(EditableText).first, 'I want to end my life');
      await _tap(tester, find.text(AbCopy.save));
      expect(find.text(AbCopy.crisisFirst, skipOffstage: false), findsOneWidget);
      expect((await _journey(s)).today(_now), isNull, reason: 'nothing is sent before they ask');
      await _tap(tester, find.text(AbCopy.sendAnyway));
      final today = (await _journey(s)).today(_now)!;
      expect(today.okay, isFalse);
      expect(today.words, 'I want to end my life');
    });
  });

  testWidgets('ABTL-02 AB-23 a follow-up is marked done by the person', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final s = MemoryAbroadService.sample(stage: AbStage.home);
      final w = _World(s);
      await _open(tester, w, 'AB16');
      expect(find.text('Call 911', skipOffstage: false), findsOneWidget, reason: 'their own country first once home');
      expect((await _journey(s)).followups.where((f) => f.done), isEmpty);
      await _tap(tester, find.text('Mark done').first);
      expect((await _journey(s)).followups.where((f) => f.done), hasLength(1));
      expect(find.text('Done', skipOffstage: false), findsOneWidget);
    });
  });

  testWidgets('ABTL-03 AB-24 "I’m home" is asked first, and says so before fit to fly', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final s = MemoryAbroadService.sample(stage: AbStage.inIndia);
      final w = _World(s);
      await _open(tester, w, 'AB14');
      await _tap(tester, find.text('I’m home'));
      expect(find.textContaining('haven’t said you’re fit to fly yet', skipOffstage: false), findsOneWidget);
      expect((await _journey(s)).home, isFalse, reason: 'asked first');
      await _tap(tester, find.text('I’m home'));
      expect((await _journey(s)).home, isTrue);
      expect(w.opened.last, 'AB16');
    });
  });

  testWidgets('ABTL-04 AB-21 AB-22 the desk: fit to fly and records only for the doctor; no decline once agreed', (
    tester,
  ) async {
    await withClock(Clock.fixed(_now), () async {
      final w = _World.sample(AbStage.inIndia, desk: true);
      final s = w.service..role = 'owner';
      // a tall phone: the trip sits below the quote, and a list builds only what's near the screen
      await _open(tester, w, 'OS27-trip', size: const Size(390, 3600));
      expect(find.text(DeskTripCopy.trip, skipOffstage: false), findsOneWidget);
      expect(find.text(DeskTripCopy.fit, skipOffstage: false), findsNothing);
      expect(find.text(DeskTripCopy.records, skipOffstage: false), findsNothing);
      expect(find.text(DeskTripCopy.doctorOnly, skipOffstage: false), findsOneWidget);
      expect(find.text(DeskCopy.decline, skipOffstage: false), findsNothing);
      expect(find.text(DeskCopy.newVersion, skipOffstage: false), findsNothing);
      s.role = 'doctor';
      await _open(tester, w, 'OS27-trip', size: const Size(390, 3600));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(DeskTripCopy.fit, skipOffstage: false), findsOneWidget);
      expect(find.text(DeskTripCopy.records, skipOffstage: false), findsOneWidget);
    });
  });

  testWidgets('ABTL-05 AB-19 the case manager writes who meets them and where they stay', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      final w = _World.sample(AbStage.inIndia, manager: true);
      final s = w.service;
      await _open(tester, w, 'TS16-trip', size: const Size(390, 2600));
      await _tap(tester, find.text(CmCopy.landingChange));
      await tester.pump(const Duration(seconds: 1)); // the sheet settles before it takes a tap
      Finder field(String starts) =>
          find.byWidgetPredicate((w) => w is EditableText && w.controller.text.startsWith(starts));
      await tester.enterText(field('Suresh'), 'Asha, gate 2');
      await tester.enterText(field('Riverfront'), 'Hotel Narayani');
      await _tap(tester, find.text('Save'));
      final t = (await _journey(s)).travel!;
      expect(t.pickupWords, 'Asha, gate 2');
      expect(t.stayWords, 'Hotel Narayani');
    });
  });

  testWidgets('ABTL-06 every trip page at both sizes, 200% text, day and night', (tester) async {
    await withClock(Clock.fixed(_now), () async {
      for (final (id, stage) in [
        ('AB10', AbStage.inIndia),
        ('AB12', AbStage.inIndia),
        ('AB13', AbStage.inIndia),
        ('AB14', AbStage.home),
        ('AB15', AbStage.home),
        ('AB16', AbStage.home),
        ('OS27-trip', AbStage.inIndia),
        ('TS16-trip', AbStage.inIndia),
      ]) {
        for (final size in const [Size(360, 640), Size(390, 844)]) {
          for (final t in const [1.0, 2.0]) {
            for (final mode in const [PorcelainMode.day, PorcelainMode.night]) {
              final w = _World.sample(stage, manager: id.startsWith('TS'), desk: id.startsWith('OS'));
              setPhone(tester, size);
              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(w.at(id, textScale: t, mode: mode));
              await tester.pump(const Duration(milliseconds: 100));
              await tester.pump(const Duration(milliseconds: 100));
              expect(tester.takeException(), isNull, reason: '$id $size $t $mode');
            }
          }
        }
      }
    });
  });
}
