// The network kept in memory, with the server's own rules: the atlas's sample world, the screen tests and the journeys
// use it, so the drawn screens and the real ones are the same code. Nothing here reaches anyone.

import 'package:clock/clock.dart';

import 'network.dart';

class _Thread {
  _Thread(
    this.id, {
    required this.group,
    this.title,
    this.scope,
    this.forKinds = const ['doctor'],
    this.makers = const {},
  });
  final String id;
  final bool group;
  final String? title;
  final String? scope;
  final List<String> forKinds;
  final Set<String> makers;
  final members = <String>{};
  final left = <String, DateTime>{};
  final read = <String, DateTime>{};
  final messages = <({String id, String from, String body, DateTime at, bool hidden})>[];
}

class MemoryNetworkService implements NetworkService {
  MemoryNetworkService({
    required this.me,
    List<NetPerson> people = const [],
    this.patientNames = const {},
    this.offline = false,
    this.notInNetwork = false,
  }) : _people = {for (final p in people) p.id: p};

  /// Who's signed in: a member's id (Pro) or a patient's.
  String me;
  final Map<String, NetPerson> _people;

  /// The sender's own patients, by visit, for the refer screen and the name check.
  final Map<String, String> patientNames;

  /// Can't reach ApneDoctors.
  bool offline;

  /// Signed in, but not verified (or a patient on the Pro side).
  final bool notInNetwork;

  final _threads = <String, _Thread>{};
  final _referrals = <String, Referral>{};
  final gone = <String>{};
  var _n = 0;

  String _id(String p) => '$p-${++_n}';
  DateTime get _now => clock.now();

  NetAnswer<T>? _guard<T>() {
    if (offline) return const NetAnswer.no('failed');
    if (notInNetwork) return const NetAnswer.no('not_in_network');
    return null;
  }

  bool _in(String id) => _people.containsKey(id) && !gone.contains(id);

  // ---- people -------------------------------------------------------------------------------------------------------

  void join(NetPerson p) => _people[p.id] = p;

  @override
  Future<NetAnswer<List<NetPerson>>> people({String? q, String? kind}) async {
    if (_guard<List<NetPerson>>() case final no?) return no;
    final words = q?.trim().toLowerCase() ?? '';
    final found = [
      for (final p in _people.values)
        if (p.id != me && _in(p.id) && (kind == null || p.kind == kind))
          if (words.isEmpty || [p.name, ?p.title, ?p.place, ?p.city].join(' ').toLowerCase().contains(words)) p,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return NetAnswer.ok(found);
  }

  // ---- threads ------------------------------------------------------------------------------------------------------

  NetThread _json(_Thread t) {
    final otherId = t.group ? null : t.members.firstWhere((m) => m != me, orElse: () => '');
    final other = otherId != null && _in(otherId) ? _people[otherId] : null;
    final myLeft = t.left[me];
    final seen = [
      for (final m in t.messages)
        if (myLeft == null || !m.at.isAfter(myLeft)) m,
    ];
    final last = seen.lastOrNull;
    final readAt = t.read[me];
    return NetThread(
      id: t.id,
      group: t.group,
      title: t.group ? t.title! : (other?.name ?? _people[otherId]?.name ?? NetWords.someoneWhoLeft),
      scope: t.scope,
      forKinds: t.forKinds,
      other: other,
      maker: t.makers.contains(me),
      left: myLeft != null,
      readOnly: myLeft != null || (!t.group && other == null),
      members: t.members.where((m) => !t.left.containsKey(m)).length,
      lastBody: last == null || last.hidden ? null : last.body,
      lastAt: last?.at,
      lastMine: last?.from == me,
      unread: seen.where((m) => m.from != me && (readAt == null || m.at.isAfter(readAt))).length,
    );
  }

  @override
  Future<NetAnswer<List<NetThread>>> threads() async {
    if (_guard<List<NetThread>>() case final no?) return no;
    final mine = [
      for (final t in _threads.values)
        if (t.members.contains(me)) _json(t),
    ]..sort((a, b) => (b.lastAt ?? DateTime(2000)).compareTo(a.lastAt ?? DateTime(2000)));
    return NetAnswer.ok(mine);
  }

  @override
  Future<NetAnswer<NetThread>> openPair(String other) async {
    if (_guard<NetThread>() case final no?) return no;
    if (other == me || !_in(other)) return const NetAnswer.no('not_in_network');
    final key = ([me, other]..sort()).join(':');
    final t = _threads.putIfAbsent(key, () => _Thread(key, group: false)..members.addAll([me, other]));
    return NetAnswer.ok(_json(t));
  }

  _Thread? _mine(String id) {
    final t = _threads[id];
    return t != null && t.members.contains(me) ? t : null;
  }

  @override
  Future<NetAnswer<NetConversation>> read(String thread) async {
    if (_guard<NetConversation>() case final no?) return no;
    final t = _mine(thread);
    if (t == null) return const NetAnswer.no('thread_not_open');
    if (!t.left.containsKey(me)) t.read[me] = _now;
    final myLeft = t.left[me];
    final otherId = t.group ? null : t.members.firstWhere((m) => m != me, orElse: () => '');
    return NetAnswer.ok(
      NetConversation(
        thread: _json(t),
        seenAt: otherId == null ? null : t.read[otherId],
        messages: [
          for (final m in t.messages)
            if (myLeft == null || !m.at.isAfter(myLeft))
              NetMessage(
                id: m.id,
                mine: m.from == me,
                from: m.from == me ? null : _people[m.from]?.shown,
                body: m.hidden ? null : m.body,
                hidden: m.hidden,
                at: m.at,
              ),
        ],
      ),
    );
  }

  /// A group as the server would hold it (the sample world, the journeys); its id.
  String group(
    String id,
    String title, {
    required String scope,
    required List<String> forKinds,
    required List<String> members,
  }) {
    final t = _Thread(id, group: true, title: title, scope: scope, forKinds: forKinds, makers: {me})
      ..members.addAll([me, ...members]);
    _threads[id] = t;
    return id;
  }

  /// A message from someone else arriving (the sample world, the journeys).
  void arrive(String thread, String from, String body, {DateTime? at}) =>
      _threads[thread]?.messages.add((id: _id('m'), from: from, body: body, at: at ?? _now, hidden: false));

  @override
  Future<NetAnswer<String>> send(String thread, String body) async {
    if (_guard<String>() case final no?) return no;
    final t = _mine(thread);
    if (t == null) return const NetAnswer.no('thread_not_open');
    final json = _json(t);
    if (json.readOnly) return const NetAnswer.no('read_only');
    final words = body.trim();
    if (words.isEmpty || words.length > 2000) return const NetAnswer.no('message_invalid');
    if (looksLikePatient(words, now: _now) case final what?) return NetAnswer.no('looks_like_patient', what);
    for (final n in patientNames.values) {
      if (n.contains(' ') &&
          RegExp('(^|[^A-Za-z])${RegExp.escape(n)}(\$|[^A-Za-z])', caseSensitive: false).hasMatch(words)) {
        return const NetAnswer.no('looks_like_patient', 'name');
      }
    }
    final id = _id('m');
    t.messages.add((id: id, from: me, body: words, at: _now, hidden: false));
    t.read[me] = _now;
    return NetAnswer.ok(id);
  }

  @override
  Future<NetAnswer<bool>> hide(String message) async {
    if (_guard<bool>() case final no?) return no;
    for (final t in _threads.values) {
      final i = t.messages.indexWhere((m) => m.id == message);
      if (i < 0) continue;
      final m = t.messages[i];
      if (m.from != me) return const NetAnswer.no('message_not_yours');
      t.messages[i] = (id: m.id, from: m.from, body: m.body, at: m.at, hidden: true);
      return const NetAnswer.ok(true);
    }
    return const NetAnswer.no('message_not_yours');
  }

  // ---- groups -------------------------------------------------------------------------------------------------------

  @override
  Future<NetAnswer<NetThread>> makeGroup(String title, String scope, List<String> forKinds) async {
    if (_guard<NetThread>() case final no?) return no;
    final name = title.trim();
    if (name.length < 2 || name.length > 60 || forKinds.isEmpty) return const NetAnswer.no('group_invalid');
    if (!forKinds.contains(_people[me]?.kind)) return const NetAnswer.no('not_for_this_group');
    final t = _Thread(_id('g'), group: true, title: name, scope: scope, forKinds: forKinds, makers: {me})
      ..members.add(me);
    _threads[t.id] = t;
    return NetAnswer.ok(_json(t));
  }

  @override
  Future<NetAnswer<List<NetMember>>> members(String thread) async {
    if (_guard<List<NetMember>>() case final no?) return no;
    final t = _mine(thread);
    if (t == null || !t.group) return const NetAnswer.no('thread_not_open');
    final list = [
      for (final m in t.members)
        if (!t.left.containsKey(m) && _people[m] != null)
          NetMember(_people[m]!, maker: t.makers.contains(m), me: m == me),
    ]..sort((a, b) => a.maker != b.maker ? (a.maker ? -1 : 1) : a.person.name.compareTo(b.person.name));
    return NetAnswer.ok(list);
  }

  @override
  Future<NetAnswer<bool>> addToGroup(String thread, String person) async {
    if (_guard<bool>() case final no?) return no;
    final t = _mine(thread);
    if (t == null || !t.group || !t.makers.contains(me) || t.left.containsKey(me)) {
      return const NetAnswer.no('not_a_maker');
    }
    final p = _people[person];
    if (p == null || !_in(person)) return const NetAnswer.no('not_in_network');
    if (!t.forKinds.contains(p.kind)) return const NetAnswer.no('not_for_this_group');
    t.members.add(person);
    t.left.remove(person);
    return const NetAnswer.ok(true);
  }

  @override
  Future<NetAnswer<bool>> removeFromGroup(String thread, String person) async {
    if (_guard<bool>() case final no?) return no;
    final t = _mine(thread);
    if (t == null || !t.group || !t.makers.contains(me)) return const NetAnswer.no('not_a_maker');
    t.left[person] = _now;
    return const NetAnswer.ok(true);
  }

  @override
  Future<NetAnswer<bool>> leaveGroup(String thread) async {
    if (_guard<bool>() case final no?) return no;
    final t = _mine(thread);
    if (t == null) return const NetAnswer.no('thread_not_open');
    t.left[me] = _now;
    return const NetAnswer.ok(true);
  }

  // ---- referrals ----------------------------------------------------------------------------------------------------

  RefDoctor _doc(String id) {
    final p = _people[id];
    return RefDoctor(
      id: id,
      name: p?.name ?? '',
      title: p?.title,
      council: p?.council,
      registration: p?.registration,
      place: p?.place,
    );
  }

  /// Adds a referral as the server would hold it (the sample world, the journeys).
  void hold(Referral r) => _referrals[r.id] = r;

  Referral _with(
    Referral r, {
    RefStatus? status,
    List<DateTime>? times,
    String? decline,
    String? booked,
    String? letter,
  }) {
    final s = status ?? r.status;
    final shown = !(s == RefStatus.waitingPatient || s == RefStatus.notNow);
    return Referral(
      id: r.id,
      status: s,
      why: r.why,
      from: r.from,
      to: r.to,
      patientName: r.patientName,
      patientAge: r.patientAge,
      forSelf: r.forSelf,
      share: r.share,
      urgent: r.urgent,
      times: times ?? r.times,
      declineReason: decline ?? r.declineReason,
      bookedVisitId: booked ?? r.bookedVisitId,
      letter: letter ?? r.letter,
      createdAt: r.createdAt,
      expiresAt: r.expiresAt,
      caseShown: shown,
      caseReason: shown && r.share.contains(RefShare.reason) ? r.caseReason : null,
      casePlan: shown && r.share.contains(RefShare.plan) ? r.casePlan : const [],
      caseCard: shown && r.share.contains(RefShare.card) ? r.caseCard : null,
    );
  }

  /// The patient's view never carries the case.
  Referral _forPatient(Referral r) => Referral(
    id: r.id,
    status: r.status,
    why: r.why,
    from: r.from,
    to: r.to,
    patientName: r.patientName,
    patientAge: r.patientAge,
    forSelf: r.forSelf,
    share: r.share,
    urgent: r.urgent,
    times: r.times,
    declineReason: r.declineReason,
    bookedVisitId: r.bookedVisitId,
    letter: r.status == RefStatus.letter ? r.letter : null,
    createdAt: r.createdAt,
    expiresAt: r.expiresAt,
  );

  @override
  Future<NetAnswer<Referral>> refer({
    required String visitId,
    required String toDoctor,
    required String why,
    required Set<RefShare> share,
    bool urgent = false,
  }) async {
    if (_guard<Referral>() case final no?) return no;
    final name = patientNames[visitId];
    if (name == null) return const NetAnswer.no('not_your_patient');
    // like the server, a referral names the doctor's own id, never their account (NET-16)
    final to = _people.values.where((p) => p.doctorId == toDoctor).firstOrNull;
    if (to?.id == me) return const NetAnswer.no('self_referral');
    if (to == null || !_in(to.id) || !to.doctor) return const NetAnswer.no('doctor_unavailable');
    if (why.trim().length < 2) return const NetAnswer.no('referral_invalid');
    if (_referrals.values.any(
      (r) =>
          r.to.id == to.id &&
          r.patientName == name &&
          r.status.open &&
          r.status != RefStatus.letter &&
          r.status != RefStatus.seen,
    )) {
      return const NetAnswer.no('already_referred');
    }
    final r = Referral(
      id: _id('r'),
      status: RefStatus.waitingPatient,
      why: why.trim(),
      from: _doc(me),
      to: _doc(to.id),
      patientName: name,
      share: share,
      urgent: urgent,
      createdAt: _now,
      expiresAt: _now.add(const Duration(days: 7)),
      caseReason: 'Sore throat for 3 days',
    );
    _referrals[r.id] = r;
    return NetAnswer.ok(_with(r));
  }

  @override
  Future<NetAnswer<({List<Referral> out, List<Referral> incoming})>> proReferrals() async {
    if (_guard<({List<Referral> out, List<Referral> incoming})>() case final no?) return no;
    final all = _referrals.values.toList()..sort((a, b) => (b.createdAt ?? _now).compareTo(a.createdAt ?? _now));
    return NetAnswer.ok((
      out: [
        for (final r in all)
          if (r.from.id == me) _forPatient(r),
      ],
      incoming: [
        for (final r in all)
          if (r.to.id == me && r.status != RefStatus.waitingPatient && r.status != RefStatus.notNow) _with(r),
      ],
    ));
  }

  NetAnswer<Referral> _move(String id, bool Function(Referral r) may, Referral Function(Referral r) to) {
    final r = _referrals[id];
    if (r == null || !may(r)) return const NetAnswer.no('referral_not_open');
    final next = to(r);
    _referrals[id] = next;
    return NetAnswer.ok(next);
  }

  @override
  Future<NetAnswer<Referral>> accept(String id, List<DateTime> times) async {
    if (_guard<Referral>() case final no?) return no;
    final now = _now;
    if (times.isEmpty ||
        times.length > 3 ||
        times.any((t) => !t.isAfter(now) || t.isAfter(now.add(const Duration(days: 14))))) {
      return const NetAnswer.no('times_invalid');
    }
    return _move(
      id,
      (r) => r.to.id == me && r.status == RefStatus.waitingDoctor,
      (r) => _with(r, status: RefStatus.accepted, times: [...times]..sort()),
    );
  }

  @override
  Future<NetAnswer<Referral>> decline(String id, String reason) async {
    if (_guard<Referral>() case final no?) return no;
    if (reason.trim().length < 2) return const NetAnswer.no('reason_needed');
    return _move(
      id,
      (r) => r.to.id == me && r.status == RefStatus.waitingDoctor,
      (r) => _with(r, status: RefStatus.declined, decline: reason.trim()),
    );
  }

  @override
  Future<NetAnswer<Referral>> withdraw(String id) async {
    if (_guard<Referral>() case final no?) return no;
    return _move(
      id,
      (r) => r.from.id == me && (r.status == RefStatus.waitingPatient || r.status == RefStatus.waitingDoctor),
      (r) => _with(r, status: RefStatus.withdrawn),
    );
  }

  @override
  Future<NetAnswer<Referral>> letter(String id, String letter) async {
    if (_guard<Referral>() case final no?) return no;
    if (letter.trim().length < 2) return const NetAnswer.no('letter_invalid');
    return _move(
      id,
      (r) => r.to.id == me && r.status == RefStatus.seen,
      (r) => _with(r, status: RefStatus.letter, letter: letter.trim()),
    );
  }

  /// The booked token marked seen (the journeys).
  void seenAt(String id) {
    final r = _referrals[id];
    if (r != null && r.status == RefStatus.booked) _referrals[id] = _with(r, status: RefStatus.seen);
  }

  /// Teens whose parent's okay is missing (NET-09).
  bool parentNeeded = false;

  @override
  Future<NetAnswer<List<Referral>>> mine() async {
    if (offline) return const NetAnswer.no('failed');
    final all = _referrals.values.toList()..sort((a, b) => (b.createdAt ?? _now).compareTo(a.createdAt ?? _now));
    return NetAnswer.ok([for (final r in all) _forPatient(r)]);
  }

  @override
  Future<NetAnswer<Referral>> answer(String id, {required bool yes}) async {
    if (offline) return const NetAnswer.no('failed');
    final r = _referrals[id];
    if (r == null || r.status != RefStatus.waitingPatient) return const NetAnswer.no('referral_not_open');
    if (yes && parentNeeded) return const NetAnswer.no('parent_needed');
    if (yes && !_in(r.to.id) && _people.containsKey(r.to.id)) return const NetAnswer.no('doctor_unavailable');
    final next = _with(r, status: yes ? RefStatus.waitingDoctor : RefStatus.notNow);
    _referrals[id] = next;
    return NetAnswer.ok(_forPatient(next));
  }

  @override
  Future<NetAnswer<Referral>> booked(String id, String visitId) async {
    if (offline) return const NetAnswer.no('failed');
    final r = _referrals[id];
    if (r == null || r.status != RefStatus.accepted) return const NetAnswer.no('referral_not_open');
    final next = _with(r, status: RefStatus.booked, booked: visitId);
    _referrals[id] = next;
    return NetAnswer.ok(_forPatient(next));
  }
}

// ---- the sample world -------------------------------------------------------------------------------------------------

abstract final class NetSample {
  /// The conversation between Dr Mehta and Dr Iyer.
  static const pairWithBela = 'd-anjali:d-bela';
  static const groupId = 'g-ahmedabad';
  static const groupTitle = 'General medicine, Ahmedabad';

  static const anjali = NetPerson(
    id: 'd-anjali',
    doctorId: 'd-anjali',
    kind: 'doctor',
    name: 'Anjali Mehta',
    title: 'General physician',
    council: 'Gujarat Medical Council',
    registration: 'G-24518',
    place: 'Mehta Clinic',
    city: 'Ahmedabad',
    referrals: true,
  );
  static const bela = NetPerson(
    id: 'd-bela',
    doctorId: 'd-bela',
    kind: 'doctor',
    name: 'Bela Iyer',
    title: 'ENT surgeon',
    council: 'Gujarat Medical Council',
    registration: 'G-31907',
    place: 'Iyer ENT Clinic',
    city: 'Ahmedabad',
    referrals: true,
  );
  static const kiran = NetPerson(
    id: 'd-kiran',
    doctorId: 'd-kiran',
    kind: 'doctor',
    name: 'Kiran Desai',
    title: 'Dermatologist',
    council: 'Gujarat Medical Council',
    registration: 'G-28844',
    place: 'Desai Skin Clinic',
    city: 'Ahmedabad',
    referrals: true,
  );
  static const shree = NetPerson(
    id: 'p-shree',
    kind: 'pharmacy',
    name: 'Shree Medicals',
    registration: 'GJ-20-123',
    city: 'Ahmedabad',
  );
  static const apex = NetPerson(
    id: 'l-apex',
    kind: 'lab',
    name: 'Apex Diagnostics',
    registration: 'NABL MC-4410',
    city: 'Ahmedabad',
  );

  static RefDoctor _ref(NetPerson p) => RefDoctor(
    id: p.id,
    name: p.name,
    title: p.title,
    council: p.council,
    registration: p.registration,
    place: p.place,
  );

  /// Dr Anjali Mehta's network: Bela and Kiran, a pharmacy and a lab; a conversation with Bela, a group, a referral
  /// out and one in.
  static MemoryNetworkService pro({
    bool empty = false,
    bool offline = false,
    bool gone = false,
    Map<String, String> patientNames = const {'v-meera': 'Meera Shah', 'v-ravi': 'Ravi Kumar'},
  }) {
    final at = clock.now();
    final s = MemoryNetworkService(
      me: anjali.id,
      people: empty ? const [anjali] : const [anjali, bela, kiran, shree, apex],
      patientNames: patientNames,
      offline: offline,
    );
    if (empty) return s;
    s.openPair(bela.id);
    final pair = ([anjali.id, bela.id]..sort()).join(':');
    s.arrive(pair, anjali.id, 'Are you seeing ENT referrals this week?', at: at.subtract(const Duration(hours: 3)));
    s.arrive(
      pair,
      bela.id,
      'Yes, Tuesday and Thursday mornings. Send them through ApneDoctors.',
      at: at.subtract(const Duration(hours: 2, minutes: 40)),
    );
    s.group(groupId, groupTitle, scope: 'city', forKinds: const ['doctor'], members: [kiran.id]);
    s.arrive(
      groupId,
      kiran.id,
      'Anyone seeing more viral fevers this week? Clinic is full every evening.',
      at: at.subtract(const Duration(hours: 1)),
    );
    if (gone) s.gone.add(bela.id);
    s.hold(
      Referral(
        id: 'r-in',
        status: RefStatus.waitingDoctor,
        why: 'A rash on both arms for a month that hasn’t settled with what I gave. Please see him.',
        from: _ref(kiran),
        to: _ref(anjali),
        patientName: 'Rohan Patel',
        patientAge: 34,
        share: const {RefShare.reason},
        createdAt: at.subtract(const Duration(hours: 5)),
        expiresAt: at.add(const Duration(days: 6)),
        caseShown: true,
        caseReason: 'Itchy rash on both arms, worse at night',
      ),
    );
    s.hold(
      Referral(
        id: 'r-out',
        status: RefStatus.waitingDoctor,
        why: 'Ear pain for two weeks; please see her.',
        from: _ref(anjali),
        to: _ref(bela),
        patientName: 'Meera Shah',
        patientAge: 29,
        share: const {RefShare.reason, RefShare.plan},
        createdAt: at.subtract(const Duration(days: 1)),
        expiresAt: at.add(const Duration(days: 6)),
      ),
    );
    return s;
  }

  /// Priya's side: Dr Asha Rao would like to refer her to Dr Bela Iyer.
  static MemoryNetworkService patient({RefStatus status = RefStatus.waitingPatient, bool urgent = false}) {
    final at = clock.now();
    const asha = NetPerson(
      id: 'd-asha',
      doctorId: 'd-asha',
      kind: 'doctor',
      name: 'Asha Rao',
      title: 'General physician',
      council: 'Gujarat Medical Council',
      registration: 'G-19230',
      place: 'Rao Clinic',
      city: 'Ahmedabad',
      referrals: true,
    );
    final s = MemoryNetworkService(me: 'priya', people: const [asha, bela]);
    final day = DateTime(at.year, at.month, at.day);
    s.hold(
      Referral(
        id: 'r-priya',
        status: status,
        why: 'Ear pain for two weeks that hasn’t settled. An ENT doctor should take a look.',
        from: _ref(asha),
        to: _ref(bela),
        patientName: 'Priya Sharma',
        patientAge: 21,
        share: const {RefShare.reason, RefShare.plan},
        urgent: urgent,
        createdAt: at.subtract(const Duration(hours: 2)),
        expiresAt: at.add(const Duration(days: 7)),
        times:
            status.index >= RefStatus.accepted.index &&
                status != RefStatus.declined &&
                status != RefStatus.withdrawn &&
                status != RefStatus.expired
            ? [day.add(const Duration(days: 2, hours: 10)), day.add(const Duration(days: 3, hours: 11, minutes: 30))]
            : const [],
        letter: status == RefStatus.letter
            ? 'Seen today. Wax cleared from the left ear; hearing is back. Nothing more needed. Back to Dr Rao.'
            : null,
      ),
    );
    return s;
  }
}
