// The network (docs/product/plan/deep/20-network-machines-ai.md, sections 1 and 2): everyone verified, one thread per
// pair, groups, and referrals that wait for the patient's yes. The server decides who is in it and what may be said
// (migration 20261223090000_network); the phone reads, says it in words, and warns before a patient's details go into a
// message (NET-03), which the server refuses anyway.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';

// ---- who --------------------------------------------------------------------------------------------------------------

/// A member of the network as their register or licence says.
class NetPerson {
  const NetPerson({
    required this.id,
    required this.kind,
    required this.name,
    this.doctorId,
    this.title,
    this.council,
    this.registration,
    this.place,
    this.city,
    this.referrals = false,
  });

  /// Their account: who you message and add to groups.
  final String id;

  /// A doctor's own id, which a referral names (null for partners).
  final String? doctorId;

  /// doctor, pharmacy, lab or hospital.
  final String kind;
  final String name;

  /// A doctor's specialty.
  final String? title;
  final String? council;
  final String? registration;
  final String? place;
  final String? city;

  /// A doctor with a practice takes referrals.
  final bool referrals;

  bool get doctor => kind == 'doctor';

  /// "Dr Bela Iyer" for a doctor; a store or lab by its own name.
  String get shown => doctor ? 'Dr $name' : name;

  static NetPerson? parse(Object? raw) {
    if (raw is! Map || raw['id'] is! String || raw['name'] is! String) return null;
    return NetPerson(
      id: raw['id'] as String,
      kind: raw['kind'] as String? ?? 'doctor',
      name: raw['name'] as String,
      doctorId: raw['doctor_id'] as String?,
      title: raw['title'] as String?,
      council: raw['council'] as String?,
      registration: raw['registration_number'] as String?,
      place: raw['place'] as String?,
      city: raw['city'] as String?,
      referrals: raw['referrals'] == true,
    );
  }
}

// ---- threads ----------------------------------------------------------------------------------------------------------

class NetThread {
  const NetThread({
    required this.id,
    required this.group,
    required this.title,
    this.scope,
    this.forKinds = const ['doctor', 'pharmacy', 'lab', 'hospital'],
    this.other,
    this.maker = false,
    this.left = false,
    this.readOnly = false,
    this.members = 2,
    this.lastBody,
    this.lastAt,
    this.lastMine = false,
    this.unread = 0,
  });

  final String id;
  final bool group;
  final String title;

  /// specialty, city, case or open (groups).
  final String? scope;
  final List<String> forKinds;

  /// Who a pair is with; null once they've left the network.
  final NetPerson? other;
  final bool maker;
  final bool left;

  /// The other person left the network, or you left or were removed (NET-04, NET-06).
  final bool readOnly;
  final int members;
  final String? lastBody;
  final DateTime? lastAt;
  final bool lastMine;
  final int unread;

  static NetThread? parse(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    final last = raw['last'];
    final other = NetPerson.parse(raw['with']);
    return NetThread(
      id: raw['id'] as String,
      group: raw['kind'] == 'group',
      title: raw['title'] as String? ?? other?.name ?? NetWords.someoneWhoLeft,
      scope: raw['scope'] as String?,
      forKinds: [for (final k in (raw['for_kinds'] as List? ?? const [])) '$k'],
      other: other,
      maker: raw['maker'] == true,
      left: raw['left'] == true,
      readOnly: raw['read_only'] == true,
      members: (raw['members'] as num?)?.toInt() ?? 0,
      lastBody: last is Map ? last['body'] as String? : null,
      lastAt: last is Map ? DateTime.tryParse('${last['at']}') : null,
      lastMine: last is Map && last['mine'] == true,
      unread: (raw['unread'] as num?)?.toInt() ?? 0,
    );
  }
}

class NetMessage {
  const NetMessage({required this.id, required this.mine, required this.at, this.from, this.body, this.hidden = false});

  final String id;
  final bool mine;

  /// Who sent it (in a group), when it isn't you.
  final String? from;

  /// Null once its sender hid it.
  final String? body;
  final bool hidden;
  final DateTime at;

  static NetMessage? parse(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    return NetMessage(
      id: raw['id'] as String,
      mine: raw['mine'] == true,
      from: raw['from'] as String?,
      body: raw['body'] as String?,
      hidden: raw['hidden'] == true,
      at: DateTime.tryParse('${raw['at']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// A thread as read: its messages, oldest first, and when the other side of a pair last read it.
class NetConversation {
  const NetConversation({required this.thread, required this.messages, this.seenAt});
  final NetThread thread;
  final List<NetMessage> messages;
  final DateTime? seenAt;

  static NetConversation? parse(Object? raw) {
    final t = NetThread.parse(raw);
    if (t == null || raw is! Map) return null;
    return NetConversation(
      thread: t,
      seenAt: DateTime.tryParse('${raw['read_by_them_at']}'),
      messages: [for (final m in (raw['messages'] as List? ?? const [])) ?NetMessage.parse(m)],
    );
  }
}

/// Someone in a group (NET3).
class NetMember {
  const NetMember(this.person, {this.maker = false, this.me = false});
  final NetPerson person;
  final bool maker;
  final bool me;

  static NetMember? parse(Object? raw) {
    final p = NetPerson.parse(raw);
    return p == null || raw is! Map ? null : NetMember(p, maker: raw['maker'] == true, me: raw['me'] == true);
  }
}

/// What came of a write: done, or the server's word for why not (and, for a patient's details, which kind it saw).
class NetAnswer<T> {
  const NetAnswer.ok(T this.value) : word = null, detail = null;
  const NetAnswer.no(String this.word, [this.detail]) : value = null;
  final T? value;
  final String? word;
  final String? detail;
  bool get ok => word == null;
}

// ---- referrals ----------------------------------------------------------------------------------------------------------

class RefDoctor {
  const RefDoctor({required this.id, required this.name, this.title, this.council, this.registration, this.place});
  final String id;
  final String name;
  final String? title;
  final String? council;
  final String? registration;
  final String? place;

  String get shown => 'Dr $name';

  static RefDoctor parse(Object? raw) {
    final m = raw is Map ? raw : const {};
    return RefDoctor(
      id: '${m['id'] ?? ''}',
      name: '${m['full_name'] ?? ''}',
      title: m['speciality'] as String?,
      council: m['council'] as String?,
      registration: m['registration_number'] as String?,
      place: m['place'] as String?,
    );
  }
}

/// The steps of a referral (deep 20 section 1).
enum RefStatus {
  waitingPatient('waiting_patient'),
  notNow('not_now'),
  waitingDoctor('waiting_doctor'),
  accepted('accepted'),
  declined('declined'),
  withdrawn('withdrawn'),
  expired('expired'),
  booked('booked'),
  seen('seen'),
  letter('letter');

  const RefStatus(this.server);
  final String server;

  static RefStatus of(Object? s) => values.firstWhere((v) => v.server == s, orElse: () => RefStatus.waitingPatient);

  /// Still moving: not answered no, declined, withdrawn or expired.
  bool get open => !const {notNow, declined, withdrawn, expired}.contains(this);
}

/// What goes with a referral, nothing ticked to start.
enum RefShare {
  reason('reason'),
  plan('plan'),
  card('card');

  const RefShare(this.server);
  final String server;
  static RefShare? of(Object? s) => values.where((v) => v.server == s).firstOrNull;
}

class Referral {
  const Referral({
    required this.id,
    required this.status,
    required this.why,
    required this.from,
    required this.to,
    required this.patientName,
    this.share = const {},
    this.urgent = false,
    this.times = const [],
    this.declineReason,
    this.bookedVisitId,
    this.letter,
    this.patientAge,
    this.forSelf = true,
    this.createdAt,
    this.expiresAt,
    this.caseReason,
    this.casePlan = const [],
    this.caseCard,
    this.caseShown = false,
  });

  final String id;
  final RefStatus status;
  final String why;
  final RefDoctor from;
  final RefDoctor to;
  final String patientName;
  final int? patientAge;
  final bool forSelf;
  final Set<RefShare> share;
  final bool urgent;
  final List<DateTime> times;
  final String? declineReason;
  final String? bookedVisitId;
  final String? letter;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  /// What the receiving doctor sees, only once the patient said yes, only what they said yes to.
  final bool caseShown;
  final String? caseReason;

  /// The signed plan's medicines, in the doctor's words.
  final List<String> casePlan;
  final ({List<String> allergies, List<String> conditions})? caseCard;

  String get patientFirst => patientName.split(' ').first;

  static Referral? parse(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    final patient = raw['patient'] is Map ? raw['patient'] as Map : const {};
    final kase = raw['case'];
    final plan = kase is Map ? kase['plan'] : null;
    final card = kase is Map ? kase['card'] : null;
    return Referral(
      id: raw['id'] as String,
      status: RefStatus.of(raw['status']),
      why: '${raw['why'] ?? ''}',
      from: RefDoctor.parse(raw['from']),
      to: RefDoctor.parse(raw['to']),
      patientName: '${patient['name'] ?? ''}',
      patientAge: (patient['age'] as num?)?.toInt(),
      forSelf: patient['for_self'] != false,
      share: {for (final s in (raw['share'] as List? ?? const [])) ?RefShare.of(s)},
      urgent: raw['urgent'] == true,
      times: [for (final t in (raw['times'] as List? ?? const [])) ?DateTime.tryParse('$t')],
      declineReason: raw['decline_reason'] as String?,
      bookedVisitId: raw['booked_visit_id'] as String?,
      letter: raw['letter'] as String?,
      createdAt: DateTime.tryParse('${raw['created_at']}'),
      expiresAt: DateTime.tryParse('${raw['expires_at']}'),
      caseShown: kase is Map,
      caseReason: kase is Map ? kase['reason'] as String? : null,
      casePlan: [
        if (plan is Map)
          for (final i in (plan['items'] as List? ?? const []))
            if (i is Map && i['name'] is String) i['name'] as String,
      ],
      caseCard: card is Map
          ? (
              allergies: [for (final a in (card['allergies'] as List? ?? const [])) '$a'],
              conditions: [for (final c in (card['conditions'] as List? ?? const [])) '$c'],
            )
          : null,
    );
  }
}

// ---- the patient's details, checked on the phone first (NET-03) -------------------------------------------------------

/// What in a message reads as a patient's details, or null: a phone, Aadhaar or ABHA number, an email, or a whole date at
/// least two years back. The server checks the same, and also the names of the sender's own patients.
String? looksLikePatient(String text, {DateTime? now}) {
  final digits = text.replaceAll(RegExp(r'[\s().+-]'), '');
  if (RegExp(r'(^|[^0-9])(91)?[6-9][0-9]{9}([^0-9]|$)').hasMatch(digits)) return 'phone';
  if (RegExp(r'(^|[^0-9])[0-9]{12}([^0-9]|$)').hasMatch(digits)) return 'aadhaar';
  if (RegExp(r'(^|[^0-9])[0-9]{14}([^0-9]|$)').hasMatch(digits)) return 'abha';
  if (RegExp(r'[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}', caseSensitive: false).hasMatch(text)) return 'email';
  final year = (now ?? DateTime.now()).year;
  for (final m in RegExp(
    r'(?:^|[^0-9])[0-3]?[0-9][/.-][01]?[0-9][/.-]((?:19|20)[0-9]{2})(?=[^0-9]|$)',
  ).allMatches(text)) {
    if (int.parse(m.group(1)!) <= year - 2) return 'birth_date';
  }
  return null;
}

// ---- words ------------------------------------------------------------------------------------------------------------

abstract final class NetWords {
  // NET1
  static const network = 'The network';
  static const networkLine = 'Everyone here is verified: doctors, pharmacists, labs and hospital desks.';
  static const searchHint = 'Name, specialty, clinic or city';
  static const kinds = [('All', null), ('Doctors', 'doctor'), ('Pharmacies', 'pharmacy'), ('Labs', 'lab')];
  static const nobody = 'Nobody here yet';
  static const nobodyLine = 'Verified doctors and partners appear here as they join.';
  static const nobodyFound = 'Nobody matches that';
  static const nobodyFoundLine = 'Try a shorter word, or a city.';
  static const message = 'Message';
  static const refer = 'Refer a patient';
  static const takesReferrals = 'Takes referrals';
  static const reading = 'Reading the network';
  static const cantReach = 'Can’t reach ApneDoctors right now.';
  static const cantReachLine = 'Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const lastRead = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const onlyVerified = 'Only verified doctors and partners use the network.';
  static const onlyVerifiedLine = 'It opens once ApneDoctors has checked your registration.';

  static String kindWord(String kind) => switch (kind) {
    'doctor' => 'Doctor',
    'pharmacy' => 'Pharmacy',
    'lab' => 'Lab',
    'hospital' => 'Hospital',
    _ => kind,
  };

  static String registration(NetPerson p) => [
    if (p.council != null) p.council!,
    if (p.registration != null) p.doctor ? p.registration! : 'Licence ${p.registration}',
  ].join(' · ');

  static String where(NetPerson p) => [?p.place, ?p.city].join(', ');

  // NET2
  static const messages = 'Messages';
  static const messagesLine = 'Only with verified people. Patients never see this.';
  static const noThreads = 'No conversations yet';
  static const noThreadsLine = 'Find a doctor or partner in the network and say hello.';
  static const find = 'Find someone';
  static const newGroup = 'New group';
  static const referrals = 'Referrals';
  static const groups = 'Groups';
  static const people = 'People';
  static const writeHint = 'Write a message';
  static const send = 'Send';
  static const seen = 'Seen';
  static const hiddenBody = 'Hidden by its sender.';
  static const hide = 'Hide from view';
  static const hideLine = 'It stays in the record. Only you can hide your own messages.';
  static const you = 'You';
  static const someoneWhoLeft = 'Someone who left';
  static const noneYet = 'Say hello. Messages here stay in the record.';

  static String unread(int n) => n == 1 ? '1 new' : '$n new';
  static String members(int n) => n == 1 ? '1 person' : '$n people';
  static String goneLine(String name) => '$name has left the network. You can still read this.';
  static const leftLine = 'You’re no longer in this group. You can still read what was sent before you left.';

  /// What a refused message says, in words.
  static String refused(String word, [String? detail]) => switch (word) {
    'looks_like_patient' => patientDetails(detail),
    'read_only' => 'You can read this, but not write here any more.',
    'not_in_network' => onlyVerified,
    'message_invalid' => 'Write something first (up to 2,000 letters).',
    'thread_not_open' => 'This conversation isn’t yours to open.',
    'message_not_yours' => 'Only its sender can hide a message.',
    'not_for_this_group' => 'This group isn’t for them.',
    'not_a_maker' => 'Only the people who made this group can do that.',
    'group_invalid' => 'Give the group a name (2 to 60 letters) and say who it’s for.',
    _ => 'Couldn’t do that. Check your connection and try again.',
  };

  static String patientDetails(String? what) {
    final thing = switch (what) {
      'phone' => 'a phone number',
      'aadhaar' => 'an Aadhaar number',
      'abha' => 'an ABHA number',
      'email' => 'an email',
      'birth_date' => 'a date of birth',
      'name' => 'a patient’s name',
      _ => 'a patient’s details',
    };
    return 'This looks like $thing. Share it through a referral, or take it out.';
  }

  // NET3
  static const groupName = 'What it’s for';
  static const groupNameHint = 'ENT in Ahmedabad';
  static const forWhom = 'Who can join';
  static const scopeWord = 'What kind of group';
  static const scopes = [('A specialty', 'specialty'), ('A city', 'city'), ('One case', 'case'), ('Open', 'open')];
  static const forKinds = [
    ('Doctors', 'doctor'),
    ('Pharmacies', 'pharmacy'),
    ('Labs', 'lab'),
    ('Hospitals', 'hospital'),
  ];
  static const make = 'Make the group';
  static const makeLine =
      'You can add and remove people. Removing someone stops what comes next, not what came before.';
  static const add = 'Add someone';
  static const remove = 'Remove';
  static const leave = 'Leave the group';
  static const maker = 'Made it';
  static const groupFor = 'For';

  static String forLine(List<String> kinds) =>
      kinds.map((k) => '${kindWord(k).toLowerCase()}s').join(', ').replaceAll('pharmacys', 'pharmacies');

  // NET5
  static const referTitle = 'Refer a patient';
  static const referWho = 'Who';
  static const referWhoLine = 'From the people you’ve seen today.';
  static const referNobody = 'Nobody seen yet today. You can refer someone once you’ve seen them.';
  static const referTo = 'To whom';
  static const referToPick = 'Pick a doctor from the network';
  static const referWhy = 'Why, in your words';
  static const referWhyHint = 'Ear pain for two weeks; please see her.';
  static const referShare = 'What goes with it';
  static const referShareLine = 'Nothing goes unless you tick it.';
  static const shareWords = {
    RefShare.reason: 'Their words from the visit',
    RefShare.plan: 'Your signed plan',
    RefShare.card: 'Their card: allergies and conditions',
  };
  static const urgent = 'Urgent';
  static const urgentLine = 'It still waits for their yes. If it can’t wait, call 108.';
  static const cardOnlySelf = 'Their card goes only when the visit was for the person who booked it.';
  static const referForYes = 'Send for their yes';
  static String referSend(String first) => 'Send to $first for a yes';
  static String referSendLine(String first, String to) => 'Nothing reaches $to until $first says yes.';
  static String referSent(String first) => 'Sent to $first. It waits for their yes.';

  static String referRefused(String word) => switch (word) {
    'not_your_patient' => 'You can refer only someone you’ve seen.',
    'self_referral' => 'Pick another doctor.',
    'doctor_unavailable' => 'That doctor can’t take referrals right now.',
    'already_referred' => 'You’ve already referred them to this doctor.',
    'card_only_for_self' => cardOnlySelf,
    'referral_invalid' => 'Say why, in a few words.',
    'referral_not_open' => 'This referral has moved on. It’s been read again.',
    'times_invalid' => 'Pick up to three times in the next 14 days.',
    'reason_needed' => 'Say why in a line. They see it.',
    'letter_invalid' => 'Write the letter first.',
    'visit_not_for_this_referral' => 'That token isn’t with the doctor who accepted.',
    'parent_needed' => 'A parent’s okay is needed first. Ask them from your okay slip.',
    'not_a_verified_doctor' => onlyVerified,
    _ => 'Couldn’t do that. Check your connection and try again.',
  };

  // NET6
  static const toYou = 'To you';
  static const fromYou = 'From you';
  static const noReferrals = 'No referrals yet';
  static const noReferralsLine = 'Referrals to you appear once the patient says yes.';
  static const offer = 'Offer times';
  static const offerLine = 'Up to three of your own free tokens in the next 14 days.';
  static const offerNone = 'No free tokens in the next 14 days. Open more hours in your practice.';
  static const decline = 'Decline';
  static const declineHint = 'Why, in a line (they see this)';
  static const withdraw = 'Withdraw';
  static const writeLetter = 'Write the letter back';
  static const letterHint = 'What you found and what you’d like their doctor to do next.';
  static const signLetter = 'Sign and send';
  static const sharedWith = 'Shared with you';
  static const nothingShared = 'Nothing else was shared.';
  static const theirWords = 'Their words';
  static const signedPlan = 'Signed plan';
  static const theirCard = 'Their card';

  static String status(Referral r, {required bool incoming}) => switch (r.status) {
    RefStatus.waitingPatient => 'Waiting for ${r.patientFirst}’s yes',
    RefStatus.notNow => '${r.patientFirst} said not now',
    RefStatus.waitingDoctor => incoming ? 'Needs your answer' : 'With ${r.to.shown}',
    RefStatus.accepted => incoming ? 'Times offered' : 'Accepted with times',
    RefStatus.declined => 'Declined',
    RefStatus.withdrawn => 'Withdrawn',
    RefStatus.expired => 'Not answered in 7 days',
    RefStatus.booked => 'Booked',
    RefStatus.seen => incoming ? 'Seen: write the letter back' : 'Seen',
    RefStatus.letter => 'Letter back',
  };

  // REFYES / REF (the patient)
  static String wantsToRefer(RefDoctor d) => '${d.shown} wants to refer you';
  static String wantsToReferFor(RefDoctor d, String name) => '${d.shown} wants to refer $name';
  static const toWhom = 'To';
  static const whyTheirWords = 'Why, in their words';
  static const whatGoes = 'What goes';
  static const nothingElse = 'Nothing else goes. Anything more asks you again.';
  static const goesNothing = 'Only that they referred you. Nothing from your visit.';
  static const patientShare = {
    RefShare.reason: 'What you told them at the visit',
    RefShare.plan: 'The plan they signed',
    RefShare.card: 'Your card: allergies and conditions',
  };
  static const yes = 'Yes, send it';
  static const notNow = 'Not now';
  static String never(RefDoctor d) => 'Saying no never changes your care with ${d.shown}.';
  static const urgentPatient = 'Your doctor marked this urgent. If it can’t wait, call 108.';
  static const yourReferral = 'Your referral';
  static const steps = ['Asked', 'Your yes', 'Their answer', 'Booked', 'Seen', 'Letter back'];
  static const bookOne = 'Book one of these';
  static const book = 'Book a token';
  static const letterBack = 'The letter back';
  static const call108 = 'Call 108';

  static String patientStatus(Referral r) => switch (r.status) {
    RefStatus.waitingPatient => 'Waiting for your yes',
    RefStatus.notNow => 'You said not now',
    RefStatus.waitingDoctor => 'With ${r.to.shown}',
    RefStatus.accepted => '${r.to.shown} offered times',
    RefStatus.declined => '${r.to.shown} can’t take it',
    RefStatus.withdrawn => '${r.from.shown} took it back',
    RefStatus.expired => 'Not answered in 7 days',
    RefStatus.booked => 'Booked',
    RefStatus.seen => 'Seen',
    RefStatus.letter => 'The letter is back',
  };

  /// How far along the six steps (REF's beads).
  static int stepOf(RefStatus s) => switch (s) {
    RefStatus.waitingPatient || RefStatus.notNow => 1,
    RefStatus.waitingDoctor || RefStatus.withdrawn || RefStatus.expired => 2,
    RefStatus.accepted || RefStatus.declined => 3,
    RefStatus.booked => 4,
    RefStatus.seen => 5,
    RefStatus.letter => 6,
  };
}

// ---- the service ------------------------------------------------------------------------------------------------------

abstract class NetworkService {
  /// NET1. Null when the network can't be reached; throws nothing.
  Future<NetAnswer<List<NetPerson>>> people({String? q, String? kind});

  /// NET2.
  Future<NetAnswer<List<NetThread>>> threads();
  Future<NetAnswer<NetThread>> openPair(String other);
  Future<NetAnswer<NetConversation>> read(String thread);
  Future<NetAnswer<String>> send(String thread, String body);
  Future<NetAnswer<bool>> hide(String message);

  /// NET3.
  Future<NetAnswer<NetThread>> makeGroup(String title, String scope, List<String> forKinds);
  Future<NetAnswer<List<NetMember>>> members(String thread);
  Future<NetAnswer<bool>> addToGroup(String thread, String person);
  Future<NetAnswer<bool>> removeFromGroup(String thread, String person);
  Future<NetAnswer<bool>> leaveGroup(String thread);

  /// NET5 / NET6, the doctor's side.
  Future<NetAnswer<Referral>> refer({
    required String visitId,
    required String toDoctor,
    required String why,
    required Set<RefShare> share,
    bool urgent = false,
  });
  Future<NetAnswer<({List<Referral> out, List<Referral> incoming})>> proReferrals();
  Future<NetAnswer<Referral>> accept(String id, List<DateTime> times);
  Future<NetAnswer<Referral>> decline(String id, String reason);
  Future<NetAnswer<Referral>> withdraw(String id);
  Future<NetAnswer<Referral>> letter(String id, String letter);

  /// REFYES / REF, the patient's side.
  Future<NetAnswer<List<Referral>>> mine();
  Future<NetAnswer<Referral>> answer(String id, {required bool yes});
  Future<NetAnswer<Referral>> booked(String id, String visitId);
}

class SupabaseNetworkService implements NetworkService {
  SupabaseNetworkService(this.client);
  final SupabaseClient client;
  static const _limit = Duration(seconds: 12);

  Future<NetAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await client.rpc<dynamic>(fn, params: params).timeout(_limit);
      final v = read(raw);
      return v == null ? const NetAnswer.no('failed') : NetAnswer.ok(v);
    } on PostgrestException catch (e) {
      final missing = e.code == 'PGRST202' || e.code == '42883';
      return NetAnswer.no(missing ? 'off' : e.message, e.details is String ? e.details as String : null);
    } catch (_) {
      return const NetAnswer.no('failed');
    }
  }

  static List<T> _list<T>(Object? raw, T? Function(Object?) one) => [
    for (final x in (raw is List ? raw : const [])) ?one(x),
  ];

  @override
  Future<NetAnswer<List<NetPerson>>> people({String? q, String? kind}) => _call('net_people', {
    'q': ?(q?.trim().isEmpty ?? true ? null : q!.trim()),
    'kind': ?kind,
  }, (r) => r is List ? _list(r, NetPerson.parse) : null);

  @override
  Future<NetAnswer<List<NetThread>>> threads() =>
      _call('net_threads_mine', null, (r) => r is List ? _list(r, NetThread.parse) : null);

  @override
  Future<NetAnswer<NetThread>> openPair(String other) => _call('net_open_pair', {'other': other}, NetThread.parse);

  @override
  Future<NetAnswer<NetConversation>> read(String thread) =>
      _call('net_read', {'thread_id': thread}, NetConversation.parse);

  @override
  Future<NetAnswer<String>> send(String thread, String body) =>
      _call('net_send', {'thread_id': thread, 'body': body}, (r) => r is Map ? '${r['id']}' : null);

  @override
  Future<NetAnswer<bool>> hide(String message) =>
      _call('net_hide', {'message_id': message}, (r) => r is Map ? true : null);

  @override
  Future<NetAnswer<NetThread>> makeGroup(String title, String scope, List<String> forKinds) =>
      _call('net_group_make', {'title': title.trim(), 'scope': scope, 'for_kinds': forKinds}, NetThread.parse);

  @override
  Future<NetAnswer<List<NetMember>>> members(String thread) =>
      _call('net_group_members', {'thread_id': thread}, (r) => r is List ? _list(r, NetMember.parse) : null);

  @override
  Future<NetAnswer<bool>> addToGroup(String thread, String person) =>
      _call('net_group_add', {'thread_id': thread, 'person': person}, (r) => r is Map ? true : null);

  @override
  Future<NetAnswer<bool>> removeFromGroup(String thread, String person) =>
      _call('net_group_remove', {'thread_id': thread, 'person': person}, (r) => r is Map ? true : null);

  @override
  Future<NetAnswer<bool>> leaveGroup(String thread) =>
      _call('net_group_leave', {'thread_id': thread}, (r) => r is Map ? true : null);

  @override
  Future<NetAnswer<Referral>> refer({
    required String visitId,
    required String toDoctor,
    required String why,
    required Set<RefShare> share,
    bool urgent = false,
  }) => _call('refer', {
    'visit_id': visitId,
    'to_doctor': toDoctor,
    'why': why.trim(),
    'share': [
      for (final s in RefShare.values)
        if (share.contains(s)) s.server,
    ],
    'urgent': urgent,
  }, Referral.parse);

  @override
  Future<NetAnswer<({List<Referral> out, List<Referral> incoming})>> proReferrals() => _call(
    'pro_referrals',
    null,
    (r) => r is Map ? (out: _list(r['out'], Referral.parse), incoming: _list(r['in'], Referral.parse)) : null,
  );

  @override
  Future<NetAnswer<Referral>> accept(String id, List<DateTime> times) => _call('referral_accept', {
    'referral_id': id,
    'times': [for (final t in times) t.toUtc().toIso8601String()],
  }, Referral.parse);

  @override
  Future<NetAnswer<Referral>> decline(String id, String reason) =>
      _call('referral_decline', {'referral_id': id, 'reason': reason.trim()}, Referral.parse);

  @override
  Future<NetAnswer<Referral>> withdraw(String id) => _call('referral_withdraw', {'referral_id': id}, Referral.parse);

  @override
  Future<NetAnswer<Referral>> letter(String id, String letter) =>
      _call('referral_letter', {'referral_id': id, 'letter': letter.trim()}, Referral.parse);

  @override
  Future<NetAnswer<List<Referral>>> mine() =>
      _call('my_referrals', null, (r) => r is List ? _list(r, Referral.parse) : null);

  @override
  Future<NetAnswer<Referral>> answer(String id, {required bool yes}) =>
      _call('referral_answer', {'referral_id': id, 'yes': yes}, Referral.parse);

  @override
  Future<NetAnswer<Referral>> booked(String id, String visitId) =>
      _call('referral_booked', {'referral_id': id, 'visit_id': visitId}, Referral.parse);
}

final networkServiceProvider = Provider<NetworkService>((ref) => SupabaseNetworkService(ref.read(supabaseProvider)));
