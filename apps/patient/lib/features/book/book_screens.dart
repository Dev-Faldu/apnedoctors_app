import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../pro/practice.dart' show HoursRange, clock12;
import 'book.dart';
import 'book_kit.dart';

// ---------------------------------------------------------------------------------------------------------------------
// FB1 · find a doctor

/// FB1: verified doctors patients can book, the soonest free first; search by name, speciality or clinic, and pick a
/// city from the ones the doctors are in. Never a made-up doctor, never a suggestion from symptoms.
class FindDoctorScreen extends ConsumerStatefulWidget {
  const FindDoctorScreen({super.key, required this.onBack, required this.onOpen});
  final VoidCallback onBack;
  final ValueChanged<FoundDoctor> onOpen;

  @override
  ConsumerState<FindDoctorScreen> createState() => _FindDoctorScreenState();
}

class _FindDoctorScreenState extends ConsumerState<FindDoctorScreen> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  List<FoundDoctor>? _all;
  List<FoundDoctor>? _found;
  bool _failed = false;
  bool _loading = false;
  String? _city;
  Timer? _debounce;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ask = ++_asked;
    final q = _query.text.trim();
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final found = await ref.read(bookServiceProvider).find(query: q.isEmpty ? null : q, city: _city);
      if (!mounted || ask != _asked) return;
      setState(() {
        _found = found;
        // the cities to pick from come from everyone, not just this search
        if (q.isEmpty && _city == null) _all = found;
      });
    } catch (_) {
      if (mounted && ask == _asked) setState(() => _failed = true);
    } finally {
      if (mounted && ask == _asked) setState(() => _loading = false);
    }
  }

  void _typed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final found = _found;
    final cities = {for (final d in _all ?? const <FoundDoctor>[]) d.city}.toList()..sort();
    final nobodyYet = _all != null && _all!.isEmpty && _query.text.trim().isEmpty && _city == null;
    return CarePage(
      label: BookCopy.findLabel,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(nobodyYet ? BookCopy.noneYet : BookCopy.find, time: time, mood: GsMood.listening),
          const SizedBox(height: 12),
          VerifiedLine(text: nobodyYet ? BookCopy.noneYetWhy : BookCopy.findLede, quiet: true),
          if (!nobodyYet) ...[
            const SizedBox(height: 20),
            CareField(
              label: BookCopy.search,
              controller: _query,
              focusNode: _focus,
              max: 60,
              last: true,
              onChanged: _typed,
              onSubmitted: _load,
              leading: const AdIcon(AdGlyph.search, size: 22, color: AdColors.muted),
            ),
            if (cities.length > 1) ...[
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (final c in [null, ...cities]) ...[
                      CareChip(
                        label: c ?? BookCopy.allCities,
                        on: _city == c,
                        onTap: () {
                          setState(() => _city = c);
                          _load();
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 20),
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _loading ? null : _load, retryLabel: BookCopy.tryAgain)
          else if (found == null)
            const _Finding()
          else if (found.isEmpty && !nobodyYet)
            Text(BookCopy.noMatch, style: KpType.help)
          else
            for (final d in found) ...[
              _DoctorCard(doctor: d, now: now, onTap: () => widget.onOpen(d)),
              const SizedBox(height: 12),
            ],
          if (nobodyYet) CareQuiet(label: BookCopy.tryAgain, onTap: _loading ? null : _load),
        ],
      ),
    );
  }
}

class _Finding extends StatelessWidget {
  const _Finding();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Column(
      children: [
        for (var i = 0; i < 2; i++) ...[
          Container(
            height: 112,
            decoration: const BoxDecoration(
              color: AdColors.white,
              borderRadius: BorderRadius.all(Radius.circular(22)),
              boxShadow: AdShadow.card,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}

/// One verified doctor: their round, name, speciality, clinic and city, fee, and the soonest free time.
class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor, required this.now, required this.onTap});
  final FoundDoctor doctor;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = doctor;
    final where = [d.clinicName, d.city].where((s) => s.isNotEmpty).join(', ');
    final next = BookCopy.nextFree(d.nextFree, now);
    return CareCard(
      onTap: onTap,
      label: [
        d.fullName,
        ?d.speciality,
        where,
        BookCopy.fee(d.feeRupees),
        next,
        if (d.online) BookCopy.hereNow,
      ].join('. '),
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DoctorRound(name: d.fullName, online: d.online),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.fullName, style: KpType.tileTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (d.speciality != null) ...[const SizedBox(height: 2), Text(d.speciality!, style: KpType.tileSub)],
                const SizedBox(height: 2),
                Text(where, style: KpType.help),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CarePill(BookCopy.fee(d.feeRupees)),
                    if (d.online)
                      const CarePill(
                        BookCopy.hereNow,
                        fill: AdColors.okFill,
                        ink: AdColors.okText,
                        dot: AdColors.green,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(next, style: d.nextFree == null ? KpType.help : KpType.helpGood),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Padding(padding: EdgeInsets.only(top: 16), child: CareChevron()),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FB2 · the doctor

/// FB2: one doctor, as verified: who they are, their practice, their week, and their free times to pick from. With
/// [moving], the same page moves that visit to the time picked (FB-19).
class DoctorScreen extends ConsumerStatefulWidget {
  const DoctorScreen({
    super.key,
    required this.id,
    required this.onBack,
    required this.onPick,
    this.firstDay,
    this.moving,
    this.onMoved,
  });
  final String id;
  final VoidCallback onBack;

  /// A time picked: on to booking it. Returns when they come back (the times are read again).
  final Future<void> Function(DoctorProfile doctor, DateTime time) onPick;

  /// The day to open on (the soonest free one, from the search).
  final DateTime? firstDay;

  /// Moving this visit instead of booking.
  final Visit? moving;
  final ValueChanged<Visit>? onMoved;

  @override
  ConsumerState<DoctorScreen> createState() => _DoctorScreenState();
}

class _DoctorScreenState extends ConsumerState<DoctorScreen> {
  DoctorProfile? _doctor;
  bool _gone = false;
  bool _failed = false;
  DateTime? _day;
  List<DateTime>? _times;
  bool _timesFailed = false;
  DateTime? _chosen;
  bool _busy = false;
  String? _refused;
  int _asked = 0;

  DateTime get _now => ref.read(bookClockProvider)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _gone = false;
    });
    try {
      final d = await ref.read(bookServiceProvider).doctor(widget.id);
      if (!mounted) return;
      if (d == null) {
        setState(() => _gone = true);
        return;
      }
      final open = {for (final h in d.hours) h.weekday};
      final days = bookingDays(_now);
      final hinted = widget.firstDay ?? widget.moving?.startsAt;
      final hint = hinted == null ? null : istDay(hinted);
      final first = hint != null && days.contains(hint) && open.contains(hint.weekday)
          ? hint
          : days.firstWhere((x) => open.contains(x.weekday), orElse: () => days.first);
      setState(() => _doctor = d);
      if (open.isNotEmpty && !d.own) _pickDay(first);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _pickDay(DateTime day) async {
    final ask = ++_asked;
    setState(() {
      _day = day;
      _times = null;
      _timesFailed = false;
      _chosen = null;
      _refused = null;
    });
    try {
      final t = await ref.read(bookServiceProvider).freeTimes(widget.id, day);
      if (mounted && ask == _asked) setState(() => _times = t);
    } catch (_) {
      if (mounted && ask == _asked) setState(() => _timesFailed = true);
    }
  }

  Future<void> _go() async {
    final d = _doctor, t = _chosen;
    if (d == null || t == null || _busy) return;
    final moving = widget.moving;
    if (moving == null) {
      await widget.onPick(d, t);
      if (mounted && _day != null) _pickDay(_day!);
      return;
    }
    setState(() {
      _busy = true;
      _refused = null;
    });
    final r = await ref.read(bookServiceProvider).move(moving.id, t);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.mediumImpact();
        widget.onMoved?.call(visit);
      case BookRefused(:final word):
        setState(() => _refused = BookCopy.refused(word));
        if (word == 'time_taken' && _day != null) {
          final why = _refused;
          await _pickDay(_day!);
          if (mounted) setState(() => _refused = why);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _doctor;
    final now = _now;
    final chosen = _chosen;
    final moving = widget.moving != null;
    return CarePage(
      label: BookCopy.doctorLabel,
      onBack: widget.onBack,
      dock: d == null || d.own
          ? null
          : PrimaryButton(
              label: chosen == null
                  ? BookCopy.pickATime
                  : moving
                  ? BookCopy.moveTo(chosen, now)
                  : BookCopy.bookAt(chosen, now),
              onPressed: chosen == null ? null : _go,
              loading: _busy,
              busyLabel: BookCopy.booking,
            ),
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoadDoctor, onRetry: _load)
          else if (_gone)
            Text(BookCopy.gone, style: KpType.helpBad)
          else if (d == null)
            const _Finding()
          else ...[
            _DoctorHeader(doctor: d),
            const SizedBox(height: 22),
            if (d.own) ...[Text(BookCopy.own, style: KpType.help), const SizedBox(height: 22)],
            if (!d.own) ...[
              const CareLabel(BookCopy.pickTime),
              const SizedBox(height: 10),
              _DayStrip(hours: d.hours, now: now, day: _day, onPick: _pickDay),
              const SizedBox(height: 14),
              _Times(
                open: _day != null && d.hours.any((h) => h.weekday == _day!.weekday),
                times: _times,
                failed: _timesFailed,
                chosen: chosen,
                onRetry: _day == null ? null : () => _pickDay(_day!),
                onChoose: (t) => setState(() {
                  _chosen = t;
                  _refused = null;
                }),
              ),
              if (_refused != null) ...[
                const SizedBox(height: 10),
                Semantics(liveRegion: true, child: Text(_refused!, style: KpType.helpBad)),
              ],
              const SizedBox(height: 6),
              Text(BookCopy.indiaTime, style: KpType.help),
              const SizedBox(height: 24),
            ],
            const CareLabel(BookCopy.practice),
            const SizedBox(height: 10),
            _PracticeCard(doctor: d),
            if (d.practice.about != null) ...[
              const SizedBox(height: 24),
              const CareLabel(BookCopy.about),
              const SizedBox(height: 10),
              CareCard(child: Text(d.practice.about!, style: KpType.why)),
            ],
            const SizedBox(height: 24),
            const CareLabel(BookCopy.week),
            const SizedBox(height: 10),
            _Week(hours: d.hours),
          ],
        ],
      ),
    );
  }
}

class _DoctorHeader extends StatelessWidget {
  const _DoctorHeader({required this.doctor});
  final DoctorProfile doctor;

  @override
  Widget build(BuildContext context) {
    final d = doctor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            DoctorRound(name: d.fullName, size: 84, online: d.online),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(d.fullName, style: KpType.doctorName)),
                  if (d.speciality != null) ...[const SizedBox(height: 4), Text(d.speciality!, style: KpType.tileSub)],
                  if (d.online) ...[
                    const SizedBox(height: 8),
                    const CarePill(BookCopy.hereNow, fill: AdColors.okFill, ink: AdColors.okText, dot: AdColors.green),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        VerifiedLine(text: BookCopy.verified, sub: BookCopy.registered(d.council, d.registrationNumber)),
      ],
    );
  }
}

/// The next 14 days as chips: the weekday over the date. A day they don't see patients is quiet and can't be picked.
class _DayStrip extends StatefulWidget {
  const _DayStrip({required this.hours, required this.now, required this.day, required this.onPick});
  final List<HoursRange> hours;
  final DateTime now;
  final DateTime? day;
  final ValueChanged<DateTime> onPick;

  @override
  State<_DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<_DayStrip> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = {for (final h in widget.hours) h.weekday};
    final days = bookingDays(widget.now);
    final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    return SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final d in days) ...[
            _DayChip(
              day: d,
              now: widget.now,
              on: widget.day == d,
              closed: !open.contains(d.weekday),
              big: big,
              onTap: () => widget.onPick(d),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.now,
    required this.on,
    required this.closed,
    required this.big,
    required this.onTap,
  });
  final DateTime day;
  final DateTime now;
  final bool on;
  final bool closed;
  final bool big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final weekday = BookCopy.chipWeekday(day, now);
    final label =
        '${BookCopy.longWeekdays[day.weekday - 1]} ${day.day} ${BookCopy.chipMonth(day)}'
        '${closed ? '. ${BookCopy.closed}' : ''}';
    return Semantics(
      button: true,
      selected: on,
      enabled: !closed,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: closed
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        child: AnimatedContainer(
          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          width: big ? 92 : 66,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: on
                ? AdColors.tileOn
                : closed
                ? AdColors.lockedFill
                : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(18)),
            border: Border.all(color: on ? AdColors.ink : AdColors.fieldBorder, width: on ? 2 : 1),
            boxShadow: on || closed ? null : AdShadow.lift,
          ),
          child: Column(
            children: [
              Text(weekday, style: KpType.tileDay, maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
              const SizedBox(height: 4),
              Text('${day.day}', style: KpType.tileDate.copyWith(color: closed ? AdColors.placeholder : AdColors.ink)),
              Text(BookCopy.chipMonth(day), style: KpType.tileDay),
            ],
          ),
        ),
      ),
    );
  }
}

/// The free times of the day picked, three to a row.
class _Times extends StatelessWidget {
  const _Times({
    required this.open,
    required this.times,
    required this.failed,
    required this.chosen,
    required this.onRetry,
    required this.onChoose,
  });
  final bool open;
  final List<DateTime>? times;
  final bool failed;
  final DateTime? chosen;
  final VoidCallback? onRetry;
  final ValueChanged<DateTime> onChoose;

  @override
  Widget build(BuildContext context) {
    if (!open) return Text(BookCopy.closedThatDay, style: KpType.help);
    if (failed) return CareRetry(text: BookCopy.couldNotLoadTimes, onRetry: onRetry);
    final t = times;
    if (t == null) {
      return Semantics(label: BookCopy.loadingTimes, child: const SizedBox(height: 52));
    }
    if (t.isEmpty) return Text(BookCopy.noTimesThatDay, style: KpType.help);
    return LayoutBuilder(
      builder: (context, box) {
        final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
        final per = big ? 2 : 3;
        final w = (box.maxWidth - 10 * (per - 1)) / per;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final x in t)
              SizedBox(
                width: w,
                child: _Slot(time: x, on: chosen == x, onTap: () => onChoose(x)),
              ),
          ],
        );
      },
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.time, required this.on, required this.onTap});
  final DateTime time;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: BookCopy.time(time),
    excludeSemantics: true,
    child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: on ? AdColors.vermilion : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          border: Border.all(color: on ? AdColors.vermilion : AdColors.fieldBorder, width: 1.5),
          boxShadow: on ? AdShadow.lift : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(BookCopy.time(time), style: KpType.slot.copyWith(color: on ? AdColors.white : AdColors.ink)),
        ),
      ),
    ),
  );
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({required this.doctor});
  final DoctorProfile doctor;

  @override
  Widget build(BuildContext context) {
    final p = doctor.practice;
    final where = [p.address, p.city, p.pincode].where((s) => s.isNotEmpty).join(', ');
    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(BookCopy.fee(p.feeRupees), style: KpType.ticketDay),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(BookCopy.payAtClinic, style: KpType.help),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Fact(glyph: AdGlyph.hospital, title: p.clinicName, sub: where),
          _Fact(glyph: AdGlyph.clock, title: BookCopy.visitLength(p.visitMinutes)),
          _Fact(glyph: AdGlyph.chat, title: '${BookCopy.speaks} ${p.languages.join(', ')}', last: true),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.glyph, required this.title, this.sub, this.last = false});
  final AdGlyph glyph;
  final String title;
  final String? sub;
  final bool last;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AdColors.cream, shape: BoxShape.circle),
          child: AdIcon(glyph, size: 20, color: AdColors.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KpType.rowTitle),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: KpType.help),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Their week: each day, its one or two times, or Closed.
class _Week extends StatelessWidget {
  const _Week({required this.hours});
  final List<HoursRange> hours;

  @override
  Widget build(BuildContext context) => CareCard(
    padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
    child: Column(
      children: [
        for (var d = 1; d <= 7; d++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 112, child: Text(BookCopy.longWeekdays[d - 1], style: KpType.toggleTitle)),
                Expanded(
                  child: Text(
                    _line(d),
                    textAlign: TextAlign.right,
                    style: hours.any((h) => h.weekday == d) ? KpType.toggleTitle : KpType.help,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  String _line(int d) {
    final day = hours.where((h) => h.weekday == d).toList()..sort((a, b) => a.starts.compareTo(b.starts));
    if (day.isEmpty) return BookCopy.closed;
    return day.map((h) => '${clock12(h.starts)}–${clock12(h.ends)}').join('\n');
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FB3 · book

/// FB3: who's visiting (you, or someone else with their name and age), what it's about in their own words (optional,
/// only the doctor reads it), the fee paid at the clinic, then Book this time.
class BookScreen extends ConsumerStatefulWidget {
  const BookScreen({
    super.key,
    required this.doctor,
    required this.startsAt,
    required this.firstName,
    this.teen = false,
    required this.onBack,
    required this.onBooked,
  });
  final DoctorProfile doctor;
  final DateTime startsAt;
  final String firstName;
  final bool teen;
  final VoidCallback onBack;
  final ValueChanged<Visit> onBooked;

  @override
  ConsumerState<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends ConsumerState<BookScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _reason = TextEditingController();
  final _nameFocus = FocusNode();
  final _ageFocus = FocusNode();
  final _reasonFocus = FocusNode();
  bool _self = true;
  bool _busy = false;
  bool _tried = false;
  String? _refused;
  String? _refusedWord;
  String? _fieldRefused;
  String? _fieldWord;

  @override
  void dispose() {
    for (final c in [_name, _age, _reason]) {
      c.dispose();
    }
    for (final f in [_nameFocus, _ageFocus, _reasonFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  String? get _nameProblem => _self || _name.text.trim().length >= 2 ? null : BookCopy.nameNeeded;
  String? get _ageProblem {
    if (_self) return null;
    final a = int.tryParse(_age.text.trim());
    return a == null || a < 0 || a > 120 ? BookCopy.ageNeeded : null;
  }

  String? get _reasonProblem => _reason.text.trim().length > 200 ? BookCopy.reasonLong : null;

  Future<void> _book() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tried = true;
      _refused = null;
      _refusedWord = null;
      _fieldRefused = null;
      _fieldWord = null;
    });
    if (_nameProblem != null || _ageProblem != null || _reasonProblem != null) return;
    setState(() => _busy = true);
    final r = await ref
        .read(bookServiceProvider)
        .book(
          doctorId: widget.doctor.id,
          startsAt: widget.startsAt,
          forSelf: _self,
          visitorName: _self ? null : _name.text.trim(),
          visitorAge: _self ? null : int.tryParse(_age.text.trim()),
          reason: _reason.text,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.heavyImpact();
        widget.onBooked(visit);
      case BookRefused(:final word, :final what):
        if (word == 'field_invalid' && what != null) {
          setState(() {
            _fieldWord = what;
            _fieldRefused = switch (what) {
              'visitor_name' => BookCopy.nameNeeded,
              'visitor_age' => BookCopy.ageNeeded,
              'reason' => BookCopy.reasonLong,
              _ => BookCopy.refused('failed'),
            };
          });
        } else {
          setState(() {
            _refusedWord = word;
            _refused = BookCopy.refused(word);
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final d = widget.doctor;
    final gone = _refusedWord == 'time_taken' || _refusedWord == 'time_invalid';
    String? fieldError(String key, String? local) => _fieldWord == key ? _fieldRefused : (_tried ? local : null);
    return CarePage(
      label: BookCopy.bookLabel,
      onBack: widget.onBack,
      dock: gone
          ? PrimaryButton(label: 'Pick another time', onPressed: widget.onBack, tone: ButtonTone.ink)
          : PrimaryButton(label: BookCopy.book, onPressed: _book, loading: _busy, busyLabel: BookCopy.booking),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.who, time: time, mood: GsMood.thinking),
          const SizedBox(height: 18),
          CareCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(
              children: [
                DoctorRound(name: d.fullName, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(BookCopy.when(widget.startsAt, now), style: KpType.ticketDay),
                      const SizedBox(height: 2),
                      Text(d.fullName, style: KpType.rowTitle),
                      Text('${d.practice.clinicName}, ${d.practice.city}', style: KpType.help),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              CareChip(
                label: widget.firstName.isEmpty ? BookCopy.me : '${BookCopy.me} (${widget.firstName})',
                on: _self,
                onTap: () => setState(() => _self = true),
              ),
              CareChip(label: BookCopy.someoneElse, on: !_self, onTap: () => setState(() => _self = false)),
            ],
          ),
          if (!_self) ...[
            const SizedBox(height: 16),
            CareField(
              label: BookCopy.theirName,
              hint: BookCopy.theirNameHint,
              controller: _name,
              focusNode: _nameFocus,
              words: true,
              max: 60,
              error: fieldError('visitor_name', _nameProblem),
              onChanged: (_) => setState(() {}),
              onSubmitted: _ageFocus.requestFocus,
            ),
            const SizedBox(height: 12),
            CareField(
              label: BookCopy.theirAge,
              controller: _age,
              focusNode: _ageFocus,
              digits: true,
              max: 3,
              error: fieldError('visitor_age', _ageProblem),
              onChanged: (_) => setState(() {}),
              onSubmitted: _reasonFocus.requestFocus,
            ),
          ],
          const SizedBox(height: 16),
          CareField(
            label: BookCopy.reason,
            hint: BookCopy.reasonHint,
            controller: _reason,
            focusNode: _reasonFocus,
            max: 200,
            lines: 3,
            error: fieldError('reason', _reasonProblem),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          CareCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AdIcon(AdGlyph.hospital, size: 22, color: AdColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(BookCopy.payAtClinic, style: KpType.rowTitle),
                      Text(BookCopy.feeLine(d.practice.feeRupees), style: KpType.help),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (widget.teen && _self) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AdColors.noteFill,
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AdIcon(AdGlyph.family, size: 22, color: AdColors.ink),
                  const SizedBox(width: 10),
                  Expanded(child: Text(BookCopy.teenNote, style: KpType.why)),
                ],
              ),
            ),
          ],
          if (_refused != null) ...[
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(_refused!, style: KpType.helpBad)),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FB4 · booked, and the visit's ticket

/// The visit as a ticket: the day and the time big, the doctor and where to go, who it's for, and the fee.
class VisitTicket extends StatelessWidget {
  const VisitTicket({super.key, required this.visit, required this.now, this.stamp});
  final Visit visit;
  final DateTime now;

  /// The word on the stamp (BOOKED), or none.
  final String? stamp;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final off = v.status == VisitStatus.cancelled;
    return Semantics(
      container: true,
      child: Container(
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(26)),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(BookCopy.day(v.startsAt, now), style: KpType.ticketDay),
                            Text(
                              BookCopy.time(v.startsAt),
                              style: KpType.ticketTime.copyWith(
                                color: off ? AdColors.muted : AdColors.vermilion,
                                decoration: off ? TextDecoration.lineThrough : null,
                                decorationColor: AdColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (stamp != null) _Stamp(word: stamp!),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(BookCopy.date(v.startsAt), style: KpType.help),
                ],
              ),
            ),
            const _Perforation(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DoctorRound(name: v.doctor.fullName, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.doctor.fullName, style: KpType.rowTitle),
                            if (v.doctor.speciality != null) Text(v.doctor.speciality!, style: KpType.help),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _Fact(glyph: AdGlyph.hospital, title: v.doctor.clinicName, sub: v.doctor.where),
                  _Fact(glyph: AdGlyph.family, title: BookCopy.forWhom(v)),
                  _Fact(
                    glyph: AdGlyph.check,
                    title: BookCopy.feeTitle(v.feeRupees),
                    sub: BookCopy.nothingInApp,
                    last: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The ticket's tear line: a row of dots between two notches.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) => const SizedBox(height: 20, child: CustomPaint(painter: _PerforationPainter()));
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final notch = Paint()..color = AdColors.paper;
    canvas.drawCircle(Offset(0, size.height / 2), 10, notch);
    canvas.drawCircle(Offset(size.width, size.height / 2), 10, notch);
    final dot = Paint()..color = AdColors.line;
    for (var x = 22.0; x < size.width - 20; x += 12) {
      canvas.drawCircle(Offset(x, size.height / 2), 2.2, dot);
    }
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => false;
}

/// A round ink stamp, a little turned, with the word in it.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.word});
  final String word;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.rotate(
      angle: -.18,
      child: Container(
        width: 78,
        height: 78,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AdColors.okText, width: 2.5),
        ),
        child: SizedBox.square(
          dimension: 66,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AdColors.okText.withValues(alpha: .5), width: 1),
            ),
            child: Center(
              child: MediaQuery.withNoTextScaling(child: Text(word, style: KpType.stamp)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// FB4: booked. The ticket lands with a stamp; what happens next, honestly; See your visits.
class BookedScreen extends ConsumerStatefulWidget {
  const BookedScreen({super.key, required this.visit, required this.onVisits, required this.onToday});
  final Visit visit;
  final VoidCallback onVisits;
  final VoidCallback onToday;

  @override
  ConsumerState<BookedScreen> createState() => _BookedScreenState();
}

class _BookedScreenState extends ConsumerState<BookedScreen> with SingleTickerProviderStateMixin {
  late final _land = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _land.value = 1;
    } else if (_land.value == 0 && !_land.isAnimating) {
      _land.forward();
    }
  }

  @override
  void dispose() {
    _land.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    return CarePage(
      label: BookCopy.bookedLabel,
      dock: PrimaryButton(label: BookCopy.yourVisits, onPressed: widget.onVisits),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.booked, time: time, mood: GsMood.celebrating),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _land,
            builder: (context, child) {
              final e = Curves.easeOutBack.transform(_land.value.clamp(0.0, 1.0));
              return Opacity(
                opacity: _land.value.clamp(0.0, 1.0),
                child: Transform.translate(offset: Offset(0, (1 - e) * 40), child: child),
              );
            },
            child: VisitTicket(visit: widget.visit, now: now, stamp: BookCopy.bookedLabel),
          ),
          const SizedBox(height: 18),
          Text(BookCopy.bookedNote, style: KpType.help),
          const SizedBox(height: 4),
          CareQuiet(label: BookCopy.backToToday, onTap: widget.onToday),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FB5 · your visits

/// FB5 (Care): your visits, coming up first (soonest first), then earlier ones; each opens.
class VisitsScreen extends ConsumerStatefulWidget {
  const VisitsScreen({super.key, required this.onBack, required this.onOpen, required this.onFind});
  final VoidCallback onBack;

  /// Opens one; returns when they come back (the list is read again).
  final Future<void> Function(Visit visit) onOpen;
  final VoidCallback onFind;

  @override
  ConsumerState<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends ConsumerState<VisitsScreen> {
  List<Visit>? _visits;
  bool _failed = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final v = await ref.read(bookServiceProvider).visits();
      if (mounted) setState(() => _visits = v);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Visit v) async {
    await widget.onOpen(v);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final all = _visits;
    final coming = [
      for (final v in all ?? const <Visit>[])
        if (v.open(now)) v,
    ];
    final earlier = [
      for (final v in all ?? const <Visit>[])
        if (!v.open(now)) v,
    ];
    return CarePage(
      label: BookCopy.careLabel,
      onBack: widget.onBack,
      dock: PrimaryButton(label: BookCopy.findADoctor, onPressed: widget.onFind),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.visits, time: time),
          const SizedBox(height: 20),
          if (_failed && all == null)
            CareRetry(text: BookCopy.couldNotLoadVisits, onRetry: _loading ? null : _load)
          else if (all == null)
            const _Finding()
          else if (all.isEmpty)
            Text(BookCopy.noVisits, style: KpType.why)
          else ...[
            if (coming.isNotEmpty) ...[
              const CareLabel(BookCopy.comingUp),
              const SizedBox(height: 10),
              for (final v in coming) ...[
                _VisitCard(visit: v, now: now, onTap: () => _open(v)),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 12),
            ],
            if (earlier.isNotEmpty) ...[
              const CareLabel(BookCopy.earlier),
              const SizedBox(height: 10),
              for (final v in earlier) ...[
                _VisitCard(visit: v, now: now, onTap: () => _open(v)),
                const SizedBox(height: 12),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit, required this.now, required this.onTap});
  final Visit visit;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final open = v.open(now);
    final status = BookCopy.status(v);
    final (fill, ink) = switch (v.status) {
      VisitStatus.booked || VisitStatus.arrived => (AdColors.okFill, AdColors.okText),
      VisitStatus.cancelled || VisitStatus.missed => (AdColors.lockedFill, AdColors.muted),
      VisitStatus.done => (AdColors.cream, AdColors.ink),
    };
    return CareCard(
      onTap: onTap,
      label: [
        BookCopy.when(v.startsAt, now),
        v.doctor.fullName,
        v.doctor.clinicName,
        status,
        BookCopy.forWhom(v),
      ].join('. '),
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // the date as a small calendar leaf
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: open ? AdColors.tileOn : AdColors.lockedFill,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                children: [
                  Text(BookCopy.chipMonth(istDay(v.startsAt)), style: KpType.tileDay),
                  Text('${istDay(v.startsAt).day}', style: KpType.tileDate),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(BookCopy.when(v.startsAt, now), style: KpType.rowTitle),
                const SizedBox(height: 2),
                Text(v.doctor.fullName, style: KpType.tileSub),
                Text(v.doctor.clinicName, style: KpType.help),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    CarePill(status, fill: fill, ink: ink),
                    if (!v.forSelf) CarePill(BookCopy.forWhom(v)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Padding(padding: EdgeInsets.only(top: 18), child: CareChevron()),
        ],
      ),
    );
  }
}

/// One visit: its ticket, where to go, their words; still to come, Change the time or Cancel this visit.
class VisitScreen extends ConsumerStatefulWidget {
  const VisitScreen({super.key, required this.visit, required this.onBack, required this.onChange});
  final Visit visit;
  final VoidCallback onBack;

  /// Opens the doctor's free times to move it; returns the moved visit, or null.
  final Future<Visit?> Function(Visit visit) onChange;

  @override
  ConsumerState<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends ConsumerState<VisitScreen> {
  late Visit _visit = widget.visit;
  bool _asking = false;
  bool _busy = false;
  String? _note;
  String? _refused;

  Future<void> _change() async {
    final moved = await widget.onChange(_visit);
    if (!mounted || moved == null) return;
    setState(() {
      _visit = moved;
      _note = BookCopy.moved;
      _refused = null;
    });
  }

  Future<void> _cancel() async {
    setState(() => _busy = true);
    final r = await ref.read(bookServiceProvider).cancel(_visit.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _asking = false;
    });
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.mediumImpact();
        setState(() {
          _visit = visit;
          _note = BookCopy.cancelled;
          _refused = null;
        });
      case BookRefused(:final word):
        setState(() => _refused = BookCopy.refused(word));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final v = _visit;
    final open = v.open(now);
    return CarePage(
      label: BookCopy.visitLabel,
      onBack: widget.onBack,
      dock: open ? PrimaryButton(label: BookCopy.change, onPressed: _change, tone: ButtonTone.outline) : null,
      overlay: _asking
          ? CareSheet(
              title: BookCopy.cancelTitle,
              onClose: () => setState(() => _asking = false),
              children: [
                const SizedBox(height: 12),
                Text(BookCopy.cancelWhy(v, now), style: KpType.why),
                const SizedBox(height: 22),
                PrimaryButton(
                  label: BookCopy.yesCancel,
                  onPressed: _cancel,
                  loading: _busy,
                  busyLabel: BookCopy.yesCancel,
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: BookCopy.keep,
                  onPressed: () => setState(() => _asking = false),
                  tone: ButtonTone.outline,
                ),
              ],
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          if (_note != null) ...[CareGood(_note!), const SizedBox(height: 14)],
          if (v.status == VisitStatus.cancelled && v.cancelledBy == 'doctor') ...[
            Text(BookCopy.doctorCancelled, style: KpType.helpBad),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              CarePill(
                BookCopy.status(v),
                fill: open ? AdColors.okFill : AdColors.lockedFill,
                ink: open ? AdColors.okText : AdColors.muted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          VisitTicket(visit: v, now: now),
          if (v.reason != null) ...[
            const SizedBox(height: 24),
            const CareLabel(BookCopy.yourWords),
            const SizedBox(height: 10),
            CareCard(child: Text(v.reason!, style: KpType.why)),
          ],
          if (_refused != null) ...[
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(_refused!, style: KpType.helpBad)),
          ],
          if (open) ...[
            const SizedBox(height: 12),
            CareQuiet(label: BookCopy.cancel, onTap: () => setState(() => _asking = true)),
          ],
          SizedBox(height: math.max(8, MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }
}
