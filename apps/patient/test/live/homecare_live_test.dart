// Care at home (`20261224190000_home_care`), through the app's own SupabaseHomeCareService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/homecare_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No home care agency
// is approved live yet, so this proves the other side: signed out nothing opens; a new account finds no agency, has no
// visits, asks for nothing before agreeing to care, and reads or changes no agency's day, visit or note (HC-02, HC-05,
// HC-08).
@TestOn('vm')
library;

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/homecare.dart';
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

  const someone = '00000000-0000-0000-0000-000000000000';
  final tomorrow = istDay(clock.now()).add(const Duration(days: 1));

  test('HC-08 signed out, no agency, visit or note opens', () async {
    final s = SupabaseHomeCareService(client);
    expect((await s.agencies()).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
    expect((await s.day(someone, tomorrow)).ok, isFalse);
    expect((await s.visit(someone)).ok, isFalse);
  }, skip: !live);

  test('HC-02 HC-05 HC-08 a new account asks for nothing before care and reads no agency\'s work', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseHomeCareService(client);
    // the patient's side: no agency approved yet, no visits, nothing asked for before agreeing to care
    expect((await s.agencies()).value, isEmpty);
    expect((await s.mine()).value, isEmpty);
    final ask = await s.ask(
      CareAsk(
        service: someone,
        day: tomorrow,
        slot: '09-11',
        address: '12, Shanti Kunj, Satellite Road, Ahmedabad',
        pincode: '380015',
      ),
    );
    expect(ask.word, 'consent_needed');
    expect((await s.cancel(someone)).word, 'not_found');
    expect((await s.newCode(someone)).word, 'not_found');
    // the agency's side: not in any agency, and no visit or note of anyone's
    expect((await s.day(someone, tomorrow)).word, 'not_in_org');
    expect((await s.setup(someone)).word, 'not_in_org');
    expect((await s.visit(someone)).word, 'not_found');
    expect((await s.assign(someone, someone)).word, 'not_found');
    expect((await s.signNote(someone)).word, 'not_found');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
