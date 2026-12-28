// CT on the account (CTL-01 … CTL-04): threads worked out from the account's own visits, open first, closed after,
// someone you manage under their name; a thread renamed in their words, done and open again, put with another, each
// kept on the server; nothing read yet says so with Try again.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/book_driver.dart';
import '../support/companion_driver.dart';
import '../support/harness.dart';
import '../support/pad_driver.dart';

class _NoYou implements YouService {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _rao = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _desai = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _ba = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
final _now = DateTime.now().toUtc();

Visit _visit(String id, {String doctor = _rao, String name = 'Asha Rao', int days = -12, String? person, String? who}) {
  final at = _now.add(Duration(days: days));
  return Visit(
    id: id,
    token: 4,
    startsAt: at,
    endsAt: at.add(const Duration(minutes: 15)),
    personId: person,
    forSelf: person == null,
    visitorName: who ?? 'Priya Sharma',
    feeRupees: 500,
    status: days > 0 ? VisitStatus.booked : VisitStatus.done,
    doctor: VisitDoctor(id: doctor, fullName: name),
    place: const PlaceInfo(id: 'p', name: 'Rao Clinic'),
  );
}

class _Threads {
  _Threads(List<Visit> visits) : book = FakeBookService(visits: visits);

  final FakeBookService book;
  final companion = FakeCompanionService();
  final opened = <String>[];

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
  );

  late final live = LiveBook(service: () => book, where: () => FakeLocation(), plans: () => FakePlanService());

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
      book: live,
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

/// The thread's choices sit at its foot: scroll to one, then tap it.
Future<void> _tapFoot(WidgetTester t, String label) async {
  await t.ensureVisible(find.text(label));
  await t.pump();
  await t.tap(find.text(label));
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('CTL-01: threads from the account, open first, someone you manage under their name, closed after', (
    t,
  ) async {
    final d = _Threads([
      _visit('v1'),
      _visit('v2', days: 2),
      _visit('v3', doctor: _desai, name: 'Rahul Desai', days: -40),
      _visit('v4', days: -5, person: _ba, who: 'Savitaben Shah'),
    ]);
    await d.companion.threadClose('doctor:$_desai', closed: true);
    await t.pumpWidget(d.at('CT'));
    await _settle(t);
    expect(find.text('With Dr Asha Rao'), findsOneWidget);
    expect(find.text('Savitaben’s care'), findsOneWidget);
    expect(find.textContaining('Next: Token 4 with Dr Asha Rao'), findsOneWidget, reason: 'the visit still to come');
    expect(find.text('Closed'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('With Dr Rahul Desai')).dy,
      greaterThan(t.getTopLeft(find.text('Savitaben’s care')).dy),
      reason: 'closed threads sit under the open ones',
    );
    await t.tap(find.text('With Dr Asha Rao'));
    await _settle(t);
    expect(d.opened, ['CT-one']);
    expect(d.you.threadOpen, 'doctor:$_rao');
  });

  testWidgets('CTL-02: renamed in their words, kept on the server; their own name back', (t) async {
    final d = _Threads([_visit('v1'), _visit('v2', days: 2)]);
    d.you.threadOpen = 'doctor:$_rao';
    await t.pumpWidget(d.at('CT-one'));
    await _settle(t);
    expect(find.text('With Dr Asha Rao'), findsWidgets);
    expect(find.text('Token 4 with Dr Asha Rao'), findsNWidgets(2), reason: 'what comes next and what happened');
    await _tapFoot(t, 'Rename');
    await _settle(t);
    await t.enterText(find.byType(EditableText), 'My skin');
    await t.tap(find.text('Save'));
    await _settle(t);
    expect(d.companion.picks['doctor:$_rao']?.name, 'My skin');
    expect(find.text('My skin'), findsWidgets);
    await _tapFoot(t, 'Rename');
    await _settle(t);
    await t.tap(find.text('Use “With Dr Asha Rao”'));
    await _settle(t);
    expect(d.companion.picks['doctor:$_rao']?.name, isNull);
  });

  testWidgets('CTL-03: done and open again; put with another and taken apart', (t) async {
    final d = _Threads([_visit('v1'), _visit('v3', doctor: _desai, name: 'Rahul Desai', days: -40)]);
    d.you.threadOpen = 'doctor:$_desai';
    await t.pumpWidget(d.at('CT-one'));
    await _settle(t);
    await _tapFoot(t, 'It’s done');
    await _settle(t);
    expect(d.companion.picks['doctor:$_desai']?.closedAt, isNotNull);
    expect(find.text('Open it again'), findsOneWidget);
    await _tapFoot(t, 'Open it again');
    await _settle(t);
    expect(d.companion.picks['doctor:$_desai']?.closedAt, isNull);
    await _tapFoot(t, 'Put it with another');
    await _settle(t);
    await t.tap(find.text('With Dr Asha Rao').last);
    await _settle(t);
    expect(d.companion.picks['doctor:$_desai']?.mergedInto, 'doctor:$_rao');
    expect(d.you.threadOpen, 'doctor:$_rao', reason: 'it opens the thread it was put with');
    expect(find.text('1 thread put with it'), findsOneWidget);
    await _tapFoot(t, 'Take them apart');
    await _settle(t);
    expect(d.companion.picks['doctor:$_desai']?.mergedInto, isNull);
  });

  testWidgets('CTL-04: nothing read yet says so with Try again; at 200% on a small phone nothing breaks', (t) async {
    final d = _Threads([_visit('v1'), _visit('v4', days: -5, person: _ba, who: 'Savitaben Shah')]);
    d.book.unreachable = true;
    await t.pumpWidget(d.at('CT'));
    await _settle(t);
    expect(find.text('Try again'), findsOneWidget);
    d.book.unreachable = false;
    await t.tap(find.text('Try again'));
    await _settle(t);
    expect(find.text('With Dr Asha Rao'), findsOneWidget);
    t.view
      ..physicalSize = const Size(720, 1280)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(d.at('CT', textScale: 2));
    await _settle(t);
    expect(t.takeException(), isNull);
  });
}
