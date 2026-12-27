// G4 · Enter the code, in Porcelain (board SignCode). Case IDs: G4-01..05 (plan deep 01), GI-25..31, GI-34, GI-60..62,
// GI-66, GI-67.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/get_started/sms_code.dart';

import '../support/code_driver.dart';
import '../support/get_started_driver.dart';

Future<void> typeCode(WidgetTester tester, String code) async {
  final field = find.descendant(
    of: find.byType(CodeTiles, skipOffstage: false),
    matching: find.byType(EditableText, skipOffstage: false),
  );
  await tester.ensureVisible(field);
  await tester.pump();
  await tester.enterText(codeInput, code);
  await tester.pump();
}

String? lineText(WidgetTester tester) {
  final f = find.byKey(const ValueKey('code-line'));
  return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
}

void main() {
  group('G4 the screen', () {
    testWidgets('board SignCode: the question, the number it went to, Change, six empty tiles, step 2 of 5', (
      tester,
    ) async {
      await pumpCodeScreen(tester);
      expect(find.text(PzCodeCopy.question), findsOneWidget);
      expect(find.text(PzCodeCopy.sentTo(testPhone)), findsOneWidget);
      expect(find.text(PzCodeCopy.change), findsOneWidget);
      expect(find.bySemanticsLabel('Step 2 of 5'), findsOneWidget);
      expect(find.text(PzCodeCopy.resendIn(const Duration(seconds: 60))), findsOneWidget);
      expect(find.text(PzCodeCopy.callMe), findsNothing, reason: 'help waits 30 s (GI-28)');
      expect(tester.takeException(), isNull);
    });

    testWidgets('G6-01 Sign in: no step dots, and the same line for every number, account or not', (tester) async {
      await pumpCodeScreen(tester, door: Door.signIn);
      expect(find.bySemanticsLabel(RegExp('Step')), findsNothing);
      expect(find.text(PzCodeCopy.sentTo(testPhone)), findsOneWidget);
      expect(find.textContaining('account'), findsNothing);
    });

    testWidgets('GI-61 a screen reader hears one field, "6-digit code", and Change with the number', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpCodeScreen(tester);
      expect(find.bySemanticsLabel(PzCodeCopy.tiles), findsOneWidget);
      expect(find.bySemanticsLabel(PzCodeCopy.changeLabel(testPhone)), findsOneWidget);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      handle.dispose();
    });

    for (final (size, scale) in [
      (const Size(360, 640), 2.0),
      (const Size(390, 844), 2.0),
      (const Size(320, 568), 1.0),
    ]) {
      testWidgets('GI-60 ${size.width.toInt()}x${size.height.toInt()} at ${(scale * 100).toInt()}%: nothing clips', (
        tester,
      ) async {
        await pumpCodeScreen(
          tester,
          size: size,
          textScale: scale,
          sentAt: clock.now().subtract(const Duration(seconds: 40)),
        );
        await typeCode(tester, '482');
        expect(tester.takeException(), isNull);
        final row = tester.getRect(find.byType(CodeTiles));
        expect(row.right, lessThanOrEqualTo(size.width - 19));
      });
    }
  });

  group('G4 checking', () {
    testWidgets('it checks by itself on the sixth digit, once; verified, it says so and the account takes over', (
      tester,
    ) async {
      final v = FakeVerifier();
      var went = 0;
      final store = await pumpCodeScreen(tester, verifier: v, onVerified: () => went++);
      await typeCode(tester, '48291');
      expect(v.codes, isEmpty);
      await typeCode(tester, '482913');
      expect(v.codes, ['482913']);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.bySemanticsLabel(PzCodeCopy.verified), findsOneWidget);
      expect(store.pendingCode, isNull);
      expect(went, 0, reason: '"Verified" is seen first');
      await tester.pump(const Duration(milliseconds: 950));
      expect(went, 1);
      expect(v.codes, ['482913']);
    });

    testWidgets('while checking, the line says so and the tiles can\'t change', (tester) async {
      final v = FakeVerifier(hold: true);
      await pumpCodeScreen(tester, verifier: v);
      await typeCode(tester, '482913');
      expect(lineText(tester), PzCodeCopy.checking);
      expect(find.text(PzCodeCopy.change), findsNothing, reason: 'the number can\'t change mid-check');
      v.pending!.complete(const Verified());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('GI-25 wrong: "2 tries left", the tiles clear, the next code is checked', (tester) async {
      final v = FakeVerifier();
      await pumpCodeScreen(tester, verifier: v);
      await typeCode(tester, '111111');
      await tester.pump();
      expect(lineText(tester), PzCodeCopy.wrong(2));
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.widget<EditableText>(codeInput).controller.text, isEmpty);
      await typeCode(tester, '222222');
      await tester.pump();
      expect(lineText(tester), PzCodeCopy.wrong(1));
      await tester.pump(const Duration(milliseconds: 800));
      expect(v.codes, ['111111', '222222']);
    });

    testWidgets('GI-25 three wrong: out of tries, locked, a new code once the wait between codes is over', (
      tester,
    ) async {
      final sender = FakeSender(next: const CodeSent());
      final v = FakeVerifier();
      await pumpCodeScreen(tester, verifier: v, sender: sender);
      for (final code in ['111111', '222222', '333333']) {
        await typeCode(tester, code);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
      }
      expect(lineText(tester), PzCodeCopy.outOfTries);
      await typeCode(tester, '444444');
      expect(v.codes.length, 3, reason: 'locked tiles take nothing');
      final send = find.widgetWithText(CapsuleButton, PzCodeCopy.resend);
      expect(send, findsOneWidget);
      expect(tester.widget<CapsuleButton>(send).onPressed, isNull, reason: 'the minute between codes still runs');
    });

    testWidgets('G4-01 with two codes sent, a wrong one says to use the newest', (tester) async {
      await pumpCodeScreen(tester, sends: 2);
      await typeCode(tester, '111111');
      await tester.pump();
      expect(lineText(tester), PzCodeCopy.wrong(2, newest: true));
      await tester.pump(const Duration(milliseconds: 800));
    });

    testWidgets('GI-27 a rejected code older than its life is called expired, with Send a new code', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      await pumpCodeScreen(tester, sender: sender, sentAt: clock.now().subtract(const Duration(minutes: 2)));
      await typeCode(tester, '111111');
      await tester.pump();
      expect(lineText(tester), PzCodeCopy.expired);
      await tester.tap(find.widgetWithText(CapsuleButton, PzCodeCopy.resend));
      await tester.pump();
      expect(sender.calls.length, 1);
      expect(lineText(tester), PzCodeCopy.newCode);
    });

    testWidgets('GI-26 too many tries: the server\'s real wait', (tester) async {
      await pumpCodeScreen(tester, verifier: FakeVerifier(next: const VerifyWait(Duration(minutes: 12))));
      await typeCode(tester, '482913');
      await tester.pump();
      expect(lineText(tester), 'Too many tries. Try again in 12 minutes.');
    });

    testWidgets('GI-66 GI-67 can\'t reach us: says what to do, clears, and the same code can be tried again', (
      tester,
    ) async {
      final v = FakeVerifier(next: const VerifyFailed(SendCopy.unreachable));
      await pumpCodeScreen(tester, verifier: v);
      await typeCode(tester, '482913');
      await tester.pump();
      expect(lineText(tester), SendCopy.unreachable);
      expect(tester.widget<EditableText>(codeInput).controller.text, isEmpty);
      v.next = null;
      await typeCode(tester, '482913');
      await tester.pump();
      expect(v.codes, ['482913', '482913']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('G4-05 a held number: it says so and how to ask; no new code, no other ways', (tester) async {
      final store = await pumpCodeScreen(
        tester,
        verifier: FakeVerifier(next: const VerifyBlocked()),
        sentAt: clock.now().subtract(const Duration(minutes: 2)),
      );
      await typeCode(tester, '482913');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(lineText(tester), PzCodeCopy.blocked);
      expect(find.widgetWithText(CapsuleButton, PzCodeCopy.resend), findsNothing);
      expect(find.text(PzCodeCopy.callMe), findsNothing);
      expect(store.pendingCode, isNull);
    });

    test('G4-05 Supabase\'s "banned" answer is a held number, never "didn\'t match"', () {
      expect(
        verifyResultFor(const AuthApiException('User is banned', statusCode: '403', code: 'user_banned')),
        isA<VerifyBlocked>(),
      );
      expect(
        verifyResultFor(const AuthApiException('Token has expired or is invalid', statusCode: '403')),
        isA<VerifyRejected>(),
      );
    });
  });

  group('G4 offline', () {
    testWidgets('six digits while offline wait, and are checked the moment the phone is back', (tester) async {
      final online = StreamController<bool>();
      final v = FakeVerifier();
      await pumpCodeScreen(tester, verifier: v, onlineStream: online.stream);
      online.add(false);
      await tester.pump();
      await typeCode(tester, '482913');
      expect(v.codes, isEmpty);
      expect(lineText(tester), PzCodeCopy.offline);
      online.add(true);
      await tester.pump();
      await tester.pump();
      expect(v.codes, ['482913']);
      await tester.pump(const Duration(seconds: 1));
      await online.close();
    });
  });

  group('G4 the code from the text', () {
    testWidgets('Android: says to tap Allow; the code a text brings fills the tiles and is checked', (tester) async {
      final reader = FakeSmsReader(fill: CodeFill.consent);
      final v = FakeVerifier();
      await pumpCodeScreen(tester, reader: reader, verifier: v);
      expect(find.text(PzCodeCopy.fillConsent), findsOneWidget);
      expect(reader.listens, 1);
      reader.arrive!.complete('482913');
      await tester.pump();
      await tester.pump();
      expect(v.codes, ['482913']);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('iOS: says to tap the code above the keyboard; nothing listens', (tester) async {
      final reader = FakeSmsReader(fill: CodeFill.keyboard);
      await pumpCodeScreen(tester, reader: reader);
      expect(find.text(PzCodeCopy.fillKeyboard), findsOneWidget);
      expect(reader.listens, 0);
      final field = tester.widget<EditableText>(codeInput);
      expect(field.autofillHints, contains('oneTimeCode'));
    });

    testWidgets('G4-03 GI-32 Change: the number comes back to edit, this code is forgotten, a late text is ignored', (
      tester,
    ) async {
      final reader = FakeSmsReader(fill: CodeFill.consent);
      final v = FakeVerifier();
      var changed = 0;
      final store = await pumpCodeScreen(tester, reader: reader, verifier: v, onChange: () => changed++);
      store.pendingCode = null;
      await tester.tap(find.text(PzCodeCopy.change));
      expect(changed, 1);
      expect(store.pendingCode, isNull);
      reader.arrive!.complete('482913');
      await tester.pump();
      expect(v.codes, isEmpty);
    });

    testWidgets('the reader stops when the screen goes', (tester) async {
      final reader = FakeSmsReader(fill: CodeFill.consent);
      await pumpCodeScreen(tester, reader: reader);
      await tester.pumpWidget(const SizedBox());
      expect(reader.stops, 1);
    });

    test('the matcher takes six digits on their own, never part of a phone number', () {
      final re = RegExp(SmartAuthSmsReader.matcher);
      expect(re.firstMatch('Your ApneDoctors code is 482913')?.group(0), '482913');
      expect(re.firstMatch('Call 9876543210. Code 482913')?.group(0), '482913');
      expect(re.hasMatch('Call 9876543210'), isFalse);
    });
  });

  group('G4 a new code, and other ways', () {
    testWidgets('"Resend in" counts down; then Send a new code: 2 sent, remembered, listened for again', (
      tester,
    ) async {
      final sender = FakeSender(next: const CodeSent());
      final reader = FakeSmsReader(fill: CodeFill.consent);
      final store = await pumpCodeScreen(
        tester,
        sender: sender,
        reader: reader,
        sentAt: clock.now().subtract(const Duration(seconds: 61)),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.bySemanticsLabel(PzCodeCopy.resend));
      await tester.pump();
      expect(sender.calls.length, 1);
      expect(sender.creates, [true]);
      expect(lineText(tester), PzCodeCopy.newCode);
      expect(store.pendingCode?.sends, 2);
      expect(reader.listens, 2);
      expect(find.text(PzCodeCopy.resendIn(const Duration(minutes: 2))), findsOneWidget, reason: 'then 2 minutes');
    });

    testWidgets('GI-28 after 30 s, "Call me instead": it says calls and WhatsApp switch on soon', (tester) async {
      await pumpCodeScreen(tester, sentAt: clock.now().subtract(const Duration(seconds: 31)));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.bySemanticsLabel(PzCodeCopy.callMe));
      await tester.pump();
      expect(find.text(PzCodeCopy.callSoon), findsOneWidget);
    });

    testWidgets('GI-30 Back keeps the number (the number screen gets nothing back)', (tester) async {
      var back = 0;
      await pumpCodeScreen(tester, onBack: () => back++);
      await tester.tap(find.bySemanticsLabel('Back'));
      expect(back, 1);
    });
  });

  group('GI-62 reduced motion', () {
    testWidgets('verified settles at once; nothing keeps ticking', (tester) async {
      await pumpCodeScreen(tester, reduced: true);
      await typeCode(tester, '482913');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
