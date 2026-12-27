// Home and Ask's screens on the account (plan/deep/02-home-and-ask.md T3, T4, W6), when a LiveWorld carries them;
// the atlas keeps the drawn ones.
//
// T3 updates: the inbox the automations keep (`my_companion`'s moments, last 7 days) as threads: one visit, one
// medicine, one person's fam note; the same thing said twice shows once (T3); each opens where it's about.
// T4 search: one search across the kinds of doctor (our own words), places on ApneDoctors (`find_places`), and your own
// records and visits (only yours, searched on the phone the way R3 does); crisis and emergency words get the numbers
// first, never a diagnosis (T4-02); nothing found says what was searched and offers Find care (T4-01).
// W6 simple home: three big cards from the account and nothing else: the next dose (Taken, all or none), the next visit,
// and a call to the first person on your card; never under 150% text.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart';
import '../../features/card/card.dart' show CardContact;
import '../../features/companion/companion.dart' show AutoKind, CompanionView, InboxMoment;
import '../../features/meds/meds.dart';
import '../../features/records/records.dart' show RecordsView, ThreadItem, ThreadKind, search, thread, understand;
import '../../shared/safety_screen.dart' show screenText;
import '../kit.dart';
import 'p1_home_ask.dart' show SimpleHomeSample, SearchSample, UpdatesSample;

Widget t3(BuildContext c) => LiveWorld.maybeOf(c)?.you != null ? const LiveUpdates() : const UpdatesSample();
Widget t4(BuildContext c) => LiveWorld.maybeOf(c)?.book != null ? const LiveSearchAll() : const SearchSample();
Widget w6(BuildContext c) => LiveWorld.maybeOf(c)?.meds != null ? const LiveSimpleHome() : const SimpleHomeSample();

abstract final class HomeCopy {
  static const updates = 'Updates';
  static const reading = 'Reading your updates';
  static const nothing = 'Nothing new this week.';
  static const nothingLine =
      'When a plan arrives, a token is tomorrow or someone in your fam needs you, it shows here.';
  static const sameOnce = 'The same thing said twice shows once.';
  static const cantReach = 'Can’t reach ApneDoctors. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const stale = 'Can’t reach ApneDoctors. Showing what was read last.';
  static String updatesCount(int n) => n == 1 ? '1 update' : '$n updates';

  static const searchHint = 'Search everything';
  static const searchLine = 'A kind of doctor, a place, or something in your records the way you remember it.';
  static const kinds = 'Kinds of doctor';
  static const places = 'Places on ApneDoctors';
  static const yours = 'In your records';
  static const searching = 'Searching';
  static String nothingFound(String q) => 'Nothing for “$q” in kinds of doctor, places or your records.';
  static const findCare = 'Find care';
  static const onlyYours = 'Your records are searched on this phone, only yours.';

  static const nextDose = 'Next medicine';
  static const nextVisit = 'Next visit';
  static const family = 'Family';
  static const tookThem = 'I took them';
  static const tookIt = 'I took it';
  static const seeIt = 'See it';
  static const nothingToday = 'Nothing today';
  static const noMedicines = 'No medicines today';
  static const noVisit = 'No visit coming up';
  static const book = 'Book a doctor';
  static String call(String name) => 'Call $name';
  static const addSomeone = 'Add someone to call';
  static const noOne = 'Nobody on your card to call yet.';
  static const done = 'All taken today.';
  static String missed(String at) => 'Not marked at $at. That’s okay.';
  static const missedHelp = 'If you’re not sure what to do, your pharmacist can tell you.';
  static const readSoon = 'Read it to me switches on soon.';

  /// T3-02: what a thread was about is gone.
  static const removed = 'This was removed';
}

// ---------------------------------------------------------------------------------------------------- T3 updates

/// One thread of updates (T3): what it's about, its newest words, how many different things were said, when.
@immutable
class UpdateThread {
  const UpdateThread({
    required this.key,
    required this.kind,
    required this.title,
    this.body,
    required this.count,
    required this.at,
    required this.unseen,
  });
  final String key;
  final AutoKind kind;
  final String title;
  final String? body;
  final int count;
  final DateTime at;
  final bool unseen;
}

/// What a moment is about: its visit (a new plan, tomorrow's token and the next morning's question share it), its
/// medicine, its fam link, or the day's doses of whose they are.
String _about(InboxMoment m) {
  final d = m.data;
  if (d['visit_id'] case final String v) return 'visit:$v';
  if (d['prescription_id'] case final String p) return 'plan:$p';
  if (d['key'] case final String k) return 'medicine:${m.personId ?? 'me'}:$k';
  if (d['link_id'] case final String l) return 'fam:$l';
  if (m.kind == AutoKind.doseMissed) return 'doses:${m.personId ?? 'me'}:${d['day'] ?? ''}';
  return 'one:${m.id}';
}

/// The inbox as threads, newest first; the same words twice in a thread count once (T3).
List<UpdateThread> updateThreads(List<InboxMoment> moments) {
  final by = <String, List<InboxMoment>>{};
  for (final m in moments) {
    by.putIfAbsent(_about(m), () => []).add(m);
  }
  final out = [
    for (final e in by.entries)
      () {
        final ms = [...e.value]..sort((a, b) => b.at.compareTo(a.at));
        final said = {for (final m in ms) '${m.title}|${m.body ?? ''}'};
        return UpdateThread(
          key: e.key,
          kind: ms.first.kind,
          title: ms.first.title,
          body: ms.first.body,
          count: said.length,
          at: ms.first.at,
          unseen: ms.any((m) => !m.seen),
        );
      }(),
  ];
  return out..sort((a, b) => b.at.compareTo(a.at));
}

/// Where a thread opens: Care for a visit or a plan, your day for medicines, Fam for someone in it.
String updateOpens(UpdateThread t) => switch (t.kind) {
  AutoKind.stockLow || AutoKind.doseMissed => 'MD1',
  AutoKind.famJoined || AutoKind.okayMissing => 'FAMHOME',
  AutoKind.famWeekly => 'WEEKLY',
  _ => 'CARE',
};

class LiveUpdates extends StatefulWidget {
  const LiveUpdates({super.key});

  @override
  State<LiveUpdates> createState() => _LiveUpdatesState();
}

class _LiveUpdatesState extends State<LiveUpdates> {
  CompanionView? _v;

  /// T3-02: threads whose visit, medicine or fam link is gone; kept, saying so.
  final _removed = <String>{};
  var _failed = false;
  var _stale = false;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _v = LiveWorld.read(context)?.you?.companionKept;
    unawaited(_read());
  }

  Future<void> _read() async {
    final you = LiveWorld.read(context)?.you;
    if (you == null) return;
    setState(() => _failed = false);
    try {
      final v = await you.companion.view();
      if (!mounted) return;
      you.companionKept = v;
      setState(() {
        _v = v;
        _stale = false;
      });
      // opened: the inbox is seen (CO-03)
      if (v.unseen > 0) unawaited(you.companion.seen());
    } catch (_) {
      if (!mounted) return;
      setState(() => _v == null ? _failed = true : _stale = true);
    }
  }

  /// T3-02: opening a thread checks what it's about is still there; gone, the thread stays and says so (never an
  /// empty page). Can't check (offline): it opens as usual.
  Future<void> _open(UpdateThread t) async {
    final live = LiveWorld.read(context);
    bool? there;
    try {
      final k = t.key;
      if (k.startsWith('visit:') && live?.book != null) {
        final id = k.substring(6);
        there = (await live!.book!.service.visits()).any((v) => v.id == id);
      } else if (k.startsWith('medicine:me:') && live?.meds != null) {
        final key = k.substring(12);
        there = (await live!.meds!.service.view()).medicines.any((m) => m.key == key);
      } else if (k.startsWith('fam:') && live?.fam != null) {
        final id = k.substring(4);
        final f = await live!.fam!.service.view();
        there = f == null || [...f.lookOutFor.map((l) => l.id), ...f.lookOutForMe.map((w) => w.id)].contains(id);
      }
    } catch (_) {
      there = null;
    }
    if (!mounted) return;
    if (there == false) return setState(() => _removed.add(t.key));
    to(context, updateOpens(t));
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    final v = _v;
    return PlainPage(
      title: HomeCopy.updates,
      children: [
        if (v == null && !_failed) Txt.sub(HomeCopy.reading, muted: true),
        if (v == null && _failed)
          Stacked([
            const Txt.sub(HomeCopy.cantReach),
            CapsuleButton(label: HomeCopy.tryAgain, tone: CapsuleTone.white, onPressed: _read),
          ], gap: 10),
        if (_stale) ...[const Txt.caption(HomeCopy.stale), const SizedBox(height: 10)],
        if (v != null) ...[
          if (v.moments.isEmpty)
            InfoCard(title: HomeCopy.nothing, lines: const [HomeCopy.nothingLine])
          else
            ListCard(
              children: [
                for (final t in updateThreads(v.moments))
                  kindRow(
                    t.title,
                    sub: [
                      if (_removed.contains(t.key))
                        HomeCopy.removed
                      else if (t.count > 1)
                        HomeCopy.updatesCount(t.count)
                      else
                        ?t.body,
                      BookCopy.dayInLine(t.at, now) == BookCopy.dayInLine(now, now)
                          ? BookCopy.time(t.at)
                          : BookCopy.dayInLine(t.at, now),
                    ].join(' · '),
                    glyph: switch (t.kind) {
                      AutoKind.stockLow || AutoKind.doseMissed => RisoGlyph.capsule,
                      AutoKind.famJoined || AutoKind.okayMissing || AutoKind.famWeekly => RisoGlyph.fam,
                      _ => RisoGlyph.ticket,
                    },
                    kind: switch (t.kind) {
                      AutoKind.stockLow || AutoKind.doseMissed => PorcelainKind.now,
                      AutoKind.famJoined || AutoKind.okayMissing || AutoKind.famWeekly => PorcelainKind.fam,
                      _ => PorcelainKind.visit,
                    },
                    live: t.unseen,
                    onTap: _removed.contains(t.key) ? null : () => _open(t),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          const Txt.caption(HomeCopy.sameOnce),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------- T4 search

/// The kinds of doctor that fit what was typed, as F3 finds them (`kindsTyped`: never a filler word, general first).
List<Department> kindsFor(String typed) => kindsTyped(typed);

class LiveSearchAll extends StatefulWidget {
  const LiveSearchAll({super.key});

  @override
  State<LiveSearchAll> createState() => _LiveSearchAllState();
}

class _LiveSearchAllState extends State<LiveSearchAll> {
  final _q = TextEditingController();
  Timer? _wait;
  var _asked = '';
  var _busy = false;
  List<Place>? _places;
  List<ThreadItem>? _items;
  var _failed = false;

  @override
  void dispose() {
    _wait?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _changed(String _) {
    setState(() {});
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 450), _look);
  }

  Future<void> _look() async {
    final q = _q.text.trim();
    if (!mounted || q == _asked) return;
    _asked = q;
    if (q.isEmpty || screenText(q) != null) return setState(() => _places = null);
    final live = LiveWorld.read(context)!;
    final book = live.book!;
    setState(() => _busy = true);
    try {
      final places = await book.service.places(query: q);
      // your records and visits, read once and searched on the phone (R3), only yours
      final items = _items ?? await _records(live, book);
      if (!mounted || _q.text.trim() != q) return;
      setState(() {
        _places = places;
        _items = items;
        _busy = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  Future<List<ThreadItem>> _records(LiveWorld live, LiveBook book) async {
    final visits = (await book.service.visits()).where((v) => v.forSelf).toList();
    final r = live.records;
    RecordsView? view;
    if (r != null) {
      try {
        view = await r.service.view(personId: null);
      } catch (_) {
        view = r.kept[null];
      }
    }
    return thread(view ?? RecordsView(today: istDay(clock.now())), visits);
  }

  void _dial(String n) => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: n)));

  void _open(ThreadItem i) {
    final r = LiveWorld.read(context)?.records;
    switch (i.kind) {
      case ThreadKind.visit:
        r?.visitId = i.visit!.id;
        to(context, r == null ? 'CARE' : 'R2');
      case ThreadKind.paper:
        r?.paperId = i.paper!.id;
        to(context, r == null ? 'R1' : 'REPORT-self');
      case ThreadKind.vaccine:
        to(context, 'R5');
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim();
    final crisis = q.isEmpty ? null : screenText(q);
    final kinds = crisis == null ? kindsFor(q) : const <Department>[];
    final places = crisis == null ? (_places ?? const <Place>[]) : const <Place>[];
    final found = crisis == null && q.isNotEmpty && _items != null ? search(_items!, understand(q)) : <ThreadItem>[];
    final looked = crisis == null && q.isNotEmpty && q == _asked && !_busy && _places != null;
    final none = looked && kinds.isEmpty && places.isEmpty && found.isEmpty;
    return PlainPage(
      children: [
        PzInput(
          controller: _q,
          hint: HomeCopy.searchHint,
          icon: RisoGlyph.search,
          autofocus: true,
          onChanged: _changed,
        ),
        const SizedBox(height: 12),
        if (q.isEmpty) const Txt.sub(HomeCopy.searchLine, muted: true),
        // T4-02: crisis and emergency words first, with the numbers; never a diagnosis
        if (crisis != null)
          PorcelainCard(
            child: Stacked([
              Txt.sub(crisis.reply),
              for (final n in crisis.calls)
                CapsuleButton(label: 'Call $n', tone: CapsuleTone.sos, expand: true, onPressed: () => _dial(n)),
            ], gap: 10),
          ),
        if (_busy) Txt.caption(HomeCopy.searching),
        if (_failed) ...[
          const Txt.sub(HomeCopy.cantReach),
          const SizedBox(height: 8),
          CapsuleButton(
            label: HomeCopy.tryAgain,
            tone: CapsuleTone.white,
            onPressed: () {
              _asked = '';
              unawaited(_look());
            },
          ),
        ],
        if (kinds.isNotEmpty)
          Section(
            HomeCopy.kinds,
            child: ListCard(
              children: [
                for (final d in kinds)
                  kindRow(
                    d.label,
                    sub: d.line,
                    glyph: RisoGlyph.care,
                    kind: PorcelainKind.visit,
                    onTap: () {
                      final book = LiveWorld.read(context)!.book!;
                      book
                        ..department = d
                        ..startOver();
                      to(context, 'F1-list');
                    },
                  ),
              ],
            ),
          ),
        if (places.isNotEmpty)
          Section(
            HomeCopy.places,
            child: ListCard(
              children: [
                for (final p in places)
                  kindRow(
                    p.info.name,
                    sub: [p.info.city, BookCopy.inToday(p.inToday.length)].where((x) => x.isNotEmpty).join(' · '),
                    glyph: RisoGlyph.pin,
                    kind: PorcelainKind.visit,
                    onTap: () {
                      LiveWorld.read(context)!.book!.placeId = p.info.id;
                      to(context, 'F2');
                    },
                  ),
              ],
            ),
          ),
        if (found.isNotEmpty)
          Section(
            HomeCopy.yours,
            child: ListCard(
              children: [
                for (final i in found.take(8))
                  kindRow(
                    i.title,
                    sub: [i.sub, BookCopy.dayInLine(i.day, clock.now())].where((x) => x.isNotEmpty).join(' · '),
                    glyph: switch (i.kind) {
                      ThreadKind.visit => RisoGlyph.ticket,
                      ThreadKind.vaccine => RisoGlyph.vaccine,
                      ThreadKind.paper => RisoGlyph.records,
                    },
                    kind: i.kind == ThreadKind.paper ? PorcelainKind.report : PorcelainKind.visit,
                    onTap: () => _open(i),
                  ),
              ],
            ),
          ),
        // T4-01: what was searched, and Find care
        if (none) ...[
          Txt.sub(HomeCopy.nothingFound(q)),
          const SizedBox(height: 10),
          CapsuleButton(label: HomeCopy.findCare, tone: CapsuleTone.white, onPressed: () => to(context, 'F3')),
        ],
        if (q.isNotEmpty) ...[const SizedBox(height: 8), const Txt.caption(HomeCopy.onlyYours)],
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------- W6 simple home

class LiveSimpleHome extends StatefulWidget {
  const LiveSimpleHome({super.key});

  @override
  State<LiveSimpleHome> createState() => _LiveSimpleHomeState();
}

class _LiveSimpleHomeState extends State<LiveSimpleHome> {
  MedsView? _meds;
  List<Visit>? _visits;
  var _busy = false;
  String? _said;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _meds = LiveWorld.read(context)?.meds?.kept[null];
    unawaited(_read());
  }

  Future<void> _read() async {
    final live = LiveWorld.read(context);
    final meds = live?.meds;
    if (meds == null) return;
    try {
      final v = await meds.service.view();
      meds.kept[null] = v;
      if (mounted) setState(() => _meds = v);
    } catch (_) {
      // the last read stays
    }
    final book = live?.book;
    if (book == null) return;
    try {
      final visits = await book.service.visits();
      if (mounted) setState(() => _visits = visits);
    } catch (_) {
      if (mounted) setState(() => _visits ??= const []);
    }
  }

  /// Taken for every medicine of the moment, all or none, as on your day (MD1).
  Future<void> _taken(Moment m) async {
    final meds = LiveWorld.read(context)?.meds;
    if (meds == null || _busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final day = istDay(clock.now());
    final kept = <Dose>[];
    for (final (med, dose) in m.meds) {
      if (dose != null && dose.status != DoseStatus.later) continue;
      final r = await meds.service.log(med.key, day, m.slot, DoseStatus.taken);
      if (r.dose == null) {
        for (final k in kept) {
          await meds.service.undo(k.id);
        }
        if (mounted) {
          setState(() {
            _busy = false;
            _said = MedCopy.refused(r.word ?? 'failed');
          });
        }
        return;
      }
      kept.add(r.dose!);
    }
    meds.onChanged?.call();
    await _read();
    if (mounted) setState(() => _busy = false);
  }

  /// One big card; an empty one ([empty]) says so in its own words at title size, never in display type.
  Widget _big(
    String label,
    String title,
    String line,
    PorcelainKind kind,
    String? action,
    VoidCallback? onTap, {
    bool empty = false,
  }) => PorcelainCard(
    hero: true,
    child: Stacked([
      KindPill(label: label, palette: kind.palette(Porcelain.of(context).colors)),
      if (empty) Txt.title(title) else Txt.display(title),
      if (line.isNotEmpty) Txt.title(line, muted: true),
      if (action != null) CapsuleButton(label: action, large: true, expand: true, onPressed: onTap),
    ], gap: 10),
  );

  @override
  Widget build(BuildContext context) {
    final live = LiveWorld.maybeOf(context)!;
    final now = clock.now();
    final v = _meds;
    final moments = v == null ? const <Moment>[] : momentsOn(v, istDay(now), now);
    final focus = focusOf(moments);
    final next = [
      for (final x in _visits ?? const <Visit>[])
        if (x.status.open && x.endsAt.isAfter(now)) x,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final CardContact? call = live.you?.card()?.contacts.firstOrNull;
    final nothing = moments.isEmpty && next.isEmpty && _visits != null && v != null;

    final Widget dose;
    if (focus == null) {
      // nothing due says it once, in the card's own words (never "Nothing today" twice over)
      dose = _big(
        HomeCopy.nextDose,
        moments.isEmpty ? HomeCopy.noMedicines : HomeCopy.done,
        moments.isEmpty ? '' : MedCopy.doseRule,
        PorcelainKind.now,
        null,
        null,
        empty: moments.isEmpty,
      );
    } else {
      final missed = focus.state == MomentState.missed;
      final notes = [for (final (m, _) in focus.meds) ?m.item.missedNote];
      dose = _big(
        HomeCopy.nextDose,
        MedCopy.time(focus.minute),
        missed
            ? [
                HomeCopy.missed(MedCopy.time(focus.minute)),
                ...notes.isEmpty ? [HomeCopy.missedHelp] : notes,
              ].join(' ')
            : '${MedCopy.what(focus.meds)}, ${MedCopy.mealLower(focus.slot)}',
        PorcelainKind.now,
        focus.meds.length == 1 ? HomeCopy.tookIt : HomeCopy.tookThem,
        _busy ? null : () => _taken(focus),
      );
    }

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1.5)),
      child: PlainPage(
        children: [
          // W6-01: nothing today says so, once, and calling family stays
          if (nothing) ...[const Txt.title(HomeCopy.nothingToday), const SizedBox(height: 16)],
          dose,
          if (_said case final s?) ...[const SizedBox(height: 8), Txt.sub(s)],
          const SizedBox(height: 16),
          if (next.firstOrNull case final x?)
            _big(
              HomeCopy.nextVisit,
              BookCopy.day(x.startsAt, now),
              '${x.doctor.fullName}, ${BookCopy.time(x.startsAt)}',
              PorcelainKind.visit,
              HomeCopy.seeIt,
              () {
                live.book?.following = x;
                to(context, 'V6');
              },
            )
          else
            _big(HomeCopy.nextVisit, HomeCopy.noVisit, '', PorcelainKind.visit, HomeCopy.book, () {
              to(context, 'F3');
            }, empty: true),
          const SizedBox(height: 16),
          if (call != null)
            _big(
              HomeCopy.family,
              call.name,
              call.relation.label,
              PorcelainKind.fam,
              HomeCopy.call(call.name),
              () => live.save(OpenLink(Uri(scheme: 'tel', path: call.phone))),
            )
          else
            _big(HomeCopy.family, HomeCopy.noOne, '', PorcelainKind.fam, HomeCopy.addSomeone, () {
              to(context, 'PF7');
            }, empty: true),
          const SizedBox(height: 16),
          const Txt.caption(HomeCopy.readSoon),
        ],
      ),
    );
  }
}
