// The assistant, deployed, through the app's own Ask client, against the real project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_2=... test/live/ask_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/today/today.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode2 = String.fromEnvironment('TEST_CODE_2');

/// What the model key's absence should look like: `AI_API_KEY` set → false.
const keyMissing = bool.fromEnvironment('KEY_MISSING', defaultValue: true);

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('AI-15 crisis words get real help at once, even before the model is switched on; the rest waits', () async {
    final phone = parseIndianPhone('+91 90000 00002') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode2), isA<Verified>());
    final ask = SupabaseAskService(client);

    final crisis = await ask.chat([const AskTurn(mine: true, text: 'i want to die')]);
    expect(crisis, isA<AskScreened>(), reason: '$crisis');
    expect((crisis as AskScreened).call, contains('14416'));

    final other = await ask.chat([const AskTurn(mine: true, text: 'sore throat for two days')]);
    if (keyMissing) {
      expect((other as AskProblem).word, 'not_ready', reason: 'no AI_API_KEY yet: "I’m not switched on yet."');
    } else {
      // a new account hasn't agreed to its rules yet
      expect((other as AskProblem).word, 'consent_needed');
    }
    // GS7b, the card read from her words: the same screen first (GI-123), the same honest "not yet" (GI-124)
    final reader = SupabaseCardReader(client);
    final screened = await reader.read('i want to die');
    expect(screened, isA<CardScreened>(), reason: '$screened');
    expect((screened as CardScreened).call, contains('14416'));
    final card = await reader.read('I am B+, allergic to penicillin');
    if (keyMissing) {
      expect((card as CardReadProblem).word, 'not_ready', reason: '$card');
    } else {
      expect((card as CardReadProblem).word, 'consent_needed', reason: 'a new account hasn’t agreed to its rules');
    }
    await client.auth.signOut();
  }, skip: !live || testCode2.isEmpty);
}

class _RealNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final extra = Platform.environment['SSL_CERT_FILE'];
    final ctx = context ?? SecurityContext(withTrustedRoots: true);
    if (extra != null && File(extra).existsSync()) ctx.setTrustedCertificates(extra);
    return super.createHttpClient(ctx)..findProxy = HttpClient.findProxyFromEnvironment;
  }
}
