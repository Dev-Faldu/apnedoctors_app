// A hospital stay, the patient's side and the hospital's (HST-L01 … HST-L06): `my_stays` mapped as the server sends
// it, every call naming a deployed function with exactly its arguments, the steps in order with no condition named,
// and the in-memory services keeping the server's rules (the code, the yes, what's shared, forms, referrals).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_memory.dart';
import 'package:apnedoctors/features/stay/stay.dart';
import 'package:apnedoctors/screens/patient/p3_stay_live.dart';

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

Map<String, dynamic> _stay({List<String> shares = const ['steps', 'bill', 'summary', 'medicines']}) => {
  'id': 'l-1',
  'person': 'p-1',
  'person_name': 'Ba',
  'shares': shares,
  'linked_at': '2026-12-24T05:00:00Z',
  'hospital': 'Sabarmati Care Hospital',
  'city': 'Ahmedabad',
  'name': 'Kamla Devi',
  'status': 'admitted',
  'admitted_at': '2026-12-23T04:30:00Z',
  'expected_home': '2026-12-26',
  'discharged_at': null,
  'ward': shares.contains('steps') ? 'Ward 2' : null,
  'bed': shares.contains('steps') ? '2-01' : null,
  'doctor': shares.contains('steps') ? 'Dr Asha Rao' : null,
  'steps': shares.contains('steps')
      ? {
          'admitted_at': '2026-12-23T04:30:00Z',
          'discharged_at': null,
          'theatre': [
            {
              'day': '2026-12-24',
              'state': 'done',
              'started_at': '2026-12-24T06:00:00Z',
              'ended_at': '2026-12-24T07:10:00Z',
            },
          ],
          'blockers': [
            {'blocker': 'summary', 'cleared_at': '2026-12-25T03:00:00Z'},
            {'blocker': 'medicines', 'cleared_at': null},
            {'blocker': 'bill', 'cleared_at': null},
            {'blocker': 'transport', 'cleared_at': null},
          ],
        }
      : null,
  'bill': shares.contains('bill')
      ? {
          'lines': [
            {'name': 'General ward bed, a day', 'paise': 260000},
            {'name': 'X-ray', 'paise': 90000},
          ],
          'deposit': 200000,
          'insurer': 0,
          'finalised_at': null,
        }
      : null,
  'summary': shares.contains('summary')
      ? {'words': 'Admitted after a fall; no break.', 'by': 'Dr Asha Rao', 'at': '2026-12-25T03:00:00Z'}
      : null,
  'medicines': shares.contains('medicines')
      ? [
          {
            'id': 'm-1',
            'line': 'Tab. Paracetamol 650 mg, when in pain',
            'by': 'Dr Asha Rao',
            'at': 'x',
            'seen_at': null,
          },
        ]
      : null,
  'forms': [
    {
      'id': 'f-1',
      'title': 'X-ray consent',
      'words': 'I agree to an X-ray of my right hip, the risks explained to me.',
      'by': 'Pooja',
      'at': '2026-12-24T04:30:00Z',
      'signed_at': null,
      'signed_name': null,
      'declined_at': null,
    },
  ],
  'referrals': [
    {
      'id': 'r-1',
      'to': 'Narmada Heart Institute',
      'city': 'Vadodara',
      'why': 'Heart rhythm check',
      'shares': ['summary'],
      'state': 'asked',
      'by': 'Dr Asha Rao',
      'at': '2026-12-25T02:00:00Z',
      'answer': null,
    },
  ],
  'looked': [
    {'name': 'Dr Asha Rao', 'role': 'doctor', 'what': 'opened', 'at': '2026-12-25T03:10:00Z'},
  ],
};

void main() {
  test('HST-L01 my_stays as the server sends it; what isn’t shared is never there', () {
    final s = Stay.from(_stay());
    expect(
      (s.id, s.personName, s.hospital, s.ward, s.bed, s.doctor),
      ('l-1', 'Ba', 'Sabarmati Care Hospital', 'Ward 2', '2-01', 'Dr Asha Rao'),
    );
    expect(s.shares, StayShare.values.toSet());
    expect(s.expectedHome, DateTime(2026, 12, 26));
    expect(
      [for (final b in s.steps!.blockers) b.blocker],
      [StayBlocker.summary, StayBlocker.medicines, StayBlocker.bill, StayBlocker.transport],
    );
    expect(s.steps!.readyToGo, isFalse);
    expect((s.bill!.totalPaise, s.bill!.leftPaise), (350000, 150000));
    expect(s.summary!.words, 'Admitted after a fall; no break.');
    expect(s.medicines!.single.line, 'Tab. Paracetamol 650 mg, when in pain');
    expect((s.forms.single.open, s.referrals.single.waiting, s.looked.single.role), (true, true, 'doctor'));
    expect(s.needsYou, isTrue);

    final only = Stay.from(_stay(shares: const []));
    expect((only.ward, only.steps, only.bill, only.summary, only.medicines), (null, null, null, null, null));
    expect(only.forms, hasLength(1), reason: 'forms, referrals and who looked always show');
  });

  test('HST-L02 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Set<String>)>[];
    final svc = SupabaseStayService.withRpc((fn, params) async {
      sent.add((fn, {...?params?.keys}));
      return fn == 'my_stays' ? <Object>[] : (fn == 'stay_join' ? 'l-1' : {'hospital': 'H', 'name': 'N'});
    });
    await svc.preview('abcd-2345');
    await svc.join('ABCD2345', null, {StayShare.steps});
    await svc.mine();
    await svc.setShares('l', {StayShare.bill});
    await svc.end('l');
    await svc.medsSeen('l');
    await svc.answerForm('f', sign: true, name: 'Kamla Devi');
    await svc.answerReferral('r', yes: false);
    expect(sent, hasLength(8));
    for (final (fn, params) in sent) {
      expect(fns[fn], params, reason: fn);
    }
    // the hospital's side too
    for (final w in [
      OsWork.summary('a', 'w'),
      OsWork.homeMed('a', 'l'),
      OsWork.form('a', 't', 'w'),
      OsWork.referral('a', 'o', 'w', const []),
      OsWork.otBook('a', DateTime(2026, 12, 25), 'OT 1', 'Dr', 'p'),
    ]) {
      expect(fns[w.fn], {if (w.org) 'p_org', ...w.params.keys}, reason: w.fn);
    }
    expect(fns['hos_stay_code'], {'p_admission'});
    expect(fns['hos_referral_places'], {'p_org'});
  });

  test('HST-L03 a code typed any way; the steps in order, the one now, never a condition', () {
    expect(stayCodeOf('abcd-2345'), 'ABCD2345');
    expect(stayCodeOf(' ab cd 23 45 '), 'ABCD2345');
    final now = DateTime(2026, 12, 25, 12);
    final s = Stay.from(_stay()).steps!;
    final l = stayLine(s, home: false, now: now);
    expect(
      [for (final x in l.steps) x.$1],
      [
        'Admitted',
        'In theatre',
        'Out of theatre',
        'Discharge summary written',
        'Medicines for home ready',
        'Bill settled',
        'Ride home arranged',
        'Ready to go home',
        'Home',
      ],
    );
    expect(l.steps[l.current].$1, 'Medicines for home ready');
    expect(stayLine(s, home: true, now: now).current, l.steps.length - 1);
  });

  test('HST-L04 the patient’s side keeps the server’s rules: the code, the yes, what’s shared', () async {
    final s = MemoryStayService();
    expect((await s.preview('nope')).word, 'code_wrong');
    expect((await s.preview('shy7-k2mq')).value!.hospital, 'Sahyog Hospital');
    final id = (await s.join('SHY7K2MQ', 'ba', {StayShare.steps})).value!;
    expect((await s.join('SHY7K2MQ', null, {StayShare.steps})).word, 'code_used');
    var stay = (await s.mine()).value!.single;
    expect((stay.id, stay.ward != null, stay.bill, stay.medicines), (id, true, null, null));
    expect((await s.medsSeen(id)).word, 'not_shared');
    await s.setShares(id, {StayShare.steps, StayShare.medicines});
    expect((await s.medsSeen(id)).ok, isTrue);
    stay = (await s.mine()).value!.single;
    expect(stay.medicines!.every((m) => m.seenAt != null), isTrue);
    expect((await MemoryStayService(codeExpired: true).preview('SHY7K2MQ')).word, 'code_expired');
    await s.end(id);
    expect((await s.mine()).value, isEmpty);
  });

  test('HST-L05 forms are signed with a typed name or declined, once; a referral is answered once', () async {
    final s = MemoryStayService.sample();
    expect((await s.answerForm('f1', sign: true, name: 'K')).word, 'field_invalid:name');
    expect((await s.answerForm('f1', sign: true, name: 'Priya 2')).word, 'field_invalid:name');
    expect((await s.answerForm('f1', sign: true, name: '  Priya   Sharma ')).ok, isTrue);
    expect((await s.answerForm('f1', sign: false)).word, 'already_answered');
    final f = (await s.mine()).value!.single.forms.firstWhere((x) => x.id == 'f1');
    expect(f.signedName, 'Priya Sharma');
    expect((await s.answerReferral('r1', yes: false)).ok, isTrue);
    expect((await s.answerReferral('r1', yes: true)).word, 'already_answered');
    expect((await s.mine()).value!.single.referrals.single.state, 'patient_no');
  });

  test('HST-L06 the hospital’s side keeps the server’s rules: code, summary, medicines, forms, referrals', () async {
    final desk = MemoryApneDoctorsOsService(role: OsRole.reception);
    expect((await desk.stayCode('a1')).word, 'already_linked');
    final code = (await desk.stayCode('a2')).value!;
    expect(code.code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{8}$')));
    expect(
      (await desk.work(OsWork.form('a2', 'X-ray consent', 'I agree to an X-ray, the risks explained.'))).word,
      'not_linked',
    );
    expect(
      (await desk.work(OsWork.form('a1', 'X-ray consent', 'I agree to an X-ray, the risks explained.'))).ok,
      isTrue,
    );
    expect((await desk.work(OsWork.summary('a2', 'Admitted and watched.'))).word, 'not_your_part');

    final doc = MemoryApneDoctorsOsService(role: OsRole.doctor);
    expect((await doc.work(OsWork.summary('a1', 'Again, a second summary.'))).word, 'already_signed');
    expect((await doc.work(OsWork.summary('a2', 'Admitted and watched; home tomorrow.'))).ok, isTrue);
    final h = (await doc.hospital()).value!;
    expect(h.admission('a2')!.done[Blocker.summary], isNotNull, reason: 'signing clears the summary step');
    expect((await doc.work(OsWork.homeMed('a2', 'Tab. X 1 mg, once a day'))).ok, isTrue);
    final m = h.homeMeds.firstWhere((x) => x.admission == 'a2');
    h.homeMeds.firstWhere((x) => x.admission == 'a1').seen = DateTime.now();
    expect((await doc.work(OsWork.homeMedRemove('m-a1'))).word, 'already_seen');
    expect((await doc.work(OsWork.homeMedRemove(m.id))).ok, isTrue);
    expect((await doc.work(OsWork.referral('a2', 'h-narmada', 'Heart check', const ['summary']))).word, 'not_linked');
    expect((await doc.work(OsWork.referral('a1', 'h-narmada', 'Heart check', const ['bill']))).word, 'field_invalid');
    expect((await doc.work(OsWork.referral('a1', 'h-narmada', 'Heart check', const ['summary']))).ok, isTrue);
    expect((await doc.work(OsWork.referral('a1', 'h-narmada', 'Again', const []))).word, 'already_asked');
    final r = h.referrals.firstWhere((x) => x.state == 'asked');
    expect(osReferralState(r.state), 'Waiting for the patient’s yes');
    expect((await doc.work(OsWork.referralWithdraw(r.id))).ok, isTrue);
    expect(
      (await doc.work(OsWork.otBook('a2', DateTime(2026, 12, 25), 'OT 1', 'Dr Desai', 'Hip fixation'))).ok,
      isTrue,
    );
    expect(h.cases.last.admission, 'a2');
  });
}
