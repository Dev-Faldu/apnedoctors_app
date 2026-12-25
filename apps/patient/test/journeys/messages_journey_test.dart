// Journeys J-180 … J-184: messages with your doctor (MSG) in the real app, through the production routes, against the
// stand-in that keeps the server's rules (FakeBookService). From Care to a doctor who has seen you: written with the
// three prompts and sent as typed; crisis words show the numbers first; a doctor not taking messages, or late past
// their own time, offers a visit; nobody seen yet says so; and the doctor's side: her switch, the conversation in her
// inbox by the visit's name, her reply typed by her.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep, ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';
import '../support/review_driver.dart';
import 'pro_journey_test.dart' show tuesdayTokens;

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

/// Seen by Asha Rao two days ago.
Visit _seen() => visitOf(ashaRao(), bookNow.subtract(const Duration(days: 2)), status: VisitStatus.done);

Future<AppFlow> _open(
  WidgetTester tester, {
  required FakeBookService book,
  Size size = const Size(390, 844),
  double text = 1,
}) async {
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..onboardingStep = 'done'
      ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': 'woman', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: text,
    book: book,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya')),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  return f;
}

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

/// Today → Care → Messages with your doctors.
Future<void> _toMessages(WidgetTester tester, AppFlow f) async {
  f.router.push('/s/CARE');
  await play(tester, 2);
  await _tap(tester, find.text(MsgCopy.title));
  await play(tester, 1);
  expect(where(f), '/s/MSG');
}

void main() {
  _journey('J-180 from Care: written with the three prompts, sent once as typed; the reply read, Seen', (tester) async {
    final book = FakeBookService(visits: [_seen()])..takesMessages[ashaRao().id] = 24;
    final f = await _open(tester, book: book);
    await _toMessages(tester, f);
    expect(find.text(MsgCopy.takes(24)), findsOneWidget);
    await _tap(tester, find.text('Asha Rao'));
    await play(tester, 1);
    expect(where(f), '/s/MSG-one');
    expect(find.text(MsgCopy.noneYet), findsOneWidget);
    await _tap(tester, find.text(MsgCopy.helpWrite));
    await tester.enterText(find.widgetWithText(TextField, MsgCopy.happeningHint), 'The rash spread to my arm');
    await tester.enterText(find.widgetWithText(TextField, MsgCopy.sinceHint), 'yesterday evening');
    await tester.enterText(find.widgetWithText(TextField, MsgCopy.writeTo('Asha Rao')), 'Should I come in?');
    await tester.pump();
    await _tap(tester, find.bySemanticsLabel(MsgCopy.send));
    await _tap(tester, find.bySemanticsLabel(MsgCopy.send));
    expect(book.msgSent.map((m) => m.text), [
      'What’s happening: The rash spread to my arm\nSince when: yesterday evening\nShould I come in?',
    ], reason: 'sent once, as typed, with the prompts as the doctor reads them');
    expect(find.textContaining('Should I come in?'), findsOneWidget);
    // the doctor replies; the next read shows it, and her side sees it read
    final thread = (await book.doctorMsgs()).threads.single;
    await book.doctorMsgThread(thread.id);
    await book.doctorReply(thread.id, 'Come in tomorrow at 10:30.');
    await play(tester, 23);
    expect(find.text('Come in tomorrow at 10:30.'), findsOneWidget);
    expect(find.text(MsgCopy.seen), findsOneWidget, reason: 'she opened it before replying');
  });

  _journey('J-181 crisis words show the numbers first; then it can be sent too', (tester) async {
    final book = FakeBookService(visits: [_seen()])..takesMessages[ashaRao().id] = 48;
    final f = await _open(tester, book: book);
    await _toMessages(tester, f);
    await _tap(tester, find.text('Asha Rao'));
    await tester.enterText(find.widgetWithText(TextField, MsgCopy.writeTo('Asha Rao')), 'I want to end my life');
    await tester.pump();
    await _tap(tester, find.bySemanticsLabel(MsgCopy.send));
    expect(book.msgSent, isEmpty, reason: 'nothing goes before the numbers');
    expect(find.text(MsgCopy.crisisFirst), findsOneWidget);
    await _tap(tester, find.text('Call 14416'));
    expect(f.opened.last, Uri(scheme: 'tel', path: '14416'));
    await _tap(tester, find.text(MsgCopy.sendAnyway('Asha Rao')));
    expect(book.msgSent.single.text, 'I want to end my life');
  });

  _journey('J-182 not taking messages, or late past their own time: a visit, one tap (MSG-01)', (tester) async {
    final book = FakeBookService(visits: [_seen()]);
    final f = await _open(tester, book: book);
    await _toMessages(tester, f);
    expect(find.text(MsgCopy.notTaking), findsOneWidget);
    await _tap(tester, find.text('Asha Rao'));
    expect(find.text(MsgCopy.notTakingLine), findsOneWidget);
    expect(find.widgetWithText(TextField, MsgCopy.writeTo('Asha Rao')), findsNothing);
    // she starts taking them; a message sent two days ago, unanswered past her day
    book.takesMessages[ashaRao().id] = 24;
    book.msgThreads[(person: null, doctor: ashaRao().id)] = [
      Msg(id: 'old', fromDoctor: false, text: 'Still itchy', at: bookNow.subtract(const Duration(days: 2))),
    ];
    await play(tester, 23);
    expect(find.text(MsgCopy.noReply('Asha Rao', 24)), findsOneWidget);
    await _tap(tester, find.text(MsgCopy.bookVisit));
    await play(tester, 1);
    expect(where(f), '/s/F5');
  });

  _journey('J-183 nobody has seen you yet: Find a doctor; both phone sizes at 200%', (tester) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      final f = await _open(tester, book: FakeBookService(), size: size, text: 2);
      f.router.push('/s/MSG');
      await play(tester, 2);
      await tester.scrollUntilVisible(find.text(MsgCopy.noDoctors), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(MsgCopy.noDoctors), findsOneWidget);
      await _tap(tester, find.text(MsgCopy.findDoctor));
      await play(tester, 1);
      expect(where(f), '/s/F3');
      expect(tester.takeException(), isNull);
    }
  });

  _journey('J-184 the doctor: takes messages, reads Priya by her visit name, replies in her own words', (tester) async {
    final book = FakeBookService(visits: [_seen()], day: tuesdayTokens(), now: bookNow);
    final f = await pumpFlow(
      tester,
      restore: true,
      signedIn: true,
      store: MemoryLaunchStore()
        ..openedBefore = true
        ..proKind = 'doctor'
        ..savedBasics = jsonEncode({'first': 'Asha', 'full': 'Asha Rao', 'gender': 'woman', 'teen': false}),
      porcelainHome: true,
      pro: FakeProService(app: doctorApp(status: ProStatus.approved)),
      doctor: FakeDoctorService(),
      book: book,
    );
    await play(tester, 2);
    await _tap(tester, find.text(LiveProWords.yesGo));
    await play(tester, 2);
    expect(where(f), '/s/P5');
    await _tap(tester, find.bySemanticsLabel(RegExp('^Inbox')));
    await play(tester, 2);
    expect(where(f), '/s/INBOX');
    await _tap(tester, find.text(MsgCopy.takeMessages));
    await play(tester, 1);
    expect(book.takesMessages[ashaRao().id], 48);
    await _tap(tester, find.text(MsgCopy.hours(24)));
    await play(tester, 1);
    expect(book.takesMessages[ashaRao().id], 24);
    // Priya writes; it arrives with the next read, by her visit name
    expect(await book.msgSend(ashaRao().id, 'Still itchy'), isNull);
    await play(tester, 30);
    await _tap(tester, find.text('Priya Sharma'));
    await play(tester, 1);
    expect(where(f), '/s/INBOX-msg');
    expect(find.text('Still itchy'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, MsgCopy.replyHint), 'Keep it dry; see me if it spreads.');
    await tester.pump();
    await _tap(tester, find.bySemanticsLabel(MsgCopy.reply));
    expect(book.replies.single.$2, 'Keep it dry; see me if it spreads.');
    expect(find.text('Keep it dry; see me if it spreads.'), findsOneWidget);
  });
}
