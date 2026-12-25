// Ambulances (`20261224200000_ambulance`), through the app's own SupabaseAmbulanceService, against the real ApneDoctors
// project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/ambulance_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No ambulance
// service is approved live yet, so this proves the other side: signed out nothing opens; a new account's request finds
// none near and makes nothing (call 112 or 108), it has no request, and it reads or changes no service's vehicles,
// requests or jobs (AM-02, AM-07, AM-10).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/book/book.dart' show Here;
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/ambulance.dart';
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
  const ahmedabad = Here(23.03012, 72.53031);

  test('AM-10 signed out, no request, board or job opens', () async {
    final s = SupabaseAmbulanceService(client);
    expect((await s.request(ahmedabad)).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
    expect((await s.board(someone)).ok, isFalse);
    expect((await s.job(someone)).ok, isFalse);
  }, skip: !live);

  test('AM-02 AM-07 AM-10 a new account finds none near, makes nothing and reads no service\'s work', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseAmbulanceService(client);
    // the patient's side: nothing on duty live, so none near, nothing made, nothing open
    expect((await s.request(ahmedabad, landmark: 'Gate 2', shareCard: true)).word, 'none_near');
    final mine = await s.mine();
    expect(mine.ok, isTrue);
    expect(mine.value, isNull);
    expect((await s.request(const Here(51.5, -0.1))).word, 'field_invalid:where');
    expect((await s.cancel(someone)).word, 'not_found');
    // the service's side: not in any service, and no vehicle, request or job of anyone's
    expect((await s.board(someone)).word, 'not_in_org');
    expect((await s.setup(someone)).word, 'not_in_org');
    expect((await s.saveVehicle(someone, null, 'GJ 01 AB 1234', AmbKind.bls)).word, 'not_in_org');
    expect((await s.duty(someone, true, at: ahmedabad)).word, 'not_found');
    expect((await s.where(someone, ahmedabad)).word, 'not_your_part');
    expect((await s.accept(someone, someone, 9)).word, 'not_found');
    expect((await s.job(someone)).word, 'not_found');
    expect((await s.step(someone, 'arrived')).word, 'not_found');
    // the ER told ahead (AE-01, AE-02): no service's hospital list, and no request of anyone's to tell an ER about
    expect((await s.hospitals(someone)).word, 'not_in_org');
    expect((await s.toEr(someone, someone, 'Fainted at home, awake now', null, 12)).word, 'not_found');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
