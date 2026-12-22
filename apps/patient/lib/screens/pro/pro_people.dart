// Pro, her patients and herself (plan/deep/11 PLIST, PPAGE, INBOX, WATCH; deep/13 Studio, L13, PROSET, PRONOTE;
// Porcelain 6e), on the live desk. Her patients sorted by who needs her (worse the day after, a review she set that
// came due), each page only what the patient agreed to share (every look in their Who looked), her inbox with red
// flags on top and never a draft for them, the watchlist from the next-morning check-ins, Studio, her profile and what
// reaches her. Messages, drafted replies, Studio's shorts and live, push, eSign and money wait for their services and
// say so.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show VisitStatus, istDay;
import '../../features/pro/pro_desk.dart';
import '../../features/pro/pro_words.dart';
import '../atlas.dart' show ScreenEntry;
import '../kit.dart';
import 'pro_day.dart' show ProBar, readProDay;
import 'pro_kit.dart';

const _part = ProWords.peoplePart;

final List<ScreenEntry> proPeopleScreens = [
  proEntry('PLIST', 'Your patients', (c) => const ProPatients(), part: _part),
  proEntry('PPAGE', 'A patient’s page', (c) => const ProPatientPage(), part: _part),
  proEntry('INBOX', 'Inbox', (c) => const ProInbox(), part: _part),
  proEntry('WATCH', 'Follow-up watchlist', (c) => const ProWatch(), part: _part),
  proEntry('STUDIO', 'Studio', (c) => const ProStudio(), part: _part),
  proEntry('PROSET', 'Your profile and settings', (c) => const ProSettings(), part: _part),
  proEntry('PRONOTE', 'What reaches you', (c) => const ProNotifications(), part: _part),
  proEntry('L13', 'Your desk code', (c) => const ProDeskCode(), part: _part),
];

const liveProPeople = {'PLIST', 'PPAGE', 'INBOX', 'WATCH', 'STUDIO', 'PROSET', 'PRONOTE', 'L13'};

String _who(String name, int? age) => age == null ? name : '$name, $age';

String _answerWord(String? a) => switch (a) {
  'better' => 'Better',
  'same' => 'The same',
  'worse' => 'Worse',
  _ => 'Not answered yet',
};

Tone _answerTone(String? a) => switch (a) {
  'better' => Tone.done,
  'same' => Tone.info,
  'worse' => Tone.warning,
  _ => Tone.waiting,
};

/// Asks a patient to come back sooner (a note with a way to book her), once per visit. Null when it went.
Future<String?> _askBack(BuildContext context, LivePro p, String visitId, String name) async {
  final text = await proAskText(
    context,
    title: 'Ask ${name.split(' ').first} to come back sooner',
    hint: 'Optional, up to 200 letters',
    button: 'Send the note',
    line: 'They get a note in their app with a way to book you. Add a line in your words if you like.',
    lines: 2,
  );
  if (text == null) return 'cancelled';
  final word = await p.desk.askBack(visitId, note: text.isEmpty ? null : text);
  if (word == null) HapticFeedback.lightImpact();
  return word;
}

String _askWord(String word) => switch (word) {
  'asked_already' => 'You’ve asked them already.',
  'visit_not_seen' => 'You can ask once they’ve been seen.',
  'note_length' => 'Keep the note to 200 letters.',
  _ => ProWords.refused(word),
};

// ------------------------------------------------------------------------------------------------------------- PLIST

/// PLIST: who needs her first (worse the day after, a review she set that came due), then everyone, newest first.
class ProPatients extends StatefulWidget {
  const ProPatients({super.key});

  @override
  State<ProPatients> createState() => _ProPatientsState();
}

class _ProPatientsState extends State<ProPatients> {
  late final LivePro _p = proOf(context);
  var _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final r = await _p.desk.patients();
    if (!mounted) return;
    setState(() {
      if (r != null) _p.patients = r;
      _failed = r == null;
    });
  }

  Widget _row(ProPatient x) {
    final today = istDay(clock.now());
    final worse = x.needs.where((n) => n.kind == NeedKind.worse).firstOrNull;
    final due = x.needs.where((n) => n.kind == NeedKind.reviewDue).firstOrNull;
    return ListRow(
      leading: Initial(x.name, size: 40),
      title: _who(x.name, x.age),
      subtitle: [
        if (worse != null) 'Said worse${worse.at == null ? '' : ' ${proAgo(istDay(worse.at!), today)}'}',
        if (due?.due case final d?) 'Your review came due ${proAgo(d, today)}',
        if (worse == null && due == null)
          x.next != null
              ? 'Booked ${proAgo(x.next!.day, today) == 'today' ? 'today' : proDate(x.next!.day)}, token ${x.next!.token}'
              : (x.lastDay == null ? 'Booked with you' : 'Last seen ${proAgo(x.lastDay!, today)}'),
      ].join(' · '),
      below: worse != null
          ? const StatePill('Worse', tone: Tone.warning)
          : (due != null ? const StatePill('Review due', tone: Tone.waiting) : null),
      onTap: () {
        _p.visitId = x.visitId;
        unawaited(proOpen(context, 'PPAGE'));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _p.patients;
    final needs = list?.where((x) => x.needs.isNotEmpty).toList() ?? const <ProPatient>[];
    final rest = list?.where((x) => x.needs.isEmpty).toList() ?? const <ProPatient>[];
    return PorcelainHomeScaffold(
      topLeft: const ProPill('PRO'),
      topRight: GestureDetector(
        onTap: () => proOpen(context, 'P13'),
        child: Semantics(button: true, label: 'Find a patient', child: const ProIcon(RisoGlyph.search, size: 40)),
      ),
      dateLine: Txt.label(
        list == null ? 'Your patients' : '${list.length} ${list.length == 1 ? 'patient' : 'patients'}',
        muted: true,
      ),
      greeting: 'Your patients',
      banner: _failed && list != null ? const OfflinePill(label: ProWords.stale) : null,
      stack: list == null
          ? (_failed ? ProCantReach(onRetry: _read) : const ProSkeleton(label: 'Reading your patients…', cards: 1))
          : needs.isEmpty
          ? PorcelainCard(
              child: Stacked([
                Txt.row(list.isEmpty ? 'No patients yet' : 'Nobody needs you right now'),
                Txt.sub(
                  list.isEmpty
                      ? 'People who book you show here, with only what they choose to share.'
                      : 'Worse check-ins and reviews you set that come due show here first.',
                ),
              ], gap: 4),
            )
          : PorcelainCard(
              hero: true,
              child: Stacked([Txt.label('NEEDS YOU', bold: true, muted: true), for (final x in needs) _row(x)], gap: 8),
            ),
      sections: [
        if (rest.isNotEmpty) Section('Everyone', child: Stacked([for (final x in rest) _row(x)], gap: 8)),
        const SoonCard(
          title: 'Messages and reports switch on soon',
          line: 'Unanswered messages and reports waiting for you will sort here too.',
        ),
      ],
      caughtUp: null,
      bar: const ProBar(1),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- PPAGE

/// PPAGE: one patient, only what they agreed to share with her: their card when shared for today, and their visits with
/// her, each with what she signed and how they were the day after. Every look is in their Who looked.
class ProPatientPage extends StatefulWidget {
  const ProPatientPage({super.key});

  @override
  State<ProPatientPage> createState() => _ProPatientPageState();
}

class _ProPatientPageState extends State<ProPatientPage> {
  late final LivePro _p = proOf(context);
  late final String _id = _p.visitId ?? 'p-kamla';
  var _failed = false;
  String? _line;
  var _asking = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    PatientPage? page;
    try {
      page = await _p.desk.patientPage(_id);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (page != null) _p.pages[_id] = page;
      _failed = page == null;
    });
  }

  Future<void> _ask(PageVisit v, String name) async {
    if (_asking) return;
    setState(() => _asking = true);
    final word = await _askBack(context, _p, v.visitId, name);
    if (!mounted) return;
    setState(() {
      _asking = false;
      if (word != 'cancelled') {
        _line = word == null ? 'Asked. They have a note with a way to book you.' : _askWord(word);
      }
    });
    if (word == null) unawaited(_read());
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final page = _p.pages[_id];
    final today = istDay(clock.now());
    final x = page?.patient;
    final lastSeen = page?.history.where((v) => v.status == VisitStatus.done).firstOrNull;
    return DetailScaffold(
      title: x == null ? 'A patient' : _who(x.name, x.age),
      onBack: () => back(context),
      band: ProBand('Only what they share with you · they see that you looked', fill: c.pro, ink: c.proDeep),
      sections: [
        if (page == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton(label: 'Reading their page…')
        else ...[
          if (_failed) const OfflinePill(label: ProWords.stale),
          if (_line case final l?) Semantics(liveRegion: true, child: Txt.sub(l, color: c.proDeep)),
          PorcelainCard(
            child: Stacked([
              ReadField('Seen by you', x!.visits == 1 ? 'Once' : '${x.visits} times'),
              if (x.next case final n?)
                ReadField(
                  'Next with you',
                  '${proAgo(n.day, today) == 'today' ? 'Today' : proDate(n.day)}, token ${n.token}',
                ),
              if (!x.forSelf) const Txt.caption('Booked by someone who manages their care.'),
            ], gap: 10),
          ),
          if (x.worse && lastSeen != null)
            PorcelainCard(
              color: c.warning,
              child: Stacked([
                Txt.row('Said worse the day after', color: c.warningDeep),
                Txt.sub('They were shown Call 108 first when they said it.', color: c.warningDeep),
                CapsuleButton(
                  label: 'Ask them to come back sooner',
                  busy: _asking,
                  onPressed: _asking ? null : () => _ask(lastSeen, x.name),
                ),
              ], gap: 8),
            ),
          Section(
            'Shared for today',
            child: page.card == null
                ? const Txt.sub(
                    'Nothing shared today. They choose after checking in; saying no never changes their care.',
                  )
                : Stacked([
                    if (page.card!.allergies.isNotEmpty)
                      Txt.row('Allergies: ${page.card!.allergies.join(', ')}', color: c.warningDeep),
                    if (page.card!.conditions.isNotEmpty)
                      Txt.sub('In their words: ${page.card!.conditions.join('; ')}'),
                    if (page.card!.allergies.isEmpty && page.card!.conditions.isEmpty)
                      const Txt.sub('Their card has nothing on it.'),
                  ], gap: 6),
          ),
          Section(
            'With you',
            child: page.history.isEmpty
                ? const Txt.sub('No visits yet.')
                : Stacked([
                    for (final v in page.history)
                      PorcelainCard(
                        child: Stacked([
                          Row(
                            children: [
                              Expanded(
                                child: Txt.label('${proDate(v.day, now: today)} · token ${v.token}', bold: true),
                              ),
                              if (v.followUp) const ProPill('Follow-up'),
                            ],
                          ),
                          if (v.reason case final r?) Txt.sub('“$r”'),
                          if (v.plan case final pl?) ...[
                            for (final m in pl.medicines) Txt.sub('${m.name}: ${m.howToRead}'),
                            if (pl.tests.isNotEmpty) Txt.label('Tests: ${pl.tests.join(', ')}', muted: true),
                            if (pl.advice.isNotEmpty) Txt.label('Advice: ${pl.advice.join('; ')}', muted: true),
                            Txt.caption(pl.opened ? 'They opened your plan.' : 'Your plan isn’t opened yet.'),
                          ] else if (v.status == VisitStatus.missed)
                            const Txt.caption('They didn’t come.'),
                          if (v.checkin != null || v.status == VisitStatus.done)
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Txt.label('The day after', muted: true),
                                StatePill(_answerWord(v.checkin), tone: _answerTone(v.checkin)),
                              ],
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

// ------------------------------------------------------------------------------------------------------------- INBOX

/// INBOX: red flags on top (worse the day after), never with a draft: ask them back sooner. Messages and drafted
/// replies switch on soon.
class ProInbox extends StatefulWidget {
  const ProInbox({super.key});

  @override
  State<ProInbox> createState() => _ProInboxState();
}

class _ProInboxState extends State<ProInbox> {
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
    final w = await _p.desk.watchlist();
    if (!mounted) return;
    setState(() {
      if (w != null) _p.watch = w;
      _failed = w == null;
    });
  }

  Future<void> _ask(WatchRow r) async {
    if (_asking != null) return;
    setState(() => _asking = r.visitId);
    final word = await _askBack(context, _p, r.visitId, r.name);
    if (!mounted) return;
    setState(() {
      _asking = null;
      if (word != 'cancelled') {
        _line = word == null ? 'Asked. ${r.name.split(' ').first} has a note with a way to book you.' : _askWord(word);
      }
    });
    if (word == null) unawaited(_read());
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final w = _p.watch;
    final flags = w?.where((r) => r.worse).toList() ?? const <WatchRow>[];
    final today = istDay(clock.now());
    return PorcelainHomeScaffold(
      topLeft: const ProPill('PRO'),
      topRight: const SizedBox.shrink(),
      dateLine: Txt.label(flags.isEmpty ? 'Nothing urgent' : '${flags.length} to look at first', muted: true),
      greeting: 'Inbox',
      banner: _failed && w != null ? const OfflinePill(label: ProWords.stale) : null,
      stack: w == null
          ? (_failed ? ProCantReach(onRetry: _read) : const ProSkeleton(cards: 1))
          : flags.isEmpty
          ? const PorcelainCard(
              child: Stacked([
                Txt.row('No red flags'),
                Txt.sub('When someone says worse the day after, it lands here first.'),
              ], gap: 4),
            )
          : Stacked([
              for (final r in flags)
                PorcelainCard(
                  hero: true,
                  color: c.warning,
                  child: Stacked([
                    Txt.label('RED FLAG', color: c.warningDeep, bold: true),
                    Txt.title(_who(r.name, r.age)),
                    Txt.sub(
                      'Said worse ${r.answeredAt == null ? 'the day after' : proAgo(istDay(r.answeredAt!), today)}. '
                      'Seen ${proAgo(r.day, today)}${r.reason == null ? '' : ' for “${r.reason}”'}.',
                      color: c.warningDeep,
                    ),
                    Txt.caption(
                      'They were shown Call 108 first. We never draft a reply to a red flag.',
                      color: c.warningDeep,
                    ),
                    if (r.askedBackAt != null)
                      Txt.label(
                        'You asked them back ${proAgo(istDay(r.askedBackAt!), today)}.',
                        color: c.warningDeep,
                        bold: true,
                      )
                    else
                      CapsuleButton(
                        label: 'Ask them to come back sooner',
                        busy: _asking == r.visitId,
                        onPressed: _asking == null ? () => _ask(r) : null,
                      ),
                    TextLink(
                      label: 'Their page',
                      onPressed: () {
                        _p.visitId = r.visitId;
                        unawaited(proOpen(context, 'PPAGE'));
                      },
                    ),
                  ], gap: 8),
                ),
            ], gap: 12),
      sections: [
        if (_line case final l?) Semantics(liveRegion: true, child: Txt.sub(l, color: c.proDeep)),
        ListRow(
          leading: const ProIcon(RisoGlyph.calendar, size: 40),
          title: 'Follow-up watchlist',
          subtitle: w == null ? 'How they were the day after' : '${w.length} from the last 14 days',
          onTap: () => proOpen(context, 'WATCH'),
        ),
        const SoonCard(
          title: 'Messages switch on soon',
          line:
              'Patients will write to you here, and replies will be drafted in your voice for you to edit and send. '
              'Nothing is ever sent without you.',
        ),
      ],
      caughtUp: null,
      bar: ProBar(2, waiting: flags.where((r) => r.askedBackAt == null).length),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- WATCH

/// WATCH: everyone she saw in the last two weeks, by how they were the day after: worse first, then not answered,
/// then the same, then better.
class ProWatch extends StatefulWidget {
  const ProWatch({super.key});

  @override
  State<ProWatch> createState() => _ProWatchState();
}

class _ProWatchState extends State<ProWatch> {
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
    final w = await _p.desk.watchlist();
    if (!mounted) return;
    setState(() {
      if (w != null) _p.watch = w;
      _failed = w == null;
    });
  }

  Future<void> _ask(WatchRow r) async {
    if (_asking != null) return;
    setState(() => _asking = r.visitId);
    final word = await _askBack(context, _p, r.visitId, r.name);
    if (!mounted) return;
    setState(() {
      _asking = null;
      if (word != 'cancelled') _line = word == null ? 'Asked.' : _askWord(word);
    });
    if (word == null) unawaited(_read());
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final w = _p.watch;
    final today = istDay(clock.now());
    return DetailScaffold(
      title: 'Follow-up watchlist',
      onBack: () => back(context),
      sections: [
        const Txt.sub('The morning after a visit, each patient is asked how they are. Their answer, as they gave it.'),
        if (_line case final l?) Semantics(liveRegion: true, child: Txt.sub(l, color: c.proDeep)),
        if (w == null)
          _failed ? ProCantReach(onRetry: _read) : const ProSkeleton()
        else if (w.isEmpty)
          const Txt.sub('Nobody to watch yet. Patients you see show here the next morning.')
        else
          Stacked([
            for (final r in w)
              PorcelainCard(
                color: r.worse ? c.warning : null,
                onTap: () {
                  _p.visitId = r.visitId;
                  unawaited(proOpen(context, 'PPAGE'));
                },
                child: Stacked([
                  Row(
                    children: [
                      Expanded(child: Txt.row(_who(r.name, r.age), color: r.worse ? c.warningDeep : null)),
                      StatePill(_answerWord(r.answer), tone: _answerTone(r.answer)),
                    ],
                  ),
                  Txt.label(
                    'Seen ${proAgo(r.day, today)}${r.reason == null ? '' : ' · “${r.reason}”'}',
                    muted: !r.worse,
                    color: r.worse ? c.warningDeep : null,
                  ),
                  if (r.next case final n?)
                    Txt.caption('Booked again ${proDate(n.day, now: today)}, token ${n.token}.'),
                  if (r.askedBackAt != null)
                    Txt.caption('You asked them back ${proAgo(istDay(r.askedBackAt!), today)}.')
                  else if ((r.worse || r.answer == 'same') && r.next == null)
                    CapsuleButton(
                      label: 'Ask them back sooner',
                      tone: r.worse ? CapsuleTone.ink : CapsuleTone.white,
                      busy: _asking == r.visitId,
                      onPressed: _asking == null ? () => _ask(r) : null,
                    ),
                ], gap: 6),
              ),
          ], gap: 10),
      ],
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ STUDIO

/// STUDIO: her tools for the work around the room (templates, prescriptions, desk code, schedule), and what she'll make
/// for Discover (questions, shorts, live), which switches on soon.
class ProStudio extends StatelessWidget {
  const ProStudio({super.key});

  @override
  Widget build(BuildContext context) => PorcelainHomeScaffold(
    topLeft: const ProPill('PRO'),
    topRight: const SizedBox.shrink(),
    dateLine: const Txt.label('Your tools', muted: true),
    greeting: 'Studio',
    stack: PorcelainCard(
      hero: true,
      child: Stacked([
        ListRow(
          leading: const ProIcon(RisoGlyph.records, size: 40),
          title: 'The pad',
          subtitle: 'Who’s in your room, templates, signed today',
          onTap: () => proOpen(context, 'PAD'),
        ),
        ListRow(
          leading: const ProIcon(RisoGlyph.capsule, size: 40),
          title: 'Templates',
          subtitle: 'Yours only',
          onTap: () => proOpen(context, 'P24'),
        ),
        ListRow(
          leading: const ProIcon(RisoGlyph.check, size: 40),
          title: 'Every prescription',
          subtitle: 'Opened or not',
          onTap: () => proOpen(context, 'P25'),
        ),
      ], gap: 6),
    ),
    sections: [
      Section(
        'Your practice',
        child: Stacked([
          ListRow(title: 'Schedule and hours', onTap: () => proOpen(context, 'SCHED')),
          ListRow(
            title: 'Your desk code',
            subtitle: 'For patients to check in at your desk',
            onTap: () => proOpen(context, 'L13'),
          ),
        ], gap: 8),
      ),
      const SoonCard(
        title: 'Questions, shorts and live switch on soon',
        line:
            'Answer people’s questions, record short videos and go live for Discover. Every one is checked before '
            'it goes out, and nothing ranks you by money.',
      ),
    ],
    caughtUp: null,
    bar: const ProBar(3),
  );
}

// ------------------------------------------------------------------------------------------------------------ PROSET

/// PROSET: her profile as patients see it, her registration (read only), how she practises, her tools, what reaches
/// her; letterhead and eSign, a linked pharmacy and money switch on soon.
class ProSettings extends StatefulWidget {
  const ProSettings({super.key});

  @override
  State<ProSettings> createState() => _ProSettingsState();
}

class _ProSettingsState extends State<ProSettings> {
  late final LivePro _p = proOf(context);

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    try {
      final me = await _p.desk.me();
      final m = await _p.desk.practice();
      if (mounted) {
        setState(() {
          _p.doctor = me ?? _p.doctor;
          _p.practice = m;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final d = _p.doctor;
    final pr = _p.practice?.practice;
    final prof = Profession.from(d?.profession) ?? Profession.doctor;
    final found = specialtiesFrom(d?.qualifications, prof);
    return DetailScaffold(
      title: 'You',
      onBack: () => back(context),
      hero: Row(
        children: [
          Initial(d?.fullName ?? 'Dr', size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Stacked([
              Txt.title(d == null ? 'Your profile' : 'Dr ${d.fullName}'),
              Txt.label(found.map((s) => s.label).join(', '), muted: true),
            ], gap: 2),
          ),
        ],
      ),
      sections: [
        if (d == null) const ProSkeleton(cards: 1),
        Section(
          'What patients see',
          trailing: TextLink(
            label: 'Change',
            onPressed: () async {
              await proOpen(context, 'SCHED-practice');
              await _read();
            },
          ),
          child: pr == null
              ? const Txt.sub('Add your fee, clinic and languages so patients can find you.')
              : Stacked([
                  ReadField('Fee', pr.feeRupees == 0 ? 'Free' : '₹${pr.feeRupees} a visit'),
                  ReadField('Languages', pr.languages.join(', ')),
                  ReadField('Free follow-up', pr.followUpDays == 0 ? 'None' : 'Within ${pr.followUpDays} days'),
                  if (pr.about case final a?) ReadField('About you', a),
                ], gap: 10),
        ),
        if (d != null)
          Section(
            'Your registration',
            child: Stacked([
              ReadField('Council', d.council ?? '—'),
              ReadField('Number', [d.registrationNumber, d.registrationYear].whereType<Object>().join(' · ')),
              ReadField('Degrees', d.qualifications ?? '—'),
              const Txt.caption('Checked again every month. A person changes it if the register does.'),
            ], gap: 10),
          ),
        Section(
          'How you work',
          child: Stacked([
            ListRow(title: 'How you practise', onTap: () => proOpen(context, 'S2')),
            ListRow(title: 'Your tools', onTap: () => proOpen(context, 'S3')),
            ListRow(title: 'What reaches you', onTap: () => proOpen(context, 'PRONOTE')),
            ListRow(title: 'Schedule and hours', onTap: () => proOpen(context, 'SCHED')),
          ], gap: 8),
        ),
        const SoonCard(
          title: 'Letterhead, eSign, a linked pharmacy and money switch on soon',
          line:
              'A legal digital signature needs an eSign provider; payouts need payments. Patients pay at your desk '
              'for now.',
        ),
        Center(
          child: TextLink(label: ProWords.asPatient, onPressed: () => proToPatient(context)),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------------------------------------------------- PRONOTE

/// PRONOTE: what reaches her and when. Red flags always (quiet hours never hold one back); the morning brief at her
/// time; messages, reports and payouts when they switch on. On this phone they show in her Inbox until push is on.
class ProNotifications extends StatefulWidget {
  const ProNotifications({super.key});

  @override
  State<ProNotifications> createState() => _ProNotificationsState();
}

class _ProNotificationsState extends State<ProNotifications> {
  late final LivePro _p = proOf(context);
  late String _brief = _p.doctor?.setup?.briefAt ?? '08:30';
  var _busy = false;
  String? _line;

  static const _times = ['07:00', '07:30', '08:00', '08:30', '09:00', '09:30', '10:00'];

  String _time12(String t) {
    final h = int.parse(t.substring(0, 2)), m = t.substring(3);
    return '${h > 12 ? h - 12 : h}:$m ${h < 12 ? 'am' : 'pm'}';
  }

  Future<void> _set(String t) async {
    if (_busy) return;
    final was = _brief;
    setState(() {
      _brief = t;
      _busy = true;
      _line = null;
    });
    final s = _p.doctor?.setup;
    final word = await _p.desk.saveSetup(
      practises: s?.practises ?? const ['opd'],
      toolsOff: s?.toolsOff ?? const {},
      briefAt: t,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word != null) {
        _brief = was;
        _line = ProWords.refused(word == 'failed' ? null : word);
      } else {
        _line = 'Saved. Your brief is ready from ${_time12(t)}.';
      }
    });
    if (word == null) unawaited(_p.desk.me().then((m) => _p.doctor = m ?? _p.doctor));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: 'What reaches you',
      onBack: () => back(context),
      sections: [
        ToggleRow('Red flags', subtitle: 'Always. Quiet hours never hold one back.', on: true, onChanged: null),
        Section(
          'Your morning brief',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in _times)
                PzChip(
                  _time12(t),
                  key: ValueKey((t, _brief == t)),
                  on: _brief == t,
                  palette: RolePalette(fill: c.pro, deep: c.proDeep, print: c.proDeep),
                  onTap: () => _set(t),
                ),
            ],
          ),
        ),
        if (_line case final l?) Semantics(liveRegion: true, child: Txt.sub(l, color: c.proDeep)),
        const SoonCard(
          title: 'Push to your lock screen switches on soon',
          line:
              'Until then, red flags and your brief wait in Today and your Inbox. Messages, reports and payouts join '
              'when they switch on.',
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- L13

/// L13: her desk code, big, to print at her desk: patients type it in ApneDoctors to check in. It only ever checks
/// people in. Her own booking link and the desk QR need a link domain (soon).
class ProDeskCode extends StatefulWidget {
  const ProDeskCode({super.key});

  @override
  State<ProDeskCode> createState() => _ProDeskCodeState();
}

class _ProDeskCodeState extends State<ProDeskCode> {
  late final LivePro _p = proOf(context);
  var _failed = false;

  @override
  void initState() {
    super.initState();
    if (_p.day?.deskCode == null) {
      unawaited(readProDay(_p, force: true).then((ok) => mounted ? setState(() => _failed = !ok) : null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _p.day?.deskCode ?? _p.practice?.practice?.deskCode;
    final place = _p.day?.placeName ?? _p.practice?.practice?.clinicName ?? '';
    final shown = code == null ? '' : (code.length == 6 ? '${code.substring(0, 4)} · ${code.substring(4)}' : code);
    return DetailScaffold(
      title: 'Your desk code',
      onBack: () => back(context),
      sections: [
        if (code == null)
          _failed
              ? ProCantReach(onRetry: () => readProDay(_p, force: true).then((_) => mounted ? setState(() {}) : null))
              : const ProSkeleton(cards: 1)
        else
          PorcelainCard(
            hero: true,
            child: Stacked([
              if (place.isNotEmpty) Txt.label(place, muted: true),
              const Txt.sub('Checking in? Open ApneDoctors, tap I’m here, and type'),
              Semantics(
                label: 'Desk code ${code.split('').join(' ')}',
                child: ExcludeSemantics(child: Txt.display(shown, tabular: true)),
              ),
              const Txt.caption('It only checks people in. It never shows anyone’s health.'),
            ], gap: 10),
          ),
        if (code != null)
          CapsuleButton(
            label: 'Share it to print',
            tone: CapsuleTone.white,
            onPressed: () {
              final save = LiveWorld.read(context)?.save;
              final text =
                  '${place.isEmpty ? '' : '$place\n'}Checking in? Open ApneDoctors, tap I’m here, and type $code.';
              if (save != null) unawaited(save(ShareText(text)));
            },
          ),
        const SoonCard(
          title: 'Your booking link and desk QR switch on soon',
          line: 'They need ApneDoctors’ link domain. Patients find you in the app by distance and wait until then.',
        ),
      ],
    );
  }
}
