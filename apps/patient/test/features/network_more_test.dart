// NET4's details taken out by fixed rules on the phone (NET-07), and the optician's order (O1): the power as written,
// handed over only with the patient's code.

import 'package:apnedoctors/screens/partners/partners11_shared.dart';
import 'package:apnedoctors/screens/pro/pro12_network_more.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('NET-07 a case loses the name, phone, birth date, Aadhaar and email, and says what it took out', () {
    final (clean, taken) = scrubCase(
      'Ravi Kumar, born 12/03/1991, phone 9876543210, Aadhaar 2345 6789 0123? ravi@mail.com. Fever for 9 days.',
      name: 'Ravi Kumar',
      now: DateTime(2026, 12, 24),
    );
    expect(clean, isNot(contains('Ravi')));
    expect(clean, isNot(contains('9876543210')));
    expect(clean, isNot(contains('1991')));
    expect(clean, isNot(contains('@')));
    expect(clean, startsWith('[name], born [birth date], phone [phone],'));
    expect(clean, contains('Fever for 9 days.'));
    expect(clean, isNot(contains('2345')));
    expect(taken, containsAll(['Their name', 'A birth date', 'A phone number', 'An Aadhaar number', 'An email']));
  });

  test('NET-07 ordinary words stay as written; nothing found is said', () {
    final (clean, taken) = scrubCase('Fever for 9 days, tests attached.', name: 'Ravi Kumar');
    expect(clean, 'Fever for 9 days, tests attached.');
    expect(taken, isEmpty);
  });

  test('OF-01 the glasses are handed over only with the patient’s code; five wrong tries lock it', () {
    final shop = OpticianShop();
    final o = shop.orders.first;
    shop
      ..choose(o, 'Titan T-221', 'Single vision, anti-glare')
      ..making(o, DateTime(2026, 12, 27))
      ..readyNow(o);
    expect(o.code, hasLength(6));
    expect(o.code, isNot(matches(RegExp('[01OI]'))));
    expect(shop.collect(o, 'AAAAAA'), 'code_wrong');
    final typed = '${o.code!.substring(0, 3).toLowerCase()}-${o.code!.substring(3)}';
    expect(shop.collect(o, typed), isNull);
    expect(o.step, GlassesStep.collected);
    final p = shop.orders.last..code = 'ABCDEF';
    p.step = GlassesStep.ready;
    for (var i = 0; i < 4; i++) {
      expect(shop.collect(p, 'ZZZZZZ'), 'code_wrong');
    }
    expect(shop.collect(p, 'ZZZZZZ'), 'locked');
    expect(shop.collect(p, 'ABCDEF'), 'locked');
  });

  test('OF-02 the power is kept exactly as the doctor wrote it', () {
    final o = OpticianShop().orders.first;
    expect(o.right.sphere, '-1.75');
    expect(o.left.axis, '170');
  });
}
