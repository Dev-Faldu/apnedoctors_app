import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_auth/smart_auth.dart';

/// How this phone fills in a code from the text it arrives in (G4).
enum CodeFill {
  /// Android: Google's SMS User Consent API. When a text with a code arrives, Android asks once ("Allow ApneDoctors to
  /// read this message?") and the code fills in. No SMS permission; the app sees only the one message allowed.
  consent,

  /// iOS: the keyboard offers the code from Messages above the keys (the field's one-time-code autofill).
  keyboard,

  /// Neither (the web, desktop): it's typed.
  none,
}

/// Reads one code from an arriving text. Android only; tests swap in their own.
///
/// The SMS Retriever API would fill it in with no tap at all, but it needs the app's hash at the end of the message,
/// which only our own Send SMS hook can add once there is an SMS provider. Until then, User Consent: one tap.
abstract interface class SmsCodeReader {
  CodeFill get fill;

  /// Waits for one text with a six-digit code; null if none came, it was refused, or [stop] ended it.
  Future<String?> listen();

  /// Stops waiting (Change number, leaving the screen): a text after this is ignored (G4-03).
  Future<void> stop();
}

class SmartAuthSmsReader implements SmsCodeReader {
  const SmartAuthSmsReader();

  @override
  CodeFill get fill {
    if (kIsWeb) return CodeFill.none;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => CodeFill.consent,
      TargetPlatform.iOS => CodeFill.keyboard,
      _ => CodeFill.none,
    };
  }

  /// Exactly six digits, never part of a longer number (a phone number in the same text).
  static const matcher = r'(?<!\d)\d{6}(?!\d)';

  @override
  Future<String?> listen() async {
    if (fill != CodeFill.consent) return null;
    try {
      final r = await SmartAuth.instance.getSmsWithUserConsentApi(matcher: matcher);
      return r.isSuccess ? r.data?.code : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> stop() async {
    if (fill != CodeFill.consent) return;
    try {
      await SmartAuth.instance.removeUserConsentApiListener();
    } catch (_) {}
  }
}

final smsCodeReaderProvider = Provider<SmsCodeReader>((ref) => const SmartAuthSmsReader());
