// Pro, the day (plan/deep/11 P5, MBRIEF, PBRIEF, SCHED; Porcelain 6e), on the live desk. Today is the queue with one
// tap to call the next patient in, the morning brief from her own records (worse the day after, a plan not opened, doses
// kept: counts, never a verdict), each patient's brief before they come in, here for patients, the desk code, pausing
// new bookings, and her practice and hours. Cache-first: what was read last shows at once, a skeleton only the first
// time, and "Showing what was read last" when the desk can't be reached.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart';
import '../../features/pad/rx.dart';
import '../../features/pro/practice.dart';
import '../../features/pro/pro.dart' show ProField;
import '../../features/pro/pro_desk.dart';
import '../../features/pro/pro_words.dart';
import '../atlas.dart' show ScreenEntry;
import '../kit.dart';
import 'pro_kit.dart';

const _part = ProWords.dayPart;

final List<ScreenEntry> proDayScreens = [
  proEntry('P5', 'Today', (c) => const ProToday(), part: _part),
  proEntry('MBRIEF', 'Morning brief', (c) => const ProMorningBrief(), part: _part),
  proEntry('PBRIEF', 'Patient brief', (c) => const ProPatientBrief(), part: _part),
  proEntry('SCHED', 'Schedule and hours', (c) => const ProSchedule(), part: _part),
  proEntry('SCHED-practice', 'Your practice', (c) => const ProPracticeEdit(), part: _part),
  proEntry('SCHED-hours', 'Your hours', (c) => const ProHoursEdit(), part: _part),
];

const liveProDay = {'P5', 'MBRIEF', 'PBRIEF', 'SCHED', 'SCHED-practice', 'SCHED-hours'};

/// Pro's bar: Today, Patients, the Assistant orb, Inbox, Studio (money lives in the profile).
const proTabs = [
  BarTab(RisoGlyph.today, 'Today'),
  BarTab(RisoGlyph.fam, 'Patients'),
  BarTab(RisoGlyph.bell, 'Inbox'),
  BarTab(RisoGlyph.discover, 'Studio'),
];

const _tabIds = ['P5', 'PLIST', 'INBOX', 'STUDIO'];

/// The bar on every Pro home; the orb opens her assistant (her data only), which switches on soon.
class ProBar extends StatelessWidget {
  const ProBar(this.current, {super.key, this.waiting = 0});
  final int current;
  final int waiting;

  @override
  Widget build(BuildContext context) => PorcelainBar(
    tabs: proTabs,
    current: current,
    orbLabel: 'Assistant',
    waiting: waiting,
    onTab: (i) {
      if (i != current) proGo(context, _tabIds[i]);
    },
    onAsk: () => showPorcelainSheet<void>(
      context,
      title: 'Your assistant',
      builder: (context) => const Stacked([
        Txt.sub(
          'It will read only your own patients, as they share them, and draft for you to check. It never sends, '
          'signs or decides anything clinical.',
        ),
        SoonCard(title: 'Switches on soon', line: 'It needs a private AI service that doesn’t keep what it reads.'),
      ], gap: 12),
    ),
  );
}

String _statusWord(VisitStatus s) => switch (s) {
  VisitStatus.booked => 'Booked',
  VisitStatus.checkedIn => 'Here',
  VisitStatus.called => 'Called in',
  VisitStatus.inRoom => 'With you',
  VisitStatus.done => 'Seen',
  VisitStatus.missed => 'Didn’t come',
  VisitStatus.cancelled => 'Cancelled',
};

Tone _statusTone(VisitStatus s) => switch (s) {
  VisitStatus.checkedIn => Tone.now,
  VisitStatus.called || VisitStatus.inRoom => Tone.info,
  VisitStatus.done => Tone.done,
  VisitStatus.missed || VisitStatus.cancelled => Tone.error,
  VisitStatus.booked => Tone.waiting,
};

String _who(String name, int? age) => age == null ? name : '$name, $age';

/// Reads the day (and the brief and the verified entry once): false when the desk can't be reached.
Future<bool> readProDay(LivePro p, {bool force = false}) async {
  final at = p.dayAt;
  if (!force && at != null && clock.now().difference(at) < const Duration(seconds: 20)) return true;
  try {
    final day = await p.desk.day(istDay(clock.now()));
    p
      ..day = day
      ..dayAt = clock.now();
    p.doctor ??= await p.desk.me();
    p.brief = await p.desk.brief() ?? p.brief;
    if (p.practice == null) {
      try {
        p.practice = await p.desk.practice();
      } catch (_) {}
    }
    return true;
  } catch (_) {
    return false;
  }
}

// ---------------------------------------------------------------------------------------------------------------- P5

/// P5: Today. The next patient on top with one tap to call them in; the morning brief; the queue; here for patients;
/// the desk code; pause new bookings. Reads again every 20 seconds while open and when the app comes back.
class ProToday extends StatefulWidget {
  const ProToday({super.key});

  @override
  State<ProToday> createState() => _ProTodayState();
}

class _ProTodayState extends State<ProToday> with WidgetsBindingObserver {
  late final LivePro _p = proOf(context);
  Timer? _tick;
  Timer? _here;
  var _failed = false;
  String? _busy;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _p.changes.addListener(_changed);
    unawaited(_read(force: _p.day == null));
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => _read(force: true));
    if (_p.online) _startHere();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _p.changes.removeListener(_changed);
    _tick?.cancel();
    _here?.cancel();
    if (_p.online) unawaited(_p.desk.here(false));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_read(force: true));
      if (_p.online) _startHere();
    } else if (state == AppLifecycleState.paused) {
      // leaving the app: away at once, never "here" while it isn't open
      _here?.cancel();
      if (_p.online) unawaited(_p.desk.here(false));
    }
  }

  void _startHere() {
    _here?.cancel();
    unawaited(_p.desk.here(true));
    _here = Timer.periodic(const Duration(minutes: 1), (_) => _p.desk.here(true));
  }

  void _changed() => unawaited(_read(force: true));

  Future<void> _read({bool force = false}) async {
    final ok = await readProDay(_p, force: force);
    if (mounted) setState(() => _failed = !ok);
  }

  Future<void> _advance(DayVisit v, VisitStatus to) async {
    if (_busy != null) return;
    setState(() {
      _busy = v.id;
      _wrong = null;
    });
    final word = await _p.desk.advance(v.id, to);
    if (!mounted) return;
    if (word == null) HapticFeedback.lightImpact();
    await _read(force: true);
    if (!mounted) return;
    setState(() {
      _busy = null;
      _wrong = word == null
          ? null
          : (word == 'not_yet' ? 'Wait until their time to mark that.' : ProWords.refused(word));
    });
    _p.onChanged?.call();
  }

  void _brief(DayVisit v) {
    _p.visitId = v.id;
    unawaited(proOpen(context, 'PBRIEF'));
  }

  Future<void> _pad(DayVisit v) async {
    _p.visitId = v.id;
    await proOpen(context, 'P12');
    await _read(force: true);
  }

  Future<void> _pause() async {
    final day = _p.day;
    final paused = day?.pausedUntil;
    final until = await showPorcelainSheet<(bool, DateTime?)>(
      context,
      title: paused == null ? 'Pause new bookings' : 'New bookings are paused',
      builder: (context) {
        final tomorrow = istDay(clock.now())
            .add(const Duration(days: 1, hours: 6))
            .subtract(const Duration(hours: 5, minutes: 30));
        return Stacked([
          const Txt.sub('Everyone already booked keeps their token. Nobody new can book until then.'),
          if (paused == null) ...[
            CapsuleButton(
              label: 'For an hour',
              expand: true,
              onPressed: () => Navigator.of(context).pop((true, clock.now().add(const Duration(hours: 1)))),
            ),
            CapsuleButton(
              label: 'Until tomorrow morning',
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => Navigator.of(context).pop((true, tomorrow)),
            ),
          ] else
            CapsuleButton(
              label: 'Take bookings again',
              expand: true,
              onPressed: () => Navigator.of(context).pop((true, null)),
            ),
        ], gap: 10);
      },
    );
    if (until == null || !mounted) return;
    final word = await _p.desk.pause(until.$2);
    await _read(force: true);
    if (mounted && word != null) setState(() => _wrong = ProWords.refused(word));
  }

  String _pausedLine(DateTime? u) {
    if (u == null) return 'Everyone booked keeps their token.';
    final same = istDay(u) == istDay(clock.now());
    return 'Until ${proTime(u)}${same ? '' : ', ${proDate(istDay(u))}'}';
  }

  Widget _next(DayVisit v) {
    final c = Porcelain.of(context).colors;
    final b = _p.brief?.patients.where((x) => x.visitId == v.id).firstOrNull;
    final busy = _busy == v.id;
    final (String label, VisitStatus to)? main = switch (v.status) {
      VisitStatus.booked || VisitStatus.checkedIn => ('Call in', VisitStatus.called),
      VisitStatus.called => ('Start the consult', VisitStatus.inRoom),
      VisitStatus.inRoom => ('Seen', VisitStatus.done),
      _ => null,
    };
    final mayMiss = v.status != VisitStatus.inRoom && !v.startsAt.isAfter(clock.now());
    return PorcelainCard(
      hero: true,
      child: Stacked([
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Txt.label('Token ${v.token} · ${proTime(v.startsAt)}', color: c.proDeep, bold: true),
            StatePill(_statusWord(v.status), tone: _statusTone(v.status)),
          ],
        ),
        Txt.title(_who(v.visitorName, v.visitorAge)),
        if (v.reason case final r?) Txt.sub('“$r”'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (v.followUp) const ProPill('Follow-up'),
            if (v.shared) const ProPill('Shared their card today'),
            if (b?.worse ?? false) const StatePill('Worse the day after last time', tone: Tone.warning),
          ],
        ),
        if (main case (final label, final to))
          CapsuleButton(label: label, busy: busy, expand: true, onPressed: busy ? null : () => _advance(v, to)),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CapsuleButton(label: 'Brief', tone: CapsuleTone.white, onPressed: () => _brief(v)),
            if (v.status == VisitStatus.inRoom || v.status == VisitStatus.called)
              CapsuleButton(
                label: v.plan == 'draft' ? 'Back to the prescription' : 'Write prescription',
                tone: CapsuleTone.white,
                onPressed: () => _pad(v),
              ),
          ],
        ),
        if (mayMiss)
          TextLink(label: 'They didn’t come', onPressed: busy ? () {} : () => _advance(v, VisitStatus.missed)),
      ], gap: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final day = _p.day;
    final doctor = _p.doctor;
    final name = doctor?.fullName ?? '';
    final last = name.split(' ').where((w) => w.isNotEmpty).lastOrNull ?? '';
    final h = indiaTime(clock.now()).hour;
    final hello = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
    final visits = day?.visits ?? const <DayVisit>[];
    DayVisit? next;
    for (final s in [VisitStatus.inRoom, VisitStatus.called, VisitStatus.checkedIn, VisitStatus.booked]) {
      next ??= visits.where((v) => v.status == s).firstOrNull;
    }
    final seen = visits.where((v) => v.status == VisitStatus.done).length;
    final open = visits.where((v) => v.status.open).length;
    final brief = _p.brief;
    final worse = brief?.worse.length ?? 0;
    final practiceReady = _p.practice?.ready ?? true;
    return PorcelainHomeScaffold(
      topLeft: Row(
        children: [
          const ProPill('PRO'),
          const SizedBox(width: 8),
          Flexible(
            child: Txt.label(day?.placeName.isNotEmpty ?? false ? day!.placeName : 'ApneDoctors Pro', muted: true),
          ),
        ],
      ),
      topRight: GestureDetector(
        onTap: () => proOpen(context, 'PROSET'),
        child: Semantics(button: true, label: 'Your profile', child: Initial(name.isEmpty ? 'Dr' : name, size: 40)),
      ),
      dateLine: Txt.label(dayLine(indiaTime(clock.now())), muted: true),
      greeting: last.isEmpty ? hello : '$hello, Dr $last',
      banner: _failed && day != null ? const OfflinePill(label: ProWords.stale) : null,
      stack: day == null
          ? (_failed
                ? ProCantReach(onRetry: () => _read(force: true))
                : const ProSkeleton(label: 'Reading your day…', cards: 1))
          : next == null
          ? PorcelainCard(
              child: Stacked([
                Txt.row(visits.isEmpty ? 'Nobody booked today' : 'Everyone’s been seen'),
                Txt.sub(
                  visits.isEmpty ? 'Patients book your free times; they show here as they do.' : '$seen seen today.',
                ),
              ], gap: 4),
            )
          : _next(next),
      sections: [
        if (_wrong case final w?) proWrong(context, w),
        if (!practiceReady)
          PorcelainCard(
            color: c.warning,
            onTap: () => proOpen(context, 'SCHED'),
            child: Stacked([
              Txt.row('Patients can’t find you yet', color: c.warningDeep),
              Txt.sub(PracticeCopy.notReady, color: c.warningDeep),
            ], gap: 4),
          ),
        if (brief != null)
          ListRow(
            leading: const ProIcon(RisoGlyph.sun, size: 40),
            title: 'Your morning brief',
            subtitle: ['${brief.patients.length} today', if (worse > 0) '$worse worse since you saw them'].join(' · '),
            onTap: () => proOpen(context, 'MBRIEF'),
          ),
        if (visits.isNotEmpty)
          Section(
            'Today’s queue',
            trailing: Txt.label(
              '$seen of ${visits.length - visits.where((v) => v.status == VisitStatus.cancelled).length} seen',
              muted: true,
            ),
            child: Stacked([
              for (final v in visits)
                if (v.status != VisitStatus.cancelled)
                  ListRow(
                    title: '${v.token}. ${_who(v.visitorName, v.visitorAge)}',
                    subtitle: [
                      proTime(v.startsAt),
                      if (v.followUp) 'Follow-up',
                      if (v.runningLate) 'Running late',
                    ].join(' · '),
                    below: StatePill(_statusWord(v.status), tone: _statusTone(v.status)),
                    onTap: () => _brief(v),
                  ),
            ], gap: 8),
          ),
        Section(
          'At your desk',
          child: Stacked([
            ToggleRow(
              'Here for patients',
              key: ValueKey(_p.online),
              subtitle: _p.online
                  ? 'Patients see you’re in. Away when you leave the app.'
                  : 'Turn on when you’re seeing patients.',
              on: _p.online,
              onChanged: (v) {
                setState(() => _p.online = v);
                if (v) {
                  _startHere();
                } else {
                  _here?.cancel();
                  unawaited(_p.desk.here(false));
                }
              },
            ),
            if (day?.deskCode case final code?)
              PorcelainCard(
                onTap: () => proOpen(context, 'L13'),
                child: Row(
                  children: [
                    Expanded(
                      child: Stacked([
                        Txt.label('Your desk code', muted: true),
                        Txt.title(
                          code.length == 6 ? '${code.substring(0, 4)} · ${code.substring(4)}' : code,
                          tabular: true,
                        ),
                        const Txt.caption('Patients type it at your desk to check in. It only checks people in.'),
                      ], gap: 2),
                    ),
                  ],
                ),
              ),
            ListRow(
              title: day?.pausedUntil == null ? 'Pause new bookings' : 'New bookings paused',
              subtitle: _pausedLine(day?.pausedUntil),
              onTap: _pause,
            ),
            ListRow(
              title: 'Schedule and hours',
              subtitle: '$open still to come',
              onTap: () => proOpen(context, 'SCHED'),
            ),
          ], gap: 8),
        ),
      ],
      caughtUp: null,
      bar: const ProBar(0),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ MBRIEF

/// MBRIEF: today's patients in token order, each with what changed since she last saw them, from her own records
/// only, and anyone who said worse this week on top. Counts and facts, never a verdict or a suggestion.
class ProMorningBrief extends StatefulWidget {
  const ProMorningBrief({super.key});

  @override
  State<ProMorningBrief> createState() => _ProMorningBriefState();
}

class _ProMorningBriefState extends State<ProMorningBrief> {
  late final LivePro _p = proOf(context);
  var _failed = false;
  String? _asking;
  String? _line;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final b = await _p.desk.brief();
    if (!mounted) return;
    setState(() {
      if (b != null) _p.brief = b;
      _failed = b == null;
    });
  }

  Future<void> _askBack(BriefWorse w) async {
    if (_asking != null) return;
    setState(() => _asking = w.visitId);
    final word = await _p.desk.askBack(w.visitId);
    await _read();
    if (!mounted) return;
    setState(() {
      _asking = null;
      _line = word == null
          ? 'Asked. ${w.name.split(' ').first} has a note with a way to book you.'
          : ProWords.refused(word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final b = _p.brief;
    final today = istDay(clock.now());
    return DetailScaffold(
      title: 'Morning brief',
      onBack: () => back(context),
      sections: [
        if (b == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton(label: 'Reading your brief…')
        else ...[
          if (_failed) const OfflinePill(label: ProWords.stale),
          Txt.sub('${dayLine(b.day)} · from your own records only.'),
          if (_line case final l?) Semantics(liveRegion: true, child: Txt.sub(l, color: c.proDeep)),
          if (b.worse.isNotEmpty)
            Section(
              'Said worse the day after',
              child: Stacked([
                for (final w in b.worse)
                  PorcelainCard(
                    color: c.warning,
                    child: Stacked([
                      Txt.row(w.name, color: c.warningDeep),
                      Txt.label(
                        'Seen ${proAgo(w.day, today)}${w.answeredAt != null ? ' · said worse ${proAgo(istDay(w.answeredAt!), today)}' : ''}',
                        color: c.warningDeep,
                      ),
                      if (w.askedBackAt != null)
                        Txt.label('You asked them back ${proAgo(istDay(w.askedBackAt!), today)}.', color: c.warningDeep)
                      else
                        CapsuleButton(
                          label: 'Ask them to come back sooner',
                          busy: _asking == w.visitId,
                          onPressed: _asking == null ? () => _askBack(w) : null,
                        ),
                    ], gap: 8),
                  ),
              ], gap: 10),
            ),
          Section(
            'Today, in token order',
            child: b.patients.isEmpty
                ? const Txt.sub('Nobody booked yet today.')
                : Stacked([
                    for (final x in b.patients)
                      PorcelainCard(
                        onTap: () {
                          _p.visitId = x.visitId;
                          unawaited(proOpen(context, 'PBRIEF'));
                        },
                        child: Stacked([
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Txt.label(
                                '${x.token} · ${x.startsAt == null ? '' : proTime(x.startsAt!)}',
                                color: c.proDeep,
                                bold: true,
                              ),
                              StatePill(_statusWord(x.status), tone: _statusTone(x.status)),
                            ],
                          ),
                          Txt.row(_who(x.name, x.age)),
                          if (x.reason case final r?) Txt.sub('“$r”'),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ProPill(x.lastDay == null ? 'New to you' : 'Last seen ${proAgo(x.lastDay!, today)}'),
                              if (x.worse) const StatePill('Worse the day after', tone: Tone.warning),
                              if (x.unopened) const StatePill('Your last plan not opened', tone: Tone.waiting),
                            ],
                          ),
                          if (x.doses case final d?)
                            Txt.caption(
                              'Doses in the 14 days before: ${d.taken} of ${d.due} marked taken'
                              '${d.skipped > 0 ? ', ${d.skipped} skipped' : ''}${d.open > 0 ? ', ${d.open} not marked' : ''}.',
                            ),
                        ], gap: 6),
                      ),
                  ], gap: 10),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ PBRIEF

/// PBRIEF: one patient before they come in: their words, their card only as shared for today, the last visit with her
/// and how they were the day after, the doses kept. Call in, write the prescription, or open their page.
class ProPatientBrief extends StatefulWidget {
  const ProPatientBrief({super.key});

  @override
  State<ProPatientBrief> createState() => _ProPatientBriefState();
}

class _ProPatientBriefState extends State<ProPatientBrief> {
  late final LivePro _p = proOf(context);
  late final String _id = _p.visitId ?? 'v2';
  Brief? _b;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final b = await _p.desk.pad.brief(_id);
    if (!mounted) return;
    setState(() {
      _b = b ?? _b;
      _failed = b == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final b = _b;
    final today = istDay(clock.now());
    final v = _p.day?.visits.where((x) => x.id == _id).firstOrNull;
    return DetailScaffold(
      title: b == null ? 'Patient brief' : 'Token ${b.token}',
      onBack: () => back(context),
      hero: b == null
          ? null
          : Stacked([
              Txt.title(_who(b.name, b.age)),
              if (b.reason case final r?) Txt.sub('“$r”') else const Txt.sub('They didn’t write why they’re coming.'),
            ], gap: 6),
      sections: [
        if (b == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton(label: 'Reading their brief…')
        else ...[
          Section(
            'Shared for today',
            child: b.shared
                ? Stacked([
                    if (b.allergies.isNotEmpty)
                      PorcelainCard(
                        color: c.warning,
                        child: Txt.row('Allergies: ${b.allergies.join(', ')}', color: c.warningDeep),
                      ),
                    if (b.conditions.isNotEmpty) Txt.sub('In their words: ${b.conditions.join('; ')}'),
                    if (b.allergies.isEmpty && b.conditions.isEmpty) const Txt.sub('Their card has nothing on it.'),
                  ], gap: 8)
                : const Txt.sub(
                    'Nothing shared for today. They choose after checking in, and it never changes their place.',
                  ),
          ),
          Section(
            'Last time with you',
            child: b.lastDay == null
                ? const Txt.sub('New to you.')
                : Stacked([
                    Txt.row('${proAgo(b.lastDay!, today)[0].toUpperCase()}${proAgo(b.lastDay!, today).substring(1)}'),
                    if (b.lastReason case final r?) Txt.sub('“$r”'),
                    if (b.lastMedicines.isNotEmpty) Txt.sub('Your plan: ${b.lastMedicines.join(', ')}'),
                    if (b.lastCheckin case final a?)
                      a == 'worse'
                          ? const StatePill('Said worse the day after', tone: Tone.warning)
                          : Txt.label('The day after: ${a == 'better' ? 'better' : 'the same'}', muted: true),
                    if (b.taking case final t?)
                      Txt.caption(
                        'Doses since: ${t.taken} of ${t.due} marked taken${t.skipped > 0 ? ', ${t.skipped} skipped' : ''}.',
                      ),
                  ], gap: 6),
          ),
          TextLink(label: 'Their page', onPressed: () => proOpen(context, 'PPAGE')),
        ],
      ],
      action: v == null
          ? null
          : switch (v.status) {
              VisitStatus.booked || VisitStatus.checkedIn => dock('Call in', () async {
                await _p.desk.advance(v.id, VisitStatus.called);
                await readProDay(_p, force: true);
                if (context.mounted) back(context);
              }),
              VisitStatus.called || VisitStatus.inRoom => dock('Write prescription', () => proOpen(context, 'P12')),
              _ => null,
            },
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- SCHED

/// SCHED: today as a time column (each token a white card), her hours by weekday, her practice, both changed here.
class ProSchedule extends StatefulWidget {
  const ProSchedule({super.key});

  @override
  State<ProSchedule> createState() => _ProScheduleState();
}

class _ProScheduleState extends State<ProSchedule> {
  late final LivePro _p = proOf(context);
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final m = await _p.desk.practice();
      final ok = await readProDay(_p, force: true);
      if (mounted) {
        setState(() {
          _p.practice = m;
          _failed = !ok;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final m = _p.practice;
    final visits = _p.day?.visits.where((v) => v.status != VisitStatus.cancelled).toList() ?? const <DayVisit>[];
    return DetailScaffold(
      title: 'Schedule and hours',
      onBack: () => back(context),
      sections: [
        if (m == null && _failed) ProCantReach(onRetry: _read),
        if (m == null && !_failed) const ProSkeleton(label: 'Reading your schedule…'),
        if (_failed && m != null) const OfflinePill(label: ProWords.stale),
        Section(
          'Today',
          child: visits.isEmpty
              ? const Txt.sub('Nobody booked today.')
              : Stacked([
                  for (final v in visits)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 72, child: Txt.label(proTime(v.startsAt), muted: true, tabular: true)),
                        Expanded(
                          child: PorcelainCard(
                            child: Row(
                              children: [
                                Expanded(child: Txt.row('${v.token}. ${v.visitorName}')),
                                StatePill(_statusWord(v.status), tone: _statusTone(v.status)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                ], gap: 8),
        ),
        if (m != null) ...[
          Section(
            'Your hours',
            trailing: TextLink(
              label: 'Change',
              onPressed: () async {
                await proOpen(context, 'SCHED-hours');
                await _read();
              },
            ),
            child: m.hours.isEmpty
                ? Txt.sub(PracticeCopy.noHours, color: c.warningDeep)
                : Stacked([
                    for (var d = 1; d <= 7; d++)
                      Row(
                        children: [
                          SizedBox(width: 110, child: Txt.label(weekdays[d - 1], muted: true)),
                          Expanded(
                            child: Txt.label(
                              [
                                for (final h in m.hours)
                                  if (h.weekday == d) '${clock12(h.starts)}–${clock12(h.ends)}',
                              ].join(', ').ifEmpty('Closed'),
                            ),
                          ),
                        ],
                      ),
                  ], gap: 6),
          ),
          Section(
            'Your practice',
            trailing: TextLink(
              label: 'Change',
              onPressed: () async {
                await proOpen(context, 'SCHED-practice');
                await _read();
              },
            ),
            child: m.practice == null
                ? Txt.sub(PracticeCopy.notReady, color: c.warningDeep)
                : Stacked([
                    Txt.row(m.practice!.clinicName),
                    Txt.sub('${m.practice!.address}, ${m.practice!.city} ${m.practice!.pincode}'),
                    Txt.label(
                      [
                        m.practice!.feeRupees == 0 ? 'Free' : '₹${m.practice!.feeRupees} a visit',
                        '${m.practice!.visitMinutes} min',
                        PracticeCopy.followUpDays(m.practice!.followUpDays) == 'None'
                            ? 'No free follow-up'
                            : 'Free follow-up ${PracticeCopy.followUpDays(m.practice!.followUpDays).toLowerCase()}',
                      ].join(' · '),
                      muted: true,
                    ),
                    const Txt.caption(ProWords.neverRanked),
                  ], gap: 4),
          ),
        ],
      ],
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// SCHED-practice: what patients see before they book (the server's own rules on each field).
class ProPracticeEdit extends StatefulWidget {
  const ProPracticeEdit({super.key});

  @override
  State<ProPracticeEdit> createState() => _ProPracticeEditState();
}

class _ProPracticeEditState extends State<ProPracticeEdit> {
  late final LivePro _p = proOf(context);
  late final Practice? _was = _p.practice?.practice;
  late final _ctrl = {for (final f in practiceFields) f.key: TextEditingController(text: _initial(f))};
  late final Set<String> _langs = {...?_was?.languages};
  late int _minutes = _was?.visitMinutes ?? 15;
  late int _follow = _was?.followUpDays ?? 0;
  final _wrong = <String, String>{};
  var _busy = false;
  String? _line;

  String _initial(ProField f) => switch (f.key) {
    'fee_rupees' => _was == null ? '' : '${_was.feeRupees}',
    'clinic_name' => _was?.clinicName ?? '',
    'address' => _was?.address ?? '',
    'city' => _was?.city ?? '',
    'pincode' => _was?.pincode ?? '',
    'room' => _was?.room ?? '',
    'about' => _was?.about ?? '',
    _ => '',
  };

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final wrong = <String, String>{
      for (final f in practiceFields) f.key: ?f.check(_ctrl[f.key]!.text),
      if (_langs.isEmpty) 'languages': 'Choose at least one.',
    };
    if (wrong.isNotEmpty) {
      HapticFeedback.lightImpact();
      setState(() {
        _wrong
          ..clear()
          ..addAll(wrong);
        _line = 'Check what’s marked below.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _line = null;
      _wrong.clear();
    });
    String? t(String k) => _ctrl[k]!.text.trim().isEmpty ? null : _ctrl[k]!.text.trim();
    final r = await _p.desk.savePractice(
      Practice(
        feeRupees: int.parse(_ctrl['fee_rupees']!.text.trim()),
        clinicName: t('clinic_name')!,
        address: t('address')!,
        city: t('city')!,
        pincode: t('pincode')!,
        about: t('about'),
        languages: [
          for (final l in practiceLanguages)
            if (_langs.contains(l)) l,
        ],
        visitMinutes: _minutes,
        department: _was?.department ?? 'general',
        followUpDays: _follow,
        room: t('room'),
        facilities: _was?.facilities ?? const [],
      ),
    );
    if (!mounted) return;
    switch (r) {
      case PracticeSaved():
        HapticFeedback.lightImpact();
        proDone(context);
      case PracticeRefused(:final word, :final what):
        setState(() {
          _busy = false;
          if (what != null) {
            _wrong[what] = practiceFields.where((f) => f.key == what).firstOrNull?.rule ?? ProWords.refused(word);
          }
          _line = ProWords.refused(word == 'failed' ? null : word);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep);
    return FlowStepScaffold(
      question: 'Your practice',
      line: PracticeCopy.practiceLede,
      onBack: () => back(context),
      body: Stacked([
        if (_line case final l?) proWrong(context, l),
        for (final f in practiceFields)
          Stacked([
            Txt.label(f.label, muted: true),
            PzInput(
              hint: f.hint,
              controller: _ctrl[f.key],
              lines: f.lines,
              keyboardType: f.digits ? TextInputType.number : TextInputType.text,
              onChanged: (_) => setState(() => _wrong.remove(f.key)),
            ),
            if (_wrong[f.key] case final w?) proWrong(context, w),
          ], gap: 6),
        const Txt.label(PracticeCopy.languages, muted: true),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final l in practiceLanguages)
              PzChip(
                l,
                key: ValueKey((l, _langs.contains(l))),
                on: _langs.contains(l),
                palette: pal,
                onTap: () => setState(() {
                  _langs.contains(l) ? _langs.remove(l) : _langs.add(l);
                  _wrong.remove('languages');
                }),
              ),
          ],
        ),
        if (_wrong['languages'] case final w?) proWrong(context, w),
        const Txt.label(PracticeCopy.visit, muted: true),
        Wrap(
          spacing: 8,
          children: [
            for (final m in visitLengths)
              PzChip(
                PracticeCopy.minutes(m),
                key: ValueKey((m, _minutes == m)),
                on: _minutes == m,
                palette: pal,
                onTap: () => setState(() => _minutes = m),
              ),
          ],
        ),
        const Txt.label(PracticeCopy.followUp, muted: true),
        Wrap(
          spacing: 8,
          children: [
            for (final d in const [0, 3, 7, 14])
              PzChip(
                PracticeCopy.followUpDays(d),
                key: ValueKey((d, _follow == d)),
                on: _follow == d,
                palette: pal,
                onTap: () => setState(() => _follow = d),
              ),
          ],
        ),
      ], gap: 14),
      action: dock('Save', _busy ? null : _save, busy: _busy),
    );
  }
}

/// SCHED-hours: each weekday closed, or a morning and an evening, a quarter hour at a time (the server's own rule).
class ProHoursEdit extends StatefulWidget {
  const ProHoursEdit({super.key});

  @override
  State<ProHoursEdit> createState() => _ProHoursEditState();
}

class _ProHoursEditState extends State<ProHoursEdit> {
  late final LivePro _p = proOf(context);
  late List<HoursRange> _hours = [...?_p.practice?.hours];
  var _busy = false;
  String? _line;

  int get _visit => _p.practice?.practice?.visitMinutes ?? 15;

  List<HoursRange> _day(int d) => [
    for (final h in _hours)
      if (h.weekday == d) h,
  ]..sort((a, b) => a.starts.compareTo(b.starts));

  void _set(int d, List<HoursRange> ranges) => setState(() {
    _hours = [
      for (final h in _hours)
        if (h.weekday != d) h,
      ...ranges,
    ];
    _line = null;
  });

  Future<void> _save() async {
    if (_busy) return;
    if (hoursProblem(_hours, _visit) case final d?) {
      HapticFeedback.lightImpact();
      setState(
        () =>
            _line = '${weekdays[d - 1]}: each time needs at least one visit ($_visit min), and the two can’t overlap.',
      );
      return;
    }
    setState(() => _busy = true);
    final r = await _p.desk.saveHours(_hours);
    if (!mounted) return;
    switch (r) {
      case PracticeSaved():
        HapticFeedback.lightImpact();
        proDone(context);
      case PracticeRefused(:final word):
        setState(() {
          _busy = false;
          _line = ProWords.refused(word == 'failed' ? null : word);
        });
    }
  }

  Widget _stepper(String label, int value, ValueChanged<int> to) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      label: label,
      value: clock12(value),
      increasedValue: clock12((value + 15).clamp(0, 23 * 60 + 45)),
      decreasedValue: clock12((value - 15).clamp(0, 23 * 60 + 45)),
      onIncrease: () => to((value + 15).clamp(0, 23 * 60 + 45)),
      onDecrease: () => to((value - 15).clamp(0, 23 * 60 + 45)),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => to((value - 15).clamp(0, 23 * 60 + 45)),
              child: Txt.row('−', color: c.proDeep),
            ),
            const SizedBox(width: 10),
            Txt.label(clock12(value), tabular: true, bold: true),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => to((value + 15).clamp(0, 23 * 60 + 45)),
              child: Txt.row('+', color: c.proDeep),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: 'Your hours',
    line: PracticeCopy.hoursLede,
    onBack: () => back(context),
    body: Stacked([
      if (_line case final l?) proWrong(context, l),
      for (var d = 1; d <= 7; d++)
        PorcelainCard(
          child: Stacked([
            ToggleRow(
              weekdays[d - 1],
              key: ValueKey((d, _day(d).isNotEmpty)),
              on: _day(d).isNotEmpty,
              subtitle: _day(d).isEmpty ? PracticeCopy.closed : null,
              onChanged: (v) => _set(d, v ? [HoursRange(d, 9 * 60, 13 * 60)] : const []),
            ),
            for (final (i, h) in _day(d).indexed)
              Wrap(
                spacing: 16,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _stepper(
                    'From',
                    h.starts,
                    (v) => _set(d, [for (final (j, x) in _day(d).indexed) j == i ? x.copyWith(starts: v) : x]),
                  ),
                  _stepper(
                    'To',
                    h.ends,
                    (v) => _set(d, [for (final (j, x) in _day(d).indexed) j == i ? x.copyWith(ends: v) : x]),
                  ),
                  if (i == 1) TextLink(label: 'Remove', onPressed: () => _set(d, [_day(d).first])),
                ],
              ),
            if (_day(d).length == 1)
              TextLink(
                label: 'Add an evening',
                onPressed: () => _set(d, [_day(d).first, HoursRange(d, 17 * 60, 20 * 60)]),
              ),
          ], gap: 8),
        ),
      if (_day(1).isNotEmpty)
        TextLink(
          label: 'Same as Monday, Tuesday to Saturday',
          onPressed: () => setState(() {
            final mon = _day(1);
            _hours = [
              for (final h in _hours)
                if (h.weekday == 1 || h.weekday == 7) h,
              for (var d = 2; d <= 6; d++)
                for (final h in mon) HoursRange(d, h.starts, h.ends),
            ];
          }),
        ),
    ], gap: 12),
    action: dock('Save', _busy ? null : _save, busy: _busy),
  );
}
