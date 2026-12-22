// Fam, as the real app keeps it (SupabaseFamService, the one LiveFam uses), against the real ApneDoctors Supabase
// project, after `20261207090000_fam` went live (2026-12-22). Two people, each on their own phone (their own client):
// Priya invites her father; he says yes on his own, choosing what she sees. Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_2=... --dart-define=TEST_CODE_3=... \
//     test/live/fam_live_test.dart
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
import 'package:apnedoctors/features/fam/fam.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/screens/patient/p3_fam_live.dart' show famCode;
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode2 = String.fromEnvironment('TEST_CODE_2');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

/// Signs one person in on their own client and gets them through About you and their rules.
Future<SupabaseFamService> _person(SupabaseClient client, String number, String code, Basics basics) async {
  final phone = parseIndianPhone(number) as PhoneOk;
  expect(await SupabasePhoneCodeSender(client).send(phone, create: true), isA<CodeSent>());
  expect(await SupabaseCodeVerifier(client).verify(phone, code), isA<Verified>());
  final saved = await SupabaseBasicsSaver(client).save(basics);
  expect(saved, isA<Saved>(), reason: '$saved');
  expect(
    await SupabaseConsentSaver(client).agree(noticeVersion: Notice.version, improve: false, research: false),
    isA<Agreed>(),
  );
  return SupabaseFamService(client);
}

void main() {
  late SupabaseClient priyaPhone;
  late SupabaseClient papaPhone;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork(); // flutter_test blocks HTTP; this test needs the real network
    priyaPhone = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
    papaPhone = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() {
    priyaPhone.dispose();
    papaPhone.dispose();
  });

  test(
    'J-65 live: an invite, a yes on their own phone with nothing pre-ticked, only what they share, every look in '
    'their who looked, I\'m okay once, a change at once, stop at once (FM-01 FM-02 FM-03 FM-04 FM-05 FM-06 FM-07)',
    () async {
      final today = istToday(DateTime.now());
      final priya = await _person(
        priyaPhone,
        '+91 90000 00002',
        testCode2,
        Basics(firstName: 'Priya', lastName: 'Sharma', gender: Gender.woman, birth: BirthMonth(today.year - 22, 3)),
      );
      final papa = await _person(
        papaPhone,
        '+91 90000 00003',
        testCode3,
        Basics(firstName: 'Suresh', lastName: 'Sharma', gender: Gender.man, birth: BirthMonth(today.year - 58, 7)),
      );

      // FAMHOME: fam is on in the live account, and nobody yet
      final first = await priya.view();
      expect(first, isNotNull);
      expect(first!.on, isTrue, reason: 'fam is switched on in the live account');
      expect(first.teen, isFalse);
      expect(first.lookOutFor, isEmpty);
      expect(first.lookOutForMe, isEmpty);

      // ADDFAM: one code, 8 letters and numbers, no 0, O, 1 or I
      final made = await priya.invite('Papa', FamRelation.father);
      expect(made.word, isNull, reason: '${made.word}');
      final code = made.code!;
      expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{8}$')));
      final waiting = (await priya.view())!.lookOutFor.single;
      expect((waiting.active, waiting.code, waiting.expired), (false, code, false));

      // your own code can't be used by you
      expect((await priya.preview(code)).word, 'own_invite');

      // INVITE on Papa's phone: a wrong code is refused; the right one typed any way, then who asks
      expect((await papa.preview('ZZZZ2222')).word, 'not_found');
      final typed = famCode('${code.substring(0, 4).toLowerCase()}-${code.substring(4)}');
      final asks = await papa.preview(typed);
      expect(asks.word, isNull, reason: '${asks.word}');
      expect(asks.from, 'Priya');

      // he says yes to two things only
      expect(await papa.join(typed, {FamShare.okay, FamShare.visits}), isNull);
      expect(await papa.join(typed, {FamShare.okay}), isNotNull, reason: 'a code is used once');

      final mine = (await papa.view())!.lookOutForMe.single;
      expect(mine.name, 'Priya');
      expect(mine.shares, {FamShare.okay, FamShare.visits});

      final link = (await priya.view())!.lookOutFor.single;
      expect((link.active, link.name, link.relation), (true, 'Papa', FamRelation.father));
      expect(link.shares, {FamShare.okay, FamShare.visits});
      expect(link.okayAt, isNull);

      // the home itself opens nothing of his
      expect(await papa.whoLooked(), isEmpty);

      // MEMBER: only what he shares, and the look is in his who looked
      final page = await priya.member(link.id);
      expect(page, isNotNull);
      expect(page!.shares, {FamShare.okay, FamShare.visits});
      expect(page.visits, isEmpty);
      expect(page.meds, isNull, reason: 'medicines aren\'t shared');
      expect(page.records, isNull, reason: 'reports aren\'t shared');
      final looked = await papa.whoLooked();
      expect({for (final l in looked!) l.what}, {FamShare.okay, FamShare.visits});
      expect(looked.every((l) => l.who == 'Priya'), isTrue);

      // FM-05: I'm okay once; a second tap keeps the first time; she sees it
      final said = await papa.okayToday();
      expect(said, isNotNull);
      expect(await papa.okayToday(), said);
      expect((await priya.view())!.lookOutFor.single.okayAt, said);

      // FM-04: he changes what she sees, at once
      expect(await papa.setShares(mine.id, {FamShare.okay}), isNull);
      expect((await priya.view())!.lookOutFor.single.shares, {FamShare.okay});
      final after = await priya.member(link.id);
      expect(after!.visits, isNull, reason: 'appointments stopped the moment he changed it');

      // Y5c: she stops looking out; it ends for both at once
      expect(await priya.leave(link.id), isNull);
      expect((await priya.view())!.lookOutFor, isEmpty);
      expect((await papa.view())!.lookOutForMe, isEmpty);
      expect(await priya.member(link.id), isNull);

      await priyaPhone.auth.signOut();
      await papaPhone.auth.signOut();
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
