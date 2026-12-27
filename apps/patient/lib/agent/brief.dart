// The brief (deep 02 TODAY, deep 19 §8): what Today shows, decided from the open loops at a moment. The stack holds what
// is yours to do now; the rest waits below it, moving when someone else or the agent has the next step. Rules and
// fixed sentences only, so Today never waits on a model.

import 'loops.dart';
import 'rank.dart';
import 'world.dart';

/// One loop on Today: where it ranked, its small pill, and why it's there.
final class BriefItem {
  const BriefItem(this.ranked, this.at, {this.night = false});

  final Ranked ranked;
  final DateTime at;
  final bool night;

  Loop get loop => ranked.loop;

  /// Someone else, or the agent, has the next step: Today shows it moving with a live dot, never as yours to do.
  bool get moving => loop.owner != Owner.you;

  /// "Why am I seeing this?": the top reason, then where it came from.
  String get why => ranked.why;

  /// The pill beside it: "Now", "Leave by 10:20", "New", "For Ba" (TODAY-04).
  String get pill {
    final l = loop;
    if (!l.whose.me && l.owner == Owner.you) return 'For ${l.whose.name}';
    if (l.urgent) return 'Now';
    final due = l.due;
    return switch (l.kind) {
      LoopKind.dose when ranked.reason == Reason.dueNow => 'Now',
      LoopKind.dose when due != null && due.hour >= 18 => 'Tonight',
      LoopKind.dose when due != null => AgentWords.hm(due),
      LoopKind.visit when due != null && AgentWords.sameDay(due, at) => 'Leave by ${AgentWords.hm(due)}',
      LoopKind.visit when due != null && due.hour < 9 => 'Early',
      LoopKind.visit => 'Visit',
      LoopKind.report => 'New',
      LoopKind.refill => 'Refill',
      LoopKind.test => 'Test',
      LoopKind.followUp => 'Visit',
      LoopKind.promise => 'You said',
      _ => 'Today',
    };
  }
}

/// Today's brief at one moment.
final class Brief {
  const Brief._({
    required this.at,
    required this.now,
    required this.today,
    required this.soon,
    required this.more,
    required this.news,
    required this.night,
  });

  /// The stack: at most four, each yours to do and doable now.
  static const stackMost = 4;

  /// Nothing on Today is endless: at most seven in all, then "and N more" (TODAY, AG-09).
  static const most = 7;

  final DateTime at;

  /// The float stack, ranked.
  final List<BriefItem> now;

  /// Later today, and what's moving without you.
  final List<BriefItem> today;

  /// Due on another day this week or later.
  final List<BriefItem> soon;

  /// Live loops past the seven (AG-09).
  final int more;

  /// What was done for you or by your people today, newest first.
  final List<News> news;

  final bool night;

  int get shown => now.length + today.length + soon.length;

  /// Nothing needs you: one calm line, never filler (TODAY-01).
  bool get nothing => shown == 0;

  /// The day's brief. [adult]: under 18 nothing is learned from taps (TODAY-03). [usual]: how often the person acted on
  /// each kind, from their own taps.
  factory Brief.day(AgentWorld world, DateTime at, {bool adult = true, Map<LoopKind, int> usual = const {}}) {
    final ranked = Rank.rank(world.liveAt(at), at, adult: adult, usual: usual);
    final now = <BriefItem>[], today = <BriefItem>[], soon = <BriefItem>[];
    var more = 0;
    for (final r in ranked) {
      final item = BriefItem(r, at);
      final l = r.loop;
      if (now.length < stackMost && l.owner == Owner.you && l.readyAt(at)) {
        now.add(item);
      } else if (now.length + today.length + soon.length >= most) {
        more++;
      } else if (l.due case final due? when !item.moving && !AgentWords.sameDay(due, at) && due.isAfter(at)) {
        // Something moving (the agent checking, a lab working) stays in today: it's happening now.
        soon.add(item);
      } else {
        today.add(item);
      }
    }
    return Brief._(at: at, now: now, today: today, soon: soon, more: more, news: world.newsAt(at), night: false);
  }

  /// Whether [at] falls in your own night (NIGHT-01): from your sleep time to your wake time, in minutes from
  /// midnight, as you set your day (MD17). A day that sleeps after midnight (a night shift) works the same way round.
  static bool asleep(DateTime at, {required int wake, required int sleep}) {
    final m = at.hour * 60 + at.minute;
    if (wake == sleep) return false;
    return sleep > wake ? (m >= sleep || m < wake) : (m >= sleep && m < wake);
  }

  /// At night only what matters tonight (deep 02 NIGHT): safety first, tonight's doses and an early token tomorrow,
  /// in the order they come. Everything else waits for the morning's brief.
  factory Brief.night(AgentWorld world, DateTime at) {
    final morning = DateTime(at.year, at.month, at.day + 1, 4);
    final tomorrow = at.add(const Duration(days: 1));
    bool tonight(Ranked r) {
      final l = r.loop;
      if (r.first) return true;
      final due = l.due;
      if (due == null || l.owner != Owner.you) return false;
      return switch (l.kind) {
        // Tonight's: from three hours ago until the morning. A morning dose still open waits on your medicines' day.
        LoopKind.dose => !due.isBefore(at.subtract(const Duration(hours: 3))) && due.isBefore(morning),
        LoopKind.visit => AgentWords.sameDay(due, tomorrow) && due.hour < 10,
        _ => false,
      };
    }

    final kept =
        [
          for (final r in Rank.rank(world.liveAt(at), at, adult: false))
            if (tonight(r)) r,
        ]..sort((a, b) {
          if (a.first != b.first) return a.first ? -1 : 1;
          final ad = a.loop.due, bd = b.loop.due;
          if (ad == null || bd == null) return ad == bd ? 0 : (ad == null ? -1 : 1);
          return ad.compareTo(bd);
        });
    final now = [for (final r in kept.take(stackMost)) BriefItem(r, at, night: true)];
    return Brief._(
      at: at,
      now: now,
      today: const [],
      soon: const [],
      more: kept.length - now.length,
      news: const [],
      night: true,
    );
  }

  /// What changed while you were away (G5), as a count only: shown on Today once you've unlocked, never on the
  /// sign-in page or the lock screen, and never what it was. New since you last looked: an open loop that started
  /// after then (a report released, a refill, a plan line), but not the day's own dose moments (those are the day, not
  /// news), and whatever your fam or the agent did meanwhile.
  static int away(AgentWorld world, {required DateTime since, required DateTime at}) =>
      world.liveAt(at).where((l) => l.opened.isAfter(since) && l.kind != LoopKind.dose).length +
      world.newsSince(since, at).length;
}

/// The brief's own fixed sentences.
abstract final class BriefWords {
  /// The rolling line's first line.
  static String count(Brief b) {
    if (b.night) return 'Only what matters tonight.';
    return switch (b.now.length) {
      0 => 'Nothing needs you yet.',
      1 => 'One thing for you today.',
      final n => '$n things today. Swipe through them.',
    };
  }

  static const laterToday = 'Later today';
  static const thisWeek = 'This week';
  static String more(int n) => n == 1 ? 'And 1 more' : 'And $n more';
  static const doneToday = 'Done today';

  /// G5's capsule on Today: a count, never what.
  static String away(int n) => n == 1 ? '1 new thing while you were away' : '$n new things while you were away';

  /// A news line as a row's title: "Ba’s 9:00 dose: taken".
  static String newsTitle(News n) => n.words.endsWith('.') ? n.words.substring(0, n.words.length - 1) : n.words;

  /// "Fam, 2 minutes ago" (or "Fam, at 7:40" once it's over an hour).
  static String ago(News n, DateTime at) {
    final m = at.difference(n.at).inMinutes;
    final when = switch (m) {
      <= 0 => 'just now',
      1 => '1 minute ago',
      < 60 => '$m minutes ago',
      _ => 'at ${AgentWords.hm(n.at)}',
    };
    return n.whose.me ? 'You, $when' : 'Fam, $when';
  }
}
