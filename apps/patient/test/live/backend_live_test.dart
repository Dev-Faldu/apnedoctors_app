// Talks to the real ApneDoctors Supabase project through the app's own code. Off by default:
//   flutter test --dart-define=LIVE=true test/live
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
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/welcome/doctors_online.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork(); // flutter_test blocks HTTP; this test needs the real network
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test('Welcome reads the live count of verified doctors online', () async {
    final online = await DoctorsOnlineSource(client).fetch();
    // null when nobody is online (the chip stays hidden); otherwise a real, positive count
    expect(online == null || online.count > 0, isTrue);
  }, skip: !live);

  test('EC-SEC-05: the public key cannot read the doctors directory', () async {
    await expectLater(
      client.from('doctors').select(),
      throwsA(isA<PostgrestException>().having((e) => e.code, 'code', '42501')),
    );
  }, skip: !live);

  test('EC-SEC-04: the public key cannot add a doctor or go online', () async {
    await expectLater(
      client.from('doctors').insert({'full_name': 'Not A Doctor', 'hpr_id': '12345678901234'}),
      throwsA(isA<PostgrestException>()),
    );
    await expectLater(client.rpc('set_doctor_presence', params: {'online': true}), throwsA(isA<PostgrestException>()));
  }, skip: !live);

  // Uses a Supabase test number (fixed code, no SMS is sent). Its code is never in the repo.
  test('GS1: Send code asks Supabase for a real code (test number, no SMS)', () async {
    final result = await SupabasePhoneCodeSender(client).send(parseIndianPhone('+91 90000 00001') as PhoneOk);
    // a second run within a minute meets Supabase's own wait, which the screen shows as a countdown (GI-26)
    expect(result is CodeSent || result is SendWait, isTrue, reason: '$result');
  }, skip: !live);

  // GS2 end to end on a Supabase test number: a real send, then the real check. The test number's fixed code is
  // given at run time (--dart-define=TEST_CODE=...), never written in the repo.
  const testCode = String.fromEnvironment('TEST_CODE');
  test('GS2: the right code signs in; a wrong one is rejected (test number, no SMS)', () async {
    final phone = parseIndianPhone('+91 90000 00002') as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    final verifier = SupabaseCodeVerifier(client);
    final wrong = testCode == '000000' ? '111111' : '000000';
    expect(await verifier.verify(phone, wrong), isA<VerifyRejected>());
    expect(await verifier.verify(phone, testCode), isA<Verified>());
    expect(client.auth.currentSession, isNotNull);
    await client.auth.signOut();
  }, skip: !live || testCode.isEmpty);

  /// Signs in a Supabase test number for real (send, then its fixed code).
  Future<void> signIn(String number, String code) async {
    final phone = parseIndianPhone(number) as PhoneOk;
    final sent = await SupabasePhoneCodeSender(client).send(phone);
    expect(sent is CodeSent || sent is SendWait, isTrue, reason: '$sent');
    expect(await SupabaseCodeVerifier(client).verify(phone, code), isA<Verified>());
  }

  final today = istToday(DateTime.now());

  // GS3: About you saves through public.set_basics; once saved the birth date can't change (GI-42).
  const testCode3 = String.fromEnvironment('TEST_CODE_3');
  test('GS3 and GS5: About you is saved (GI-42 the birth date locks), then I agree records each consent', () async {
    await signIn('+91 90000 00003', testCode3);
    final saver = SupabaseBasicsSaver(client);
    final first = await saver.save(
      Basics(firstName: 'priya', lastName: 'shah', gender: Gender.woman, birth: BirthMonth(today.year - 22, 3)),
    );
    expect(first, isA<Saved>().having((s) => s.nextStep, 'next', 'data_consent').having((s) => s.teen, 'teen', false));
    final mine = await client.from('profiles').select('first_name, last_name, gender, age_band').single();
    expect(mine, {'first_name': 'Priya', 'last_name': 'Shah', 'gender': 'woman', 'age_band': '18+'});
    final again = await saver.save(
      Basics(firstName: 'Priya', gender: Gender.woman, birth: BirthMonth(today.year - 30, 3)),
    );
    expect(again, isA<SaveRefused>().having((r) => r.kind, 'kind', Refusal.birthLocked));

    // GS5: I agree, with one optional use on; each is its own consent with the notice version
    final consent = SupabaseConsentSaver(client);
    final agreed = await consent.agree(noticeVersion: Notice.version, improve: true, research: false);
    expect(agreed, isA<Agreed>().having((a) => a.nextStep, 'next', 'health'));
    final rows = await client.from('consents').select('purpose, notice_version').isFilter('withdrawn_at', null);
    expect({for (final r in rows) r['purpose']}, {'care', 'improve'});
    expect({for (final r in rows) r['notice_version']}, {Notice.version});
    // a switch turned off takes back that yes
    await consent.agree(noticeVersion: Notice.version, improve: false, research: false);
    final after = await client.from('consents').select('purpose').isFilter('withdrawn_at', null);
    expect({for (final r in after) r['purpose']}, {'care'});
    await saver.signOut();
  }, skip: !live || testCode3.isEmpty);

  // GS4: a teen asks; their parent signs in with that number and says yes; the teen's request reads granted.
  const testCode1 = String.fromEnvironment('TEST_CODE_1');
  test('GS4: a parent\'s yes, both sides (GI-43 own number refused; answered once)', () async {
    final service = SupabaseParentService(client);
    final teenPhone = parseIndianPhone('+91 90000 00002') as PhoneOk;
    final parentPhone = parseIndianPhone('+91 90000 00001') as PhoneOk;

    // the teen: 15, so a parent's yes comes next
    await signIn('+91 90000 00002', testCode);
    final saved = await SupabaseBasicsSaver(client)
        .save(Basics(firstName: 'aarav', gender: Gender.man, birth: BirthMonth(today.year - 15, 1)));
    expect(saved, isA<Saved>().having((s) => s.nextStep, 'next', 'parent').having((s) => s.teen, 'teen', true));
    expect((await service.ask(teenPhone)), isA<AskRefused>().having((r) => r.kind, 'kind', AskRefusal.ownNumber));
    expect(await service.ask(parentPhone), isA<Asked>());
    final waiting = await service.status();
    expect(waiting?.state, ParentState.pending);
    expect(waiting?.parent?.e164, '+919000000001');
    expect(await service.pending(), isEmpty); // a teen never sees their own request to answer
    await client.auth.signOut(scope: SignOutScope.local);

    // the parent: signs in with that number; sees only a first name and age; says yes, once
    await signIn('+91 90000 00001', testCode1);
    final requests = await service.pending();
    expect(requests, hasLength(1));
    expect(requests!.single.firstName, 'Aarav');
    expect(requests.single.age, 15);
    expect(
      await service.answer(requests.single.id, approve: true),
      isA<Answered>().having((a) => a.approved, 'yes', true),
    );
    expect(await service.answer(requests.single.id, approve: false), isA<AnswerClosed>());
    expect(await service.pending(), isEmpty);
    await client.auth.signOut(scope: SignOutScope.local);

    // the teen again: granted
    await signIn('+91 90000 00002', testCode);
    expect((await service.status())?.state, ParentState.granted);
    await client.auth.signOut(scope: SignOutScope.local);
  }, skip: !live || testCode.isEmpty || testCode1.isEmpty);

  // GI-41: under 13, only the birth date is sent; nothing is kept and the account waits.
  test('GI-41: under 13 keeps nothing and the account waits', () async {
    await signIn('+91 90000 00001', testCode1);
    final saver = SupabaseBasicsSaver(client);
    expect(await saver.save(Basics.birthOnly(BirthMonth(today.year - 9, 1))), isA<TooYoung>());
    final mine = await client.from('profiles').select('first_name, birth_year').single();
    expect(mine, {'first_name': null, 'birth_year': null});
    // the account now waits 24 hours, whatever date it tries
    expect(await saver.save(Basics.birthOnly(BirthMonth(today.year - 30, 1))), isA<TooYoung>());
    await saver.signOut();
  }, skip: !live || testCode1.isEmpty);
}

/// The machine's own network: its proxy (HTTPS_PROXY) and any extra trusted certificate (SSL_CERT_FILE).
class _RealNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final extra = Platform.environment['SSL_CERT_FILE'];
    final ctx = context ?? SecurityContext(withTrustedRoots: true);
    if (extra != null && File(extra).existsSync()) ctx.setTrustedCertificates(extra);
    return super.createHttpClient(ctx)..findProxy = HttpClient.findProxyFromEnvironment;
  }
}
