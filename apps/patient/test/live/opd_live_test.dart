// OPD tokens from a hospital's desk (`opd_preview`, `opd_join`, `my_opd_tokens`, `opd_move_answer`, `opd_leave` and the
// hospital's `hos_opd_*`), through the app's own SupabaseOpdService and SupabaseApneDoctorsOsService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/opd_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No hospital is
// approved live yet, so this proves the other side: signed out nothing opens; a new account that hasn't agreed to
// care follows no token and answers no move (HOP-09, HOP-10); and nobody outside a hospital's team gives a token,
// steps one, asks, answers or accepts a move, or reads a hospital's OPD (HOP-02 … HOP-08).
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/opd/opd.dart';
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

  test('OPD-L12 signed out, no slip is looked up and no token read', () async {
    final s = SupabaseOpdService(client);
    expect((await s.preview('K7M2QP')).ok, isFalse);
    expect((await s.mine()).ok, isFalse);
  }, skip: !live);

  test('OPD-L12 a new account follows nothing before care, and runs no hospital’s OPD', () async {
    final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
    final s = SupabaseOpdService(client);
    expect((await s.preview('k7m-2qp')).word, 'consent_needed');
    expect((await s.join('K7M2QP')).word, 'consent_needed');
    expect((await s.mine()).word, 'consent_needed');
    expect((await s.answer(someone, yes: true)).word, 'consent_needed');
    expect((await s.leave(someone)).word, 'consent_needed');
    final os = SupabaseApneDoctorsOsService(client, someone);
    expect((await os.opdToken(someone, name: 'Ravi Kumar', age: 42)).word, 'not_in_org');
    for (final w in [
      OsWork.opdDoctor(someone, minutes: 10),
      OsWork.opdPause(someone, true),
      OsWork.opdStep(someone, 'called'),
      OsWork.opdMoveAsk(someone, someone),
      OsWork.opdMoveDesk(someone, yes: true),
      OsWork.opdMoveDecide(someone, accept: true),
      OsWork.opdMoveWithdraw(someone),
    ]) {
      expect((await os.work(w)).word, 'not_in_org', reason: w.fn);
    }
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
