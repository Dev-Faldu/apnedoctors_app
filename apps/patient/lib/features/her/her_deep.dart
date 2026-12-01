import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../space/space.dart' show HerStage;
import 'her.dart';

/// Her space, in depth (wave F; docs/product/specs/her-space-deep.md: HD), from the canvas boards H3–H15: her day, her
/// first period, telling someone, worth a doctor's look, where she is, trying, pregnant, after the birth, a loss, her
/// changes, and "yours, only yours". Everything it says comes from what she logged or what her doctor gave her. It never
/// diagnoses, names a condition or suggests a medicine. Lines marked [gynaeReview] wait for a gynaecologist's yes
/// before release (memory: "a gynaecologist to approve her space's medical lists").

const gynaeReview = 'Needs a gynaecologist’s review before release';

/// The deeper screens of her space, each at `/her-space/<path>`.
enum HerPart {
  log('log'),
  first('first-period'),
  tell('tell'),
  tellLoss('tell-for-me'),
  doctor('worth-a-look'),
  where('where'),
  trying('trying'),
  pregnant('pregnant'),
  after('after-birth'),
  loss('gentle'),
  change('changes'),
  private('private');

  const HerPart(this.path);
  final String path;
  static HerPart? of(String? p) => values.where((x) => x.path == p).firstOrNull;

  /// For 18 and over only (the server refuses the rest too).
  bool get adult => switch (this) {
    trying || pregnant || after || loss || change || tellLoss => true,
    _ => false,
  };
}

/// HD-13: the tiles under her home, in order, by where she is. Nothing about trying, pregnancy or her changes for a
/// teen; no "log today" while nothing is tracked.
List<HerPart> herTiles(HerStage? stage, {required bool teen}) {
  final tracking = stage != HerStage.pregnant && stage != HerStage.afterBirth && stage != HerStage.justCare;
  final special = switch (stage) {
    HerStage.firstPeriodWaiting => HerPart.first,
    HerStage.trying when !teen => HerPart.trying,
    HerStage.pregnant when !teen => HerPart.pregnant,
    HerStage.afterBirth when !teen => HerPart.after,
    HerStage.changing when !teen => HerPart.change,
    _ => null,
  };
  return [
    ?special,
    if (tracking) HerPart.log,
    if (teen && special != HerPart.first) HerPart.first,
    if (teen) HerPart.tell,
    HerPart.doctor,
    HerPart.where,
    HerPart.private,
  ];
}

// ---------------------------------------------------------------------------------------------------------------------
// what she can say

enum HerFlow {
  spotting('spotting', 'Spotting'),
  light('light', 'Light'),
  medium('medium', 'Medium'),
  heavy('heavy', 'Heavy');

  const HerFlow(this.server, this.label);
  final String server;
  final String label;
  static HerFlow? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

enum Pain {
  none('none', 'None'),
  little('little', 'A little'),
  strong('strong', 'Strong'),
  stopsDay('stops_day', 'Stops my day');

  const Pain(this.server, this.label);
  final String server;
  final String label;
  static Pain? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

enum Product {
  pad('pad', 'Pad'),
  cup('cup', 'Cup'),
  tampon('tampon', 'Tampon'),
  underwear('underwear', 'Period underwear');

  const Product(this.server, this.label);
  final String server;
  final String label;
  static Product? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

enum TestResult {
  negative('negative', 'Negative'),
  positive('positive', 'Positive');

  const TestResult(this.server, this.label);
  final String server;
  final String label;
  static TestResult? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

/// Her changes (perimenopause and menopause), as she feels them: 0 none, 1 a little, 2 a lot.
enum Change {
  hotFlushes('hot_flushes', 'Hot flushes'),
  sleepTrouble('sleep_trouble', 'Sleep trouble'),
  moodDips('mood_dips', 'Mood dips'),
  jointAches('joint_aches', 'Joint aches');

  const Change(this.server, this.label);
  final String server;
  final String label;
  static const levels = ['None', 'A little', 'A lot'];
}

enum AfterMood {
  okay('okay', 'Mostly okay'),
  upDown('up_down', 'Up and down'),
  low('low', 'Low a lot'),
  notMyself('not_myself', 'Not myself');

  const AfterMood(this.server, this.label);
  final String server;
  final String label;
  static AfterMood? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
  bool get needsCare => this == low || this == notMyself;
}

@immutable
class HerLog {
  const HerLog({
    required this.day,
    this.flow,
    this.pain,
    this.product,
    this.cupAt,
    this.test,
    this.change = const {},
    this.afterMood,
  });
  final DateTime day;
  final HerFlow? flow;
  final Pain? pain;
  final Product? product;
  final DateTime? cupAt;
  final TestResult? test;
  final Map<Change, int> change;
  final AfterMood? afterMood;
}

@immutable
class HerLife {
  const HerLife({this.dueOn, this.bornOn, this.lossOn});
  final DateTime? dueOn;
  final DateTime? bornOn;
  final DateTime? lossOn;
}

@immutable
class HerMore {
  const HerMore({
    required this.today,
    this.stage,
    this.teen = false,
    this.logs = const {},
    this.life = const HerLife(),
  });
  final DateTime today;
  final HerStage? stage;
  final bool teen;
  final Map<DateTime, HerLog> logs;
  final HerLife life;

  HerLog? get todayLog => logs[today];

  /// A loss in the last 60 days: her space speaks gently and shows nothing about pregnancy.
  bool get gentle => life.lossOn != null && daysBetween(life.lossOn!, today) <= 60;

  static HerMore? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    HerStage? stage;
    for (final s in HerStage.values) {
      if (s.server == r['stage']) stage = s;
    }
    int? lvl(Object? x) => x is num && x >= 0 && x <= 2 ? x.toInt() : null;
    final logs = <DateTime, HerLog>{
      for (final l in (r['logs'] is List ? r['logs'] as List : const []))
        if (l is Map && parseDay(l['day']) != null)
          parseDay(l['day'])!: HerLog(
            day: parseDay(l['day'])!,
            flow: HerFlow.of(l['flow']),
            pain: Pain.of(l['pain']),
            product: Product.of(l['product']),
            cupAt: l['cup_at'] is String ? DateTime.tryParse(l['cup_at'] as String)?.toUtc() : null,
            test: TestResult.of(l['test']),
            change: {
              for (final c in Change.values)
                if (lvl(l[c.server]) != null) c: lvl(l[c.server])!,
            },
            afterMood: AfterMood.of(l['after_mood']),
          ),
    };
    final f = r['life'];
    return HerMore(
      today: parseDay(r['today']) ?? fallbackToday,
      stage: stage,
      teen: r['teen'] == true,
      logs: logs,
      life: f is Map
          ? HerLife(dueOn: parseDay(f['due_on']), bornOn: parseDay(f['born_on']), lossOn: parseDay(f['loss_on']))
          : const HerLife(),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// what it works out, honestly

/// HD-04: her likely fertile days, as days of her cycle, only from her own learned length (two cycles at least): the
/// five days before the day ovulation usually falls (about 14 days before the next period) and that day. A guess, not
/// birth control; never for a teen. [gynaeReview]
({int from, int to, int cycles})? fertileDays(HerRhythm r, {required bool teen}) {
  final l = r.cycleLength;
  if (teen || l == null) return null;
  final ovulation = l - 14;
  if (ovulation < 6) return null;
  return (from: ovulation - 5, to: ovulation, cycles: r.cycles);
}

/// HD-06: how far along she is, from the due date her doctor gave (a pregnancy is counted as 40 weeks to that date).
({int weeks, int days, int toGo})? pregnancyWeek(DateTime dueOn, DateTime today) {
  final toDue = daysBetween(today, dueOn);
  final along = 280 - toDue;
  if (along < 0 || along > 300) return null;
  return (weeks: along ~/ 7, days: along % 7, toGo: math.max(0, (toDue / 7).ceil()));
}

/// HD-07: the lengths of her last cycles, newest last, as logged (no filtering: changing cycles are what her doctor reads).
List<int> lastCycles(List<HerPeriod> periods, {int count = 5}) {
  final gaps = <int>[for (var i = 1; i < periods.length; i++) daysBetween(periods[i - 1].start, periods[i].start)];
  return gaps.length > count ? gaps.sublist(gaps.length - count) : gaps;
}

/// Her week of one change, oldest first (null: not said that day).
List<int?> weekOf(Map<DateTime, HerLog> logs, Change c, DateTime today) => [
  for (var i = 6; i >= 0; i--) logs[today.subtract(Duration(days: i))]?.change[c],
];

/// HD-02: the people she may tell, and a first draft in her words (she changes any word; she sends it, we don't).
enum TellWho {
  mumma('Mumma'),
  didi('Didi'),
  papa('Papa'),
  teacher('A teacher'),
  friend('A friend');

  const TellWho(this.label);
  final String label;
}

String tellDraft(TellWho who, {bool loss = false}) {
  final name = switch (who) {
    TellWho.teacher => 'Ma’am',
    TellWho.friend => 'Hey',
    _ => who.label,
  };
  return loss
      ? '$name, I lost my pregnancy. I don’t want to talk about it much yet, but I wanted you to know. Please be gentle with me.'
      : '$name, my periods started today. Can you help me get what I need? And can we talk tonight, just us?';
}

const tellOthers = [
  '“I need to tell you something. It’s good, don’t worry.”',
  '“I got my period. Can we buy what I need?”',
];

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class HerDeepCopy {
  static const label = 'HER SPACE';
  static const savedHere = 'Saved to your space. Nobody else sees it.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static const couldNotLoad = 'Your space couldn’t load. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const findWomen = 'Find a women’s doctor';
  static const save = 'Save';
  static const notForAgeTitle = 'this part is\nfor later.';
  static const notForAge = 'It opens when you’re 18. Everything else in your space is here for you now.';
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String longDate(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';
  static const byDay = 'A day at a time';
  static const byWeek = 'A week at a time';

  // the tiles on her home
  static const moreLabel = 'MORE FOR YOU';
  static const logTile = 'Log today';
  static const logTileLine = 'Flow, cramps, what you used';
  static const whereTile = 'Where you are now';
  static const doctorTile = 'Worth a doctor’s look';
  static const doctorTileLine = 'Signs a gynaecologist should know';
  static const tellTile = 'Tell someone';
  static const tellTileLine = 'We help you say it';
  static const privateTile = 'Yours, only yours';
  static const privateTileLine = 'What stays private, and delete it all';
  static const firstTile = 'It’s here. You’re okay.';
  static const tryingTile = 'Your likely fertile days';
  static const pregnantTile = 'Week by week';
  static const afterTile = 'You matter too';
  static const changeTile = 'Your changes, written down';
  static const lossTile = 'Gentle days';

  /// Each tile on her home: its name and one line.
  static (String, String) tile(HerPart p) => switch (p) {
    HerPart.log => (logTile, logTileLine),
    HerPart.first => ('Your first period', 'What happens, what to use, who to tell'),
    HerPart.tell || HerPart.tellLoss => (tellTile, tellTileLine),
    HerPart.doctor => (doctorTile, doctorTileLine),
    HerPart.where => (whereTile, 'Periods, trying, pregnant, after a baby, changes'),
    HerPart.trying => (tryingTile, 'A guess from your own rhythm'),
    HerPart.pregnant => (pregnantTile, 'From the date your doctor gave'),
    HerPart.after => (afterTile, 'How you’re doing, week by week'),
    HerPart.loss => (lossTile, 'Someone to talk to, any hour'),
    HerPart.change => (changeTile, 'For you and your doctor'),
    HerPart.private => (privateTile, privateTileLine),
  };

  // HD-01 log today
  static const logTitle = 'your day,\nin a few taps.';
  static const logWhy = 'Only you see this. Your doctor sees it only if you share it.';
  static const flow = 'FLOW';
  static const cramps = 'CRAMPS';
  static const using = 'USING';
  static const testLabel = 'OVULATION TEST TODAY';
  static const testNotYet = 'Not yet';
  static const saveToday = 'Save today';
  static const cupNudge = 'Cup in? This phone nudges you in 8 hours, privately (not in your quiet nights).';
  static const painStops = 'Pain that stops your day is worth telling a doctor about.';

  // HD-03 first period
  static const firstTitle = 'it’s here.\nyou’re okay.';
  static const firstWhy = 'It comes to every girl, in its own time. You haven’t done anything wrong.';
  static const whatsHappening = 'WHAT’S HAPPENING';
  static const whatsHappeningText =
      'Your body lets go of a lining it made. A little blood, for a few days, about once a month.'; // gynaeReview
  static const whatYouCanUse = 'WHAT YOU CAN USE';
  static const products = [
    // gynaeReview
    ('Pad', 'The easiest to start with. Change it every 4 to 6 hours.'),
    ('Period underwear', 'Worn like any underwear, washed and used again.'),
    ('Cup', 'Used again for years. Ask someone you trust to show you how.'),
  ];
  static const tellSomeoneYouTrust = 'Tell someone you trust';
  static const tellSomeoneLine = 'Mumma, didi, a teacher. We’ll help you say it.';
  static const whenDoctor = 'When to see a doctor';
  static const whenDoctorLine = 'The signs a doctor should know about, in plain words.';

  // HD-02 tell someone
  static const tellTitle = 'let’s tell\nsomeone.';
  static const tellWhy = 'Change any word. We don’t send anything; you do.';
  static const tellLossTitle = 'tell someone\nfor you.';
  static const otherWays = 'OTHER WAYS TO SAY IT';
  static const sendWhatsApp = 'Send on WhatsApp';
  static const sendText = 'Send as a text';
  static const draftLabel = 'Your message';

  // HD-03 worth a doctor’s look
  static const doctorTitle = 'worth a\ndoctor’s look.';
  static const doctorWhy = 'If any of these is you, a gynaecologist should know. None of them is your fault.';
  static const signs = [
    // gynaeReview: the canvas's list, kept to the person's own words
    'A pad soaks through every hour',
    'Pain stops your day',
    'No period for 3 months',
    'Bleeding between periods',
    'Something just feels off to you',
  ];
  static const urgentQ = 'Very unwell, or bleeding a lot?';
  static const call108 = 'Call 108';
  static const takeSomeone = 'You can take a grown-up you trust with you.';

  // HD-14 where you are
  static const whereTitle = 'where are you\nright now?';
  static const whereWhy = 'Each one changes what you see. Change it any time.';
  static const lines = {
    HerStage.periods: 'Track, understand, feel better',
    HerStage.firstPeriodWaiting: 'Be ready when it comes',
    HerStage.trying: 'Your likely fertile days, when you want them',
    HerStage.pregnant: 'Week by week, with your doctor',
    HerStage.afterBirth: 'Your recovery, not only theirs',
    HerStage.changing: 'Perimenopause and menopause',
    HerStage.justCare: 'Checks, doctors, safety. Nothing tracked',
  };
  static const lostPregnancy = 'I lost my pregnancy';
  static const lostConfirmTitle = 'we’re so sorry.';
  static const lostConfirmWhy = 'We’ll put away everything about pregnancy, so nothing here reminds you.';
  static const lostConfirm = 'Put it away';
  static const notNow = 'Not now';

  // HD-05 trying
  static const tryingTitle = 'your likely\nfertile days.';
  static String tryingDays(int from, int to) => 'Days $from to $to of your cycle';
  static String tryingRange(int cycles) =>
      'A guess from your last ${cycles == 1 ? 'cycle' : '$cycles cycles'}, not a promise. It isn’t birth control.';
  static String todayIs(int day) => 'Today is day $day.';
  static const tryingNeedsMore = 'Log your periods for two cycles, and it can make a guess from your own rhythm.';
  static const tryingDoctor = 'Talk to a gynaecologist whenever you’re ready. Trying is a good thing to share.';

  // HD-06 pregnant
  static const pregnantTitle = 'week by week,\nwith your doctor.';
  static const dueAsk = 'The due date your doctor gave you';
  static const dueWhy = 'Only from your doctor. You can change it any time.';
  static String weeks(int w, int d) => d == 0 ? '$w weeks' : '$w weeks, $d days';
  static String toGo(int w) => w == 0 ? 'Any day now' : (w == 1 ? '1 week to go' : '$w weeks to go');
  static const pmsma = // gynaeReview
      'On the 9th of every month, government health centres give a free check-up from about the fourth month, '
      'under PMSMA (Pradhan Mantri Surakshit Matritva Abhiyan).';
  static const changeDate = 'Change the date';
  static String dueOn(DateTime d) => 'Due ${longDate(d)}, the date your doctor gave.';
  static const pmsmaTitle = 'Free check-up on the 9th';
  static const yourVisits = 'Your visits are with your doctor. Ask them what each one is for.';

  // HD-09 after the birth
  static const afterTitle = 'you matter\ntoo.';
  static const bornAsk = 'The day your baby arrived';
  static String sinceBaby(int d) => 'Day ${d + 1} since your baby arrived. This part is just about you.';
  static const weekLabel = 'THIS WEEK, MOSTLY';
  static const moodOkay = 'Thank you for telling yourself. Keep coming back each week.';
  static const moodUpDown = 'Many people feel up and down now. You can tell your doctor how this week went.';
  static const moodCare = 'Thank you for saying it. You don’t have to carry this alone. Someone can listen right now.';
  static const crisis = 'Feeling you might harm yourself or your baby? Help is there, any hour.';
  static const callTeleManas = 'Call 14416';
  static const call112 = 'Call 112';
  static const checkUp = 'Your check-up after the birth';
  static const checkUpLine = 'Book it with a women’s doctor near you.';

  // HD-10 loss
  static const lossTitle = 'we’re so\nsorry.';
  static const lossWhy =
      'We’ve put away everything about pregnancy. Nothing here will remind you. Take all the time you need.';
  static const talkNow = 'Talk to someone now';
  static const talkNowLine = 'A trained listener, free, any hour. Tele-MANAS 14416.';
  static const tellForMe = 'Tell someone for me';
  static const tellForMeLine = 'One message, so you don’t have to repeat it.';
  static const yourDoctor = 'Your doctor';
  static const yourDoctorLine = 'For your body, the next few weeks.';

  // HD-07 changes
  static const changeTitle = 'your changes,\nwritten down.';
  static const changeWhy = 'Every woman’s change is different. Your doctor reads the pattern.';
  static const todayLabel = 'TODAY';
  static const weekDotsLabel = 'THIS WEEK';
  static const cyclesLabel = 'YOUR LAST CYCLES';
  static const noCycles = 'Log your periods and their lengths show here.';
  static String cycleDays(int n) => '$n days';
  static String weekSemantics(String label, List<int?> week) =>
      '$label this week: ${week.map((x) => x == null ? 'not said' : Change.levels[x].toLowerCase()).join(', ')}';
  static const shareDoctor = 'Share with your doctor';
  static String shareText(List<int> cycles, Map<Change, List<int?>> week) => [
    'My changes this week (from ApneDoctors):',
    for (final e in week.entries)
      '${e.key.label}: ${e.value.map((x) => x == null ? '·' : '$x').join(' ')} (0 none, 1 a little, 2 a lot)',
    if (cycles.isNotEmpty) 'My last cycles: ${cycles.map((c) => '$c days').join(', ')}',
  ].join('\n');

  // HD-12 yours only yours
  static const privateTitle = 'yours.\nonly yours.';
  static const privateWhy = 'This is how a reminder from her space looks on your lock screen:';
  static const lockPreview = 'A note for you.';
  static const lockApp = 'ApneDoctors · now';
  static const promises = [
    'Never used for ads. Never sold.',
    'Not part of your family view, ever.',
    'The assistant can’t read your space.',
    'Under 18, your parent can’t see it either.',
  ];
  static const deleteAll = 'Delete all my cycle data';
  static const deleteTitle = 'delete it all?';
  static const deleteWhy = 'Your periods, your days, your logs and your dates go for good. Your space stays.';
  static const deleteYes = 'Delete it all';
  static const deleted = 'Deleted. Your space is fresh.';
  static const lockLater = 'Locking your space with your face or fingerprint comes next.';
}

// ---------------------------------------------------------------------------------------------------------------------
// the service

abstract class HerDeepService {
  /// Null when it couldn't be read.
  Future<HerMore?> more();

  /// Null when saved; otherwise the refusal's word.
  Future<String?> logBody(DateTime day, {HerFlow? flow, Pain? pain, Product? product, TestResult? test});
  Future<String?> logChange(DateTime day, Map<Change, int> levels);
  Future<String?> afterMood(AfterMood mood);
  Future<String?> setLife({DateTime? dueOn, DateTime? bornOn});
  Future<String?> lostPregnancy();
  Future<String?> clearAll();
  Future<String?> setStage(HerStage stage);
}

class SupabaseHerDeepService implements HerDeepService {
  SupabaseHerDeepService(this.client, {DateTime Function()? now}) : now = now ?? DateTime.now;
  final SupabaseClient client;
  final DateTime Function() now;
  static const _limit = Duration(seconds: 12);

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
  Future<HerMore?> more() async {
    try {
      return HerMore.fromReply(
        await client.rpc<dynamic>('my_her_more').timeout(_limit),
        fallbackToday: herToday(now()),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> logBody(DateTime day, {HerFlow? flow, Pain? pain, Product? product, TestResult? test}) => _write(
    'her_log_body',
    {'day': dayWord(day), 'flow': flow?.server, 'pain': pain?.server, 'product': product?.server, 'test': test?.server},
  );

  @override
  Future<String?> logChange(DateTime day, Map<Change, int> levels) =>
      _write('her_log_change', {'day': dayWord(day), for (final c in Change.values) c.server: levels[c]});

  @override
  Future<String?> afterMood(AfterMood mood) => _write('her_after_mood', {'mood': mood.server});

  @override
  Future<String?> setLife({DateTime? dueOn, DateTime? bornOn}) => _write('her_set_life', {
    'due_on': dueOn == null ? null : dayWord(dueOn),
    'born_on': bornOn == null ? null : dayWord(bornOn),
  });

  @override
  Future<String?> lostPregnancy() => _write('her_lost_pregnancy', const {});

  @override
  Future<String?> clearAll() => _write('her_clear_all', const {});

  @override
  Future<String?> setStage(HerStage stage) =>
      _write('set_my_space', {'kind': 'her', 'stage': stage.server, 'topics': const <String>[]});
}

final herDeepServiceProvider = Provider<HerDeepService>((ref) => SupabaseHerDeepService(ref.read(supabaseProvider)));
