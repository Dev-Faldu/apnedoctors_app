// Care in India, from abroad (founder, 2026-12-27; plan deep 18; `20261227160000_abroad_care`, AB-01 … AB-15): every
// call names a deployed function with exactly its arguments, what the server sends is read as sent, the words never
// claim a saving and write both fees on every quote, and the memory service keeps the server's rules (adults who
// live abroad, quotes in the order they arrived, a plan's yes gives the care pass).
import 'dart:io';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/abroad/abroad.dart';
import 'package:apnedoctors/features/abroad/abroad_memory.dart';
import 'package:apnedoctors/features/pro/pro.dart' show PickedDoc;

/// Every public function the migrations create, with its parameter names (the last definition wins).
Map<String, Set<String>> _serverFunctions() {
  final out = <String, Set<String>>{};
  final files = Directory('../../supabase/migrations').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final re = RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(([^)]*)\)', caseSensitive: false);
  for (final f in files) {
    for (final m in re.allMatches(f.readAsStringSync())) {
      out[m[1]!] = {for (final p in RegExp(r'\b(p_\w+)').allMatches(m[2]!)) p[1]!};
    }
  }
  return out;
}

final _quote = {
  'id': 'q1',
  'request_id': 'r1',
  'version': 2,
  'status': 'sent',
  'doctor_name': 'Dr Meera Shah',
  'doctor_reg': 'G-31200',
  'package_words': 'Full-mouth implants, upper and lower',
  'first_day': '2027-02-08',
  'first_time': '10:30',
  'nights_hospital': 2,
  'nights_city': 9,
  'implant': 'Straumann BLX, as named by the hospital',
  'not_included': 'Flights, the hotel, a second surgery',
  'complication_rule': 'A complication from this surgery within 30 days is treated at no extra charge.',
  'valid_until': '2027-01-31',
  'package_paise': 45000000,
  'case_fee_paise': 2500000,
  'hospital_share': 0.08,
  'share_paise': 3600000,
  'saved_at': '2026-12-27T08:00:00Z',
  'sent_at': '2026-12-27T09:00:00Z',
  'lines': [
    {'n': 1, 'what': 'Surgery and anaesthesia', 'paise': 38000000, 'included': true},
    {'n': 2, 'what': 'Two nights in a private room', 'paise': 7000000, 'included': true},
    {'n': 3, 'what': 'A bone graft, if the surgeon finds it needed', 'paise': 6000000, 'included': false},
  ],
};

void main() {
  test('ABF-01 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Set<String>)>[];
    final svc = SupabaseAbroadService.withRpc((fn, params) async {
      sent.add((fn, {...?params?.keys}));
      return switch (fn) {
        'my_abroad' => {'home': 'US', 'adult': true, 'case': null},
        'abroad_home_set' => {'country': 'US'},
        'abroad_case_delete' => <String>[],
        'abroad_hospitals' => <Object>[],
        'abroad_send' => 2,
        'cm_cases' => {'name': 'Ritika', 'mine': <Object>[], 'waiting': <Object>[]},
        'cm_case' || 'desk_abroad' || 'desk_abroad_request' || 'desk_abroad_pass' => <String, Object>{},
        _ => 'x',
      };
    });
    final day = DateTime.utc(2027, 2, 8);
    final draft = AbQuoteDraft(
      doctorName: 'Dr Meera Shah',
      doctorReg: 'G-31200',
      firstDay: day,
      firstTime: '10:30',
      nightsHospital: 2,
      nightsCity: 9,
      notIncluded: 'Flights',
      complicationRule: 'Treated at no extra charge',
      validUntil: DateTime.utc(2027, 1, 31),
    );
    final plan = AbPlanDraft(
      words: 'As quoted',
      mayChange: 'Only with your yes',
      firstDay: day,
      firstTime: '10:30',
      nightsHospital: 2,
      nightsCity: 9,
      signedName: 'Dr Meera Shah',
    );
    await svc.mine();
    await svc.setHome('US');
    await svc.open(treatment: AbTreatment.values.first, words: 'All my teeth', cities: [AbMetro.values.first]);
    await svc.update('c', {'words': 'x'});
    await svc.close('c');
    await svc.delete('c');
    await svc.removeFile('f');
    await svc.fileLink('f');
    await svc.hospitals('c');
    await svc.send('c', ['o'], ['f']);
    await svc.shareFile('r', 'f');
    await svc.withdraw('r');
    await svc.choose('q');
    await svc.answerPlan('p', yes: true);
    await svc.addTrip('c', AbTripKind.values.first, 'Flights', 100);
    await svc.removeTrip('t');
    await svc.say('c', 'Hello');
    await svc.seen('c');
    await svc.cmCases();
    await svc.cmTake('c');
    await svc.cmCase('c');
    await svc.cmReply('c', 'Hello');
    await svc.cmTripAdd('c', AbTripKind.values.first, 'Flights', 100);
    await svc.desk('o');
    await svc.deskSet(
      'o',
      takes: true,
      accreditations: ['NABH'],
      treatments: [AbTreatment.values.first],
      replyHours: 48,
    );
    await svc.deskRequest('o', 'r');
    await svc.quoteSave('o', 'r', draft, const [AbQuoteLine(what: 'Surgery', paise: 100)]);
    await svc.quoteSend('o', 'q');
    await svc.decline('o', 'r', 'We don’t do this one');
    await svc.planSign('o', 'q', plan);
    await svc.pass('o', 'ABCDEF');
    // part 2, the trip (AB-16 … AB-25)
    await svc.setTravel('c', {'passport_name': 'MAYA PATEL'});
    await svc.landed('c');
    await svc.checkIn('c', okay: false, words: 'Sore');
    await svc.homeAgain('c');
    await svc.followupDone('f', done: true);
    await svc.cmLanding('c', pickup: 'Suresh at gate 4', stay: 'Riverfront Residency');
    await svc.deskInvite('o', 'r', words: 'An invitation', signedName: 'Dr Meera Shah');
    await svc.deskFit('o', 'r', earliest: day, words: 'Fit to fly', signedName: 'Dr Meera Shah');
    await svc.deskRecords(
      'o',
      'r',
      AbRecordsDraft(procedureOn: day, opNote: 'Done as planned'),
      signedName: 'Dr Meera Shah',
    );
    await svc.deskFollowupAdd('o', 'r', due: day, kind: AbFollowupKind.video, words: 'A video check');
    await svc.deskFollowupRemove('o', 'f');
    expect(sent.map((s) => s.$1).toSet(), hasLength(sent.length), reason: 'each function once');
    for (final (fn, params) in sent) {
      expect(fns[fn], params, reason: fn);
    }
    // a file goes up through Storage first; without a client nothing is sent
    expect((await svc.addFile('c', AbFileKind.values.first, 'X-ray', _doc())).word, 'failed');
    expect(fns['abroad_file_add'], {'p_case', 'p_kind', 'p_name', 'p_path'});
  });

  test('ABF-02 the quote, the draft and the plan carry exactly the keys the server reads', () {
    final sql = File('../../supabase/migrations/20261227160000_abroad_care.sql').readAsStringSync();
    final read = {for (final m in RegExp(r"->>\s*'(\w+)'").allMatches(sql)) m[1]!};
    final draft = AbQuoteDraft(
      doctorName: 'a',
      doctorReg: 'b',
      packageWords: 'c',
      firstDay: DateTime.utc(2027, 2, 8),
      firstTime: '10:30',
      nightsHospital: 1,
      nightsCity: 2,
      implant: 'd',
      notIncluded: 'e',
      complicationRule: 'f',
      validUntil: DateTime.utc(2027, 1, 31),
    ).toJson();
    final plan = AbPlanDraft(
      words: 'a',
      mayChange: 'b',
      firstDay: DateTime.utc(2027, 2, 8),
      firstTime: '10:30',
      nightsHospital: 1,
      nightsCity: 2,
      signedName: 'c',
    ).toJson();
    for (final k in [...draft.keys, ...plan.keys, ...const AbQuoteLine(what: 'a', paise: 1).toJson().keys]) {
      expect(read, contains(k), reason: k);
    }
    expect(draft['first_day'], '2027-02-08');
  });

  test('ABF-03 what the server sends is read as sent: the quote line by line, both fees, the case', () {
    final q = AbQuote.from(_quote);
    expect((q.version, q.status, q.doctorName, q.doctorReg), (2, AbQuoteStatus.sent, 'Dr Meera Shah', 'G-31200'));
    expect((q.firstDay, q.firstTime, q.nightsHospital, q.nightsCity), (DateTime.utc(2027, 2, 8), '10:30', 2, 9));
    expect((q.packagePaise, q.caseFeePaise, q.hospitalShare, q.sharePaise), (45000000, 2500000, 0.08, 3600000));
    expect(q.lines.map((l) => (l.what, l.paise, l.included)), [
      ('Surgery and anaesthesia', 38000000, true),
      ('Two nights in a private room', 7000000, true),
      ('A bone graft, if the surgeon finds it needed', 6000000, false),
    ]);
    final k = AbCase.from({
      'id': 'c1',
      'country': 'US',
      'treatment': AbTreatment.values.first.key,
      'words': 'All my teeth hurt',
      'cities': [AbMetro.values.first.key],
      'passport_ok': true,
      'away_ok': true,
      'status': 'open',
      'stage': 'quotes',
      'created_at': '2026-12-27T06:00:00Z',
      'manager': {'name': 'Ritika', 'from_hour': 9, 'to_hour': 21},
      'requests': [
        {
          'id': 'r1',
          'org_id': 'o1',
          'hospital': 'Sabarmati Dental Hospital',
          'city': 'Ahmedabad',
          'accreditations': ['NABH'],
          'files': <Object>[],
          'sent_at': '2026-12-27T07:00:00Z',
          'due_at': '2026-12-30T07:00:00Z',
          'status': 'quoted',
          'quotes': [_quote],
        },
      ],
      'trip': [
        {'id': 't1', 'what': AbTripKind.values.first.key, 'words': 'Newark and back', 'paise': 9000000},
      ],
      'messages': [
        {'id': 1, 'from_manager': true, 'words': 'Hello Maya', 'at': '2026-12-27T08:00:00Z'},
      ],
    });
    expect((k.country, k.words, k.canSend, k.stage), ('US', 'All my teeth hurt', true, AbStage.quotes));
    expect(k.requests.single.current?.id, 'q1');
    expect((k.unread, k.tripPaise), (1, 9000000));
  });

  test('ABF-04 the words: your own sums, both fees, the order, never a savings claim or a treatment named', () {
    expect(homeMoney(5400, 'USD'), r'$5,400');
    expect(homeMoney(1234567, 'GBP'), '£1,234,567');
    expect(atYourRate(45000000, 83.5, 'USD'), r'about $5,389 at your rate');
    expect(atYourRate(45000000, null, 'USD'), isNull);
    expect(sharePercent(0.08), '8%');
    expect(sharePercent(0.075), '7.5%');
    expect(istClock('10:30'), '10:30 am');
    expect(istClock('00:05'), '12:05 am');
    expect(istClock('13:00'), '1:00 pm');
    // 10:30 am in India is 12:00 am in New York the same day (UTC−5)
    expect(yourClock(DateTime.utc(2027, 2, 8), '10:30', phoneOffset: const Duration(hours: -5)), '12:00 am your time');
    expect(yourClock(DateTime.utc(2027, 2, 8), '10:30', phoneOffset: const Duration(hours: 5, minutes: 30)), isNull);
    expect(
      yourClock(DateTime.utc(2027, 2, 8), '04:00', phoneOffset: const Duration(hours: -8)),
      '2:30 pm your time, Sun 7 Feb 2027',
    );
    expect(AbroadWords.caseFee(2500000), contains('The same for every hospital'));
    expect(AbroadWords.share(0.08, 3600000), contains('never added to what you pay'));
    expect(AbroadWords.order, contains('Never by price, and never by what anyone pays us'));
    expect(AbroadWords.accreditedAs(['NABH', 'JCI']), 'NABH, JCI, as the hospital states');
    final all = [
      AbroadWords.caseFee(1),
      AbroadWords.share(0.1, 1),
      AbroadWords.order,
      AbroadWords.never,
      for (final s in AbStage.values) AbroadWords.stage(s),
      for (final w in ['consent_needed', 'home_needed', 'adults_only', 'too_many', 'fees_not_set', 'off', 'x'])
        AbroadWords.refusal(w),
    ];
    for (final w in all) {
      expect(
        w,
        isNot(matches(RegExp(r'\bsave\b|saving|cheaper|guarantee|cure|hurry|best price', caseSensitive: false))),
      );
    }
  });

  test('ABF-05 the memory service keeps the server\'s rules: adults who live abroad, one case open', () async {
    final india = MemoryAbroadService(home: 'IN', fees: (fee: 1, share: 0.1));
    expect((await india.open(treatment: AbTreatment.values.first, words: 'All my teeth hurt')).word, 'home_needed');
    final teen = MemoryAbroadService(home: 'US', adult: false, fees: (fee: 1, share: 0.1));
    expect((await teen.open(treatment: AbTreatment.values.first, words: 'All my teeth hurt')).word, 'adults_only');
    final m = MemoryAbroadService(home: 'US', fees: (fee: 1, share: 0.1));
    final id = (await m.open(treatment: AbTreatment.values.first, words: 'All my teeth hurt')).value!;
    expect((await m.open(treatment: AbTreatment.values.first, words: 'Again')).word, 'case_open');
    // nothing goes to a hospital before the passport and time away are ticked
    final hs = (await m.hospitals(id)).value ?? const [];
    expect((await m.send(id, [for (final h in hs.take(1)) h.orgId], const [])).word, 'travel_first');
  });

  test('ABF-06 quotes in the order they arrived, both fees on each, and a plan\'s yes gives the care pass', () async {
    final m = MemoryAbroadService.sample(stage: AbStage.quotes);
    final k = (await m.mine()).value!.kase!;
    final sentAt = [
      for (final r in k.requests)
        if (r.current case final q?) q.sentAt!,
    ];
    expect(sentAt, [...sentAt]..sort(), reason: 'arrival order');
    for (final r in k.requests) {
      final q = r.current;
      if (q == null) continue;
      expect(q.caseFeePaise, isNotNull);
      expect(q.hospitalShare, isNotNull);
      expect(q.sharePaise, (q.packagePaise * q.hospitalShare!).round());
      expect(q.packagePaise, q.lines.where((l) => l.included).fold<int>(0, (a, l) => a + l.paise));
    }
    final going = MemoryAbroadService.sample(stage: AbStage.plan);
    final p = (await going.mine()).value!.kase!.plan!;
    final code = (await going.answerPlan(p.id, yes: true)).value;
    expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{6}$')));
    expect((await going.answerPlan(p.id, yes: true)).word, 'already_answered');
    // the hospital's desk reads the pass by its code, any case
    final pass = await going.pass('o-sabarmati', code!.toLowerCase());
    expect(pass.ok, isTrue);
  });
}

PickedDoc _doc() => PickedDoc(name: 'xray.jpg', bytes: Uint8List(4));
