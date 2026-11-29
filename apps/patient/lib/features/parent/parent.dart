import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/backend/backend.dart';
import '../../shared/indian_phone.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;

/// GS4 · G11 a parent's yes (13–17), the free way: the teen asks with their parent's number, sends the message
/// themselves (WhatsApp or a text), and the parent signs in with that number to answer.

/// Copy for the teen's side (sentence case; headlines lowercase, as on Welcome).
abstract final class ParentCopy {
  static const askHeadline = 'one quick yes\nfrom a parent.';

  /// What waits for a parent's yes, by law (DPDP) and by our rules: chat with doctors, public posts, medicines.
  static String askWhy(int? age) =>
      '${age == null ? 'You’re under 18' : 'You’re $age'}, so a parent or guardian says yes before you chat with '
      'doctors, post or order medicines.';
  static const numberLabel = 'Your parent’s mobile number';
  static const numberHelp = 'Next, you’ll send them a message on WhatsApp or by text.';
  static const ask = 'Ask my parent';
  static const asking = 'Asking';
  static const ownNumber = 'This needs to be your parent’s own number.';
  static String wait(int seconds) => 'You can ask again in $seconds seconds.';

  static const sendHeadline = 'now send it\nto them.';
  static const sendWhy = 'Here’s the message. It opens ready to send, so you just tap send.';
  static const whatsapp = 'Send on WhatsApp';
  static const text = 'Send as a text message';
  static const sent = 'I’ve sent it';
  static const noWhatsapp = 'WhatsApp isn’t on this phone. Send it as a text message instead.';
  static const noTexts = 'This phone can’t send texts. Try WhatsApp instead.';

  static const waitHeadline = 'waiting for\nyour parent.';
  static String askedLine(PhoneOk p) => 'Asked +91 ${p.display}';
  static const waitWhy = 'This page checks by itself. Chats with doctors, posts and medicines wait for their yes.';
  static const alreadyTitle = 'While you wait, you can already';
  static const already = ['Book visits with them', 'See your records', 'Use your emergency card'];
  static const theySee = 'They’ll see what they approve, and what’s done for you. You see it too.';
  static const sendAgain = 'Send it again';
  static const change = 'Change the number';

  static const yesHeadline = 'your parent\nsaid yes!';
  static const yesWhy = 'You can chat with doctors and order medicines now. Next: your health, your rules.';
  static const next = 'Continue';

  static const noHeadline = 'not this\ntime.';
  static const noWhy = 'Your parent said no for now. Talk to them, and ask again whenever you’re both ready.';
  static const expiredHeadline = 'the request\nran out.';
  static const expiredWhy = 'Requests last 7 days. Ask again whenever you’re ready.';
  static const askAgain = 'Ask again';

  static const eighteenHeadline = 'welcome\nto 18.';
  static const eighteenWhy = 'You don’t need a parent’s yes any more. Next: your health, your rules.';

  static const steps = ['Asked', 'Sent', 'Their yes'];

  /// The message the teen sends, in their name, with the number their parent signs in with.
  static String message({required String firstName, required PhoneOk parent}) {
    final name = firstName.trim().isEmpty ? '' : ' – ${firstName.trim()}';
    return 'Hi! I’m setting up ApneDoctors, a health app. I’m under 18, so India’s privacy law needs a parent’s okay '
        'first. Could you open ApneDoctors, sign in with this number (+91 ${parent.display}) and say yes or no? '
        'Thank you!$name';
  }
}

/// Copy for the parent's side.
abstract final class AnswerCopy {
  static String headline(String name) => '$name asked\nyou to say yes.';
  static String who(String name, int age) => '$name, $age, is setting up ApneDoctors and asked for your yes.';
  static const why = 'India’s privacy law asks a parent to say yes first.';
  static String lets(String name) => 'Your yes lets $name chat with doctors, post and order medicines.';
  static String sees(String name) =>
      'You can book and pay for $name, and see their visits and reports. $name sees everything you do.';
  static String ends(String name) => 'It ends on $name’s 18th birthday. Then $name decides who sees what.';
  static const yes = 'Yes, I’m the parent';
  static const no = 'No';
  static const answering = 'Saving';

  static const thanksHeadline = 'thank\nyou.';
  static String thanks(String name) => '$name can carry on now.';
  static const okayHeadline = 'okay.';
  static String okay(String name) => 'We’ve let $name know.';
  static const setUp = 'Set up ApneDoctors for yourself';
  static const notOpen = 'This request has already been answered, or it ran out.';
}

/// A request waiting for this parent's answer (only a first name and age are shown).
@immutable
class ParentRequest {
  const ParentRequest({required this.id, required this.firstName, required this.age});
  final String id;
  final String firstName;
  final int age;

  static ParentRequest? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['request_id'], name = j['first_name'], age = j['age'];
    if (id is! String || age is! int) return null;
    return ParentRequest(id: id, firstName: name is String ? name : '', age: age);
  }
}

/// Where a teen's request stands.
enum ParentState { needed, pending, granted, declined, expired, notNeeded }

@immutable
class ParentStatus {
  const ParentStatus({required this.state, this.parent});
  final ParentState state;

  /// The number the teen asked, if they have.
  final PhoneOk? parent;

  static ParentStatus fromJson(Object? j) {
    if (j is! Map) return const ParentStatus(state: ParentState.needed);
    final req = j['request'];
    final phone = req is Map && req['parent_phone'] is String ? parseIndianPhone('+${req['parent_phone']}') : null;
    final state = switch (j['consent']) {
      'pending' => ParentState.pending,
      'granted' => ParentState.granted,
      'declined' => ParentState.declined,
      'expired' => ParentState.expired,
      'not_needed' => ParentState.notNeeded,
      _ => ParentState.needed,
    };
    return ParentStatus(
      state: j['age_band'] == '18+' ? ParentState.notNeeded : state,
      parent: phone is PhoneOk ? phone : null,
    );
  }
}

sealed class AskResult {
  const AskResult();
}

class Asked extends AskResult {
  const Asked();
}

enum AskRefusal { ownNumber, invalid, notTeen, alreadyGranted }

class AskRefused extends AskResult {
  const AskRefused(this.kind);
  final AskRefusal kind;
}

/// Asked a minute ago: try again after [seconds] (the server's own wait).
class AskWait extends AskResult {
  const AskWait(this.seconds);
  final int seconds;
}

class AskFailed extends AskResult {
  const AskFailed(this.message);
  final String message;
}

sealed class AnswerResult {
  const AnswerResult();
}

class Answered extends AnswerResult {
  const Answered({required this.approved});
  final bool approved;
}

/// Answered already, replaced, run out, or not this number's to answer.
class AnswerClosed extends AnswerResult {
  const AnswerClosed();
}

class AnswerFailed extends AnswerResult {
  const AnswerFailed(this.message);
  final String message;
}

/// Talks to the server about a parent's yes. Screens ask; tests swap in their own.
abstract class ParentService {
  Future<AskResult> ask(PhoneOk parent);

  /// Null when the server couldn't be reached (the screen keeps what it shows).
  Future<ParentStatus?> status();

  /// Requests waiting for the signed-in person's answer. Null when it couldn't be checked.
  Future<List<ParentRequest>?> pending();

  Future<AnswerResult> answer(String requestId, {required bool approve});
}

class SupabaseParentService implements ParentService {
  SupabaseParentService(this.client, {this.timeout = const Duration(seconds: 15)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<AskResult> ask(PhoneOk parent) async {
    try {
      await client.rpc<dynamic>('request_parent_consent', params: {'parent_phone': parent.e164}).timeout(timeout);
      return const Asked();
    } on PostgrestException catch (e) {
      return askResultFor(e);
    } catch (_) {
      return const AskFailed(SendCopy.unreachable);
    }
  }

  @override
  Future<ParentStatus?> status() async {
    try {
      return ParentStatus.fromJson(await client.rpc<dynamic>('my_parent_status').timeout(timeout));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<ParentRequest>?> pending() async {
    try {
      final r = await client.rpc<dynamic>('my_parent_requests').timeout(timeout);
      if (r is! List) return null;
      return [for (final j in r) ?ParentRequest.fromJson(j)];
    } catch (_) {
      return null;
    }
  }

  @override
  Future<AnswerResult> answer(String requestId, {required bool approve}) async {
    try {
      final r = await client
          .rpc<dynamic>('answer_parent_request', params: {'request_id': requestId, 'approve': approve})
          .timeout(timeout);
      return Answered(approved: r is Map && r['status'] == 'approved');
    } on PostgrestException catch (e) {
      return e.message == 'request_not_open' || e.message == 'request_not_yours'
          ? const AnswerClosed()
          : const AnswerFailed(SendCopy.unreachable);
    } catch (_) {
      return const AnswerFailed(SendCopy.unreachable);
    }
  }
}

/// The server's refusal of a request, as something the screen can act on. Pure, so every case is tested.
AskResult askResultFor(PostgrestException e) => switch (e.message) {
  'own_number' => const AskRefused(AskRefusal.ownNumber),
  'phone_invalid' => const AskRefused(AskRefusal.invalid),
  'not_a_teen' => const AskRefused(AskRefusal.notTeen),
  'already_granted' => const AskRefused(AskRefusal.alreadyGranted),
  'wait' => AskWait(int.tryParse(e.details?.toString() ?? '') ?? 60),
  _ => const AskFailed(SendCopy.unreachable),
};

final parentServiceProvider = Provider<ParentService>((ref) => SupabaseParentService(ref.read(supabaseProvider)));

/// Opens a link in another app (WhatsApp, Messages). Answers whether something opened it. Tests swap in their own.
typedef Opener = Future<bool> Function(Uri uri);

final openerProvider = Provider<Opener>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  },
);

/// WhatsApp, straight to the parent's chat with the message typed in.
Uri whatsappLink(PhoneOk parent, String message) =>
    Uri.https('wa.me', '/${parent.e164.replaceAll('+', '')}', {'text': message});

/// The phone's own Messages app, to the parent, with the message typed in.
Uri textLink(PhoneOk parent, String message) =>
    Uri(scheme: 'sms', path: parent.e164, queryParameters: {'body': message});
