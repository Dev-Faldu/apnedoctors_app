import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';

/// Today (the whole app, decided, 2026-11-29): the home everything lives in. It has a day, India's day: dawn, day,
/// dusk, night. The Ask orb in the middle of the bar opens the assistant, ApneDoctors.

/// Where India's day is: it paints the sky and picks the greeting.
enum DayPhase {
  dawn,
  day,
  dusk,
  night;

  /// For an hour in India (0–23).
  static DayPhase at(int hour) => switch (hour) {
    >= 5 && < 8 => DayPhase.dawn,
    >= 8 && < 17 => DayPhase.day,
    >= 17 && < 20 => DayPhase.dusk,
    _ => DayPhase.night,
  };
}

/// India's time now (UTC+5:30), as a plain date and time.
DateTime indiaNow(DateTime now) => now.toUtc().add(const Duration(hours: 5, minutes: 30));

abstract final class TodayCopy {
  static String greeting(int hour, String name) {
    final who = name.trim().isEmpty ? '' : name.trim().toLowerCase();
    final hello = switch (hour) {
      >= 5 && < 12 => 'good morning',
      >= 12 && < 17 => 'good afternoon',
      >= 17 && < 21 => 'good evening',
      _ => 'still up',
    };
    if (who.isEmpty) return hour >= 21 || hour < 5 ? '$hello?' : '$hello.';
    return hour >= 21 || hour < 5 ? '$hello,\n$who?' : '$hello,\n$who.';
  }

  /// The thin first line of the greeting, and the big name under it.
  static String hello(int hour) => switch (hour) {
    >= 5 && < 12 => 'good morning',
    >= 12 && < 17 => 'good afternoon',
    >= 17 && < 21 => 'good evening',
    _ => 'still up',
  };
  static String nameLine(int hour, String name) {
    final n = name.trim().isEmpty ? 'friend' : name.trim().toLowerCase();
    return hour >= 21 || hour < 5 ? '$n?' : '$n.';
  }

  static const sos = 'SOS';
  static const sosLine = 'Help, right now';
  static const sosTitle = 'help,\nright now.';
  static const sosWhy = 'Free calls, any time. Your card shows a helper what matters.';
  static const showCard = 'Show my card';
  static const report = 'explain a report';
  static const reportLine = 'Ask what it means';
  static const askLabel = 'ASK APNEDOCTORS';
  static const you = 'You';
  static const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static String date(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

  /// The date chip's words: short, one line ("Sun · 29 Nov"); a screen reader hears [date].
  static String shortDate(DateTime d) =>
      '${_weekdays[d.weekday - 1].substring(0, 3)} · ${d.day} ${_months[d.month - 1].substring(0, 3)}';

  /// What the Ask card types out, one after another: the kind of thing people really ask, in their words.
  static const typedExamples = [
    'headache since morning',
    'which doctor for my skin?',
    'what does my report say?',
    'can’t sleep lately',
  ];

  static const askHint = 'Ask ApneDoctors anything';
  static const suggestions = ['I don’t feel well', 'Find me the right doctor', 'Explain my report'];
  static const herSpace = 'her space';
  static const yourCard = 'your card';
  static const cardEmpty = 'Make your emergency card';
  static const tabs = ['Today', 'Discover', 'Ask', 'Fam', 'Care'];
  static String soonTitle(String tab) => switch (tab) {
    'Discover' => 'discover,\nnext.',
    'Fam' => 'fam,\nnext.',
    'You' => 'you,\nnext.',
    _ => 'care,\nnext.',
  };
  static String soonWhy(String tab) => switch (tab) {
    'Discover' =>
      'Verified doctors’ shorts, live sessions and free questions answered. It opens once doctors are verified.',
    'Fam' => 'Care for Ba and the kids together, each as far as they allow. It’s being built next.',
    'You' => 'Your profile, your rules, what the assistant may read and do, and its memory. It’s being built next.',
    _ => 'Your visits, messages, video calls, records and bills, in one place. It opens with the first visits.',
  };
  static const close = 'Close';

  // You (your photo on Today): who's signed in, and signing out (GI-50, GI-52)
  static const youTitle = 'you.';
  static const youLater =
      'Your profile, your rules, what the assistant may read and do, and its memory come here next.';
  static const signOut = 'Sign out';
  static const signOutForget = 'Sign out and forget me';
  static const signOutWhy = 'Your card, your space and your answers stay safe in your account.';

  /// GI-11: signed in, the account can't be reached; Today opened from this phone.
  static const offline = 'Can’t reach ApneDoctors right now. Showing what’s saved on this phone.';

  /// GI-33: Get started with a number that already had an account.
  static const alreadyHad = 'You already had an account, so we signed you in.';

  // the Ask sheet
  static const askTitle = 'ask\nanything.';
  static const askWhy =
      'I listen and point you to the right care. I never diagnose or suggest medicines; a doctor does.';
  static const typeHere = 'Type here';
  static const send = 'Send';
  static const thinking = 'Thinking';
  static const notReady = 'I’m not switched on yet. Very soon.';
  static const needsParent = 'Chatting waits for your parent’s yes. Your emergency card works already.';
  static const consentNeeded = 'Agree to your rules first, then ask away.';
  static const slowDown = 'That’s a lot of questions for one hour. Take a breath; I’m here in a bit.';
  static const failed = 'I couldn’t answer just now. Try again in a moment.';
  static String call(String number) => 'Call $number';
}

/// One line of the conversation.
@immutable
class AskTurn {
  const AskTurn({required this.mine, required this.text, this.call = const [], this.screened = false});
  final bool mine;
  final String text;

  /// Numbers to call, when the safety screen answered.
  final List<String> call;
  final bool screened;
}

/// What the assistant said.
sealed class AskAnswer {
  const AskAnswer();
}

class AskReply extends AskAnswer {
  const AskReply(this.text);
  final String text;
}

/// The safety screen answered (a crisis, an emergency, abuse…): fixed words and the numbers to call.
class AskScreened extends AskAnswer {
  const AskScreened(this.text, this.call);
  final String text;
  final List<String> call;
}

/// Not answered: [word] is not_ready, needs_parent, consent_needed, slow_down, sign_in or failed.
class AskProblem extends AskAnswer {
  const AskProblem(this.word);
  final String word;
}

/// Talks to the assistant (the `ask` edge function). Screens ask; tests swap in their own.
abstract class AskService {
  Future<AskAnswer> chat(List<AskTurn> turns);
}

class SupabaseAskService implements AskService {
  SupabaseAskService(this.client);
  final SupabaseClient client;

  @override
  Future<AskAnswer> chat(List<AskTurn> turns) async {
    try {
      final r = await client.functions
          .invoke(
            'ask',
            body: {
              'mode': 'chat',
              'messages': [
                for (final t in turns.where((t) => !t.screened))
                  {'role': t.mine ? 'user' : 'assistant', 'content': t.text},
              ],
            },
          )
          .timeout(const Duration(seconds: 40));
      return askAnswerFrom(r.data);
    } on FunctionException catch (e) {
      return askAnswerFrom(e.details);
    } catch (_) {
      return const AskProblem('failed');
    }
  }
}

/// The function's reply as an answer. Pure, so it is tested.
AskAnswer askAnswerFrom(Object? d) {
  if (d is! Map) return const AskProblem('failed');
  return switch (d['kind']) {
    'reply' when d['reply'] is String => AskReply(d['reply'] as String),
    'screen' when d['reply'] is String => AskScreened(d['reply'] as String, [
      for (final n in (d['call'] is List ? d['call'] as List : const [])) ?(n is String ? n : null),
    ]),
    final String w => AskProblem(w),
    _ => const AskProblem('failed'),
  };
}

final askServiceProvider = Provider<AskService>((ref) => SupabaseAskService(ref.read(supabaseProvider)));

/// The clock Today reads (tests set their own).
final todayClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
