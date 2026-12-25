// Questions saved for a doctor's brief (READY: `my_questions`, `save_question`, `delete_question`), through the app's
// own SupabaseBookService, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/questions_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No doctor is on
// ApneDoctors live yet, so this proves the rules around it: signed out nothing opens; a new account has no care consent,
// so nothing is read or saved (VQ-07); nobody deletes a question that isn't theirs (VQ-05).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('VQ-L01 signed out, nothing is read or saved', () async {
    final s = SupabaseBookService(client);
    await expectLater(s.questions(), throwsA(anything));
    expect(await s.saveQuestion('00000000-0000-0000-0000-000000000000', 'Can I travel?'), isNotNull);
  }, skip: !live);

  test('VQ-L01 a new account: care consent first; nobody else\'s question to delete', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseBookService(client);
    await expectLater(
      s.questions(),
      throwsA(isA<PostgrestException>().having((e) => e.message, 'word', 'consent_needed')),
    );
    expect(await s.saveQuestion('00000000-0000-0000-0000-000000000000', 'Can I travel?'), 'consent_needed');
    expect(await s.deleteQuestion('00000000-0000-0000-0000-000000000000'), 'not_found');
    await client.auth.signOut();
  }, skip: !live);
}

class _RealNetwork extends HttpOverrides {}
