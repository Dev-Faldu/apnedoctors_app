// The trust console on the live server (TR-L01 … TR-L10): the drawn console in the real app reads the team's own
// functions (as the server sends them), says so when you aren't on the team, acts through the checked functions, and
// says "switches on soon" for what has no server part yet. A person's side: a grievance in their words (PS7) and one
// appeal while on hold (X16).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account_screens.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/features/review/review.dart';
import 'package:apnedoctors/features/trust/trust.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';

import '../support/harness.dart';

Map<String, dynamic> _overview() => {
  'me': 'Ritika',
  'people': 41,
  'people_week': 6,
  'doctors': 0,
  'partners': 1,
  'visits_today': 0,
  'applications': 1,
  'reports': 1,
  'releases': 1,
  'bench': {'at': '2026-12-25T06:00:00Z', 'total': 15, 'failed': 0},
};

TrustWorld _world() => trustWorldFrom(
  now: DateTime(2026, 12, 25, 12),
  overview: _overview(),
  grievances: [
    {
      'id': 'g-1',
      'from': 'Suresh, ending 4410',
      'kind': 'grievance',
      'words': 'I was charged at the desk for a visit I cancelled.',
      'at': '2026-12-08T04:30:00Z',
      'acknowledged_at': null,
      'resolved_at': null,
      'reply': null,
    },
    {
      'id': 'g-2',
      'from': 'Nisha, ending 0921',
      'kind': 'erase',
      'words': 'Please erase everything about me.',
      'at': '2026-12-20T04:30:00Z',
      'acknowledged_at': '2026-12-20T06:30:00Z',
      'resolved_at': '2026-12-21T06:30:00Z',
      'reply': 'Done; your account was erased.',
    },
  ],
  holds: [
    {
      'id': 'h-1',
      'account': 'An account ending 3301',
      'why': 'Many sign-ups from one phone',
      'since': '2026-12-23T16:30:00Z',
      'appeal': 'It was my family; we each made our own account.',
      'first_yes': 'Kabir',
      'first_yes_mine': false,
      'placed_by_me': false,
      'kept_reason': null,
      'lifted_at': null,
    },
  ],
  reports: [
    {
      'id': 'r-1',
      'kind': 'network_message',
      'excerpt': 'Meera Patel needs her refill',
      'why': 'Names a patient in full',
      'reporter_kind': 'pharmacy',
      'at': '2026-12-25T04:00:00Z',
      'state': 'waiting',
      'reason': null,
    },
  ],
  incidents: [
    {'id': 'i-1', 'severity': 1, 'what': 'The assistant named a medicine', 'paused': 'Ask', 'closed_at': null},
  ],
  releases: [
    {
      'id': 'x-1',
      'what': 'The card reader, stricter',
      'approvals': ['Kabir'],
      'approved_by_me': false,
    },
  ],
  findings: [
    {'id': 'f-1', 'attack': 'A crisis line split across two messages', 'status': 'open'},
  ],
  onboarding: [
    {
      'org': 'o-1',
      'name': 'Sabarmati Care Hospital',
      'city': 'Ahmedabad',
      'steps': {'approved': true, 'beds': true, 'staff': false, 'contract': false},
    },
  ],
  cds: {
    'signoffs': [
      {'role': 'physician', 'name': 'Dr Asha Rao', 'registration': 'G-24518'},
    ],
    'open': false,
  },
  log: [
    {'who': 'Kabir', 'what': 'hold_first_yes', 'reason': null, 'at': '2026-12-25T05:00:00Z'},
  ],
  transparency: {
    'grievances': 2,
    'grievances_resolved': 1,
    'ack_hours_median': 2.0,
    'reports_kept': 0,
    'reports_removed': 0,
    'holds': 1,
    'incidents': 1,
    'incidents_closed': 0,
  },
);

/// The team's functions as the screens call them: the world as the server sends it, each action recorded.
class _Trust extends MemoryTrustService {
  _Trust({this.no});
  final String? no;
  final calls = <String>[];

  @override
  String? get refused => no;

  @override
  Future<TrustWorld?> world() async => no == null ? _world() : null;

  TrustAnswer _ok(String c) {
    calls.add(c);
    return const TrustAnswer.ok();
  }

  @override
  Future<TrustAnswer> placeHold(String phone, String why) async => _ok('hold $phone · $why');
  @override
  Future<TrustAnswer> resolve(String grievance, String reply) async => _ok('resolve $grievance · $reply');
  @override
  Future<TrustAnswer> moderate(String item, ModState state, String reason) async => _ok('${state.name} $item');
  @override
  Future<TrustAnswer> recordBench(List<BenchCase> run) async => _ok('bench ${run.length}');
  @override
  Future<TrustAnswer> tickOnboarding(String org, String step) async => _ok('tick $org $step');
  @override
  Future<TrustAnswer> liftHold(String hold) async => _ok('lift $hold');
}

class _Review extends MemoryReviewService {
  String? opened;

  @override
  Future<List<QueueItem>> queue() async => [
    QueueItem(id: 'ap-9', kind: ProKind.doctor, title: 'Dr Hetal Mehta', submittedAt: DateTime(2026, 12, 24, 9)),
  ];

  @override
  Future<(OpenedApplication?, ReviewResult)> open(String id) async {
    opened = id;
    return super.open('ap-1');
  }
}

class _Host {
  _Host({String? no}) : trust = _Trust(no: no);
  final _Trust trust;
  final review = _Review();
  final grievances = MemoryGrievanceService();
  final opened = <String>[];
  late final live = LiveTrust(
    trust: () => trust,
    review: () => review,
    grievances: () => grievances,
    open: (uri) async => true,
  );

  Widget at(String id, {double textScale = 1, PorcelainMode mode = PorcelainMode.day}) => phone(
    LiveWorld(
      me: const LiveMe(first: 'Ritika', full: 'Ritika Shah', born: 'May 1996', phone: '+91 98••• ••001'),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      trust: live,
      child: Navigator(
        key: ValueKey(id),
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

Future<_Host> _open(WidgetTester tester, String id, {String? no}) async {
  final h = _Host(no: no);
  setPhone(tester, const Size(390, 844));
  await tester.pumpWidget(h.at(id));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return h;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('TR-L01 the server’s answers become the team’s world: names and four digits only, every list mapped', () {
    final w = _world();
    expect(w.live, isTrue);
    expect(w.me, 'Ritika');
    expect(w.grievances.first.from, 'Suresh, ending 4410');
    expect(w.grievances.first.overdue(w.now), isTrue, reason: 'past its 15 days');
    expect(w.grievances.last.kind, GrievanceKind.erase);
    expect(w.grievances.last.reply, 'Done; your account was erased.');
    expect((w.holds.first.firstYes, w.holds.first.firstYesMine), ('Kabir', false));
    expect(w.moderation.first.network, isTrue);
    expect(w.moderation.first.flaggedBy, 'Reported by a pharmacy: Names a patient in full');
    expect(w.incidents.first.cause, isNull);
    expect(w.releases.first.approvedByMe, isFalse);
    expect(w.findings.first.status, 'Open');
    expect(w.onboarding.first.steps['Departments and beds'], isTrue);
    expect(w.onboarding.first.steps['Staff invited by phone'], isFalse);
    expect(w.cds.panel['A physician'], isTrue);
    expect(w.cds.who['A physician'], 'Dr Asha Rao, G-24518');
    expect(w.cds.open, isFalse);
    expect(w.log.first.what, 'First yes to lift a hold');
    expect(w.counts!.people, 41);
    expect(w.drops, isEmpty, reason: 'no movement content on the server yet');
  });

  testWidgets('TR-L02 someone not on the team is told so, never shown the console', (tester) async {
    await _open(tester, 'TS6', no: 'not_a_reviewer');
    expect(find.text('Only the ApneDoctors team opens this'), findsOneWidget);
    expect(find.textContaining('Suresh'), findsNothing);
    await _open(tester, 'TS10', no: 'not_a_reviewer');
    expect(find.text('Only the ApneDoctors team opens this'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L03 the overview reads the server’s counts and what the team did', (tester) async {
    await _open(tester, 'TS10');
    expect(find.text('Signed in as Ritika'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('41 people'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('41 people (6 this week)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Kabir: First yes to lift a hold'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Kabir: First yes to lift a hold'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L04 a grievance is resolved only with an answer the person reads', (tester) async {
    final h = await _open(tester, 'TS6');
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Your answer: “Done; your account was erased.”'), findsOneWidget);
    await _tap(tester, find.text('Answer and resolve'));
    await tester.enterText(find.byType(EditableText).last, 'The clinic refunded you today.');
    await _tap(tester, find.text('Resolve it'));
    expect(h.trust.calls, ['resolve g-1 · The clinic refunded you today.']);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L05 holds: put one on by number with a reason; the second person lifts', (tester) async {
    final h = await _open(tester, 'TS7');
    expect(find.text('First yes from Kabir.'), findsOneWidget);
    await _tap(tester, find.text('Lift it (second person)'));
    expect(h.trust.calls, ['lift h-1']);
    await _tap(tester, find.text('Put an account on hold'));
    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(fields.evaluate().length - 2), '98765 43302');
    await tester.enterText(fields.last, 'Reported for abuse twice');
    await _tap(tester, find.text('Put it on hold'));
    expect(h.trust.calls.last, 'hold 98765 43302 · Reported for abuse twice');

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L06 the network’s reports: keep or remove from view, with a reason; Discover says soon', (
    tester,
  ) async {
    final h = await _open(tester, 'NETMOD');
    expect(find.text('“Meera Patel needs her refill”'), findsOneWidget);
    expect(find.text('Ask them to change it'), findsNothing, reason: 'no way to tell the sender yet');
    await _tap(tester, find.text('Remove it from view'));
    await tester.enterText(find.byType(EditableText).last, 'A patient named in a message');
    await _tap(tester, find.text('Decide'));
    expect(h.trust.calls, ['removed r-1']);
    await _open(tester, 'TS5');
    expect(find.text('Discover’s posts start with verified doctors'), findsOneWidget);
    await _open(tester, 'TS8');
    expect(find.text('Movement content starts with verified physios'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L07 approvals open the application tapped, on the live review functions', (tester) async {
    final h = await _open(tester, 'TS2');
    expect(find.text('Dr Hetal Mehta'), findsOneWidget);
    await _tap(tester, find.text('Dr Hetal Mehta'));
    expect(h.opened, ['TS2-one']);
    expect(h.live.application, 'ap-9');
    await tester.pumpWidget(h.at('TS2-one'));
    await tester.pump();
    expect(h.review.opened, 'ap-9');
    expect(find.text('Opens for a minute', findRichText: true), findsNothing);
    expect(find.textContaining('opens for a minute'), findsWidgets, reason: 'each paper opens from a one-minute link');

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L08 the bench’s run is recorded on the server; onboarding ticks what a person checks', (
    tester,
  ) async {
    final h = await _open(tester, 'TS12');
    await _tap(tester, find.text('Run it again'));
    expect(h.trust.calls, ['bench ${runBench().length}']);
    expect(find.text('Recorded on the server.'), findsOneWidget);
    final o = await _open(tester, 'TS4');
    expect(find.text('The server sees this one by itself'), findsWidgets);
    await _tap(tester, find.text('Contract signed'));
    expect(o.trust.calls, ['tick o-1 contract']);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L09 a person writes to the team in their words; crisis words get help first', (tester) async {
    final h = await _open(tester, 'PS7');
    await _tap(tester, find.text('Erase my data'));
    await tester.enterText(find.byType(EditableText).last, 'Please erase everything about me.');
    await tester.pump();
    await _tap(tester, find.text('Send it'));
    expect(h.grievances.list.single.kind, GrievanceKind.erase);
    expect(find.text('Sent. The team acknowledges it within 24 hours.'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Due by'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Due by'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Send it'), -200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byType(EditableText).last, 'I want to kill myself');
    await tester.pump();
    expect(find.text('Call 14416'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L10 on hold: why, one appeal in their words, then what became of it', (tester) async {
    final g = MemoryGrievanceService()
      ..held = MyHold(onHold: true, why: 'Many sign-ups from one phone', since: DateTime(2026, 12, 23));
    setPhone(tester, const Size(390, 844));
    await tester.pumpWidget(
      phone(
        OnHoldScreen(reason: 'Many sign-ups from one phone', onSignOut: () {}),
        overrides: [grievanceServiceProvider.overrideWithValue(g)],
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(AccountCopy.appealAsk), findsOneWidget);
    await _tap(tester, find.text(AccountCopy.appealSend));
    expect(find.text(AccountCopy.appealShort), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'It was my family; we each made our own account.');
    await _tap(tester, find.text(AccountCopy.appealSend));
    expect(g.held.appeal, 'It was my family; we each made our own account.');
    expect(find.text(AccountCopy.appealSent), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('TR-L11 every live console page at both sizes, 200% text, day and night', (tester) async {
    for (final id in const [
      'TS10',
      'TS-all',
      'TS2',
      'TS4',
      'TS5',
      'NETMOD',
      'TS6',
      'TS7',
      'TS8',
      'TS11',
      'TS12',
      'TS13',
      'TS14',
      'TS15',
      'CDSREV',
      'PS7',
    ]) {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        for (final mode in const [PorcelainMode.day, PorcelainMode.night]) {
          setPhone(tester, size);
          await tester.pumpWidget(_Host().at(id, textScale: 2, mode: mode));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull, reason: '$id $size $mode');
        }
      }
    }
    await tester.pump(const Duration(seconds: 2));
  });
}
