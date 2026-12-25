import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../her/her.dart' show daysBetween, herToday, parseDay;

/// ApneDoctors Mind (wave F, part 2; docs/product/specs/mind-and-his-space.md: MN), from the canvas rows MN0–MN3 and the
/// blueprint: a check-in in one tap a day (how you are and what it's about, never your words), your week, one slow
/// minute, a journal that never leaves this phone (screened for crisis words on the phone itself), and a person to talk
/// to. No scores, no streaks, no diagnosis, ever. Crisis help and booking a real professional are always free.

enum Mood {
  great('great', 'Great'),
  good('good', 'Good'),
  okay('okay', 'Okay'),
  low('low', 'Low'),
  reallyLow('really_low', 'Really low');

  const Mood(this.server, this.label);
  final String server;
  final String label;
  static Mood? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
  bool get heavy => this == low || this == reallyLow;
}

enum About {
  work('work', 'Work'),
  studies('studies', 'Studies'),
  family('family', 'Family'),
  friends('friends', 'Friends'),
  love('love', 'Love'),
  money('money', 'Money'),
  health('health', 'Health'),
  sleep('sleep', 'Sleep');

  const About(this.server, this.label);
  final String server;
  final String label;
  static About? of(Object? w) => values.where((x) => x.server == w).firstOrNull;

  /// At most four at once (the server says so too).
  static const most = 4;
}

@immutable
class MindCheckin {
  const MindCheckin({required this.day, required this.mood, this.about = const {}});
  final DateTime day;
  final Mood mood;
  final Set<About> about;
}

@immutable
class MindView {
  const MindView({required this.today, this.teen = false, this.checkins = const {}});
  final DateTime today;
  final bool teen;
  final Map<DateTime, MindCheckin> checkins;

  MindCheckin? get todays => checkins[today];

  /// Her last seven days, oldest first (null: no check-in that day).
  List<Mood?> get week => [for (var i = 6; i >= 0; i--) checkins[today.subtract(Duration(days: i))]?.mood];

  /// MN-03: how many of her last seven days she said were low or really low. Only her own taps, never a score.
  int get heavyDays => week.where((m) => m?.heavy ?? false).length;

  static MindView? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    final list = r['checkins'] is List ? r['checkins'] as List : const [];
    return MindView(
      today: parseDay(r['today']) ?? fallbackToday,
      teen: r['teen'] == true,
      checkins: {
        for (final c in list)
          if (c is Map && parseDay(c['day']) != null && Mood.of(c['mood']) != null)
            parseDay(c['day'])!: MindCheckin(
              day: parseDay(c['day'])!,
              mood: Mood.of(c['mood'])!,
              about: {
                for (final a in (c['about'] is List ? c['about'] as List : const []))
                  if (About.of(a) != null) About.of(a)!,
              },
            ),
      },
    );
  }
}

/// A journal entry: her words, kept on this phone only.
@immutable
class JournalEntry {
  const JournalEntry({required this.at, required this.text});
  final DateTime at;
  final String text;

  Map<String, Object?> toJson() => {'at': at.toUtc().toIso8601String(), 'text': text};

  static JournalEntry? fromJson(Object? j) {
    if (j is! Map || j['text'] is! String) return null;
    final at = DateTime.tryParse('${j['at']}');
    return at == null ? null : JournalEntry(at: at.toUtc(), text: j['text'] as String);
  }

  static const maxLength = 1000;

  /// The phone keeps the newest this many.
  static const keep = 100;
}

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class MindCopy {
  static const label = 'APNE MIND';
  static const couldNotLoad = 'This couldn’t load. Check your connection, then try again.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const saved = 'Saved. Only you see it.';

  // MN-00 the tile on Today
  static const tileTitle = 'Your mind';
  static const tileLine = 'How are you, really? One tap.';

  // MN-01 home
  static const title = 'how are you,\nreally?';
  static const why = 'One tap a day. Only you see it. No scores, nothing to keep up.';
  static const today = 'TODAY';
  static const aboutLabel = 'WHAT’S IT ABOUT?';
  static const aboutWhy = 'Pick up to four, or none.';
  static const weekLabel = 'YOUR WEEK';
  static String weekSemantics(List<Mood?> w) =>
      'Your week: ${w.map((m) => m?.label.toLowerCase() ?? 'no check-in').join(', ')}';
  static const reply = {
    Mood.great: 'Love that. Saved, only for you.',
    Mood.good: 'Good to hear. Saved, only for you.',
    Mood.okay: 'Okay is okay. Saved, only for you.',
    Mood.low: 'Thank you for saying it. A slow minute can help, or talking it out.',
    Mood.reallyLow: 'You don’t have to carry this alone. Someone can listen right now, free, any hour.',
  };
  static String heavyWeek(int n) =>
      '$n heavy days this week, by your own check-ins. Talking to someone helps, and it’s free.';
  static const moreLabel = 'FOR YOUR MIND';
  static const breatheTile = 'One slow minute';
  static const breatheTileLine = 'Breathe with the a. Nothing to log';
  static const journalTile = 'Your journal';
  static const journalTileLine = 'Only on this phone. Not even we can read it';
  static const talkTile = 'Talk to someone';
  static const talkTileLine = 'Free, any hour, real people';
  static const seeTile = 'See someone for your mind';
  static const seeTileLine = 'Psychologists and psychiatrists near you';
  static const comingLabel = 'COMING NEXT';
  static const coming = [
    ('Talk to a therapist', 'Verified psychologists, by video'),
    ('Sleep', 'Your nights, gently, from your watch'),
    ('Calm sessions', 'Guided breathing and rest'),
  ];
  static const promise =
      'Our promise: crisis help, and booking a real professional, will always be free. No diagnosis by an app or an AI. '
      'Ever. Your words stay yours.';
  static const forget = 'Forget my check-ins';
  static const forgetTitle = 'forget your\ncheck-ins?';
  static const forgetWhy = 'Every check-in goes for good. Your journal stays on this phone until you clear it.';
  static const forgetYes = 'Forget them';
  static const notNow = 'Not now';
  static const forgotten = 'Forgotten.';

  // MN-04 one slow minute
  static const breatheTitle = 'one slow\nminute.';
  static const breatheWhy = 'Breathe with the a. In for 4, hold for 2, out for 6. Nothing to log, nothing to score.';
  static const breatheIn = 'Breathe in';
  static const breatheHold = 'Hold';
  static const breatheOut = 'Breathe out';
  static const breatheSteps = 'In 4 · Hold 2 · Out 6';
  static const done = 'I’m done';
  static const breatheDone = 'That was a minute, just for you.';
  static const breatheOver = 'done.';

  // MN-05 journal
  static const journalTitle = 'your\njournal.';
  static const journalWhy = 'Only on this phone. Not on our server, not for the assistant, not for anyone.';
  static const journalField = 'What’s on your mind?';
  static const journalSave = 'Keep it';
  static const journalKept = 'Kept on this phone.';
  static const journalEmpty = 'Nothing yet. Write as much or as little as you like.';
  static const journalLabel = 'WRITTEN BEFORE';
  static const journalDelete = 'Delete';
  static const journalClear = 'Clear my journal';
  static const journalClearTitle = 'clear your\njournal?';
  static const journalClearWhy = 'Everything you wrote goes from this phone, for good.';
  static const journalClearYes = 'Clear it';
  static const journalLost = 'If you sign out or lose this phone, your journal goes with it.';

  // MN-06 talk to someone
  static const talkTitle = 'talk to\nsomeone.';
  static const talkWhy = 'Real people who listen. Free, and nobody else is told.';
  static const teleManas = 'Tele-MANAS · 14416';
  static const teleManasLine = 'Free, any hour, in your language. From the Government of India.';
  static const childline = 'Childline · 1098';
  static const childlineLine = 'If anyone hurts or scares you, or you need help. Free, any hour.';
  static const emergency = 'Emergency · 112';
  static const emergencyLine = 'If you or someone is in danger right now.';
  static const see = 'See a psychologist or psychiatrist';
  static const seeLine = 'Book through ApneDoctors, like any doctor.';
  static const therapistSoon = 'Talking to a verified therapist by video comes next.';
}

// ---------------------------------------------------------------------------------------------------------------------
// the server

abstract class MindService {
  /// Null when it couldn't be read.
  Future<MindView?> view();

  /// Null when saved; otherwise the refusal's word.
  Future<String?> checkIn(Mood mood, Set<About> about);
  Future<String?> forget();
}

class SupabaseMindService implements MindService {
  SupabaseMindService(this.client, {DateTime Function()? now}) : now = now ?? DateTime.now;
  final SupabaseClient client;
  final DateTime Function() now;
  static const _limit = Duration(seconds: 12);

  @override
  Future<MindView?> view() async {
    try {
      return MindView.fromReply(await client.rpc<dynamic>('my_mind').timeout(_limit), fallbackToday: herToday(now()));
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
  Future<String?> checkIn(Mood mood, Set<About> about) => _write('mind_check_in', {
    'mood': mood.server,
    'about': [
      for (final a in About.values)
        if (about.contains(a)) a.server,
    ],
  });

  @override
  Future<String?> forget() => _write('mind_forget', const {});
}

final mindServiceProvider = Provider<MindService>((ref) => SupabaseMindService(ref.read(supabaseProvider)));

// ---------------------------------------------------------------------------------------------------------------------
// the journal, on this phone only

abstract class JournalStore {
  /// Newest first.
  Future<List<JournalEntry>> read();
  Future<void> write(List<JournalEntry> entries);
  Future<void> clear();
}

/// The Keychain / Android Keystore: encrypted on the phone, and not carried into a cloud backup in a readable form.
class SecureJournalStore implements JournalStore {
  SecureJournalStore([this._storage = const FlutterSecureStorage()]);
  final FlutterSecureStorage _storage;
  static const key = 'apnedoctors.journal';

  @override
  Future<List<JournalEntry>> read() async {
    try {
      final raw = jsonDecode(await _storage.read(key: key) ?? '[]');
      return [for (final j in raw is List ? raw : const []) ?JournalEntry.fromJson(j)];
    } catch (_) {
      return const []; // a locked or reset keystore: an empty journal, never a crash
    }
  }

  @override
  Future<void> write(List<JournalEntry> entries) async {
    try {
      await _storage.write(key: key, value: jsonEncode([for (final e in entries.take(JournalEntry.keep)) e.toJson()]));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }
}

class MemoryJournalStore implements JournalStore {
  MemoryJournalStore([List<JournalEntry>? entries]) : entries = [...?entries];
  List<JournalEntry> entries;

  @override
  Future<List<JournalEntry>> read() async => [...entries];

  @override
  Future<void> write(List<JournalEntry> e) async => entries = e.take(JournalEntry.keep).toList();

  @override
  Future<void> clear() async => entries = [];
}

final journalStoreProvider = Provider<JournalStore>((ref) => MemoryJournalStore());

/// How long ago, in plain words: "Today, 9:40 pm", "Yesterday", "3 days ago", "12 Nov".
String journalWhen(DateTime at, DateTime now) {
  final ist = at.toUtc().add(const Duration(hours: 5, minutes: 30));
  final days = daysBetween(herToday(at), herToday(now));
  String time() {
    final h = ist.hour % 12 == 0 ? 12 : ist.hour % 12;
    return '$h:${ist.minute.toString().padLeft(2, '0')} ${ist.hour < 12 ? 'am' : 'pm'}';
  }

  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return switch (days) {
    0 => 'Today, ${time()}',
    1 => 'Yesterday, ${time()}',
    < 7 => '$days days ago',
    _ => '${ist.day} ${months[ist.month - 1]}',
  };
}
