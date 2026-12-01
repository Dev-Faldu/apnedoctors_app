import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../parent/parent.dart' show openerProvider;
import '../pro/practice.dart' show HoursRange, clock12;
import 'book.dart';
import 'book_kit.dart';
import '../reminders/reminders.dart' show reminderSyncProvider;

/// BK-02, BK-03: one doctor, as verified: who they are (registration checked, years, languages), today at their place
/// (in till, now seeing, waiting), the fee, the free follow-up window, the room, no stars (and why), and their tokens
/// for the next 14 days. With [moving], the same page moves that token to the one picked (CR-02).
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

  /// A token picked: on to who it's for. Returns when they come back (the tokens are read again).
  final Future<void> Function(DoctorProfile doctor, TokenTime token) onPick;

  /// The day to open on (the soonest free one).
  final DateTime? firstDay;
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
  List<TokenTime>? _tokens;
  bool _tokensFailed = false;
  TokenTime? _chosen;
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
      final hinted = widget.firstDay ?? d.row.nextFree?.at ?? widget.moving?.startsAt;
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
      _tokens = null;
      _tokensFailed = false;
      _chosen = null;
    });
    try {
      final t = await ref.read(bookServiceProvider).tokens(widget.id, day);
      if (mounted && ask == _asked) setState(() => _tokens = t);
    } catch (_) {
      if (mounted && ask == _asked) setState(() => _tokensFailed = true);
    }
  }

  Future<void> _go() async {
    final d = _doctor, t = _chosen;
    if (d == null || t == null || _busy) return;
    final moving = widget.moving;
    if (moving == null) {
      setState(() => _refused = null);
      await widget.onPick(d, t);
      if (mounted && _day != null) _pickDay(_day!);
      return;
    }
    setState(() {
      _busy = true;
      _refused = null;
    });
    final r = await ref.read(bookServiceProvider).move(moving.id, t.at);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.mediumImpact();
        ref.read(reminderSyncProvider).sync();
        widget.onMoved?.call(visit);
      case BookRefused(:final word):
        final why = BookCopy.refused(word);
        if (_day != null) await _pickDay(_day!);
        if (mounted) setState(() => _refused = why);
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
                  : BookCopy.takeToken(chosen.token),
              onPressed: chosen == null ? null : _go,
              loading: _busy,
              busyLabel: BookCopy.booking,
            ),
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _load, retryLabel: BookCopy.tryAgain)
          else if (_gone)
            Text(BookCopy.gone, style: KpType.helpBad)
          else if (d == null)
            const CareSkeleton(cards: 3)
          else ...[
            _Header(doctor: d, now: now),
            const SizedBox(height: 18),
            if (d.row.today.inToday) ...[_TodayCard(doctor: d), const SizedBox(height: 18)],
            if (d.row.pausedUntil != null) ...[
              Text(BookCopy.backAt(d.row.pausedUntil!, now), style: KpType.help),
              const SizedBox(height: 12),
            ],
            if (d.own) ...[Text(BookCopy.own, style: KpType.help), const SizedBox(height: 18)],
            if (!d.own) ...[
              const CareLabel(BookCopy.pickTime),
              const SizedBox(height: 10),
              DayStrip(
                days: bookingDays(now),
                now: now,
                day: _day,
                open: (x) => d.hours.any((h) => h.weekday == x.weekday),
                onPick: _pickDay,
              ),
              const SizedBox(height: 14),
              _Tokens(
                now: now,
                open: _day != null && d.hours.any((h) => h.weekday == _day!.weekday),
                tokens: _tokens,
                failed: _tokensFailed,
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
            CareCard(
              child: Column(
                children: [
                  CareFact(glyph: AdGlyph.check, title: BookCopy.visitFeeLabel, sub: BookCopy.fee(d.row.feeRupees)),
                  CareFact(
                    glyph: AdGlyph.calendar,
                    title: BookCopy.followUpLabel,
                    sub: BookCopy.followUp(d.followUpDays),
                  ),
                  if (d.room != null) CareFact(glyph: AdGlyph.doc, title: BookCopy.roomLabel, sub: d.room),
                  CareFact(glyph: AdGlyph.hospital, title: d.place.name, sub: d.place.where, last: true),
                ],
              ),
            ),
            CareQuiet(label: BookCopy.directions, onTap: () => ref.read(openerProvider)(d.place.directions)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: AdIcon(AdGlyph.sparkle, size: 18, color: AdColors.muted),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(BookCopy.noStars, style: KpType.help)),
              ],
            ),
            if (d.about != null) ...[
              const SizedBox(height: 24),
              const CareLabel(BookCopy.about),
              const SizedBox(height: 10),
              CareCard(child: Text(d.about!, style: KpType.why)),
            ],
            const SizedBox(height: 24),
            const CareLabel(BookCopy.week),
            const SizedBox(height: 10),
            WeekCard(hours: d.hours),
          ],
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.doctor, required this.now});
  final DoctorProfile doctor;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final d = doctor.row;
    final years = BookCopy.years(d.since, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            DoctorRound(name: d.fullName, size: 84, online: d.online),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(d.fullName, style: KpType.doctorName)),
                  const SizedBox(height: 4),
                  Text(
                    [d.speciality ?? d.department.label, if (years.isNotEmpty) years].join(' · '),
                    style: KpType.tileSub,
                  ),
                  if (d.languages.isNotEmpty) Text(d.languages.join(', '), style: KpType.help),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        VerifiedLine(text: BookCopy.checked, sub: BookCopy.registered(doctor.council, doctor.registrationNumber)),
      ],
    );
  }
}

/// Today at their place: in till, now seeing, how many are waiting, about how long.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.doctor});
  final DoctorProfile doctor;

  @override
  Widget build(BuildContext context) {
    final t = doctor.row.today;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: const BoxDecoration(
        color: AdColors.ink,
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: AdShadow.deep,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            BookCopy.todayAt(doctor.place.name),
            style: KpType.sectionLabel.copyWith(color: AdColors.paperDim),
            maxLines: 2,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 22,
            runSpacing: 10,
            children: [
              _Big(value: t.nowSeeing?.toString() ?? '–', label: BookCopy.nowSeeingLabel),
              _Big(value: '${t.waiting}', label: 'waiting'),
              _Big(value: t.waiting == 0 ? '0' : '~${t.waitMinutes}', label: 'min wait'),
            ],
          ),
          if (t.inTill != null) ...[
            const SizedBox(height: 10),
            Text(BookCopy.inTill(t.inTill!), style: KpType.help.copyWith(color: AdColors.paperSoft)),
          ],
        ],
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: KpType.ticketDay.copyWith(color: AdColors.white)),
      Text(label, style: KpType.help.copyWith(color: AdColors.paperDim)),
    ],
  );
}

/// The day's tokens, three to a row: the time and its token number; taken ones struck and quiet.
class _Tokens extends StatelessWidget {
  const _Tokens({
    required this.now,
    required this.open,
    required this.tokens,
    required this.failed,
    required this.chosen,
    required this.onRetry,
    required this.onChoose,
  });
  final DateTime now;
  final bool open;
  final List<TokenTime>? tokens;
  final bool failed;
  final TokenTime? chosen;
  final VoidCallback? onRetry;
  final ValueChanged<TokenTime> onChoose;

  @override
  Widget build(BuildContext context) {
    if (!open) return Text(BookCopy.closedThatDay, style: KpType.help);
    if (failed) return CareRetry(text: BookCopy.couldNotLoad, onRetry: onRetry, retryLabel: BookCopy.tryAgain);
    final t = tokens;
    if (t == null) return const SizedBox(height: 60);
    // times already past aren't shown at all; taken ones still to come are, struck
    final shown = [
      for (final x in t)
        if (x.free || x.at.isAfter(now)) x,
    ];
    if (!shown.any((x) => x.free)) return Text(BookCopy.noTimesThatDay, style: KpType.help);
    return LayoutBuilder(
      builder: (context, box) {
        final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
        final per = big ? 2 : 3;
        final w = (box.maxWidth - 10 * (per - 1)) / per;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final x in shown)
              SizedBox(
                width: w,
                child: _TokenChip(token: x, on: chosen?.token == x.token, onTap: x.free ? () => onChoose(x) : null),
              ),
          ],
        );
      },
    );
  }
}

class _TokenChip extends StatelessWidget {
  const _TokenChip({required this.token, required this.on, required this.onTap});
  final TokenTime token;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final taken = onTap == null;
    final time = BookCopy.time(token.at);
    return Semantics(
      button: true,
      selected: on,
      enabled: !taken,
      label: taken ? '$time, ${BookCopy.taken}' : '$time, ${BookCopy.tokenNo(token.token)}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: AnimatedContainer(
          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          constraints: const BoxConstraints(minHeight: 60),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: on
                ? AdColors.vermilion
                : taken
                ? AdColors.lockedFill
                : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            border: Border.all(
              color: on
                  ? AdColors.vermilion
                  : taken
                  ? AdColors.lockedBorder
                  : AdColors.fieldBorder,
              width: 1.5,
            ),
            boxShadow: on ? AdShadow.lift : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  time,
                  style: KpType.slot.copyWith(
                    color: on
                        ? AdColors.white
                        : taken
                        ? AdColors.placeholder
                        : AdColors.ink,
                    decoration: taken ? TextDecoration.lineThrough : null,
                    decorationColor: AdColors.placeholder,
                  ),
                ),
                Text(
                  taken ? BookCopy.taken : BookCopy.tokenNo(token.token),
                  style: KpType.tileDay.copyWith(color: on ? AdColors.white : AdColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Their week: each day, its one or two times, or Closed.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key, required this.hours});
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
