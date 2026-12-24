// A pharmacy's stock and money (`20261224160000_pharmacy_stock`), through the app's own SupabaseOrdersService, against
// the real ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/stock_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No pharmacy is
// approved live yet, so this proves the other side: signed out nothing opens; a new account reads and changes no shop's
// stock, lists or money (PS-01, PS-08).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/orders.dart';
import 'package:apnedoctors/features/partners/stock.dart';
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
  final batch = (
    id: null,
    name: 'Azithral 500 tablet',
    batch: 'B23K9',
    expiry: DateTime(2028, 6),
    packs: 6,
    mrpPaise: 11900,
    distributor: null,
    reorderAt: null,
    h1: true,
  );

  test('PS-08 signed out, no shop\'s stock or money opens', () async {
    final s = SupabaseOrdersService(client);
    expect((await s.orgStock(someone)).ok, isFalse);
    expect((await s.orgMoney(someone)).ok, isFalse);
    expect((await s.stockSave(someone, batch)).ok, isFalse);
  }, skip: !live);

  test('PS-01 PS-08 a new account reads and changes no shop\'s stock, lists or money', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseOrdersService(client);
    expect((await s.orgStock(someone)).word, 'not_in_org');
    expect((await s.stockSave(someone, batch)).word, 'not_in_org');
    expect((await s.stockMove(someone, 1, StockReason.sold)).word, 'not_found');
    expect((await s.stockRemove(someone)).word, 'not_found');
    expect((await s.stockApprove(someone, 'reorder', null, const [StockLine('ORS sachet', 1)])).word, 'not_in_org');
    expect((await s.orgMoney(someone)).word, 'not_in_org');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
