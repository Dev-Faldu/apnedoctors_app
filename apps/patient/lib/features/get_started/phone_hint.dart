import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_auth/smart_auth.dart';

/// "Use a number from this phone" (G3): Google's Phone Number Hint API on Android. Google's own sheet lists the SIM's
/// numbers; it needs no phone permission and the app sees only the one picked. The app can't know the numbers before
/// the pick, so the capsule can't show a masked number. iOS has no such API: the keyboard's own autofill suggests the
/// number there.
abstract interface class PhoneHint {
  /// Whether this phone can offer its numbers.
  bool get available;

  /// The number picked, as Google gives it ("+919825041312"); null if none was picked or it couldn't open.
  Future<String?> pick();
}

class SmartAuthPhoneHint implements PhoneHint {
  const SmartAuthPhoneHint();

  @override
  bool get available => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<String?> pick() async {
    try {
      final r = await SmartAuth.instance.requestPhoneNumberHint();
      return r.isSuccess ? r.data : null;
    } catch (_) {
      return null;
    }
  }
}

final phoneHintProvider = Provider<PhoneHint>((ref) => const SmartAuthPhoneHint());
