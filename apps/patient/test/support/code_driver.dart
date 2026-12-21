import 'dart:async';

import 'package:clock/clock.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/get_started/pz_code.dart';
import 'package:apnedoctors/features/get_started/sms_code.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

import 'get_started_driver.dart';
import 'harness.dart';

/// Stands in for Supabase's code check: [right] signs in, anything else is rejected. With [next] set, every check
/// answers with that instead; with [hold], checks wait until the test completes [pending].
class FakeVerifier implements CodeVerifier {
  FakeVerifier({this.right = '482913', this.next, this.hold = false});
  final String right;
  VerifyResult? next;
  bool hold;
  final codes = <String>[];
  Completer<VerifyResult>? pending;

  @override
  Future<VerifyResult> verify(PhoneOk phone, String code) {
    codes.add(code);
    if (hold) {
      pending = Completer<VerifyResult>();
      return pending!.future;
    }
    return Future.value(next ?? (code == right ? const Verified() : const VerifyRejected()));
  }
}

final testPhone = parseIndianPhone('98765 43210') as PhoneOk;

/// Stands in for Android's SMS User Consent: [fill] says how this phone fills a code; the test completes [arrive]
/// with the code a text brought (or null when the person said no).
class FakeSmsReader implements SmsCodeReader {
  FakeSmsReader({this.fill = CodeFill.none});

  @override
  final CodeFill fill;
  var listens = 0;
  var stops = 0;
  Completer<String?>? arrive;

  @override
  Future<String?> listen() {
    listens++;
    arrive = Completer<String?>();
    return arrive!.future;
  }

  @override
  Future<void> stop() async => stops++;
}

/// Opens the code screen on its own, as if a code was just sent.
Future<MemoryLaunchStore> pumpCodeScreen(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeVerifier? verifier,
  PhoneCodeSender? sender,
  SmsCodeReader? reader,
  bool online = true,
  Stream<bool>? onlineStream,
  bool reduced = true,
  double textScale = 1,
  DateTime? sentAt,
  int sends = 1,
  Key? key,
  VoidCallback? onBack,
  VoidCallback? onChange,
  VoidCallback? onVerified,
  VoidCallback? onCreateAccount,
  Door door = Door.getStarted,
}) async {
  setPhone(tester, size);
  final store = MemoryLaunchStore();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        PorcelainScope(
          mode: PorcelainMode.day,
          child: PzCodeScreen(
            arrival: CodeArrival(phone: testPhone, sentAt: sentAt ?? clock.now(), sends: sends, door: door),
            onBack: onBack,
            onChange: onChange,
            onVerified: onVerified,
            onCreateAccount: onCreateAccount,
          ),
        ),
        overrides: [
          codeVerifierProvider.overrideWithValue(verifier ?? FakeVerifier()),
          phoneCodeSenderProvider.overrideWithValue(sender ?? FakeSender(next: const CodeSent())),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          smsCodeReaderProvider.overrideWithValue(reader ?? FakeSmsReader()),
          onlineProvider.overrideWith((ref) => onlineStream ?? Stream.value(online)),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  return store;
}

/// The one real (invisible) field under the six tiles.
Finder get codeInput => find.descendant(of: find.byType(CodeTiles), matching: find.byType(EditableText));
