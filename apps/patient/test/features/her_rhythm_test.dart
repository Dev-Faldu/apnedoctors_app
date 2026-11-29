import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/space/space.dart' show HerStage;
import 'package:flutter_test/flutter_test.dart';

/// HS1 her space: her rhythm, learned only from her own logs (docs/product/specs/her-space.md).
void main() {
  final today = dayOf(2026, 11, 29);
  DateTime ago(int days) => today.subtract(Duration(days: days));
  HerRhythm rhythm({
    List<HerPeriod> periods = const [],
    Map<DateTime, Set<Feeling>> days = const {},
    HerStage? stage,
  }) => HerRhythm.of(HerSpaceData(today: today, stage: stage, periods: periods, days: days));

  group('HS-20 nothing logged', () {
    test('tracking with nothing logged is the empty lotus, 28 petals as a drawing only', () {
      final r = rhythm(stage: HerStage.periods);
      expect((r.mode, r.day, r.cycleLength, r.nextIn, r.petals), (HerMode.empty, null, null, null, 28));
      expect(HerCopy.headline(r), 'your lotus.');
      expect(HerCopy.lede(r), contains('from you, nobody else'));
    });

    test('no stage chosen (Not now on the welcome) tracks periods too', () {
      expect(rhythm().mode, HerMode.empty);
    });
  });

  group('HS-21 on her period', () {
    test('day 1 says be gentle', () {
      final r = rhythm(periods: [HerPeriod(today)]);
      expect((r.mode, r.day), (HerMode.onPeriod, 1));
      expect(r.periodDays, {1});
      expect(HerCopy.headline(r), 'day 1.\nbe gentle.');
    });

    test('day 4 of an open period: days 1 to 4 are period days', () {
      final r = rhythm(periods: [HerPeriod(ago(3))]);
      expect((r.mode, r.day), (HerMode.onPeriod, 4));
      expect(r.periodDays, {1, 2, 3, 4});
      expect(HerCopy.headline(r), 'day 4.');
      expect(HerCopy.lede(r), 'Your period, day 4. Tell it when it ends.');
    });
  });

  group('HS-23 after it ended', () {
    test('an ended period paints its own days and the lotus moves on', () {
      final r = rhythm(periods: [HerPeriod(ago(9), ago(5))]);
      expect((r.mode, r.day), (HerMode.between, 10));
      expect(r.periodDays, {1, 2, 3, 4, 5});
    });

    test('ended today is between periods: the next tap is a new start', () {
      expect(rhythm(periods: [HerPeriod(ago(4), today)]).mode, HerMode.between);
    });
  });

  test('HS-24 an open period older than 10 days stops counting as on (she may have forgotten to end it)', () {
    final r = rhythm(periods: [HerPeriod(ago(12))]);
    expect((r.mode, r.day), (HerMode.between, 13));
    expect(r.periodDays, {1});
  });

  group('HS-25 her rhythm, only from her logs', () {
    test('one start: it begins to learn; two: one more to go', () {
      expect(
        HerCopy.lede(rhythm(periods: [HerPeriod(ago(12), ago(8))])),
        'Log your next start and it begins to learn your rhythm.',
      );
      expect(
        HerCopy.lede(rhythm(periods: [HerPeriod(ago(42)), HerPeriod(ago(12), ago(8))])),
        'One more start and it knows your rhythm.',
      );
    });

    test('two cycles give her own length and an about-next from it', () {
      final r = rhythm(periods: [HerPeriod(ago(72)), HerPeriod(ago(42)), HerPeriod(ago(12), ago(8))]);
      expect((r.cycles, r.cycleLength, r.day, r.nextIn, r.petals), (2, 30, 13, 18, 30));
      expect(HerCopy.lede(r), 'From your logs, your cycles run about 30 days. The next one, in about 18 days.');
    });

    test('a gap she forgot to log, or a mistaken tap, is left out, never bent into her rhythm', () {
      final r = rhythm(
        periods: [HerPeriod(ago(200)), HerPeriod(ago(72)), HerPeriod(ago(42)), HerPeriod(ago(36)), HerPeriod(ago(6))],
      );
      // gaps 128 (left out), 30, 6 (left out), 30
      expect((r.cycles, r.cycleLength), (2, 30));
    });

    test('past her usual day there is no late talk, only her length', () {
      final r = rhythm(periods: [HerPeriod(ago(95)), HerPeriod(ago(65)), HerPeriod(ago(35), ago(31))]);
      expect((r.cycleLength, r.day, r.nextIn), (30, 36, null));
      expect(HerCopy.lede(r), 'From your logs, your cycles run about 30 days.');
      expect(HerCopy.lede(r), isNot(contains('late')));
    });

    test('the last six cycles count, rounded to a whole day', () {
      final starts = [
        for (final a in [300, 270, 241, 210, 180, 151, 121, 91]) HerPeriod(ago(a)),
      ];
      final r = rhythm(periods: starts);
      // gaps 30, 29, 31, 30, 29, 30, 30: the last six average 29.83
      expect((r.cycles, r.cycleLength), (7, 30));
    });

    test('a long gap fills the ring, never past 45 petals', () {
      final r = rhythm(periods: [HerPeriod(ago(70), ago(66))]);
      expect((r.day, r.petals, r.todayPetal), (71, 45, 44));
    });
  });

  group('HS-26 strong days, from her own Energetic', () {
    final periods = [HerPeriod(ago(72)), HerPeriod(ago(42)), HerPeriod(ago(12), ago(8))];

    test('Energetic around today in two of her last cycles makes these her strong days', () {
      // today is day 13; she logged Energetic on day 12 and day 14 of the two cycles before
      final r = rhythm(
        periods: periods,
        days: {
          ago(72 - 11): {Feeling.energetic},
          ago(42 - 13): {Feeling.energetic, Feeling.calm},
        },
      );
      expect(r.strongDays, isTrue);
      expect(HerCopy.headline(r), 'your strong\ndays.');
      expect(HerCopy.lede(r), 'Day 13. In your last cycles, you felt energetic around now.');
    });

    test('once is not a pattern', () {
      expect(
        rhythm(
          periods: periods,
          days: {
            ago(72 - 12): {Feeling.energetic},
          },
        ).strongDays,
        isFalse,
      );
    });

    test('never during a period', () {
      final r = rhythm(
        periods: [HerPeriod(ago(60)), HerPeriod(ago(30)), HerPeriod(today)],
        days: {
          ago(60): {Feeling.energetic},
          ago(30): {Feeling.energetic},
        },
      );
      expect((r.mode, r.strongDays), (HerMode.onPeriod, false));
    });
  });

  group('HS-27 her first period', () {
    test('waiting for it: nothing to track, a promise', () {
      final r = rhythm(stage: HerStage.firstPeriodWaiting);
      expect(r.mode, HerMode.waitingFirst);
      expect(HerCopy.headline(r), 'when it comes,\nyou’ll be ready.');
    });

    test('it came: it’s here, you’re okay', () {
      final r = rhythm(stage: HerStage.firstPeriodWaiting, periods: [HerPeriod(today)]);
      expect((r.mode, r.firstEver), (HerMode.onPeriod, true));
      expect(HerCopy.headline(r), 'it’s here.\nyou’re okay.');
    });
  });

  test('HS-28 pregnant, just had a baby or just care: no period tracking', () {
    for (final s in [HerStage.pregnant, HerStage.afterBirth, HerStage.justCare]) {
      final r = rhythm(stage: s, periods: [HerPeriod(ago(3))]);
      expect((r.mode, r.day), (HerMode.noTracking, null), reason: s.name);
    }
    expect(rhythm(stage: HerStage.trying, periods: [HerPeriod(ago(3))]).mode, HerMode.onPeriod);
    expect(rhythm(stage: HerStage.changing, periods: [HerPeriod(ago(3))]).mode, HerMode.onPeriod);
  });

  group('the server’s reply', () {
    test('is read carefully: unknown words and broken rows are left out', () {
      final d = HerSpaceData.fromReply({
        'today': '2026-11-29',
        'stage': 'periods',
        'teen': true,
        'periods': [
          {'started_on': '2026-11-20', 'ended_on': '2026-11-24'},
          {'started_on': 'soon'},
          {'started_on': '2026-10-21', 'ended_on': null},
        ],
        'days': [
          {
            'day': '2026-11-28',
            'feelings': ['calm', 'weight', 'cant_sleep'],
          },
        ],
      }, fallbackToday: dayOf(2000, 1, 1))!;
      expect((d.today, d.stage, d.teen), (today, HerStage.periods, true));
      expect(d.periods, [HerPeriod(dayOf(2026, 10, 21)), HerPeriod(dayOf(2026, 11, 20), dayOf(2026, 11, 24))]);
      expect(d.feelingsOn(dayOf(2026, 11, 28)), {Feeling.calm, Feeling.cantSleep});
      expect(HerSpaceData.fromReply('nope', fallbackToday: today), isNull);
    });

    test('an empty space', () {
      final d = HerSpaceData.fromReply({
        'today': null,
        'stage': null,
        'periods': [],
        'days': [],
      }, fallbackToday: today)!;
      expect((d.today, d.stage, d.teen), (today, null, false));
      expect(d.periods, isEmpty);
      expect(d.days, isEmpty);
    });
  });

  test('days are India’s days', () {
    // 20:00 UTC on 28 Nov is 01:30 on 29 Nov in India
    expect(herToday(DateTime.utc(2026, 11, 28, 20)), today);
    expect(dayWord(dayOf(2026, 1, 5)), '2026-01-05');
    expect(HerCopy.dayChip(ago(0), today), 'Today');
    expect(HerCopy.dayChip(ago(1), today), 'Yesterday');
    expect(HerCopy.dayChip(ago(2), today), 'Fri 27');
  });

  test('HS-32 her safe circle: Childline first for a teen', () {
    expect([for (final h in Helpline.circle(teen: true)) h.number], ['1098', '181', '112', '14416']);
    expect([for (final h in Helpline.circle(teen: false)) h.number], ['181', '112', '14416']);
  });

  test('HS-33 the privacy line names her parent for a teen', () {
    expect(HerCopy.private(teen: true), contains('Not your parent'));
    expect(HerCopy.private(teen: false), isNot(contains('parent')));
  });

  test('the ring is words for a screen reader', () {
    expect(
      HerCopy.ringLabel(rhythm(periods: [HerPeriod(ago(9), ago(5))])),
      'Day 10 of your cycle. Period logged on days 1 to 5.',
    );
    expect(HerCopy.ringLabel(rhythm()), 'Your lotus. Nothing logged yet.');
  });
}
