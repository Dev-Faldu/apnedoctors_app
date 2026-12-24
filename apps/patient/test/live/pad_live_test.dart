// The pad (P12–P25), through the app's own SupabasePadService, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/pad_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No verified
// doctor exists live yet, so this proves the other side: nobody but a verified doctor reaches a pad, a brief, a
// template, their words or what they signed (PD-01, PD-06), signed out or signed in.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

/// A visit id that belongs to nobody.
const _nobody = '00000000-0000-4000-8000-000000000000';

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

  test('PD-01 PD-06 signed out, the pad\'s functions are closed', () async {
    final pad = SupabasePadService(client);
    final r = await pad.open(_nobody);
    expect(r.rx, isNull);
    expect(r.word, isNotNull);
    expect(await _refusal(pad.templates), isNotNull);
    expect(await _refusal(pad.history), isNotNull);
  }, skip: !live);

  test('PD-01 PD-06 a new account that isn\'t a verified doctor is refused everywhere on the pad', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final pad = SupabasePadService(client);
    const no = 'not_a_verified_doctor';

    expect((await pad.open(_nobody)).word, no);
    expect((await pad.sign(_nobody)).word, no);
    expect((await pad.repeatLast(_nobody)).word, no);
    expect((await pad.saveItem(_nobody, const RxItem(name: 'Paracetamol 500 mg', morning: true))).word, no);
    expect(await _refusal(() => pad.brief(_nobody)), no);
    expect(await _refusal(pad.templates), no);
    expect(await _refusal(pad.history), no);
    expect(await _refusal(pad.words), no);
    expect(await pad.saveTemplate(_nobody, 'Sore throat, adult'), no);
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
