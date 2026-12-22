// Your records, as the real app keeps them (SupabaseRecordsService, the one LiveRecords uses), against the real
// ApneDoctors Supabase project, after `20261206090000_records` went live (2026-12-22). Off by default:
//   flutter test --dart-define=LIVE=true --dart-define=TEST_CODE_3=... test/live/records_live_test.dart
// Uses a Supabase test number (a fixed code, no SMS is sent); the code is given at run time, never in the repo. The
// photo it keeps is removed by the app's own delete, so nothing is left in the records bucket; the account it makes is
// deleted afterwards through the Management API.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:apnedoctors/core/config/env.dart';
import 'package:apnedoctors/features/about_you/basics.dart';
import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/get_started/code_verifier.dart';
import 'package:apnedoctors/features/get_started/phone_code_sender.dart';
import 'package:apnedoctors/features/records/records.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

const live = bool.fromEnvironment('LIVE');
const testCode3 = String.fromEnvironment('TEST_CODE_3');

void main() {
  late SupabaseClient client;

  setUpAll(() {
    HttpOverrides.global = _RealNetwork(); // flutter_test blocks HTTP; this test needs the real network
    client = SupabaseClient(Env.supabaseUrl, Env.supabasePublishableKey);
  });
  tearDownAll(() => client.dispose());

  test(
    'J-42 live: a paper as printed with its photo, a vaccine as set, a reading as measured; kept exactly, read '
    'back, then deleted with its photo (RC-01 RC-04 RC-05 RC-06)',
    () async {
      final phone = parseIndianPhone('+91 90000 00003') as PhoneOk;
      final today = istToday(DateTime.now());

      expect(await SupabasePhoneCodeSender(client).send(phone, create: true), isA<CodeSent>());
      expect(await SupabaseCodeVerifier(client).verify(phone, testCode3), isA<Verified>());
      final basics = await SupabaseBasicsSaver(client).save(
        Basics(firstName: 'Priya', lastName: 'Sharma', gender: Gender.woman, birth: BirthMonth(today.year - 22, 3)),
      );
      expect(basics, isA<Saved>(), reason: '$basics');
      expect(
        await SupabaseConsentSaver(client).agree(noticeVersion: Notice.version, improve: false, research: false),
        isA<Agreed>(),
      );

      final records = SupabaseRecordsService(client);
      final first = await records.view();
      expect(first, isNotNull);
      expect(first!.on, isTrue, reason: 'records are switched on in the live account');
      expect(first.records, isEmpty);

      // R4: the photo first, then the paper with its values exactly as printed
      const id = '00000000-0000-4000-8000-0000000000a1';
      final photo = await records.upload(id, 1, 'photo.jpg', Uint8List.fromList(List.filled(2048, 7)));
      expect(photo, isNotNull, reason: 'the photo goes into this person\'s own folder');
      final paper = PaperRecord(
        id: id,
        kind: RecordKind.report,
        title: 'Complete blood count',
        place: 'Neuberg Supratech',
        doctor: 'Asha Rao',
        on: DateTime.utc(2026, 11, 26),
        values: const [
          RecordValue(name: 'Haemoglobin', value: '11.8', unit: 'g/dL', range: '12.0–15.0', flag: 'low'),
          RecordValue(name: 'Platelets', value: '2.6', unit: 'lakh/µL', range: '1.5–4.1'),
        ],
        files: [photo!],
      );
      expect(await records.saveRecord(paper), isNull);

      // R5 and M9
      expect(
        await records.saveVaccine(
          Vaccine(
            id: '00000000-0000-4000-8000-0000000000b1',
            name: 'Td',
            dose: 1,
            of: 1,
            givenOn: DateTime.utc(2026, 10, 3),
          ),
        ),
        isNull,
      );
      expect(await records.addReading(ReadingKind.bp, 128, 84, null, DateTime.now().toUtc()), isNull);

      // read back: kept exactly as typed, the lab's own mark and range, nothing of ours added
      final back = (await records.view())!;
      final kept = back.records.single;
      expect(kept.title, 'Complete blood count');
      expect(kept.place, 'Neuberg Supratech');
      expect(
        [for (final v in kept.values) '${v.name} ${v.value} ${v.unit} ${v.range} ${v.flag}'],
        ['Haemoglobin 11.8 g/dL 12.0–15.0 low', 'Platelets 2.6 lakh/µL 1.5–4.1 null'],
      );
      expect(kept.files, [photo]);
      expect(back.vaccines.single.name, 'Td');
      expect(back.readings.single.a, 128);
      expect(back.readings.single.b, 84);

      // the photo opens for a minute, only for its owner
      final link = await records.photoLink(photo);
      expect(link, isNotNull);
      expect(link, contains('/storage/v1/object/sign/records/'));

      // a mistyped reading is refused by the server too, never kept
      expect(await records.addReading(ReadingKind.bp, 1180, 84, null, DateTime.now().toUtc()), isNotNull);

      // delete: the paper and its photo go (nothing left in the bucket); the vaccine and reading too
      expect(await records.deleteRecord(id), isNull);
      final gone = await client.storage.from('records').list(path: client.auth.currentUser!.id);
      expect(gone.where((o) => o.id != null), isEmpty, reason: 'the photo went with its paper');
      expect(await records.deleteVaccine(back.vaccines.single.id), isNull);
      expect(await records.deleteReading(back.readings.single.id), isNull);
      final empty = (await records.view())!;
      expect(empty.records, isEmpty);
      expect(empty.vaccines, isEmpty);
      expect(empty.readings, isEmpty);

      await client.auth.signOut();
      expect(await records.view(), isNull, reason: 'signed out, nothing is read');
    },
    skip: !live || testCode3.isEmpty,
    timeout: const Timeout(Duration(minutes: 2)),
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
