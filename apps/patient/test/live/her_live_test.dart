// Her space, as the real app keeps it (SupabaseHerService, SupabaseHerDeepService, SupabaseSpaceService and
// SupabaseYouService, the ones LiveHer uses), against the real ApneDoctors Supabase project, after
// `20261208090000_her_space_open` went live (2026-12-22): Woman now, the Aadhaar check at the door later. A woman and a
// man, each on their own phone (their own client). Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_2=... --dart-define=TEST_CODE_3=... \
//     test/live/her_live_test.dart
// Uses two Supabase test numbers (fixed codes, no SMS is sent); the codes are given at run time, never in the repo.
// Both accounts are deleted afterwards through the Management API.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_deep.dart';
import 'package:apnedoctors/features/space/space.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode2 = String.fromEnvironment('TEST_CODE_2');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

/// Signs one person in on their own client and gets them through About you and their rules.
Future<void> _person(SupabaseClient client, String number, String code, Basics basics) async {
  final phone = parseIndianPhone(number) as PhoneOk;
  expect(await SupabasePhoneCodeSender(client).send(phone, create: true), isA<CodeSent>());
  expect(await SupabaseCodeVerifier(client).verify(phone, code), isA<Verified>());
  final saved = await SupabaseBasicsSaver(client).save(basics);
  expect(saved, isA<Saved>(), reason: '$saved');
  expect(
    await SupabaseConsentSaver(client).agree(noticeVersion: Notice.version, improve: false, research: false),
    isA<Agreed>(),
  );
}

void main() {
  late SupabaseClient priyaPhone;
  late SupabaseClient rohanPhone;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork(); // flutter_test blocks HTTP; this test needs the real network
    priyaPhone = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
    rohanPhone = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() {
    priyaPhone.dispose();
    rohanPhone.dispose();
  });

  test(
    'J-79 live: a woman from About you opens her space without Aadhaar; her ring, Undo, how today feels, log today, '
    'the opt-in, delete it all; a man is refused (HO-01 HO-02 HS HD-03 HD-13)',
    () async {
      final today = istToday(DateTime.now());
      await _person(
        priyaPhone,
        '+91 90000 00002',
        testCode2,
        Basics(firstName: 'Priya', lastName: 'Sharma', gender: Gender.woman, birth: BirthMonth(today.year - 22, 3)),
      );
      await _person(
        rohanPhone,
        '+91 90000 00003',
        testCode3,
        Basics(firstName: 'Rohan', lastName: 'Mehta', gender: Gender.man, birth: BirthMonth(today.year - 24, 7)),
      );

      // HO-01: the door is open for her on About you alone; the check isn't at it yet
      final her = SupabaseHerService(priyaPhone);
      final deep = SupabaseHerDeepService(priyaPhone);
      final door = await SupabaseSpaceService(priyaPhone).genderCheck();
      expect(door, isNotNull);
      expect(door!.opens, isTrue);
      expect(door.needsCheck, isFalse);
      expect(door.checked, isFalse);

      // H2 → H8: she turns it on where she is
      expect(await deep.setStage(HerStage.periods), isNull);
      final first = await her.load();
      expect(first, isNotNull, reason: 'refused: ${her.refusal}');
      expect(first!.stage, HerStage.periods);
      expect(first.teen, isFalse);
      expect(first.periods, isEmpty);

      // H1: her period started three days ago; Undo takes it back; again, and it stays
      final started = today.subtract(const Duration(days: 3));
      final w = await her.started(started);
      expect(w, isA<HerOk>());
      expect(await her.undo(started), isA<HerOk>());
      expect((await her.load())!.periods, isEmpty);
      expect(await her.started(started), isA<HerOk>());
      final ring = HerRhythm.of((await her.load())!);
      expect(ring.day, 4);

      // how today feels, saved and read back
      expect(await her.logDay(today, {Feeling.calm, Feeling.cramps}), isA<HerOk>());
      expect((await her.load())!.feelingsOn(today), {Feeling.calm, Feeling.cramps});

      // H3: log today with a cup
      expect(await deep.logBody(today, flow: HerFlow.values[1], pain: Pain.values[1], product: Product.cup), isNull);
      final more = await deep.more();
      expect(more, isNotNull);
      expect(more!.todayLog?.product, Product.cup);

      // H13: the opt-in to make ApneDoctors better, on and off again, through her rules
      final you = SupabaseYouService(priyaPhone);
      expect(await you.setUse('improve', true), YouSave.saved);
      expect((await you.load())!.improve, isTrue);
      expect(await you.setUse('improve', false), YouSave.saved);
      expect((await you.load())!.improve, isFalse);

      // HO-02: a man from About you is refused at the server, whatever the app does
      final his = SupabaseHerService(rohanPhone);
      final hisDoor = await SupabaseSpaceService(rohanPhone).genderCheck();
      expect(hisDoor!.opens, isFalse);
      expect(await his.load(), isNull);
      expect(his.refusal, 'her_needs_check');
      expect(await SupabaseHerDeepService(rohanPhone).setStage(HerStage.periods), 'her_needs_check');

      // H13: delete it all; her space stays, empty
      expect(await deep.clearAll(), isNull);
      final after = await her.load();
      expect(after!.periods, isEmpty);
      expect(after.feelingsOn(today), isEmpty);
      expect((await deep.more())!.logs, isEmpty);
    },
    skip: !live || testCode2.isEmpty || testCode3.isEmpty
        ? 'live only: --dart-define=LIVE=true --dart-define=TEST_CODE_2=... --dart-define=TEST_CODE_3=...'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

class _RealNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final extra = Platform.environment['SSL_CERT_FILE'];
    final ctx = context ?? SecurityContext(withTrustedRoots: true);
    if (extra != null && File(extra).existsSync()) ctx.setTrustedCertificates(extra);
    return super.createHttpClient(ctx)..findProxy = HttpClient.findProxyFromEnvironment;
  }
}
