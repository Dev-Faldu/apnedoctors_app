// Messages with your doctor (MSG: `msg_doctors`, `msg_thread`, `msg_send`, and the doctor's `doctor_threads`,
// `doctor_thread`, `doctor_reply`, `doctor_set_messages`), through the app's own SupabaseBookService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/messages_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No doctor is on
// ApneDoctors live yet, so this proves the rules around it: signed out nothing opens; a new account has no care
// consent, so it reads and sends nothing (PM-07); it is no doctor, so it reads no doctor's messages and replies to none.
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
const _nobody = '00000000-0000-0000-0000-000000000000';

Matcher _word(String w) => throwsA(isA<PostgrestException>().having((e) => e.message, 'word', w));

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('MSG-L01 signed out, nothing is read or sent', () async {
    final s = SupabaseBookService(client);
    await expectLater(s.msgDoctors(), throwsA(anything));
    expect(await s.msgSend(_nobody, 'Hello'), isNotNull);
    await expectLater(s.doctorMsgs(), throwsA(anything));
  }, skip: !live);

  test('MSG-L01 a new account: care consent first; no doctor\'s messages to read or answer', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseBookService(client);
    await expectLater(s.msgDoctors(), _word('consent_needed'));
    await expectLater(s.msgThread(_nobody), _word('consent_needed'));
    expect(await s.msgSend(_nobody, 'Hello'), 'consent_needed');
    await expectLater(s.doctorMsgs(), _word('not_a_verified_doctor'));
    expect(await s.doctorReply(_nobody, 'Hi'), 'not_a_verified_doctor');
    expect(await s.doctorSetMessages(on: true, hours: 24), 'not_a_verified_doctor');
    await client.auth.signOut();
  }, skip: !live);
}

class _RealNetwork extends HttpOverrides {}
