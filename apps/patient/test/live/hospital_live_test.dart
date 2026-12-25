// ApneDoctors OS (`hos_board`, `hos_work`, `hos_attend` and each change of the day), through the app's own SupabaseApneDoctorsOsService, against the real
// ApneDoctors project. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/hospital_live_test.dart
// Uses a Supabase test number (fixed code, no SMS); the code is given at run time, never in the repo. No hospital is
// approved live yet, so this proves the other side: nobody outside a hospital's team opens it (HOS-01), signed out or
// signed in, a desk code that isn't a hospital's starts no shift (HOS-11), and no change of a hospital's day is made
// from outside its team (HOS-14 … HOS-27).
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
    expect((await os.giveDose(someone)).word, 'not_found');
    final day = DateTime(2026, 12, 26);
    for (final w in [
      OsWork.ward('Ward 9'),
      OsWork.dept('Medicine'),
      OsWork.otCase(day, 'OT 1', 'Dr Rao', 'Knee replacement', 'Ravi'),
      OsWork.ndps('Inj. Morphine 10 mg', 'opening', 10),
      OsWork.storeItem('Suture 2-0', 'box', 4),
      OsWork.erAdd('Ravi', 40, 2, 'Chest pain'),
      OsWork.complaint('Ravi', 'Waited too long'),
      OsWork.estimate(
        patient: 'Ravi',
        procedure: 'Hernia repair',
        payer: Payer.cash,
        lines: const [OsBillLine('Surgery', 4500000)],
        daysLow: 2,
        daysHigh: 3,
      ),
    ]) {
      expect((await os.work(w)).word, 'not_in_org', reason: w.fn);
    }
    // OPD (HOP-02 … HOP-08): a new account gives no token and moves nobody in a hospital it isn't in
    for (final w in [
      OsWork.opdStep(someone, 'called'),
      OsWork.opdMoveAsk(someone, someone),
      OsWork.opdMoveDesk(someone, yes: true),
      OsWork.opdMoveDecide(someone, accept: true),
    ]) {
      expect((await os.work(w)).word, 'not_in_org', reason: w.fn);
    }
    expect((await os.opdToken(someone, name: 'Ravi Kumar')).word, 'not_in_org');
    // an ambulance coming (AE-04, AE-05): nothing of anyone's to say ready to or put on a board
    expect((await os.work(OsWork.erReady(someone))).word, 'not_found');
    expect((await os.work(OsWork.erReceive(someone, 2))).word, 'not_found');
    await client.auth.signOut();
  }, skip: !live || testCode3.isEmpty);
}

class _RealNetwork extends HttpOverrides {}
