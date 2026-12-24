// Partners on the phone (deep 14): what the server sends, read as sent; codes, numbers and dates as people type them;
// licence states by the days left; the memory service keeps the server's own rules (PN-11 … PN-15). The server's
// side is PN-01 … PN-10 in supabase/tests/test_partners.py.
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partner_kit.dart';

void main() {
  test('PN-11 a team code, a mobile number and a date, read the way they were typed', () {
    expect(teamCode('km7q-2h3p'), 'KM7Q2H3P');
    expect(teamCode(' KM7Q 2H3P '), 'KM7Q2H3P');
    expect(teamCode('KM7Q2H3'), isNull, reason: 'seven');
    expect(teamCode('KM7Q2H0P'), isNull, reason: '0 is never in a code');
    expect(teamCode('KI7Q2H3P'), isNull, reason: 'I is never in a code');
    expect(codeGroups('KM7Q2H3P'), 'KM7Q 2H3P');
    expect(mobileDigits('+91 98765 43210'), '9876543210');
    expect(mobileDigits('098765 43210'), '9876543210');
    expect(mobileDigits('919876543210'), '9876543210');
    expect(mobileDigits('5876543210'), isNull, reason: 'Indian mobiles start 6 to 9');
    expect(mobileDigits('98765'), isNull);
    expect(typedDate('31 03 2027'), DateTime(2027, 3, 31));
    expect(typedDate('31/3/2027'), DateTime(2027, 3, 31));
    expect(typedDate('1-12-2026'), DateTime(2026, 12, 1));
    expect(typedDate('31 02 2027'), isNull, reason: 'no 31 February');
    expect(typedDate('2027'), isNull);
    expect(typedDate('12 13 2027'), isNull);
  });

  test('PN-12 a licence is amber 90, 30 and 7 days before; lapsed the day after; no date said so', () {
    final today = DateTime(2026, 12, 24);
    expect(licenceStateFor(null, today), LicenceState.noDate);
    expect(licenceStateFor(DateTime(2026, 12, 23), today), LicenceState.lapsed);
    expect(licenceStateFor(DateTime(2026, 12, 24), today), LicenceState.due7, reason: 'its last day is still in date');
    expect(licenceStateFor(DateTime(2026, 12, 31), today), LicenceState.due7);
    expect(licenceStateFor(DateTime(2027, 1, 1), today), LicenceState.due30);
    expect(licenceStateFor(DateTime(2027, 3, 24), today), LicenceState.due90);
    expect(licenceStateFor(DateTime(2027, 3, 25), today), LicenceState.ok);
    expect(LicenceState.from('due30'), LicenceState.due30);
    expect(LicenceState.from('something new'), LicenceState.missing);
  });

  test('PN-13 businesses, a home and a team, as the server sends them', () {
    final orgs = Org.list([
      {'id': 'o1', 'kind': 'pharmacy', 'name': 'Shree Medical', 'city': 'Ahmedabad', 'role': 'owner', 'paused': true},
      {'id': 'o2', 'kind': 'toaster', 'name': 'X', 'role': 'owner'},
      {'id': 'o3', 'kind': 'lab', 'name': 'Pathcare', 'role': 'collector'},
    ]);
    expect(orgs.map((o) => (o.id, o.kind, o.role, o.paused)), [
      ('o1', ProKind.pharmacy, TeamRole.owner, true),
      ('o3', ProKind.lab, TeamRole.collector, false),
    ]);
    final home = OrgHome.from({
      'org': {'id': 'o1', 'kind': 'pharmacy', 'name': 'Shree Medical', 'city': 'Ahmedabad'},
      'role': 'pharmacist',
      'me': 'Nisha Shah',
      'paused': false,
      'team': 3,
      'licences': [
        {
          'licence': 'drug_licence_21',
          'required': true,
          'number': 'GJ-21',
          'valid_until': '2027-01-17',
          'days_left': 24,
          'state': 'due30',
        },
      ],
    })!;
    expect(
      (home.role, home.me, home.team, home.licences!.single.name),
      (TeamRole.pharmacist, 'Nisha Shah', 3, 'Drug licence, Form 21'),
    );
    expect(home.licences!.single.validUntil, DateTime(2027, 1, 17));
    // a collector's home has no licences at all (not an empty list: they aren't theirs to see)
    final collector = OrgHome.from({
      'org': {'id': 'o3', 'kind': 'lab', 'name': 'Pathcare'},
      'role': 'collector',
      'team': 2,
      'licences': null,
    })!;
    expect(collector.licences, isNull);
    final team = Team.from({
      'role': 'owner',
      'roles': ['owner', 'pharmacist', 'counter', 'delivery', 'pilot'],
      'members': [
        {'user': 'u1', 'name': 'Rakesh', 'role': 'owner', 'me': true},
        {'name': 'Suresh', 'role': 'delivery'},
      ],
      'invites': [
        {
          'id': 'i1',
          'name': 'Mona',
          'role': 'counter',
          'phone': '+91 98••• ••410',
          'code': 'KM7Q2H3P',
          'expires_at': '2026-12-31T00:00:00Z',
        },
      ],
    })!;
    expect(team.roles, [TeamRole.owner, TeamRole.pharmacist, TeamRole.counter, TeamRole.delivery]);
    expect(team.members.map((m) => (m.user, m.role, m.me)), [
      ('u1', TeamRole.owner, true),
      (null, TeamRole.delivery, false),
    ]);
    expect(team.invites!.single.phone, '+91 98••• ••410', reason: 'the number stays masked as the server sent it');
    expect(
      Team.from({'role': 'counter', 'roles': [], 'members': []})!.invites,
      isNull,
      reason: 'only the owner sees invites',
    );
  });

  test('PN-14 the memory service keeps the server’s rules for invites, roles and leaving', () async {
    final s = MemoryPartnersService.sample();
    // the owner invites; the number, the name and the role are each checked, in the server's words
    expect((await s.invite('o-shree', '12345', 'Mona', TeamRole.counter)).word, 'phone_invalid');
    expect((await s.invite('o-shree', '9876500410', ' ', TeamRole.counter)).word, 'name_needed');
    expect((await s.invite('o-shree', '9876500410', 'Mona', TeamRole.owner)).word, 'role_unknown');
    expect((await s.invite('o-shree', '9876500410', 'Mona', TeamRole.collector)).word, 'role_unknown');
    final made = await s.invite('o-shree', '+91 98765 00410', 'Mona', TeamRole.counter);
    expect(teamCode(made.value!.code), made.value!.code);
    // inviting the same number again replaces the waiting invite (one code per number)
    await s.invite('o-shree', '9876500410', 'Mona D', TeamRole.counter);
    final team = (await s.team('o-shree')).value!;
    expect(team.invites!.where((i) => i.phone == '+91 98••• ••410').map((i) => i.name), ['Mona D']);
    // the owner stays; a pathologist at the lab can't invite and can leave
    expect((await s.leave('o-shree')).word, 'owner_stays');
    expect((await s.invite('o-path', '9876500411', 'Ravi', TeamRole.collector)).word, 'owner_only');
    expect((await s.licences('o-path')).ok, isTrue, reason: 'a pathologist sees the licences');
    expect((await s.saveLicence('o-path', 'nabl', 'MC-4411', null)).word, 'owner_only');
    expect((await s.leave('o-path')).ok, isTrue);
    expect((await s.home('o-path')).word, 'not_in_org');
    expect((await s.orgs()).value!.map((o) => o.id), ['o-shree']);
  });

  test('PN-15 a required licence that lapses pauses new orders; changing it starts them again', () async {
    await withClock(Clock.fixed(DateTime(2026, 12, 24, 10)), () async {
      final s = MemoryPartnersService.sample();
      expect((await s.home('o-shree')).value!.paused, isFalse);
      final lapsed = await s.saveLicence('o-shree', 'drug_licence_21', 'GJ-AHD-21B-1182', DateTime(2026, 12, 20));
      expect(lapsed.value!.paused, isTrue);
      expect((await s.home('o-shree')).value!.paused, isTrue);
      expect((await s.orgs()).value!.firstWhere((o) => o.id == 'o-shree').paused, isTrue);
      // an optional one lapsing never pauses
      final gst = await s.saveLicence('o-shree', 'drug_licence_21', 'GJ-AHD-21B-1182', DateTime(2028, 1, 1));
      expect(gst.value!.paused, isFalse);
      expect((await s.saveLicence('o-shree', 'gstin', '24ABCDE1234F1Z5', DateTime(2026, 1, 1))).value!.paused, isFalse);
      // the number and the date are checked
      expect((await s.saveLicence('o-shree', 'drug_licence_20', 'x', null)).word, 'number_invalid');
      expect((await s.saveLicence('o-shree', 'drug_licence_20', 'GJ-20', DateTime(1990))).word, 'date_invalid');
      expect((await s.saveLicence('o-shree', 'nabl', 'MC-1', null)).word, 'licence_unknown');
    });
  });

  test('PN-16 every kind has its pair, its mark, its roles, its licences and a home', () {
    for (final k in ProKind.values.where((k) => k.partner)) {
      expect(orgRoles[k], contains(TeamRole.owner), reason: k.name);
      expect(orgLicenceKinds[k], isNotEmpty, reason: k.name);
      expect(partnerTabs(k), hasLength(4), reason: k.name);
      expect(partnerTabIds(k).first, partnerHome(k), reason: k.name);
      expect(proFields[k], isNotEmpty, reason: k.name);
      expect(proFields[k]!.map((f) => f.key), contains(proTitleKey(k)), reason: k.name);
    }
    expect(partnerHome(ProKind.pharmacy), 'Q1');
    expect(partnerHome(ProKind.lab), 'L1');
    expect(partnerHome(ProKind.optician), 'PTODAY');
    // a delivery rider never sees the prescription; a collector never sees results (deep 14, PT3)
    expect(TeamRole.delivery.sees, contains('Never the prescription'));
    expect(TeamRole.collector.sees, contains('Never the results'));
    expect(TeamRole.delivery.seesLicences, isFalse);
    expect(TeamRole.pharmacist.seesLicences, isTrue);
  });

  test('PN-17 every refusal the server can send is said in words that say what to do', () {
    const words = [
      'not_signed_in',
      'not_in_org',
      'owner_only',
      'owner_stays',
      'phone_invalid',
      'name_needed',
      'role_unknown',
      'already_in_team',
      'too_many_invites',
      'code_wrong',
      'code_used',
      'code_expired',
      'code_other_phone',
      'account_not_active',
      'not_your_part',
      'licence_unknown',
      'number_invalid',
      'date_invalid',
      'not_found',
    ];
    final fallback = PartnerWords.refusal('something else');
    for (final w in words) {
      expect(PartnerWords.refusal(w), isNot(fallback), reason: w);
      expect(PartnerWords.refusal(w), isNot(contains('_')), reason: w);
    }
  });
}
