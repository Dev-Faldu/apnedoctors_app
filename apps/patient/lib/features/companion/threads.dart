// CT, care threads (plan/deep/19-the-agent.md §12): one thread for each doctor a person sees and one for each person they
// manage, worked out on the phone from the account's own visits, signed plans and messages. The server keeps only what
// the person chose for one (`my_care_threads`: its name in their words, closed, merged into another;
// 20261228160000_care_threads). Threads are named by us only as "With Dr Asha Rao" or "Ba’s care", never a condition;
// her space never makes a thread; a closed thread opens again when a new visit is booked in it.

import 'package:flutter/foundation.dart';

import '../book/book.dart' show BookCopy, MsgDoctor, Visit, VisitStatus;
import '../pad/rx.dart' show RunningPlan;

/// What the person chose for a thread, as `my_care_threads` sends it.
@immutable
class ThreadPick {
  const ThreadPick({required this.key, this.name, this.closedAt, this.mergedInto});

  final String key;
  final String? name;
  final DateTime? closedAt;
  final String? mergedInto;

  static List<ThreadPick> list(Object? raw) => [
    for (final r in (raw is List ? raw : const []))
      if (r is Map && r['key'] is String)
        ThreadPick(
          key: r['key'] as String,
          name: r['name'] as String?,
          closedAt: DateTime.tryParse('${r['closed_at']}'),
          mergedInto: r['merged_into'] as String?,
        ),
  ];
}

enum ThreadEventKind { visit, plan, message }

/// One thing in a thread's timeline, or its next step.
@immutable
class ThreadEvent {
  const ThreadEvent({required this.kind, required this.at, required this.title, required this.line, this.source});

  final ThreadEventKind kind;
  final DateTime at;
  final String title;
  final String line;

  /// The visit, plan or doctor it opens.
  final Object? source;
}

@immutable
class CareThread {
  const CareThread({
    required this.key,
    required this.ownName,
    this.name,
    this.closed = false,
    this.whose,
    this.with_ = const [],
    this.next = const [],
    this.timeline = const [],
    this.merged = const [],
  });

  /// `doctor:<id>` or `person:<id>`.
  final String key;

  /// The name we give it ("With Dr Asha Rao", "Ba’s care"); [name] is theirs when they gave one.
  final String ownName;
  final String? name;
  final bool closed;

  /// Someone they manage, for a person's thread; null for their own.
  final String? whose;

  /// The doctors and places in it, as their names.
  final List<String> with_;

  /// What comes next: a visit still to come, a doctor's reply not read.
  final List<ThreadEvent> next;

  /// Newest first.
  final List<ThreadEvent> timeline;

  /// The threads folded into this one.
  final List<String> merged;

  String get shown => name ?? ownName;
  bool get isPerson => key.startsWith('person:');
  DateTime? get last => timeline.isEmpty ? null : timeline.first.at;
}

/// The person's threads at [now] from their own reads: open first (the most recent first), then closed. A thread merged
/// into another is folded into it; a closed one that has a visit booked since it was closed is open again.
List<CareThread> careThreads({
  required DateTime now,
  List<Visit> visits = const [],
  List<RunningPlan> plans = const [],
  List<MsgDoctor> messages = const [],
  List<ThreadPick> picks = const [],
}) {
  final pickOf = {for (final p in picks) p.key: p};
  String keyOf(Visit v) => v.personId != null && !v.forSelf ? 'person:${v.personId}' : 'doctor:${v.doctor.id}';
  final byKey = <String, List<Visit>>{};
  for (final v in visits) {
    byKey.putIfAbsent(keyOf(v), () => []).add(v);
  }
  final visitById = {for (final v in visits) v.id: v};

  // where each thread's things go: its own key, or the thread it was merged into (one step, the server keeps no chains)
  String home(String k) {
    final into = pickOf[k]?.mergedInto;
    return into != null && byKey.containsKey(into) ? into : k;
  }

  final events = <String, List<ThreadEvent>>{};
  final next = <String, List<ThreadEvent>>{};
  final withOf = <String, Set<String>>{};
  final mergedOf = <String, List<String>>{};
  for (final MapEntry(key: k, value: vs) in byKey.entries) {
    final h = home(k);
    if (h != k) mergedOf.putIfAbsent(h, () => []).add(k);
    for (final v in vs) {
      withOf.putIfAbsent(h, () => {}).add('${_dr(v.doctor.fullName)} · ${v.place.name}');
      final e = ThreadEvent(
        kind: ThreadEventKind.visit,
        at: v.startsAt,
        title: 'Token ${v.token} with ${_dr(v.doctor.fullName)}',
        line: '${BookCopy.when(v.startsAt, now)} · ${ThreadWords.visit(v.status)}',
        source: v,
      );
      if (v.status.open && v.startsAt.isAfter(now.subtract(const Duration(hours: 12)))) {
        next.putIfAbsent(h, () => []).add(e);
      } else {
        events.putIfAbsent(h, () => []).add(e);
      }
    }
  }
  for (final p in plans) {
    final v = visitById[p.visitId];
    if (v == null) continue;
    events
        .putIfAbsent(home(keyOf(v)), () => [])
        .add(
          ThreadEvent(
            kind: ThreadEventKind.plan,
            at: p.signedAt,
            title: ThreadWords.plan(p.doctor),
            line: '${BookCopy.when(p.signedAt, now)} · ${ThreadWords.lines(p.items.length)}',
            source: v,
          ),
        );
  }
  for (final d in messages) {
    final k = 'doctor:${d.id}';
    final last = d.last;
    if (!byKey.containsKey(k) || last == null) continue;
    final e = ThreadEvent(
      kind: ThreadEventKind.message,
      at: last.at,
      title: d.unread > 0 ? ThreadWords.replied(d.name) : ThreadWords.messages(d.name),
      line: BookCopy.when(last.at, now),
      source: d,
    );
    (d.unread > 0 ? next : events).putIfAbsent(home(k), () => []).add(e);
  }

  final out = <CareThread>[];
  for (final MapEntry(key: k, value: vs) in byKey.entries) {
    if (home(k) != k) continue;
    final pick = pickOf[k];
    final first = vs.first;
    final person = k.startsWith('person:');
    final own = person ? ThreadWords.personCare(first.visitorName) : ThreadWords.withDoctor(first.doctor.fullName);
    final closedAt = pick?.closedAt;
    final reopened = closedAt != null && vs.any((v) => v.status.open && v.startsAt.isAfter(closedAt));
    out.add(
      CareThread(
        key: k,
        ownName: own,
        name: pick?.name,
        closed: closedAt != null && !reopened,
        whose: person ? first.visitorName : null,
        with_: [...?withOf[k]],
        next: [...?next[k]]..sort((a, b) => a.at.compareTo(b.at)),
        timeline: [...?events[k]]..sort((a, b) => b.at.compareTo(a.at)),
        merged: [...?mergedOf[k]],
      ),
    );
  }
  DateTime at(CareThread t) => t.next.isNotEmpty ? t.next.first.at : (t.last ?? DateTime.utc(2000));
  out.sort((a, b) {
    if (a.closed != b.closed) return a.closed ? 1 : -1;
    return at(b).compareTo(at(a));
  });
  return out;
}

/// A doctor's name with Dr once, however the record writes it.
String _dr(String n) => n.startsWith('Dr ') ? n : 'Dr $n';

abstract final class ThreadWords {
  static const title = 'Care threads';
  static const lede = 'One for each doctor you see and each person you manage. Only you see them.';
  static const open = 'Open';
  static const closed = 'Closed';
  static const noneTitle = 'No threads yet';
  static const none = 'A visit you book starts one, for you or someone you manage.';
  static const find = 'Find a doctor';
  static const thisThread = 'This thread';
  static const reading = 'Reading your threads';
  static const next = 'Next';
  static const timeline = 'What happened';
  static const withWhom = 'With';
  static const rename = 'Rename';
  static const close = 'It’s done';
  static const reopen = 'Open it again';
  static const merge = 'Put it with another';
  static const unmerge = 'Take them apart';
  static const renameTitle = 'Call it what you like';
  static const renameLine = 'In your own words. Only you see it.';
  static const save = 'Save';
  static String ownName(String n) => 'Use “$n”';
  static const mergeTitle = 'Put it with which thread?';
  static const mergeLine = 'Its visits and plans show in that thread. You can take them apart any time.';
  static const nothingToMerge = 'There’s no other open thread to put it with.';
  static const private = 'Only you see this thread.';
  static String withDoctor(String doctor) => 'With ${_dr(doctor)}';
  static String personCare(String name) => '${name.split(' ').first}’s care';
  static String plan(String doctor) => 'Plan signed by ${_dr(doctor)}';
  static String lines(int n) => n == 1 ? '1 medicine' : '$n medicines';
  static String replied(String doctor) => '${_dr(doctor)} replied';
  static String messages(String doctor) => 'Messages with ${_dr(doctor)}';
  static String merged(int n) => n == 1 ? '1 thread put with it' : '$n threads put with it';
  static String last(DateTime at, DateTime now) => 'Last: ${BookCopy.when(at, now)}';
  static String visit(VisitStatus s) => switch (s) {
    VisitStatus.booked => 'Booked',
    VisitStatus.checkedIn => 'Checked in',
    VisitStatus.called => 'Called in',
    VisitStatus.inRoom => 'In the room',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t go',
    VisitStatus.cancelled => 'Cancelled',
  };
  static String refusal(String? w) => switch (w) {
    null => '',
    'field_invalid' => 'That can’t be done with these two threads.',
    'not_found' => 'That thread isn’t there any more.',
    _ => 'That didn’t go through. Try again in a moment.',
  };
}
