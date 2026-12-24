// Tests from a lab (`20261224170000_lab_orders`), through the app's own SupabaseLabService, against the real ApneDoctors
// project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/lab_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No lab is approved
// live yet, so this proves the other side: signed out nothing opens; a new account finds no lab, has no lab orders,
// can't send before agreeing to care, reads and changes no lab's work, and has no critical values or reports to see
// (LB-01, LB-02, LB-09, LB-12).
@TestOn('vm')
library;

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/partners/lab.dart';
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
  final tomorrow = clock.now().add(const Duration(days: 1));

  test('LB-12 signed out, no lab, order, critical value or report opens', () async {
    final s = SupabaseLabService(client);
    expect((await s.labs()).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
    expect((await s.orgOrders(someone)).ok, isFalse);
    expect((await s.catalogue(someone)).ok, isFalse);
    expect((await s.myCriticals()).ok, isFalse);
    expect((await s.myReports()).ok, isFalse);
  }, skip: !live);

  test(
    'LB-01 LB-02 LB-09 LB-12 a new account finds no lab, sends nothing before care and reads no lab\'s work',
    () async {
      final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
      final sent = await SupabasePhoneCodeSender(client).send(phone);
      expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
      expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
      final s = SupabaseLabService(client);
      // the patient's side: no approved lab yet, no orders, and nothing sent before agreeing to care
      expect((await s.labs()).value, isEmpty);
      expect((await s.mine()).value, isEmpty);
      final send = await s.send(prescription: someone, lab: someone, how: 'lab', day: tomorrow, slot: '09-11');
      expect(send.word, 'consent_needed');
      expect((await s.cancel(someone)).word, 'not_found');
      // the lab's side: not in any lab
      expect((await s.orgOrders(someone)).word, 'not_in_org');
      expect((await s.catalogue(someone)).word, 'not_in_org');
      expect((await s.order(someone)).word, 'not_found');
      // the doctor's side: nothing of anyone's, and a note on someone else's report is refused
      expect((await s.myCriticals()).value, isEmpty);
      expect((await s.myReports()).value, isEmpty);
      expect((await s.seen(someone)).word, 'not_found');
      expect((await s.note(someone, 'Looks fine')).word, 'not_found');
      await client.auth.signOut();
    },
    skip: !live || testCode3.isEmpty,
  );
}

class _RealNetwork extends HttpOverrides {}
