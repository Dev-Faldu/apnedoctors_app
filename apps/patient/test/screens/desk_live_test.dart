// DID and WORK on the account (DIDL-01 … DIDL-04, WRKL-01, WRKL-02): the agent's log as the server keeps it, Undo on
// the server asked first for a booking, why it can't after its window (DID-01), someone you manage under their name
// (DID-02), a failed step's reason and Try again (DID-03); the desk from the account's reads, and an empty desk.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/companion/did.dart';
import 'package:apnedoctors/features/companion/work.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p1_desk_live.dart';

import '../support/companion_driver.dart';
import '../support/harness.dart';

class _NoYou implements YouService {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Desk {
  _Desk(List<AiStep> steps) : companion = FakeCompanionService() {
    companion.steps.addAll(steps);
  }

  final FakeCompanionService companion;
  final opened = <String>[];
  var changed = 0;

  late final you = LiveYou(
    you: () => _NoYou(),
    companion: () => companion,
    card: () => null as EmergencyCard?,
    share: (_, _) async => true,
    signOut: (_, {forget = false}) async {},
    assistantOff: () => false,
    setAssistantOff: (_) async {},
    look: () => 'day',
    setLook: (_) async {},
    reduceMotion: () => false,
    setReduceMotion: (_) async {},
    reviewer: () async => false,
    changed: () => changed++,
  );

  Widget at(String id, {double textScale = 1}) => phone(
    LiveWorld(
      me: LiveMe(first: 'Priya', full: 'Priya Sharma', born: 'March 2005', phone: '+91 98••• ••214', gender: 'woman'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      you: you,
      child: PorcelainScope(
        mode: PorcelainMode.day,
        child: Navigator(
          onGenerateRoute: (_) =>
              PageRouteBuilder<void>(pageBuilder: (context, _, _) => Builder(builder: screenById(id)!.build)),
        ),
      ),
    ),
    textScale: textScale,
    reducedMotion: true,
  );
}

final _now = DateTime.now().toUtc();

AiStep _booked(String id, {required Duration until, String status = 'booked', String? person, String? name}) => AiStep(
  id: id,
  intent: 'book',
  summary: 'Booked token 9 with Dr Asha Rao',
  outcome: 'done',
  at: _now.subtract(const Duration(hours: 1)),
  personId: person,
  personName: name,
  refKind: 'visit',
  refIds: const ['v1'],
  undoUntil: _now.add(until),
  visitStartsAt: _now.add(until).add(const Duration(minutes: 15)),
  visitStatus: status,
);

Future<void> _open(WidgetTester tester, _Desk d, String id, {Size size = const Size(390, 2400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(d.at(id));
  await _settle(tester);
}

/// The page and any sheet arrive; the a and the icons keep moving, so a settle never ends.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('DIDL-01 Undo a booking asks first, runs on the server and keeps a new line', (tester) async {
    final d = _Desk([_booked('a1', until: const Duration(days: 2))]);
    await _open(tester, d, 'DID');
    expect(find.text('Booked token 9 with Dr Asha Rao'), findsOneWidget);
    expect(find.textContaining('You can undo this until'), findsOneWidget);
    await tester.tap(find.text(DidWords.undo));
    await _settle(tester);
    expect(find.text(DeskWords.undoTitle), findsOneWidget, reason: 'it frees the token: asked first');
    await tester.tap(find.text(DeskWords.keep));
    await _settle(tester);
    expect(d.companion.undone, isEmpty);
    await tester.tap(find.text(DidWords.undo));
    await _settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(DeskWords.undoYes));
    await _settle(tester);
    expect(d.companion.undone, ['a1']);
    expect(d.changed, 1, reason: 'Today and the reminders read again');
    expect(find.textContaining('· Undone'), findsOneWidget);
    expect(find.text(DidWords.undo), findsNothing);
    expect(d.companion.steps.where((s) => s.undoes == 'a1'), hasLength(1), reason: 'the old line is never changed');
  });

  testWidgets('DIDL-02 after its window it says why and what to do instead (DID-01)', (tester) async {
    final d = _Desk([_booked('a1', until: const Duration(minutes: -1))]);
    await _open(tester, d, 'DID');
    expect(find.text(DidWords.undo), findsNothing);
    expect(find.textContaining('too close to undo here'), findsOneWidget);
    await tester.tap(find.text(DidWords.openVisits));
    await _settle(tester);
    expect(d.opened, ['CARE']);
  });

  testWidgets('DIDL-03 a failed step says why in words, with Try again where it can be done (DID-03)', (tester) async {
    final d = _Desk([
      AiStep(
        id: 'a1',
        intent: 'book',
        summary: 'Book Dr Asha Rao · Fri, 10:30 am',
        outcome: 'failed',
        at: _now.subtract(const Duration(hours: 2)),
        refKind: 'doctor',
        refIds: const ['d1'],
        reason: 'time_taken',
      ),
    ]);
    await _open(tester, d, 'DID');
    expect(find.textContaining('That token was taken by someone else just before.'), findsOneWidget);
    await tester.tap(find.text(DidWords.tryAgain));
    await _settle(tester);
    expect(d.opened, ['F5']);
  });

  testWidgets('DIDL-04 a step for someone you manage is under their name (DID-02)', (tester) async {
    final d = _Desk([
      _booked('a1', until: const Duration(days: 1)),
      AiStep(
        id: 'a2',
        intent: 'mark_dose',
        summary: 'Marked Ba’s 9:00 tablets taken',
        outcome: 'done',
        at: _now.subtract(const Duration(minutes: 20)),
        personId: 'ba',
        personName: 'Savitaben Shah',
        refKind: 'doses',
        refIds: const ['dose-1'],
        undoUntil: _now.add(const Duration(hours: 11)),
      ),
    ]);
    await _open(tester, d, 'DID');
    expect(find.text(DidWords.done), findsOneWidget);
    expect(find.text('For Savitaben'), findsOneWidget);
    final forBa = tester.getTopLeft(find.text('For Savitaben')).dy;
    expect(tester.getTopLeft(find.text('Marked Ba’s 9:00 tablets taken')).dy, greaterThan(forBa));
    expect(tester.getTopLeft(find.text('Booked token 9 with Dr Asha Rao')).dy, lessThan(forBa));
    // a dose is undone without asking (12 hours, as everywhere)
    await tester.tap(find.text(DidWords.undo).last);
    await _settle(tester);
    expect(find.text(DeskWords.undoTitle), findsNothing);
    expect(d.companion.undone, ['a2']);
  });

  testWidgets('WRKL-01 the desk: done this week with Undo, and everything kept one tap away', (tester) async {
    final d = _Desk([_booked('a1', until: const Duration(days: 2))]);
    await _open(tester, d, 'WORK');
    expect(find.text(WorkWords.title), findsWidgets);
    expect(find.text(WorkWords.done), findsOneWidget);
    expect(find.text(WorkWords.needsYou), findsNothing, reason: 'nothing made up to fill it');
    await tester.tap(find.text(WorkWords.everything));
    await _settle(tester);
    expect(d.opened, ['DID']);
    expect(d.you.workKept.steps, hasLength(1), reason: 'kept for the next time it opens');
  });

  testWidgets('WRKL-02 an empty desk is the a asleep, and Ask; at 200% on a small phone', (tester) async {
    final d = _Desk(const []);
    tester.view.physicalSize = const Size(360, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(d.at('WORK', textScale: 2));
    await _settle(tester);
    expect(find.text(WorkWords.empty), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(WorkWords.ask));
    await _settle(tester);
    expect(d.opened, ['AI2']);
  });
}
