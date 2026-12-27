import 'dart:math';

import 'package:clock/clock.dart';

import '../pro/pro.dart' show PickedDoc;
import 'abroad.dart';

// Care from abroad in memory, with the deployed migration's rules and refusal words (AB-01–AB-15): for the atlas and the
// screen tests. One person (Maya, who lives in the United States), one case manager (Ritika), three hospitals that take
// cases from abroad, and sample fees marked as sample numbers. Never a real hospital.

class _Req {
  _Req(this.id, this.org, this.files, this.sentAt, this.dueAt);
  final String id;
  final String org;
  final List<String> files;
  final DateTime sentAt;
  final DateTime dueAt;
  AbAsk status = AbAsk.asked;
  String? declined;
}

class _Quote {
  _Quote(this.id, this.request, this.version, this.draft, this.lines);
  final String id;
  final String request;
  final int version;
  AbQuoteDraft draft;
  List<AbQuoteLine> lines;
  AbQuoteStatus status = AbQuoteStatus.draft;
  int? fee;
  double? share;
  int? sharePaise;
  DateTime saved = clock.now().toUtc();
  DateTime? sent;
  int get package => lines.where((l) => l.included).fold(0, (a, l) => a + l.paise);

  AbQuote view() => AbQuote(
    id: id,
    requestId: request,
    version: version,
    status: status,
    doctorName: draft.doctorName,
    doctorReg: draft.doctorReg,
    packageWords: draft.packageWords,
    firstDay: draft.firstDay,
    firstTime: draft.firstTime,
    nightsHospital: draft.nightsHospital,
    nightsCity: draft.nightsCity,
    implant: draft.implant,
    notIncluded: draft.notIncluded,
    complicationRule: draft.complicationRule,
    validUntil: draft.validUntil,
    packagePaise: package,
    caseFeePaise: fee,
    hospitalShare: share,
    sharePaise: sharePaise,
    savedAt: saved,
    sentAt: sent,
    lines: [...lines],
  );
}

class _Plan {
  _Plan(this.id, this.quote, this.draft);
  final String id;
  final String quote;
  final AbPlanDraft draft;
  final DateTime signed = clock.now().toUtc();
  String? answer;
  DateTime? answered;
  String? code;

  AbPlan view() => AbPlan(
    id: id,
    quoteId: quote,
    words: draft.words,
    mayChange: draft.mayChange,
    firstDay: draft.firstDay,
    firstTime: draft.firstTime,
    nightsHospital: draft.nightsHospital,
    nightsCity: draft.nightsCity,
    signedName: draft.signedName,
    signedAt: signed,
    answer: answer,
    answeredAt: answered,
    code: code,
  );
}

class MemoryAbroadService implements AbroadService {
  MemoryAbroadService({this.home, this.adult = true, this.cared = true, this.role = 'owner', this.fees});

  /// Maya's case in [stage], at Sabarmati Dental Hospital and two others; the fees are sample numbers.
  factory MemoryAbroadService.sample({AbStage stage = AbStage.quotes, bool manager = true}) {
    final s = MemoryAbroadService(home: 'US', fees: (fee: 2500000, share: 0.08));
    if (manager) s.managers.add((id: 'cm-ritika', name: 'Ritika'));
    if (stage == AbStage.closed) return s;
    s._seed(stage);
    return s;
  }

  String? home;
  bool adult;
  bool cared;

  /// The signed-in person's role at the desk (owner, admin, doctor, billing, insurance; anything else isn't the desk's).
  String role;

  /// ApneDoctors' fees as the team set them, or null until they're set.
  ({int fee, double share})? fees;

  /// The signed-in person is this case manager, when set.
  String? asManager;
  final managers = <({String id, String name})>[];
  final desks =
      <({String org, String name, String city, List<String> acc, bool takes, List<String> treatments, int hours})>[
        (
          org: 'o-sabarmati',
          name: 'Sabarmati Dental Hospital',
          city: 'Ahmedabad',
          acc: ['NABH'],
          takes: true,
          treatments: [],
          hours: 72,
        ),
        (
          org: 'o-narmada',
          name: 'Narmada Multispeciality',
          city: 'Navi Mumbai',
          acc: ['JCI'],
          takes: true,
          treatments: [],
          hours: 48,
        ),
        (
          org: 'o-kaveri',
          name: 'Kaveri Care Hospital',
          city: 'Bengaluru',
          acc: ['NABH'],
          takes: true,
          treatments: [],
          hours: 72,
        ),
        (org: 'o-asha', name: 'Asha Hospital', city: 'Indore', acc: [], takes: true, treatments: [], hours: 96),
      ];

  // the case
  String? _case;
  late AbTreatment _treatment;
  late String _words;
  List<AbMetro> _cities = [];
  DateTime? _from;
  DateTime? _to;
  bool? _passport;
  bool? _away;
  bool? _companion;
  double? _homeQuote;
  String? _currency;
  double? _rate;
  bool _open = true;
  String? _manager;
  DateTime _created = clock.now().toUtc();
  final _files = <({String id, AbFileKind kind, String name, DateTime at})>[];
  final _reqs = <_Req>[];
  final _quotes = <_Quote>[];
  final _plans = <_Plan>[];
  final _trip = <({String id, AbTripKind what, String words, int paise, bool manager})>[];
  final _msgs = <({String id, bool manager, String words, DateTime at, DateTime? seen})>[];
  final _looks = <({String who, String? file, DateTime at})>[];
  var _n = 0;
  String _id(String p) => '$p-${++_n}';

  DateTime get _now => clock.now().toUtc();
  DateTime get _today {
    final ist = _now.add(const Duration(hours: 5, minutes: 30));
    return DateTime.utc(ist.year, ist.month, ist.day);
  }

  MAnswer<T> _no<T>(String w) => MAnswer.no(w);

  void _seed(AbStage stage) {
    _case = 'case-1';
    _treatment = AbTreatment.dentalFullMouth;
    _words = 'My dentist says I need work on most of my teeth. I want to know my options.';
    _cities = [AbMetro.ahmedabad, AbMetro.mumbai];
    _from = _today.add(const Duration(days: 14));
    _to = _today.add(const Duration(days: 60));
    _passport = true;
    _away = true;
    _companion = true;
    _homeQuote = 28400;
    _currency = 'USD';
    _rate = 86.25;
    _manager = managers.firstOrNull?.id;
    _created = _now.subtract(const Duration(days: 6));
    _files
      ..add((
        id: 'f-xray',
        kind: AbFileKind.xray,
        name: 'Dental X-ray (OPG)',
        at: _now.subtract(const Duration(days: 5)),
      ))
      ..add((
        id: 'f-letter',
        kind: AbFileKind.letter,
        name: 'Your dentist’s letter',
        at: _now.subtract(const Duration(days: 5)),
      ));
    _trip
      ..add((
        id: 't-1',
        what: AbTripKind.flights,
        words: 'Newark to Ahmedabad and back, your dates, an estimate',
        paise: 12500000,
        manager: true,
      ))
      ..add((
        id: 't-2',
        what: AbTripKind.stay,
        words: 'A stay near the hospital, 15 nights',
        paise: 6000000,
        manager: false,
      ));
    _msgs
      ..add((
        id: 'm-1',
        manager: true,
        words:
            'Hi Maya, I have your X-ray and your dentist’s letter. I’ll keep an eye on '
            'every hospital’s reply for you.',
        at: _now.subtract(const Duration(days: 4)),
        seen: _now,
      ))
      ..add((
        id: 'm-2',
        manager: false,
        words: 'Thank you! When are the quotes due?',
        at: _now.subtract(const Duration(days: 4)),
        seen: _now,
      ));
    if (stage == AbStage.file) return;
    for (final org in ['o-sabarmati', 'o-narmada', 'o-kaveri']) {
      final r = _Req(
        _id('req'),
        org,
        ['f-xray', 'f-letter'],
        _now.subtract(const Duration(days: 3)),
        _now.subtract(const Duration(days: 3)).add(const Duration(hours: 72)),
      );
      _reqs.add(r);
    }
    _looks.add((
      who: 'Sabarmati Dental Hospital',
      file: 'Dental X-ray (OPG)',
      at: _now.subtract(const Duration(days: 2)),
    ));
    _looks.add((who: 'Your case manager', file: null, at: _now.subtract(const Duration(days: 1))));
    if (stage == AbStage.asked) return;
    _sampleQuote(
      _reqs[0],
      doctor: 'Dr Kavya Desai',
      reg: 'Gujarat State Dental Council A-11223',
      nights: 14,
      lines: [
        const AbQuoteLine(what: 'Implants, 8, with the surgeon’s fee', paise: 40000000),
        const AbQuoteLine(what: 'Fixed teeth on both jaws', paise: 18000000),
        const AbQuoteLine(what: 'A 3D dental scan on the first day', paise: 600000),
        const AbQuoteLine(what: 'A bone graft, only if needed', paise: 3500000, included: false),
      ],
    );
    _sampleQuote(
      _reqs[1],
      doctor: 'Dr Arjun Mehta',
      reg: 'Maharashtra State Dental Council A-40877',
      nights: 16,
      lines: [
        const AbQuoteLine(what: 'Implants, 8, with the surgeon’s fee', paise: 45000000),
        const AbQuoteLine(what: 'Fixed teeth on both jaws', paise: 19500000),
      ],
    );
    if (stage == AbStage.quotes) return;
    _reqs[0].status = AbAsk.chosen;
    _quotes.first.status = AbQuoteStatus.chosen;
    if (stage == AbStage.chosen) return;
    final p = _Plan(
      'plan-1',
      _quotes.first.id,
      AbPlanDraft(
        words:
            'Implants on both jaws in two visits to the chair, then fixed teeth once they’re settled, as Dr Kavya Desai '
            'examined your X-ray and wrote it. The final check in person on the first day.',
        mayChange: 'A bone graft, if the 3D scan on the first day shows it’s needed. You’d see its price first.',
        firstDay: _quotes.first.draft.firstDay,
        firstTime: '10:30',
        nightsHospital: 0,
        nightsCity: 15,
        signedName: 'Dr Kavya Desai',
      ),
    );
    _plans.add(p);
    if (stage == AbStage.plan) return;
    p
      ..answer = 'yes'
      ..answered = _now
      ..code = 'MP7K4M';
  }

  void _sampleQuote(
    _Req r, {
    required String doctor,
    required String reg,
    required int nights,
    required List<AbQuoteLine> lines,
  }) {
    final q =
        _Quote(
            _id('q'),
            r.id,
            1,
            AbQuoteDraft(
              doctorName: doctor,
              doctorReg: reg,
              packageWords: 'Implants and fixed teeth on both jaws, the hospital’s package as written',
              firstDay: _today.add(const Duration(days: 21)),
              firstTime: '10:30',
              nightsHospital: 0,
              nightsCity: nights,
              implant: 'As named by the hospital on the day',
              notIncluded: 'Medicines after you fly home, and a bone graft if the in-person check finds it’s needed',
              complicationRule:
                  'Any problem from the treatment within 90 days is cared for at no cost, as the hospital writes',
              validUntil: _today.add(const Duration(days: 30)),
            ),
            lines,
          )
          ..status = AbQuoteStatus.sent
          ..fee = fees?.fee
          ..share = fees?.share
          ..sent = _now.subtract(Duration(days: 2, hours: r.org == 'o-narmada' ? 0 : 3));
    q.sharePaise = ((q.share ?? 0) * q.package).round();
    _quotes.add(q);
    r.status = AbAsk.quoted;
  }

  String? _orgName(String org) => desks.where((h) => h.org == org).firstOrNull?.name;

  AbCase _view({bool forManager = false}) {
    String? stage() {
      if (!_open) return 'closed';
      if (_plans.any((p) => p.answer == 'yes')) return 'going';
      if (_plans.any((p) => p.answer == null)) return 'plan';
      if (_reqs.any((r) => r.status == AbAsk.chosen)) return 'chosen';
      if (_reqs.any((r) => r.status == AbAsk.quoted)) return 'quotes';
      if (_reqs.any((r) => r.status == AbAsk.asked)) return 'asked';
      return 'file';
    }

    final m = managers.where((x) => x.id == _manager).firstOrNull;
    final planLatest = _plans.isEmpty ? null : _plans.last.view();
    final agreed = _plans.where((p) => p.answer == 'yes').lastOrNull?.view();
    return AbCase(
      id: _case!,
      country: home ?? 'US',
      treatment: _treatment,
      words: _words,
      cities: [..._cities],
      fromDate: _from,
      toDate: _to,
      passportOk: _passport,
      awayOk: _away,
      companion: _companion,
      homeQuote: _homeQuote,
      homeCurrency: _currency,
      rate: _rate,
      open: _open,
      stage: AbStage.from(stage()),
      createdAt: _created,
      manager: m == null ? null : AbManager(name: m.name),
      files: [
        for (final f in _files)
          AbFile(
            id: f.id,
            kind: f.kind,
            name: f.name,
            addedAt: f.at,
            sharedWith: [
              for (final r in _reqs)
                if (r.status.open && r.files.contains(f.id)) ?_orgName(r.org),
            ],
          ),
      ],
      requests: [
        for (final r in _reqs)
          AbRequest(
            id: r.id,
            orgId: r.org,
            hospital: _orgName(r.org) ?? '',
            city: desks.where((h) => h.org == r.org).firstOrNull?.city,
            accreditations: desks.where((h) => h.org == r.org).firstOrNull?.acc ?? const [],
            files: [...r.files],
            sentAt: r.sentAt,
            dueAt: r.dueAt,
            status: r.status,
            declinedWords: r.declined,
            quotes: [
              for (final q in _quotes)
                if (q.request == r.id && q.status != AbQuoteStatus.draft) q.view(),
            ]..sort((a, b) => a.version.compareTo(b.version)),
          ),
      ],
      plan: planLatest,
      agreedPlan: agreed,
      trip: [
        for (final t in _trip) AbTripLine(id: t.id, what: t.what, words: t.words, paise: t.paise, byManager: t.manager),
      ],
      messages: [
        for (final x in _msgs) AbMessage(id: x.id, fromManager: x.manager, words: x.words, at: x.at, seenAt: x.seen),
      ],
      looks: [for (final l in _looks.reversed) AbLook(who: l.who, file: l.file, at: l.at)],
      firstName: forManager ? 'Maya' : null,
      age: forManager ? 34 : null,
    );
  }

  MAnswer<T>? _mineRefuse<T>(String kase) {
    if (!cared) return _no('consent_needed');
    if (_case != kase) return _no('not_found');
    return null;
  }

  // ------------------------------------------------------------------------------------------------ the person

  @override
  Future<MAnswer<AbHome>> mine() async =>
      MAnswer.ok(AbHome(home: home, adult: adult, kase: _case == null ? null : _view()));

  @override
  Future<MAnswer<String>> setHome(String country) async {
    final c = country.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(c)) return _no('field_invalid');
    home = c;
    return MAnswer.ok(c);
  }

  @override
  Future<MAnswer<String>> open({
    required AbTreatment treatment,
    required String words,
    List<AbMetro> cities = const [],
    DateTime? from,
    DateTime? to,
  }) async {
    if (home == null || home == 'IN') return _no('home_needed');
    if (!adult) return _no('adults_only');
    if (!cared) return _no('consent_needed');
    if (_case != null && _open) return _no('case_open');
    final w = words.trim();
    if (w.length < 10 ||
        w.length > 600 ||
        (from != null && from.isBefore(_today)) ||
        (to != null && (from == null || to.isBefore(from) || to.difference(from).inDays > 365))) {
      return _no('field_invalid');
    }
    _files.clear();
    _reqs.clear();
    _quotes.clear();
    _plans.clear();
    _trip.clear();
    _msgs.clear();
    _looks.clear();
    _case = _id('case');
    _treatment = treatment;
    _words = w;
    _cities = [...cities];
    _from = from;
    _to = to;
    _passport = null;
    _away = null;
    _companion = null;
    _homeQuote = null;
    _currency = null;
    _rate = null;
    _open = true;
    _created = _now;
    _manager = managers.firstOrNull?.id;
    return MAnswer.ok(_case!);
  }

  @override
  Future<MAnswer<bool>> update(String kase, Map<String, Object?> fields) async {
    if (_mineRefuse<bool>(kase) case final no?) return no;
    if (!_open) return _no('case_closed');
    const known = {
      'words',
      'cities',
      'from_date',
      'to_date',
      'passport_ok',
      'away_ok',
      'companion',
      'home_quote',
      'home_currency',
      'rate',
    };
    if (fields.keys.any((k) => !known.contains(k))) return _no('field_invalid');
    var words = _words;
    var quote = _homeQuote;
    var currency = _currency;
    var rate = _rate;
    if (fields.containsKey('words')) words = '${fields['words'] ?? ''}'.trim();
    if (fields.containsKey('home_quote')) quote = (fields['home_quote'] as num?)?.toDouble();
    if (fields.containsKey('home_currency')) currency = (fields['home_currency'] as String?)?.toUpperCase();
    if (fields.containsKey('rate')) rate = (fields['rate'] as num?)?.toDouble();
    if (words.length < 10 ||
        words.length > 600 ||
        (quote == null) != (currency == null) ||
        (quote != null && (quote < 1 || quote > 99999999)) ||
        (rate != null && (rate < 0.01 || rate > 100000)) ||
        (currency != null && !RegExp(r'^[A-Z]{3}$').hasMatch(currency))) {
      return _no('field_invalid');
    }
    _words = words;
    _homeQuote = quote;
    _currency = currency;
    _rate = rate;
    if (fields['cities'] case final List<Object?> c) {
      _cities = [for (final k in c) ?AbMetro.from(k)];
    }
    if (fields.containsKey('passport_ok')) _passport = fields['passport_ok'] as bool?;
    if (fields.containsKey('away_ok')) _away = fields['away_ok'] as bool?;
    if (fields.containsKey('companion')) _companion = fields['companion'] as bool?;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> close(String kase) async {
    if (_mineRefuse<bool>(kase) case final no?) return no;
    for (final r in _reqs) {
      if (r.status.open) r.status = AbAsk.withdrawn;
    }
    _open = false;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> delete(String kase) async {
    if (_mineRefuse<bool>(kase) case final no?) return no;
    _case = null;
    _files.clear();
    _reqs.clear();
    _quotes.clear();
    _plans.clear();
    _trip.clear();
    _msgs.clear();
    _looks.clear();
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String>> addFile(String kase, AbFileKind kind, String name, PickedDoc doc) async {
    if (_mineRefuse<String>(kase) case final no?) return no;
    if (!_open) return _no('case_closed');
    if (doc.mime == null || doc.size > PickedDoc.maxBytes) return _no('file_missing');
    final n = name.trim();
    if (n.isEmpty || n.length > 80) return _no('field_invalid');
    if (_files.length >= 20) return _no('too_many');
    final id = _id('f');
    _files.add((id: id, kind: kind, name: n, at: _now));
    return MAnswer.ok(id);
  }

  @override
  Future<MAnswer<bool>> removeFile(String file) async {
    if (!_files.any((f) => f.id == file)) return _no('not_found');
    _files.removeWhere((f) => f.id == file);
    for (final r in _reqs) {
      r.files.remove(file);
    }
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String>> fileLink(String file) async {
    final f = _files.where((x) => x.id == file).firstOrNull;
    if (f == null) return _no('not_found');
    if (asManager != null) _looks.add((who: 'Your case manager', file: f.name, at: _now));
    return MAnswer.ok('https://example.invalid/abroad/${f.id}');
  }

  @override
  Future<MAnswer<List<AbHospital>>> hospitals(String kase) async {
    if (_mineRefuse<List<AbHospital>>(kase) case final no?) return no;
    final wanted = _cities.isEmpty ? AbMetro.values : _cities;
    final list =
        [
          for (final h in desks)
            if (h.takes && (h.treatments.isEmpty || h.treatments.contains(_treatment.key)))
              AbHospital(
                orgId: h.org,
                name: h.name,
                city: h.city,
                metro: _metroOf(h.city),
                accreditations: h.acc,
                replyHours: h.hours,
                first: wanted.contains(_metroOf(h.city)),
                asked: _reqs.any((r) => r.org == h.org),
              ),
        ]..sort((a, b) {
          final f = (b.first ? 1 : 0).compareTo(a.first ? 1 : 0);
          return f != 0 ? f : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
    return MAnswer.ok(list);
  }

  static AbMetro? _metroOf(String city) => switch (city.trim().toLowerCase()) {
    'delhi' || 'new delhi' || 'gurugram' || 'gurgaon' || 'noida' => AbMetro.delhi,
    'mumbai' || 'navi mumbai' || 'thane' => AbMetro.mumbai,
    'bengaluru' || 'bangalore' => AbMetro.bengaluru,
    'chennai' => AbMetro.chennai,
    'hyderabad' || 'secunderabad' => AbMetro.hyderabad,
    'kolkata' || 'howrah' => AbMetro.kolkata,
    'ahmedabad' || 'gandhinagar' => AbMetro.ahmedabad,
    'pune' => AbMetro.pune,
    _ => null,
  };

  @override
  Future<MAnswer<int>> send(String kase, List<String> orgs, List<String> files) async {
    if (_mineRefuse<int>(kase) case final no?) return no;
    if (!_open) return _no('case_closed');
    if (_passport != true || _away != true) return _no('travel_first');
    if (orgs.isEmpty || files.any((f) => !_files.any((x) => x.id == f))) return _no('field_invalid');
    if (_reqs.where((r) => r.status.open).length + orgs.length > 3) return _no('too_many');
    for (final o in orgs) {
      final h = desks.where((x) => x.org == o).firstOrNull;
      if (h == null || !h.takes) return _no('hospital_unavailable');
      if (_reqs.any((r) => r.org == o)) return _no('already_asked');
    }
    for (final o in orgs) {
      final h = desks.firstWhere((x) => x.org == o);
      _reqs.add(_Req(_id('req'), o, [...files], _now, _now.add(Duration(hours: h.hours))));
    }
    return MAnswer.ok(orgs.length);
  }

  @override
  Future<MAnswer<bool>> shareFile(String request, String file) async {
    final r = _reqs.where((x) => x.id == request).firstOrNull;
    if (r == null || !_files.any((f) => f.id == file)) return _no('not_found');
    if (!r.status.open) return _no('request_closed');
    if (!r.files.contains(file)) r.files.add(file);
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> withdraw(String request) async {
    final r = _reqs.where((x) => x.id == request).firstOrNull;
    if (r == null) return _no('not_found');
    if (!r.status.open) return _no('request_closed');
    if (_plans.any((p) => p.answer == 'yes' && _quotes.any((q) => q.id == p.quote && q.request == r.id))) {
      return _no('plan_agreed');
    }
    r.status = AbAsk.withdrawn;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> choose(String quote) async {
    final q = _quotes.where((x) => x.id == quote).firstOrNull;
    if (q == null || q.status == AbQuoteStatus.draft) return _no('not_found');
    final r = _reqs.firstWhere((x) => x.id == q.request);
    if (_plans.any((p) => p.answer == 'yes')) return _no('plan_agreed');
    if (q.status != AbQuoteStatus.sent || !r.status.open) return _no('quote_closed');
    if (q.draft.validUntil.isBefore(_today)) return _no('quote_expired');
    for (final other in _reqs) {
      if (other.status == AbAsk.chosen && other.id != r.id) {
        other.status = AbAsk.quoted;
        _plans.removeWhere((p) => p.answer == null && _quotes.any((x) => x.id == p.quote && x.request == other.id));
      }
    }
    for (final x in _quotes) {
      if (x.request == r.id && x.status == AbQuoteStatus.chosen) x.status = AbQuoteStatus.superseded;
      if (x.request != r.id && x.status == AbQuoteStatus.chosen) x.status = AbQuoteStatus.sent;
    }
    q.status = AbQuoteStatus.chosen;
    r.status = AbAsk.chosen;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String?>> answerPlan(String plan, {required bool yes}) async {
    final p = _plans.where((x) => x.id == plan).firstOrNull;
    if (p == null) return _no('not_found');
    if (p.answer != null) return _no('already_answered');
    p
      ..answer = yes ? 'yes' : 'no'
      ..answered = _now;
    if (!yes) return const MAnswer.ok(null);
    p.code = _plans.where((x) => x.code != null).firstOrNull?.code ?? _code();
    return MAnswer.ok(p.code);
  }

  static String _code() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(6, (_) => alphabet[r.nextInt(alphabet.length)]).join();
  }

  @override
  Future<MAnswer<String>> addTrip(String kase, AbTripKind what, String words, int paise) async {
    if (_mineRefuse<String>(kase) case final no?) return no;
    return _trip1(what, words, paise, manager: false);
  }

  MAnswer<String> _trip1(AbTripKind what, String words, int paise, {required bool manager}) {
    final w = words.trim();
    if (w.length < 3 || w.length > 160 || paise < 0 || paise > 10000000000) return _no('field_invalid');
    final id = _id('t');
    _trip.add((id: id, what: what, words: w, paise: paise, manager: manager));
    return MAnswer.ok(id);
  }

  @override
  Future<MAnswer<bool>> removeTrip(String line) async {
    if (!_trip.any((t) => t.id == line)) return _no('not_found');
    _trip.removeWhere((t) => t.id == line);
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> say(String kase, String words) async {
    if (_mineRefuse<bool>(kase) case final no?) return no;
    final w = words.trim();
    if (w.isEmpty || w.length > 1000) return _no('field_invalid');
    final today = _msgs.where((m) => !m.manager && _now.difference(m.at).inHours < 24).length;
    if (today >= 30) return _no('too_many');
    _msgs.add((id: _id('m'), manager: false, words: w, at: _now, seen: null));
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> seen(String kase) async {
    for (var i = 0; i < _msgs.length; i++) {
      final m = _msgs[i];
      if (m.manager && m.seen == null) {
        _msgs[i] = (id: m.id, manager: m.manager, words: m.words, at: m.at, seen: _now);
      }
    }
    return const MAnswer.ok(true);
  }

  // ------------------------------------------------------------------------------------------------ the case manager

  MAnswer<T>? _managerRefuse<T>() =>
      asManager == null || !managers.any((m) => m.id == asManager) ? _no('not_a_case_manager') : null;

  @override
  Future<MAnswer<CmBoard>> cmCases() async {
    if (_managerRefuse<CmBoard>() case final no?) return no;
    final name = managers.firstWhere((m) => m.id == asManager).name;
    final mine = _case != null && _open && _manager == asManager;
    final waiting = _case != null && _open && _manager == null;
    final v = _case == null ? null : _view();
    final lastManager = _msgs.where((m) => m.manager).lastOrNull?.at;
    return MAnswer.ok(
      CmBoard(
        name: name,
        mine: [
          if (mine && v != null)
            CmRow(
              id: v.id,
              firstName: 'Maya',
              country: v.country,
              treatment: v.treatment,
              stage: v.stage,
              updatedAt: _now,
              unread: _msgs.where((m) => !m.manager && (lastManager == null || m.at.isAfter(lastManager))).length,
              late: _reqs.where((r) => r.status == AbAsk.asked && r.dueAt.isBefore(_now)).length,
            ),
        ],
        waiting: [
          if (waiting && v != null)
            CmRow(id: v.id, country: v.country, treatment: v.treatment, stage: AbStage.file, updatedAt: _created),
        ],
      ),
    );
  }

  @override
  Future<MAnswer<bool>> cmTake(String kase) async {
    if (_managerRefuse<bool>() case final no?) return no;
    if (_case != kase || _manager != null || !_open) return _no('already_taken');
    _manager = asManager;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<AbCase>> cmCase(String kase) async {
    if (_managerRefuse<AbCase>() case final no?) return no;
    if (_case != kase || _manager != asManager) return _no('not_found');
    final recent = _looks.where(
      (l) => l.who == 'Your case manager' && l.file == null && _now.difference(l.at).inMinutes < 10,
    );
    if (recent.isEmpty) _looks.add((who: 'Your case manager', file: null, at: _now));
    return MAnswer.ok(_view(forManager: true));
  }

  @override
  Future<MAnswer<bool>> cmReply(String kase, String words) async {
    if (_managerRefuse<bool>() case final no?) return no;
    if (_case != kase || _manager != asManager) return _no('not_found');
    final w = words.trim();
    if (w.isEmpty || w.length > 1000) return _no('field_invalid');
    _msgs.add((id: _id('m'), manager: true, words: w, at: _now, seen: null));
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String>> cmTripAdd(String kase, AbTripKind what, String words, int paise) async {
    if (_managerRefuse<String>() case final no?) return no;
    if (_case != kase || _manager != asManager) return _no('not_found');
    return _trip1(what, words, paise, manager: true);
  }

  // ------------------------------------------------------------------------------------------------ the desk

  MAnswer<T>? _deskRefuse<T>(String org) {
    if (!desks.any((h) => h.org == org)) return _no('not_in_org');
    if (!const {'owner', 'admin', 'doctor', 'billing', 'insurance'}.contains(role)) return _no('not_your_part');
    return null;
  }

  @override
  Future<MAnswer<DeskAbroad>> desk(String org) async {
    if (_deskRefuse<DeskAbroad>(org) case final no?) return no;
    final h = desks.firstWhere((x) => x.org == org);
    final v = _case == null ? null : _view();
    return MAnswer.ok(
      DeskAbroad(
        role: role,
        takesCases: h.takes,
        accreditations: h.acc,
        treatments: [for (final k in h.treatments) AbTreatment.from(k)],
        replyHours: h.hours,
        feesSet: fees != null,
        requests: [
          for (final r in _reqs)
            if (r.org == org && r.status.open && v != null)
              DeskRow(
                id: r.id,
                treatment: v.treatment,
                country: v.country,
                firstName: 'Maya',
                sentAt: r.sentAt,
                dueAt: r.dueAt,
                status: r.status,
                late: r.status == AbAsk.asked && r.dueAt.isBefore(_now),
                planAnswer: _plans
                    .where((p) => _quotes.any((q) => q.id == p.quote && q.request == r.id))
                    .lastOrNull
                    ?.answer,
              ),
        ]..sort((a, b) => (b.status == AbAsk.asked ? 1 : 0).compareTo(a.status == AbAsk.asked ? 1 : 0)),
      ),
    );
  }

  @override
  Future<MAnswer<bool>> deskSet(
    String org, {
    required bool takes,
    required List<String> accreditations,
    required List<AbTreatment> treatments,
    required int replyHours,
  }) async {
    if (_deskRefuse<bool>(org) case final no?) return no;
    if (role != 'owner' && role != 'admin') return _no('admin_only');
    if (accreditations.any((a) => a != 'NABH' && a != 'JCI') || replyHours < 12 || replyHours > 240) {
      return _no('field_invalid');
    }
    final i = desks.indexWhere((h) => h.org == org);
    final h = desks[i];
    desks[i] = (
      org: h.org,
      name: h.name,
      city: h.city,
      acc: [...accreditations],
      takes: takes,
      treatments: [for (final t in treatments) t.key],
      hours: replyHours,
    );
    return const MAnswer.ok(true);
  }

  _Req? _deskReq(String org, String request) =>
      _reqs.where((r) => r.id == request && r.org == org && r.status.open).firstOrNull;

  @override
  Future<MAnswer<DeskRequest>> deskRequest(String org, String request) async {
    if (_deskRefuse<DeskRequest>(org) case final no?) return no;
    final r = _deskReq(org, request);
    if (r == null) return _no('not_found');
    _looks.add((who: _orgName(org) ?? '', file: null, at: _now));
    final v = _view();
    final plan = _plans.where((p) => _quotes.any((q) => q.id == p.quote && q.request == r.id)).lastOrNull;
    return MAnswer.ok(
      DeskRequest(
        id: r.id,
        role: role,
        status: r.status,
        sentAt: r.sentAt,
        dueAt: r.dueAt,
        treatment: v.treatment,
        words: v.words,
        firstName: 'Maya',
        age: 34,
        country: v.country,
        cities: v.cities,
        fromDate: v.fromDate,
        toDate: v.toDate,
        companion: v.companion,
        files: [
          for (final f in v.files)
            if (r.files.contains(f.id)) f,
        ],
        quotes: [
          for (final q in _quotes)
            if (q.request == r.id) q.view(),
        ]..sort((a, b) => a.version.compareTo(b.version)),
        plan: plan?.view(),
        fullName: _plans.any((p) => p.answer == 'yes' && _quotes.any((q) => q.id == p.quote && q.request == r.id))
            ? 'Maya Patel'
            : null,
      ),
    );
  }

  @override
  Future<MAnswer<String>> quoteSave(String org, String request, AbQuoteDraft quote, List<AbQuoteLine> lines) async {
    if (_deskRefuse<String>(org) case final no?) return no;
    final r = _deskReq(org, request);
    if (r == null) return _no('not_found');
    if (lines.isEmpty || lines.length > 40) return _no('lines_needed');
    final bad =
        quote.doctorName.trim().length < 3 ||
        quote.doctorReg.trim().length < 3 ||
        quote.notIncluded.trim().length < 5 ||
        quote.complicationRule.trim().length < 10 ||
        quote.nightsCity < 1 ||
        quote.nightsCity > 180 ||
        quote.nightsHospital < 0 ||
        quote.nightsCity < quote.nightsHospital ||
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(quote.firstTime) ||
        lines.any((l) => l.what.trim().length < 2 || l.paise < 0);
    if (bad) return _no('field_invalid');
    if (lines.where((l) => l.included).fold(0, (a, l) => a + l.paise) <= 0) return _no('lines_needed');
    final draft = _quotes.where((q) => q.request == r.id && q.status == AbQuoteStatus.draft).firstOrNull;
    if (draft != null) {
      draft
        ..draft = quote
        ..lines = [...lines]
        ..saved = _now;
      return MAnswer.ok(draft.id);
    }
    final v = _quotes.where((q) => q.request == r.id).fold(0, (a, q) => max(a, q.version)) + 1;
    final q = _Quote(_id('q'), r.id, v, quote, [...lines]);
    _quotes.add(q);
    return MAnswer.ok(q.id);
  }

  @override
  Future<MAnswer<bool>> quoteSend(String org, String quote) async {
    if (_deskRefuse<bool>(org) case final no?) return no;
    final q = _quotes.where((x) => x.id == quote).firstOrNull;
    final r = q == null ? null : _deskReq(org, q.request);
    if (q == null || r == null) return _no('not_found');
    if (q.status != AbQuoteStatus.draft) return _no('already_sent');
    if (q.draft.firstDay.isBefore(_today) || q.draft.validUntil.isBefore(_today)) return _no('dates_past');
    final f = fees;
    if (f == null) return _no('fees_not_set');
    for (final x in _quotes) {
      if (x.request == r.id && x.status == AbQuoteStatus.sent) x.status = AbQuoteStatus.superseded;
    }
    q
      ..status = AbQuoteStatus.sent
      ..fee = f.fee
      ..share = f.share
      ..sharePaise = (f.share * q.package).round()
      ..sent = _now;
    if (r.status == AbAsk.asked) r.status = AbAsk.quoted;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> decline(String org, String request, String words) async {
    if (_deskRefuse<bool>(org) case final no?) return no;
    final r = _deskReq(org, request);
    if (r == null) return _no('not_found');
    final w = words.trim();
    if (w.length < 5 || w.length > 400) return _no('field_invalid');
    r
      ..status = AbAsk.declined
      ..declined = w;
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<String>> planSign(String org, String quote, AbPlanDraft plan) async {
    if (_deskRefuse<String>(org) case final no?) return no;
    if (!const {'owner', 'admin', 'doctor'}.contains(role)) return _no('not_your_part');
    final q = _quotes.where((x) => x.id == quote).firstOrNull;
    final r = q == null ? null : _reqs.where((x) => x.id == q.request && x.org == org).firstOrNull;
    if (q == null || r == null) return _no('not_found');
    if (q.status != AbQuoteStatus.chosen || r.status != AbAsk.chosen) return _no('not_chosen');
    if (plan.words.trim().length < 20 ||
        plan.mayChange.trim().length < 5 ||
        plan.signedName.trim().length < 3 ||
        plan.nightsCity < 1 ||
        plan.nightsCity < plan.nightsHospital) {
      return _no('field_invalid');
    }
    if (plan.firstDay.isBefore(_today)) return _no('dates_past');
    _plans.removeWhere((p) => p.answer == null);
    final p = _Plan(_id('plan'), q.id, plan);
    _plans.add(p);
    return MAnswer.ok(p.id);
  }

  @override
  Future<MAnswer<DeskPass>> pass(String org, String code) async {
    if (_deskRefuse<DeskPass>(org) case final no?) return no;
    final c = code.toUpperCase().replaceAll(RegExp(r'[\s\-.]'), '').replaceAll('0', 'O').replaceAll('1', 'I');
    final p = _plans.where((x) => x.code == c && x.answer == 'yes').firstOrNull;
    final q = p == null ? null : _quotes.firstWhere((x) => x.id == p.quote);
    final r = q == null ? null : _reqs.firstWhere((x) => x.id == q.request);
    if (p == null || q == null || r == null || r.org != org) return _no('not_found');
    _looks.add((who: _orgName(org) ?? '', file: null, at: _now));
    return MAnswer.ok(
      DeskPass(fullName: 'Maya Patel', country: home ?? 'US', treatment: _treatment, plan: p.view(), quote: q.view()),
    );
  }
}
