// Equipment rentals (`20261224220000_equipment`), through the app's own SupabaseEquipmentService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/equipment_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No rental shop is
// approved live yet, so this proves the other side: signed out nothing opens; a new account finds no shop, has no
// rentals, can't ask before agreeing to care, and reads or changes no shop's items or rentals (EQ-04, EQ-08, EQ-10).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/equipment.dart';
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
  EqAsk ask() => EqAsk(
    shop: someone,
    kind: EqKind.wheelchair,
    fromDay: DateTime.now().toUtc().add(const Duration(days: 1)),
    days: 7,
    address: '14 Sunrise Park, Bodakdev, Ahmedabad',
    pincode: '380054',
  );

  test('EQ-10 signed out, no shop, item or rental opens', () async {
    final s = SupabaseEquipmentService(client);
    expect((await s.shops()).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
    expect((await s.board(someone)).ok, isFalse);
    expect((await s.ask(ask())).ok, isFalse);
    expect((await s.clean(someone, 'Wiped')).ok, isFalse);
  }, skip: !live);

  test('EQ-04 EQ-08 a new account finds no shop, asks for nothing before care, reads no shop\'s work', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseEquipmentService(client);
    // the patient's side: no shop approved live, nothing of their own, nothing asked before care consent
    expect((await s.shops()).value, isEmpty);
    expect((await s.mine()).value, isEmpty);
    expect((await s.ask(ask())).word, 'consent_needed');
    expect((await s.cancel(someone)).word, 'not_found');
    // the shop's side: in no shop, and nothing of anyone's
    expect((await s.board(someone)).word, 'not_in_org');
    final add = await s.saveItem(
      someone,
      null,
      kind: EqKind.wheelchair,
      name: 'Wheelchair',
      dayPaise: 8000,
      depositPaise: 200000,
    );
    expect(add.word, 'not_in_org');
    expect((await s.clean(someone, 'Wiped')).word, 'not_found');
    expect((await s.step(someone, 'out', rupees: 0)).word, 'not_found');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
