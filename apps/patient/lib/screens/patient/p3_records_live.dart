// Your records in the real app (plan/deep/06-tests-and-records.md), on the live services: the same drawn screens as the
// atlas with the person's own visits, papers, vaccines and readings. We copy; we never interpret: every value exactly as
// it was typed from the paper, with the lab's own range and mark, and no words of ours about what it means. Visits come
// from booking, which is live; papers, vaccines and readings from the records service, and while the account can't keep
// those yet every screen says so plainly ("switches on soon"), never an error and never a sample. Each read shows the
// last good one at once (cache-first) and says so when the account can't be reached.
import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/book/book.dart' show BookCopy, Person, Visit, VisitStatus, istDay;
import '../../features/card/card.dart' show EmergencyCard;
import '../../features/pro/pro.dart' show PickedDoc;
import '../../features/records/records.dart';
import '../kit.dart';

/// The records holder of the real app; these screens are only built inside one.
LiveRecords _recOf(BuildContext context) => LiveWorld.read(context)!.records!;

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "2 December 2026".
String _long(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "2 Dec 2026".
String _short(DateTime d) => '${d.day} ${_months[d.month - 1].substring(0, 3)} ${d.year}';

/// "Sep 2026", under a dot.
String _monthYear(DateTime d) => '${_months[d.month - 1].substring(0, 3)} ${d.year}';

String _first(String name) => name.trim().split(' ').first;

/// A new paper's or vaccine's id, made on the phone so a retry never keeps it twice.
String _newId() {
  final r = math.Random.secure();
  String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
}

/// Each kind of paper's mark: a report wears mint, a prescription the Now peach, a scan sky.
(RisoGlyph, PorcelainKind?) _mark(RecordKind k) => switch (k) {
  RecordKind.report => (RisoGlyph.tube, PorcelainKind.report),
  RecordKind.prescription => (RisoGlyph.capsule, PorcelainKind.now),
  RecordKind.scan => (RisoGlyph.records, PorcelainKind.visit),
  _ => (RisoGlyph.records, null),
};

/// "Lab marked low": the lab's own mark, in its words.
String? _flagWord(String? f) => switch (f) {
  'low' => 'low',
  'high' => 'high',
  _ => null,
};

/// Opens a records screen on top and, when it closes, tells [then] (to read again).
Future<void> _open(BuildContext context, String id, VoidCallback then) async {
  await GoRouter.of(context).push<Object?>('/s/$id');
  then();
}

Future<T?> _soft<T>(Future<T> f) async {
  try {
    return await f;
  } catch (_) {
    return null;
  }
}

/// A yes before something goes for good.
Future<bool> _sure(BuildContext context, {required String title, required String line, required String yes}) async =>
    await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (context) => Stacked([
        Txt.sub(line),
        CapsuleButton(label: yes, onPressed: () => Navigator.of(context).pop(true), expand: true),
        CapsuleButton(
          label: RecordsCopy.notNow,
          tone: CapsuleTone.white,
          onPressed: () => Navigator.of(context).pop(false),
          expand: true,
        ),
      ], gap: 12),
    ) ??
    false;

const _staleLine = 'Can’t reach ApneDoctors. Showing what was read last.';

/// What keeping papers says while the account can't keep them yet. Nothing here is a sample.
const _soonTitle = 'Papers, vaccines and readings switch on soon';
const _soonLine =
    'Your visits are here already. Keeping the papers you add, your vaccines and your readings switches on soon.';

// ---------------------------------------------------------------------------------------------------------- reading

/// What a records screen got: the records view (null when it couldn't be read and nothing was kept), the visits from
/// booking, and whether something shown is from the last read.
class _Seen {
  const _Seen(this.v, this.visits, {required this.stale});
  final RecordsView? v;
  final List<Visit> visits;
  final bool stale;
}

/// What every records screen reads: the last good read shown at once, read again quietly; Try again only when nothing
/// was ever read. With [visits], booking's visits and the people you manage are read too (the thread, one visit).
class _Read extends StatefulWidget {
  const _Read({required this.skeleton, required this.builder, this.visits = false});

  final Widget skeleton;
  final bool visits;
  final Widget Function(BuildContext context, _Seen seen, Future<void> Function() again) builder;

  @override
  State<_Read> createState() => _ReadState();
}

class _ReadState extends State<_Read> {
  late final LiveRecords _r = _recOf(context);
  var _stale = false;
  var _failed = false;

  /// Whose records the last read was for (a switch to someone you manage reads again).
  Object? _readFor = const Object();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final who = _r.personId;
    final got = await Future.wait<Object?>([
      _r.service.view(personId: who),
      widget.visits ? _soft(_r.book.visits()) : Future<Object?>.value(),
      widget.visits ? _soft(_r.book.people()) : Future<Object?>.value(),
    ]);
    if (!mounted || who != _r.personId) return;
    final v = got[0] as RecordsView?;
    if (v != null) _r.kept[who] = v;
    if (got[1] case final List<Visit> x) _r.visits = x;
    if (got[2] case final List<Person> p) _r.people = p;
    setState(() {
      _readFor = who;
      final has = _r.kept[who] != null || (widget.visits && _r.visits != null);
      _failed = !has;
      _stale = (v == null && _r.kept[who] != null) || (widget.visits && got[1] == null && _r.visits != null);
    });
  }

  Future<void> _again() {
    setState(() {});
    return _load();
  }

  @override
  Widget build(BuildContext context) {
    final v = _r.kept[_r.personId];
    final visits = _r.visits;
    if (v == null && !(widget.visits && visits != null)) {
      if (_failed && _readFor == _r.personId) {
        return PlainPage(
          children: [
            _CantReach(
              onRetry: () {
                setState(() => _failed = false);
                _load();
              },
            ),
          ],
        );
      }
      return widget.skeleton;
    }
    return widget.builder(context, _Seen(v, visits ?? const [], stale: _stale), _again);
  }
}

class _CantReach extends StatelessWidget {
  const _CantReach({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Stacked([
    const OfflinePill(label: 'Can’t reach ApneDoctors right now.'),
    const Txt.sub(RecordsCopy.couldNotLoad),
    CapsuleButton(label: RecordsCopy.tryAgain, tone: CapsuleTone.white, onPressed: onRetry),
  ], gap: 12);
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({this.label, this.seed = 0});

  final String? label;
  final int seed;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: label,
      child: Column(children: [for (var i = 0; i < 3; i++) SkeletonRow(seed: seed + i)]),
    ),
  );
}

Widget _skeleton(BuildContext context, String title, String label) => DetailScaffold(
  title: title,
  onBack: () => back(context),
  sections: [
    _CardSkeleton(label: label),
    const SizedBox(height: 14),
    const _CardSkeleton(seed: 3),
  ],
);

/// A page for a screen whose keeping isn't switched on in the account yet.
Widget _soonPage(BuildContext context, String title) => DetailScaffold(
  title: title,
  onBack: () => back(context),
  sections: const [SoonCard(title: _soonTitle, line: _soonLine)],
);

/// A choice that shows what's picked, kept in step with the screen's own state.
Widget _choice(
  String label, {
  required bool on,
  required VoidCallback onTap,
  PorcelainKind kind = PorcelainKind.report,
}) => PzChip(label, key: ValueKey((label, on)), on: on, kind: kind, onTap: onTap);

/// A label above what it names, so nothing squeezes at large text.
Widget _pair(String label, String value) => Stacked([Txt.label(label, muted: true), Txt.row(value)], gap: 2);

/// Whose records, for a title: "Your", "Ba’s".
String _whose(LiveRecords r) {
  final id = r.personId;
  if (id == null) return 'Your';
  final p = r.people.where((x) => x.id == id).firstOrNull;
  return p == null ? 'Their' : '${_first(p.name)}’s';
}

/// The visits of whoever's records are open.
List<Visit> _visitsOf(LiveRecords r, List<Visit> all) => [
  for (final x in all)
    if (r.personId == null ? x.forSelf : x.personId == r.personId) x,
];

// ---------------------------------------------------------------------------------------------------- R1 the thread

/// R1: everything kept for you on one thread, newest first, by month: the visits you were seen at (booking), the papers
/// you added and the vaccines given. Each row says where it came from. People you manage have their own, through you.
class LiveRecordsHome extends StatefulWidget {
  const LiveRecordsHome({super.key});

  @override
  State<LiveRecordsHome> createState() => _LiveRecordsHomeState();
}

class _LiveRecordsHomeState extends State<LiveRecordsHome> {
  ThreadKind? _only;

  @override
  Widget build(BuildContext context) => _Read(
    visits: true,
    skeleton: _skeleton(context, 'Your records', 'Reading your records'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final c = Porcelain.of(context).colors;
      final v = s.v;
      final on = v?.on ?? false;
      final all = thread(v ?? RecordsView(today: istDay(clock.now())), _visitsOf(r, s.visits));
      final shown = [
        for (final i in all)
          if (_only == null || i.kind == _only) i,
      ];
      final me = LiveWorld.read(context)?.me.first ?? '';
      final whose = _whose(r);

      // newest month first, as the thread comes
      final months = <(int, int), List<ThreadItem>>{};
      for (final i in shown) {
        (months[(i.day.year, i.day.month)] ??= []).add(i);
      }

      Widget row(ThreadItem i) {
        final day = '${i.day.day} ${_months[i.day.month - 1].substring(0, 3)}';
        switch (i.kind) {
          case ThreadKind.visit:
            return kindRow(
              i.title,
              sub: [i.sub, day].where((x) => x.isNotEmpty).join(' · '),
              glyph: RisoGlyph.ticket,
              kind: PorcelainKind.visit,
              onTap: () {
                r.visitId = i.visit!.id;
                _open(context, 'R2', again);
              },
            );
          case ThreadKind.paper:
            final p = i.paper!;
            final (glyph, kind) = _mark(p.kind);
            return kindRow(
              i.title,
              sub: [
                i.sub,
                if (p.values.isNotEmpty) '${p.values.length} value${p.values.length == 1 ? '' : 's'}',
                day,
              ].where((x) => x.isNotEmpty).join(' · '),
              glyph: glyph,
              kind: kind,
              onTap: () {
                r.paperId = p.id;
                _open(context, 'REPORT-self', again);
              },
            );
          case ThreadKind.vaccine:
            return kindRow(
              i.title,
              sub: [i.sub, day].where((x) => x.isNotEmpty).join(' · '),
              glyph: RisoGlyph.vaccine,
              kind: PorcelainKind.visit,
              onTap: () => _open(context, 'R5', again),
            );
        }
      }

      final due = v?.vaccines.where((x) => !x.done).length ?? 0;
      final latest = v?.readings.firstOrNull;
      return DetailScaffold(
        title: '$whose records',
        onBack: () => back(context),
        topRight: CapsuleButton(
          label: 'Search',
          icon: RisoGlyph.search,
          tone: CapsuleTone.white,
          onPressed: () => _open(context, 'R3', again),
        ),
        hero: Stacked([
          Txt.sub(
            r.personId == null
                ? 'Your visits, the papers you keep and your vaccines, newest first.'
                : 'Everything kept for ${whose.replaceAll('’s', '')}, through you.',
            muted: true,
          ),
          if (on)
            Wrapped([
              CapsuleButton(
                label: RecordsCopy.addPaper,
                icon: RisoGlyph.plus,
                onPressed: () => _open(context, 'R4', again),
              ),
            ]),
        ], gap: 10),
        sections: [
          if (s.stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
          if (r.people.isNotEmpty) ...[
            Wrapped([
              _choice(
                me.isEmpty ? 'You' : 'You, $me',
                on: r.personId == null,
                onTap: () {
                  if (r.personId == null) return;
                  r.personId = null;
                  again();
                },
              ),
              for (final p in r.people)
                _choice(
                  _first(p.name),
                  on: r.personId == p.id,
                  kind: PorcelainKind.fam,
                  onTap: () {
                    if (r.personId == p.id) return;
                    r.personId = p.id;
                    again();
                  },
                ),
            ]),
            const SizedBox(height: 14),
          ],
          if (v != null && !v.on) ...[const SoonCard(title: _soonTitle, line: _soonLine), const SizedBox(height: 14)],
          if (v == null) ...[
            InfoCard(
              title: 'Your papers couldn’t be read just now',
              lines: const ['Your visits are below. Check your connection, then try again.'],
              footer: CapsuleButton(label: RecordsCopy.tryAgain, tone: CapsuleTone.white, onPressed: again),
            ),
            const SizedBox(height: 14),
          ],
          if (all.isEmpty)
            PorcelainCard(
              child: Stacked([
                Center(
                  child: ACircle(size: 96, ring: c.mint, child: const RisoIcon(RisoGlyph.records, size: 44)),
                ),
                const Txt.title('Nothing here yet', center: true),
                Txt.sub(
                  on
                      ? 'Your visits show up here after you’re seen. Add a paper report any time; it files itself by '
                            'its date.'
                      : 'Your visits show up here after you’re seen.',
                  center: true,
                  muted: true,
                ),
                if (on)
                  CapsuleButton(
                    label: RecordsCopy.addPaper,
                    icon: RisoGlyph.plus,
                    onPressed: () => _open(context, 'R4', again),
                    expand: true,
                  ),
                const Txt.caption(RecordsCopy.abha, center: true),
              ], gap: 12),
            )
          else ...[
            // kinds to pick from only when there's more than visits to keep
            if (on) ...[
              Wrapped([
                for (final (label, kind) in const [
                  ('All', null),
                  ('Visits', ThreadKind.visit),
                  ('Papers', ThreadKind.paper),
                  ('Vaccines', ThreadKind.vaccine),
                ])
                  _choice(label, on: _only == kind, onTap: () => setState(() => _only = kind)),
              ]),
              const SizedBox(height: 6),
            ],
            if (shown.isEmpty) const Txt.sub('Nothing of this kind yet.', muted: true),
            for (final MapEntry(key: (y, m), value: items) in months.entries)
              Section('${_months[m - 1]} $y', child: ListCard(children: [for (final i in items) row(i)])),
          ],
          Section(
            'Also',
            child: ListCard(
              children: [
                if (on) ...[
                  kindRow(
                    RecordsCopy.vaccines,
                    sub: due == 0 ? null : '$due due',
                    glyph: RisoGlyph.vaccine,
                    kind: PorcelainKind.visit,
                    onTap: () => _open(context, 'R5', again),
                  ),
                  kindRow(
                    'Readings',
                    sub: latest == null ? null : 'Latest ${latest.kind.label.toLowerCase()} ${latest.text}',
                    glyph: RisoGlyph.pressure,
                    onTap: () => _open(context, 'M9', again),
                  ),
                ],
                if (r.personId == null)
                  kindRow(
                    'Your health ID',
                    sub: 'From your emergency card',
                    glyph: RisoGlyph.lock,
                    onTap: () {
                      _open(context, 'R9', again);
                    },
                  ),
                kindRow(
                  'Letters from your doctors',
                  sub: 'Referrals and certificates, as signed',
                  glyph: RisoGlyph.records,
                  kind: PorcelainKind.report,
                  onTap: () => to(context, 'R14'),
                ),
                kindRow(
                  'Who looked',
                  sub: 'Every doctor who opened your page',
                  glyph: RisoGlyph.lock,
                  onTap: () {
                    to(context, 'R8');
                  },
                ),
                kindRow(
                  'Ask your records',
                  glyph: RisoGlyph.chat,
                  trailing: StatePill('Soon', tone: Tone.info),
                  onTap: () => to(context, 'ASKREC'),
                ),
                kindRow(
                  'Send reports in',
                  sub: 'Forward a lab’s email or PDF',
                  glyph: RisoGlyph.records,
                  trailing: StatePill('Soon', tone: Tone.info),
                  onTap: () => to(context, 'SEND'),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------- R3 search

/// R3: search the way you remember it: a season ("monsoon"), a month, a kind ("visits"), or any word inside a paper,
/// its values too. What was understood is said back.
class LiveSearch extends StatefulWidget {
  const LiveSearch({super.key});

  @override
  State<LiveSearch> createState() => _LiveSearchState();
}

class _LiveSearchState extends State<LiveSearch> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _try(String words) {
    _q.text = words;
    _q.selection = TextSelection.collapsed(offset: words.length);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => _Read(
    visits: true,
    skeleton: _skeleton(context, RecordsCopy.searchLabel, 'Reading your records'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final items = thread(s.v ?? RecordsView(today: istDay(clock.now())), _visitsOf(r, s.visits));
      final q = _q.text.trim();
      final u = understand(q);
      final found = q.isEmpty ? const <ThreadItem>[] : search(items, u);
      return PlainPage(
        title: RecordsCopy.searchLabel,
        children: [
          PzInput(
            controller: _q,
            hint: 'The way you remember it',
            icon: RisoGlyph.search,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Wrapped([
            for (final w in const ['Last monsoon', 'Summer', 'Visits', 'Vaccines'])
              _choice(w, on: q.toLowerCase() == w.toLowerCase(), onTap: () => _try(w)),
          ]),
          const SizedBox(height: 16),
          if (q.isEmpty)
            const Txt.sub(RecordsCopy.searchHint, muted: true)
          else ...[
            Txt.caption(RecordsCopy.understood(u)),
            const SizedBox(height: 10),
            if (found.isEmpty)
              const Txt.sub(RecordsCopy.noMatch, muted: true)
            else
              ListCard(
                children: [
                  for (final i in found)
                    kindRow(
                      i.title,
                      sub: [i.sub, _short(i.day)].where((x) => x.isNotEmpty).join(' · '),
                      glyph: switch (i.kind) {
                        ThreadKind.visit => RisoGlyph.ticket,
                        ThreadKind.vaccine => RisoGlyph.vaccine,
                        ThreadKind.paper => _mark(i.paper!.kind).$1,
                      },
                      kind: switch (i.kind) {
                        ThreadKind.paper => _mark(i.paper!.kind).$2,
                        _ => PorcelainKind.visit,
                      },
                      onTap: () {
                        switch (i.kind) {
                          case ThreadKind.visit:
                            r.visitId = i.visit!.id;
                            _open(context, 'R2', again);
                          case ThreadKind.paper:
                            r.paperId = i.paper!.id;
                            _open(context, 'REPORT-self', again);
                          case ThreadKind.vaccine:
                            _open(context, 'R5', again);
                        }
                      },
                    ),
                ],
              ),
          ],
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------- R2 one visit

/// R2: one visit as it happened, from booking: the token, the room, seen, the plan signed; then its plan, its papers
/// from that day, and the same doctor again.
class LiveOneVisit extends StatelessWidget {
  const LiveOneVisit({super.key});

  @override
  Widget build(BuildContext context) => _Read(
    visits: true,
    skeleton: _skeleton(context, 'One visit', 'Reading this visit'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final x = s.visits.where((v) => v.id == r.visitId).firstOrNull;
      if (x == null) {
        return DetailScaffold(
          title: 'One visit',
          onBack: () => back(context),
          sections: const [Txt.sub('This visit isn’t in your records any more.', muted: true)],
        );
      }
      final day = istDay(x.startsAt);
      final papers = [
        for (final p in s.v?.records ?? const <PaperRecord>[])
          if (p.on == day) p,
      ];
      final book = LiveWorld.read(context)?.book;
      final seen = x.status == VisitStatus.done;
      return DetailScaffold(
        title: 'Visit, ${day.day} ${_months[day.month - 1]}',
        onBack: () => back(context),
        hero: Stacked([
          Txt.title('Dr ${x.doctor.fullName}'),
          Txt.sub(
            [
              x.doctor.department?.label ?? x.doctor.speciality,
              x.place.name,
              'token ${x.token}',
            ].whereType<String>().where((w) => w.isNotEmpty).join(' · '),
            muted: true,
          ),
          if (!x.forSelf) Txt.label('For ${x.visitorName}', muted: true),
        ], gap: 4),
        sections: [
          if (s.stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
          Timeline([
            TimelineItem('Token ${x.token}', '${BookCopy.date(x.startsAt)}, ${BookCopy.time(x.startsAt)}'),
            if (x.shared)
              const TimelineItem('Your card, shared for that day', 'Only that doctor', kind: PorcelainKind.later),
            if (x.inRoomAt case final t?) TimelineItem('In the room', BookCopy.time(t)),
            if (seen) const TimelineItem('Seen', 'Kept in your records'),
            if (x.plan == 'signed')
              const TimelineItem('Prescription signed', 'In the doctor’s own words', kind: PorcelainKind.now),
          ]),
          const SizedBox(height: 16),
          if (x.plan == 'signed' && book != null) ...[
            CapsuleButton(
              label: 'Your plan',
              icon: RisoGlyph.capsule,
              onPressed: () {
                book.following = x;
                to(context, 'V13');
              },
              expand: true,
            ),
            const SizedBox(height: 10),
          ],
          if (papers.isNotEmpty)
            Section(
              'Papers from that day',
              child: ListCard(
                children: [
                  for (final p in papers)
                    kindRow(
                      p.title,
                      sub: [?p.place, ?p.doctor].join(' · '),
                      glyph: _mark(p.kind).$1,
                      kind: _mark(p.kind).$2,
                      onTap: () {
                        r.paperId = p.id;
                        _open(context, 'REPORT-self', again);
                      },
                    ),
                ],
              ),
            ),
          if (book != null)
            CapsuleButton(
              label: 'See Dr ${_first(x.doctor.fullName)} again',
              tone: CapsuleTone.white,
              onPressed: () {
                book
                  ..startOver()
                  ..doctorId = x.doctor.id;
                to(context, 'F5');
              },
              expand: true,
            ),
        ],
      );
    },
  );
}

// ------------------------------------------------------------------------------------------- R4 add a paper as printed

class _ValueRow {
  final name = TextEditingController();
  final value = TextEditingController();
  final unit = TextEditingController();
  final range = TextEditingController();
  String? flag;

  bool get empty => [name, value, unit, range].every((c) => c.text.trim().isEmpty);
  bool get whole => name.text.trim().isNotEmpty && value.text.trim().isNotEmpty;

  RecordValue get kept => RecordValue(
    name: name.text.trim(),
    value: value.text.trim(),
    unit: unit.text.trim(),
    range: range.text.trim(),
    flag: flag,
  );

  void dispose() {
    for (final c in [name, value, unit, range]) {
      c.dispose();
    }
  }
}

/// R4: a paper report, kept as printed. You type what it says (the camera's reading waits for a private endpoint); its
/// photos go to your own private folder and only you can open them. We copy; we never read it for meaning.
class LiveAddPaper extends StatefulWidget {
  const LiveAddPaper({super.key});

  @override
  State<LiveAddPaper> createState() => _LiveAddPaperState();
}

class _LiveAddPaperState extends State<LiveAddPaper> {
  final _id = _newId();
  final _name = TextEditingController();
  final _place = TextEditingController();
  final _doctor = TextEditingController();
  final _rows = <_ValueRow>[];
  final _photos = <PickedDoc>[];
  var _kind = RecordKind.report;
  DateTime? _on;
  var _busy = false;
  String? _bad;

  @override
  void dispose() {
    for (final c in [_name, _place, _doctor]) {
      c.dispose();
    }
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pick({required bool photo}) async {
    final picker = _recOf(context).picker;
    final d = photo ? await picker.takePhoto() : await picker.chooseFile();
    if (d == null || !mounted) return;
    setState(() {
      _bad = d.mime == null ? RecordsCopy.notAllowed : (d.size > 10 * 1024 * 1024 ? RecordsCopy.tooBig : null);
      if (_bad == null && _photos.length < 5) _photos.add(d);
    });
  }

  Future<void> _save(DateTime today) async {
    if (_busy) return;
    final half = _rows.where((r) => !r.empty && !r.whole);
    final why = _name.text.trim().length < 2
        ? RecordsCopy.needName
        : half.isNotEmpty
        ? 'Each value needs its name and its number, as printed.'
        : null;
    if (why != null) return setState(() => _bad = why);
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _bad = null;
    });
    final r = _recOf(context);
    final files = <String>[];
    for (final (i, p) in _photos.indexed) {
      final path = await r.service.upload(_id, i + 1, p.name, p.bytes);
      if (!mounted) return;
      if (path == null) {
        return setState(() {
          _busy = false;
          _bad = RecordsCopy.notSaved;
        });
      }
      files.add(path);
    }
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final wrong = await r.service.saveRecord(
      PaperRecord(
        id: _id,
        personId: r.personId,
        kind: _kind,
        title: _name.text.trim(),
        place: opt(_place),
        doctor: opt(_doctor),
        on: _on ?? today,
        values: [
          for (final x in _rows)
            if (x.whole) x.kept,
        ],
        files: files,
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = switch (wrong) {
        null => null,
        RecordsService.off => 'Keeping papers switches on soon. Nothing was saved.',
        _ => RecordsCopy.notSaved,
      };
    });
    if (wrong == null) {
      HapticFeedback.mediumImpact();
      Navigator.of(context).maybePop(true);
    }
  }

  @override
  Widget build(BuildContext context) => _Read(
    skeleton: _skeleton(context, RecordsCopy.addPaper, 'Getting ready'),
    builder: (context, s, again) {
      final v = s.v!;
      if (!v.on) return _soonPage(context, RecordsCopy.addPaper);
      final c = Porcelain.of(context).colors;
      final today = v.today;
      final on = _on ?? today;
      DateTime shift(int days) => DateTime.utc(on.year, on.month, on.day + days);
      DateTime month(int by) {
        final m = DateTime.utc(on.year, on.month + by, 1);
        final last = DateTime.utc(m.year, m.month + 1, 0).day;
        return DateTime.utc(m.year, m.month, math.min(on.day, last));
      }

      void move(DateTime d) => setState(() => _on = d.isAfter(today) ? today : d);
      final whose = _whose(_recOf(context));
      return PlainPage(
        title: RecordsCopy.addPaper,
        // what's wrong sits just above the button, where it's seen, however long the form
        action: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_bad case final b?)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(liveRegion: true, child: Txt.sub(b, color: c.warningDeep, center: true)),
              ),
            dock(RecordsCopy.save, _busy ? null : () => _save(today), busy: _busy),
          ],
        ),
        children: [
          Txt(
            whose == 'Your' ? RecordsCopy.addWhy : 'For ${whose.replaceAll('’s', '')}. ${RecordsCopy.addWhy}',
            muted: true,
          ),
          const SizedBox(height: 18),
          Stacked([
            Txt.label('What is it', muted: true),
            Wrapped([
              for (final k in RecordKind.values)
                _choice(k.label, on: _kind == k, onTap: () => setState(() => _kind = k)),
            ]),
            PzInput(
              controller: _name,
              hint: '${RecordsCopy.nameField}: ${RecordsCopy.nameHint}',
              icon: RisoGlyph.records,
            ),
            PzInput(controller: _place, hint: RecordsCopy.placeField),
            PzInput(controller: _doctor, hint: RecordsCopy.doctorField),
            Txt.label(RecordsCopy.dateAsk, muted: true),
            PorcelainCard(
              child: Stacked([
                Semantics(liveRegion: true, child: Txt.title(_long(on), center: true, tabular: true)),
                Wrapped([
                  CapsuleButton(label: 'A day earlier', tone: CapsuleTone.white, onPressed: () => move(shift(-1))),
                  CapsuleButton(
                    label: 'A day later',
                    tone: CapsuleTone.white,
                    onPressed: on == today ? null : () => move(shift(1)),
                  ),
                  CapsuleButton(label: 'A month earlier', tone: CapsuleTone.white, onPressed: () => move(month(-1))),
                  if (on != today) CapsuleButton(label: 'Today', tone: CapsuleTone.white, onPressed: () => move(today)),
                ]),
              ], gap: 12),
            ),
          ], gap: 12),
          Section(
            'Photos',
            trailing: Txt.label('${_photos.length} of 5', muted: true, tabular: true),
            child: Stacked([
              if (_photos.isNotEmpty)
                ListCard(
                  children: [
                    for (final (i, p) in _photos.indexed)
                      ListRow(
                        title: p.name.toLowerCase().endsWith('.pdf') ? 'PDF ${i + 1}' : 'Photo ${i + 1}',
                        subtitle: '${(p.size / 1024).ceil()} KB · only you can open it',
                        leading: const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
                        chevron: false,
                        trailing: TextLink(label: 'Remove', onPressed: () => setState(() => _photos.removeAt(i))),
                      ),
                  ],
                ),
              if (_photos.length < 5)
                Wrapped([
                  CapsuleButton(
                    label: RecordsCopy.addPhoto,
                    tone: CapsuleTone.white,
                    onPressed: () => _pick(photo: true),
                  ),
                  CapsuleButton(
                    label: RecordsCopy.addFile,
                    tone: CapsuleTone.white,
                    onPressed: () => _pick(photo: false),
                  ),
                ]),
              const Txt.caption(RecordsCopy.photosWhy),
              const Txt.caption('Reading a paper for you switches on soon. For now, type what’s printed.'),
            ], gap: 10),
          ),
          Section(
            'Values, as printed',
            child: Stacked([
              const Txt.caption(RecordsCopy.valuesWhy),
              for (final (i, row) in _rows.indexed)
                PorcelainCard(
                  key: ObjectKey(row),
                  child: Stacked([
                    PzInput(controller: row.name, hint: '${RecordsCopy.valueName}, as printed'),
                    PzInput(
                      controller: row.value,
                      hint: RecordsCopy.valueValue,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    PzInput(controller: row.unit, hint: '${RecordsCopy.valueUnit}: g/dL, mg/dL'),
                    PzInput(controller: row.range, hint: '${RecordsCopy.valueRange}: 12.0–15.0'),
                    Wrapped([
                      for (final (label, flag) in const [
                        ('No mark', null),
                        ('Lab marked low', 'low'),
                        ('Lab marked high', 'high'),
                      ])
                        _choice(label, on: row.flag == flag, onTap: () => setState(() => row.flag = flag)),
                    ]),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextLink(
                        label: 'Remove this value',
                        onPressed: () => setState(() => _rows.removeAt(i).dispose()),
                      ),
                    ),
                  ], gap: 10),
                ),
              CapsuleButton(
                label: RecordsCopy.addValue,
                icon: RisoGlyph.plus,
                tone: CapsuleTone.white,
                onPressed: () => setState(() => _rows.add(_ValueRow())),
                expand: true,
              ),
            ], gap: 12),
          ),
        ],
      );
    },
  );
}

// --------------------------------------------------------------------------------------- REPORT-self a paper as printed

/// A paper as printed: every value exactly as typed from it, with the lab's range and the lab's own mark, and no word of
/// ours about what any of it means. Its photos open for a minute; a test kept more than once opens over the years.
class LivePaper extends StatefulWidget {
  const LivePaper({super.key});

  @override
  State<LivePaper> createState() => _LivePaperState();
}

class _LivePaperState extends State<LivePaper> {
  String? _photoBad;
  var _deleting = false;
  String? _deleteBad;

  Future<void> _photo(String path) async {
    final r = _recOf(context);
    final link = await r.service.photoLink(path);
    if (!mounted) return;
    setState(
      () => _photoBad = link == null ? 'That photo couldn’t open. Check your connection, then try again.' : null,
    );
    if (link != null) await LiveWorld.read(context)?.save(OpenLink(Uri.parse(link)));
  }

  Future<void> _delete(PaperRecord p) async {
    final yes = await _sure(
      context,
      title: 'Delete this paper?',
      line: RecordsCopy.deleteWhy,
      yes: RecordsCopy.deleteYes,
    );
    if (!yes || !mounted) return;
    setState(() {
      _deleting = true;
      _deleteBad = null;
    });
    final r = _recOf(context);
    final wrong = await r.service.deleteRecord(p.id);
    if (!mounted) return;
    if (wrong == null) {
      final v = r.kept[r.personId];
      if (v != null) {
        r.kept[r.personId] = RecordsView(
          today: v.today,
          records: [
            for (final x in v.records)
              if (x.id != p.id) x,
          ],
          vaccines: v.vaccines,
          readings: v.readings,
        );
      }
      HapticFeedback.mediumImpact();
      Navigator.of(context).maybePop(true);
      return;
    }
    setState(() {
      _deleting = false;
      _deleteBad = 'That didn’t delete. Check your connection, then try again.';
    });
  }

  @override
  Widget build(BuildContext context) => _Read(
    skeleton: _skeleton(context, 'Your paper', 'Reading this paper'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final c = Porcelain.of(context).colors;
      final v = s.v!;
      final p = v.records.where((x) => x.id == r.paperId).firstOrNull;
      if (p == null) {
        return DetailScaffold(
          title: 'Your paper',
          onBack: () => back(context),
          sections: const [Txt.sub('This paper isn’t in your records any more.', muted: true)],
        );
      }
      final (_, kind) = _mark(p.kind);
      String key(String n) => n.trim().toLowerCase();
      final counts = <String, int>{};
      for (final x in v.records) {
        for (final n in {for (final y in x.values) key(y.name)}) {
          counts[n] = (counts[n] ?? 0) + 1;
        }
      }
      final again2 = [
        for (final x in p.values)
          if ((counts[key(x.name)] ?? 0) > 1) x.name,
      ];
      return DetailScaffold(
        title: p.kind.label,
        onBack: () => back(context),
        hero: Stacked([
          Align(
            alignment: Alignment.centerLeft,
            child: KindPill(label: p.kind.label, palette: (kind ?? PorcelainKind.later).palette(c)),
          ),
          Txt.title(p.title),
          Txt.sub([?p.place, if (p.doctor != null) 'Dr ${p.doctor}', _long(p.on)].join(' · '), muted: true),
          const Txt.caption('Kept by you, as printed'),
        ], gap: 6),
        sections: [
          if (s.stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
          if (p.values.isNotEmpty) ...[
            Section(
              'Every value, as printed',
              child: ValueCard([
                for (final x in p.values)
                  LabValue(
                    x.name,
                    [x.value, x.unit].where((w) => w.isNotEmpty).join(' '),
                    range: x.range.isEmpty ? null : x.range,
                    mark: _flagWord(x.flag),
                  ),
              ]),
            ),
            const Txt.caption(RecordsCopy.flagsAreTheLabs),
            const SizedBox(height: 14),
          ],
          if (again2.isNotEmpty)
            Section(
              'Over the years',
              child: ListCard(
                children: [
                  for (final n in again2)
                    kindRow(
                      n,
                      sub: 'Kept ${counts[key(n)]} times',
                      glyph: RisoGlyph.tube,
                      kind: PorcelainKind.report,
                      onTap: () {
                        r.testName = n;
                        _open(context, 'R12', again);
                      },
                    ),
                ],
              ),
            ),
          if (p.files.isNotEmpty)
            Section(
              'Photos',
              child: Stacked([
                ListCard(
                  children: [
                    for (final (i, f) in p.files.indexed)
                      kindRow(
                        f.toLowerCase().endsWith('.pdf') ? 'PDF ${i + 1}' : 'Photo ${i + 1}',
                        sub: 'Opens for a minute, only for you',
                        glyph: RisoGlyph.records,
                        kind: PorcelainKind.report,
                        onTap: () => _photo(f),
                      ),
                  ],
                ),
                if (_photoBad case final b?) Txt.sub(b, color: c.warningDeep),
              ], gap: 8),
            ),
          if (p.values.isNotEmpty) ...[
            InfoCard(
              title: 'A doctor can tell you what this means',
              lines: const [
                'These are the values exactly as they were typed from the paper, with the lab’s own marks.',
              ],
              footer: CapsuleButton(label: 'Book a doctor', onPressed: () => to(context, 'F3')),
            ),
            const SizedBox(height: 14),
          ],
          CapsuleButton(
            label: RecordsCopy.delete,
            tone: CapsuleTone.white,
            busy: _deleting,
            onPressed: _deleting ? null : () => _delete(p),
            expand: true,
          ),
          if (_deleteBad case final b?) ...[const SizedBox(height: 8), Txt.sub(b, color: c.warningDeep)],
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------- R12 over years

/// R12: one test over the years, each dot over its own lab's range (ranges differ between labs). Drawn together only in
/// the same unit; a value printed in another unit is listed on its own, never converted by us. No verdicts, no trends.
class LiveOverYears extends StatelessWidget {
  const LiveOverYears({super.key});

  static (double, double)? _range(String r) {
    final m = RegExp(r'^\s*([\d.,]+)\s*[–-]\s*([\d.,]+)\s*$').firstMatch(r);
    if (m == null) return null;
    final lo = double.tryParse(m.group(1)!.replaceAll(',', ''));
    final hi = double.tryParse(m.group(2)!.replaceAll(',', ''));
    return lo == null || hi == null || hi <= lo ? null : (lo, hi);
  }

  @override
  Widget build(BuildContext context) => _Read(
    skeleton: _skeleton(context, 'Over the years', 'Reading your papers'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final v = s.v!;
      final name = (r.testName ?? '').trim().toLowerCase();
      final kept = <(PaperRecord, RecordValue)>[
        for (final p in v.records)
          for (final x in p.values)
            if (x.name.trim().toLowerCase() == name) (p, x),
      ]..sort((a, b) => a.$1.on.compareTo(b.$1.on));
      if (kept.isEmpty) {
        return DetailScaffold(
          title: r.testName ?? 'Over the years',
          onBack: () => back(context),
          sections: const [Txt.sub('This test isn’t in your papers any more.', muted: true)],
        );
      }
      final unit = kept.last.$2.unit.trim();
      final drawn = <(PaperRecord, RecordValue, double)>[
        for (final (p, x) in kept)
          if (x.unit.trim().toLowerCase() == unit.toLowerCase())
            if (double.tryParse(x.value.replaceAll(',', '').trim()) case final n?) (p, x, n),
      ];
      final shown = drawn.length > 8 ? drawn.sublist(drawn.length - 8) : drawn;
      final points = [
        for (final (_, x, n) in shown)
          if (_range(x.range) case (final lo, final hi)) (n, lo, hi) else (n, n, n),
      ];
      final all = [
        for (final (a, lo, hi) in points) ...[a, lo, hi],
      ];
      final lo = all.isEmpty ? 0.0 : all.reduce(math.min);
      final hi = all.isEmpty ? 1.0 : all.reduce(math.max);
      final pad = math.max((hi - lo) * .15, hi.abs() * .05 + .5);
      final other = kept.length - drawn.length;
      return DetailScaffold(
        title: kept.last.$2.name,
        onBack: () => back(context),
        hero: shown.isEmpty
            ? null
            : RangeDots(
                points,
                min: lo - pad,
                max: hi + pad,
                values: [for (final (_, x, _) in shown) x.value],
                labels: [for (final (p, _, _) in shown) _monthYear(p.on)],
              ),
        sections: [
          if (shown.isNotEmpty)
            Txt.caption(
              '${unit.isEmpty ? 'As printed' : unit}. Each dot sits over its own lab’s range, where the paper printed '
              'one; ranges differ between labs.',
            ),
          if (other > 0) ...[
            const SizedBox(height: 6),
            Txt.caption(
              other == 1
                  ? 'One was printed in another unit or not as a number, so it’s listed below and not drawn. We never '
                        'convert values.'
                  : '$other were printed in another unit or not as a number, so they’re listed below and not drawn. '
                        'We never convert values.',
            ),
          ],
          const SizedBox(height: 14),
          ListCard(
            indent: 20,
            children: [
              for (final (p, x) in kept.reversed)
                ListRow(
                  title: [x.value, x.unit].where((w) => w.isNotEmpty).join(' '),
                  subtitle: [
                    p.place ?? p.title,
                    _short(p.on),
                    if (x.range.isNotEmpty) 'range ${x.range}',
                    if (_flagWord(x.flag) case final f?) 'lab marked $f',
                  ].join(' · '),
                  onTap: () {
                    r.paperId = p.id;
                    _open(context, 'REPORT-self', again);
                  },
                ),
            ],
          ),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------------------------------------------- R5 vaccines

/// R5: vaccines only as your doctor or the vaccination centre set them: what's due (Book it), what's done, add one.
/// India's schedule joins once a paediatrician has checked it. A reminder comes a week before and on the day, for your
/// own; it never names the vaccine on the lock screen.
class LiveVaccines extends StatefulWidget {
  const LiveVaccines({super.key});

  @override
  State<LiveVaccines> createState() => _LiveVaccinesState();
}

class _LiveVaccinesState extends State<LiveVaccines> {
  String? _bad;

  Future<void> _keep(Vaccine x, Future<void> Function() again) async {
    final r = _recOf(context);
    final wrong = await r.service.saveVaccine(x, personId: r.personId);
    if (!mounted) return;
    setState(
      () => _bad = switch (wrong) {
        null => null,
        RecordsService.off => 'Keeping vaccines switches on soon. Nothing was saved.',
        _ => RecordsCopy.notSaved,
      },
    );
    if (wrong == null) {
      HapticFeedback.mediumImpact();
      r.onChanged?.call();
      await again();
    }
  }

  Future<void> _one(Vaccine x, DateTime today, Future<void> Function() again) async {
    final what = await showPorcelainSheet<String>(
      context,
      title: x.name,
      builder: (context) => Stacked([
        Txt.sub(
          [
            if (x.dose != null) RecordsCopy.doseOf(x.dose!, x.of),
            if (x.givenOn case final g?) RecordsCopy.givenOn(g),
            if (x.dueOn case final d? when !x.done) RecordsCopy.dueOn(d),
            ?x.place,
          ].join(' · '),
        ),
        if (!x.done) ...[
          CapsuleButton(label: RecordsCopy.book, onPressed: () => Navigator.of(context).pop('book'), expand: true),
          CapsuleButton(
            label: 'I had it today',
            tone: CapsuleTone.white,
            onPressed: () => Navigator.of(context).pop('given'),
            expand: true,
          ),
        ],
        CapsuleButton(
          label: 'Remove it from my records',
          tone: CapsuleTone.white,
          onPressed: () => Navigator.of(context).pop('remove'),
          expand: true,
        ),
      ], gap: 12),
    );
    if (!mounted || what == null) return;
    switch (what) {
      case 'book':
        to(context, 'F3');
      case 'given':
        await _keep(Vaccine(id: x.id, name: x.name, dose: x.dose, of: x.of, givenOn: today, place: x.place), again);
      case 'remove':
        final r = _recOf(context);
        final wrong = await r.service.deleteVaccine(x.id);
        if (!mounted) return;
        setState(() => _bad = wrong == null ? null : 'That didn’t remove. Check your connection, then try again.');
        if (wrong == null) {
          r.onChanged?.call();
          await again();
        }
    }
  }

  @override
  Widget build(BuildContext context) => _Read(
    skeleton: _skeleton(context, 'Your vaccines', 'Reading your vaccines'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final c = Porcelain.of(context).colors;
      final v = s.v!;
      final whose = _whose(r);
      if (!v.on) return _soonPage(context, '$whose vaccines');
      final due = [
        for (final x in v.vaccines)
          if (!x.done) x,
      ]..sort((a, b) => (a.dueOn ?? DateTime.utc(9999)).compareTo(b.dueOn ?? DateTime.utc(9999)));
      final done = [
        for (final x in v.vaccines)
          if (x.done) x,
      ]..sort((a, b) => b.givenOn!.compareTo(a.givenOn!));
      return DetailScaffold(
        title: '$whose vaccines',
        onBack: () => back(context),
        hero: Txt.sub(
          r.personId == null
              ? RecordsCopy.vaccinesWhy
              : 'Dates come from their doctor or the vaccination centre, as set.',
          muted: true,
        ),
        sections: [
          if (s.stale) ...[const OfflinePill(label: _staleLine), const SizedBox(height: 14)],
          if (v.vaccines.isEmpty) const Txt.sub(RecordsCopy.noVaccines, muted: true),
          if (due.isNotEmpty)
            Section(
              'Due',
              child: ListCard(
                children: [
                  for (final x in due)
                    ListRow(
                      title: x.name,
                      subtitle: [
                        if (x.dose != null) RecordsCopy.doseOf(x.dose!, x.of),
                        if (x.dueOn case final d?) RecordsCopy.dueOn(d) else 'No date set',
                        ?x.place,
                      ].join(' · '),
                      leading: const IconCircle(glyph: RisoGlyph.calendar, kind: PorcelainKind.later),
                      onTap: () => _one(x, v.today, again),
                    ),
                ],
              ),
            ),
          if (done.isNotEmpty)
            Section(
              'Done',
              child: ListCard(
                children: [
                  for (final x in done)
                    ListRow(
                      title: x.name,
                      subtitle: [
                        RecordsCopy.givenOn(x.givenOn!),
                        if (x.dose != null) RecordsCopy.doseOf(x.dose!, x.of),
                        ?x.place,
                      ].join(' · '),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: RisoIcon(RisoGlyph.check, size: 20, color: c.mintDeep),
                      ),
                      onTap: () => _one(x, v.today, again),
                    ),
                ],
              ),
            ),
          CapsuleButton(
            label: RecordsCopy.addVaccine,
            icon: RisoGlyph.plus,
            tone: CapsuleTone.white,
            onPressed: () async {
              final x = await showPorcelainSheet<Vaccine>(
                context,
                title: RecordsCopy.addVaccine,
                builder: (_) => _VaccineSheet(today: v.today),
              );
              if (x != null && context.mounted) await _keep(x, again);
            },
            expand: true,
          ),
          if (_bad case final b?) ...[const SizedBox(height: 10), Txt.sub(b, color: c.warningDeep)],
          const SizedBox(height: 14),
          const Txt.caption('India’s schedule joins here once a paediatrician has checked how we show it.'),
        ],
      );
    },
  );
}

class _VaccineSheet extends StatefulWidget {
  const _VaccineSheet({required this.today});

  final DateTime today;

  @override
  State<_VaccineSheet> createState() => _VaccineSheetState();
}

class _VaccineSheetState extends State<_VaccineSheet> {
  final _name = TextEditingController();
  final _place = TextEditingController();
  var _given = true;
  int? _dose;
  int? _of;
  late DateTime _on = widget.today;
  String? _bad;

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    super.dispose();
  }

  void _add() {
    if (_name.text.trim().length < 2) return setState(() => _bad = 'Write the vaccine’s name, as on the card.');
    Navigator.of(context).pop(
      Vaccine(
        id: _newId(),
        name: _name.text.trim(),
        dose: _dose,
        of: _of,
        givenOn: _given ? _on : null,
        dueOn: _given ? null : _on,
        place: _place.text.trim().isEmpty ? null : _place.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = widget.today;
    DateTime shift(int days) => DateTime.utc(_on.year, _on.month, _on.day + days);
    void move(DateTime d) => setState(() {
      // given: today or before; due: today or after, as set
      _on = _given ? (d.isAfter(t) ? t : d) : (d.isBefore(t) ? t : d);
    });
    return Stacked([
      PzInput(controller: _name, hint: '${RecordsCopy.vaccineName}: ${RecordsCopy.vaccineNameHint}'),
      Wrapped([
        _choice(
          RecordsCopy.gotIt,
          on: _given,
          onTap: () => setState(() {
            _given = true;
            if (_on.isAfter(t)) _on = t;
          }),
        ),
        _choice(
          RecordsCopy.isDue,
          on: !_given,
          kind: PorcelainKind.later,
          onTap: () => setState(() {
            _given = false;
            if (_on.isBefore(t)) _on = t;
          }),
        ),
      ]),
      Txt.label(_given ? RecordsCopy.givenAsk : RecordsCopy.dueAsk, muted: true),
      Semantics(liveRegion: true, child: Txt.title(_long(_on), tabular: true)),
      Wrapped([
        CapsuleButton(label: 'A day earlier', tone: CapsuleTone.white, onPressed: () => move(shift(-1))),
        CapsuleButton(label: 'A day later', tone: CapsuleTone.white, onPressed: () => move(shift(1))),
        CapsuleButton(
          label: _given ? 'A month earlier' : 'A month later',
          tone: CapsuleTone.white,
          onPressed: () => move(DateTime.utc(_on.year, _on.month + (_given ? -1 : 1), math.min(_on.day, 28))),
        ),
      ]),
      Txt.label('Dose (optional)', muted: true),
      Wrapped([
        for (final d in const [1, 2, 3, 4])
          _choice('Dose $d', on: _dose == d, onTap: () => setState(() => _dose = _dose == d ? null : d)),
      ]),
      if (_dose != null)
        Wrapped([
          for (final o in [2, 3, 4, 5].where((o) => o >= _dose!))
            _choice('of $o', on: _of == o, onTap: () => setState(() => _of = _of == o ? null : o)),
        ]),
      PzInput(controller: _place, hint: RecordsCopy.vaccineWhere),
      if (_bad case final b?) Txt.sub(b, color: c.warningDeep),
      CapsuleButton(label: 'Add it', onPressed: _add, expand: true),
    ], gap: 12);
  }
}

// ---------------------------------------------------------------------------------------------------- M9 readings

/// M9: readings as they were measured: blood pressure, sugar with when, pulse. Drawn as dots, newest on the right; no
/// range of ours, no verdicts, no colours that judge. You type each one; nothing is filled in for you.
class LiveReadings extends StatefulWidget {
  const LiveReadings({super.key});

  @override
  State<LiveReadings> createState() => _LiveReadingsState();
}

class _LiveReadingsState extends State<LiveReadings> {
  String? _bad;

  Future<void> _remove(Reading x, Future<void> Function() again) async {
    final yes = await _sure(
      context,
      title: 'Remove this reading?',
      line: '${x.text} ${x.kind.unit}, ${BookCopy.date(x.at)}, ${BookCopy.time(x.at)}. It goes from your readings.',
      yes: 'Remove it',
    );
    if (!yes || !mounted) return;
    final wrong = await _recOf(context).service.deleteReading(x.id);
    if (!mounted) return;
    setState(() => _bad = wrong == null ? null : 'That didn’t remove. Check your connection, then try again.');
    if (wrong == null) await again();
  }

  @override
  Widget build(BuildContext context) => _Read(
    skeleton: _skeleton(context, 'Your readings', 'Reading your readings'),
    builder: (context, s, again) {
      final r = _recOf(context);
      final c = Porcelain.of(context).colors;
      final v = s.v!;
      final whose = _whose(r);
      if (!v.on) return _soonPage(context, '$whose readings');
      final kind = r.reading;
      final mine = [
        for (final x in v.readings)
          if (x.kind == kind) x,
      ]..sort((a, b) => b.at.compareTo(a.at));
      final shown = mine.take(7).toList().reversed.toList();
      final all = [
        for (final x in shown) ...[x.a.toDouble(), ?x.b?.toDouble()],
      ];
      final lo = all.isEmpty ? 0.0 : all.reduce(math.min);
      final hi = all.isEmpty ? 1.0 : all.reduce(math.max);
      final pad = math.max((hi - lo) * .2, 6.0);
      return DetailScaffold(
        title: '$whose readings',
        onBack: () => back(context),
        hero: shown.isEmpty
            ? Txt.sub('No ${kind.label.toLowerCase()} readings yet.', muted: true)
            : RangeDots(
                [for (final x in shown) (x.a.toDouble(), x.a.toDouble(), x.a.toDouble())],
                lower: kind == ReadingKind.bp ? [for (final x in shown) (x.b ?? x.a).toDouble()] : null,
                min: lo - pad,
                max: hi + pad,
                values: [for (final x in shown) x.text],
                labels: [
                  for (final x in shown) '${istDay(x.at).day} ${_months[istDay(x.at).month - 1].substring(0, 3)}',
                ],
              ),
        sections: [
          Wrapped([
            for (final k in ReadingKind.values)
              _choice(k.label, on: kind == k, onTap: () => setState(() => r.reading = k)),
          ]),
          const SizedBox(height: 10),
          Txt.caption('${kind.unit[0].toUpperCase()}${kind.unit.substring(1)}. ${RecordsCopy.readingsWhy}'),
          if (s.stale) ...[const SizedBox(height: 14), const OfflinePill(label: _staleLine)],
          const SizedBox(height: 14),
          if (mine.isNotEmpty)
            ListCard(
              indent: 20,
              children: [
                for (final x in mine.take(30))
                  ListRow(
                    title: '${x.text} ${x.kind.unit}',
                    subtitle: ['${BookCopy.date(x.at)}, ${BookCopy.time(x.at)}', ?x.when?.label].join(' · '),
                    onTap: () => _remove(x, again),
                  ),
              ],
            ),
          const SizedBox(height: 14),
          CapsuleButton(
            label: RecordsCopy.addReading,
            icon: RisoGlyph.plus,
            tone: CapsuleTone.white,
            onPressed: () async {
              final added = await showPorcelainSheet<bool>(
                context,
                title: kind.label,
                builder: (_) => _ReadingSheet(kind: kind, personId: r.personId),
              );
              if (added == true && context.mounted) {
                HapticFeedback.mediumImpact();
                await again();
              }
            },
            expand: true,
          ),
          if (_bad case final b?) ...[const SizedBox(height: 10), Txt.sub(b, color: c.warningDeep)],
        ],
      );
    },
  );
}

class _ReadingSheet extends StatefulWidget {
  const _ReadingSheet({required this.kind, required this.personId});

  final ReadingKind kind;
  final String? personId;

  @override
  State<_ReadingSheet> createState() => _ReadingSheetState();
}

class _ReadingSheetState extends State<_ReadingSheet> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  SugarWhen? _when;
  var _busy = false;
  String? _bad;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy) return;
    final k = widget.kind;
    final a = int.tryParse(_a.text.trim());
    final b = int.tryParse(_b.text.trim());
    final (lo, hi) = k.range;
    final why = a == null || a < lo || a > hi
        ? (k == ReadingKind.bp
              ? 'Type the top number as the machine showed it ($lo to $hi).'
              : 'Type the reading as it was measured ($lo to $hi).')
        : k == ReadingKind.bp && (b == null || b < 30 || b >= a)
        ? 'Type the bottom number as the machine showed it (smaller than the top).'
        : k == ReadingKind.sugar && _when == null
        ? 'Pick when it was measured.'
        : null;
    if (why != null) return setState(() => _bad = why);
    setState(() {
      _busy = true;
      _bad = null;
    });
    final wrong = await LiveWorld.read(context)!.records!.service.addReading(
      k,
      a!,
      k == ReadingKind.bp ? b : null,
      k == ReadingKind.sugar ? _when : null,
      clock.now(),
      personId: widget.personId,
    );
    if (!mounted) return;
    if (wrong == null) return Navigator.of(context).pop(true);
    setState(() {
      _busy = false;
      _bad = wrong == RecordsService.off
          ? 'Keeping readings switches on soon. Nothing was saved.'
          : RecordsCopy.notSaved;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final k = widget.kind;
    const digits = TextInputType.number;
    return Stacked([
      Txt.sub('As it was measured, just now. ${k.unit[0].toUpperCase()}${k.unit.substring(1)}.', muted: true),
      PzInput(
        controller: _a,
        hint: k == ReadingKind.bp ? RecordsCopy.top : RecordsCopy.value,
        keyboardType: digits,
        autofocus: true,
      ),
      if (k == ReadingKind.bp) PzInput(controller: _b, hint: RecordsCopy.bottom, keyboardType: digits),
      if (k == ReadingKind.sugar) ...[
        Txt.label('When', muted: true),
        Wrapped([
          for (final w in SugarWhen.values) _choice(w.label, on: _when == w, onTap: () => setState(() => _when = w)),
        ]),
      ],
      if (_bad case final b?) Semantics(liveRegion: true, child: Txt.sub(b, color: c.warningDeep)),
      CapsuleButton(label: 'Keep it', busy: _busy, onPressed: _busy ? null : _add, expand: true),
    ], gap: 12);
  }
}

// ---------------------------------------------------------------------------------------------------- R9 health ID

/// R9: your health ID, from your emergency card: what a doctor or a helper sees first. The card is read from this phone
/// at once (it works without the internet), then from the account. Your ABHA joins it once we're part of ABDM.
class LiveHealthId extends StatefulWidget {
  const LiveHealthId({super.key});

  @override
  State<LiveHealthId> createState() => _LiveHealthIdState();
}

class _LiveHealthIdState extends State<LiveHealthId> {
  late final LiveRecords _r = _recOf(context);
  late EmergencyCard? _card = _r.cardOnPhone();
  late var _reading = _card == null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final fresh = await _r.loadCard();
      if (!mounted) return;
      setState(() {
        _card = fresh ?? _card;
        _reading = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    final me = LiveWorld.read(context)?.me;
    return DetailScaffold(
      title: 'Your health ID',
      onBack: () => back(context),
      hero: Stacked([
        if (me != null && me.full.isNotEmpty) Txt.title(me.full) else if (me != null) Txt.title(me.first),
        const Txt.sub(RecordsCopy.idWhy, muted: true),
      ], gap: 6),
      sections: [
        if (card == null && _reading)
          const _CardSkeleton(label: 'Reading your card')
        else if (card == null)
          InfoCard(
            title: 'No emergency card yet',
            lines: const ['Make one: it works even without the internet, and SOS shows it.'],
            footer: CapsuleButton(label: RecordsCopy.makeCard, onPressed: () => to(context, 'ID')),
          )
        else
          Section(
            'Your medical ID',
            child: PorcelainCard(
              child: Stacked([
                _pair(RecordsCopy.blood, card.blood?.printed ?? 'Not added'),
                _pair(RecordsCopy.allergies, card.allergies.isEmpty ? RecordsCopy.none : card.allergies.join(', ')),
                _pair(RecordsCopy.conditions, card.conditions.isEmpty ? RecordsCopy.none : card.conditions.join(', ')),
                for (final (i, p) in card.contacts.indexed)
                  _pair(
                    i == 0 ? RecordsCopy.callFirst : 'Then',
                    '${p.name}, ${p.relation.label.toLowerCase()} · ${p.printed}',
                  ),
                TextLink(label: RecordsCopy.changeCard, onPressed: () => to(context, 'ID')),
              ], gap: 12),
            ),
          ),
        const SizedBox(height: 14),
        const SoonCard(title: 'Your ABHA', line: RecordsCopy.abhaLine),
      ],
    );
  }
}
