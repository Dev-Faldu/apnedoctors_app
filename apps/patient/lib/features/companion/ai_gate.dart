import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/safety_screen.dart';
import 'companion.dart' show aiUseFrom;

/// What the phone answers instead of sending anything to the assistant, in the `ask` function's own shape, or null to
/// send it (AIG-01–AIG-04). Crisis words get the numbers first, on the phone, whatever the plan (the same patterns as
/// the server's screen). After that, words go to the assistant only from an account with a paid plan or credit: the
/// assistant comes with a plan (founder, 2026-12-27), and the privacy notice says where an assistant's words go. The
/// server checks the same again; this means an older server can never answer an account without a plan.
Map<String, Object?>? aiGateFrom({required String words, required bool signedIn, required Object? usage}) {
  final s = screenText(words);
  if (s != null) return {'kind': 'screen', 'reply': s.reply, 'call': s.calls};
  if (!signedIn) return {'kind': 'sign_in'};
  final use = aiUseFrom(usage);
  if (use.plan == null && use.creditRupees <= 0) return {'kind': 'needs_plan'};
  return null;
}

/// [aiGateFrom] with the account's own plan read from the server; unreadable, nothing is sent.
Future<Map<String, Object?>?> aiGate(SupabaseClient client, String words) async {
  final signedIn = client.auth.currentSession != null;
  if (screenText(words) != null || !signedIn) return aiGateFrom(words: words, signedIn: signedIn, usage: null);
  try {
    final usage = await client.rpc<dynamic>('my_ai_usage').timeout(const Duration(seconds: 10));
    return aiGateFrom(words: words, signedIn: true, usage: usage);
  } catch (_) {
    return {'kind': 'failed'};
  }
}
