// What I did for you (DID), the agent's log as the server keeps it (`my_ai_log`, `20261228140000_agent_log`): every
// step with whose it was (DID-02), what it touched, how long it can be undone (a booking until 15 minutes before its
// time, the doses marked for 12 hours) and why it failed (DID-03). Undo runs on the server and writes a new line; after
// the window the page says why it can't and what to do instead (DID-01). The log is append-only: nothing here edits it.

import 'package:flutter/foundation.dart';

@immutable
class AiStep {
  const AiStep({
    required this.id,
    required this.intent,
    required this.summary,
    required this.outcome,
    required this.at,
    this.personId,
    this.personName,
    this.refKind,
    this.refIds = const [],
    this.undoUntil,
    this.reason,
    this.undoes,
    this.undoneAt,
    this.visitStartsAt,
    this.visitStatus,
    this.visitDoctorId,
  });

  final String id;
  final String intent; // find_care, book, move_visit, cancel_visit, mark_dose, remember, automation, open
  final String summary;
  final String outcome; // done, declined, failed, undone
  final DateTime at;
  final String? personId;
  final String? personName;
  final String? refKind; // visit, doses, doctor, medicines
  final List<String> refIds;
  final DateTime? undoUntil;
  final String? reason;

  /// The line this one undid; such a line is bookkeeping, shown on the line it undid.
  final String? undoes;
  final DateTime? undoneAt;
  final DateTime? visitStartsAt;
  final String? visitStatus;
  final String? visitDoctorId;

  static AiStep? from(Object? v) {
    if (v is! Map) return null;
    final r = v.cast<String, dynamic>();
    final id = r['id'], intent = r['intent'], summary = r['summary'], outcome = r['outcome'], at = r['at'];
    if (id is! String || intent is! String || summary is! String || outcome is! String || at is! String) return null;
    final when = DateTime.tryParse(at);
    if (when == null) return null;
    final person = r['person'] is Map ? (r['person'] as Map).cast<String, dynamic>() : null;
    final visit = r['visit'] is Map ? (r['visit'] as Map).cast<String, dynamic>() : null;
    DateTime? time(Object? s) => s is String ? DateTime.tryParse(s) : null;
    return AiStep(
      id: id,
      intent: intent,
      summary: summary,
      outcome: outcome,
      at: when,
      personId: person?['id'] as String?,
      personName: person?['name'] as String?,
      refKind: r['ref_kind'] as String?,
      refIds: [for (final x in (r['ref_ids'] as List? ?? const [])) '$x'],
      undoUntil: time(r['undo_until']),
      reason: r['reason'] as String?,
      undoes: r['undoes'] as String?,
      undoneAt: time(r['undone_at']),
      visitStartsAt: time(visit?['starts_at']),
      visitStatus: visit?['status'] as String?,
      visitDoctorId: visit?['doctor_id'] as String?,
    );
  }

  bool get undone => undoneAt != null;

  /// Undo is still open: a done step, not undone, inside its window.
  bool canUndo(DateTime now) => outcome == 'done' && !undone && undoUntil != null && now.isBefore(undoUntil!);

  /// DID-01: it could be undone once, and its window has passed.
  bool pastWindow(DateTime now) => outcome == 'done' && !undone && undoUntil != null && !now.isBefore(undoUntil!);

  /// DID-03: where to try a failed step again (the doctor it tried, your day), or null.
  String? get tryAgainAt => switch ((intent, refKind)) {
    ('book', 'doctor') when refIds.isNotEmpty => 'F5',
    ('mark_dose', _) => 'MD1',
    _ => null,
  };
}

List<AiStep> aiStepsFrom(Object? v) => [for (final x in (v is List ? v : const [])) ?AiStep.from(x)];

/// One person's part of DID: what was done (Undo while it's open), and what was undone, failed or said no to.
@immutable
class DidGroup {
  const DidGroup({required this.personId, required this.personName, required this.done, required this.notDone});

  /// Null for the person on this phone (DID-02: everyone else under their name).
  final String? personId;
  final String? personName;
  final List<AiStep> done;
  final List<AiStep> notDone;
}

/// The log as DID shows it: yours first, then each person you manage under their name; the undo lines themselves are
/// folded into the line they undid. Newest first in each group.
List<DidGroup> didGroups(List<AiStep> steps) {
  final shown = [
    for (final s in steps)
      if (s.undoes == null) s,
  ]..sort((a, b) => b.at.compareTo(a.at));
  final people = <String?, String?>{null: null};
  for (final s in shown) {
    if (s.personId != null) people.putIfAbsent(s.personId, () => s.personName);
  }
  return [
    for (final MapEntry(key: id, value: name) in people.entries)
      DidGroup(
        personId: id,
        personName: name,
        done: [
          for (final s in shown)
            if (s.personId == id && s.outcome == 'done' && !s.undone) s,
        ],
        notDone: [
          for (final s in shown)
            if (s.personId == id && (s.outcome != 'done' || s.undone)) s,
        ],
      ),
  ]..removeWhere((g) => g.personId != null && g.done.isEmpty && g.notDone.isEmpty);
}

abstract final class DidWords {
  static const title = 'What I did for you';
  static const lede = 'Every step I took, for you and for the people you manage. Nothing here can be edited.';
  static const done = 'Done';
  static const notDone = 'Undone, failed or not now';
  static const nothing = 'Nothing yet. When I book, mark or find something for you, it’s kept here.';
  static const waiting = 'Anything waiting for your yes is on your desk.';
  static const openDesk = 'Open your desk';
  static const undo = 'Undo';
  static const undoneNow = 'Undone.';
  static const tryAgain = 'Try again';
  static const notNow = 'You said not now.';
  static String forWhom(String name) => 'For ${name.split(' ').first}';
  static String undoneAt(String when) => 'Undone $when.';
  static String undoUntil(String when) => 'You can undo this until $when.';

  /// DID-01: past the window, why it can't, and what to do instead.
  static String pastWindow(AiStep s) => switch (s.intent) {
    'book' when s.visitStatus == 'booked' || s.visitStatus == 'checked_in' =>
      'It starts soon, too close to undo here. Cancel it from your token if you can’t go.',
    'book' => 'This visit has already happened or ended, so there’s nothing to undo.',
    'mark_dose' => 'Marked more than 12 hours ago, so it stays. Your day shows how it was marked.',
    _ => 'This can’t be undone any more.',
  };

  static const openVisits = 'Open your visits';
  static const openDay = 'Open your day';

  /// DID-03: why it failed, in plain words.
  static String reason(String? w) => switch (w) {
    'time_taken' || 'token_taken' => 'That token was taken by someone else just before.',
    'paused' => 'The doctor wasn’t taking new tokens then.',
    'too_soon' => 'That time was too close to book.',
    'visit_not_open' => 'That visit couldn’t be changed any more.',
    'not_found' => 'It wasn’t there any more.',
    'consent_needed' => 'Your rules weren’t agreed yet.',
    'parent_needed' => 'A parent’s okay was needed first.',
    _ => 'It didn’t go through.',
  };

  static String refusal(String? w) => switch (w) {
    null => '',
    'undo_window_passed' => 'Too late to undo this one now.',
    'already_undone' => 'Already undone.',
    'visit_not_open' => 'That visit can’t be cancelled any more.',
    'not_found' => 'It isn’t there any more.',
    _ => 'That didn’t go through. Try again in a moment.',
  };
}
