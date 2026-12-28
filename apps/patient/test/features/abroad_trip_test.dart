// Care from abroad, part 2 (AB-16 … AB-25): the trip after the person's yes, read as the server sends it, the memory
// service's rules (the server's own), the helpers, and the two papers (the invitation letter, records for home).
import 'dart:io';

import 'package:apnedoctors/core/pdf/paper.dart';
import 'package:apnedoctors/core/pdf/paper_pdf.dart';
import 'package:apnedoctors/features/abroad/abroad.dart';
import 'package:apnedoctors/features/abroad/abroad_memory.dart';
import 'package:apnedoctors/screens/patient/p5_abroad_live.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2027, 1, 12, 6, 30); // 12 Jan 2027, noon in India

Future<AbCase> _case(MemoryAbroadService s) async => (await s.mine()).value!.kase!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ABT-01 the trip reads as the server sends it, and every key it sends is one the server writes', () {
    final sql = File('../../supabase/migrations/20261228120000_abroad_trip.sql').readAsStringSync();
    final j = AbJourney.from({
      'travel': {
        'passport_name': 'MAYA PATEL',
        'passport_until': '2027-05-01',
        'attendants': ['RAVI PATEL'],
        'visa': 'granted',
        'visa_on': '2026-12-20',
        'visa_until': '2027-02-18',
        'fly_in_at': '2027-01-09T21:00:00Z',
        'fly_home_at': '2027-01-20T14:00:00Z',
        'landed_at': '2027-01-09T21:30:00Z',
      },
      'checkins': [
        {'day': '2027-01-12', 'okay': false, 'words': 'Sore', 'at': '2027-01-12T05:00:00Z'},
      ],
      'fit': {
        'id': 'f',
        'hospital': 'Sabarmati',
        'earliest': '2027-01-22',
        'words': 'Fit to fly from this day.',
        'signed_name': 'Dr Kavya Desai',
      },
      'followups': [
        {'id': 'u', 'due_on': '2027-02-01', 'kind': 'home_doctor', 'words': 'An X-ray at home'},
      ],
    });
    expect(j.travel!.visa, AbVisa.granted);
    expect(j.landed, isTrue);
    expect(j.today(_now)!.okay, isFalse);
    expect(j.flightBeforeFit, isTrue, reason: 'home on the 20th, fit from the 22nd');
    expect(j.followups.single.kind, AbFollowupKind.homeDoctor);
    expect(passportShort(j.travel, DateTime.utc(2027, 1, 10)), isTrue, reason: 'valid until May, not six months on');
    for (final k in ['passport_name', 'passport_until', 'attendants', 'visa', 'fly_in_at', 'landed_at', 'earliest']) {
      expect(sql, contains("'$k'"), reason: k);
    }
    // the draft carries exactly what desk_abroad_records reads
    final pack = AbRecordsDraft(
      procedureOn: DateTime.utc(2027, 1, 11),
      opNote: 'Eight implants placed, as written.',
      implants: const [AbImplant(name: 'Implant', lot: 'L1')],
      imaging: const [AbImage(what: 'OPG', link: 'https://pacs.example/1')],
      medicines: const [AbHomeMed(generic: 'Amoxicillin', how: '500 mg three times a day')],
      warnIf: const [' A fever ', ''],
    ).json;
    expect(pack.keys.toSet(), {'procedure_on', 'op_note', 'implants', 'imaging', 'medicines', 'warn_if'});
    for (final k in pack.keys) {
      expect(sql, contains("'$k'"), reason: k);
    }
    expect(pack['warn_if'], ['A fever']);
  });

  test('ABT-02 helpers: a time typed any way, India\'s day, day N since the procedure', () {
    expect(readClockTyped('2:30 am'), (h: 2, m: 30));
    expect(readClockTyped('2.30PM'), (h: 14, m: 30));
    expect(readClockTyped('14:05'), (h: 14, m: 5));
    expect(readClockTyped('25:00'), isNull);
    expect(readClockTyped('14'), isNull, reason: 'a bare hour without am or pm is a guess');
    expect(readTypedDay('14 Mar 2031'), DateTime.utc(2031, 3, 14));
    expect(indiaMoment(DateTime.utc(2027, 1, 10), (h: 2, m: 30)), DateTime.utc(2027, 1, 9, 21));
    expect(abIndiaDay(DateTime.utc(2027, 1, 9, 19)), DateTime.utc(2027, 1, 10));
    expect(daysSince(DateTime.utc(2027, 1, 11), _now), 2);
  });

  test('ABT-03 the memory service keeps the server\'s rules for the trip', () async {
    await withClock(Clock.fixed(_now), () async {
      final s = MemoryAbroadService.sample(stage: AbStage.going);
      final k = await _case(s);
      expect(k.stage, AbStage.going);
      expect((await s.checkIn(k.id, okay: true)).word, 'not_landed');
      expect((await s.homeAgain(k.id)).word, 'not_landed');
      expect((await s.setTravel(k.id, {'passport_number': 'Z1'})).word, 'field_invalid', reason: 'never kept');
      expect(
        (await s.setTravel(k.id, {
          'attendants': ['A', 'B', 'C'],
        })).word,
        'field_invalid',
      );
      expect(
        (await s.setTravel(k.id, {
          'passport_name': 'MAYA PATEL',
          'attendants': ['RAVI PATEL', ' '],
        })).ok,
        isTrue,
      );
      expect((await _case(s)).journey.travel!.attendants, ['RAVI PATEL']);
      // the invitation is the desk's, for the names as printed
      s.role = 'billing';
      final req = (await _case(s)).chosen!.id;
      expect((await s.deskInvite('o-sabarmati', req, words: 'x' * 60, signedName: 'Jay')).word, 'not_your_part');
      s.role = 'doctor';
      expect((await s.deskInvite('o-sabarmati', req, words: 'x' * 60, signedName: 'Dr Kavya Desai')).ok, isTrue);
      expect((await _case(s)).journey.invitation!.forNames, ['MAYA PATEL', 'RAVI PATEL']);
      // landed, once; a check-in a day; not okay reaches the case manager once
      expect((await s.landed(k.id)).ok, isTrue);
      expect((await s.landed(k.id)).word, 'already_landed');
      expect((await _case(s)).stage, AbStage.inIndia);
      await s.checkIn(k.id, okay: false, words: 'The stitches hurt');
      await s.checkIn(k.id, okay: false, words: 'Still sore');
      final c = await _case(s);
      expect(c.journey.checkins, hasLength(1));
      expect(
        [
          for (final m in c.messages)
            if (!m.fromManager && m.words.startsWith('Today')) m.words,
        ],
        ['Today’s check-in: not okay. The stitches hurt'],
      );
      // fit to fly is the doctor's alone, never before the plan
      s.role = 'owner';
      expect(
        (await s.deskFit('o-sabarmati', req, earliest: _now, words: 'Fit to fly.', signedName: 'N')).word,
        'not_your_part',
      );
      s.role = 'doctor';
      final first = c.agreedPlan!.firstDay;
      expect(
        (await s.deskFit(
          'o-sabarmati',
          req,
          earliest: first.subtract(const Duration(days: 1)),
          words: 'Fit to fly now.',
          signedName: 'Dr Kavya Desai',
        )).word,
        'field_invalid',
      );
      expect((await s.homeAgain(k.id)).ok, isTrue);
      expect((await _case(s)).stage, AbStage.home);
      expect((await s.homeAgain(k.id)).word, 'already_home');
    });
  });

  test('ABT-04 PDF-01 the invitation letter and records for home carry every word as signed, and lay out', () async {
    final s = MemoryAbroadService.sample(stage: AbStage.home);
    final j = (await _case(s)).journey;
    final inv = invitationDoc(j.invitation!, now: _now);
    final all = inv.words.join(' · ');
    for (final n in [...j.invitation!.forNames, j.invitation!.signedName, j.invitation!.words.substring(0, 40)]) {
      expect(all, contains(n));
    }
    final r = j.records!;
    final pack = recordsHomeDoc(r, forName: 'Maya Patel', now: _now);
    expect(
      pack.words,
      containsAll([r.opNote, r.implants.first.name, r.medicines.first.generic, ...r.warnIf, 'Maya Patel']),
    );
    expect(pack.fileName, startsWith('ApneDoctors records for home'));
    for (final d in [inv, pack]) {
      final bytes = await paperPdf(d);
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
    // never a judging word or a promise of ours on either paper
    final ours = [...inv.small, ...pack.small].join(' ');
    expect(ours, isNot(matches(RegExp(r'\b(guarantee|best|cure|safe to)\b', caseSensitive: false))));
    expect(recordsHomeText(r), contains(r.opNote));
  });

  test('ABT-05 the case manager sees a check-in that isn\'t okay first', () {
    final b = CmBoard(
      name: 'Ritika',
      mine: [
        CmRow(id: 'a', country: 'US', treatment: AbTreatment.values.first, stage: AbStage.going, unread: 2),
        CmRow(id: 'b', country: 'US', treatment: AbTreatment.values.first, stage: AbStage.inIndia, notOkay: true),
        CmRow(id: 'c', country: 'US', treatment: AbTreatment.values.first, stage: AbStage.inIndia, missed: true),
      ],
    );
    expect([for (final r in b.ranked) r.id], ['b', 'c', 'a']);
    expect(AbroadWords.stage(AbStage.inIndia), 'In India');
    expect(TripWords.refusal('not_landed'), 'Say you’ve landed first.');
    expect(PaperDoc, isNotNull);
  });
}
