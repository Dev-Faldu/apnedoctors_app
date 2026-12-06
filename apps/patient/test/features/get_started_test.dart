// G3 · the number in Porcelain (board SignNumber), for Get started, Sign in and partners: every number shape named
// exactly, sending once, waiting, offline, this phone's number, Google waiting for its keys, and the doors around it.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/app/app.dart';
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/get_started/phone_hint.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/welcome/doctors_online.dart';
import 'package:apnedoctors/features/welcome/pz_welcome.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

import '../support/fonts.dart';
import '../support/get_started_driver.dart';
import '../support/harness.dart';

CapsuleButton _button(WidgetTester tester, String label) =>
    tester.widget<CapsuleButton>(find.widgetWithText(CapsuleButton, label));
String _typed(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;
String? _line(WidgetTester tester) {
  final f = find.byKey(const ValueKey('number-line'));
  return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(phoneInput, text);
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);

  group('G3 every number shape, named exactly', () {
    // (typed as the field shows it, pasted from another country, Send code tapped) → the line
    final table = <(String, bool, bool, String?)>[
      ('', false, false, null),
      ('', false, true, null),
      ('9', false, false, null),
      ('98765 4321', false, false, null), // still typing: nothing to say yet
      ('98765 4321', false, true, 'That’s 9 digits. A mobile number has 10.'), // G3-01
      ('9', false, true, 'That’s 1 digit. A mobile number has 10.'),
      ('98765 43210', false, true, null),
      ('09876 54321', false, true, 'That’s 9 digits. A mobile number has 10.'), // the 0 isn't a digit of the number
      ('0', false, false, null), // could be 0 + a mobile
      ('0', false, true, 'Indian mobile numbers start with 6, 7, 8 or 9.'),
      ('02', false, false, 'That looks like a landline. We need a mobile for your code.'), // G3-02: 022…
      ('01412', false, false, 'That looks like a landline. We need a mobile for your code.'), // 0141…
      ('22261 23456', false, false, 'That looks like a landline. We need a mobile for your code.'), // ten, from 2
      ('2', false, false, 'Indian mobile numbers start with 6, 7, 8 or 9.'), // GI-21
      ('12345', false, false, 'Indian mobile numbers start with 6, 7, 8 or 9.'),
      ('5', false, true, 'Indian mobile numbers start with 6, 7, 8 or 9.'),
      ('', true, false, 'We can only send codes to Indian numbers for now.'), // GI-23
    ];
    for (final (typed, foreign, asked, want) in table) {
      test('“$typed”${foreign ? ' (foreign paste)' : ''}${asked ? ' after Send code' : ''} → ${want ?? 'nothing'}', () {
        expect(numberIssue(typed, foreign: foreign, asked: asked)?.text, want);
      });
    }
  });

  group('typing', () {
    testWidgets('empty: Send code rests, nothing under the field', (tester) async {
      await pumpGetStarted(tester);
      expect(find.text(PzNumberCopy.question), findsOneWidget);
      expect(find.text(PzNumberCopy.line), findsOneWidget);
      expect(_button(tester, PzNumberCopy.send).onPressed, isNull);
      expect(_line(tester), isNull);
    });

    for (final pasted in ['+91 98765-43210', '0091 98765 43210', '098765 43210', '(987) 654-3210']) {
      testWidgets('G3-03 GI-20 GI-22 “$pasted” lands as ten digits and looks right', (tester) async {
        await pumpGetStarted(tester);
        await _type(tester, pasted);
        expect(_typed(tester), '98765 43210');
        expect(_line(tester), PzNumberCopy.valid);
        expect(_button(tester, PzNumberCopy.send).onPressed, isNotNull);
      });
    }

    testWidgets('GI-21 a first digit of 0–5 is named at once', (tester) async {
      await pumpGetStarted(tester);
      await _type(tester, '5');
      expect(_line(tester), const NumberStartsWrong().text);
    });

    testWidgets('G3-02 a landline with its STD code is named as one', (tester) async {
      await pumpGetStarted(tester);
      await _type(tester, '022 2612 3456');
      expect(_line(tester), const NumberLandline().text);
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(_line(tester), const NumberLandline().text);
    });

    testWidgets('GI-23 another country’s number is refused, and nothing is ever sent', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      await pumpGetStarted(tester, sender: sender);
      await _type(tester, '+44 7700 900123');
      expect(_typed(tester), '');
      expect(_line(tester), const NumberForeign().text);
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(sender.calls, isEmpty);
    });

    testWidgets('G3-01 a short number is named only when Send code is tapped; typing on clears it', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      await pumpGetStarted(tester, sender: sender);
      await _type(tester, '987654321');
      expect(_line(tester), isNull); // still typing
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(_line(tester), 'That’s 9 digits. A mobile number has 10.');
      expect(sender.calls, isEmpty);
      await _type(tester, '9876543210');
      expect(_line(tester), PzNumberCopy.valid);
    });
  });

  group('sending', () {
    testWidgets('GI-24 a double tap sends one request; the field locks and the button says so', (tester) async {
      final sender = FakeSender();
      await pumpGetStarted(tester, sender: sender);
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(find.text(PzNumberCopy.sending), findsOneWidget);
      await tester.tap(find.text(PzNumberCopy.sending));
      await tester.pump();
      expect(sender.calls, hasLength(1));
      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
      sender.pending!.complete(const SendFailed(SendCopy.unreachable));
      await tester.pump();
    });

    testWidgets('code sent: says where, keeps the code for a reopened app, then opens the code screen', (tester) async {
      final arrivals = <CodeArrival>[];
      final sent = <PhoneOk>[];
      await pumpGetStarted(
        tester,
        sender: FakeSender(next: const CodeSent()),
        onCodeSent: sent.add,
        openCode: (a) async {
          arrivals.add(a);
          return 'change';
        },
      );
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(_line(tester), 'Code sent to +91 98765 43210.');
      expect(find.text(PzNumberCopy.sent), findsOneWidget);
      expect(sent.single.e164, '+919876543210');
      expect(arrivals, isEmpty); // a beat of "Code sent" first
      await tester.pump(const Duration(milliseconds: 450));
      expect(arrivals.single.phone.national, '9876543210');
      expect(arrivals.single.door, Door.getStarted);
      await tester.pump();
      // GI-30 Change: back here with the number kept and the keyboard up
      expect(_typed(tester), '98765 43210');
      expect(find.text(PzNumberCopy.send), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
    });

    testWidgets('GI-34 Sign in’s “Create an account” comes back as Get started with this number', (tester) async {
      final went = <String>[];
      await pumpGetStarted(
        tester,
        door: Door.signIn,
        sender: FakeSender(next: const CodeSent()),
        onOtherDoor: went.add,
        openCode: (a) async => 'create',
      );
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump();
      expect(went, ['9876543210']);
    });

    testWidgets('GI-26 the server’s wait counts down for real, then Send code comes back', (tester) async {
      await pumpGetStarted(tester, sender: FakeSender(next: const SendWait(Duration(seconds: 3))));
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(_line(tester), 'Too many tries. Try again in 3 seconds.');
      expect(_button(tester, PzNumberCopy.send).onPressed, isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(_line(tester), 'Too many tries. Try again in 2 seconds.');
      await tester.pump(const Duration(seconds: 2));
      expect(_line(tester), PzNumberCopy.valid);
      expect(_button(tester, PzNumberCopy.send).onPressed, isNotNull);
    });

    testWidgets('GI-66 after 10 s a slow send says so', (tester) async {
      final sender = FakeSender();
      await pumpGetStarted(tester, sender: sender);
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump(const Duration(seconds: 9));
      expect(_line(tester), isNull);
      await tester.pump(const Duration(seconds: 1));
      expect(_line(tester), PzNumberCopy.slow);
      sender.pending!.complete(const SendFailed(SendCopy.unreachable));
      await tester.pump();
      expect(_line(tester), SendCopy.unreachable);
    });

    testWidgets('GI-67 a failed send says what to do next and gives the button back', (tester) async {
      await pumpGetStarted(tester, sender: FakeSender(next: const SendFailed(SendCopy.smsFailed)));
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(_line(tester), SendCopy.smsFailed);
      expect(_button(tester, PzNumberCopy.send).onPressed, isNotNull);
      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isFalse);
    });

    testWidgets('G3-05 offline: the line says so; a tapped Send code waits and goes when the phone is back', (
      tester,
    ) async {
      final online = StreamController<bool>();
      addTearDown(online.close);
      final sender = FakeSender(next: const CodeSent());
      await pumpGetStarted(tester, sender: sender, onlineStream: online.stream);
      online.add(false);
      await tester.pump();
      await _type(tester, '9876543210');
      expect(_line(tester), PzNumberCopy.offline);
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(find.text(PzNumberCopy.queued), findsOneWidget);
      expect(sender.calls, isEmpty);
      online.add(true);
      await tester.pump();
      await tester.pump();
      expect(sender.calls.single.national, '9876543210');
    });

    testWidgets('G3-05 changing the number while it waits stops it from going', (tester) async {
      final online = StreamController<bool>();
      addTearDown(online.close);
      final sender = FakeSender(next: const CodeSent());
      await pumpGetStarted(tester, sender: sender, onlineStream: online.stream);
      online.add(false);
      await tester.pump();
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      await _type(tester, '9876543211'); // a different number: the waiting one no longer goes
      expect(find.text(PzNumberCopy.send), findsOneWidget);
      online.add(true);
      await tester.pump();
      await tester.pump();
      expect(sender.calls, isEmpty);
    });
  });

  group('the screen', () {
    testWidgets('G3-04 on Android: “Use a number from this phone” fills the field from Google’s picker', (
      tester,
    ) async {
      final hint = FakeHint(available: true, picks: '+919825041312');
      await pumpGetStarted(tester, hint: hint);
      await tester.tap(find.text(PzNumberCopy.fromPhone));
      await tester.pump();
      expect(hint.asked, 1);
      expect(_typed(tester), '98250 41312');
      expect(_line(tester), PzNumberCopy.valid);
      expect(find.text(PzNumberCopy.fromPhone), findsNothing);
    });

    testWidgets('G3-04 nothing picked: the capsule goes and the keyboard comes up to type it', (tester) async {
      await pumpGetStarted(tester, hint: FakeHint(available: true));
      await tester.tap(find.text(PzNumberCopy.fromPhone));
      await tester.pump();
      expect(find.text(PzNumberCopy.fromPhone), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
    });

    testWidgets('G3-04 no capsule where the phone can’t offer its numbers, or once typing has started', (tester) async {
      await pumpGetStarted(tester);
      expect(find.text(PzNumberCopy.fromPhone), findsNothing);
      await pumpGetStarted(tester, hint: FakeHint(available: true));
      await _type(tester, '98');
      expect(find.text(PzNumberCopy.fromPhone), findsNothing);
    });

    testWidgets('GI-37 Google waits for its keys: a “switches on soon” card, nothing faked', (tester) async {
      await pumpGetStarted(tester);
      await tester.tap(find.text(PzNumberCopy.google));
      await tester.pump();
      expect(find.byType(SoonCard), findsOneWidget);
      expect(find.text(PzNumberCopy.googleSoon), findsOneWidget);
    });

    testWidgets('GI-117 the other door takes the number along', (tester) async {
      final semantics = tester.ensureSemantics();
      final went = <String>[];
      await pumpGetStarted(tester, onOtherDoor: went.add);
      await _type(tester, '+91 98765 43210');
      await tester.tap(find.bySemanticsLabel('Already have an account? Sign in'));
      expect(went, ['9876543210']);
      semantics.dispose();
    });

    testWidgets('PR2 a partner’s number: its own line, no other door, and a new account may be made', (tester) async {
      final sender = FakeSender(next: const CodeSent());
      await pumpGetStarted(tester, door: Door.partner, sender: sender, onOtherDoor: (_) {});
      expect(find.text(PzNumberCopy.partnerLine), findsOneWidget);
      expect(find.textContaining('Already have an account'), findsNothing);
      await _type(tester, '9876543210');
      await tester.tap(find.text(PzNumberCopy.send));
      await tester.pump();
      expect(sender.creates, [true]);
    });

    testWidgets('a number brought from the other door is already in the field', (tester) async {
      await pumpGetStarted(tester, initialPhone: '9876543');
      expect(_typed(tester), '98765 43');
    });

    testWidgets('GI-64 Back goes back; the Privacy Policy opens the notice', (tester) async {
      final semantics = tester.ensureSemantics();
      final taps = <String>[];
      await pumpGetStarted(tester, onBack: () => taps.add('back'), onPrivacy: () => taps.add('privacy'));
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.tapOnText(find.textRange.ofSubstring(PzNumberCopy.privacy));
      expect(taps, ['back', 'privacy']);
      semantics.dispose();
    });

    testWidgets('GI-61 the field is read as “Mobile number, plus 91”; every control is labelled', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpGetStarted(tester, onOtherDoor: (_) {});
      expect(find.bySemanticsLabel(RegExp('Mobile number, plus 91')), findsOneWidget);
      expect(find.bySemanticsLabel('Back'), findsOneWidget);
      expect(find.bySemanticsLabel('Already have an account? Sign in'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('GI-63 a short phone with the keyboard open keeps Send code above it', (tester) async {
      await pumpGetStarted(tester, size: const Size(360, 640));
      await tester.tap(find.byType(TextField));
      await setKeyboard(tester, boardKeyboard(const Size(360, 640)));
      await _type(tester, '98765');
      final send = tester.getRect(find.text(PzNumberCopy.send));
      expect(send.bottom, lessThanOrEqualTo(640 - boardKeyboard(const Size(360, 640))));
      expect(tester.takeException(), isNull);
    });

    testWidgets('GI-60 at 200% text on a small phone the number stays on one line and nothing clips', (tester) async {
      await pumpGetStarted(tester, size: const Size(360, 640), textScale: 2);
      await tester.ensureVisible(find.byType(EditableText, skipOffstage: false)); // below the words: the page scrolls
      await tester.pump();
      await _type(tester, '9876543210');
      expect(tester.takeException(), isNull);
      final field = tester.getRect(find.byType(TextField));
      expect(field.height, lessThan(70)); // one line of digits, not two
      expect(tester.getRect(find.text(PzNumberCopy.send)).bottom, lessThanOrEqualTo(640));
    });

    testWidgets('GI-62 with motion the parts rise in and settle; nothing keeps ticking but the caret', (tester) async {
      await pumpGetStarted(tester, reduced: false);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(find.text(PzNumberCopy.question), findsOneWidget);
    });
  });

  group('from Welcome', () {
    testWidgets('Get started opens the number; Back brings Welcome back', (tester) async {
      setPhone(tester, const Size(390, 844));
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => PorcelainScope(
              mode: PorcelainMode.day,
              child: PzWelcome(
                start: PzWelcomeStart.settled,
                doctorsOnline: boardDoctorsOnline,
                onGetStarted: () => context.push(Routes.getStarted),
              ),
            ),
          ),
          GoRoute(path: Routes.getStarted, pageBuilder: getStartedPage),
        ],
      );
      await tester.pumpWidget(
        phone(
          ApneDoctorsApp(routerConfig: router),
          overrides: [
            onlineProvider.overrideWith((ref) => Stream.value(true)),
            phoneCodeSenderProvider.overrideWithValue(FakeSender()),
            phoneHintProvider.overrideWithValue(FakeHint()),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Get started'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull); // mid-way
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PzNumberScreen), findsOneWidget);
      await tester.tap(find.byType(BackCircle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PzNumberScreen), findsNothing);
      expect(find.text('Get started'), findsOneWidget);
    });
  });

  group('Supabase’s answers, in plain words', () {
    test('GI-26: a rate limit with a wait becomes that wait', () {
      final r = sendResultFor(
        const AuthApiException(
          'For security purposes, you can only request this after 37 seconds.',
          statusCode: '429',
          code: 'over_sms_send_rate_limit',
        ),
      );
      expect((r as SendWait).wait, const Duration(seconds: 37));
      expect(SendCopy.tooMany(r.wait!), 'Too many tries. Try again in 37 seconds.');
    });

    test('GI-26: a limit without a wait still never shows a raw error', () {
      final r = sendResultFor(const AuthApiException('SMS rate limit exceeded', statusCode: '429'));
      expect((r as SendWait).wait, isNull);
      expect(SendCopy.tooMany(const Duration(minutes: 11, seconds: 1)), 'Too many tries. Try again in 12 minutes.');
      expect(SendCopy.tooMany(const Duration(seconds: 1)), 'Too many tries. Try again in 1 second.');
    });

    test('an SMS provider problem asks to try again later', () {
      final r = sendResultFor(
        const AuthApiException(
          'Error sending confirmation OTP to provider',
          statusCode: '500',
          code: 'sms_send_failed',
        ),
      );
      expect((r as SendFailed).message, SendCopy.smsFailed);
    });

    test('a number the server refuses is called out as the number', () {
      final r = sendResultFor(
        const AuthApiException('Invalid phone number format', statusCode: '400', code: 'validation_failed'),
      );
      expect((r as SendFailed).wrongNumber, isTrue);
    });

    test('GI-67: no answer at all is "we can\'t reach ApneDoctors"', () {
      expect((sendResultFor(AuthRetryableFetchException()) as SendFailed).message, SendCopy.unreachable);
      expect(
        (sendResultFor(const AuthApiException('upstream', statusCode: '503')) as SendFailed).message,
        SendCopy.unreachable,
      );
    });
  });
}
