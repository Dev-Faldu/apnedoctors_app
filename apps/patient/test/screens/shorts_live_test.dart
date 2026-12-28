// Discover's shorts on the account (SHL-01 … SHL-07): today's five from the server, a short with her captions, Follow
// that never names you, Report in two taps and once, the doctors you follow; a verified doctor writes her script,
// records with it on screen, checks her captions (one line to change or keep with a reason) and sends it, her first five
// to the team; the team puts a short out or takes it down with a reason; every live page at 200% on a small phone.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/discover/shorts.dart';
import 'package:apnedoctors/features/discover/shorts_memory.dart';
import 'package:apnedoctors/features/discover/video.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p4_shorts_live.dart';
import 'package:apnedoctors/screens/pro/pro14_shorts.dart';
import 'package:apnedoctors/screens/trust/trust3_shorts.dart';

import '../support/harness.dart';

final _now = DateTime.utc(2026, 12, 28, 6);

class _NoCamera implements ShortCamera {
  @override
  Future<String?> open() async => 'denied';
  @override
  Widget preview() => const SizedBox.shrink();
  @override
  Future<String?> start() async => 'denied';
  @override
  Future<({String file, int seconds})?> stop() async => null;
  @override
  Future<void> close() async {}
}

class _World {
  _World({bool reviewer = false, bool doctor = false, bool teen = false, ShortCamera Function()? camera})
    : service = MemoryShortsService(
        shorts: sampleShorts(_now),
        reviewer: reviewer,
        teen: teen,
        doctor: doctor ? sampleShorts(_now)[1].doctor : null,
      ) {
    shorts = LiveShorts(() => service, camera: camera);
  }

  final MemoryShortsService service;
  late final LiveShorts shorts;
  final opened = <String>[];

  Widget at(Widget page, {double textScale = 1}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Priya', full: 'Priya Sharma', born: 'March 2005', phone: '+91 98••• ••214', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      shorts: shorts,
      child: PorcelainScope(
        mode: PorcelainMode.day,
        child: Navigator(
          key: UniqueKey(),
          onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (context, _, _) => page),
        ),
      ),
    ),
    textScale: textScale,
    reducedMotion: true,
  );

  Widget id(String id) => at(Builder(builder: screenById(id)!.build));
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await t.pump();
  await t.tap(f.first);
  await _settle(t);
}

void _tall(WidgetTester t) {
  t.view.physicalSize = const Size(390, 2600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  testWidgets('SHL-01: Discover shows today’s five from the server, in order, and opens one', (t) async {
    final w = _World();
    await t.pumpWidget(w.at(const PlainPage(title: 'Discover', children: [TodaysShorts()])));
    await _settle(t);
    expect(find.text(ShortWords.shortsTitle), findsOneWidget);
    expect(find.text('Sleep before exams: what actually helps'), findsOneWidget);
    expect(find.text('When a fever needs a doctor today'), findsOneWidget);
    expect(find.text('Sunscreen in Indian summers, simply'), findsNothing, reason: 'in review: nobody sees it yet');
    expect(find.text('1 of 2 · 52 sec'), findsOneWidget);
    await _tap(t, find.text('Sleep before exams: what actually helps'));
    expect(w.opened, ['SHORT']);
    expect(w.shorts.open?.id, 'short-sleep');
  });

  testWidgets('SHL-01b: nothing out yet says so; can’t reach the server offers Try again', (t) async {
    final empty = _World()..service.unreachable = true;
    await t.pumpWidget(empty.at(const PlainPage(title: 'Discover', children: [TodaysShorts()])));
    await _settle(t);
    expect(find.text(ShortWords.refusal('offline')), findsOneWidget);
    empty.service.unreachable = false;
    await _tap(t, find.text('Try again'));
    expect(find.text('Sleep before exams: what actually helps'), findsOneWidget);

    final none = _World();
    none.shorts.today = const [];
    final s = MemoryShortsService();
    final nobody = LiveShorts(() => s);
    await t.pumpWidget(
      phone(
        LiveWorld(
          me: LiveMe(first: 'Priya', full: 'Priya Sharma', born: 'March 2005', phone: '+91', gender: 'woman'),
          setup: LiveSetup(),
          save: (_) async => null,
          go: (_, _) => true,
          shorts: nobody,
          child: const PorcelainScope(
            mode: PorcelainMode.day,
            child: PlainPage(title: 'Discover', children: [TodaysShorts()]),
          ),
        ),
        reducedMotion: true,
      ),
    );
    await _settle(t);
    expect(find.text(ShortWords.none), findsOneWidget);
  });

  testWidgets('SHL-02: a short: her captions, for learning, Follow, Report once in two taps, no comments', (t) async {
    _tall(t);
    final w = _World();
    w.shorts.open = (await w.service.today()).value!.first;
    await t.pumpWidget(w.at(const LiveShort()));
    await _settle(t);
    expect(find.text(ShortWords.captions), findsOneWidget);
    expect(find.text('Keep the same wake time, even the night before.'), findsOneWidget);
    expect(find.text(ShortWords.education), findsOneWidget);
    expect(find.text(ShortWords.noComments), findsOneWidget);
    expect(find.text(ShortWords.followLine), findsOneWidget);
    expect(find.textContaining('comment', findRichText: true), findsOneWidget, reason: 'only the line that says none');

    await _tap(t, find.text(ShortWords.follow));
    expect(find.text(ShortWords.following), findsOneWidget);
    expect((await w.service.following()).value!.single.name, 'Dr Kavya Rao');

    await _tap(t, find.text(ShortWords.report));
    expect(find.text(ShortWords.reportTitle), findsOneWidget);
    await _tap(t, find.text('A false health claim'));
    expect(find.text(ShortWords.reportSent), findsOneWidget);
    expect((await w.service.myReports()).value!.single.why, 'false_claim');

    await _tap(t, find.text(ShortWords.report));
    await _tap(t, find.text('It could harm someone'));
    expect(find.text(ShortWords.reportOnce), findsOneWidget, reason: 'once a short');

    await _tap(t, find.text(ShortWords.doctorPage));
    expect(w.opened, ['DOC']);
  });

  testWidgets('SHL-03: who you follow with Unfollow; what you reported and what the team decided', (t) async {
    final w = _World(reviewer: true);
    await w.service.follow('doc-kavya', on: true);
    await t.pumpWidget(w.at(const LiveFollowing()));
    await _settle(t);
    expect(find.text('Dr Kavya Rao'), findsOneWidget);
    await _tap(t, find.text(ShortWords.unfollow));
    expect(find.text('Dr Kavya Rao'), findsNothing);
    expect((await w.service.following()).value, isEmpty);

    await w.service.report('short-fever', 'false_claim');
    await w.service.decide('short-fever', out: true);
    await t.pumpWidget(w.at(const LiveReports()));
    await _settle(t);
    expect(find.text('When a fever needs a doctor today'), findsOneWidget);
    expect(find.textContaining(ShortWords.outcome('kept')), findsOneWidget);
  });

  testWidgets('SHL-04: the doctor writes, records with the script on screen, keeps a line with a reason, sends it', (
    t,
  ) async {
    _tall(t);
    final w = _World(doctor: true);
    await t.pumpWidget(w.at(const LiveShortStudio()));
    await _settle(t);
    expect(find.text(ShortWords.writeTitle), findsOneWidget);

    await _tap(t, find.text('Sleep'));
    await t.enterText(find.byType(EditableText).at(0), 'Sleep and your skin');
    await t.enterText(
      find.byType(EditableText).at(1),
      'Keep the same wake time, even after a late night.\nThis cures acne in a week, guaranteed.',
    );
    await _settle(t);
    await _tap(t, find.text(ShortWords.toCamera));

    // the script beside the lens, a line at a time
    expect(find.text('Keep the same wake time, even after a late night.'), findsOneWidget);
    await _tap(t, find.text(ShortWords.record));
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.text(ShortWords.recording(3)), findsOneWidget);
    await _tap(t, find.text(ShortWords.stop));
    expect(find.text(ShortWords.recording(48)), findsOneWidget, reason: 'the take as the camera kept it');
    await _tap(t, find.text(ShortWords.useThis));

    // the captions, one line to look at; Send waits for it
    expect(find.text('One line to look at'), findsOneWidget);
    await _tap(t, find.text('Keep it with a reason'));
    await t.enterText(find.byType(EditableText).last, 'Said as a quote from a patient’s question, then corrected');
    await _settle(t);
    await _tap(t, find.text('Keep it'));
    expect(find.text('Kept, with your reason'), findsOneWidget);
    await _tap(t, find.text('Send it'));

    expect(find.text('Sent to the team'), findsOneWidget, reason: 'a kept line goes to a person first');
    final mine = (await w.service.mine()).value!;
    expect(mine.first.title, 'Sleep and your skin');
    expect(mine.first.status, ShortStatus.review);
    expect(mine.first.keptLine, 'This cures acne in a week, guaranteed.');
  });

  testWidgets('SHL-05: a camera that doesn’t open says how to allow it, and nothing records', (t) async {
    _tall(t);
    final w = _World(doctor: true, camera: _NoCamera.new);
    await t.pumpWidget(w.at(const LiveShortStudio()));
    await _settle(t);
    await _tap(t, find.text('Sleep'));
    await t.enterText(find.byType(EditableText).at(0), 'Sleep and your skin');
    await t.enterText(find.byType(EditableText).at(1), 'Keep the same wake time, even after a late night.');
    await _settle(t);
    await _tap(t, find.text(ShortWords.toCamera));
    expect(find.text(ShortWords.cameraOff), findsOneWidget);
    await _tap(t, find.text(ShortWords.record));
    expect(find.text(ShortWords.stop), findsNothing);
  });

  testWidgets('SHL-05b: a take under 5 seconds asks to record again, and nothing moves on', (t) async {
    _tall(t);
    final w = _World(doctor: true, camera: () => DrawnShortCamera(seconds: 3));
    await t.pumpWidget(w.at(const LiveShortStudio()));
    await _settle(t);
    await _tap(t, find.text('Sleep'));
    await t.enterText(find.byType(EditableText).at(0), 'Sleep and your skin');
    await t.enterText(find.byType(EditableText).at(1), 'Keep the same wake time, even after a late night.');
    await _settle(t);
    await _tap(t, find.text(ShortWords.toCamera));
    await _tap(t, find.text(ShortWords.record));
    await _tap(t, find.text(ShortWords.stop));
    expect(find.text(ShortWords.tooShortTake), findsOneWidget);
    expect(find.text(ShortWords.useThis), findsNothing);
    expect(find.text(ShortWords.record), findsOneWidget);
  });

  testWidgets('SHL-06: her shorts, where each stands, delete asked first', (t) async {
    _tall(t);
    final w = _World(doctor: true);
    await t.pumpWidget(w.at(const LiveMyShorts()));
    await _settle(t);
    expect(find.textContaining('With the team'), findsOneWidget);
    expect(find.textContaining('Out on Discover'), findsOneWidget);
    // the second row is the one with the team
    await _tap(t, find.text(ShortWords.delete).at(1));
    expect(find.text(ShortWords.deleteAsk), findsOneWidget);
    await _tap(t, find.text('Keep it'));
    expect(find.text('Sunscreen in Indian summers, simply'), findsOneWidget);
    await _tap(t, find.text(ShortWords.delete).at(1));
    await _tap(t, find.text(ShortWords.delete).last);
    expect(find.text('Sunscreen in Indian summers, simply'), findsNothing);
    expect(w.service.removedFiles, ['sample/sun.mp4']);
  });

  testWidgets('SHL-07: the team puts a short out, takes one down with a reason; nobody else opens it', (t) async {
    _tall(t);
    final w = _World(reviewer: true);
    await t.pumpWidget(w.at(const LiveTrustShorts()));
    await _settle(t);
    expect(find.text('Sunscreen in Indian summers, simply'), findsOneWidget);
    expect(find.text(ShortWords.firstFive), findsOneWidget);
    await _tap(t, find.text(ShortWords.takeDown));
    await _tap(t, find.text(ShortWords.takeDown).last);
    expect(w.service.decisions, isEmpty, reason: 'a reason first');
    await t.enterText(find.byType(EditableText).last, 'A brand is named in the video');
    await _settle(t);
    await _tap(t, find.text(ShortWords.takeDown).last);
    expect(w.service.decisions.single, ('short-sun', false, 'A brand is named in the video'));
    expect(find.text(ShortWords.teamNone), findsOneWidget);

    final nobody = _World();
    await t.pumpWidget(nobody.at(const LiveTrustShorts()));
    await _settle(t);
    expect(find.text(ShortWords.refusal('not_a_reviewer')), findsOneWidget);
  });

  testWidgets('SHL-08: every live page at 200% on a small phone, day and night', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final night in [false, true]) {
      final pages = <Widget>[
        const PlainPage(title: 'Discover', children: [TodaysShorts()]),
        const LiveShort(),
        const LiveFollowing(),
        const LiveReports(),
        const LiveShortStudio(),
        const LiveMyShorts(),
        const LiveTrustShorts(),
      ];
      for (final p in pages) {
        final w = _World(reviewer: true, doctor: true);
        w.shorts.open = sampleShorts(_now).first;
        await w.service.follow('doc-kavya', on: true);
        await t.pumpWidget(
          w.at(PorcelainScope(mode: night ? PorcelainMode.night : PorcelainMode.day, child: p), textScale: 2),
        );
        await _settle(t);
        expect(t.takeException(), isNull, reason: '${p.runtimeType} night $night');
      }
    }
  });
}
