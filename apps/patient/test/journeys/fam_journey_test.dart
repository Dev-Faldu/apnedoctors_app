// Journeys J-54 … J-64: fam in the real app, through the production routes, against stand-ins that keep the server's
// rules (FakeFamService, FakeBookService, FakeMedsService). The Fam tab and the older fam routes open Porcelain (FM-01);
// adding someone with a code you send yourself, starting from someone you booked for (FM-02); joining with a code with
// nothing pre-ticked (FM-03); changing what someone sees of you, or stopping (FM-04); "I'm okay" (FM-05); someone's
// page, read once and logged, their paper as printed, and stopping (FM-06); what needs you first; fam not switched on in
// the account yet; the account out of reach; a teen; both phone sizes at 100% and 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/app/app.dart' show Routes;
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/fam/fam.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart' show MedPerson, MedsView, MedDay;
import 'package:apnedoctors/features/pad/rx.dart' show RxItem;
import 'package:apnedoctors/features/records/records.dart';
import 'package:apnedoctors/screens/live.dart' show LiveFam, LiveWorld;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p3_fam_live.dart';

import '../support/fam_driver.dart';
import '../support/her_driver.dart' show herDay;
import '../support/returning_driver.dart';

/// India's clock from [start] (10:00 am on Tuesday 1 December 2026 by default), running with the test's fake time.
Clock _from(DateTime start) {
  final fake = clock;
  final at = fake.now();
  return Clock(() => start.add(fake.now().difference(at)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body, {DateTime? at}) =>
    testWidgets(name, (tester) async => withClock(_from(at ?? bookNow), () => body(tester)));

/// 2:00 pm in India, the same day: breakfast's moment has passed.
final _afternoon = DateTime.utc(2026, 12, 1, 8, 30);

MemoryLaunchStore _done() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

const _ba = Person(id: 'p-ba', name: 'Kamla Sharma', relation: 'grandparent', birthYear: 1948, age: 78);

/// Ba's tablet, morning and afternoon, as her doctor wrote it.
const _baItem = RxItem(id: 'i-ba', name: 'Amlodipine 5 mg', morning: true, afternoon: true, days: 30);

FakeMedsService _baMeds() => FakeMedsService(
  forPeople: {
    _ba.id: [docMed(_baItem, daysAgo: 3)],
  },
  people: [MedPerson(id: _ba.id, name: _ba.name)],
);

/// Ba was booked for twice: once seen, once to come.
FakeBookService _bookedForBa() => FakeBookService(
  people: [_ba],
  visits: [
    visitOf(
      ashaRao(),
      DateTime.utc(2026, 11, 24, 5, 15),
      id: 'v-ba-1',
      status: VisitStatus.done,
      personId: _ba.id,
      name: _ba.name,
    ),
    visitOf(ashaRao(), DateTime.utc(2026, 12, 3, 5, 15), id: 'v-ba-2', token: 7, personId: _ba.id, name: _ba.name),
  ],
);

const _papa = FamLink(
  id: 'l1',
  name: 'Papa',
  relation: FamRelation.father,
  active: true,
  shares: {FamShare.visits, FamShare.medicines, FamShare.records, FamShare.okay},
);

FamMember _papaWithPaper() => FamMember(
  id: 'l1',
  name: 'Papa',
  relation: FamRelation.father,
  today: herDay,
  shares: FamShare.values.toSet(),
  okayAt: DateTime.utc(2026, 12, 1, 3, 10),
  visits: [FamVisit(startsAt: DateTime.utc(2026, 12, 2, 5), token: 6, doctor: 'Anand Mehta', place: 'Shanti Clinic')],
  meds: MedsView(today: herDay, day: MedDay.defaults, medicines: const [], doses: const []),
  records: [
    PaperRecord(
      id: 'p-lipid',
      kind: RecordKind.report,
      title: 'Lipid profile',
      place: 'City Lab',
      on: DateTime.utc(2026, 11, 18),
      values: const [RecordValue(name: 'LDL', value: '162', unit: 'mg/dL', range: '<100', flag: 'high')],
    ),
  ],
);

Future<AppFlow> _open(
  WidgetTester tester, {
  FakeFamService? fam,
  FakeBookService? book,
  FakeMedsService? meds,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _done(),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    fam: fam,
    book: book,
    meds: meds,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  expect(find.byType(TodayHome), findsOneWidget);
  return f;
}

/// The real app's fam holder, read from the page on screen.
LiveFam _liveFam(WidgetTester tester) => LiveWorld.read(tester.element(find.byType(LiveFamHome)))!.fam!;

/// The Fam tab on Today's bar: FAMHOME in Porcelain.
Future<void> _toFam(WidgetTester tester, AppFlow f) async {
  await tester.tap(find.text('Fam').last);
  await play(tester, 3);
  expect(where(f), '/s/FAMHOME');
  expect(find.byType(LiveFamHome), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _visible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

Future<void> _type(WidgetTester tester, String text) async {
  final field = find.byType(TextField);
  await tester.ensureVisible(field.first);
  await tester.enterText(field.first, text);
  await tester.pump();
}

void main() {
  _journey('J-54 FM-01: the Fam tab opens your fam; the older route too; nobody’s things are opened from home', (
    tester,
  ) async {
    final fam = FakeFamService(
      lookOutFor: [
        _papa,
        const FamLink(id: 'l2', name: 'Mummy', relation: FamRelation.mother, active: false, code: 'K7M3PQ2X'),
      ],
      lookOutForMe: [
        const FamWatcher(id: 'w1', name: 'Rohan', relation: FamRelation.sibling, shares: {FamShare.visits}),
      ],
    );
    final f = await _open(tester, fam: fam, book: _bookedForBa(), meds: _baMeds());
    await _toFam(tester, f);
    await play(tester, 2);

    expect(find.text('You look out for'), findsOneWidget);
    expect(find.text('Papa'), findsOneWidget);
    expect(find.text(FamCopy.okayNotYet), findsOneWidget);
    expect(find.text('Mummy'), findsOneWidget);
    expect(find.text(FamCopy.invited('K7M3PQ2X')), findsOneWidget);
    await _visible(tester, find.text('People you manage'));
    expect(find.text('Kamla Sharma'), findsOneWidget);
    await _visible(tester, find.text('Rohan'));
    expect(find.text(FamCopy.sees({FamShare.visits})), findsOneWidget);
    // home reads your fam; opening anyone's things happens only on their page (and is logged there)
    expect(fam.calls, contains('view'));
    expect(fam.calls.where((c) => c.startsWith('member')), isEmpty);

    // a fam note tapped (the older route) opens the same page
    f.router.go('/s/TODAY');
    await play(tester, 2);
    f.router.push(Routes.fam);
    await play(tester, 3);
    expect(where(f), '/s/FAMHOME');
  });

  _journey('J-55 FM-02: add someone you booked for; their code, sent yourself; one tap makes one code', (tester) async {
    final fam = FakeFamService();
    final f = await _open(tester, fam: fam, book: _bookedForBa(), meds: _baMeds());
    await _toFam(tester, f);
    await _tap(tester, find.text('Add'));
    await play(tester, 2);
    expect(where(f), '/s/ADDFAM');
    expect(find.text('Who’s in your fam?'), findsOneWidget);

    // nothing typed: said in words, nothing sent
    await _tap(tester, find.text(FamCopy.makeCode));
    expect(find.text(FamCopy.needName), findsOneWidget);
    expect(fam.calls.where((c) => c.startsWith('invite')), isEmpty);

    // the suggestion: someone you've booked for
    expect(find.text('Invite Kamla?'), findsOneWidget);
    expect(find.text('You booked 2 visits for them.'), findsOneWidget);
    await _tap(tester, find.text('Invite Kamla?'));
    await _tap(tester, find.text(FamRelation.grandmother.label));
    // two quick taps make one code
    await tester.tap(find.text(FamCopy.makeCode));
    await tester.tap(find.text(FamCopy.makeCode), warnIfMissed: false);
    await play(tester, 3);
    expect(fam.calls.where((c) => c.startsWith('invite')).toList(), ['invite Kamla Sharma grandmother']);
    expect(where(f), '/s/ADDFAM-code');
    expect(find.text('Kamla’s code'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('The code: W X Y Z 6 7 8 9')), findsOneWidget);

    await _tap(tester, find.text(FamCopy.sendWhatsApp));
    await play(tester, 1);
    expect(f.opened.single.host, 'wa.me');
    expect(f.opened.single.queryParameters['text'], famInviteMessage('WXYZ6789'));

    await _tap(tester, find.text(FamCopy.done));
    await play(tester, 3);
    expect(where(f), '/s/FAMHOME');
    expect(find.text(FamCopy.invited('WXYZ6789')), findsOneWidget);
  });

  _journey(
    'J-56 FM-03 OP2-02: join with a code as it was sent (one that ran out names who sent it): nothing pre-ticked, only what you turn on',
    (tester) async {
      final fam = FakeFamService();
      final f = await _open(tester, fam: fam);
      await _toFam(tester, f);
      await _tap(tester, find.text(FamCopy.haveCode));
      await play(tester, 2);
      expect(where(f), '/s/INVITE');

      // a code nobody sent
      await _type(tester, 'zzzz-9999');
      await _tap(tester, find.text(FamCopy.check));
      await play(tester, 1);
      expect(find.text(FamCopy.notFound), findsOneWidget);

      // OP2-02: a code that ran out says who sent it, and opens nothing
      fam.expired['QRST3456'] = 'Mumma';
      await _type(tester, 'qrst-3456');
      await _tap(tester, find.text(FamCopy.check));
      await play(tester, 1);
      expect(find.text(FamCopy.codeExpiredFrom('Mumma')), findsOneWidget);
      expect(find.text(FamShare.visits.label), findsNothing);

      // the code as it arrived on WhatsApp, any case, with its dash
      await _type(tester, 'abcd-2345');
      await _tap(tester, find.text(FamCopy.check));
      await play(tester, 2);
      expect(fam.calls, contains('preview ABCD2345'));
      expect(find.text('Priya wants to look out for you'), findsOneWidget);
      for (final s in FamShare.values) {
        expect(find.text(s.label), findsOneWidget);
      }
      // nothing pre-ticked: turn on only medicines today
      await _tap(tester, find.text(FamShare.medicines.label));
      await _tap(tester, find.text(FamCopy.join('Priya')));
      await play(tester, 2);
      expect(fam.calls, contains('join ABCD2345 medicines'));
      expect(find.text(FamCopy.joined('Priya')), findsOneWidget);
      await _tap(tester, find.text('Back to your fam'));
      await play(tester, 2);
      expect(where(f), '/s/FAMHOME');
    },
  );

  _journey('J-57 FM-04: what Rohan sees of you, changed at once; stopping asks first', (tester) async {
    final fam = FakeFamService(
      lookOutForMe: [
        const FamWatcher(
          id: 'w1',
          name: 'Rohan',
          relation: FamRelation.sibling,
          shares: {FamShare.visits, FamShare.records},
        ),
      ],
    );
    final f = await _open(tester, fam: fam);
    await _toFam(tester, f);
    await _tap(tester, find.text('Rohan'));
    await play(tester, 2);
    expect(where(f), '/s/INVITE');
    expect(find.text('What Rohan sees of you'), findsOneWidget);
    // reports off, saved at once
    await _tap(tester, find.text(FamShare.records.label));
    await _tap(tester, find.text(FamCopy.saveShares));
    await play(tester, 3);
    expect(fam.calls, contains('shares w1 visits'));
    expect(where(f), '/s/FAMHOME');
    expect(find.text(FamCopy.sees({FamShare.visits})), findsOneWidget);

    // stop: asked first; Not now keeps it
    await _tap(tester, find.text('Rohan'));
    await play(tester, 2);
    await _tap(tester, find.text(FamCopy.stop('Rohan')));
    await play(tester, 1);
    expect(find.text('Stop sharing with Rohan?'), findsOneWidget);
    await _tap(tester, find.text(FamCopy.notNow));
    await play(tester, 1);
    expect(fam.calls.where((c) => c.startsWith('leave')), isEmpty);
    await _tap(tester, find.text(FamCopy.stop('Rohan')));
    await play(tester, 1);
    await _tap(tester, find.text(FamCopy.stopYes).last);
    await play(tester, 3);
    expect(fam.calls, contains('leave w1'));
    expect(where(f), '/s/FAMHOME');
    expect(find.text('Rohan'), findsNothing);
  });

  _journey('J-58 FM-05: “I’m okay” in one tap, when someone looks out for it; said once, with its time', (
    tester,
  ) async {
    final fam = FakeFamService(sharesOkay: true);
    final f = await _open(tester, fam: fam);
    await _toFam(tester, f);
    expect(find.text(FamCopy.okayTitle), findsOneWidget);
    expect(find.text('One thing needs you.'), findsOneWidget);
    await _tap(tester, find.text(FamCopy.okayButton));
    await play(tester, 2);
    expect(fam.calls.where((c) => c == 'okay').length, 1);
    expect(find.text('Your fam knows you’re okay'), findsOneWidget);
    expect(find.text(FamCopy.okayDone('8:40 am')), findsOneWidget);
    expect(find.text(FamCopy.okayButton), findsNothing);
  });

  _journey('J-59 FM-06: Papa’s page, read once and logged; his paper as printed; stop looking out, in big type', (
    tester,
  ) async {
    final fam = FakeFamService(lookOutFor: [_papa], member_: _papaWithPaper());
    final f = await _open(tester, fam: fam);
    await _toFam(tester, f);
    await _tap(tester, find.text('Papa'));
    await play(tester, 3);
    expect(where(f), '/s/MEMBER');
    expect(fam.calls.where((c) => c == 'member l1').length, 1);
    expect(find.text('Shared by Papa · they see that you looked'), findsOneWidget);
    expect(find.text(FamCopy.okaySaid('8:40 am')), findsOneWidget);
    await _visible(tester, find.text('Tomorrow, 10:30 am'));
    expect(find.textContaining('Shanti Clinic'), findsOneWidget);
    await _visible(tester, find.text('Lipid profile'));
    await _tap(tester, find.text('Lipid profile'));
    await play(tester, 2);
    expect(where(f), '/s/FAMREP');
    expect(find.text('LDL'), findsOneWidget);
    expect(find.text('162 mg/dL'), findsOneWidget);
    expect(find.text(RecordsCopy.flagsAreTheLabs), findsOneWidget);
    // the paper opened from what was already read: no second look
    expect(fam.calls.where((c) => c.startsWith('member')).length, 1);
    f.router.pop();
    await play(tester, 2);

    await _tap(tester, find.text(FamCopy.stopLooking('Papa')));
    await play(tester, 2);
    expect(where(f), '/s/Y5c');
    expect(find.text('Stop looking out for Papa?'), findsOneWidget);
    await _tap(tester, find.text('Yes, stop'));
    await play(tester, 3);
    expect(fam.calls, contains('leave l1'));
    expect(where(f), '/s/FAMHOME');
    expect(find.text('Papa'), findsNothing);
  });

  _journey('J-60: what needs you first: Papa’s okay past 11, Ba’s open dose; Ba’s day opens through you', (
    tester,
  ) async {
    final fam = FakeFamService(lookOutFor: [_papa]);
    final f = await _open(tester, fam: fam, book: _bookedForBa(), meds: _baMeds());
    await _toFam(tester, f);
    await play(tester, 2);
    // the most pressing on top of the stack: Papa's okay, past 11
    expect(find.text('2 things need you.'), findsOneWidget);
    expect(find.text('Papa hasn’t said I’m okay yet'), findsOneWidget);
    expect(find.text('Through you · 0 of 2 done today'), findsOneWidget);
    await _tap(tester, find.text('Kamla Sharma'));
    await play(tester, 3);
    expect(where(f), '/s/MEMBER');
    expect(find.text('Kamla is in your account · you act for them'), findsOneWidget);
    expect(find.text('Kamla’s day'), findsOneWidget);
    // her next visit, booked by you
    await _visible(tester, find.textContaining('token 7'));
    await _tap(tester, find.text('Open Kamla’s day'));
    await play(tester, 3);
    expect(where(f), '/s/MD1');
    expect(find.text('Kamla’s day'), findsOneWidget);

    // Papa says he's okay: Ba's open dose comes to the top, and opens her day
    fam.lookOutFor = [
      FamLink(
        id: _papa.id,
        name: _papa.name,
        relation: _papa.relation,
        active: true,
        shares: _papa.shares,
        okayAt: DateTime.utc(2026, 12, 1, 3, 10),
      ),
    ];
    f.router.go('/s/TODAY');
    await play(tester, 2);
    await _toFam(tester, f);
    await play(tester, 2);
    expect(find.text('One thing needs you.'), findsOneWidget);
    expect(find.text('Kamla’s breakfast dose isn’t marked'), findsOneWidget);
    await _tap(tester, find.text('Kamla’s day'));
    await play(tester, 3);
    expect(where(f), '/s/MD1');
  }, at: _afternoon);

  _journey('J-61: fam not switched on in the account yet: said plainly; the people you manage are here; nothing sent', (
    tester,
  ) async {
    final fam = FakeFamService(off: true);
    final f = await _open(tester, fam: fam, book: _bookedForBa(), meds: _baMeds());
    await _toFam(tester, f);
    await play(tester, 2);
    expect(find.text(FamCopy.soonTitle), findsOneWidget);
    expect(find.text('Kamla Sharma'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
    expect(find.text(FamCopy.haveCode), findsNothing);
    // a code link from an older note still lands on the same words
    f.router.push(Routes.famJoin);
    await play(tester, 2);
    expect(where(f), '/s/INVITE');
    expect(find.text(FamCopy.soonTitle), findsOneWidget);
    expect(fam.calls.where((c) => c != 'view'), isEmpty);
  });

  _journey('J-62: the account out of reach: Try again; read once, then the last read with the offline line', (
    tester,
  ) async {
    final fam = FakeFamService(lookOutFor: [_papa], loads: false);
    final book = FakeBookService()..unreachable = true;
    final f = await _open(tester, fam: fam, book: book);
    await _toFam(tester, f);
    await play(tester, 2);
    expect(find.text(FamCopy.couldNotLoad), findsOneWidget);
    expect(find.text('Papa'), findsNothing);

    fam.loads = true;
    book.unreachable = false;
    await _tap(tester, find.text(FamCopy.tryAgain));
    await play(tester, 3);
    expect(find.text('Papa'), findsOneWidget);

    // the next read can't reach the account: the last read stays, said so
    fam.loads = false;
    book.unreachable = true;
    f.router.go('/s/TODAY');
    await play(tester, 2);
    await _toFam(tester, f);
    await play(tester, 2);
    expect(find.text('Papa'), findsOneWidget);
    expect(find.text('Can’t reach ApneDoctors. Showing what was read last.'), findsOneWidget);
  });

  _journey('J-63: a teen: fam is for 18 and over, said kindly; no codes', (tester) async {
    final fam = FakeFamService(teen: true);
    final f = await _open(tester, fam: fam);
    await _toFam(tester, f);
    expect(find.text('Fam is for 18 and over'), findsOneWidget);
    expect(find.text('Add'), findsNothing);
    expect(find.text(FamCopy.haveCode), findsNothing);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0), (const Size(390, 844), 2.0)]) {
    _journey('J-64: fam at ${size.width.toInt()}×${size.height.toInt()}, text ${(scale * 100).toInt()}%', (
      tester,
    ) async {
      final fam = FakeFamService(
        lookOutFor: [_papa],
        lookOutForMe: [
          const FamWatcher(id: 'w1', name: 'Rohan', relation: FamRelation.sibling, shares: {FamShare.visits}),
        ],
        member_: _papaWithPaper(),
        sharesOkay: true,
      );
      final f = await _open(tester, fam: fam, book: _bookedForBa(), meds: _baMeds(), size: size, textScale: scale);
      await _toFam(tester, f);
      await play(tester, 2);
      for (final id in ['MEMBER', 'ADDFAM', 'INVITE', 'FAMREC', 'FAMREP', 'Y5c']) {
        final fm = _liveFam(tester);
        fm
          ..linkId = 'l1'
          ..paperId = 'p-lipid'
          ..watcherId = id == 'INVITE' ? 'w1' : null;
        f.router.push('/s/$id');
        await play(tester, 3);
        expect(where(f), '/s/$id');
        expect(tester.takeException(), isNull);
        f.router.pop();
        await play(tester, 2);
      }
      f.router.push('/s/ADDFAM');
      await play(tester, 2);
      await _type(tester, 'Mummy');
      await _tap(tester, find.text(FamCopy.makeCode));
      await play(tester, 3);
      expect(where(f), '/s/ADDFAM-code');
      expect(tester.takeException(), isNull);
    });
  }
  test('FM-03 a code as it arrives: any case, spaces and dashes', () {
    expect(famCode('abcd-2345'), 'ABCD2345');
    expect(famCode(' ab cd 23 45 '), 'ABCD2345');
    expect(famCode('ABCD–2345'), 'ABCD2345');
  });

  test('FM-02 the suggestion: an adult you booked for, most visits first; never a child, never someone invited', () {
    const teen = Person(id: 'p-teen', name: 'Rohan Sharma', relation: 'child', birthYear: 2011, age: 15);
    const papa = Person(id: 'p-papa', name: 'Suresh Sharma', relation: 'father', birthYear: 1966, age: 60);
    Visit v(String id, Person p) =>
        visitOf(ashaRao(), DateTime.utc(2026, 11, 20, 5), id: id, personId: p.id, name: p.name);
    final visits = [v('a', teen), v('b', teen), v('c', teen), v('d', _ba), v('e', _ba), v('f', papa)];
    expect(famSuggestion([teen, _ba, papa], visits, null, bookNow)?.$1.id, _ba.id);
    expect(famSuggestion([teen, _ba, papa], visits, null, bookNow)?.$2, 2);
    final invited = FamView(
      today: herDay,
      lookOutFor: const [FamLink(id: 'l', name: 'kamla sharma', relation: FamRelation.other, active: false)],
    );
    expect(famSuggestion([teen, _ba, papa], visits, invited, bookNow)?.$1.id, papa.id);
    expect(famSuggestion([teen], visits, null, bookNow), isNull);
  });

  test('fam not switched on: a write says so in words, never an error', () {
    expect(famRefusal(FamService.off), FamCopy.soonLine);
    expect(famRefusal('not_found'), FamCopy.notFound);
    expect(famRefusal('something odd'), FamCopy.notSaved);
  });
  // ---- WEEKLY: the week in one place (FW-01 … FW-05) --------------------------------------------------------------
  FamWeek week() => FamWeek(
    from: herDay.subtract(const Duration(days: 6)),
    today: herDay,
    people: [
      FamWeekPerson(
        id: 'l1',
        name: 'Papa',
        relation: FamRelation.father,
        shares: const {FamShare.okay, FamShare.visits, FamShare.records},
        okayDays: 5,
        visitsSeen: 1,
        next: (at: DateTime.utc(2026, 12, 2, 5), doctor: 'Anand Mehta'),
        papersAdded: 2,
      ),
      FamWeekPerson(
        id: _ba.id,
        name: _ba.name,
        relation: FamRelation.grandmother,
        managed: true,
        visitsSeen: 0,
        meds: MedsView(today: herDay, day: MedDay.defaults, medicines: const [], doses: const []),
        papersAdded: 0,
      ),
    ],
  );

  _journey('J-201 FW-01: Fam → the week: each person in counts only, then their own page', (tester) async {
    final fam = FakeFamService(lookOutFor: const [_papa], member_: _papaWithPaper())..week = week();
    final f = await _open(tester, fam: fam, book: _bookedForBa(), meds: _baMeds());
    await _toFam(tester, f);
    await _tap(tester, find.text(WeeklyCopy.title));
    await play(tester, 3);
    expect(where(f), '/s/WEEKLY');
    expect(fam.calls.where((c) => c == 'weekly').length, 1, reason: 'one look a reading, in their who looked');
    expect(find.text(WeeklyCopy.okay(5)), findsOneWidget);
    expect(find.text(WeeklyCopy.seen(1)), findsOneWidget);
    expect(find.text(WeeklyCopy.papers(2)), findsOneWidget);
    expect(find.textContaining('Next: Anand Mehta'), findsOneWidget);
    await _visible(tester, find.text(WeeklyCopy.through));
    await _visible(tester, find.text(WeeklyCopy.noMeds));
    await _visible(tester, find.text(WeeklyCopy.asWas));
    for (final judging in ['good', 'bad', 'well done', 'missed', 'poor']) {
      expect(find.textContaining(RegExp(judging, caseSensitive: false)), findsNothing, reason: 'never a judging word');
    }
    await _tap(tester, find.text(WeeklyCopy.open('Papa')));
    await play(tester, 3);
    expect(where(f), '/s/MEMBER');
  });

  _journey('J-201 FW-04: nobody yet says so with Add someone; unread says Try again', (tester) async {
    final fam = FakeFamService()..week = FamWeek(from: herDay.subtract(const Duration(days: 6)), today: herDay);
    final f = await _open(tester, fam: fam);
    await _toFam(tester, f);
    await _tap(tester, find.text(WeeklyCopy.title));
    await play(tester, 3);
    expect(find.text(WeeklyCopy.nobody), findsOneWidget);
    fam
      ..week = null
      ..loads = false;
    LiveWorld.read(tester.element(find.byType(LiveFamWeekly)))!.fam!.week = null;
    f.router.pop();
    await play(tester, 2);
    await _tap(tester, find.text(WeeklyCopy.title));
    await play(tester, 3);
    expect(find.text('Try again'), findsOneWidget);
  });
}
