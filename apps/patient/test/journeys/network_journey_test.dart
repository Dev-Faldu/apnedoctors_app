// Journeys J-87 … J-92: the network (deep 20) in the real app, through the production routes, against a network that
// keeps the server's own rules (MemoryNetworkService). The founder, 2026-12-23: "All the pro once can form grps or dm …
// so that if one patient have some diffent problem then they can reach out directly to this doctor … transfer", and
// "Patients cannot talk to other patients". A doctor messages someone verified (a patient's details stopped on the phone
// and at the server), makes a group, refers someone they saw today; nothing reaches the other doctor before the
// patient's yes; the patient says yes in Care; times come back; booking moves the referral on.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/network/network.dart';
import 'package:apnedoctors/features/network/network_memory.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';
import 'pro_journey_test.dart' show doctorStore, tuesdayTokens;

/// 10:00 am in India on Tuesday 1 December 2026 (the stand-ins' own day), running with the test's fake time.
Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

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

Future<void> _type(WidgetTester tester, String hint, String text) async {
  await tester.enterText(find.widgetWithText(TextField, hint).first, text);
  await tester.pump();
}

/// Asha Rao's own patients today, as the server knows them (the name check reads these).
const _patients = {'v-ravi': 'Ravi Patel', 'v-meera': 'Meera Joshi'};

/// Dr Asha Rao, approved, on her Tuesday, in the network as Anjali's sample (Bela, Kiran, a pharmacy, a lab).
Future<AppFlow> _doctor(
  WidgetTester tester,
  MemoryNetworkService net, {
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: doctorStore(),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
    doctor: FakeDoctorService(),
    book: FakeBookService(day: tuesdayTokens(), now: bookNow),
    network: net,
  );
  await play(tester, 2);
  await _tap(tester, find.text(LiveProWords.yesGo));
  await play(tester, 2);
  expect(where(f), '/s/P5');
  return f;
}

MemoryLaunchStore _priya() => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false});

Future<AppFlow> _patient(WidgetTester tester, MemoryNetworkService net, {FakeBookService? book}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: _priya(),
    porcelainHome: true,
    book: book ?? FakeBookService(),
    plan: FakePlanService(),
    network: net,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  f.router.push('/s/CARE');
  await play(tester, 2);
  return f;
}

/// A referral Dr Asha Rao sent to Priya, to a doctor the booking stand-in knows (Kiran Desai), at [status].
MemoryNetworkService _priyasReferral(RefStatus status) {
  final net = MemoryNetworkService(me: 'priya');
  final day = istDay(bookNow);
  net.hold(
    Referral(
      id: 'r-priya',
      status: status,
      why: 'A rash that hasn’t settled. A skin doctor should see it.',
      from: const RefDoctor(id: 'doc-asha', name: 'Asha Rao', title: 'General physician'),
      to: const RefDoctor(id: 'doc-kiran', name: 'Kiran Desai', title: 'Dermatologist', place: 'Desai Skin Clinic'),
      patientName: 'Priya Sharma',
      patientAge: 21,
      share: const {RefShare.reason},
      createdAt: bookNow.subtract(const Duration(hours: 1)),
      expiresAt: bookNow.add(const Duration(days: 7)),
      times: status == RefStatus.accepted ? [day.add(const Duration(days: 1, hours: 4, minutes: 45))] : const [],
    ),
  );
  return net;
}

void main() {
  _journey('J-87 a doctor messages someone verified; a patient\'s details never go in a message', (tester) async {
    final net = NetSample.pro(patientNames: _patients);
    final f = await _doctor(tester, net);

    // P5's network section → Messages: groups and people, the conversation with Bela
    await _tap(tester, find.text(NetWords.messages));
    expect(where(f), '/s/NET2');
    await play(tester, 1);
    expect(find.text(NetSample.groupTitle), findsOneWidget);
    await _tap(tester, find.text('Dr Bela Iyer'));
    expect(where(f), '/s/NET2-thread');
    await play(tester, 1);
    expect(find.textContaining('Tuesday and Thursday mornings'), findsOneWidget);

    // a phone number is stopped on the phone, before anything is sent
    await _type(tester, NetWords.writeHint, 'Her son is on 98250 12345');
    await _tap(tester, find.bySemanticsLabel(NetWords.send));
    expect(find.text(NetWords.patientDetails('phone')), findsOneWidget);
    // a patient's name the phone can't know is refused at the server, in the same words
    await _type(tester, NetWords.writeHint, 'Can you see Ravi Patel on Tuesday?');
    await _tap(tester, find.bySemanticsLabel(NetWords.send));
    expect(find.text(NetWords.patientDetails('name')), findsOneWidget);
    final before = (await net.read(NetSample.pairWithBela)).value!.messages.length;
    expect(before, 2, reason: 'nothing refused was kept');

    // a message without them goes, and reads back
    await _type(tester, NetWords.writeHint, 'I have two ear patients for Tuesday. Through referrals?');
    await _tap(tester, find.bySemanticsLabel(NetWords.send));
    await play(tester, 1);
    expect(find.text('I have two ear patients for Tuesday. Through referrals?'), findsOneWidget);
    expect((await net.read(NetSample.pairWithBela)).value!.messages.last.body, contains('two ear patients'));

    // a doctor's Inbox tab opens her inbox (lab values first), whose Doctors and partners row opens these messages
    f.router.go('/s/P5');
    await play(tester, 2);
    await _tap(tester, find.text('Inbox'));
    await play(tester, 2);
    expect(where(f), '/s/INBOX');
    await _tap(tester, find.text('Doctors and partners'));
    await play(tester, 2);
    expect(where(f), '/s/NET2');
  });

  _journey('J-88 a group for doctors: made, someone added, removed, left', (tester) async {
    final net = NetSample.pro(patientNames: _patients);
    final f = await _doctor(tester, net);
    await _tap(tester, find.text(NetWords.messages));
    await _tap(tester, find.text(NetWords.newGroup));
    expect(where(f), '/s/NET3');
    await _type(tester, NetWords.groupNameHint, 'ENT in Ahmedabad');
    await _tap(tester, find.text(NetWords.make));
    await play(tester, 1);
    expect(where(f), '/s/NET3-group');
    expect(find.text(NetWords.maker), findsOneWidget);

    // only the kinds it's for are offered: the pharmacy isn't
    await _tap(tester, find.text(NetWords.add));
    await play(tester, 1);
    expect(find.text('Shree Medicals'), findsNothing);
    await _tap(tester, find.text('Dr Bela Iyer'));
    await play(tester, 1);
    expect(find.text('Dr Bela Iyer'), findsOneWidget);
    final id = (await net.threads()).value!.firstWhere((t) => t.title == 'ENT in Ahmedabad').id;
    expect((await net.members(id)).value!.map((m) => m.person.name), contains('Bela Iyer'));

    await _tap(tester, find.text(NetWords.remove));
    await play(tester, 1);
    expect((await net.members(id)).value!.map((m) => m.person.name), isNot(contains('Bela Iyer')));
    await _tap(tester, find.text(NetWords.leave));
    await play(tester, 1);
    expect(find.text(NetWords.leftLine), findsOneWidget);
  });

  _journey('J-89 a doctor refers someone seen today; nothing reaches the other doctor before their yes', (
    tester,
  ) async {
    final net = NetSample.pro(patientNames: _patients);
    final f = await _doctor(tester, net);
    await _tap(tester, find.text(NetWords.refer));
    expect(where(f), '/s/NET5');
    await play(tester, 1);
    // only someone seen or in the room: Ravi (seen at 9:45), not Meera (checked in) or Kiran (booked)
    expect(find.text('Ravi Patel, 61'), findsOneWidget);
    expect(find.textContaining('Meera Joshi'), findsNothing);
    await _tap(tester, find.text('Ravi Patel, 61'));
    await _tap(tester, find.text(NetWords.referToPick));
    await play(tester, 1);
    expect(find.text('Shree Medicals'), findsNothing, reason: 'only doctors who take referrals');
    await _tap(tester, find.text('Dr Bela Iyer'));
    await play(tester, 1);
    await _type(tester, NetWords.referWhyHint, 'Ear pain for two weeks; please see him.');
    await _tap(tester, find.text(NetWords.shareWords[RefShare.reason]!));
    expect(find.text(NetWords.referSendLine('Ravi', 'Dr Bela Iyer')), findsOneWidget);
    await _tap(tester, find.text(NetWords.referSend('Ravi')));
    await play(tester, 1);
    expect(find.text(NetWords.referSent('Ravi')), findsOneWidget);

    final out = (await net.proReferrals()).value!.out.firstWhere((r) => r.patientName == 'Ravi Patel');
    expect((out.status, out.to.id), (RefStatus.waitingPatient, 'd-bela'));
    expect(out.share, {RefShare.reason}, reason: 'only what was ticked');
    // as Bela: nothing yet
    net.me = NetSample.bela.id;
    expect((await net.proReferrals()).value!.incoming.where((r) => r.id == out.id), isEmpty);
    net.me = NetSample.anjali.id;

    // the second tap on the same person to the same doctor is refused in words
    f.router.go('/s/P5');
    await play(tester, 2);
    await _tap(tester, find.text(NetWords.refer));
    await play(tester, 1);
    await _tap(tester, find.text('Ravi Patel, 61'));
    await _tap(tester, find.text(NetWords.referToPick));
    await play(tester, 1);
    await _tap(tester, find.text('Dr Bela Iyer'));
    await play(tester, 1);
    await _type(tester, NetWords.referWhyHint, 'Again.');
    await _tap(tester, find.text(NetWords.referSend('Ravi')));
    await play(tester, 1);
    expect(find.text(NetWords.referRefused('already_referred')), findsOneWidget);
  });

  _journey('J-90 a referral to you shows only what the patient said yes to; declining says why', (tester) async {
    final net = NetSample.pro(patientNames: _patients);
    final f = await _doctor(tester, net);
    await _tap(tester, find.text(NetWords.referrals));
    expect(where(f), '/s/NET6');
    await play(tester, 1);
    await _tap(tester, find.text('Rohan Patel, 34'));
    expect(where(f), '/s/NET6-in');
    await play(tester, 1);
    expect(find.text('“Itchy rash on both arms, worse at night”'), findsOneWidget);
    expect(find.text(NetWords.signedPlan), findsNothing, reason: 'the plan wasn\'t shared');
    await _tap(tester, find.text(NetWords.decline));
    await play(tester, 1);
    await _type(tester, NetWords.declineHint, 'I’m away till the 10th. Dr Kiran Desai can see him sooner.');
    await _tap(tester, find.text(NetWords.decline).last);
    await play(tester, 1);
    final r = (await net.proReferrals()).value!.incoming.firstWhere((x) => x.id == 'r-in');
    expect(r.status, RefStatus.declined);
    expect(r.declineReason, contains('away till the 10th'));
  });

  _journey('J-91 the patient\'s yes in Care: exactly what goes, then it moves on', (tester) async {
    final net = _priyasReferral(RefStatus.waitingPatient);
    final f = await _patient(tester, net);
    expect(find.text('Dr Asha Rao wants to refer you'), findsOneWidget);
    await _tap(tester, find.text('See what goes'));
    expect(where(f), '/s/REFYES');
    await play(tester, 1);
    final reason = find.text(NetWords.patientShare[RefShare.reason]!);
    await tester.scrollUntilVisible(reason, 120, scrollable: find.byType(Scrollable).first, maxScrolls: 20);
    expect(reason, findsOneWidget);
    expect(find.text(NetWords.patientShare[RefShare.plan]!), findsNothing);
    final never = find.text(NetWords.never(const RefDoctor(id: 'doc-asha', name: 'Asha Rao')));
    await tester.scrollUntilVisible(never, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 20);
    expect(never, findsOneWidget);
    await _tap(tester, find.text(NetWords.yes));
    await play(tester, 1);
    expect(where(f), '/s/REF');
    expect(find.text('With Dr Kiran Desai'), findsOneWidget);
    expect((await net.mine()).value!.single.status, RefStatus.waitingDoctor);
  });

  _journey('J-92 times offered: Book with that doctor, and the referral moves on to booked', (tester) async {
    final net = _priyasReferral(RefStatus.accepted);
    final book = FakeBookService();
    final f = await _patient(tester, net, book: book);
    await _tap(tester, find.text('To Dr Kiran Desai'));
    expect(where(f), '/s/REF');
    await play(tester, 1);
    await _tap(tester, find.text(NetWords.book));
    expect(where(f), '/s/F5');
    await play(tester, 1);
    final first = find.textContaining(RegExp(r'· \d+:\d+ (am|pm)'));
    await _tap(tester, first);
    await _tap(tester, find.textContaining('Take token'));
    await _tap(tester, find.text('Continue with Priya'));
    await _tap(tester, find.textContaining('Get token'));
    await play(tester, 1);
    expect(where(f), '/s/F8');
    expect(book.booked.single.doctor, 'doc-kiran');
    final r = (await net.mine()).value!.single;
    expect(r.status, RefStatus.booked);
    expect(r.bookedVisitId, isNotNull);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0)]) {
    _journey('J-93 the network in the real app at ${size.width.toInt()}×${size.height.toInt()}, text ${scale * 100}%', (
      tester,
    ) async {
      final f = await _doctor(
        tester,
        NetSample.pro(patientNames: _patients),
        size: size,
        t: scale,
      );
      for (final id in ['NET1', 'NET2', 'NET5', 'NET6']) {
        f.router.push('/s/$id');
        await play(tester, 2);
        expect(tester.takeException(), isNull, reason: id);
        f.router.pop();
        await play(tester, 1);
      }
    });
  }
}
