// How the agent decides what matters now (deep 19 §6; deep 02 TODAY). Written-down rules, the same for everyone, tested.
// There is no input for money: nothing is ever ranked by who pays.
//
//   safety first, always on top (by time), then
//   score = stakes × time pressure × readiness ÷ effort (× what you usually act on, adults only)

import 'loops.dart';
import 'world.dart';

/// The top reason a loop is where it is, said under "Why am I seeing this?".
enum Reason { urgent, dueNow, notMarked, leaveSoon, overdue, soon, today, byDay, later, fresh, open }

final class Ranked {
  const Ranked(this.loop, {required this.at, required this.first, required this.score, required this.reason});
  final Loop loop;

  /// The moment it was ranked at.
  final DateTime at;

  /// Safety first: above everything else, whatever the score.
  final bool first;
  final double score;
  final Reason reason;

  /// "It’s due now." / "You leave at 10:20." / "It’s due at 9:30 tonight." / "It’s due by Thursday."
  String get reasonWords {
    final visit = loop.kind == LoopKind.visit;
    final due = loop.due;
    String by(DateTime t) => visit ? 'You leave at ${AgentWords.hm(t)}' : 'It’s due at ${AgentWords.hm(t)}';
    return switch (reason) {
      Reason.urgent => '',
      Reason.dueNow => 'It’s due now.',
      Reason.notMarked => '',
      Reason.leaveSoon => 'You leave within the hour.',
      Reason.overdue => visit ? 'It’s time to leave.' : 'It’s past its date.',
      Reason.soon => '${by(due!)}.',
      Reason.today => '${by(due!)} ${due.hour >= 18 ? 'tonight' : 'today'}.',
      Reason.byDay when AgentWords.sameDay(due!, at.add(const Duration(days: 1))) =>
        visit ? '${by(due)} tomorrow.' : 'It’s due tomorrow.',
      Reason.byDay => 'It’s due by ${AgentWords.day(due!)}.',
      Reason.later => 'It’s due on ${AgentWords.date(due!)}.',
      Reason.fresh => 'It’s new today.',
      Reason.open => '',
    };
  }

  /// The whole "Why am I seeing this?": the top reason, then where it came from.
  String get why => [reasonWords, loop.why].where((s) => s.isNotEmpty).join(' ');
}

abstract final class Rank {
  /// Safety first (deep 02 TODAY): a worse check-in, a dose due now, a token within the hour, someone you look after
  /// whose dose isn't marked.
  static Reason? safety(Loop l, DateTime now) {
    if (l.urgent) return Reason.urgent;
    final due = l.due;
    if (due == null || l.owner != Owner.you) return null;
    final mins = due.difference(now).inMinutes;
    return switch (l.kind) {
      LoopKind.dose when l.whose.me && mins <= 30 && mins >= -180 => Reason.dueNow,
      LoopKind.dose when !l.whose.me => Reason.notMarked,
      LoopKind.visit when mins <= 60 && mins >= -30 => Reason.leaveSoon,
      _ => null,
    };
  }

  static (double, Reason) _time(Loop l, DateTime now) {
    final due = l.due;
    if (due == null) {
      return AgentWords.sameDay(l.opened, now) ? (1.0, Reason.fresh) : (.4, Reason.open);
    }
    if (due.isBefore(now)) return (1.5, Reason.overdue);
    final mins = due.difference(now).inMinutes;
    if (mins <= 120) return (1.2, Reason.soon);
    if (AgentWords.sameDay(due, now)) return (1.0, Reason.today);
    final days = DateTime(due.year, due.month, due.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    if (days <= 3) return (.7, Reason.byDay);
    if (days <= 7) return (.5, Reason.byDay);
    return (.3, Reason.later);
  }

  static double _stakes(Stakes s) => switch (s) {
    Stakes.low => 1,
    Stakes.medium => 2,
    Stakes.high => 3,
  };

  static double _effort(int taps) => taps <= 1 ? 1 : (taps == 2 ? 1.5 : 2);

  /// Ranks [loops] at [now]. [usual] is how often the person acted on each kind, learned only from their own taps and
  /// used only for adults: never for anyone under 18 (DPDP Act s.9(3), TODAY-03).
  static List<Ranked> rank(
    Iterable<Loop> loops,
    DateTime now, {
    bool adult = true,
    Map<LoopKind, int> usual = const {},
  }) {
    final ranked = [
      for (final l in loops)
        if (l.live)
          () {
            if (safety(l, now) case final r?) return Ranked(l, at: now, first: true, score: double.infinity, reason: r);
            final (t, reason) = _time(l, now);
            final ready = l.readyAt(now) ? 1.0 : .3;
            final learned = adult ? 1 + (usual[l.kind] ?? 0).clamp(0, 10) / 50 : 1.0;
            final score = _stakes(l.stakes) * t * ready / _effort(l.taps) * learned;
            return Ranked(l, at: now, first: false, score: score, reason: reason);
          }(),
    ];
    ranked.sort((a, b) {
      if (a.first != b.first) return a.first ? -1 : 1;
      if (!a.first && a.score != b.score) return b.score.compareTo(a.score);
      // Ties (and safety among itself): the earlier date first, then the older loop, then the id, so it never jitters.
      final ad = a.loop.due, bd = b.loop.due;
      if (ad != null && bd != null && ad != bd) return ad.compareTo(bd);
      if ((ad == null) != (bd == null)) return ad == null ? 1 : -1;
      final o = a.loop.opened.compareTo(b.loop.opened);
      return o != 0 ? o : a.loop.id.compareTo(b.loop.id);
    });
    return ranked;
  }
}
