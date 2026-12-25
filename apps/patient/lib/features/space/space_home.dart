import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../her/her.dart' show daysBetween, dayWord, herToday, parseDay;
import 'space.dart';

/// His space (and your space), wave F part 2 (docs/product/specs/mind-and-his-space.md: HM), from the blueprint: sleep,
/// stress and moving without weight targets or calories, a plan to quit tobacco with the national quit line, a door to
/// ApneDoctors Mind that doesn't feel like one, and yours only yours. Private: never in the family view, never for ads.

enum SleepWord {
  rested('rested', 'Rested'),
  okay('okay', 'Okay'),
  rough('rough', 'Rough night');

  const SleepWord(this.server, this.label);
  final String server;
  final String label;
  static SleepWord? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

enum StressWord {
  calm('calm', 'Calm'),
  some('some', 'Some'),
  aLot('a_lot', 'A lot');

  const StressWord(this.server, this.label);
  final String server;
  final String label;
  static StressWord? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

enum MovedWord {
  walked('walked', 'Walked'),
  workout('workout', 'Workout'),
  sport('sport', 'Sport'),
  yoga('yoga', 'Yoga'),
  rest('rest', 'Rest day');

  const MovedWord(this.server, this.label);
  final String server;
  final String label;
  static MovedWord? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

enum QuitUse {
  cigarettes('cigarettes', 'Cigarettes'),
  bidi('bidi', 'Bidi'),
  chewing('chewing', 'Gutkha or khaini'),
  vape('vape', 'Vape'),
  hookah('hookah', 'Hookah');

  const QuitUse(this.server, this.label);
  final String server;
  final String label;
  static QuitUse? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

@immutable
class SpaceDay {
  const SpaceDay({required this.day, this.sleep, this.stress, this.moved});
  final DateTime day;
  final SleepWord? sleep;
  final StressWord? stress;
  final MovedWord? moved;
}

@immutable
class QuitPlan {
  const QuitPlan({required this.uses, required this.quitOn});
  final Set<QuitUse> uses;
  final DateTime quitOn;
}

/// HM-05: where he is with his quit day: days since it (0 = today), or days until it. Never a "streak lost".
({int? since, int? until}) quitStatus(QuitPlan p, DateTime today) {
  final d = daysBetween(p.quitOn, today);
  return d >= 0 ? (since: d, until: null) : (since: null, until: -d);
}

@immutable
class SpaceHome {
  const SpaceHome({
    required this.today,
    this.kind,
    this.topics = const {},
    this.teen = false,
    this.days = const {},
    this.quit,
  });
  final DateTime today;
  final SpaceKind? kind;
  final Set<SpaceTopic> topics;
  final bool teen;
  final Map<DateTime, SpaceDay> days;
  final QuitPlan? quit;

  SpaceDay? get todays => days[today];

  /// His last seven days, oldest first.
  List<SpaceDay?> get week => [for (var i = 6; i >= 0; i--) days[today.subtract(Duration(days: i))]];

  static SpaceHome? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    SpaceKind? kind;
    for (final k in SpaceKind.values) {
      if (k.server == r['kind']) kind = k;
    }
    final q = r['quit'];
    final quitOn = q is Map ? parseDay(q['quit_on']) : null;
    return SpaceHome(
      today: parseDay(r['today']) ?? fallbackToday,
      kind: kind,
      topics: {
        for (final t in (r['topics'] is List ? r['topics'] as List : const []))
          ...SpaceTopic.values.where((x) => x.server == t),
      },
      teen: r['teen'] == true,
      days: {
        for (final d in (r['days'] is List ? r['days'] as List : const []))
          if (d is Map && parseDay(d['day']) != null)
            parseDay(d['day'])!: SpaceDay(
              day: parseDay(d['day'])!,
              sleep: SleepWord.of(d['sleep']),
              stress: StressWord.of(d['stress']),
              moved: MovedWord.of(d['moved']),
            ),
      },
      quit: quitOn == null || q is! Map
          ? null
          : QuitPlan(
              quitOn: quitOn,
              uses: {for (final u in (q['uses'] is List ? q['uses'] as List : const [])) ?QuitUse.of(u)},
            ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class SpaceHomeCopy {
  static String label(SpaceKind k) => k == SpaceKind.his ? 'HIS SPACE' : 'YOUR SPACE';
  static const couldNotLoad = 'Your space couldn’t load. Check your connection, then try again.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const saved = 'Saved. Only you see it.';

  // Today's tile
  static const tileLine = 'Your day, your pace.';

  // HM-01 home
  static const title = 'your day,\nyour pace.';
  static const why = 'Private. Never in your family view, never for ads. Only you see it.';
  static const weekLabel = 'THIS WEEK';
  static const todayLabel = 'TODAY';
  static const sleep = 'Sleep';
  static const stress = 'Stress';
  static const moved = 'Moved';
  static const weekKey = 'Full dot: rested, calm, moved. Half: in between. Ring: not said.';
  static String weekSemantics(String what, List<String?> w) =>
      '$what this week: ${w.map((x) => x ?? 'not said').join(', ')}';
  static const headFull = 'Head full? One slow minute, or talk it out. Free, any hour.';
  static const slowMinute = 'One slow minute';
  static const talk = 'Talk it out';
  static const moreLabel = 'MORE FOR YOU';
  static const quitTile = 'Quit tobacco';
  static const quitTileLine = 'Your quit day, and the free quit line';
  static String quitTileDays(({int? since, int? until}) s) => s.since != null
      ? (s.since == 0 ? 'Your quit day is today' : '${s.since} ${s.since == 1 ? 'day' : 'days'} since your quit day')
      : 'Your quit day is in ${s.until} ${s.until == 1 ? 'day' : 'days'}';
  static const mindTile = 'Your mind';
  static const mindTileLine = 'How are you, really? One tap';
  static const doctorTile = 'Find a doctor';
  static const doctorTileLine = 'Verified doctors near you, no stars';
  static const womenTile = 'Women’s health doctors';
  static const womenTileLine = 'Periods, pregnancy and more';
  static const privateLabel = 'YOURS, ONLY YOURS';
  static const promises = [
    'Never used for ads. Never sold.',
    'Not part of your family view, ever.',
    'The assistant can’t read your space.',
  ];
  static const clear = 'Clear my space';
  static const clearTitle = 'clear your\nspace?';
  static const clearWhy = 'Your days and your quit plan go for good. Your space stays.';
  static const clearYes = 'Clear it';
  static const notNow = 'Not now';
  static const cleared = 'Cleared. Your space is fresh.';
  static const safe = 'Tele-MANAS 14416 · Emergency 112';

  // HM-04 quit
  static const quitTitle = 'quitting,\nyour way.';
  static const quitWhy = 'Pick what you use and your quit day. Today works. So does a day this month.';
  static const usesLabel = 'WHAT YOU USE';
  static const dayLabel = 'YOUR QUIT DAY';
  static const quitDayAsk = 'Your quit day';
  static const quitSave = 'Set my quit day';
  static const quitLine = 'National Tobacco Quit Line · 1800-11-2356';
  static const quitLineWhy = 'Free counselling from the Government of India.';
  static const quitLineNumber = '18001122356';
  static const craving = 'Craving? Ride it out with one slow minute.';
  static const hadOne = 'Had one?';
  static const hadOneTitle = 'start again\nfrom today?';
  static const hadOneWhy = 'It happens. Your quit day moves to today, and nothing is counted against you.';
  static const hadOneYes = 'Start again today';
  static const startedAgain = 'Your quit day is today. You’ve got this.';
  static const changePlan = 'Change my plan';
  static String daysSince(int n) => n == 0 ? 'today' : (n == 1 ? '1 day' : '$n days');
  static String sinceLine(int n) => n == 0 ? 'Today is your quit day.' : 'since your quit day.';
  static String untilLine(int n) => 'Your quit day is in ${n == 1 ? '1 day' : '$n days'}.';
}

// ---------------------------------------------------------------------------------------------------------------------
// the server

abstract class SpaceHomeService {
  /// Null when it couldn't be read.
  Future<SpaceHome?> home();

  /// Null when saved; otherwise the refusal's word.
  Future<String?> logDay(DateTime day, {SleepWord? sleep, StressWord? stress, MovedWord? moved});
  Future<String?> setQuit(Set<QuitUse> uses, DateTime quitOn);
  Future<String?> quitAgain();
  Future<String?> clear();
}

class SupabaseSpaceHomeService implements SpaceHomeService {
  SupabaseSpaceHomeService(this.client, {DateTime Function()? now}) : now = now ?? DateTime.now;
  final SupabaseClient client;
  final DateTime Function() now;
  static const _limit = Duration(seconds: 12);

  @override
  Future<SpaceHome?> home() async {
    try {
      return SpaceHome.fromReply(
        await client.rpc<dynamic>('my_space_home').timeout(_limit),
        fallbackToday: herToday(now()),
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> _write(String fn, Map<String, Object?> params) async {
    try {
      await client.rpc<dynamic>(fn, params: params).timeout(_limit);
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<String?> logDay(DateTime day, {SleepWord? sleep, StressWord? stress, MovedWord? moved}) => _write(
    'space_log_day',
    {'day': dayWord(day), 'sleep': sleep?.server, 'stress': stress?.server, 'moved': moved?.server},
  );

  @override
  Future<String?> setQuit(Set<QuitUse> uses, DateTime quitOn) => _write('quit_set', {
    'uses': [
      for (final u in QuitUse.values)
        if (uses.contains(u)) u.server,
    ],
    'quit_on': dayWord(quitOn),
  });

  @override
  Future<String?> quitAgain() => _write('quit_again', const {});

  @override
  Future<String?> clear() => _write('space_clear', const {});
}

final spaceHomeServiceProvider = Provider<SpaceHomeService>(
  (ref) => SupabaseSpaceHomeService(ref.read(supabaseProvider)),
);
