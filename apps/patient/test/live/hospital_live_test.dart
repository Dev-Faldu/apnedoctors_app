// ApneDoctors OS (`hos_board`, `hos_attend`), through the app's own SupabaseApneDoctorsOsService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/hospital_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No hospital is
// approved live yet, so this proves the other side: nobody outside a hospital's team opens it (HOS-01), signed out or
// signed in, and a desk code that isn't a hospital's starts no shift (HOS-11).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');
const someone = '00000000-0000-0000-0000-000000000000';

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork();
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('HOS-01 signed out, no hospital opens', () async {
    final r = await SupabaseApneDoctorsOsService(client, someone).hospital();
    expect(r.ok, isFalse);
  }, skip: !live);

  test('HOS-01 HOS-11 a new account outside any hospital opens none and starts no shift', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final os = SupabaseApneDoctorsOsService(client, someone);
    expect((await os.hospital()).word, 'not_in_org');
    expect((await os.checkIn('ZZ-ZZZZ')).word, 'code_wrong');
    expect((await os.bedCleaned(someone)).word, 'not_found');
    expect((await os.giveDose('d-1')).word, 'soon', reason: 'parts with no server part yet say soon');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
