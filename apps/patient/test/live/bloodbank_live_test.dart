// Blood banks (`20261224210000_blood_bank`), through the app's own SupabaseBloodBankService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/bloodbank_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No blood centre is
// approved live yet and the test account isn't a verified doctor, so this proves the other side: signed out nothing
// opens; a new account lists no centre, has no requests, can't ask for blood, and reads or changes no centre's shelf or
// requests (BB-03, BB-04, BB-08, BB-10).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/bloodbank.dart';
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
  XmAsk ask() => XmAsk(
    bank: someone,
    visit: someone,
    component: BloodComponent.packedRedCells,
    units: 1,
    neededOn: DateTime.now().toUtc(),
    consent: true,
  );

  test('BB-10 signed out, no centre, shelf or request opens', () async {
    final s = SupabaseBloodBankService(client);
    expect((await s.centres()).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
    expect((await s.stock(someone)).ok, isFalse);
    expect((await s.board(someone)).ok, isFalse);
    expect((await s.send(ask())).ok, isFalse);
  }, skip: !live);

  test('BB-03 BB-04 BB-08 a new account lists no centre, asks for nothing, reads no centre\'s work', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseBloodBankService(client);
    // the doctor's side: not a verified doctor
    expect((await s.centres()).word, 'not_a_verified_doctor');
    expect((await s.mine()).word, 'not_a_verified_doctor');
    expect((await s.send(ask())).word, 'not_a_verified_doctor');
    expect((await s.cancel(someone)).word, 'not_a_verified_doctor');
    // the centre's side: in no centre, and no bag or request of anyone's
    expect((await s.stock(someone)).word, 'not_in_org');
    expect((await s.board(someone)).word, 'not_in_org');
    final add = await s.addBag(
      someone,
      bagNo: 'RC-24-00117',
      group: BloodGroup.bPos,
      component: BloodComponent.packedRedCells,
      collectedOn: DateTime.utc(2026, 12, 20),
      expiresOn: DateTime.utc(2027, 1, 20),
    );
    expect(add.word, 'not_in_org');
    expect((await s.discard(someone, 'Seal broken')).word, 'not_found');
    expect((await s.step(someone, 'sample')).word, 'not_found');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
