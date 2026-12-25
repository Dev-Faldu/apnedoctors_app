import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/machines.dart' show MAnswer;
import '../pro/pro.dart';

export '../pro/machines.dart' show MAnswer;

/// The Partners app's core (deep 14: PT1, PT2, PT3, Q1, Q2, L1), on `20261224130000_partners` (deployed 2026-12-24;
/// PN-01 … PN-10). Every partner is an organisation with a team, made when a person at ApneDoctors approves its
/// application. The owner invites people by phone, each with one role; the code works only from that number. Each role
/// sees only its own part, checked on the server. Licences are kept with their expiry.

/// A role in a partner's team (PT3), with what it sees, in plain words.
enum TeamRole {
  owner('Owner', 'Everything: orders, team, licences and money.'),
  pharmacist('Pharmacist', 'Prescriptions, orders, swaps and the licences.'),
  counter('Counter', 'Orders and handovers at the counter.'),
  delivery('Delivery', 'The address and the code. Never the prescription.'),
  collector('Collector', 'The tests to collect and where. Never the results.'),
  technician('Technician', 'Samples, machines and the results to check.'),
  pathologist('Pathologist', 'Results to check, reports to sign, the licences.'),
  nurse('Nurse', 'Visits and their notes.'),
  driver('Driver', 'Requests and the route.'),
  radiologist('Radiologist', 'Scans to report, Form F and reports to sign. A verified doctor.'),
  // a hospital's roles (ApneDoctors OS): each sees only its part
  admin('Hospital admin', 'Everything in the hospital, and who looked.'),
  doctor('Doctor', 'Your patients, their vitals, the summary and discharge.'),
  reception('Reception', 'Admissions, beds, enquiries and going home.'),
  lab('Lab', 'Samples from the wards.'),
  radiology('Radiology', 'Studies by urgency.'),
  pharmacy('Pharmacy', 'Medicines for the wards and going home.'),
  billing('Billing', 'Bills and deposits.'),
  insurance('Insurance desk', 'The insurer’s approval and claims.'),
  ot('OT manager', 'The theatre day.'),
  er('Emergency', 'Triage and the emergency beds.');

  const TeamRole(this.label, this.sees);
  final String label;
  final String sees;

  static TeamRole? from(Object? s) {
    for (final r in values) {
      if (r.name == s) return r;
    }
    return null;
  }

  /// Roles that see the licences (the server's rule).
  bool get seesLicences => this == owner || this == pharmacist || this == pathologist;
}

/// A licence's state (Q2): reminders 90, 30 and 7 days before; lapsed pauses new orders when it's required.
enum LicenceState {
  missing,
  noDate,
  ok,
  due90,
  due30,
  due7,
  lapsed;

  static LicenceState from(Object? s) => switch (s) {
    'no_date' => noDate,
    'ok' => ok,
    'due90' => due90,
    'due30' => due30,
    'due7' => due7,
    'lapsed' => lapsed,
    _ => missing,
  };

  /// Worth a look now (shown on the home): anything but fine.
  bool get needsYou => this != ok;
}

/// What each licence is called.
const licenceNames = {
  'drug_licence_20': 'Drug licence, Form 20',
  'drug_licence_21': 'Drug licence, Form 21',
  'pharmacist_registration': 'Registered pharmacist',
  'gstin': 'GST registration',
  'lab_licence': 'Lab licence or registration',
  'nabl': 'NABL accreditation',
  'pcpndt': 'PCPNDT registration',
  'aerb': 'AERB licence',
  'establishment_registration': 'Clinical establishment registration',
  'vehicle_registration': 'Vehicle registration',
  'blood_centre_licence': 'Blood centre licence',
  'shop_registration': 'Shop registration',
  'optometrist_registration': 'Optometrist’s registration',
  'hospital_registration': 'Hospital registration',
};

@immutable
class Licence {
  const Licence({
    required this.key,
    required this.required,
    this.number,
    this.validUntil,
    this.daysLeft,
    this.state = LicenceState.missing,
  });

  final String key;
  final bool required;
  final String? number;
  final DateTime? validUntil;
  final int? daysLeft;
  final LicenceState state;

  String get name => licenceNames[key] ?? key;

  static Licence? from(Object? raw) {
    if (raw is! Map || raw['licence'] is! String) return null;
    final until = raw['valid_until'];
    return Licence(
      key: raw['licence'] as String,
      required: raw['required'] == true,
      number: raw['number'] as String?,
      validUntil: until is String ? DateTime.tryParse(until) : null,
      daysLeft: (raw['days_left'] as num?)?.toInt(),
      state: LicenceState.from(raw['state']),
    );
  }

  static List<Licence> list(Object? raw) => [
    if (raw is List)
      for (final l in raw.map(Licence.from)) ?l,
  ];
}

/// One organisation the signed-in person is part of (B1).
@immutable
class Org {
  const Org({
    required this.id,
    required this.kind,
    required this.name,
    this.city,
    required this.role,
    this.paused = false,
  });
  final String id;
  final ProKind kind;
  final String name;
  final String? city;
  final TeamRole role;
  final bool paused;

  static Org? from(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    final kind = ProKind.from(raw['kind']);
    final role = TeamRole.from(raw['role']);
    if (kind == null || role == null) return null;
    return Org(
      id: raw['id'] as String,
      kind: kind,
      name: (raw['name'] as String?) ?? kind.label,
      city: raw['city'] as String?,
      role: role,
      paused: raw['paused'] == true,
    );
  }

  static List<Org> list(Object? raw) => [
    if (raw is List)
      for (final o in raw.map(Org.from)) ?o,
  ];
}

/// Today at a glance (Q1, L1), for this person's role.
@immutable
class OrgHome {
  const OrgHome({required this.org, required this.role, this.me, this.paused = false, this.team = 1, this.licences});
  final Org org;
  final TeamRole role;
  final String? me;
  final bool paused;
  final int team;

  /// The licences that need a look; null when this role doesn't see licences.
  final List<Licence>? licences;

  static OrgHome? from(Object? raw) {
    if (raw is! Map || raw['org'] is! Map) return null;
    final o = raw['org'] as Map;
    final role = TeamRole.from(raw['role']);
    final org = Org.from({...o, 'role': raw['role'], 'paused': raw['paused']});
    if (org == null || role == null) return null;
    return OrgHome(
      org: org,
      role: role,
      me: raw['me'] as String?,
      paused: raw['paused'] == true,
      team: (raw['team'] as num?)?.toInt() ?? 1,
      licences: raw['licences'] == null ? null : Licence.list(raw['licences']),
    );
  }
}

@immutable
class TeamMember {
  const TeamMember({this.user, required this.name, required this.role, this.me = false, this.addedAt});
  final String? user;
  final String name;
  final TeamRole role;
  final bool me;
  final DateTime? addedAt;
}

@immutable
class TeamInvite {
  const TeamInvite({
    required this.id,
    required this.name,
    required this.role,
    required this.phone,
    required this.code,
    this.expires,
  });
  final String id;
  final String name;
  final TeamRole role;

  /// Masked, as the server sends it: "+91 98••• ••210".
  final String phone;
  final String code;
  final DateTime? expires;
}

/// PT3: the team. Only the owner gets the invites waiting and the others' ids.
@immutable
class Team {
  const Team({required this.role, required this.roles, required this.members, this.invites});
  final TeamRole role;
  final List<TeamRole> roles;
  final List<TeamMember> members;
  final List<TeamInvite>? invites;

  static Team? from(Object? raw) {
    if (raw is! Map) return null;
    final role = TeamRole.from(raw['role']);
    if (role == null) return null;
    final members = <TeamMember>[];
    for (final m in (raw['members'] is List ? raw['members'] as List : const [])) {
      if (m is! Map) continue;
      final r = TeamRole.from(m['role']);
      if (r == null) continue;
      members.add(
        TeamMember(
          user: m['user'] as String?,
          name: (m['name'] as String?) ?? r.label,
          role: r,
          me: m['me'] == true,
          addedAt: m['added_at'] is String ? DateTime.tryParse(m['added_at'] as String) : null,
        ),
      );
    }
    List<TeamInvite>? invites;
    if (raw['invites'] is List) {
      invites = [];
      for (final i in raw['invites'] as List) {
        if (i is! Map || i['id'] is! String) continue;
        final r = TeamRole.from(i['role']);
        if (r == null) continue;
        invites.add(
          TeamInvite(
            id: i['id'] as String,
            name: (i['name'] as String?) ?? '',
            role: r,
            phone: (i['phone'] as String?) ?? '',
            code: (i['code'] as String?) ?? '',
            expires: i['expires_at'] is String ? DateTime.tryParse(i['expires_at'] as String) : null,
          ),
        );
      }
    }
    return Team(
      role: role,
      roles: [for (final r in (raw['roles'] is List ? raw['roles'] as List : const []).map(TeamRole.from)) ?r],
      members: members,
      invites: invites,
    );
  }
}

/// A team code as it's typed: any case, spaces and dashes; eight letters and numbers.
String? teamCode(String typed) {
  final c = typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  return RegExp(r'^[A-HJ-NP-Z2-9]{8}$').hasMatch(c) ? c : null;
}

/// A code in two groups of four, as it's read out ("KM7Q 2H3P").
String codeGroups(String code) => code.length == 8 ? '${code.substring(0, 4)} ${code.substring(4)}' : code;

/// An Indian mobile number as typed (spaces, +91, a leading 0): its ten digits, or null.
String? mobileDigits(String typed) {
  var d = typed.replaceAll(RegExp('[^0-9]'), '');
  if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  return RegExp(r'^[6-9][0-9]{9}$').hasMatch(d) ? d : null;
}

abstract class PartnersService {
  Future<MAnswer<List<Org>>> orgs();
  Future<MAnswer<OrgHome>> home(String org);
  Future<MAnswer<Team>> team(String org);
  Future<MAnswer<({String code, DateTime expires})>> invite(String org, String phone, String name, TeamRole role);
  Future<MAnswer<bool>> cancelInvite(String invite);
  Future<MAnswer<Org>> join(String code);
  Future<MAnswer<bool>> setRole(String org, String user, TeamRole role);
  Future<MAnswer<bool>> remove(String org, String user);
  Future<MAnswer<bool>> leave(String org);
  Future<MAnswer<({bool paused, List<Licence> licences})>> licences(String org);
  Future<MAnswer<({bool paused, List<Licence> licences})>> saveLicence(
    String org,
    String licence,
    String number,
    DateTime? validUntil,
  );
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

({bool paused, List<Licence> licences})? _licences(Object? raw) =>
    raw is Map ? (paused: raw['paused'] == true, licences: Licence.list(raw['licences'])) : null;

class SupabasePartnersService implements PartnersService {
  SupabasePartnersService(this.client);
  final SupabaseClient client;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(const Duration(seconds: 12));
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      final missing = e.code == 'PGRST202' || e.code == '42883';
      return MAnswer.no(missing ? 'off' : e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<List<Org>>> orgs() => _call('my_orgs', null, (raw) => raw is List ? Org.list(raw) : null);

  @override
  Future<MAnswer<OrgHome>> home(String org) => _call('org_home', {'p_org': org}, OrgHome.from);

  @override
  Future<MAnswer<Team>> team(String org) => _call('org_team', {'p_org': org}, Team.from);

  @override
  Future<MAnswer<({String code, DateTime expires})>> invite(String org, String phone, String name, TeamRole role) =>
      _call('org_invite', {'p_org': org, 'p_phone': phone, 'p_name': name, 'p_role': role.name}, (raw) {
        if (raw is! Map || raw['code'] is! String) return null;
        return (
          code: raw['code'] as String,
          expires: DateTime.tryParse('${raw['expires_at']}') ?? clock.now().add(const Duration(days: 7)),
        );
      });

  @override
  Future<MAnswer<bool>> cancelInvite(String invite) => _call('org_cancel_invite', {'p_invite': invite}, (_) => true);

  @override
  Future<MAnswer<Org>> join(String code) => _call('org_join', {'p_code': code}, (raw) {
    if (raw is! Map) return null;
    return Org.from({...raw, 'paused': false});
  });

  @override
  Future<MAnswer<bool>> setRole(String org, String user, TeamRole role) =>
      _call('org_set_role', {'p_org': org, 'p_user': user, 'p_role': role.name}, (_) => true);

  @override
  Future<MAnswer<bool>> remove(String org, String user) =>
      _call('org_remove', {'p_org': org, 'p_user': user}, (_) => true);

  @override
  Future<MAnswer<bool>> leave(String org) => _call('org_leave', {'p_org': org}, (_) => true);

  @override
  Future<MAnswer<({bool paused, List<Licence> licences})>> licences(String org) =>
      _call('org_licences', {'p_org': org}, _licences);

  @override
  Future<MAnswer<({bool paused, List<Licence> licences})>> saveLicence(
    String org,
    String licence,
    String number,
    DateTime? validUntil,
  ) => _call('save_org_licence', {
    'p_org': org,
    'p_licence': licence,
    'p_number': number,
    'p_valid_until': validUntil == null ? null : _day(validUntil),
  }, _licences);
}

/// The licences each kind keeps, and whether one lapsing pauses new orders (the server's list).
const orgLicenceKinds = <ProKind, List<(String, bool)>>{
  ProKind.pharmacy: [
    ('drug_licence_20', true),
    ('drug_licence_21', true),
    ('pharmacist_registration', true),
    ('gstin', false),
  ],
  ProKind.lab: [('lab_licence', true), ('nabl', false)],
  ProKind.imaging: [('pcpndt', false), ('aerb', false)],
  ProKind.homecare: [('establishment_registration', true)],
  ProKind.ambulance: [('vehicle_registration', true)],
  ProKind.bloodbank: [('blood_centre_licence', true)],
  ProKind.equipment: [('shop_registration', true)],
  ProKind.optician: [('shop_registration', true), ('optometrist_registration', false)],
  ProKind.hospital: [('hospital_registration', true)],
};

/// The roles each kind has (the server's `private.org_roles`).
const orgRoles = <ProKind, List<TeamRole>>{
  ProKind.pharmacy: [TeamRole.owner, TeamRole.pharmacist, TeamRole.counter, TeamRole.delivery],
  ProKind.lab: [TeamRole.owner, TeamRole.pathologist, TeamRole.technician, TeamRole.collector, TeamRole.counter],
  ProKind.imaging: [TeamRole.owner, TeamRole.radiologist, TeamRole.technician, TeamRole.counter],
  ProKind.homecare: [TeamRole.owner, TeamRole.nurse, TeamRole.counter],
  ProKind.ambulance: [TeamRole.owner, TeamRole.driver, TeamRole.nurse, TeamRole.counter],
  ProKind.bloodbank: [TeamRole.owner, TeamRole.technician, TeamRole.counter],
  ProKind.equipment: [TeamRole.owner, TeamRole.counter, TeamRole.delivery],
  ProKind.optician: [TeamRole.owner, TeamRole.counter, TeamRole.delivery],
  ProKind.hospital: [
    TeamRole.owner,
    TeamRole.admin,
    TeamRole.doctor,
    TeamRole.nurse,
    TeamRole.reception,
    TeamRole.lab,
    TeamRole.radiology,
    TeamRole.pharmacy,
    TeamRole.billing,
    TeamRole.insurance,
    TeamRole.ot,
    TeamRole.er,
  ],
};

LicenceState licenceStateFor(DateTime? until, DateTime today) {
  if (until == null) return LicenceState.noDate;
  final d = DateTime(
    until.year,
    until.month,
    until.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (d < 0) return LicenceState.lapsed;
  if (d <= 7) return LicenceState.due7;
  if (d <= 30) return LicenceState.due30;
  if (d <= 90) return LicenceState.due90;
  return LicenceState.ok;
}

class _MemOrg {
  _MemOrg(this.id, this.kind, this.name, this.city, this.ownerName);
  final String id;
  final ProKind kind;
  final String name;
  final String? city;
  final String ownerName;
  final members = <(String user, String name, TeamRole role)>[];
  final invites = <TeamInvite>[];
  final licences = <String, (String? number, DateTime? until)>{};
}

/// The server's own rules in memory, for the atlas, the screen tests and the journeys (PN-01 … PN-10's words).
class MemoryPartnersService implements PartnersService {
  MemoryPartnersService({this.me = 'me', this.myPhone = '9876512345', this.offline = false});

  /// A pharmacy run by Rakesh with its licences, and a lab, as the boards draw them.
  factory MemoryPartnersService.sample({String me = 'me'}) {
    final s = MemoryPartnersService(me: me);
    final today = clock.now();
    final shree = _MemOrg('o-shree', ProKind.pharmacy, 'Shree Medical', 'Ahmedabad', 'Rakesh Patel')
      ..members.addAll([
        (me, 'Rakesh Patel', TeamRole.owner),
        ('u-nisha', 'Nisha Shah', TeamRole.pharmacist),
        ('u-suresh', 'Suresh Kumar', TeamRole.delivery),
      ])
      ..invites.add(
        TeamInvite(
          id: 'i-mona',
          name: 'Mona Desai',
          role: TeamRole.counter,
          phone: '+91 98••• ••410',
          code: 'KM7Q2H3P',
          expires: today.add(const Duration(days: 6)),
        ),
      )
      ..licences.addAll({
        'drug_licence_20': ('GJ-AHD-20B-1182', today.add(const Duration(days: 420))),
        'drug_licence_21': ('GJ-AHD-21B-1182', today.add(const Duration(days: 24))),
        'pharmacist_registration': ('GPC 44102', today.add(const Duration(days: 800))),
        'gstin': ('24ABCDE1234F1Z5', null),
      });
    final path = _MemOrg('o-path', ProKind.lab, 'Pathcare Labs', 'Ahmedabad', 'Anita Joshi')
      ..members.addAll([
        ('u-anita', 'Anita Joshi', TeamRole.owner),
        ('u-ravi', 'Ravi Mehta', TeamRole.collector),
        (me, 'Rakesh Patel', TeamRole.pathologist),
      ])
      ..licences.addAll({
        'lab_licence': ('CE-GJ-1192', today.add(const Duration(days: 300))),
        'nabl': ('MC-4411', today.add(const Duration(days: 75))),
      });
    s._orgs.addAll([shree, path]);
    return s;
  }

  String me;
  String myPhone;
  bool offline;
  final _orgs = <_MemOrg>[];
  final calls = <String>[];
  int _n = 0;

  _MemOrg? _org(String id) => _orgs.where((o) => o.id == id).firstOrNull;

  TeamRole? _role(_MemOrg o) => o.members.where((m) => m.$1 == me).map((m) => m.$3).firstOrNull;

  bool _paused(_MemOrg o) {
    final today = clock.now();
    for (final (key, required) in orgLicenceKinds[o.kind] ?? const <(String, bool)>[]) {
      final l = o.licences[key];
      if (required && l != null && licenceStateFor(l.$2, today) == LicenceState.lapsed) return true;
    }
    return false;
  }

  List<Licence> _list(_MemOrg o) {
    final today = clock.now();
    final out = <Licence>[];
    for (final (key, required) in orgLicenceKinds[o.kind] ?? const <(String, bool)>[]) {
      final l = o.licences[key];
      final until = l?.$2;
      out.add(
        Licence(
          key: key,
          required: required,
          number: l?.$1,
          validUntil: until,
          daysLeft: until == null
              ? null
              : DateTime(
                  until.year,
                  until.month,
                  until.day,
                ).difference(DateTime(today.year, today.month, today.day)).inDays,
          state: l?.$1 == null ? LicenceState.missing : licenceStateFor(until, today),
        ),
      );
    }
    out.sort((a, b) => (b.required ? 1 : 0) - (a.required ? 1 : 0));
    return out;
  }

  Org _out(_MemOrg o) => Org(id: o.id, kind: o.kind, name: o.name, city: o.city, role: _role(o)!, paused: _paused(o));

  Future<MAnswer<T>> _do<T>(String what, MAnswer<T> Function() f) async {
    calls.add(what);
    await Future<void>.delayed(Duration.zero);
    if (offline) return const MAnswer.no('failed');
    return f();
  }

  MAnswer<T>? _in<T>(_MemOrg? o) => o == null || _role(o) == null ? const MAnswer.no('not_in_org') : null;

  @override
  Future<MAnswer<List<Org>>> orgs() => _do('orgs', () {
    final mine = [
      for (final o in _orgs)
        if (_role(o) != null) _out(o),
    ]..sort((a, b) => (a.role == TeamRole.owner ? 0 : 1) - (b.role == TeamRole.owner ? 0 : 1));
    return MAnswer.ok(mine);
  });

  @override
  Future<MAnswer<OrgHome>> home(String org) => _do('home', () {
    final o = _org(org);
    final no = _in<OrgHome>(o);
    if (no != null) return no;
    final r = _role(o!)!;
    return MAnswer.ok(
      OrgHome(
        org: _out(o),
        role: r,
        me: o.members.firstWhere((m) => m.$1 == me).$2,
        paused: _paused(o),
        team: o.members.length,
        licences: r.seesLicences ? _list(o).where((l) => l.state.needsYou).toList() : null,
      ),
    );
  });

  @override
  Future<MAnswer<Team>> team(String org) => _do('team', () {
    final o = _org(org);
    final no = _in<Team>(o);
    if (no != null) return no;
    final r = _role(o!)!;
    final owner = r == TeamRole.owner;
    final now = clock.now();
    return MAnswer.ok(
      Team(
        role: r,
        roles: orgRoles[o.kind] ?? const [],
        members: [
          for (final m in o.members)
            TeamMember(user: owner || m.$1 == me ? m.$1 : null, name: m.$2, role: m.$3, me: m.$1 == me),
        ],
        invites: owner ? o.invites.where((i) => i.expires == null || i.expires!.isAfter(now)).toList() : null,
      ),
    );
  });

  @override
  Future<MAnswer<({String code, DateTime expires})>> invite(String org, String phone, String name, TeamRole role) =>
      _do('invite', () {
        final o = _org(org);
        final no = _in<({String code, DateTime expires})>(o);
        if (no != null) return no;
        if (_role(o!) != TeamRole.owner) return const MAnswer.no('owner_only');
        final digits = mobileDigits(phone);
        if (digits == null) return const MAnswer.no('phone_invalid');
        if (name.trim().isEmpty) return const MAnswer.no('name_needed');
        if (role == TeamRole.owner || !(orgRoles[o.kind] ?? const []).contains(role)) {
          return const MAnswer.no('role_unknown');
        }
        if (digits == myPhone) return const MAnswer.no('already_in_team');
        _n++;
        final masked = '+91 ${digits.substring(0, 2)}••• ••${digits.substring(7)}';
        o.invites.removeWhere((i) => i.phone == masked);
        final code = 'KM7Q${(2 + _n % 7)}H${3 + _n % 6}P';
        final expires = clock.now().add(const Duration(days: 7));
        o.invites.insert(
          0,
          TeamInvite(id: 'i-$_n', name: name.trim(), role: role, phone: masked, code: code, expires: expires),
        );
        return MAnswer.ok((code: code, expires: expires));
      });

  @override
  Future<MAnswer<bool>> cancelInvite(String invite) => _do('cancel', () {
    for (final o in _orgs) {
      if (o.invites.any((i) => i.id == invite)) {
        if (_role(o) != TeamRole.owner) return const MAnswer.no('owner_only');
        o.invites.removeWhere((i) => i.id == invite);
        return const MAnswer.ok(true);
      }
    }
    return const MAnswer.no('not_found');
  });

  /// Codes made for this phone's number, waiting to be used (a stand-in for the invite the owner sent).
  final waiting = <String, (String org, String name, TeamRole role)>{};

  @override
  Future<MAnswer<Org>> join(String code) => _do('join', () {
    final c = teamCode(code);
    if (c == null) return const MAnswer.no('code_wrong');
    final w = waiting[c];
    if (w == null) return const MAnswer.no('code_wrong');
    final o = _org(w.$1);
    if (o == null) return const MAnswer.no('code_wrong');
    if (_role(o) != null) return const MAnswer.no('already_in_team');
    o.members.add((me, w.$2, w.$3));
    waiting.remove(c);
    return MAnswer.ok(_out(o));
  });

  @override
  Future<MAnswer<bool>> setRole(String org, String user, TeamRole role) => _do('role', () {
    final o = _org(org);
    if (o == null || _role(o) != TeamRole.owner) return const MAnswer.no('owner_only');
    if (user == me) return const MAnswer.no('owner_stays');
    if (role == TeamRole.owner || !(orgRoles[o.kind] ?? const []).contains(role)) {
      return const MAnswer.no('role_unknown');
    }
    final i = o.members.indexWhere((m) => m.$1 == user);
    if (i < 0) return const MAnswer.no('not_found');
    o.members[i] = (user, o.members[i].$2, role);
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> remove(String org, String user) => _do('remove', () {
    final o = _org(org);
    if (o == null || _role(o) != TeamRole.owner) return const MAnswer.no('owner_only');
    if (user == me) return const MAnswer.no('owner_stays');
    final before = o.members.length;
    o.members.removeWhere((m) => m.$1 == user);
    return before == o.members.length ? const MAnswer.no('not_found') : const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<bool>> leave(String org) => _do('leave', () {
    final o = _org(org);
    if (o == null || _role(o) == null) return const MAnswer.no('not_in_org');
    if (_role(o) == TeamRole.owner) return const MAnswer.no('owner_stays');
    o.members.removeWhere((m) => m.$1 == me);
    return const MAnswer.ok(true);
  });

  @override
  Future<MAnswer<({bool paused, List<Licence> licences})>> licences(String org) => _do('licences', () {
    final o = _org(org);
    final no = _in<({bool paused, List<Licence> licences})>(o);
    if (no != null) return no;
    if (!_role(o!)!.seesLicences) return const MAnswer.no('not_your_part');
    return MAnswer.ok((paused: _paused(o), licences: _list(o)));
  });

  @override
  Future<MAnswer<({bool paused, List<Licence> licences})>> saveLicence(
    String org,
    String licence,
    String number,
    DateTime? validUntil,
  ) => _do('save_licence', () {
    final o = _org(org);
    if (o == null || _role(o) != TeamRole.owner) return const MAnswer.no('owner_only');
    if (!(orgLicenceKinds[o.kind] ?? const []).any((l) => l.$1 == licence)) {
      return const MAnswer.no('licence_unknown');
    }
    final n = number.trim();
    if (!RegExp(r'^[A-Za-z0-9/ .-]{3,40}$').hasMatch(n)) return const MAnswer.no('number_invalid');
    final today = clock.now();
    if (validUntil != null &&
        (validUntil.isBefore(today.subtract(const Duration(days: 3650))) ||
            validUntil.isAfter(today.add(const Duration(days: 36500))))) {
      return const MAnswer.no('date_invalid');
    }
    o.licences[licence] = (n, validUntil);
    return MAnswer.ok((paused: _paused(o), licences: _list(o)));
  });

  /// A stand-in for an approval: an organisation for [kind] with this person as owner (PN-01).
  Org approve(ProKind kind, String name, {String? city, String? id}) {
    _n++;
    final o = _MemOrg(id ?? 'o-$_n', kind, name, city, 'You')..members.add((me, 'You', TeamRole.owner));
    _orgs.add(o);
    return _out(o);
  }
}

final partnersServiceProvider = Provider<PartnersService>((ref) => SupabasePartnersService(ref.read(supabaseProvider)));
