import 'dart:async';

import 'package:apnedoctors/features/book/book.dart';
import 'package:apnedoctors/features/pro/practice.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// "Now" in every care test: Tuesday 1 December 2026, 10:00 am in India.
final bookNow = DateTime.utc(2026, 12, 1, 4, 30);

/// A moment in India time, as the server stores it (UTC).
DateTime indiaTime(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

DateTime indiaDay(int day) => DateTime.utc(2026, 12, day);

/// A doctor the fake knows: their row, page, hours and place.
class FakeDoctor {
  FakeDoctor({
    required this.id,
    required this.name,
    required this.department,
    required this.place,
    required this.hours,
    this.fee = 500,
    this.visitMinutes = 15,
    this.woman = false,
    this.languages = const ['English', 'Hindi'],
    this.since = 2012,
    this.followUpDays = 0,
    this.room,
    this.online = false,
    this.pausedUntil,
  });
  final String id;
  final String name;
  final Department department;
  final PlaceInfo place;
  final List<HoursRange> hours;
  final int fee;
  final int visitMinutes;
  final bool woman;
  final List<String> languages;
  final int since;
  final int followUpDays;
  final String? room;
  final bool online;
  DateTime? pausedUntil;
}

const raoClinic = PlaceInfo(
  id: 'place-rao',
  name: 'Rao Clinic',
  address: '12 Station Road, Navrangpura',
  city: 'Ahmedabad',
  pincode: '380009',
  lat: 23.03,
  lng: 72.56,
  facilities: [Facility.lab, Facility.wheelchair],
);

const desaiSkin = PlaceInfo(
  id: 'place-desai',
  name: 'Desai Skin Care',
  address: '4 MG Road, Camp',
  city: 'Ahmedabad',
  pincode: '380015',
  lat: 23.07,
  lng: 72.52,
  facilities: [Facility.pharmacy],
);

/// Asha Rao, general medicine, Mon–Sat 9 am–1 pm, 15-minute visits; Kiran Desai, skin, Mon–Fri 5–7 pm, 20 minutes.
FakeDoctor ashaRao() => FakeDoctor(
  id: 'doc-asha',
  name: 'Asha Rao',
  department: Department.general,
  place: raoClinic,
  hours: [for (var d = 1; d <= 6; d++) HoursRange(d, 9 * 60, 13 * 60)],
  woman: true,
  languages: const ['English', 'Gujarati', 'Hindi'],
  followUpDays: 7,
  room: 'Room 2, first floor',
);

FakeDoctor kiranDesai() => FakeDoctor(
  id: 'doc-kiran',
  name: 'Kiran Desai',
  department: Department.skin,
  place: desaiSkin,
  hours: [for (var d = 1; d <= 5; d++) HoursRange(d, 17 * 60, 19 * 60)],
  fee: 300,
  visitMinutes: 20,
  languages: const ['English', 'Marathi'],
  since: 2018,
  online: true,
);

/// The server's care rules, in memory: tokens from hours, one person per token, the queue, check in, move, cancel, and
/// the doctor's day.
class FakeBookService implements BookService {
  FakeBookService({List<FakeDoctor>? doctors, List<Visit>? visits, List<DayVisit>? day, List<Person>? people, this.now})
    : doctors = doctors ?? [ashaRao(), kiranDesai()],
      visits_ = [...?visits],
      day_ = [...?day],
      people_ = [...?people];

  final List<FakeDoctor> doctors;
  final List<Visit> visits_;
  final List<DayVisit> day_;
  final List<Person> people_;
  final DateTime? now;
  bool unreachable = false;
  BookRefused? refuse;
  String? refuseAdvance;
  String deskCode = 'RAOC4K';

  /// The places' desk codes, read as the server reads them (`place_lookup`, PC-01–PC-04), and every code looked up.
  final codes = <String, PlaceInfo>{'RAOC4K': raoClinic, 'DESA7M': desaiSkin};
  final codeLooks = <String>[];
  var _misses = 0;
  final booked = <({String doctor, DateTime at, String? person, String? reason})>[];
  final advanced = <(String, VisitStatus)>[];
  final paused = <DateTime?>[];
  final takenElsewhere = <DateTime>{};

  /// When on, a token taken elsewhere also reads as taken (the next read after someone else took it).
  bool seeTakenElsewhere = false;

  /// How the queue looks for a visit read live: (now seeing, ahead). Tests move it along.
  ({int? nowSeeing, int ahead}) queue = (nowSeeing: 12, ahead: 2);

  DateTime get _now => now ?? bookNow;

  void _check() {
    if (unreachable) throw TimeoutException('offline');
  }

  List<TokenTime> _tokens(FakeDoctor d, DateTime day) {
    final out = <TokenTime>[];
    var n = 0;
    for (final h in d.hours.where((h) => h.weekday == day.weekday).toList()..sort((a, b) => a.starts - b.starts)) {
      for (var m = h.starts; m + d.visitMinutes <= h.ends; m += d.visitMinutes) {
        n++;
        final at = DateTime.utc(
          day.year,
          day.month,
          day.day,
          m ~/ 60,
          m % 60,
        ).subtract(const Duration(hours: 5, minutes: 30));
        final taken = visits_.any((v) => v.doctor.id == d.id && v.startsAt == at && v.status != VisitStatus.cancelled);
        final free =
            !full.contains(d.id) &&
            !taken &&
            !(seeTakenElsewhere && takenElsewhere.contains(at)) &&
            !at.isBefore(_now.add(const Duration(minutes: 15))) &&
            (d.pausedUntil == null || !at.isBefore(d.pausedUntil!));
        out.add(TokenTime(n, at, free: free));
      }
    }
    return out;
  }

  TokenTime? _next(FakeDoctor d) {
    for (final day in bookingDays(_now)) {
      for (final t in _tokens(d, day)) {
        if (t.free) return t;
      }
    }
    return null;
  }

  DoctorToday _today(FakeDoctor d) {
    final today = istDay(_now);
    final hours = d.hours.where((h) => h.weekday == today.weekday);
    final till = hours.isEmpty ? null : hours.map((h) => h.ends).reduce((a, b) => a > b ? a : b);
    final from = hours.isEmpty ? null : hours.map((h) => h.starts).reduce((a, b) => a < b ? a : b);
    final mins = ist(_now).hour * 60 + ist(_now).minute;
    final waiting = d.id == 'doc-asha' ? 2 : 0;
    return DoctorToday(
      nowSeeing: d.id == 'doc-asha' && !notStarted ? 12 : null,
      waiting: waiting,
      waitMinutes: waiting * d.visitMinutes,
      inToday: till != null && till > mins,
      inFrom: from,
      inTill: till,
      note: d == doctors.first ? note : null,
    );
  }

  DoctorRow _row(FakeDoctor d) => DoctorRow(
    id: d.id,
    fullName: d.name,
    speciality: d.department.label,
    department: d.department,
    feeRupees: d.fee,
    languages: d.languages,
    visitMinutes: d.visitMinutes,
    woman: d.woman,
    since: d.since,
    online: d.online,
    pausedUntil: d.pausedUntil,
    today: _today(d),
    nextFree: _next(d),
  );

  DoctorProfile _profile(FakeDoctor d) => DoctorProfile(
    row: _row(d),
    council: 'Gujarat Medical Council',
    registrationNumber: d.id == 'doc-asha' ? 'G-28411' : 'G-55120',
    about: d.id == 'doc-asha' ? 'General physician. I listen first.' : null,
    room: d.room,
    followUpDays: d.followUpDays,
    place: d.place,
    hours: d.hours,
  );

  @override
  Future<List<DepartmentCount>> departments() async {
    _check();
    return [
      for (final k in Department.values)
        DepartmentCount(
          k,
          doctors: doctors.where((d) => d.department == k).length,
          today: doctors.where((d) => d.department == k && _today(d).inToday).length,
        ),
    ];
  }

  @override
  Future<List<Place>> places({Department? department, String? query}) async {
    _check();
    final byPlace = <String, List<FakeDoctor>>{};
    // the words match a place's name or city, or a doctor's name, as find_places does
    final q = query?.trim().toLowerCase() ?? '';
    bool says(FakeDoctor d) =>
        q.isEmpty ||
        d.place.name.toLowerCase().contains(q) ||
        d.place.city.toLowerCase().contains(q) ||
        d.name.toLowerCase().contains(q);
    for (final d in doctors) {
      if ((department == null || d.department == department) && says(d)) {
        byPlace.putIfAbsent(d.place.id, () => []).add(d);
      }
    }
    return [
      for (final e in byPlace.entries) Place(e.value.first.place, [for (final d in e.value) _row(d)]),
    ];
  }

  @override
  Future<Place?> place(String id) async {
    _check();
    final ds = doctors.where((d) => d.place.id == id).toList();
    return ds.isEmpty ? null : Place(ds.first.place, [for (final d in ds) _row(d)]);
  }

  /// READY: questions saved for a doctor, kept as the server keeps them.
  final savedQuestions = <SavedQuestion>[];
  final _questionPerson = <String, String?>{};
  var _q = 0;

  bool _forPerson(Visit v, String? person) => person == null ? v.forSelf : v.personId == person;

  @override
  Future<QuestionsView> questions({String? person}) async {
    _check();
    final next = <String, DateTime?>{};
    final names = <String, String>{};
    for (final v in visits_) {
      if (!_forPerson(v, person) || v.status == VisitStatus.cancelled) continue;
      names[v.doctor.id] = v.doctor.fullName;
      final open = (v.status == VisitStatus.booked || v.status == VisitStatus.checkedIn) && v.endsAt.isAfter(_now);
      final was = next[v.doctor.id];
      next[v.doctor.id] = open && (was == null || v.startsAt.isBefore(was)) ? v.startsAt : was;
    }
    final doctors = [for (final e in names.entries) AskDoctor(id: e.key, name: e.value, next: next[e.key])]
      ..sort((a, b) => a.next == null ? 1 : (b.next == null ? -1 : a.next!.compareTo(b.next!)));
    return QuestionsView(
      doctors: doctors,
      questions: [
        for (final q in savedQuestions.reversed)
          if (_questionPerson[q.id] == person) q,
      ],
    );
  }

  @override
  Future<String?> saveQuestion(String doctorId, String text, {String? person}) async {
    if (unreachable) return 'failed';
    final t = text.trim();
    if (!visits_.any((v) => _forPerson(v, person) && v.doctor.id == doctorId && v.status != VisitStatus.cancelled)) {
      return 'not_your_doctor';
    }
    if (t.length < 3 || t.length > 300) return 'field_invalid';
    bool waiting(SavedQuestion q) => q.doctorId == doctorId && _questionPerson[q.id] == person && q.askedAt == null;
    if (savedQuestions.any((q) => waiting(q) && q.text.toLowerCase() == t.toLowerCase())) return null;
    if (savedQuestions.where(waiting).length >= 10) return 'too_many';
    final name = visits_.firstWhere((v) => v.doctor.id == doctorId).doctor.fullName;
    final q = SavedQuestion(id: 'q-${++_q}', doctorId: doctorId, doctor: name, text: t, at: _now);
    savedQuestions.add(q);
    _questionPerson[q.id] = person;
    return null;
  }

  @override
  Future<String?> deleteQuestion(String id) async {
    if (unreachable) return 'failed';
    final q = savedQuestions.where((x) => x.id == id).firstOrNull;
    if (q == null) return 'not_found';
    if (q.askedAt != null) return 'already_asked';
    savedQuestions.remove(q);
    return null;
  }

  /// MSG: whether each doctor takes messages and how quickly they usually reply; the conversations as the server keeps
  /// them, keyed by whose (null is the account itself) and the doctor. The doctor's side reads them as doctors.first.
  final takesMessages = <String, int>{};
  final msgThreads = <({String? person, String doctor}), List<Msg>>{};
  final msgNames = <({String? person, String doctor}), String>{};
  final msgSent = <({String? person, String doctor, String text})>[];
  final replies = <(String, String)>[];
  String selfName = 'Priya Sharma';
  var _m = 0;

  bool _seen(String? person, String doctor) =>
      visits_.any((v) => _forPerson(v, person) && v.doctor.id == doctor && v.status == VisitStatus.done);

  MsgDoctor _msgDoctor(String id, String name, String? person) {
    final ms = msgThreads[(person: person, doctor: id)] ?? const <Msg>[];
    return MsgDoctor(
      id: id,
      name: name,
      takes: takesMessages.containsKey(id),
      replyHours: takesMessages[id] ?? 48,
      last: ms.isEmpty ? null : ms.last,
      unread: ms.where((m) => m.fromDoctor && m.seenAt == null).length,
    );
  }

  @override
  Future<List<MsgDoctor>> msgDoctors({String? person}) async {
    _check();
    final seen = <String, String>{};
    for (final v in visits_.reversed) {
      if (_forPerson(v, person) && v.status == VisitStatus.done) seen[v.doctor.id] = v.doctor.fullName;
    }
    return [for (final e in seen.entries) _msgDoctor(e.key, e.value, person)];
  }

  @override
  Future<MsgThread?> msgThread(String doctorId, {String? person}) async {
    _check();
    if (!_seen(person, doctorId)) throw const PostgrestException(message: 'not_your_doctor');
    final key = (person: person, doctor: doctorId);
    final ms = msgThreads[key];
    if (ms != null) {
      for (var i = 0; i < ms.length; i++) {
        if (ms[i].fromDoctor && ms[i].seenAt == null) {
          ms[i] = Msg(id: ms[i].id, fromDoctor: true, text: ms[i].text, at: ms[i].at, seenAt: _now);
        }
      }
    }
    final name = visits_.firstWhere((v) => v.doctor.id == doctorId).doctor.fullName;
    return MsgThread(doctor: _msgDoctor(doctorId, name, person), messages: [...?ms]);
  }

  @override
  Future<String?> msgSend(String doctorId, String text, {String? person}) async {
    if (unreachable) return 'failed';
    if (!_seen(person, doctorId)) return 'not_your_doctor';
    if (!takesMessages.containsKey(doctorId)) return 'not_taking';
    final t = text.trim();
    if (t.isEmpty || t.length > 1000) return 'field_invalid';
    final key = (person: person, doctor: doctorId);
    final ms = msgThreads.putIfAbsent(key, () => []);
    if (ms.where((m) => !m.fromDoctor && _now.difference(m.at) < const Duration(days: 1)).length >= 10) {
      return 'too_many';
    }
    msgNames[key] ??= person == null
        ? selfName
        : people_
              .firstWhere(
                (p) => p.id == person,
                orElse: () => Person(id: person, name: person, relation: '', birthYear: 2000),
              )
              .name;
    ms.add(Msg(id: 'm-${++_m}', fromDoctor: false, text: t, at: _now));
    msgSent.add((person: person, doctor: doctorId, text: t));
    return null;
  }

  String _threadId(({String? person, String doctor}) k) => '${k.person ?? 'me'}|${k.doctor}';

  ({String? person, String doctor})? _threadKey(String id) {
    for (final k in msgThreads.keys) {
      if (_threadId(k) == id && k.doctor == doctors.first.id) return k;
    }
    return null;
  }

  @override
  Future<DoctorMsgs> doctorMsgs() async {
    _check();
    final me = doctors.first.id;
    DateTime? waiting(List<Msg> ms) {
      final i = ms.lastIndexWhere((m) => m.fromDoctor);
      final rest = ms.skip(i + 1).toList();
      return rest.isEmpty ? null : rest.first.at;
    }

    final rows = [
      for (final e in msgThreads.entries)
        if (e.key.doctor == me && e.value.isNotEmpty)
          DoctorMsgRow(
            id: _threadId(e.key),
            name: msgNames[e.key] ?? selfName,
            last: e.value.last,
            unread: e.value.where((m) => !m.fromDoctor && m.seenAt == null).length,
            waitingSince: waiting(e.value),
          ),
    ]..sort((a, b) => (a.waitingSince ?? DateTime(9999)).compareTo(b.waitingSince ?? DateTime(9999)));
    return DoctorMsgs(takes: takesMessages.containsKey(me), replyHours: takesMessages[me] ?? 48, threads: rows);
  }

  @override
  Future<DoctorMsgThread?> doctorMsgThread(String threadId) async {
    _check();
    final k = _threadKey(threadId);
    if (k == null) throw const PostgrestException(message: 'not_found');
    final ms = msgThreads[k]!;
    for (var i = 0; i < ms.length; i++) {
      if (!ms[i].fromDoctor && ms[i].seenAt == null) {
        ms[i] = Msg(id: ms[i].id, fromDoctor: false, text: ms[i].text, at: ms[i].at, seenAt: _now);
      }
    }
    return DoctorMsgThread(id: threadId, name: msgNames[k] ?? selfName, messages: [...ms]);
  }

  @override
  Future<String?> doctorReply(String threadId, String text) async {
    if (unreachable) return 'failed';
    final k = _threadKey(threadId);
    if (k == null) return 'not_found';
    final t = text.trim();
    if (t.isEmpty || t.length > 1000) return 'field_invalid';
    msgThreads[k]!.add(Msg(id: 'm-${++_m}', fromDoctor: true, text: t, at: _now));
    replies.add((threadId, t));
    return null;
  }

  @override
  Future<String?> doctorSetMessages({required bool on, required int hours}) async {
    if (unreachable) return 'failed';
    if (![24, 48, 72].contains(hours)) return 'field_invalid';
    final me = doctors.first.id;
    if (on) {
      takesMessages[me] = hours;
    } else {
      takesMessages.remove(me);
    }
    return null;
  }

  @override
  Future<CodeLookup> lookupCode(String code) async {
    _check();
    codeLooks.add(code);
    if (_misses >= 5) return const CodeWait(60);
    final c = code.toUpperCase().replaceAll(RegExp(r'[\s.\-]'), '').replaceAll('0', 'O').replaceAll('1', 'I');
    CodePlace card(PlaceInfo p) => CodePlace(
      id: p.id,
      name: p.name,
      address: p.address,
      city: p.city,
      doctors: doctors.where((d) => d.place.id == p.id).length,
    );
    if (codes[c] case final p?) {
      _misses = 0;
      return CodeFound(card(p));
    }
    int? off(String a, String b) {
      if (a.length != b.length) return null;
      final at = [
        for (var i = 0; i < a.length; i++)
          if (a[i] != b[i]) i,
      ];
      return at.length == 1 ? at.single : null;
    }

    _misses++;
    final close = [
      for (final e in codes.entries)
        if (off(e.key, c) != null) e,
    ];
    if (close.length == 1) return CodeNear(card(close.single.value), close.single.key, off(close.single.key, c)!);
    return const CodeNone();
  }

  @override
  Future<DoctorProfile?> doctor(String id) async {
    _check();
    final d = doctors.where((x) => x.id == id).firstOrNull;
    return d == null ? null : _profile(d);
  }

  @override
  Future<List<TokenTime>> tokens(String doctorId, DateTime day) async {
    _check();
    final d = doctors.where((x) => x.id == doctorId).firstOrNull;
    return d == null ? const [] : _tokens(d, day);
  }

  @override
  Future<List<Person>> people() async {
    _check();
    return [...people_];
  }

  @override
  Future<PersonResult> savePerson({required String name, required String relation, required int birthYear}) async {
    if (unreachable) return (person: null, word: 'failed', what: null);
    final p = Person(
      id: 'person-${people_.length + 1}',
      name: name,
      relation: relation,
      birthYear: birthYear,
      age: 2026 - birthYear,
    );
    people_.add(p);
    return (person: p, word: null, what: null);
  }

  BookRefused? _refusal() {
    final r = refuse;
    refuse = null;
    return r;
  }

  QueueLive _live(Visit v) => QueueLive(
    note: note,
    nowSeeing: queue.nowSeeing,
    ahead: queue.ahead,
    waitMinutes: queue.ahead * 15,
    turnAt: v.startsAt.isAfter(_now.add(Duration(minutes: queue.ahead * 15)))
        ? v.startsAt
        : _now.add(Duration(minutes: queue.ahead * 15)),
    beThereBy: v.startsAt.subtract(const Duration(minutes: 15)),
    asOf: _now,
    beads: [
      for (var t = 10; t <= v.token + 1; t++)
        Bead(
          t,
          t == v.token
              ? BeadState.you
              : t == queue.nowSeeing
              ? BeadState.now
              : (queue.nowSeeing != null && t < queue.nowSeeing!)
              ? BeadState.seen
              : BeadState.waiting,
        ),
    ],
  );

  Visit _with(
    Visit v, {
    VisitStatus? status,
    DateTime? at,
    int? token,
    bool? late,
    String? cancelledBy,
    String? plan,
    bool? shared,
    bool? declined,
  }) {
    final next = Visit(
      id: v.id,
      token: token ?? v.token,
      startsAt: at ?? v.startsAt,
      endsAt: (at ?? v.startsAt).add(v.endsAt.difference(v.startsAt)),
      personId: v.personId,
      forSelf: v.forSelf,
      visitorName: v.visitorName,
      visitorAge: v.visitorAge,
      reason: v.reason,
      feeRupees: v.feeRupees,
      followUp: v.followUp,
      status: status ?? v.status,
      cancelledBy: cancelledBy ?? v.cancelledBy,
      runningLate: late ?? v.runningLate,
      doctor: v.doctor,
      place: v.place,
      inRoomAt: status == VisitStatus.inRoom && v.inRoomAt == null ? _now : v.inRoomAt,
      shared: shared ?? v.shared,
      shareDeclined: declined ?? v.shareDeclined,
      plan: plan ?? v.plan,
    );
    final live = next.status.open && next.isToday(_now) && next.status != VisitStatus.inRoom;
    return live ? visitWithLive(next, _live(next)) : next;
  }

  @override
  Future<BookResult> book({
    required String doctorId,
    required DateTime startsAt,
    String? personId,
    String? reason,
  }) async {
    if (unreachable) return const BookRefused('failed');
    final r = _refusal();
    if (r != null) return r;
    if (takenElsewhere.contains(startsAt)) return const BookRefused('time_taken');
    final d = doctors.firstWhere((x) => x.id == doctorId);
    final t = _tokens(d, istDay(startsAt)).firstWhere((x) => x.at == startsAt);
    booked.add((doctor: doctorId, at: startsAt, person: personId, reason: reason));
    final p = people_.where((x) => x.id == personId).firstOrNull;
    final v = _with(
      visitOf(
        d,
        startsAt,
        id: 'visit-${visits_.length + 1}',
        token: t.token,
        personId: personId,
        name: p?.name ?? 'Priya Sharma',
        age: p?.age ?? 30,
        reason: (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
      ),
    );
    visits_.add(v);
    return BookDone(v);
  }

  @override
  Future<List<Visit>> visits() async {
    _check();
    final coming = visits_.where((v) => v.upcoming(_now)).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final rest = visits_.where((v) => !v.upcoming(_now)).toList()..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    return [...coming, ...rest];
  }

  @override
  Future<Visit?> live(String visitId) async {
    _check();
    final i = visits_.indexWhere((v) => v.id == visitId);
    if (i < 0) return null;
    return visits_[i] = _with(visits_[i]);
  }

  Future<BookResult> _change(String visitId, Visit Function(Visit v) f) async {
    if (unreachable) return const BookRefused('failed');
    final r = _refusal();
    if (r != null) return r;
    final i = visits_.indexWhere((v) => v.id == visitId);
    final v = f(visits_[i]);
    visits_[i] = v;
    return BookDone(v);
  }

  @override
  Future<BookResult> checkIn(String visitId, String code) async {
    if (code.toUpperCase() != deskCode) return const BookRefused('wrong_code');
    return _change(visitId, (v) => _with(v, status: VisitStatus.checkedIn, late: false));
  }

  @override
  Future<BookResult> runningLate(String visitId) => _change(visitId, (v) => _with(v, late: true));

  @override
  Future<BookResult> cancel(String visitId) =>
      _change(visitId, (v) => _with(v, status: VisitStatus.cancelled, cancelledBy: 'patient'));

  @override
  Future<BookResult> move(String visitId, DateTime startsAt) => _change(visitId, (v) {
    final d = doctors.firstWhere((x) => x.id == v.doctor.id);
    final t = _tokens(d, istDay(startsAt)).firstWhere((x) => x.at == startsAt);
    return _with(v, at: startsAt, token: t.token);
  });

  /// Moves a visit to a new state on the server, as the doctor would (the patient sees it on the next read).
  void serverSets(String visitId, VisitStatus s) {
    final i = visits_.indexWhere((v) => v.id == visitId);
    visits_[i] = _with(visits_[i], status: s);
  }

  /// The doctor's prescription for a visit, as the server reports it: 'draft' or 'signed'.
  void serverPlan(String visitId, String plan) {
    final i = visits_.indexWhere((v) => v.id == visitId);
    visits_[i] = _with(visits_[i], plan: plan);
  }

  /// The visit's sharing answer, as the server now has it (SH-01, SH-02).
  void serverShared(String visitId, {required bool shared}) {
    final i = visits_.indexWhere((v) => v.id == visitId);
    visits_[i] = _with(visits_[i], shared: shared, declined: !shared);
  }

  @override
  Future<MyDay> day(DateTime day) async {
    _check();
    return MyDay(
      placeName: 'Rao Clinic',
      city: 'Ahmedabad',
      deskCode: deskCode,
      pausedUntil: doctors.first.pausedUntil,
      note: note,
      visits: [
        for (final v in day_)
          if (istDay(v.startsAt) == day) v,
      ],
    );
  }

  @override
  Future<String?> advance(String visitId, VisitStatus to) async {
    if (unreachable) return 'failed';
    final r = refuseAdvance;
    refuseAdvance = null;
    if (r != null) return r;
    advanced.add((visitId, to));
    final i = day_.indexWhere((v) => v.id == visitId);
    if (i >= 0) day_[i] = day_[i].withStatus(to);
    return null;
  }

  @override
  Future<String?> pause(DateTime? until) async {
    if (unreachable) return 'failed';
    paused.add(until);
    doctors.first.pausedUntil = until;
    return null;
  }

  /// What the doctor told everyone waiting (V6-01, V6-02), in order; [note] is what holds now.
  final notes = <QueueNoteKind?>[];
  QueueNote? note;

  /// F5-01: these doctors have no free token in the 14 days that can be booked.
  final full = <String>{};

  /// F2-01: Dr Asha Rao hasn't seen anyone yet today.
  bool notStarted = false;

  @override
  Future<String?> queueNote(QueueNoteKind? note) async {
    if (unreachable) return 'failed';
    notes.add(note);
    this.note = note == null ? null : QueueNote(note, _now);
    return null;
  }
}

Visit visitWithLive(Visit v, QueueLive live) => Visit(
  id: v.id,
  token: v.token,
  startsAt: v.startsAt,
  endsAt: v.endsAt,
  personId: v.personId,
  forSelf: v.forSelf,
  visitorName: v.visitorName,
  visitorAge: v.visitorAge,
  reason: v.reason,
  feeRupees: v.feeRupees,
  followUp: v.followUp,
  status: v.status,
  cancelledBy: v.cancelledBy,
  runningLate: v.runningLate,
  doctor: v.doctor,
  place: v.place,
  live: live,
  inRoomAt: v.inRoomAt,
  shared: v.shared,
  shareDeclined: v.shareDeclined,
  plan: v.plan,
);

Visit visitOf(
  FakeDoctor d,
  DateTime starts, {
  String id = 'visit-1',
  int token = 3,
  VisitStatus status = VisitStatus.booked,
  String? personId,
  String name = 'Priya Sharma',
  int? age = 30,
  String? reason,
  String? cancelledBy,
  DateTime? inRoomAt,
  String? plan,
  bool shared = false,
}) => Visit(
  id: id,
  token: token,
  startsAt: starts,
  endsAt: starts.add(Duration(minutes: d.visitMinutes)),
  personId: personId,
  forSelf: personId == null,
  visitorName: name,
  visitorAge: age,
  reason: reason,
  feeRupees: d.fee,
  status: status,
  cancelledBy: cancelledBy,
  doctor: VisitDoctor(
    id: d.id,
    fullName: d.name,
    speciality: d.department.label,
    department: d.department,
    room: d.room,
    followUpDays: d.followUpDays,
  ),
  place: d.place,
  inRoomAt: inRoomAt,
  plan: plan,
  shared: shared,
);

/// Where the phone says it is (or null, when they say no).
class FakeLocation implements LocationSource {
  FakeLocation([this.at]);
  final Here? at;
  int asked = 0;
  int settingsOpened = 0;

  @override
  Future<Here?> here() async {
    asked++;
    return at;
  }

  @override
  Future<bool> settings() async {
    settingsOpened++;
    return true;
  }
}
