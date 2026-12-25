// ApneDoctors OS on the live server: the board the server sends becomes the app's hospital, filled only with what the
// server keeps (HOS-01 … HOS-13); every other part stays empty and its screen says it switches on soon.
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os.dart';
import 'package:apnedoctors/features/apnedoctors_os/apnedoctors_os_live.dart';

Map<String, dynamic> _board({String role = 'nurse'}) => {
  'org': 'o-1',
  'name': 'Sabarmati Care Hospital',
  'city': 'Ahmedabad',
  'role': role,
  'me': 'Sunita',
  'desk_code': null,
  'today': '2026-12-25',
  'alerts': [],
  'wards': [
    {
      'id': 'w-2',
      'name': 'Ward 2',
      'beds': [
        {'id': 'b-1', 'label': '2-01', 'state': 'occupied', 'admission': 'a-1'},
        {'id': 'b-2', 'label': '2-02', 'state': 'cleaning', 'admission': null},
      ],
    },
  ],
  'admissions': [
    {
      'id': 'a-1',
      'name': 'Kamla Devi',
      'age': 67,
      'ward': 'Ward 2',
      'bed': '2-01',
      'doctor': 'Dr Asha Rao',
      'dept': 'Medicine',
      'payer': 'Self',
      'expected_home': '2026-12-26',
      'admitted_at': '2026-12-24T04:30:00Z',
      'reason': 'Watch after a fall, as Dr Rao wrote',
      'blockers': [
        {'blocker': 'summary', 'owner': 'doctor', 'cleared_by': 'Asha', 'cleared_at': '2026-12-25T05:00:00Z'},
        {'blocker': 'medicines', 'owner': 'pharmacy', 'cleared_by': null, 'cleared_at': null},
        {'blocker': 'bill', 'owner': 'billing', 'cleared_by': null, 'cleared_at': null},
        {'blocker': 'transport', 'owner': 'reception', 'cleared_by': null, 'cleared_at': null},
      ],
      'news2': {
        'score': 5, 'any_three': false, 'band': 'medium', 'at': '2026-12-25T04:00:00Z', 'by': 'Sunita', //
        'resp': 21, 'spo2': 95, 'oxygen': false, 'systolic': 105, 'pulse': 95, 'temp': 36.5, 'avpu': 'alert',
      },
    },
  ],
  'enquiries': [],
  'attendance': [
    {'name': 'Sunita', 'role': 'nurse', 'at': '2026-12-25T02:30:00Z'},
  ],
};

void main() {
  test('HOS-02 HOS-03 beds and admissions as the server keeps them; no insurer, no insurer’s approval', () {
    final h = osHospitalFrom(_board(), now: DateTime(2026, 12, 25, 10));
    expect((h.name, h.role, h.me, h.deskCode), ('Sabarmati Care Hospital', OsRole.nurse, 'Sunita', ''));
    expect(
      [for (final b in h.beds) (b.ward, b.label, b.state)],
      [('Ward 2', '2-01', BedState.occupied), ('Ward 2', '2-02', BedState.cleaning)],
    );
    final a = h.admission('a-1')!;
    expect(a.blockers, [Blocker.medicines, Blocker.bill, Blocker.transport]);
    expect(a.readyToGo, isFalse);
    expect(a.reason, 'Watch after a fall, as Dr Rao wrote');
  });

  test('HOS-13 the latest vitals as taken: the app’s NEWS2 agrees with the server’s', () {
    final h = osHospitalFrom(_board(), now: DateTime(2026, 12, 25, 10));
    final v = h.vitals['a-1']!.single;
    expect((v.resp, v.spo2, v.systolic, v.pulse, v.temp), (21, 95, 105, 95, 36.5));
    expect(news2(v).total, 5);
  });

  test('HOS-04 a role that sees no ward list gets none; every part with no server part is empty', () {
    final j = _board(role: 'lab')..['admissions'] = [];
    final h = osHospitalFrom(j);
    expect(h.role, OsRole.lab);
    expect(h.admissions, isEmpty);
    expect([h.cases.length, h.claims.length, h.stock.length, h.bills.length], [0, 0, 0, 0]);
    expect(h.attendance.single.role, OsRole.nurse);
  });

  test('the owner reads as the hospital admin', () {
    expect(osRoleOf('admin'), OsRole.admin);
    expect(osRoleOf('er'), OsRole.er);
    expect(osRoleOf(null), OsRole.admin);
  });
}
