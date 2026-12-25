// A place's code from its desk or poster (`place_lookup`), through the app's own SupabaseBookService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/place_code_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No place is on
// ApneDoctors live yet, so this proves the rules around it: signed out nothing is looked up (PC-06); a code typed any
// way that matches nothing is none, never a guess; five in a row, and the next waits a minute (PC-04).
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

  test('PC-L01 signed out, no code is looked up', () async {
    await expectLater(SupabaseBookService(client).lookupCode('RAOC7K'), throwsA(anything));
  }, skip: !live);

  test('PC-L01 signed in: nothing matches is none, never a guess; five in a row and the next waits', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseBookService(client);
    for (final c in ['zzzz-22', 'ZZZZ33', 'zz zz 44', 'ZZZZ55', 'ZZZZ66']) {
      expect(await s.lookupCode(c), isA<CodeNone>(), reason: c);
    }
    final wait = await s.lookupCode('ZZZZ77');
    expect(wait, isA<CodeWait>());
    expect((wait as CodeWait).seconds, inInclusiveRange(1, 60));
    await client.auth.signOut();
  }, skip: !live);
}

class _RealNetwork extends HttpOverrides {}
