// Medicines from a pharmacy (`20261224140000_pharmacy_orders`, `20261224150000_order_total_at_the_door`), through the
// app's own SupabaseOrdersService, against the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/orders_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No pharmacy is
// approved live yet, so this proves the other side: signed out nothing opens; a new account finds no pharmacy, has no
// orders, can't send before agreeing to care, and reads no shop's orders, order, register or handover (PO-01, PO-12).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/orders.dart';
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

  test('PO-12 signed out, nothing opens', () async {
    final s = SupabaseOrdersService(client);
    expect((await s.pharmacies()).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
    expect((await s.orgOrders(someone)).ok, isFalse);
    expect((await s.handOver(someone, 'ABCDEF')).ok, isFalse);
  }, skip: !live);

  test('PO-01 PO-12 a new account: no pharmacy yet, no orders, care first, and no shop’s orders', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseOrdersService(client);
    expect((await s.pharmacies()).value, isEmpty, reason: 'no pharmacy is approved live yet');
    expect((await s.mine()).value, isEmpty);
    expect((await s.send(someone, someone, 'pickup')).word, 'consent_needed');
    expect((await s.orgOrders(someone)).word, 'not_in_org');
    expect((await s.order(someone)).word, 'not_found');
    expect((await s.handOver(someone, 'ABCDEF')).word, 'not_found');
    expect((await s.h1(someone)).word, 'not_in_org');
    expect((await s.setDelivers(someone, true)).word, 'not_in_org');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
