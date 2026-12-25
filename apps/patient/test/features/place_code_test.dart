// V4 type the hospital code (PCF-01 … PCF-03): `place_lookup` read as the server sends it, the call naming a deployed
// function with exactly its arguments, and the server's answer as V4 draws it (PC-01 … PC-05 on the server).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/screens/patient/p1_hospital_code.dart';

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

const _place = {'id': 'pl-1', 'name': 'Rao Clinic', 'address': '12 Station Road', 'city': 'Ahmedabad', 'doctors': 2};

void main() {
  test('PCF-01 the answer as place_lookup sends it: found, near, wait, none; anything else matches nothing', () {
    final found = codeLookupFrom({'kind': 'found', 'place': _place}) as CodeFound;
    expect(
      (found.place.id, found.place.name, found.place.city, found.place.doctors),
      ('pl-1', 'Rao Clinic', 'Ahmedabad', 2),
    );
    final near = codeLookupFrom({'kind': 'near', 'code': 'RAOC7K', 'at': 5, 'place': _place}) as CodeNear;
    expect((near.code, near.at, near.place.name), ('RAOC7K', 5, 'Rao Clinic'));
    expect((codeLookupFrom({'kind': 'wait', 'seconds': 42}) as CodeWait).seconds, 42);
    expect(codeLookupFrom({'kind': 'none'}), isA<CodeNone>());
    // a found without a place, a near without its code, junk: nothing is guessed
    expect(codeLookupFrom({'kind': 'found'}), isA<CodeNone>());
    expect(codeLookupFrom({'kind': 'near', 'place': _place}), isA<CodeNone>());
    expect(codeLookupFrom('found'), isA<CodeNone>());
    expect(codeLookupFrom(null), isA<CodeNone>());
  });

  test('PCF-02 the look-up names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Map<String, Object?>)>[];
    final svc = SupabaseBookService.withRpc((fn, params) async {
      sent.add((fn, params));
      return {'kind': 'none'};
    });
    expect(await svc.lookupCode('RAOC7K'), isA<CodeNone>());
    expect(sent.single.$1, 'place_lookup');
    expect(fns['place_lookup'], {...sent.single.$2.keys});
    expect(sent.single.$2['p_code'], 'RAOC7K');
  });

  test('PCF-03 what V4 draws: the place and its bookable doctors, the one character marked, a wait as none', () {
    const p = CodePlace(id: 'pl-1', name: 'Rao Clinic', address: '12 Station Road', city: 'Ahmedabad', doctors: 2);
    final found = hcFromServer(const CodeFound(p), 'RAOC7K') as HcFound;
    expect((found.place.id, found.place.address, found.place.bookable), ('pl-1', '12 Station Road, Ahmedabad', 2));
    final fix = hcFromServer(const CodeNear(p, 'RAOC7K', 5), 'RAOC7X') as HcFix;
    expect((fix.place.code, fix.at, fix.typed), ('RAOC7K', 5, 'X'));
    expect(hcFromServer(const CodeNone(), 'ZZZZ22'), isA<HcNone>());
    expect(HcWords.bookable(1), '1 doctor you can book');
    expect(HcPlace.live(const CodePlace(id: 'x', name: 'N', address: '', city: 'Pune'), 'C').address, 'Pune');
  });
}
