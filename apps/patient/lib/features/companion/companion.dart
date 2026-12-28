import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../book/book.dart' show BookCopy, istDay;
import 'did.dart';
import 'threads.dart';

/// The companion, wave A (docs/product/specs/companion.md: CO, AU, AI): what the assistant may read and remember, what
/// it did for you, and the built-in automations that leave moments in your inbox.

// ---------------------------------------------------------------------------------------------------------------------
// models

/// AU-01: the built-in automations. Each tells; none pays, shares, books or decides anything.
enum AutoKind {
  newPlan('new_plan', 'A new plan arrives', 'When a doctor’s plan is here, its medicines already placed in the day.'),
  visitTomorrow('visit_tomorrow', 'A token tomorrow', 'The evening before: the doctor, the time, and be there by.'),
  checkinDue('checkin_due', 'The doctor’s check-in', 'The morning after a visit: better, the same, or worse.'),
  stockLow('stock_low', 'Running low', 'When 5 or fewer are left and the course needs more.'),
  doseMissed('dose_missed', 'A dose not marked', 'An hour after breakfast, lunch or dinner, if it isn’t marked yet.'),
  famJoined('fam_joined', 'Someone joins your fam', 'When the person you invited says yes on their phone.'),
  okayMissing('okay_missing', 'No “I’m okay” by 11', 'When someone who shares it hasn’t said it by 11 am.'),
  famWeekly('fam_weekly', 'Your fam’s week', 'Sunday evening: each person’s week, from what they share with you.');

  const AutoKind(this.key, this.label, this.line);
  final String key;
  final String label;
  final String line;

  /// The automations a person can switch (fam's notes come from what the other person chose to share).
  bool get switchable => this != famJoined && this != okayMissing && this != famWeekly;

  static AutoKind? of(Object? raw) {
    for (final k in values) {
      if (k.key == raw) return k;
    }
    return null;
  }
}

@immutable
class AiSettings {
  const AiSettings({this.readCare = true, this.useMemory = true});
  final bool readCare;
  final bool useMemory;

  AiSettings copyWith({bool? readCare, bool? useMemory}) =>
      AiSettings(readCare: readCare ?? this.readCare, useMemory: useMemory ?? this.useMemory);
}

@immutable
class MemoryFact {
  const MemoryFact({required this.id, required this.text, required this.at});
  final String id;
  final String text;
  final DateTime at;
}

@immutable
class AutoSwitch {
  const AutoSwitch({required this.kind, this.personId, this.person, required this.enabled});
  final AutoKind kind;
  final String? personId;
  final String? person;
  final bool enabled;
}

/// CO-02: what an automation did or noticed.
@immutable
class InboxMoment {
  const InboxMoment({
    required this.id,
    required this.kind,
    this.personId,
    required this.title,
    this.body,
    this.data = const {},
    required this.at,
    this.seen = false,
  });
  final String id;
  final AutoKind kind;
  final String? personId;
  final String title;
  final String? body;
  final Map<String, Object?> data;
  final DateTime at;
  final bool seen;
}

/// AI-03: one thing the assistant did, or that you said no to.
@immutable
class AiAction {
  const AiAction({
    required this.id,
    required this.intent,
    required this.summary,
    required this.outcome,
    required this.at,
  });
  final String id;
  final String intent;
  final String summary;
  final String outcome; // done, declined, failed, undone
  final DateTime at;
}

@immutable
class CompanionView {
  const CompanionView({
    this.settings = const AiSettings(),
    this.memory = const [],
    this.automations = const [],
    this.moments = const [],
    this.actions = const [],
    this.handledToday = 0,
  });
  final AiSettings settings;
  final List<MemoryFact> memory;
  final List<AutoSwitch> automations;
  final List<InboxMoment> moments;
  final List<AiAction> actions;
  final int handledToday;

  int get unseen => moments.where((m) => !m.seen).length;

  /// Today's moments and actions done, newest first (India day).
  List<Object> today(DateTime now) => [
    ...moments.where((m) => istDay(m.at) == istDay(now)),
    ...actions.where((a) => a.outcome == 'done' && istDay(a.at) == istDay(now)),
  ]..sort((a, b) => _at(b).compareTo(_at(a)));

  static DateTime _at(Object o) => o is InboxMoment ? o.at : (o as AiAction).at;
}

DateTime? _time(Object? r) => r is String ? DateTime.tryParse(r)?.toUtc() : null;

CompanionView companionFrom(Object? raw) {
  final r = raw is Map ? raw : const {};
  final s = r['settings'];
  return CompanionView(
    settings: s is Map
        ? AiSettings(readCare: s['read_care'] != false, useMemory: s['use_memory'] != false)
        : const AiSettings(),
    memory: [
      for (final m in (r['memory'] is List ? r['memory'] as List : const []))
        if (m is Map && m['id'] is String && m['text'] is String && _time(m['at']) != null)
          MemoryFact(id: m['id'] as String, text: m['text'] as String, at: _time(m['at'])!),
    ],
    automations: [
      for (final a in (r['automations'] is List ? r['automations'] as List : const []))
        if (a is Map && AutoKind.of(a['kind']) != null)
          AutoSwitch(
            kind: AutoKind.of(a['kind'])!,
            personId: a['person_id'] as String?,
            person: a['person'] as String?,
            enabled: a['enabled'] == true,
          ),
    ],
    moments: [
      for (final m in (r['moments'] is List ? r['moments'] as List : const []))
        if (m is Map &&
            m['id'] is String &&
            AutoKind.of(m['kind']) != null &&
            m['title'] is String &&
            _time(m['at']) != null)
          InboxMoment(
            id: m['id'] as String,
            kind: AutoKind.of(m['kind'])!,
            personId: m['person_id'] as String?,
            title: m['title'] as String,
            body: m['body'] as String?,
            data: m['data'] is Map ? Map<String, Object?>.from(m['data'] as Map) : const {},
            at: _time(m['at'])!,
            seen: m['seen'] == true,
          ),
    ],
    actions: [
      for (final a in (r['actions'] is List ? r['actions'] as List : const []))
        if (a is Map && a['id'] is String && a['summary'] is String && _time(a['at']) != null)
          AiAction(
            id: a['id'] as String,
            intent: '${a['intent']}',
            summary: a['summary'] as String,
            outcome: '${a['outcome']}',
            at: _time(a['at'])!,
          ),
    ],
    handledToday: r['handled_today'] is num ? (r['handled_today'] as num).toInt() : 0,
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class CompanionCopy {
  // Today
  static String handled(int n) => n == 1 ? 'Handled for you today: 1 thing' : 'Handled for you today: $n things';
  static const handledNone = 'Nothing needed you yet today';
  static String waiting(int n) => n == 1 ? '1 new' : '$n new';
  static const seeAll = 'See what it did';

  // the inbox
  static const inboxLabel = 'HANDLED FOR YOU';
  static const inboxTitle = 'quietly,\ndone.';
  static const inboxWhy =
      'What your automations noticed and what the assistant did, with your yes. Nobody else sees '
      'this.';
  static const todayLabel = 'TODAY';
  static const earlierLabel = 'EARLIER';
  static const nothingYet =
      'Nothing yet. When a plan arrives, a token is tomorrow, or Ba’s dose isn’t marked, it shows '
      'up here.';
  static const settingsLink = 'Automations and what it may read';
  static const couldNotLoad = 'This couldn’t load. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static String outcome(String o) => switch (o) {
    'declined' => 'You said no',
    'failed' => 'Didn’t go through',
    'undone' => 'Undone',
    _ => 'Done',
  };

  // You → AI and automation
  static const aiLabel = 'AI AND AUTOMATION';
  static const aiTitle = 'what it may\nread and do.';
  static const aiWhy =
      'The model only ever sees your words and the facts you save. Your visits, medicines and people '
      'are matched on this phone.';
  static const readLabel = 'IT MAY USE';
  static const readCare = 'Your visits and medicines';
  static const readCareLine =
      'To move a token, mark a dose or tell you what’s next. Used on this phone, never sent to '
      'the model.';
  static const useMemory = 'What you asked it to remember';
  static const useMemoryLine = 'Sent with what you ask, so you don’t repeat yourself.';
  static const alwaysAsks =
      'It always asks before it books, moves, cancels, remembers or switches anything. Paying and '
      'sharing records will always ask, every time.';
  static const memoryLabel = 'ITS MEMORY';
  static const memoryNone = 'Nothing saved. Say “remember that Ba prefers mornings” in Ask, and say yes.';
  static const forget = 'Forget';
  static const forgetAll = 'Forget everything';
  static const autoLabel = 'AUTOMATIONS';
  static const autoWhy = 'They run on our server and leave a note in Handled for you. They never pay, share or book.';
  static const forMe = 'For you';
  static String forPerson(String name) => 'For ${name.split(' ').first}';
  static const actionsLabel = 'EVERYTHING IT DID';
  static const actionsNone = 'Nothing yet.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static const pushLater = 'Phone notifications come next. Until then, these wait for you on Today.';

  // SOS
  static const holdToCall = 'Hold to call 112';
  static const holdHint = 'Keep holding: it calls when the ring fills.';
  static const tellPeople = 'Tell my people where I am';
  static const ambulance = 'Also ask an ambulance near you';
  static const ambulanceLine = 'Ambulance services on ApneDoctors close by. Keep calling 112 or 108 too.';
  static const tellPeopleLine = 'A text with your location to the people on your card. You send it.';
  static const noPeople = 'Add who to call on your card, and this sends to them.';
  static const imSafe = 'I’m safe now';
  static const imSafeLine = 'Tell them it’s over.';
  static const nearLabel = 'EMERGENCY ROOMS NEAR YOU';
  static const nearNone =
      'None of our places near you has a 24-hour emergency yet. Call 112 or 108: they know the '
      'nearest.';
  static const locating = 'Finding where you are…';
  static const noLocation = 'Without your location, call 112 and tell them where you are.';
  static String sosText(String? first, String? mapLink) =>
      'This is ${first == null || first.isEmpty ? 'me' : first}. I need help.'
      '${mapLink == null ? '' : ' I’m here: $mapLink'} (sent from ApneDoctors SOS)';
  static String safeText(String? first) =>
      'I’m safe now. Thank you. ${first == null || first.isEmpty ? '' : '– $first'}'.trim();
  static String directions(String name) => 'Directions to $name';
}

// ---------------------------------------------------------------------------------------------------------------------
// the service

// ---------------------------------------------------------------------------------------------------------------------
// the assistant comes with a paid plan, with limits like Anthropic's (founder, 2026-12-27; the ai_plans migration)

/// One of the assistant's limits as `my_ai_usage` sends it: how much of it is used (a share, never money) and when it
/// resets (null: it starts with the next answer).
@immutable
class AiLimit {
  const AiLimit({this.used = 0, this.resetsAt});
  final int used;
  final DateTime? resetsAt;
}

/// A model a person may pick (Fast, Deeper, Deepest), and how much faster than Fast it uses the plan's included use.
@immutable
class AiModel {
  const AiModel({required this.id, required this.label, this.faster = 1});
  final String id;
  final String label;
  final int faster;
}

/// Your plan's assistant: which plan, until when, the 5-hour window and the week, the model you picked, your own credit
/// for extra usage, and whose plan it is when it's a family's (`sharedBy`) or how many you added to yours (`members`).
@immutable
class AiUse {
  const AiUse({
    this.plan,
    this.endsAt,
    this.cancelled = false,
    this.session = const AiLimit(),
    this.week = const AiLimit(),
    this.model,
    this.models = const [],
    this.creditRupees = 0,
    this.sharedBy,
    this.members,
  });

  /// plus, family or pro; null when there's no paid plan (the assistant comes with one).
  final String? plan;
  final DateTime? endsAt;
  final bool cancelled;
  final AiLimit session;
  final AiLimit week;
  final String? model;
  final List<AiModel> models;
  final double creditRupees;
  final String? sharedBy;
  final int? members;
}

AiUse aiUseFrom(Object? raw) {
  if (raw is! Map) return const AiUse();
  final credit = raw['credit_rupees'] is num ? (raw['credit_rupees'] as num).toDouble() : 0.0;
  final plan = raw['plan'];
  if (plan is! String || !const {'plus', 'family', 'pro'}.contains(plan)) return AiUse(creditRupees: credit);
  DateTime? at(Object? x) => x is String ? DateTime.tryParse(x)?.toUtc() : null;
  AiLimit limit(Object? x) => x is Map
      ? AiLimit(used: x['used'] is num ? (x['used'] as num).round().clamp(0, 100) : 0, resetsAt: at(x['resets_at']))
      : const AiLimit();
  return AiUse(
    plan: plan,
    endsAt: at(raw['ends_at']),
    cancelled: raw['cancelled'] == true,
    session: limit(raw['session']),
    week: limit(raw['week']),
    model: raw['model'] is String ? raw['model'] as String : null,
    models: [
      for (final m in raw['models'] is List ? raw['models'] as List : const [])
        if (m is Map && m['id'] is String && m['label'] is String)
          AiModel(
            id: m['id'] as String,
            label: m['label'] as String,
            faster: m['faster'] is num ? (m['faster'] as num).round().clamp(1, 999) : 1,
          ),
    ],
    creditRupees: credit,
    sharedBy: raw['shared_by'] is String ? raw['shared_by'] as String : null,
    members: raw['members'] is num ? (raw['members'] as num).round() : null,
  );
}

/// The payer's Family plan: who's on it from their fam, who could be added, and how many more fit (four besides them).
@immutable
class FamilyPlan {
  const FamilyPlan({this.family = false, this.room = 0, this.on = const [], this.canAdd = const []});
  final bool family;
  final int room;
  final List<({String linkId, String name})> on;
  final List<({String linkId, String name})> canAdd;
}

FamilyPlan familyPlanFrom(Object? raw) {
  if (raw is! Map || raw['family'] != true) return const FamilyPlan();
  List<({String linkId, String name})> people(Object? x) => [
    for (final p in x is List ? x : const [])
      if (p is Map && p['link_id'] is String && p['name'] is String)
        (linkId: p['link_id'] as String, name: p['name'] as String),
  ];
  return FamilyPlan(
    family: true,
    room: raw['room'] is num ? (raw['room'] as num).round().clamp(0, 4) : 0,
    on: people(raw['on']),
    canAdd: people(raw['can_add']),
  );
}

abstract final class AiPlanCopy {
  static const name = {'plus': 'Plus', 'family': 'Family', 'pro': 'Pro'};
  static const comesWith = 'The assistant comes with Plus, Family or Pro.';
  static const payingSoon = 'Paying switches on soon. SOS and the crisis numbers never need a plan.';
  static const cardByHand = 'Reading your words comes with Plus, Family or Pro. You can fill in your card by hand.';
  static const seePlans = 'See the plans';
  static const yourPlan = 'Your plan';
  static const window = 'This 5-hour window';
  static const week = 'This week';
  static const fresh = 'Starts with your next question';
  static const model = 'Model';
  static String modelLine(AiModel m) => m.faster <= 1
      ? 'Quick answers for every day.'
      : 'Thinks deeper. Uses your plan’s limits about ${m.faster} times faster.';
  static const extra = 'Extra usage';
  static String extraLine(double rupees) => rupees > 0
      ? '₹${rupees.toStringAsFixed(2)} of credit left. Once your plan’s use is spent, questions go on it.'
      : 'Once your plan’s use is spent, questions can go on paid credit. Adding credit switches on soon.';
  static const needsCredit =
      'Deepest goes past what your plan holds, so it runs on extra usage. Pick Fast or Deeper in AI settings. Adding '
      'credit switches on soon.';
  static String sharedPlan(String name) => 'Family, $name’s plan';
  static const sharedLine = 'You share its 5-hour window and week with your family.';
  static String leave(String name) => 'Leave $name’s plan';
  static const leaveWhy = 'You go back to having no plan. Your own credit stays yours.';
  static const peopleOn = 'People on your plan';
  static String peopleLine(FamilyPlan f) {
    if (f.on.isEmpty) return 'Add up to 4 people from your fam. They share this plan’s windows.';
    final names = f.on.map((p) => p.name).join(', ');
    return f.room > 0 ? '$names · ${f.room} more can join' : '$names · the plan is full';
  }

  static const add = 'Add';
  static const remove = 'Take off';
  static const nobodyToAdd = 'Everyone in your fam is on it. Add someone to your fam first.';
  static const familyFull = 'Your plan has room for four besides you.';

  static String plan(AiUse u, DateTime now) {
    final n = name[u.plan] ?? 'Your plan';
    final end = u.endsAt;
    if (end == null) return n;
    return u.cancelled ? '$n, ends ${BookCopy.dayInLine(end, now)}' : '$n, renews ${BookCopy.dayInLine(end, now)}';
  }

  /// "26% used · resets at 3:40 pm" or "resets Thu 1 Jan, 3:40 pm".
  static String used(AiLimit l, DateTime now) {
    final r = l.resetsAt;
    if (r == null) return fresh;
    return '${l.used}% used · resets ${resets(r, now)}';
  }

  static String resets(DateTime r, DateTime now) {
    final day = BookCopy.day(r, now);
    return day == 'Today' ? 'at ${BookCopy.time(r)}' : '${BookCopy.dayInLine(r, now)}, ${BookCopy.time(r)}';
  }

  /// What the Ask sheet says when a limit is spent, as Anthropic does: which one and when it's back.
  static String spent(String? which, DateTime? at, DateTime now) {
    final when = at == null ? 'soon' : resets(at, now);
    return which == 'week'
        ? 'You’ve used this week’s questions. More $when. SOS works any time.'
        : 'You’ve used this window’s questions. More $when. SOS works any time.';
  }
}

abstract class CompanionService {
  /// Throws when unreachable.
  Future<CompanionView> view();

  /// Null when saved; otherwise the refusal's word.
  Future<String?> saveSettings(AiSettings s);
  Future<({MemoryFact? fact, String? word})> remember(String text);
  Future<String?> forget([String? id]);
  Future<String?> log(String intent, String summary, String outcome);

  /// DID: a step kept with whose it was, what it touched and why it failed; the line's id, or null when it couldn't be
  /// kept.
  Future<String?> logStep({
    required String intent,
    required String summary,
    required String outcome,
    String? personId,
    String? refKind,
    List<String> refIds = const [],
    String? reason,
  });

  /// DID: the last 30 days, newest first (`my_ai_log`).
  Future<List<AiStep>> aiLog();

  /// DID-01: undoes a step on the server, which keeps a new line saying so; null when undone, else the refusal's word.
  Future<String?> undoStep(String id);

  /// CT: what the person chose for their threads (`my_care_threads`).
  Future<List<ThreadPick>> threadPicks();

  /// CT: a thread's name in their words (null gives it its own name back), closed or open, merged into another (null
  /// takes it apart). Null when kept, else the refusal's word.
  Future<String?> threadName(String key, String? name);
  Future<String?> threadClose(String key, {required bool closed});
  Future<String?> threadMerge(String key, String? into);
  Future<String?> setAutomation(AutoKind kind, bool enabled, {String? personId});
  Future<void> seen();

  /// Your plan's assistant and how much of its limits is used (my_ai_usage).
  Future<AiUse> aiUse();

  /// Null when saved; otherwise the refusal's word.
  Future<String?> setAiModel(String id);

  /// The payer's Family plan and who's on it (family_plan).
  Future<FamilyPlan> familyPlan();
  Future<String?> familyPlanSet(String linkId, {required bool on});
  Future<String?> familyPlanLeave();
}

class SupabaseCompanionService implements CompanionService {
  SupabaseCompanionService(SupabaseClient client) : _call = ((fn, params) => client.rpc<dynamic>(fn, params: params));

  /// For tests: every call goes to [call] as the server's function name and its arguments.
  SupabaseCompanionService.withRpc(this._call);

  final Future<Object?> Function(String fn, Map<String, Object?> params) _call;
  static const _limit = Duration(seconds: 12);

  Future<Object?> _rpc(String fn, [Map<String, Object?> params = const {}]) => _call(fn, params).timeout(_limit);

  Future<String?> _write(String fn, Map<String, Object?> params) async {
    try {
      await _rpc(fn, params);
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<CompanionView> view() async => companionFrom(await _rpc('my_companion'));

  @override
  Future<AiUse> aiUse() async => aiUseFrom(await _rpc('my_ai_usage'));

  @override
  Future<String?> setAiModel(String id) => _write('set_ai_model', {'model': id});

  @override
  Future<FamilyPlan> familyPlan() async => familyPlanFrom(await _rpc('family_plan'));

  @override
  Future<String?> familyPlanSet(String linkId, {required bool on}) =>
      _write('family_plan_set', {'link_id': linkId, 'on_plan': on});

  @override
  Future<String?> familyPlanLeave() => _write('family_plan_leave', const {});

  @override
  Future<String?> saveSettings(AiSettings s) =>
      _write('save_ai_settings', {'read_care': s.readCare, 'use_memory': s.useMemory});

  @override
  Future<({MemoryFact? fact, String? word})> remember(String text) async {
    try {
      final r = await _rpc('remember', {'text': text});
      if (r is Map && r['id'] is String) {
        return (
          fact: MemoryFact(id: r['id'] as String, text: '${r['text']}', at: _time(r['at']) ?? DateTime.now()),
          word: null,
        );
      }
      return (fact: null, word: 'failed');
    } on PostgrestException catch (e) {
      return (fact: null, word: e.message);
    } catch (_) {
      return (fact: null, word: 'failed');
    }
  }

  @override
  Future<String?> forget([String? id]) => _write('forget', {'memory_id': id});

  @override
  Future<String?> log(String intent, String summary, String outcome) =>
      _write('log_ai_action', {'intent': intent, 'summary': summary, 'outcome': outcome});

  @override
  Future<String?> logStep({
    required String intent,
    required String summary,
    required String outcome,
    String? personId,
    String? refKind,
    List<String> refIds = const [],
    String? reason,
  }) async {
    try {
      final id = await _rpc('log_ai_step', {
        'intent': intent,
        'summary': summary,
        'outcome': outcome,
        'person_id': personId,
        'ref_kind': refKind,
        'ref_ids': refIds,
        'reason': reason,
      });
      return id is String ? id : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AiStep>> aiLog() async => aiStepsFrom(await _rpc('my_ai_log'));

  @override
  Future<String?> undoStep(String id) => _write('undo_ai_step', {'action_id': id});

  @override
  Future<List<ThreadPick>> threadPicks() async => ThreadPick.list(await _rpc('my_care_threads'));

  @override
  Future<String?> threadName(String key, String? name) => _write('care_thread_name', {'key': key, 'name': name});

  @override
  Future<String?> threadClose(String key, {required bool closed}) =>
      _write('care_thread_close', {'key': key, 'closed': closed});

  @override
  Future<String?> threadMerge(String key, String? into) => _write('care_thread_merge', {'key': key, 'into_key': into});

  @override
  Future<String?> setAutomation(AutoKind kind, bool enabled, {String? personId}) =>
      _write('set_automation', {'kind': kind.key, 'enabled': enabled, 'person_id': personId});

  @override
  Future<void> seen() async {
    try {
      await _rpc('moments_seen', {'ids': null});
    } catch (_) {}
  }
}

final companionServiceProvider = Provider<CompanionService>(
  (ref) => SupabaseCompanionService(ref.read(supabaseProvider)),
);
