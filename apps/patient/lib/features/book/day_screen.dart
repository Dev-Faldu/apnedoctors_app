import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart' show AMood;
import '../pro/pro_art.dart';
import '../pro/pro_kit.dart';
import 'book.dart';
import 'book_kit.dart' show CarePill;

/// The words of the doctor's day (PR10).
abstract final class DayCopy {
  static const label = 'APNEDOCTORS FOR PARTNERS';
  static const title = 'today’s\npatients.';
  static String titleFor(DateTime day, DateTime now) {
    final diff = day.difference(istDay(now)).inDays;
    return switch (diff) {
      0 => title,
      1 => 'tomorrow’s\npatients.',
      -1 => 'yesterday’s\npatients.',
      _ => 'patients,\n${BookCopy.date(day).toLowerCase()}.',
    };
  }

  static String count(List<DayVisit> v) {
    final booked = v.where((x) => x.status != VisitStatus.cancelled).length;
    final seen = v.where((x) => x.status == VisitStatus.done).length;
    if (booked == 0) return 'Nobody booked yet.';
    return '$booked booked${seen == 0 ? '' : ' · $seen seen'}. In India time.';
  }

  static const none = 'No visits this day. Patients book your free times from your practice page.';
  static const couldNotLoad = 'Your day couldn’t load. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static String age(int? a) => a == null ? '' : ', $a';
  static const theirWords = 'In their words';
  static String status(DayVisit v) => switch (v.status) {
    VisitStatus.booked => 'Booked',
    VisitStatus.arrived => 'Here',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t come',
    VisitStatus.cancelled => v.cancelledBy == 'doctor' ? 'You cancelled' : 'They cancelled',
  };
  static String mark(VisitStatus s) => switch (s) {
    VisitStatus.arrived => 'They’re here',
    VisitStatus.done => 'Seen',
    VisitStatus.missed => 'Didn’t come',
    _ => '',
  };
  static String refused(String word) => switch (word) {
    'not_today' => 'Only on the day of the visit.',
    'not_yet' => 'Only once its time has come.',
    'visit_not_open' => 'This visit can’t change now. Pick the day again to see where it stands.',
    _ => 'That didn’t save. Check your connection, then try again.',
  };

  // the tile on the doctor's home
  static const tile = 'TODAY’S PATIENTS';
  static String tileLine(List<DayVisit> v, DateTime now) {
    final coming = v.where((x) => x.status == VisitStatus.booked && x.startsAt.isAfter(now)).toList();
    final booked = v.where((x) => x.status != VisitStatus.cancelled).length;
    if (booked == 0) return 'Nobody booked today yet.';
    final next = coming.isEmpty ? '' : ' Next: ${BookCopy.time(coming.first.startsAt)}, ${coming.first.visitorName}.';
    return '$booked booked today.$next';
  }

  static const open = 'See your day';
}

/// PR10: the verified doctor's visits on one day (today first; yesterday to the next week): when, who (name and age),
/// what it's about in their words, and how it went. They're here, Seen, Didn't come, each when the server allows it.
class DayScreen extends ConsumerStatefulWidget {
  const DayScreen({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends ConsumerState<DayScreen> {
  late DateTime _day = istDay(_now);
  List<DayVisit>? _visits;
  bool _failed = false;
  bool _loading = false;
  final _busy = <String>{};
  String? _refused;
  int _asked = 0;

  DateTime get _now => ref.read(bookClockProvider)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ask = ++_asked;
    setState(() {
      _loading = true;
      _failed = false;
      _refused = null;
    });
    try {
      final v = await ref.read(bookServiceProvider).day(_day);
      if (mounted && ask == _asked) setState(() => _visits = v);
    } catch (_) {
      if (mounted && ask == _asked) setState(() => _failed = true);
    } finally {
      if (mounted && ask == _asked) setState(() => _loading = false);
    }
  }

  void _pick(DateTime d) {
    setState(() {
      _day = d;
      _visits = null;
    });
    _load();
  }

  Future<void> _mark(DayVisit v, VisitStatus s) async {
    setState(() {
      _busy.add(v.id);
      _refused = null;
    });
    final word = await ref.read(bookServiceProvider).mark(v.id, s);
    if (!mounted) return;
    setState(() {
      _busy.remove(v.id);
      if (word == null) {
        HapticFeedback.selectionClick();
        _visits = [for (final x in _visits ?? const <DayVisit>[]) x.id == v.id ? x.withStatus(s) : x];
      } else {
        _refused = DayCopy.refused(word);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final today = istDay(now);
    final days = [for (var i = -1; i < 7; i++) today.add(Duration(days: i))];
    final v = _visits;
    return ProPage(
      label: DayCopy.label,
      onBack: widget.onBack,
      body: (context, time) => ProScroll(
        top: [
          ProHeadline(DayCopy.titleFor(_day, now)),
          const SizedBox(height: 12),
          Text(v == null ? ' ' : DayCopy.count(v), style: ProType.lede),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final d in days) ...[
                  _DayTab(day: d, now: now, on: d == _day, onTap: () => _pick(d)),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (_refused != null) ...[
            Semantics(liveRegion: true, child: Text(_refused!, style: ProType.bad)),
            const SizedBox(height: 10),
          ],
          if (_failed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(liveRegion: true, child: Text(DayCopy.couldNotLoad, style: ProType.bad)),
                ProQuiet(label: DayCopy.tryAgain, onTap: _loading ? null : _load),
              ],
            )
          else if (v == null)
            const SizedBox(
              height: 120,
              child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
            )
          else if (v.isEmpty)
            Text(DayCopy.none, style: ProType.body)
          else
            for (final x in v) ...[
              _PatientCard(visit: x, marks: marksFor(x, now), busy: _busy.contains(x.id), onMark: (s) => _mark(x, s)),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _DayTab extends StatelessWidget {
  const _DayTab({required this.day, required this.now, required this.on, required this.onTap});
  final DateTime day;
  final DateTime now;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = BookCopy.day(day, now);
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: on ? AdColors.proIndigo : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(99)),
            border: Border.all(color: on ? AdColors.proIndigo : AdColors.fieldBorder, width: 1.5),
          ),
          child: Text(label, style: AdType.chip.copyWith(color: on ? AdColors.white : AdColors.ink)),
        ),
      ),
    );
  }
}

/// One patient on the day: the time, their name and age, their words, where it stands, and what can be marked now.
class _PatientCard extends StatelessWidget {
  const _PatientCard({required this.visit, required this.marks, required this.busy, required this.onMark});
  final DayVisit visit;
  final List<VisitStatus> marks;
  final bool busy;
  final ValueChanged<VisitStatus> onMark;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final off = v.status == VisitStatus.cancelled || v.status == VisitStatus.missed;
    final (fill, ink) = switch (v.status) {
      VisitStatus.booked => (AdColors.proWash, AdColors.proIndigo),
      VisitStatus.arrived => (AdColors.tileOn, AdColors.ink),
      VisitStatus.done => (AdColors.okFill, AdColors.okText),
      VisitStatus.missed || VisitStatus.cancelled => (AdColors.lockedFill, AdColors.muted),
    };
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 86,
                  child: Text(
                    BookCopy.time(v.startsAt),
                    style: ProType.tileTitle.copyWith(color: off ? AdColors.muted : AdColors.proIndigo),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${v.visitorName}${DayCopy.age(v.visitorAge)}',
                        style: ProType.tileTitle.copyWith(
                          color: off ? AdColors.muted : AdColors.ink,
                          decoration: v.status == VisitStatus.cancelled ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CarePill(DayCopy.status(v), fill: fill, ink: ink),
                    ],
                  ),
                ),
              ],
            ),
            if (v.reason != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: const BoxDecoration(
                  color: AdColors.paper,
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(DayCopy.theirWords, style: ProType.label),
                    const SizedBox(height: 2),
                    Text('“${v.reason}”', style: ProType.body.copyWith(color: AdColors.ink)),
                  ],
                ),
              ),
            ],
            if (marks.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final s in marks)
                    _MarkButton(
                      label: DayCopy.mark(s),
                      main: s != VisitStatus.missed,
                      onTap: busy ? null : () => onMark(s),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({required this.label, required this.main, required this.onTap});
  final String label;
  final bool main;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: main ? AdColors.proIndigo : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(99)),
          border: Border.all(color: main ? AdColors.proIndigo : AdColors.fieldBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (main) ...[
              const AdIcon(AdGlyph.check, size: 16, color: AdColors.white, weight: 2.6),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                style: AdType.chip.copyWith(
                  color: onTap == null
                      ? AdColors.muted
                      : main
                      ? AdColors.white
                      : AdColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// PR10 on the verified doctor's home: how many booked today, and who's next. Hidden until it has loaded.
class TodaysPatientsTile extends ConsumerStatefulWidget {
  const TodaysPatientsTile({super.key, required this.onOpen});
  final Future<void> Function() onOpen;

  @override
  ConsumerState<TodaysPatientsTile> createState() => _TodaysPatientsTileState();
}

class _TodaysPatientsTileState extends ConsumerState<TodaysPatientsTile> {
  List<DayVisit>? _today;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await ref.read(bookServiceProvider).day(istDay(ref.read(bookClockProvider)()));
      if (mounted) setState(() => _today = v);
    } catch (_) {
      // the tile waits; the day screen itself says when it can't load
    }
  }

  Future<void> _open() async {
    await widget.onOpen();
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final v = _today;
    if (v == null) return const SizedBox.shrink();
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                DayCopy.tile,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
              ),
            ),
            const SizedBox(height: 8),
            Text(DayCopy.tileLine(v, ref.read(bookClockProvider)()), style: ProType.body.copyWith(color: AdColors.ink)),
            ProQuiet(label: DayCopy.open, onTap: _open),
          ],
        ),
      ),
    );
  }
}
