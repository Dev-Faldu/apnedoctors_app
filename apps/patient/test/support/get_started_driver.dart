import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/get_started/google_auth.dart';
import 'package:apnedoctors/features/get_started/phone_hint.dart';
import 'package:apnedoctors/features/get_started/pz_number.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

import 'harness.dart';

/// Stands in for Supabase in widget tests. With [next] set, every send answers at once with it; otherwise the send
/// waits until the test completes [pending].
class FakeSender implements PhoneCodeSender {
  FakeSender({this.next});
  SendResult? next;
  final calls = <PhoneOk>[];

  /// Whether each send was allowed to create an account (Get started) or not (Sign in).
  final creates = <bool>[];
  Completer<SendResult>? pending;

  @override
  Future<SendResult> send(PhoneOk phone, {bool create = true}) {
    calls.add(phone);
    creates.add(create);
    final n = next;
    if (n != null) return Future.value(n);
    pending = Completer<SendResult>();
    return pending!.future;
  }
}

/// The keyboard heights the G03 board draws (390 × 844: 291; 360 × 640: 258).
double boardKeyboard(Size size) => size.height < 700 ? 258 : 291;

/// Stands in for Google's phone number picker: [available] like an Android phone, [picks] what the person taps.
class FakeHint implements PhoneHint {
  FakeHint({this.available = false, this.picks});

  @override
  final bool available;
  final String? picks;
  var asked = 0;

  @override
  Future<String?> pick() async {
    asked++;
    return picks;
  }
}

/// Opens the number screen (G3 Get started, SI1 Sign in, PR2 partners) on its own, the way the router shows it.
Future<void> pumpGetStarted(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  bool online = true,
  Stream<bool>? onlineStream,
  PhoneCodeSender? sender,
  PhoneHint? hint,
  bool reduced = true,
  double textScale = 1,
  Key? key,
  String? initialPhone,
  VoidCallback? onBack,
  ValueChanged<String>? onOtherDoor,
  ValueChanged<PhoneOk>? onCodeSent,
  VoidCallback? onPrivacy,
  Door door = Door.getStarted,
  Future<String?> Function(CodeArrival arrival)? openCode,
  GoogleAuth? google,
  VoidCallback? onGoogle,
}) async {
  setPhone(tester, size);
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        PorcelainScope(
          mode: PorcelainMode.day,
          child: PzNumberScreen(
            door: door,
            initialPhone: initialPhone,
            onBack: onBack,
            onOtherDoor: onOtherDoor,
            onCodeSent: onCodeSent,
            onPrivacy: onPrivacy,
            openCode: openCode,
            onGoogle: onGoogle,
          ),
        ),
        overrides: [
          if (google != null) googleAuthProvider.overrideWithValue(google),
          onlineProvider.overrideWith((ref) => onlineStream ?? Stream.value(online)),
          phoneCodeSenderProvider.overrideWithValue(sender ?? FakeSender()),
          phoneHintProvider.overrideWithValue(hint ?? FakeHint()),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump(); // the online stream's first value
}

/// Opens or closes the (simulated) keyboard.
Future<void> setKeyboard(WidgetTester tester, double height) async {
  tester.view.viewInsets = FakeViewPadding(bottom: height * tester.view.devicePixelRatio);
  // frame by frame, as a phone draws them
  for (var i = 0; i < 45; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Finder get phoneInput => find.byType(EditableText);
