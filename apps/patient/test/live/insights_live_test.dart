// P10a's counts (`my_practice_weeks`), through the app's own SupabaseInsightsService, against the real ApneDoctors
// project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/insights_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No verified
// doctor exists live yet, so this proves the other side: nobody but a verified doctor reads a practice's weeks (PI-03),
// signed out or signed in.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/pro/insights.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

Future<String?> _refusal(Future<Object?> Function() call) async {
  try {
    await call();
    return null;
  } on PostgrestException catch (e) {
    return e.message;
  }
}

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('PI-03 signed out, a practice\'s weeks are closed', () async {
    expect(await _refusal(() => SupabaseInsightsService(client).weeks()), isNotNull);
  }, skip: !live);

  test('PI-03 a new account that isn\'t a verified doctor can\'t read any weeks', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final insights = SupabaseInsightsService(client);
    expect(await _refusal(insights.weeks), 'not_a_verified_doctor');
    expect(await _refusal(() => insights.weeks(count: 26)), 'not_a_verified_doctor');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
