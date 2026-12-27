import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../her/her.dart' show herToday, parseDay;
import '../meds/meds.dart' show MedsView, medsViewFrom;
import '../records/records.dart' show PaperRecord;
import '../stay/stay.dart' show StaySteps;

/// Fam (wave G, part 2; docs/product/specs/fam.md: FM), from the canvas's fam boards: looking out for an adult in your
/// family. They say yes on their own phone and choose what you see; they can change it or stop any time; everything you
/// open of theirs is in their "who looked". "I'm okay" once a day, and a note by 11 am when it hasn't come. Under 18, a
/// parent looks after it (people you manage), so a teen can't join.

enum FamShare {
  visits('visits', 'Appointments', 'Where and when', 'appointments'),
  medicines('medicines', 'Medicines today', 'What’s taken and what’s still due', 'medicines today'),
  records('records', 'Reports and prescriptions', 'The papers you keep in your records', 'reports'),
  okay('okay', 'I’m okay, once a day', 'One tap a day. If it hasn’t come by 11, they get a note', 'I’m okay'),
  hospital(
    'hospital',
    'A hospital stay',
    'Where you are and the steps home, only for a stay you linked. Never the bill or what the doctors wrote',
    'a hospital stay',
  );

  const FamShare(this.server, this.label, this.line, this.short);
  final String server;
  final String label;
  final String line;

  /// How it reads in a sentence ("Sees appointments, I’m okay").
  final String short;
  static FamShare? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
  static Set<FamShare> all(Object? list) => {for (final x in (list is List ? list : const [])) ?of(x)};
}

enum FamRelation {
  mother('mother', 'Mother'),
  father('father', 'Father'),
  grandmother('grandmother', 'Grandmother'),
  grandfather('grandfather', 'Grandfather'),
  partner('partner', 'Partner'),
  sibling('sibling', 'Brother or sister'),
  friend('friend', 'Friend'),
  other('other', 'Someone else');

  const FamRelation(this.server, this.label);
  final String server;
  final String label;
  static FamRelation of(Object? w) => values.where((x) => x.server == w).firstOrNull ?? other;
}

DateTime? _at(Object? s) => s is String ? DateTime.tryParse(s)?.toUtc() : null;

/// Someone you look out for (or an invite still open).
@immutable
class FamLink {
  const FamLink({
    required this.id,
    required this.name,
    required this.relation,
    required this.active,
    this.shares = const {},
    this.code,
    this.expired = false,
    this.okayAt,
  });
  final String id;
  final String name;
  final FamRelation relation;
  final bool active;
  final Set<FamShare> shares;
  final String? code;
  final bool expired;
  final DateTime? okayAt;

  static FamLink? fromJson(Object? j) => j is Map && j['id'] is String
      ? FamLink(
          id: j['id'] as String,
          name: '${j['name']}',
          relation: FamRelation.of(j['relation']),
          active: j['status'] == 'active',
          shares: FamShare.all(j['shares']),
          code: j['code'] as String?,
          expired: j['expired'] == true,
          okayAt: _at(j['okay_at']),
        )
      : null;
}

/// Someone who looks out for you, and what you share with them.
@immutable
class FamWatcher {
  const FamWatcher({required this.id, required this.name, required this.relation, this.shares = const {}});
  final String id;
  final String name;
  final FamRelation relation;
  final Set<FamShare> shares;

  static FamWatcher? fromJson(Object? j) => j is Map && j['id'] is String
      ? FamWatcher(
          id: j['id'] as String,
          name: '${j['name']}',
          relation: FamRelation.of(j['relation']),
          shares: FamShare.all(j['shares']),
        )
      : null;
}

@immutable
class FamView {
  const FamView({
    required this.today,
    this.teen = false,
    this.lookOutFor = const [],
    this.lookOutForMe = const [],
    this.okayToday,
    this.sharesOkay = false,
    this.on = true,
  });
  final DateTime today;

  /// False while the account can't keep fam yet (its migration isn't deployed): every fam screen says so.
  final bool on;
  final bool teen;
  final List<FamLink> lookOutFor;
  final List<FamWatcher> lookOutForMe;
  final DateTime? okayToday;
  final bool sharesOkay;

  static FamView? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    return FamView(
      today: parseDay(r['today']) ?? fallbackToday,
      teen: r['teen'] == true,
      lookOutFor: [
        for (final x in (r['i_look_out_for'] is List ? r['i_look_out_for'] as List : const [])) ?FamLink.fromJson(x),
      ],
      lookOutForMe: [
        for (final x in (r['look_out_for_me'] is List ? r['look_out_for_me'] as List : const []))
          ?FamWatcher.fromJson(x),
      ],
      okayToday: _at(r['okay_today']),
      sharesOkay: r['shares_okay'] == true,
    );
  }
}

@immutable
class FamVisit {
  const FamVisit({required this.startsAt, required this.token, required this.doctor, this.place});
  final DateTime startsAt;
  final int token;
  final String doctor;
  final String? place;
}

/// What someone shares with you, and only that.
@immutable
class FamMember {
  const FamMember({
    required this.id,
    required this.name,
    required this.relation,
    required this.today,
    this.shares = const {},
    this.okayAt,
    this.visits,
    this.meds,
    this.records,
    this.stays,
  });
  final String id;
  final String name;
  final FamRelation relation;
  final DateTime today;
  final Set<FamShare> shares;
  final DateTime? okayAt;
  final List<FamVisit>? visits;
  final MedsView? meds;
  final List<PaperRecord>? records;

  /// Their own hospital stays linked to their account, admitted or home in the last 14 days: where, and the steps.
  final List<FamStay>? stays;

  static FamMember? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map || r['id'] is! String) return null;
    final today = parseDay(r['today']) ?? fallbackToday;
    return FamMember(
      id: r['id'] as String,
      name: '${r['name']}',
      relation: FamRelation.of(r['relation']),
      today: today,
      shares: FamShare.all(r['shares']),
      okayAt: _at(r['okay_at']),
      visits: r['visits'] is List
          ? [
              for (final v in r['visits'] as List)
                if (v is Map && _at(v['starts_at']) != null)
                  FamVisit(
                    startsAt: _at(v['starts_at'])!,
                    token: (v['token'] as num?)?.toInt() ?? 0,
                    doctor: '${v['doctor']}',
                    place: v['place'] as String?,
                  ),
            ]
          : null,
      meds: r['medicines'] is Map ? medsViewFrom(r['medicines'], today) : null,
      records: r['records'] is List ? [for (final x in r['records'] as List) ?PaperRecord.fromJson(x)] : null,
      stays: r['hospital'] is List
          ? [
              for (final x in r['hospital'] as List)
                if (x is Map && _at(x['admitted_at']) != null)
                  FamStay(
                    hospital: '${x['hospital']}',
                    city: x['city'] as String?,
                    home: x['status'] == 'discharged',
                    admittedAt: _at(x['admitted_at'])!,
                    expectedHome: parseDay(x['expected_home']),
                    steps: x['steps'] is Map ? StaySteps.from((x['steps'] as Map).cast()) : null,
                  ),
            ]
          : null,
    );
  }
}

/// WEEKLY: one person's last seven days, from what they share with you (or, for someone you manage, from your own
/// account): counts only, as `fam_weekly` sends them. A part they don't share is null.
@immutable
class FamWeekPerson {
  const FamWeekPerson({
    required this.id,
    required this.name,
    required this.relation,
    this.managed = false,
    this.shares = const {},
    this.okayDays,
    this.visitsSeen,
    this.next,
    this.meds,
    this.papersAdded,
  });
  final String id;
  final String name;
  final FamRelation relation;

  /// Someone you manage (in your account), not someone who shares from theirs.
  final bool managed;
  final Set<FamShare> shares;
  final int? okayDays;
  final int? visitsSeen;
  final ({DateTime at, String doctor})? next;
  final MedsView? meds;
  final int? papersAdded;

  /// Nothing to show: they share none of what the week reads.
  bool get empty => okayDays == null && visitsSeen == null && meds == null && papersAdded == null;

  static FamWeekPerson? from(Object? r, DateTime today) {
    if (r is! Map || r['id'] is! String) return null;
    final v = r['visits'] is Map ? r['visits'] as Map : null;
    final n = v?['next'] is Map ? v!['next'] as Map : null;
    final nextAt = _at(n?['starts_at']);
    return FamWeekPerson(
      id: r['id'] as String,
      name: '${r['name']}',
      relation: FamRelation.of(r['relation']),
      managed: r['kind'] == 'managed',
      shares: FamShare.all(r['shares']),
      okayDays: (r['okay_days'] as num?)?.toInt(),
      visitsSeen: (v?['seen'] as num?)?.toInt(),
      next: nextAt == null ? null : (at: nextAt, doctor: '${n!['doctor']}'),
      meds: r['medicines'] is Map ? medsViewFrom(r['medicines'], today) : null,
      papersAdded: r['records'] is Map ? ((r['records'] as Map)['added'] as num?)?.toInt() : null,
    );
  }
}

@immutable
class FamWeek {
  const FamWeek({required this.from, required this.today, this.people = const []});
  final DateTime from;
  final DateTime today;
  final List<FamWeekPerson> people;

  static FamWeek? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    final today = parseDay(r['today']) ?? fallbackToday;
    return FamWeek(
      from: parseDay(r['from']) ?? today.subtract(const Duration(days: 6)),
      today: today,
      people: [for (final x in (r['people'] is List ? r['people'] as List : const [])) ?FamWeekPerson.from(x, today)],
    );
  }
}

/// Someone's hospital stay as fam sees it: never the bill, the papers or what the doctors wrote.
@immutable
class FamStay {
  const FamStay({
    required this.hospital,
    this.city,
    this.home = false,
    required this.admittedAt,
    this.expectedHome,
    this.steps,
  });
  final String hospital;
  final String? city;
  final bool home;
  final DateTime admittedAt;
  final DateTime? expectedHome;
  final StaySteps? steps;
}

@immutable
class Looked {
  const Looked({required this.who, required this.what, required this.at});
  final String who;
  final FamShare what;
  final DateTime at;
}

/// The words a person sends with the code: how to join, nothing about health.
String famInviteMessage(String code) =>
    'I’d like to look out for you on ApneDoctors. Open the app, go to Fam, tap “I have a code” and enter '
    '${code.substring(0, 4)}-${code.substring(4)}. You choose what I can see, and you can stop any time.';

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class FamCopy {
  static const label = 'FAM';

  /// While the account can't keep fam yet: said plainly, never a sample and never an error.
  static const soonTitle = 'Fam switches on soon';
  static const soonLine =
      'Inviting someone, joining with a code and sharing with each other switch on soon. The people you manage are '
      'here already, through you.';
  static const couldNotLoad = 'Your fam couldn’t load. Check your connection, then try again.';
  static const notSaved = 'That didn’t go through. Check your connection, then try again.';
  static const tryAgain = 'Try again';

  // a hospital stay they linked and share: where and the steps home, nothing else
  static const noStay = 'Not in a hospital that uses ApneDoctors right now.';
  static String stayAt(FamStay x) => x.city == null ? x.hospital : '${x.hospital}, ${x.city}';
  static String stayLine(FamStay x, DateTime now) {
    final d = now.difference(x.admittedAt).inDays;
    if (x.home) return 'Home again. The steps stay here for 14 days.';
    final since = d <= 0 ? 'Admitted today' : 'Admitted $d day${d == 1 ? '' : 's'} ago';
    return x.expectedHome == null ? since : '$since · home expected ${_dayShort(x.expectedHome!)}';
  }

  static String _dayShort(DateTime d) =>
      '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';

  // FM-01 home
  static const title = 'your\nfam.';
  static const why = 'Look out for each other. They choose what you see; you choose what they see.';
  static const lookOutFor = 'YOU LOOK OUT FOR';
  static const lookOutForMe = 'LOOK OUT FOR YOU';
  static const nobody = 'Nobody yet. Add a parent, a grandparent or a partner.';
  static String invited(String code) => 'Invited · code ${code.substring(0, 4)}-${code.substring(4)}';
  static const expired = 'The code ran out. Invite them again.';
  static const sendAgain = 'Send again';
  static const okayNotYet = 'Hasn’t said I’m okay yet today';
  static String okaySaid(String time) => 'Said I’m okay at $time';
  static String sees(Set<FamShare> s) => s.isEmpty
      ? 'Sees nothing yet'
      : 'Sees ${[for (final x in FamShare.values)
          if (s.contains(x)) x.short].join(', ')}';
  static const add = 'Add to your fam';
  static const haveCode = 'I have a code';
  static const whoLooked = 'Who looked at your things';
  static const whoLookedLine = 'Every time someone in your fam opens something of yours';
  static const nobodyForMe = 'Nobody yet. When someone sends you a code, join their fam here.';
  static const children = 'A child or a teen? Add them when you book: you look after it until they’re 18.';

  // FM-05 I'm okay
  static const okayTitle = 'I’m okay';
  static const okayLine = 'One tap tells your fam you’re fine today.';
  static const okayButton = 'I’m okay today';
  static String okayDone(String time) => 'You told your fam at $time.';

  // FM-02 add
  static const addTitle = 'add to\nyour fam.';
  static const addWhy =
      '18 or over: they get a code, say yes on their own phone and pick what you see. Nothing is '
      'shared until they do, and they can stop any time.';
  static const who = 'WHO IS IT';
  static const nameField = 'Their name';
  static const nameHint = 'Papa, Ba, Riya';
  static const needName = 'Their name, so you know who’s who.';
  static const makeCode = 'Make their code';
  static const codeTitle = 'send them\nthis code.';
  static String codeWhy(String name) => 'It works for 7 days. When $name says yes, you’ll see it here.';
  static const sendWhatsApp = 'Send on WhatsApp';
  static const sendText = 'Send as a text';
  static const done = 'Done';
  static const tooMany = 'You have 10 codes waiting. Wait for some to be used or run out.';

  // FM-03 join
  static const joinTitle = 'join a\nfam.';
  static const joinWhy = 'Enter the code someone sent you.';
  static const codeField = 'The code';
  static const codeHint = '8 letters and numbers, like ABCD-2345';
  static const check = 'Check the code';
  static String wantsTitle(String from) => '$from wants to\nlook out for you.';
  static const wantsWhy =
      'Choose what they can see. Nothing is shared until you say yes, and you can change it or '
      'stop any time. They’re told only that you joined.';
  static String join(String from) => 'Join $from’s fam';
  static String joined(String from) => 'You joined $from’s fam.';
  static const notFound = 'That code doesn’t work. Check it with the person who sent it.';
  static const codeExpired = 'That code ran out. Ask them for a new one.';

  /// OP2-02: a code that ran out, with who sent it.
  static String codeExpiredFrom(String who) => '$who’s code ran out. Ask $who for a new one.';
  static const ownCode = 'That’s your own code. Send it to the person you want to look out for.';
  static const already = 'You’re already in their fam.';
  static const notForAge = 'Fam is for 18 and over. Under 18, a parent looks after your care with you.';

  // FM-04 what you share
  static String shareTitle(String name) => 'what $name\nsees.';
  static const shareWhy = 'Change it any time. They see only what’s on.';
  static const saveShares = 'Save';
  static String stop(String name) => 'Stop sharing with $name';
  static String stopTitle(String name) => 'stop sharing\nwith $name?';
  static const stopWhy = 'They won’t see anything of yours from now. You can join again with a new code.';
  static const stopYes = 'Stop sharing';
  static const notNow = 'Not now';

  // FM-06 a member
  static String memberWhy(FamRelation r) => '${r.label}. They chose what you see here.';
  static const appointments = 'APPOINTMENTS';
  static const noAppointments = 'Nothing coming up.';
  static const medicinesToday = 'MEDICINES TODAY';
  static const noMedicines = 'No medicines today.';
  static const papers = 'REPORTS AND PRESCRIPTIONS';
  static const noPapers = 'Nothing kept yet.';
  static const sharesNothing = 'They haven’t shared anything yet.';
  static String stopLooking(String name) => 'Stop looking out for $name';
  static String stopLookingTitle(String name) => 'stop looking\nout for $name?';
  static const stopLookingWhy = 'You won’t see anything of theirs from now. They can invite you, or you them, again.';
  static const logged = 'Opening this is written in their “who looked”.';

  // FM-07 who looked
  static const lookedTitle = 'who\nlooked.';
  static const lookedWhy = 'Every time someone in your fam opens something of yours. The last 90 days.';
  static const nobodyLooked = 'Nobody has opened anything of yours.';
  static String lookedLine(String who, FamShare what) => '$who opened your ${what.short}';
}

// ---------------------------------------------------------------------------------------------------------------------
// the server

abstract class FamService {
  /// What a write answers while the account can't keep fam yet ([FamView.on] is false).
  static const off = 'fam_off';

  Future<FamView?> view();

  /// The code, or null with the refusal's word in [FamResult.word].
  Future<({String? code, String? word})> invite(String name, FamRelation relation);

  /// Who asks, or the refusal's word; a code that ran out still names who sent it in `sentBy` (OP2-02).
  Future<({String? from, String? word, String? sentBy})> preview(String code);
  Future<String?> join(String code, Set<FamShare> shares);
  Future<String?> setShares(String linkId, Set<FamShare> shares);
  Future<String?> leave(String linkId);
  Future<FamMember?> member(String linkId);
  Future<DateTime?> okayToday();
  Future<List<Looked>?> whoLooked();

  /// WEEKLY: each person's last seven days; opening it is a look at what each shares, in their "who looked".
  Future<FamWeek?> weekly();
}

class SupabaseFamService implements FamService {
  SupabaseFamService(this.client, {DateTime Function()? now}) : now = now ?? DateTime.now;
  final SupabaseClient client;
  final DateTime Function() now;
  static const _limit = Duration(seconds: 12);

  Future<Object?> _rpc(String fn, [Map<String, Object?>? params]) =>
      client.rpc<dynamic>(fn, params: params).timeout(_limit);

  /// The account doesn't have this function yet (PostgREST's "not in the schema cache"): switched on later.
  static bool _missing(PostgrestException e) => e.code == 'PGRST202' || e.code == '42883';

  static String _word(PostgrestException e) => _missing(e) ? FamService.off : e.message;

  List<String> _shares(Set<FamShare> s) => [
    for (final x in FamShare.values)
      if (s.contains(x)) x.server,
  ];

  Future<String?> _write(String fn, Map<String, Object?> params) async {
    try {
      await _rpc(fn, params);
      return null;
    } on PostgrestException catch (e) {
      return _word(e);
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<FamView?> view() async {
    try {
      return FamView.fromReply(await _rpc('my_fam'), fallbackToday: herToday(now()));
    } on PostgrestException catch (e) {
      return _missing(e) ? FamView(today: herToday(now()), on: false) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<({String? code, String? word})> invite(String name, FamRelation relation) async {
    try {
      final r = await _rpc('fam_invite', {'name': name, 'relation': relation.server});
      return (code: r is Map ? r['code'] as String? : null, word: null);
    } on PostgrestException catch (e) {
      return (code: null, word: _word(e));
    } catch (_) {
      return (code: null, word: 'failed');
    }
  }

  @override
  Future<({String? from, String? word, String? sentBy})> preview(String code) async {
    try {
      final r = await _rpc('fam_preview', {'code': code});
      return (from: r is Map ? r['from'] as String? : null, word: null, sentBy: null);
    } on PostgrestException catch (e) {
      final by = e.details is String && (e.details as String).trim().isNotEmpty ? (e.details as String).trim() : null;
      return (from: null, word: _word(e), sentBy: e.message == 'expired' ? by : null);
    } catch (_) {
      return (from: null, word: 'failed', sentBy: null);
    }
  }

  @override
  Future<String?> join(String code, Set<FamShare> shares) =>
      _write('fam_join', {'code': code, 'shares': _shares(shares)});

  @override
  Future<String?> setShares(String linkId, Set<FamShare> shares) =>
      _write('fam_set_shares', {'link_id': linkId, 'shares': _shares(shares)});

  @override
  Future<String?> leave(String linkId) => _write('fam_leave', {'link_id': linkId});

  @override
  Future<FamMember?> member(String linkId) async {
    try {
      return FamMember.fromReply(await _rpc('fam_member', {'link_id': linkId}), fallbackToday: herToday(now()));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<FamWeek?> weekly() async {
    try {
      return FamWeek.fromReply(await _rpc('fam_weekly'), fallbackToday: herToday(now()));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<DateTime?> okayToday() async {
    try {
      final r = await _rpc('okay_today');
      return r is Map ? _at(r['at']) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Looked>?> whoLooked() async {
    try {
      final r = await _rpc('who_looked');
      return [
        for (final x in (r is List ? r : const []))
          if (x is Map && FamShare.of(x['what']) != null && _at(x['at']) != null)
            Looked(who: '${x['who']}', what: FamShare.of(x['what'])!, at: _at(x['at'])!),
      ];
    } catch (_) {
      return null;
    }
  }
}

final famServiceProvider = Provider<FamService>((ref) => SupabaseFamService(ref.read(supabaseProvider)));

/// The refusal words, in the screen's words.
String famRefusal(String? word, {String? sentBy}) => switch (word) {
  'not_found' => FamCopy.notFound,
  'expired' when sentBy != null => FamCopy.codeExpiredFrom(sentBy),
  'expired' => FamCopy.codeExpired,
  'own_invite' => FamCopy.ownCode,
  'already' => FamCopy.already,
  'not_for_age' => FamCopy.notForAge,
  'too_many' => FamCopy.tooMany,
  FamService.off => FamCopy.soonLine,
  _ => FamCopy.notSaved,
};
