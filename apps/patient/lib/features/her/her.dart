import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../about_you/basics.dart' show istToday;
import '../space/space.dart' show HerStage;

/// HS1 her space, the lotus (the whole app, decided, 2026-11-29): her periods and how she feels, learned only from her
/// own logs, kept where only she can read them (`public.my_her_space` and friends).

/// "How's today?": what she can say about a day. The server keeps the same words.
enum Feeling {
  energetic('energetic', 'Energetic'),
  calm('calm', 'Calm'),
  cramps('cramps', 'Cramps'),
  low('low', 'Low'),
  acne('acne', 'Acne'),
  cantSleep('cant_sleep', 'Can’t sleep');

  const Feeling(this.server, this.label);
  final String server;
  final String label;

  static Feeling? from(Object? word) {
    for (final f in values) {
      if (f.server == word) return f;
    }
    return null;
  }
}

/// A date with no time, as the server writes it (yyyy-mm-dd), in UTC so day arithmetic never meets a clock change.
DateTime dayOf(int y, int m, int d) => DateTime.utc(y, m, d);

DateTime? parseDay(Object? s) {
  if (s is! String) return null;
  final p = DateTime.tryParse(s);
  return p == null ? null : dayOf(p.year, p.month, p.day);
}

String dayWord(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int daysBetween(DateTime from, DateTime to) => to.difference(from).inHours ~/ 24;

/// Today in India: her days are India's days, as on the server.
DateTime herToday(DateTime now) => istToday(now);

/// A period she logged: the day it started, and the day it ended once she said so.
@immutable
class HerPeriod {
  const HerPeriod(this.start, [this.end]);
  final DateTime start;
  final DateTime? end;

  HerPeriod endedOn(DateTime? day) => HerPeriod(start, day);

  @override
  bool operator ==(Object other) => other is HerPeriod && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'HerPeriod(${dayWord(start)}, ${end == null ? '…' : dayWord(end!)})';
}

/// Everything the lotus draws, as the server sent it.
@immutable
class HerSpaceData {
  const HerSpaceData({
    required this.today,
    this.stage,
    this.teen = false,
    this.periods = const [],
    this.days = const {},
  });

  final DateTime today;
  final HerStage? stage;
  final bool teen;

  /// Oldest first.
  final List<HerPeriod> periods;
  final Map<DateTime, Set<Feeling>> days;

  /// The server's reply, read carefully: anything it can't understand is left out, never guessed.
  static HerSpaceData? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    HerStage? stage;
    for (final s in HerStage.values) {
      if (s.server == r['stage']) stage = s;
    }
    final periods = <HerPeriod>[
      for (final p in (r['periods'] is List ? r['periods'] as List : const []))
        if (p is Map && parseDay(p['started_on']) != null)
          HerPeriod(parseDay(p['started_on'])!, parseDay(p['ended_on'])),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final days = <DateTime, Set<Feeling>>{
      for (final d in (r['days'] is List ? r['days'] as List : const []))
        if (d is Map && parseDay(d['day']) != null)
          parseDay(d['day'])!: {
            for (final f in (d['feelings'] is List ? d['feelings'] as List : const [])) ?Feeling.from(f),
          },
    };
    return HerSpaceData(
      today: parseDay(r['today']) ?? fallbackToday,
      stage: stage,
      teen: r['teen'] == true,
      periods: periods,
      days: days,
    );
  }

  HerSpaceData copyWith({List<HerPeriod>? periods, Map<DateTime, Set<Feeling>>? days, DateTime? today}) => HerSpaceData(
    today: today ?? this.today,
    stage: stage,
    teen: teen,
    periods: periods ?? this.periods,
    days: days ?? this.days,
  );

  /// With a period logged (or the one it falls inside, as the server answers).
  HerSpaceData withPeriod(HerPeriod p) =>
      copyWith(periods: [...periods.where((x) => x.start != p.start), p]..sort((a, b) => a.start.compareTo(b.start)));

  HerSpaceData withoutPeriod(DateTime start) => copyWith(periods: [...periods.where((x) => x.start != start)]);

  HerSpaceData withDay(DateTime day, Set<Feeling> feelings) =>
      copyWith(days: {...days}..[day] = Set.unmodifiable(feelings));

  Set<Feeling> feelingsOn(DateTime day) => days[day] ?? const {};
}

/// What the lotus shows.
enum HerMode {
  /// Her first period hasn't come yet (girls): nothing to track, a promise to be ready.
  waitingFirst,

  /// Tracking, nothing logged yet.
  empty,

  /// A period is on: started, not ended, within its first 10 days.
  onPeriod,

  /// Between periods.
  between,

  /// Pregnant, just had a baby, or just care: no period tracking, only how she feels.
  noTracking,
}

/// Her rhythm, learned only from her own logs (never from averages about other people). Pure, so it is tested.
@immutable
class HerRhythm {
  const HerRhythm._({
    required this.mode,
    this.day,
    this.periodDays = const {},
    this.cycles = 0,
    this.cycleLength,
    this.nextIn,
    this.strongDays = false,
    this.firstEver = false,
    this.petals = 28,
  });

  /// The shortest and longest gap between two starts that counts as one cycle. Anything else (a start she forgot to
  /// log, a mistaken tap) is left out of her rhythm rather than bent into it.
  static const shortest = 15, longest = 60;

  /// How many of her last cycles the rhythm reads.
  static const reads = 6;

  /// A period without an end stops counting as "on" after this many days (she may have forgotten to say it ended).
  static const openDays = 10;

  final HerMode mode;

  /// Day of her cycle (1 is the day her period started), or null with nothing logged.
  final int? day;

  /// The days of this cycle that were period days, as she logged them.
  final Set<int> periodDays;

  /// Complete cycles she has logged (both starts), within [shortest]–[longest] days.
  final int cycles;

  /// Her own average cycle, once she has logged at least two.
  final int? cycleLength;

  /// About how many days until her next period, from her own average; null when unknown or already past it (no
  /// "late" talk, no fake urgency).
  final int? nextIn;

  /// In at least two of her last three cycles she logged Energetic within a day of today's cycle day.
  final bool strongDays;

  /// Her very first period, logged from "my first period hasn't come yet".
  final bool firstEver;

  /// Petals on the ring: one for each day of her cycle (her own length once known; 28 is only a drawing until then).
  final int petals;

  static const maxPetals = 45;

  factory HerRhythm.of(HerSpaceData d) {
    final stage = d.stage;
    if (stage == HerStage.pregnant || stage == HerStage.afterBirth || stage == HerStage.justCare) {
      return const HerRhythm._(mode: HerMode.noTracking);
    }
    final past = [...d.periods.where((p) => !p.start.isAfter(d.today))];
    if (past.isEmpty) {
      return HerRhythm._(mode: stage == HerStage.firstPeriodWaiting ? HerMode.waitingFirst : HerMode.empty);
    }
    final latest = past.last;
    final day = daysBetween(latest.start, d.today) + 1;
    final open = latest.end == null;
    final on = open && day <= openDays;

    final gaps = <int>[for (var i = 1; i < past.length; i++) daysBetween(past[i - 1].start, past[i].start)]
        .where((g) => g >= shortest && g <= longest)
        .toList();
    final recent = gaps.length > reads ? gaps.sublist(gaps.length - reads) : gaps;
    final length = recent.length >= 2 ? (recent.reduce((a, b) => a + b) / recent.length).round() : null;
    final nextIn = length != null && !on && length - day + 1 > 0 ? length - day + 1 : null;

    final periodDays = <int>{
      if (latest.end != null)
        for (var i = 1; i <= daysBetween(latest.start, latest.end!) + 1; i++) i
      else if (on)
        for (var i = 1; i <= day; i++) i
      else
        1,
    };

    // strong days: earlier cycles (each from one start to the day before the next), read from her own logs
    var hits = 0;
    var looked = 0;
    for (var i = past.length - 2; i >= 0 && looked < 3; i--) {
      final from = past[i].start;
      final span = daysBetween(from, past[i + 1].start);
      if (span < shortest || span > longest) continue;
      looked++;
      for (var off = -1; off <= 1; off++) {
        final cd = day + off;
        if (cd < 1 || cd > span) continue;
        if (d.feelingsOn(from.add(Duration(days: cd - 1))).contains(Feeling.energetic)) {
          hits++;
          break;
        }
      }
    }

    final petals = math.min(maxPetals, math.max(length ?? 28, day));
    return HerRhythm._(
      mode: on ? HerMode.onPeriod : HerMode.between,
      day: day,
      periodDays: periodDays,
      cycles: gaps.length,
      cycleLength: length,
      nextIn: nextIn,
      strongDays: !on && hits >= 2,
      firstEver: stage == HerStage.firstPeriodWaiting && past.length == 1 && on,
      petals: petals,
    );
  }

  /// Which petal is today's (0-based), when there is a day.
  int? get todayPetal => day == null ? null : math.min(day!, petals) - 1;
}

/// The words of her space. Headlines lowercase, as everywhere in the app; sentences short and kind.
abstract final class HerCopy {
  static const title = 'her space';

  /// The word of the headline that gets a haldi brushstroke behind it.
  static String? accent(HerRhythm r) => switch (r.mode) {
    HerMode.waitingFirst => 'ready.',
    HerMode.empty => 'lotus.',
    HerMode.noTracking => 'pace.',
    HerMode.onPeriod when r.firstEver => 'okay.',
    HerMode.onPeriod when r.day == 1 => 'gentle.',
    HerMode.between when r.strongDays => 'strong',
    _ => '${r.day}.',
  };

  static String headline(HerRhythm r) => switch (r.mode) {
    HerMode.waitingFirst => 'when it comes,\nyou’ll be ready.',
    HerMode.empty => 'your lotus.',
    HerMode.noTracking => 'your space,\nyour pace.',
    HerMode.onPeriod when r.firstEver => 'it’s here.\nyou’re okay.',
    HerMode.onPeriod when r.day == 1 => 'day 1.\nbe gentle.',
    HerMode.between when r.strongDays => 'your strong\ndays.',
    _ => 'day ${r.day}.',
  };

  static String lede(HerRhythm r) => switch (r.mode) {
    HerMode.waitingFirst =>
      'Nothing to track yet. When your first period comes, tap below. You’ll know what to do, and you won’t be alone.',
    HerMode.empty => 'Tell it when your period starts. It learns your rhythm from you, nobody else.',
    HerMode.noTracking => 'How you feel each day stays here, only for you.',
    HerMode.onPeriod when r.firstEver =>
      'It comes to every girl, in its own time. Tell someone you trust when you’re ready.',
    HerMode.onPeriod when r.day == 1 => 'Rest when you can. Tell it when your period ends.',
    HerMode.onPeriod => 'Your period, day ${r.day}. Tell it when it ends.',
    HerMode.between when r.strongDays => 'Day ${r.day}. In your last cycles, you felt energetic around now.',
    HerMode.between => rhythm(r),
  };

  /// What her logs have taught it so far. Never a number she didn't give it.
  static String rhythm(HerRhythm r) {
    final len = r.cycleLength;
    if (len == null) {
      return r.cycles == 0
          ? 'Log your next start and it begins to learn your rhythm.'
          : 'One more start and it knows your rhythm.';
    }
    final next = r.nextIn;
    return next == null
        ? 'From your logs, your cycles run about $len days.'
        : 'From your logs, your cycles run about $len days. The next one, in about $next ${next == 1 ? 'day' : 'days'}.';
  }

  static const started = 'My period started today';
  static const startedEarlier = 'It started earlier';
  static const ended = 'My period ended today';
  static const endedEarlier = 'It ended earlier';
  static const firstCame = 'My first period came';
  static const saving = 'Saving';
  static const undo = 'Not yet? Undo';

  static const howsToday = 'How’s today?';
  static const savedToday = 'Saved. Only you see it.';
  static String private({required bool teen}) =>
      teen ? 'Only you can see this. Not your parent, not your family.' : 'Only you can see this. Not your family.';

  static const whenStarted = 'when did it\nstart?';
  static const whenEnded = 'when did it\nend?';
  static const save = 'Save';
  static const today = 'Today';
  static const yesterday = 'Yesterday';
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static String weekday(DateTime day) => _weekdays[day.weekday - 1];
  static String dayChip(DateTime day, DateTime today) => switch (daysBetween(day, today)) {
    0 => HerCopy.today,
    1 => HerCopy.yesterday,
    _ => '${_weekdays[day.weekday - 1]} ${day.day}',
  };

  static const safeCircle = 'Safe circle';
  static const safeHeadline = 'your safe\ncircle.';
  static const safeWhy = 'Free calls, day or night. Tap one to call.';

  static const openFailed = 'Your space didn’t open. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const notSaved = 'That didn’t save. Try again in a moment.';
  static String refused(String word) => switch (word) {
    'day_out_of_range' => 'Pick a day in the last two months.',
    'too_long' => 'That’s more than 3 weeks after it started. Pick an earlier day.',
    'no_period' => 'Tell it when your period started first.',
    'her_needs_check' => 'Your space opens once you’ve confirmed with Aadhaar.',
    'consent_needed' => 'Agree to your rules first, then open your space.',
    _ => notSaved,
  };

  /// Screen readers hear the ring as words.
  static String ringLabel(HerRhythm r) {
    if (r.day == null) return 'Your lotus. Nothing logged yet.';
    final period = r.periodDays.isEmpty
        ? ''
        : r.periodDays.length == 1
        ? ' Period logged on day 1.'
        : ' Period logged on days 1 to ${r.periodDays.reduce(math.max)}.';
    return 'Day ${r.day} of your cycle.$period';
  }
}

/// A helpline in her safe circle.
@immutable
class Helpline {
  const Helpline(this.number, this.name, this.why);
  final String number;
  final String name;
  final String why;

  static const childline = Helpline('1098', 'Childline', 'If anyone hurts or scares you.');
  static const women = Helpline('181', 'Women helpline', 'Violence, harassment, or you need help now.');
  static const emergency = Helpline('112', 'Emergency', 'Police, ambulance, fire.');
  static const teleManas = Helpline('14416', 'Tele-MANAS', 'Someone to talk to when it’s too much.');

  /// Teens see Childline first (the plan: "1098 first" under 18).
  static List<Helpline> circle({required bool teen}) =>
      teen ? const [childline, women, emergency, teleManas] : const [women, emergency, teleManas];
}

/// What the server said to a change.
sealed class HerWrite {
  const HerWrite();
}

class HerOk extends HerWrite {
  const HerOk(this.reply);
  final Map<Object?, Object?> reply;
}

/// Refused: [word] is the server's error word (day_out_of_range, too_long, no_period, …).
class HerRefused extends HerWrite {
  const HerRefused(this.word);
  final String word;
}

class HerOffline extends HerWrite {
  const HerOffline();
}

/// Talks to the server about her space. Screens ask; tests swap in their own.
abstract class HerService {
  /// Null when it couldn't be read; a [HerRefused] word through [refusal] when the server said no.
  Future<HerSpaceData?> load({DateTime? since});

  /// The server's word when [load] was refused (her_needs_check, consent_needed), else null.
  String? get refusal;

  Future<HerWrite> started(DateTime day);
  Future<HerWrite> ended(DateTime day);
  Future<HerWrite> undo(DateTime start);
  Future<HerWrite> logDay(DateTime day, Set<Feeling> feelings);
}

class SupabaseHerService implements HerService {
  SupabaseHerService(this.client, {this.timeout = const Duration(seconds: 15), DateTime Function()? now})
    : now = now ?? DateTime.now;
  final SupabaseClient client;
  final Duration timeout;
  final DateTime Function() now;

  @override
  String? refusal;

  @override
  Future<HerSpaceData?> load({DateTime? since}) async {
    refusal = null;
    try {
      final r = await client
          .rpc<dynamic>('my_her_space', params: {'since': since == null ? null : dayWord(since)})
          .timeout(timeout);
      return HerSpaceData.fromReply(r, fallbackToday: herToday(now()));
    } on PostgrestException catch (e) {
      refusal = e.message;
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<HerWrite> started(DateTime day) => _call('her_period_started', {'day': dayWord(day)});

  @override
  Future<HerWrite> ended(DateTime day) => _call('her_period_ended', {'day': dayWord(day)});

  @override
  Future<HerWrite> undo(DateTime start) => _call('her_period_undo', {'started_on': dayWord(start)});

  @override
  Future<HerWrite> logDay(DateTime day, Set<Feeling> feelings) => _call('her_log_day', {
    'day': dayWord(day),
    'feelings': [
      for (final f in Feeling.values)
        if (feelings.contains(f)) f.server,
    ],
  });

  Future<HerWrite> _call(String fn, Map<String, dynamic> params) async {
    try {
      final r = await client.rpc<dynamic>(fn, params: params).timeout(timeout);
      return r is Map ? HerOk(r) : const HerOffline();
    } on PostgrestException catch (e) {
      return HerRefused(e.message);
    } catch (_) {
      return const HerOffline();
    }
  }
}

final herServiceProvider = Provider<HerService>((ref) => SupabaseHerService(ref.read(supabaseProvider)));

/// The clock her space reads (tests set their own day).
final herClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
