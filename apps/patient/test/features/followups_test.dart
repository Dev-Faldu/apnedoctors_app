// WATCH, LETTERS, PPAGE, R14 and R8 (FLF-01 … FLF-05): every call names a deployed function with exactly its
// arguments; what the server sends read as it sends it; the stand-in keeping the server's rules (a letter's blanks
// only its kind's, signing waits for each, a signed letter never changes, the patient reads only signed letters about
// whoever is open; FL-01 … FL-12 on the server); the dose grid; the letter shared as exactly what was signed.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/followups.dart';
import 'package:apnedoctors/screens/letter_paper.dart';

/// Every public function the migrations create, with its parameters' names.
Map<String, Set<String>> _serverFunctions() {
  final out = <String, Set<String>>{};
  final files = Directory('../../supabase/migrations').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final re = RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(([^)]*)\)', caseSensitive: false);
  for (final f in files) {
    for (final m in re.allMatches(f.readAsStringSync())) {
      out[m[1]!] = {
        for (final p in m[2]!.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty)) p.split(RegExp(r'\s+')).first,
      };
    }
  }
  return out;
}

Map<String, Object?> _letter({bool signed = false, String kind = 'fitness', Map<String, String> blanks = const {}}) => {
  'id': 'l1',
  'kind': kind,
  'to': 'For his employer',
  'lines': [
    {'text': 'I saw Arjun Nair, 38 on 4 December 2026 at Mehta Clinic, Ahmedabad.', 'source': 'visit'},
  ],
  'blanks': blanks,
  'needs': kind == 'fitness' ? ['fit_from', 'restrictions'] : ['reason'],
  'signed_at': signed ? '2026-12-27T05:30:00Z' : null,
  'opened_at': null,
  'created_at': '2026-12-27T05:00:00Z',
  'visit': {'id': 'v1', 'day': '2026-12-04', 'token': 4},
  'about': {'name': 'Arjun Nair', 'age': 38, 'key': 'k1', 'person_id': null, 'for_self': true},
  'doctor': {
    'name': 'Anjali Mehta',
    'speciality': 'General medicine',
    'council': 'Gujarat Medical Council',
    'registration': 'G-24518',
  },
  'place': {'name': 'Mehta Clinic', 'city': 'Ahmedabad'},
};

void main() {
  test('FLF-01 every call names a deployed function with exactly its arguments', () async {
    final server = _serverFunctions();
    final calls = <(String, Set<String>)>[];
    final svc = SupabaseFollowupsService.withRpc((fn, params) async {
      calls.add((fn, {...?params?.keys}));
      return switch (fn) {
        'doctor_watch' || 'doctor_letters' || 'my_letters' || 'my_doctor_looks' => <Object?>[],
        'doctor_patient_page' => {'key': 'k1', 'name': 'Priya Sharma', 'visits': <Object?>[]},
        'letter_delete' || 'letter_opened' => null,
        _ => _letter(),
      };
    });
    await svc.watch();
    await svc.letters();
    await svc.draft('v1', LetterKind.referral, 'Dr Iyer');
    await svc.fill('l1', 'reason', 'A second look');
    await svc.sign('l1');
    await svc.delete('l1');
    await svc.page('k1');
    await svc.myLetters(null);
    await svc.opened('l1');
    await svc.looks('p1');
    expect(calls.length, 10);
    for (final (fn, args) in calls) {
      expect(server.containsKey(fn), isTrue, reason: '$fn is a deployed function');
      expect(args, server[fn], reason: '$fn is called with exactly its arguments');
    }
  });

  test('FLF-02 what the server sends, read as it sends it', () {
    final w = WatchItem.from({
      'key': 'k',
      'visit': 'v',
      'name': 'Meera Joshi',
      'age': 29,
      'visit_day': '2026-12-26',
      'asked_on': '2026-12-27',
      'answer': 'worse',
      'answered_at': '2026-12-27T03:30:00Z',
    });
    expect((w.who, w.answer), ('Meera Joshi, 29', CheckAnswer.worse));
    expect(WatchItem.from({'key': 'k', 'visit': 'v', 'name': 'X', 'answer': null}).answer, CheckAnswer.none);
    final l = DoctorLetter.from(_letter(blanks: {'fit_from': 'Monday'}))!;
    expect((l.kind, l.about), (LetterKind.fitness, 'Arjun Nair, 38'));
    expect(l.open, ['restrictions']);
    expect(l.lines.single.source, LetterSource.visit);
    expect(DoctorLetter.from({'id': 'x', 'kind': 'sick_note'}), isNull, reason: 'a kind we don’t know is left out');
    final p = PatientPage.from({
      'key': 'k1',
      'name': 'Priya Sharma',
      'age': 22,
      'since': '2026-11-18',
      'card': {
        'allergies': ['Penicillin'],
        'conditions': <String>[],
      },
      'visits': [
        {
          'id': 'v1',
          'day': '2026-12-26',
          'token': 4,
          'status': 'done',
          'plan': {
            'signed_at': '2026-12-26T06:00:00Z',
            'medicines': ['ORS sachet'],
            'tests': ['CBC'],
            'review_days': 14,
          },
          'checkin': {'answer': 'better', 'answered_at': '2026-12-27T03:00:00Z'},
        },
      ],
      'doses': {
        'due': 3,
        'taken': 2,
        'skipped': 1,
        'slots': [
          {'day': '2026-12-26', 'slot': 'night', 'status': 'taken'},
          {'day': '2026-12-27', 'slot': 'night', 'status': 'skipped'},
        ],
      },
      'reports': <Object?>[],
    })!;
    expect(p.card!.allergies, ['Penicillin']);
    expect(p.visits.single.medicines, ['ORS sachet']);
    expect(p.visits.single.checkin, CheckAnswer.better);
    final grid = p.grid(DateTime(2026, 12, 27));
    expect(grid.map((r) => r.$1), ['Night'], reason: 'only the moments she wrote');
    expect(grid.single.$2, [...List.filled(12, 0), 1, 3], reason: '14 days, taken and skipped as DoseGrid draws them');
  });

  test('FLF-03 the stand-in: blanks only its kind’s, signing waits for each, signed never changes', () async {
    final s = sampleFollowups();
    final draft = (await s.letters()).value!.firstWhere((l) => !l.signed);
    expect((await s.sign(draft.id)).word, 'blanks_open');
    expect((await s.fill(draft.id, 'diagnosis', 'Anaemia')).word, 'field_invalid');
    final filled = (await s.fill(draft.id, 'reason', ' A second look at her blood count. ')).value!;
    expect(filled.blanks['reason'], 'A second look at her blood count.');
    expect((await s.sign(draft.id)).value!.signed, isTrue);
    expect((await s.fill(draft.id, 'reason', 'Changed')).word, 'letter_signed');
    expect((await s.delete(draft.id)).word, 'letter_signed');
    // a draft from a visit she hasn't seen is refused
    expect((await s.draft('nobody', LetterKind.fitness, 'For work')).word, 'not_seen');
  });

  test('FLF-04 the patient reads only signed letters about whoever is open', () async {
    final s = sampleFollowups();
    final mine = (await s.myLetters(null)).value!;
    expect(mine.every((l) => l.signed), isTrue);
    expect(mine.map((l) => l.aboutName), ['Arjun Nair']);
    expect((await s.myLetters('someone-else')).value, isEmpty);
    expect((await s.opened(mine.single.id)).ok, isTrue);
  });

  test('FLF-05 a letter shared is exactly what was signed: the kind, the doctor, the facts and her words', () {
    final l = DoctorLetter.from(_letter(signed: true, blanks: {'fit_from': 'Monday', 'restrictions': 'None'}))!;
    final text = letterText(l);
    expect(text, startsWith('Fitness certificate\nDr Anjali Mehta, General medicine\nGujarat Medical Council G-24518'));
    expect(text, contains('I saw Arjun Nair, 38 on 4 December 2026 at Mehta Clinic, Ahmedabad.'));
    expect(text, contains('Fit to return to work or study from: Monday'));
    expect(text, contains('Restrictions, if any: None'));
    expect(text, endsWith('Signed 27/12/2026, through ApneDoctors.'));
  });
}
