// Machines on the phone (deep 20): what the server sends, read as sent; the machine's own clock read as written;
// a LOINC code checked before it's sent; the memory service keeps the server's rules (MC-20 … MC-24).
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/pro/machines.dart';

void main() {
  test('MC-20 a box and its machines as my_bridges sends them', () {
    final got = bridgesFrom([
      {
        'id': 'b1',
        'name': 'Lab bench box',
        'last_seen_at': '2026-12-24T04:50:00Z',
        'machines': [
          {
            'id': 'm1',
            'protocol': 'astm',
            'ident': 'Analyser^ChemLab 200^SN4471',
            'kind': null,
            'confirmed': false,
            'held': 2,
            'today': 3,
            'last': {
              'id': 'r1',
              'kind': 'reading',
              'code': 'GLU',
              'value': '112',
              'unit': 'mg/dL',
              'state': 'held',
              'held_change_pct': 74,
              'held_since': '20261220090000',
            },
          },
          {'protocol': 'hl7'},
        ],
      },
      {'name': 'no id'},
    ]);
    expect(got, hasLength(1));
    final m = got.single.machines.single;
    expect((m.shown, m.confirmed, m.held, m.today), ('Analyser · ChemLab 200 · SN4471', false, 2, 3));
    expect((m.last!.value, m.last!.unit, m.last!.state, m.last!.heldChangePct), ('112', 'mg/dL', ResultState.held, 74));
    expect(MachineKind.of('bp'), MachineKind.bp);
    expect(MachineKind.of('toaster'), isNull);
  });

  test('MC-21 the machine’s own clock, read as written, never shifted', () {
    expect(machineClock('20261224101400'), DateTime(2026, 12, 24, 10, 14));
    expect(machineClock('20261224'), DateTime(2026, 12, 24));
    expect(machineClock('2026-12-24 10:14'), DateTime(2026, 12, 24, 10, 14));
    expect(machineClock('20261324101400'), isNull);
    expect(machineClock(''), isNull);
    expect(machineClock(null), isNull);
  });

  test('MC-22 every code it sent, with what a person set for it, in the order first seen', () {
    final page = MachinePage.from({
      'machine': {'id': 'm1', 'protocol': 'astm', 'ident': 'X'},
      'codes': [
        {'code': 'HB', 'loinc': null, 'hold_change_pct': 30},
      ],
      'results': [
        {'id': 'c', 'kind': 'reading', 'code': 'HB'},
        {'id': 'b', 'kind': 'reading', 'code': 'A1C'},
        {'id': 'a', 'kind': 'reading', 'code': 'GLU'},
        {
          'id': 's',
          'kind': 'study',
          'study': {'accession': 'ACC-1', 'modality': 'CT', 'images': 3},
        },
      ],
    })!;
    expect(page.allCodes.map((c) => (c.code, c.holdPct)), [('GLU', null), ('A1C', null), ('HB', 30)]);
    final study = page.results.last;
    expect((study.study, study.studyInfo!.accession, study.studyInfo!.images), (true, 'ACC-1', 3));
  });

  test('MC-23 a LOINC code checked as typed; the pairing code in two groups of four', () {
    expect(looksLikeLoinc('2345-7'), isTrue);
    expect(looksLikeLoinc(' 718-7 '), isTrue);
    expect(looksLikeLoinc('2345'), isFalse);
    expect(looksLikeLoinc('glucose'), isFalse);
    expect(pairingCode('KM7Q2H3P'), 'KM7Q 2H3P');
  });

  test('MC-24 the memory service keeps the server’s rules', () async {
    final s = MemoryMachinesService.sample();
    expect((await s.setCode('m-chem', 'GLU', 'glucose', null)).word, 'loinc_format');
    expect((await s.setCode('m-chem', 'GLU', '2345-7', 0)).word, 'hold_range');
    expect((await s.confirm('m-ecg', MachineKind.ecg, '  ')).word, 'name_needed');
    expect((await s.confirm('m-ecg', MachineKind.ecg, 'ECG, room 2')).ok, isTrue);
    expect((await s.bridges()).value!.single.machines.last.shown, 'ECG, room 2');
    expect((await s.release('r-hb')).ok, isTrue);
    expect((await s.release('r-hb')).word, 'not_held');
    for (var i = 0; i < 5; i++) {
      expect((await s.makeCode()).ok, isTrue);
    }
    expect((await s.makeCode()).word, 'too_many_codes');
    expect((await s.removeBridge('b-clinic')).ok, isTrue);
    expect((await s.bridges()).value, isEmpty);
    s.offline = true;
    expect((await s.bridges()).word, 'failed');
  });
}
