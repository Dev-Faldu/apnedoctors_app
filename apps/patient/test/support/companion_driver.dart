import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/companion/did.dart';
import 'package:apnedoctors/features/companion/threads.dart';

import 'book_driver.dart' show bookNow;

/// The companion on a pretend server: settings, memory (no repeats, at most 50), the automations with their defaults
/// (all on, except a dose not marked for yourself), notes and the log, as the migration has them.
class FakeCompanionService implements CompanionService {
  FakeCompanionService({
    AiSettings settings = const AiSettings(),
    List<MemoryFact> memory = const [],
    List<InboxMoment> moments = const [],
    List<AiAction> actions = const [],
    this.people = const {},
    this.unreachable = false,
  }) : settings_ = settings,
       memory_ = [...memory],
       moments_ = [...moments],
       actions_ = [...actions];

  AiSettings settings_;
  final List<MemoryFact> memory_;
  final List<InboxMoment> moments_;
  final List<AiAction> actions_;

  /// People I manage: id → name.
  final Map<String, String> people;
  final switches = <(AutoKind, String?), bool>{};
  final logged = <(String, String, String)>[];

  /// DID: the agent's log as `my_ai_log` keeps it, and the steps undone through the server.
  final steps = <AiStep>[];
  final undone = <String>[];

  /// What the server would say to an undo (DID-01): null undoes it.
  String? undoWord;
  bool unreachable;
  int seenCalls = 0;
  var _n = 0;

  bool _on(AutoKind k, String? person) => switches[(k, person)] ?? !(k == AutoKind.doseMissed && person == null);

  @override
  Future<CompanionView> view() async {
    if (unreachable) throw StateError('unreachable');
    final today = DateTime.utc(bookNow.year, bookNow.month, bookNow.day);
    bool isToday(DateTime t) {
      final i = t.toUtc().add(const Duration(hours: 5, minutes: 30));
      return DateTime.utc(i.year, i.month, i.day) == today;
    }

    return CompanionView(
      settings: settings_,
      memory: [...memory_],
      automations: [
        for (final p in <String?>[null, ...people.keys])
          for (final k in AutoKind.values.where((k) => k.switchable))
            AutoSwitch(kind: k, personId: p, person: p == null ? null : people[p], enabled: _on(k, p)),
      ],
      moments: [...moments_]..sort((a, b) => b.at.compareTo(a.at)),
      actions: [...actions_]..sort((a, b) => b.at.compareTo(a.at)),
      handledToday:
          moments_.where((m) => isToday(m.at)).length +
          actions_.where((a) => a.outcome == 'done' && isToday(a.at)).length,
    );
  }

  @override
  Future<String?> saveSettings(AiSettings s) async {
    if (unreachable) return 'failed';
    settings_ = s;
    return null;
  }

  @override
  Future<({MemoryFact? fact, String? word})> remember(String text) async {
    final t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.length < 2 || t.length > 200) return (fact: null, word: 'field_invalid');
    if (memory_.any((m) => m.text.toLowerCase() == t.toLowerCase())) return (fact: null, word: 'already_remembered');
    if (memory_.length >= 50) return (fact: null, word: 'memory_full');
    final f = MemoryFact(id: 'mem-${_n++}', text: t, at: bookNow);
    memory_.add(f);
    return (fact: f, word: null);
  }

  @override
  Future<String?> forget([String? id]) async {
    if (id == null) {
      memory_.clear();
      return null;
    }
    final before = memory_.length;
    memory_.removeWhere((m) => m.id == id);
    return memory_.length == before ? 'not_found' : null;
  }

  @override
  Future<String?> log(String intent, String summary, String outcome) async {
    logged.add((intent, summary, outcome));
    actions_.add(AiAction(id: 'act-${_n++}', intent: intent, summary: summary, outcome: outcome, at: bookNow));
    return null;
  }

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
    logged.add((intent, summary, outcome));
    final id = 'act-${_n++}';
    actions_.add(AiAction(id: id, intent: intent, summary: summary, outcome: outcome, at: bookNow));
    steps.add(
      AiStep(
        id: id,
        intent: intent,
        summary: summary,
        outcome: outcome,
        at: bookNow,
        personId: personId,
        personName: personId == null ? null : people[personId],
        refKind: refKind,
        refIds: refIds,
        reason: reason,
        undoUntil: outcome == 'done' && (intent == 'book' || intent == 'mark_dose')
            ? bookNow.add(const Duration(hours: 12))
            : null,
      ),
    );
    return id;
  }

  @override
  Future<List<AiStep>> aiLog() async {
    if (unreachable) throw StateError('unreachable');
    return [...steps]..sort((a, b) => b.at.compareTo(a.at));
  }

  @override
  Future<String?> undoStep(String id) async {
    if (undoWord != null) return undoWord;
    final i = steps.indexWhere((s) => s.id == id);
    if (i < 0) return 'not_found';
    final s = steps[i];
    if (s.undone) return 'already_undone';
    undone.add(id);
    steps[i] = AiStep(
      id: s.id,
      intent: s.intent,
      summary: s.summary,
      outcome: s.outcome,
      at: s.at,
      personId: s.personId,
      personName: s.personName,
      refKind: s.refKind,
      refIds: s.refIds,
      undoUntil: s.undoUntil,
      undoneAt: bookNow,
    );
    steps.add(
      AiStep(id: 'act-${_n++}', intent: s.intent, summary: s.summary, outcome: 'undone', at: bookNow, undoes: id),
    );
    return null;
  }

  /// CT: what the person chose for their threads, the server's rules (never into itself, no chains).
  final picks = <String, ThreadPick>{};

  @override
  Future<List<ThreadPick>> threadPicks() async {
    if (unreachable) throw StateError('unreachable');
    return [...picks.values];
  }

  ThreadPick _pick(String key) => picks[key] ?? ThreadPick(key: key);

  @override
  Future<String?> threadName(String key, String? name) async {
    final p = _pick(key);
    final n = name?.trim();
    if (n != null && n.length > 40) return 'field_invalid';
    picks[key] = ThreadPick(
      key: key,
      name: n == null || n.isEmpty ? null : n,
      closedAt: p.closedAt,
      mergedInto: p.mergedInto,
    );
    return null;
  }

  @override
  Future<String?> threadClose(String key, {required bool closed}) async {
    final p = _pick(key);
    picks[key] = ThreadPick(
      key: key,
      name: p.name,
      closedAt: closed ? (p.closedAt ?? bookNow) : null,
      mergedInto: p.mergedInto,
    );
    return null;
  }

  @override
  Future<String?> threadMerge(String key, String? into) async {
    if (into != null &&
        (into == key || picks[into]?.mergedInto != null || picks.values.any((p) => p.mergedInto == key))) {
      return 'field_invalid';
    }
    final p = _pick(key);
    picks[key] = ThreadPick(key: key, name: p.name, closedAt: p.closedAt, mergedInto: into);
    return null;
  }

  @override
  Future<String?> setAutomation(AutoKind kind, bool enabled, {String? personId}) async {
    if (personId != null && !people.containsKey(personId)) return 'not_found';
    switches[(kind, personId)] = enabled;
    return null;
  }

  @override
  Future<void> seen() async {
    seenCalls++;
    for (var i = 0; i < moments_.length; i++) {
      final m = moments_[i];
      moments_[i] = InboxMoment(
        id: m.id,
        kind: m.kind,
        personId: m.personId,
        title: m.title,
        body: m.body,
        data: m.data,
        at: m.at,
        seen: true,
      );
    }
  }

  /// No paid plan unless a test gives one (the assistant comes with Plus, Family or Pro).
  AiUse use = const AiUse();

  @override
  Future<AiUse> aiUse() async => use;

  FamilyPlan family = const FamilyPlan();
  final aiCalls = <String>[];

  @override
  Future<String?> setAiModel(String id) async {
    aiCalls.add('model $id');
    use = AiUse(
      plan: use.plan,
      endsAt: use.endsAt,
      cancelled: use.cancelled,
      session: use.session,
      week: use.week,
      model: id,
      models: use.models,
      creditRupees: use.creditRupees,
      sharedBy: use.sharedBy,
      members: use.members,
    );
    return null;
  }

  @override
  Future<FamilyPlan> familyPlan() async => family;

  @override
  Future<String?> familyPlanSet(String linkId, {required bool on}) async {
    aiCalls.add('family $linkId $on');
    final all = [...family.on, ...family.canAdd];
    final who = all.firstWhere((p) => p.linkId == linkId);
    final onPlan = [...family.on.where((p) => p.linkId != linkId), if (on) who];
    family = FamilyPlan(
      family: true,
      room: 4 - onPlan.length,
      on: onPlan,
      canAdd: [...family.canAdd.where((p) => p.linkId != linkId), if (!on) who],
    );
    return null;
  }

  @override
  Future<String?> familyPlanLeave() async {
    aiCalls.add('leave');
    use = const AiUse();
    return null;
  }
}
