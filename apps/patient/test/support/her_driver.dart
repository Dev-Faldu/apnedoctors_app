import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_deep.dart' show HerPart;
import 'package:apnedoctors/features/her/her_home_screen.dart';
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/space/space.dart' show HerStage;

import 'harness.dart';

/// The day every her space test lives on.
final herDay = dayOf(2026, 11, 29);
DateTime herAgo(int days) => herDay.subtract(Duration(days: days));

/// Stands in for the server's side of her space: keeps her logs as the real functions would, answers [refuse] or goes
/// offline when told to, and remembers every call.
class FakeHerService implements HerService {
  FakeHerService({
    this.stage = HerStage.periods,
    this.teen = false,
    List<HerPeriod> periods = const [],
    Map<DateTime, Set<Feeling>> days = const {},
    this.loads = true,
  }) : periods = [...periods],
       days = {...days};

  HerStage? stage;
  bool teen;
  List<HerPeriod> periods;
  Map<DateTime, Set<Feeling>> days;

  /// False: the space can't be read (offline), or [refusal] says why the server refused.
  bool loads;
  @override
  String? refusal;

  /// When set, every change is refused with this word.
  String? refuse;
  bool offline = false;
  final calls = <String>[];

  HerSpaceData get data => HerSpaceData(today: herDay, stage: stage, teen: teen, periods: periods, days: days);

  @override
  Future<HerSpaceData?> load({DateTime? since}) async {
    calls.add('load');
    return loads ? data : null;
  }

  HerWrite? _fail() => offline
      ? const HerOffline()
      : refuse != null
      ? HerRefused(refuse!)
      : null;

  @override
  Future<HerWrite> started(DateTime day) async {
    calls.add('started ${dayWord(day)}');
    final f = _fail();
    if (f != null) return f;
    for (final p in periods.reversed) {
      final last = p.end ?? p.start.add(const Duration(days: 9));
      if (!day.isBefore(p.start) && !day.isAfter(last)) {
        return HerOk({
          'started_on': dayWord(p.start),
          'ended_on': p.end == null ? null : dayWord(p.end!),
          'already': true,
        });
      }
    }
    periods = [...periods, HerPeriod(day)]..sort((a, b) => a.start.compareTo(b.start));
    return HerOk({'started_on': dayWord(day), 'ended_on': null, 'already': false});
  }

  @override
  Future<HerWrite> ended(DateTime day) async {
    calls.add('ended ${dayWord(day)}');
    final f = _fail();
    if (f != null) return f;
    final p = periods.lastWhere((p) => !p.start.isAfter(day));
    periods = [for (final x in periods) x.start == p.start ? HerPeriod(p.start, day) : x];
    return HerOk({'started_on': dayWord(p.start), 'ended_on': dayWord(day)});
  }

  @override
  Future<HerWrite> undo(DateTime start) async {
    calls.add('undo ${dayWord(start)}');
    final f = _fail();
    if (f != null) return f;
    periods = periods.where((p) => p.start != start).toList();
    return const HerOk({'removed': true});
  }

  @override
  Future<HerWrite> logDay(DateTime day, Set<Feeling> feelings) async {
    calls.add(
      'day ${dayWord(day)} ${[for (final f in Feeling.values)
        if (feelings.contains(f)) f.server].join(',')}',
    );
    final f = _fail();
    if (f != null) return f;
    days = {...days}..[day] = feelings;
    return HerOk({'day': dayWord(day)});
  }
}

/// Opens her space on its own, settled: loaded, the lotus open, the petals round.
Future<({FakeHerService service, List<Uri> calls})> pumpHer(
  WidgetTester tester, {
  FakeHerService? service,
  Size size = const Size(390, 844),
  bool reduced = true,
  double textScale = 1,
  Key? key,
  ValueChanged<HerPart>? onOpen,
}) async {
  setPhone(tester, size);
  final s = service ?? FakeHerService();
  final dialled = <Uri>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        HerHomeScreen(onOpen: onOpen),
        overrides: [
          herServiceProvider.overrideWithValue(s),
          herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          openerProvider.overrideWithValue((uri) async {
            dialled.add(uri);
            return true;
          }),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 2400));
  return (service: s, calls: dialled);
}

/// A few cycles of her own logs: three starts 30 days apart, the last one ended, Energetic around day 13 before.
FakeHerService herWithCycles() => FakeHerService(
  periods: [HerPeriod(herAgo(72), herAgo(68)), HerPeriod(herAgo(42), herAgo(38)), HerPeriod(herAgo(12), herAgo(8))],
  days: {
    herAgo(72 - 12): {Feeling.energetic},
    herAgo(42 - 12): {Feeling.energetic, Feeling.calm},
    herDay: {Feeling.calm},
  },
);
