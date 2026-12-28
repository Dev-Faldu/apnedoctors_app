import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;

/// GS5 · G10 "your health, your rules.": the words, the privacy notice, and how agreeing is saved.

/// Copy on the consent screen (sentence case; the headline lowercase, as on Welcome).
abstract final class ConsentCopy {
  static const headline = 'your health,\nyour rules.';
  static const lede = 'Three promises, in plain words.';

  static const keepTitle = 'What we keep';
  static const keepText = 'Visits, prescriptions, reports. Never sold or used for ads.';
  static const seeTitle = 'Who sees it';
  static const seeText = 'Only the doctors you choose and the family you add.';
  static const controlTitle = 'Your control';
  static const controlText = 'See who looked, download it all, or delete it, any time.';

  /// Inside the dashed circle where the seal will land.
  static const sealWaiting = 'sealed\nwhen you\nagree';
  static String sealedOn(DateTime day) => 'Sealed ${day.day} ${_months[day.month - 1]} ${day.year}.';

  static const optional = 'Optional. Off unless you turn them on.';
  static const improve = 'Help make ApneDoctors better';
  static const improveSub = 'Uses your data with your name taken off';
  static const research = 'Approved health research';
  static const researchSub = 'For studies an ethics board approved, with your name taken off';

  static const agree = 'I agree';
  static const saving = 'Saving';
  static const next = 'Continue';
  static const saved = 'Change it any time in Settings, Privacy.';
  static const readNotice = 'Read the full notice';
  static const notNow = 'Not now';

  static const sheetTitle = 'without this, we can’t keep your care in one place.';
  static const sheetBody =
      'To book, keep your records or share them, ApneDoctors needs your yes. You can agree whenever you’re ready.';
  static const goBack = 'Go back';

  static const parentFirst = 'A parent needs to say yes first.';
  static const basicsFirst = 'Tell us about you first.';

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
}

/// One part of the notice: a heading and its paragraphs or points. Text inside [square brackets] is a blank the founder
/// fills before launch; the screen shows it marked, never as if it were real.
class NoticeSection {
  const NoticeSection(this.heading, {this.text = '', this.points = const []});
  final String heading;
  final String text;
  final List<String> points;
}

/// The privacy notice this consent is given against. A new wording is a new [version]: people agree again.
abstract final class Notice {
  static const version = 'privacy-v4-2026-12-28';
  static const title = 'privacy notice.';
  static const meta = 'Version 4 · 28 December 2026';

  static const sections = [
    NoticeSection(
      'Who we are',
      text: 'ApneDoctors, run by Dev Faldu, Rajkot, Gujarat, India. We decide how your data is used, so we answer for it.',
    ),
    NoticeSection(
      'What we collect, and why',
      points: [
        'Your name, number, birth month and year (or your age), and gender, to know it’s you and tell doctors your age.',
        'If you sign in with Google, the email and name on your Google account, to know it’s you.',
        'Visits, prescriptions and reports, to keep your care in one place.',
        'What you keep in your own space (her space or your space), like period dates or how you feel, '
            'only if you use it.',
        'Device details, to keep your account safe.',
      ],
    ),
    NoticeSection(
      'Who sees it',
      text: 'You. Doctors and hospitals you allow, for as long as you allow. Family you add. Never advertisers.',
    ),
    NoticeSection(
      'Where it’s kept, and who helps us',
      points: [
        'On Supabase’s servers in Mumbai, India, encrypted while it travels.',
        'Sign-in codes are sent by text message; signing in with Google goes through Google.',
        'If you use the assistant (a paid plan), what you type goes to Anthropic in the USA to write the answer. '
            'Anthropic doesn’t use it to train its models.',
        'Nothing is sold, there are no ads, and nobody under 18 is tracked or shown anything based on what they do.',
      ],
    ),
    NoticeSection(
      'Your space',
      text:
          'Only you can see it. Not your family, not a guardian or parent, not a hospital, unless you send something '
          'yourself. It is kept apart from the rest of your record, and you can delete all of it any time.',
    ),
    NoticeSection(
      'Optional, only if you turn them on',
      text:
          'Making ApneDoctors better, and health research an ethics board approved. Both always with your name taken '
          'off, both off unless you turn them on, and you can turn them off any time.',
    ),
    NoticeSection(
      'How long we keep it',
      text:
          'While your account is open. When you ask us to delete it, nothing about you is used from that moment, and '
          'everything is erased 30 days later (sign in before then to keep it), except records a hospital must keep '
          'by law. The law (the IT Rules, 2021) also asks us to keep what you gave to sign up, your phone number, email '
          'and name, for 180 days after your account goes, locked away and used for nothing else; then it’s erased.',
    ),
    NoticeSection(
      'Your rights',
      text:
          'See, correct or delete your data, take back consent, and name someone to act for you. In the app: Profile → '
          'Privacy and data (download it all, delete it, take back your yes), or write to our grievance officer.',
    ),
    NoticeSection(
      'Something wrong?',
      text:
          'Write to our grievance officer, Dev Faldu, at dev.faldu@\u200Bapnedoctors.in. Still not happy? You can complain '
          'to the Data Protection Board of India. If your data is ever breached, we tell you and the authorities, as '
          'the law asks.',
    ),
  ];
}

/// What happened when someone agreed.
sealed class ConsentResult {
  const ConsentResult();
}

/// Saved. [nextStep] is where onboarding goes now ('space': the space welcome).
class Agreed extends ConsentResult {
  const Agreed(this.nextStep);
  final String nextStep;
}

/// A teen whose parent hasn't said yes yet (GS4 first).
class NeedsParent extends ConsentResult {
  const NeedsParent();
}

/// About you isn't saved yet.
class NeedsBasics extends ConsentResult {
  const NeedsBasics();
}

/// It didn't work; [message] says what to do next (GI-66, GI-67).
class ConsentFailed extends ConsentResult {
  const ConsentFailed(this.message);
  final String message;
}

/// Saves "I agree". The screen asks; tests swap in their own.
abstract class ConsentSaver {
  /// Care, and each optional use exactly as its switch stands (a switch off takes back an earlier yes).
  Future<ConsentResult> agree({required String noticeVersion, required bool improve, required bool research});
}

/// Saves through `public.agree_to_care`, all in one transaction on the server.
class SupabaseConsentSaver implements ConsentSaver {
  SupabaseConsentSaver(this.client, {this.timeout = const Duration(seconds: 20)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<ConsentResult> agree({required String noticeVersion, required bool improve, required bool research}) async {
    try {
      final r = await client
          .rpc<dynamic>(
            'agree_to_care',
            params: {'notice_version': noticeVersion, 'improve': improve, 'research': research},
          )
          .timeout(timeout);
      return consentResultFromReply(r);
    } on PostgrestException catch (e) {
      return consentResultFor(e);
    } on TimeoutException {
      return const ConsentFailed(SendCopy.unreachable);
    } catch (_) {
      return const ConsentFailed(SendCopy.unreachable);
    }
  }
}

/// `{"next_step": "health", "improve": false, "research": false}`.
ConsentResult consentResultFromReply(Object? reply) {
  if (reply is Map && reply['next_step'] is String) return Agreed(reply['next_step'] as String);
  return const ConsentFailed(SendCopy.unreachable);
}

/// The server's refusal, as something the screen can act on. Pure, so every case is tested.
ConsentResult consentResultFor(PostgrestException e) => switch (e.message) {
  'parent_consent_needed' => const NeedsParent(),
  'basics_first' => const NeedsBasics(),
  _ => const ConsentFailed(SendCopy.unreachable),
};

final consentSaverProvider = Provider<ConsentSaver>((ref) => SupabaseConsentSaver(ref.read(supabaseProvider)));
