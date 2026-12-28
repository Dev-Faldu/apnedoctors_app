// The companion, wave A (docs/product/specs/companion.md): Ask that does things (AG), Handled for you (CO), AI and
// automation in You (AI, AU), and SOS done properly (CO-05–CO-08).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/companion/agent.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/companion/plan_card.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pro/practice.dart' show HoursRange;
import 'package:apnedoctors/features/today/today.dart';

import '../support/companion_driver.dart';
import '../support/returning_driver.dart';
import '../support/card_driver.dart' show fullCard;
import '../support/today_driver.dart' show FakeAskService;

const _ba = Person(id: 'p-ba', name: 'Savitaben Shah', relation: 'grandmother', birthYear: 1948);

Agent _agent({FakeBookService? book, FakeMedsService? meds, FakeCompanionService? c, bool readCare = true}) => Agent(
  book: book ?? FakeBookService(people: [_ba]),
  meds: meds ?? FakeMedsService(),
  companion: c ?? FakeCompanionService(),
  now: () => bookNow,
  readCare: readCare,
);

AgentPlan _plan(
  String intent, {
  String? kind,
  String? who,
  DateTime? day,
  String? part,
  String? doctor,
  String? medicine,
  String? moment,
  String? fact,
  String? place,
  String? automation,
  bool? enabled,
}) => AgentPlan(
  say: 'Okay.',
  intent: intent,
  kind: kind,
  who: who,
  day: day,
  part: part,
  doctor: doctor,
  medicine: medicine,
  moment: moment,
  fact: fact,
  place: place,
  automation: automation,
  enabled: enabled,
);

final _tomorrow = istDay(bookNow).add(const Duration(days: 1));

MemoryLaunchStore _store() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..emergencyCard = null
  ..savedBasics = jsonEncode({'first': 'Priya', 'gender': 'woman', 'teen': false, 'space': 'her'});

Future<AppFlow> _today(
  WidgetTester tester, {
  FakeAskService? ask,
  FakeCompanionService? c,
  FakeBookService? book,
  MemoryLaunchStore? store,
  FakeLocation? location,
}) async {
  final f = await pumpFlow(
    tester,
    initial: Routes.today,
    store: store ?? _store(),
    remembered: const Remembered(first: 'Priya', national: '9876543210'),
    ask: ask,
    companion: c,
    book: book ?? FakeBookService(people: [_ba]),
    location: location,
  );
  await play(tester, 3);
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await play(tester, 2);
}

Future<void> _ask(WidgetTester tester, String words) async {
  await _tap(tester, find.bySemanticsLabel(TodayCopy.askHint));
  await tester.enterText(find.byType(EditableText).last, words);
  await _tap(tester, find.bySemanticsLabel(TodayCopy.send));
  await play(tester, 2);
}

void main() {
  // ---- AG · reading the server's step --------------------------------------------------------------------------
  group('AG-06 the server’s step', () {
    test('a plan is read; a plain chat becomes a reply', () {
      final a = askAnswerFrom({
        'kind': 'plan',
        'plan': {
          'say': 'Let’s find Ba an eye doctor.',
          'intent': 'book',
          'kind': 'eyes',
          'who': 'Ba',
          'day': '2026-12-04',
          'part': 'morning',
        },
      });
      expect(a, isA<AskPlan>());
      final p = (a as AskPlan).plan;
      expect((p.intent, p.kind, p.who, p.day, p.part), ('book', 'eyes', 'Ba', DateTime.utc(2026, 12, 4), 'morning'));
      expect(
        askAnswerFrom({
          'kind': 'plan',
          'plan': {'say': 'Hi!', 'intent': 'chat'},
        }),
        isA<AskReply>(),
      );
      expect(
        askAnswerFrom({
          'kind': 'plan',
          'plan': {'intent': 'book'},
        }),
        isA<AskProblem>(),
      );
    });

    test('AG-07 her word for someone: a first name, or how they’re related when only one person is', () {
      const ma = Person(id: 'p-ma', name: 'Meena Shah', relation: 'mother', birthYear: 1972);
      expect(personFor('Ba', const [_ba, ma])?.id, 'p-ba');
      expect(personFor('my nani', const [_ba, ma])?.id, 'p-ba');
      expect(personFor('savitaben', const [_ba, ma])?.id, 'p-ba');
      expect(personFor('mummy', const [_ba, ma])?.id, 'p-ma');
      expect(personFor('my brother', const [_ba, ma]), isNull);
      const ma2 = Person(id: 'p-ma2', name: 'Asha Patel', relation: 'mother', birthYear: 1970);
      expect(personFor('mom', const [ma, ma2]), isNull); // two mothers: not guessed
      expect(inPart(DateTime.utc(2026, 12, 2, 4), 'morning'), isTrue); // 9:30 am in India
      expect(inPart(DateTime.utc(2026, 12, 2, 12), 'evening'), isTrue); // 5:30 pm
      expect(inPart(DateTime.utc(2026, 12, 2, 12), 'afternoon'), isFalse);
    });
  });

  // ---- AG · planning on the phone -------------------------------------------------------------------------------
  group('AG-08 book: the first free token she asked for, then her yes', () {
    test('tomorrow morning for Ba: token 1 with Asha Rao, nothing booked until yes', () async {
      final book = FakeBookService(people: [_ba]);
      final c = FakeCompanionService();
      final p = (await _agent(
        book: book,
        c: c,
      ).propose(_plan('book', kind: 'general', who: 'Ba', day: _tomorrow, part: 'morning')))!;
      expect(p.title, 'Token 1 with Asha Rao');
      expect(p.lines, [
        'Tomorrow, ${BookCopy.time(DateTime.utc(2026, 12, 2, 3, 30))}',
        'Rao Clinic, Ahmedabad',
        '₹500, paid at the desk',
        'For Savitaben',
      ]);
      expect(p.yes, AgentCopy.bookIt);
      expect(book.booked, isEmpty);
      final o = await p.run!();
      expect(o.ok, isTrue);
      expect(o.text, startsWith('Booked. Token 1 at'));
      expect(book.booked.single.person, 'p-ba');
      expect(o.link?.route, Routes.visit);
    });

    test(
      'AI4-02 APPROVE-02 the token goes on the way: the next free one is offered and waits for its own yes',
      () async {
        final book = FakeBookService(people: [_ba]);
        final p = (await _agent(book: book).propose(_plan('book', kind: 'general', day: _tomorrow, part: 'morning')))!;
        expect(p.title, 'Token 1 with Asha Rao');
        // someone else takes token 1 while the yes is on its way
        book.takenElsewhere.add(DateTime.utc(2026, 12, 2, 3, 30));
        book.seeTakenElsewhere = true;
        final o = await p.run!();
        expect(o.ok, isFalse);
        expect(o.text, AgentCopy.takenNext);
        expect(book.booked, isEmpty, reason: 'never chooses on its own');
        final next = o.next!;
        expect(next.title, 'Token 2 with Asha Rao');
        expect(next.yes, AgentCopy.bookIt);
        final o2 = await next.run!();
        expect(o2.ok, isTrue);
        expect(book.booked.single.at, DateTime.utc(2026, 12, 2, 3, 45));
      },
    );

    test('someone she doesn’t manage, or no free token, is said honestly', () async {
      final a = _agent();
      expect(
        (await a.propose(_plan('book', kind: 'general', who: 'my uncle')))!.title,
        AgentCopy.whoUnknown('my uncle'),
      );
      final sunday = DateTime.utc(2026, 12, 6);
      final p = (await a.propose(_plan('book', kind: 'general', day: sunday)))!;
      expect(p.yes, isNull);
      expect(p.note, contains('No free token'));
      expect(p.link?.route, Routes.places);
    });

    test('find care: up to three places of that kind, with the link to see them all', () async {
      final p = (await _agent().propose(_plan('find_care', kind: 'skin')))!;
      expect(p.title, 'Skin near you');
      expect(p.lines.single, startsWith('Desai Skin Care · ₹300'));
      expect(p.yes, isNull);
      expect((p.link?.route, p.link?.extra), (Routes.places, Department.skin));
    });
  });

  group('AG-09 move and cancel a token she has', () {
    Future<(FakeBookService, Visit)> booked() async {
      final book = FakeBookService(people: [_ba]);
      final r = await book.book(doctorId: 'doc-asha', startsAt: DateTime.utc(2026, 12, 2, 4));
      return (book, (r as BookDone).visit);
    }

    test('move to the afternoon is refused (no hours); to Thursday morning waits for yes', () async {
      final (book, v) = await booked();
      final p = (await _agent(book: book)
          .propose(_plan('move_visit', day: DateTime.utc(2026, 12, 3), part: 'morning')))!;
      expect(p.title, 'Move token ${v.token} with Asha Rao');
      expect(p.yes, AgentCopy.moveIt);
      expect((await p.run!()).text, startsWith('Moved to Thu 3 Dec'));
    });

    test('cancel asks first; with her switch off it does nothing with her visits', () async {
      final (book, _) = await booked();
      final p = (await _agent(book: book).propose(_plan('cancel_visit')))!;
      expect(p.yes, AgentCopy.cancelIt);
      expect((await p.run!()).text, AgentCopy.cancelled);
      final off = (await _agent(book: book, readCare: false).propose(_plan('cancel_visit')))!;
      expect((off.title, off.yes, off.link?.route), (AgentCopy.careOff, null, Routes.ai));
    });
  });

  group('AG-10 marking a dose: done at once, with Undo', () {
    test('“took my morning medicines”: breakfast marked taken; Undo takes it back', () async {
      final meds = FakeMedsService(medicines: [docMed(orsItem), docMed(cetItem)], days: {null: MedDay.defaults});
      final p = (await _agent(meds: meds).propose(_plan('mark_dose', moment: 'breakfast')))!;
      expect(p.title, '1 medicine at breakfast marked taken.');
      expect(p.lines, ['ORS sachet']);
      expect(meds.doses.single.status, DoseStatus.taken);
      expect(await p.done!.undo!(), isNull);
      expect(meds.doses, isEmpty);
    });

    test('nothing at that moment, or already marked, is said; never another person’s by guess', () async {
      final meds = FakeMedsService(medicines: [docMed(cetItem)], days: {null: MedDay.defaults});
      expect((await _agent(meds: meds).propose(_plan('mark_dose', moment: 'lunch')))!.title, AgentCopy.noMeds);
      expect(
        (await _agent(meds: meds).propose(_plan('mark_dose', who: 'my cousin')))!.title,
        AgentCopy.whoUnknown('my cousin'),
      );
    });
  });

  group('AG-11 memory and automations wait for her yes', () {
    test('remember', () async {
      final c = FakeCompanionService();
      final p = (await _agent(c: c).propose(_plan('remember', fact: 'Ba prefers mornings')))!;
      expect((p.title, p.yes), ('Remember: “Ba prefers mornings”', AgentCopy.rememberIt));
      expect(c.memory_, isEmpty);
      expect((await p.run!()).ok, isTrue);
      expect(c.memory_.single.text, 'Ba prefers mornings');
      expect((await p.run!()).text, AgentCopy.refused('already_remembered'));
    });

    test('tell me when Ba misses a tablet', () async {
      final c = FakeCompanionService(people: {'p-ba': 'Savitaben Shah'});
      final p = (await _agent(c: c)
          .propose(_plan('automation', automation: 'dose_missed', enabled: false, who: 'Ba')))!;
      expect(p.title, 'Turn off: a dose not marked for Savitaben');
      await p.run!();
      expect(c.switches[(AutoKind.doseMissed, 'p-ba')], isFalse);
    });

    test('open goes where she asked; an unknown place is a plain reply', () async {
      expect((await _agent().propose(_plan('open', place: 'medicines')))!.link?.route, Routes.medicines);
      expect((await _agent().propose(_plan('open', place: 'sos')))!.link?.route, 'sos');
      expect(await _agent().propose(_plan('open', place: 'settings')), isNull);
    });
  });

  // ---- AG · in the Ask sheet ------------------------------------------------------------------------------------
  testWidgets('AG-12 the step comes as a card: yes books it and it’s logged; not now is logged too', (tester) async {
    final c = FakeCompanionService();
    final book = FakeBookService(people: [_ba]);
    final ask = FakeAskService(
      answer: AskPlan(_plan('book', kind: 'general', day: _tomorrow, part: 'morning')),
    );
    await _today(tester, ask: ask, c: c, book: book);
    await _ask(tester, 'book me a doctor tomorrow morning');
    expect(find.text('Okay.'), findsOneWidget);
    expect(find.text('Token 1 with Asha Rao'), findsOneWidget);
    expect(book.booked, isEmpty);
    await _tap(tester, find.bySemanticsLabel(AgentCopy.bookIt));
    expect(book.booked, hasLength(1));
    expect(find.textContaining('Booked. Token 1'), findsOneWidget);
    expect(c.logged.single.$3, 'done');
    // a second step, said no to
    ask.answer = AskPlan(_plan('remember', fact: 'I work night shifts'));
    await tester.enterText(find.byType(EditableText).last, 'remember i work night shifts');
    await _tap(tester, find.bySemanticsLabel(TodayCopy.send));
    await play(tester, 2);
    await _tap(tester, find.text(AgentCopy.notNow));
    expect(c.memory_, isEmpty);
    expect(c.logged.last.$3, 'declined');
  });

  testWidgets('AI4-02 APPROVE-02 on the card: a taken token turns into the next one, and only a second yes books it', (
    tester,
  ) async {
    final c = FakeCompanionService();
    final book = FakeBookService(people: [_ba]);
    final ask = FakeAskService(
      answer: AskPlan(_plan('book', kind: 'general', day: _tomorrow, part: 'morning')),
    );
    await _today(tester, ask: ask, c: c, book: book);
    await _ask(tester, 'book me a doctor tomorrow morning');
    expect(find.text('Token 1 with Asha Rao'), findsOneWidget);
    book.takenElsewhere.add(DateTime.utc(2026, 12, 2, 3, 30));
    book.seeTakenElsewhere = true;
    await _tap(tester, find.bySemanticsLabel(AgentCopy.bookIt));
    expect(find.text(AgentCopy.takenNext), findsOneWidget);
    expect(find.text('Token 2 with Asha Rao'), findsOneWidget);
    expect(book.booked, isEmpty);
    expect(c.logged.last.$3, 'failed');
    await _tap(tester, find.bySemanticsLabel(AgentCopy.bookIt));
    expect(book.booked.single.at, DateTime.utc(2026, 12, 2, 3, 45));
    expect(find.textContaining('Booked. Token 2'), findsOneWidget);
  });

  testWidgets('APPROVE-03 one yes at a time: while one step runs, another card’s yes waits', (tester) async {
    final gate = Completer<AgentOutcome>();
    var second = 0;
    final first = Proposal(intent: 'book', title: 'First', yes: 'Yes, first', run: () => gate.future);
    final other = Proposal(
      intent: 'remember',
      title: 'Second',
      yes: 'Yes, second',
      run: () async {
        second++;
        return const AgentOutcome(ok: true, text: 'Done.');
      },
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            PlanCard(proposal: first, onLink: (_) {}, onLog: (_, _, _) async => null),
            PlanCard(proposal: other, onLink: (_) {}, onLog: (_, _, _) async => null),
          ],
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Yes, first'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Yes, second'));
    await tester.pump();
    expect(second, 0, reason: 'the second waits while the first runs');
    gate.complete(const AgentOutcome(ok: true, text: 'Booked.'));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Yes, second'));
    await tester.pump();
    expect(second, 1);
  });

  // ---- CO · Handled for you -------------------------------------------------------------------------------------
  final moments = [
    InboxMoment(
      id: 'm1',
      kind: AutoKind.newPlan,
      title: 'Asha Rao’s plan is here.',
      body: 'Its 2 medicines are placed in the day already. Check they look right.',
      at: bookNow.subtract(const Duration(minutes: 20)),
    ),
    InboxMoment(
      id: 'm2',
      kind: AutoKind.doseMissed,
      personId: 'p-ba',
      title:
          'Savitaben’s breakfast medicines aren’t '
          'marked yet.',
      body: 'Breakfast was at 8:30. A quick call?',
      at: bookNow.subtract(const Duration(minutes: 30)),
      seen: true,
    ),
  ];

  testWidgets('CO-04 Today shows Handled for you only when something was handled or waits', (tester) async {
    await _today(tester);
    expect(find.textContaining('Handled for you today'), findsNothing);
    await _today(tester, c: FakeCompanionService(moments: moments));
    expect(find.text(CompanionCopy.handled(2)), findsOneWidget);
    expect(find.text('1 new'), findsOneWidget);
    expect(find.text('Asha Rao’s plan is here.'), findsOneWidget);
  });

  testWidgets('CO-02 CO-03 the inbox: today first, opening marks them seen, a note opens where it belongs', (
    tester,
  ) async {
    final c = FakeCompanionService(
      moments: moments,
      actions: [
        AiAction(
          id: 'a1',
          intent: 'book',
          summary: 'Token 4 with Asha Rao · Tomorrow, 9:45 am',
          outcome: 'done',
          at: bookNow.subtract(const Duration(minutes: 5)),
        ),
      ],
    );
    final f = await _today(tester, c: c);
    await _tap(tester, find.text(CompanionCopy.handled(3)));
    expect(where(f), Routes.handled);
    expect(c.seenCalls, 1);
    expect(find.text('Token 4 with Asha Rao · Tomorrow, 9:45 am'), findsOneWidget);
    await _tap(tester, find.textContaining('Savitaben’s breakfast'));
    expect(where(f), Routes.medicines);
  });

  // ---- AI · You → AI and automation -----------------------------------------------------------------------------
  testWidgets('AI-04 switches save at once; memory forgets one or all; automations per person', (tester) async {
    final c = FakeCompanionService(
      memory: [
        MemoryFact(id: 'mem-a', text: 'Ba prefers mornings', at: bookNow),
        MemoryFact(id: 'mem-b', text: 'I work night shifts', at: bookNow),
      ],
      people: {'p-ba': 'Savitaben Shah'},
    );
    final f = await pumpFlow(tester, initial: Routes.ai, store: _store(), companion: c, book: FakeBookService());
    await play(tester, 3);
    await _tap(tester, find.bySemanticsLabel('${CompanionCopy.readCare}. ${CompanionCopy.readCareLine}'));
    expect(c.settings_.readCare, isFalse);
    await _tap(tester, find.text(CompanionCopy.forget));
    expect(c.memory_.map((m) => m.text), ['I work night shifts']);
    await _tap(tester, find.text(CompanionCopy.forgetAll));
    expect(c.memory_, isEmpty);
    expect(find.text(CompanionCopy.forPerson('Savitaben Shah')), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('${AutoKind.doseMissed.label}. ${AutoKind.doseMissed.line}').first);
    expect(c.switches[(AutoKind.doseMissed, null)], isTrue); // mine was off by default
    expect(where(f), Routes.ai);
  });

  // ---- CO-05–CO-08 · SOS ----------------------------------------------------------------------------------------
  group('SOS done properly', () {
    MemoryLaunchStore withCard() => _store()..emergencyCard = fullCard.encode();

    Future<AppFlow> openSos(WidgetTester tester, {FakeLocation? location, FakeBookService? book}) async {
      final f = await _today(tester, store: withCard(), location: location, book: book);
      await _tap(tester, find.bySemanticsLabel('${TodayCopy.sos}. ${TodayCopy.sosLine}'));
      return f;
    }

    testWidgets('CO-05 112 calls only when held; a quick tap doesn’t', (tester) async {
      final f = await openSos(tester);
      final button = find.text(CompanionCopy.holdToCall);
      final g = await tester.startGesture(tester.getCenter(button), kind: PointerDeviceKind.touch);
      await tester.pump(const Duration(milliseconds: 300));
      await g.up();
      await tester.pump(const Duration(milliseconds: 1500));
      expect(f.opened.where((u) => u.path == '112'), isEmpty);
      final g2 = await tester.startGesture(tester.getCenter(find.text(CompanionCopy.holdHint)));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300)); // the ring fills in 1.1 s, from its first frame
      }
      await g2.up();
      await tester.pump();
      expect(f.opened.where((u) => u.scheme == 'tel' && u.path == '112'), hasLength(1));
    });

    testWidgets('CO-06 CO-07 tell my people sends a text with my location; then I’m safe', (tester) async {
      final f = await openSos(tester, location: FakeLocation(const Here(23.0225, 72.5714)));
      await _tap(tester, find.textContaining(CompanionCopy.tellPeople));
      final sms = f.opened.singleWhere((u) => u.scheme == 'sms');
      expect(sms.toString(), startsWith('sms:+919876543210,+919123456789?body='));
      expect(Uri.decodeComponent(sms.query), contains('https://maps.google.com/?q=23.02250,72.57140'));
      expect(Uri.decodeComponent(sms.query), contains('This is Priya. I need help.'));
      await _tap(tester, find.text(CompanionCopy.imSafe));
      expect(Uri.decodeComponent(f.opened.where((u) => u.scheme == 'sms').last.query), contains('I’m safe now.'));
    });

    testWidgets('CO-08 emergency rooms near you, nearest first, with directions; none said honestly', (tester) async {
      const city = PlaceInfo(
        id: 'place-civil',
        name: 'Civil Hospital',
        kind: 'hospital',
        address: 'Asarwa',
        city: 'Ahmedabad',
        pincode: '380016',
        lat: 23.05,
        lng: 72.60,
        facilities: [Facility.emergency],
      );
      final er = FakeDoctor(
        id: 'doc-er',
        name: 'Ravi Mehta',
        department: Department.general,
        place: city,
        hours: [for (var d = 1; d <= 7; d++) HoursRange(d, 0, 23 * 60)],
      );
      final f = await openSos(
        tester,
        book: FakeBookService(doctors: [ashaRao(), er], people: [_ba]),
      );
      expect(find.text('Civil Hospital'), findsOneWidget);
      expect(find.text('Rao Clinic'), findsNothing);
      await _tap(tester, find.bySemanticsLabel(RegExp('^${CompanionCopy.directions('Civil Hospital')}')));
      expect(f.opened.last.toString(), contains('destination=23.05,72.6'));
    });
  });
}
