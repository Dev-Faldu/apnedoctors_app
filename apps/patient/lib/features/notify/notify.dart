import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;

/// GS8 notifications (the whole app, decided, 2026-11-29): the last step of setup. What may tap you, and when. A lock
/// screen never names a private topic: those taps always read "A note for you".

/// The kinds of tap you can say yes or no to.
enum NotifyKind {
  visits('Visits and doctors', 'Your doctor is ready. Room 4.'),
  medicines('Medicine times', 'Your 8 pm one. Tap when done.'),
  family('Family', 'Ba checked in. All good.'),
  handled('Handled for you', 'Refill ordered. Handled.');

  const NotifyKind(this.label, this.example);
  final String label;

  /// What one looks like on the lock screen (an example, shown as one).
  final String example;
}

@immutable
class NotifyChoices {
  const NotifyChoices({
    this.visits = true,
    this.medicines = true,
    this.family = true,
    this.handled = true,
    this.quietNights = true,
  });

  final bool visits;
  final bool medicines;
  final bool family;
  final bool handled;

  /// Nothing between 22:00 and 07:00 India time.
  final bool quietNights;

  bool allows(NotifyKind k) => switch (k) {
    NotifyKind.visits => visits,
    NotifyKind.medicines => medicines,
    NotifyKind.family => family,
    NotifyKind.handled => handled,
  };

  NotifyChoices toggled(NotifyKind k) => NotifyChoices(
    visits: k == NotifyKind.visits ? !visits : visits,
    medicines: k == NotifyKind.medicines ? !medicines : medicines,
    family: k == NotifyKind.family ? !family : family,
    handled: k == NotifyKind.handled ? !handled : handled,
    quietNights: quietNights,
  );

  NotifyChoices withQuiet(bool on) =>
      NotifyChoices(visits: visits, medicines: medicines, family: family, handled: handled, quietNights: on);

  Map<String, bool> params({required bool osAllowed}) => {
    'visits': visits,
    'medicines': medicines,
    'family': family,
    'handled': handled,
    'quiet_nights': quietNights,
    'os_allowed': osAllowed,
  };
}

/// The words of the screen. Headlines lowercase, as everywhere in the app.
abstract final class NotifyCopy {
  static const headline = 'a nudge,\nnever a nag.';
  static const lede = 'Only what matters, when it matters. Your lock screen never says what’s private.';
  static const private = 'A note for you.';
  static const whatTaps = 'What can tap you';
  static const quiet = 'Quiet nights';
  static const quietWhy = 'Nothing between 10 pm and 7 am.';
  static const turnOn = 'Turn on notifications';
  static const asking = 'Asking your phone';
  static const notNow = 'Not now';
  static String welcome(String name) => name.isEmpty ? 'You’re in. Welcome.' : 'You’re in, $name. Welcome.';
  static const doneHeadline = 'you’re in.';
  static const allowedLine = 'Your taps are on. Change them any time.';
  static const declinedLine = 'Your phone said no for now. You can turn them on in its settings any time.';
  static const skippedLine = 'No taps for now. Turn them on any time.';
  static const next = 'Open ApneDoctors';
  static const notSaved = 'That didn’t save. Try again in a moment.';
  static const app = 'ApneDoctors';
  static const now = 'now';

  /// The lock screen, as words.
  static String spoken(NotifyChoices c) {
    final on = [
      for (final k in NotifyKind.values)
        if (c.allows(k)) k.label.toLowerCase(),
    ];
    return 'Your lock screen. ${on.isEmpty ? 'No taps' : 'Taps for ${on.join(', ')}'}, and private ones just say '
        '“A note for you.”';
  }
}

sealed class NotifyResult {
  const NotifyResult();
}

class NotifySaved extends NotifyResult {
  const NotifySaved(this.nextStep);
  final String nextStep;
}

class NotifyFailed extends NotifyResult {
  const NotifyFailed(this.message);
  final String message;
}

/// Talks to the server about the choices. Screens ask; tests swap in their own.
abstract class NotifyService {
  Future<NotifyResult> save(NotifyChoices c, {required bool osAllowed});
}

class SupabaseNotifyService implements NotifyService {
  SupabaseNotifyService(this.client, {this.timeout = const Duration(seconds: 15)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<NotifyResult> save(NotifyChoices c, {required bool osAllowed}) async {
    try {
      final r = await client
          .rpc<dynamic>('save_notification_choices', params: c.params(osAllowed: osAllowed))
          .timeout(timeout);
      final next = r is Map ? r['next_step'] : null;
      return next is String ? NotifySaved(next) : const NotifyFailed(SendCopy.unreachable);
    } catch (_) {
      return const NotifyFailed(NotifyCopy.notSaved);
    }
  }
}

final notifyServiceProvider = Provider<NotifyService>((ref) => SupabaseNotifyService(ref.read(supabaseProvider)));

/// Asks the phone for permission to notify (Android 13+, iOS). True when it said yes (or yes, quietly). Tests swap it.
final notifyAskerProvider = Provider<Future<bool> Function()>(
  (ref) => () async {
    try {
      final s = await Permission.notification.request();
      return s.isGranted || s.isLimited || s.isProvisional;
    } catch (_) {
      return false;
    }
  },
);

/// The clock the lock screen shows (tests set their own).
final notifyClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
