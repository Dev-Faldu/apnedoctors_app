// HT, your health, put together. The papers that came home with your ABHA (G14) arrive as a deck and are read one at a
// time, the way you'd go through a folder: what each paper says, who made it, when, and the way it came. It's right
// drops it onto your timeline, a thread of months with a mint tick for each. Fix makes it match the paper; it's marked
// "Changed by you" and the paper's own words stay with it for your doctor (HT-04). Remove sets it aside, never deleted:
// it stays where it came from and can be brought back (HT-07). Exact copies of one paper arrive merged and say so, with
// every place they came from; copies that differ in anything are never merged (HT-01, HT-02). A paper with another name
// on it asks first; the same words in another order are yours (HT-03). Values as printed with the lab's range and mark,
// no verdicts (HT-04); a medicine goes to your records, never onto your day (HT-06). Nothing joins until you say it's
// right (HT-08). Nothing came in: the timeline starts from your own words (HT-05). The same for everyone, women and men.
// 2026: ABDM had over 100 crore health records linked to ABHA by mid 2026, and Aarogya Setu 2.0 became the
// government's records app in June 2026; patients told DHN in 2026 that trust comes first and that their reports reach
// them on WhatsApp (sources in deep layer 01).
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, listEquals, mergeSort, setEquals, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show InputBorder, InputDecoration, Material, MaterialType, TextField;

import '../kit.dart';
import '../sample.dart';

// ------------------------------------------------------------------------------------------------------------ the rules

enum HtKind { visit, allergy, medicine, test, vaccine, xray }

extension HtKindLook on HtKind {
  String get label => switch (this) {
    HtKind.visit => 'Visit',
    HtKind.allergy => 'Allergy',
    HtKind.medicine => 'Medicine',
    HtKind.test => 'Lab report',
    HtKind.vaccine => 'Vaccine',
    HtKind.xray => 'X-ray',
  };

  RisoGlyph get glyph => switch (this) {
    HtKind.visit => RisoGlyph.ticket,
    HtKind.allergy => RisoGlyph.allergy,
    HtKind.medicine => RisoGlyph.capsule,
    HtKind.test => RisoGlyph.tube,
    HtKind.vaccine => RisoGlyph.vaccine,
    HtKind.xray => RisoGlyph.records,
  };

  /// Porcelain 6a: visit sky, test mint, medicine peach, allergy blush.
  PorcelainKind get pastel => switch (this) {
    HtKind.visit || HtKind.vaccine => PorcelainKind.visit,
    HtKind.allergy => PorcelainKind.fam,
    HtKind.medicine => PorcelainKind.now,
    HtKind.test || HtKind.xray => PorcelainKind.report,
  };

  /// What Fix calls the main line.
  String get fieldLabel => switch (this) {
    HtKind.visit => 'Doctor',
    HtKind.allergy => 'Allergy, as written',
    HtKind.medicine => 'Medicine, as written',
    HtKind.test => 'Test, as printed',
    HtKind.vaccine => 'Vaccine, as written',
    HtKind.xray => 'Scan, as written',
  };
}

/// One value on a lab's paper, exactly as printed: its unit, the lab's range and the lab's own mark. Never ours.
@immutable
class HtValue {
  const HtValue(this.name, this.value, {this.range, this.mark});

  final String name;
  final String value;
  final String? range;
  final String? mark;

  HtValue withValue(String v) => HtValue(name, v, range: range, mark: mark);

  @override
  bool operator ==(Object other) =>
      other is HtValue && other.name == name && other.value == value && other.range == range && other.mark == mark;

  @override
  int get hashCode => Object.hash(name, value, range, mark);
}

/// One field Fix can change: its key, what it's called, what it says now.
typedef HtField = ({String key, String label, String value});

/// One thing that came in: a visit, an allergy, a medicine, a lab report, a vaccine, an X-ray.
@immutable
class HtItem {
  const HtItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.madeBy,
    required this.date,
    this.detail,
    this.values = const [],
    this.cameFrom = const [],
    this.copies = 1,
    this.nameOnPaper,
    this.note,
    this.changed = const {},
  });

  final String id;
  final HtKind kind;

  /// The main line as the paper has it: the doctor for a visit, the medicine, the test.
  final String title;

  /// Who made the paper: the hospital or the lab.
  final String madeBy;
  final DateTime date;
  final String? detail;
  final List<HtValue> values;

  /// Every place a copy of it came from.
  final List<String> cameFrom;
  final int copies;

  /// The name printed on the paper, when it isn't the person's (HT-03).
  final String? nameOnPaper;
  final String? note;

  /// What the paper said, for every field the person changed (HT-04): kept for their doctor.
  final Map<String, String> changed;

  String get heading => kind == HtKind.visit ? 'Visit with $title' : title;

  List<HtField> get fields => [
    (key: 'title', label: kind.fieldLabel, value: title),
    if (kind == HtKind.medicine && detail != null) (key: 'detail', label: 'How the doctor wrote it', value: detail!),
    for (var i = 0; i < values.length; i++) (key: 'v$i', label: values[i].name, value: values[i].value),
  ];

  HtItem copyWith({
    String? title,
    String? detail,
    List<HtValue>? values,
    List<String>? cameFrom,
    int? copies,
    Map<String, String>? changed,
  }) => HtItem(
    id: id,
    kind: kind,
    title: title ?? this.title,
    madeBy: madeBy,
    date: date,
    detail: detail ?? this.detail,
    values: values ?? this.values,
    cameFrom: cameFrom ?? this.cameFrom,
    copies: copies ?? this.copies,
    nameOnPaper: nameOnPaper,
    note: note,
    changed: changed ?? this.changed,
  );

  /// The same paper: the same kind and test, the same maker, the same day, the same name and every value the same.
  bool sameAs(HtItem o) =>
      kind == o.kind &&
      title.toLowerCase() == o.title.toLowerCase() &&
      madeBy == o.madeBy &&
      date == o.date &&
      nameOnPaper == o.nameOnPaper &&
      listEquals(values, o.values);

  /// Changed to match the paper (HT-04). The first thing the paper said is what's kept, however often it's changed.
  HtItem fixed(Map<String, String> typed) {
    final was = {...changed};
    var t = title;
    var d = detail;
    final vs = [...values];
    for (final f in fields) {
      final now = typed[f.key]?.trim();
      if (now == null || now.isEmpty || now == f.value) continue;
      was.putIfAbsent(f.key, () => f.value);
      if (f.key == 'title') {
        t = now;
      } else if (f.key == 'detail') {
        d = now;
      } else {
        final i = int.parse(f.key.substring(1));
        vs[i] = vs[i].withValue(now);
      }
    }
    return copyWith(title: t, detail: d, values: vs, changed: was);
  }
}

/// Exact copies arrive as one, with every place they came from; nothing is dropped (HT-01). Copies that differ in
/// anything stay apart, for the person to see both (HT-02).
List<HtItem> mergeCopies(List<HtItem> papers) {
  final out = <HtItem>[];
  for (final p in papers) {
    final i = out.indexWhere((o) => o.sameAs(p));
    if (i < 0) {
      out.add(p);
      continue;
    }
    final o = out[i];
    out[i] = o.copyWith(
      cameFrom: [...o.cameFrom, ...p.cameFrom.where((s) => !o.cameFrom.contains(s))],
      copies: o.copies + p.copies,
    );
  }
  return out;
}

const _titles = {'mr', 'mrs', 'ms', 'miss', 'kumari', 'km', 'shri', 'sri', 'smt', 'shrimati', 'dr', 'master', 'baby'};

Set<String> _nameWords(String s) => {
  for (final w in s.toLowerCase().split(RegExp(r'[\s.,]+')))
    if (w.isNotEmpty && !_titles.contains(w)) w,
};

/// Whether the name on a paper is the person's: the same words in any order (records often print the surname first),
/// titles and dots ignored. Anything else, another surname or only initials, is asked about, never guessed (HT-03).
bool nameOnPaperIsYours(String onPaper, String fullName) => setEquals(_nameWords(onPaper), _nameWords(fullName));

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String htDate(DateTime d) => '${d.day} ${_monthNames[d.month - 1].substring(0, 3)} ${d.year}';
String htMonth(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

/// The timeline: newest first, in months; things from the same day keep the order they were checked in.
List<(String, List<HtItem>)> byMonth(List<HtItem> items) {
  final sorted = [...items];
  mergeSort(sorted, compare: (a, b) => b.date.compareTo(a.date));
  final out = <(String, List<HtItem>)>[];
  for (final i in sorted) {
    final m = htMonth(i.date);
    if (out.isNotEmpty && out.last.$1 == m) {
      out.last.$2.add(i);
    } else {
      out.add((m, [i]));
    }
  }
  return out;
}

/// Every word on the screen.
abstract final class HtWords {
  static const title = 'Your health, put together';
  static const line = 'One at a time. Nothing joins your records until you say it’s right.';
  static const right = 'It’s right';
  static const fix = 'Fix';
  static const remove = 'Remove';
  static const mine = 'It’s mine';
  static const notMine = 'Not mine';
  static const later = 'Later';
  static const save = 'Save';
  static const cancel = 'Cancel';
  static const undo = 'Undo';
  static const cont = 'Continue';
  static String progress(int at, int of) => '$at of $of';
  static String merged(int n) => '$n\u00A0copies, merged';
  static String from(List<String> places) => places.length == 1
      ? 'Both from ${places.single}'
      : 'From ${places.sublist(0, places.length - 1).join(', ')} and ${places.last}';
  static String says(String name) => 'This paper says $name';
  static String yourName(String name) => 'You’re $name. Is it yours? A desk may have typed it differently.';
  static const fixLine = 'Make it match the paper. Your doctor sees what you changed.';
  static const changed = 'Changed by you';
  static const via = 'Came in through your ABHA';
  static String kept(String what) => '$what is on your timeline.';
  static String setAside(String what, String place) => '$what set aside. It stays at $place.';
  static String notYours(String place) => 'Not yours. It stays at $place and won’t join your records.';
  static String yours(String name) => 'Yours. Kept with “$name” as the paper printed it.';
  static const fixedNow = 'Changed. The paper’s own words stay with it for your doctor.';
  static const timeline = 'Your timeline';
  static const empty = 'What you say is right lands here.';
  static const doneTitle = 'It’s all in one place';
  static const doneLine = 'A doctor sees it only when you share it.';
  static const onTimeline = 'on your timeline';
  static String since(DateTime first, int aside) =>
      '${htMonth(first)} to today${aside == 0 ? '' : ' · ${asideCount(aside)}'}';
  static String asideCount(int n) => '$n set aside';
  static const asideLabel = 'Set aside';
  static String staysAt(String place) => 'It stays at $place.';
  static const bringBack = 'Bring it back';
  static const noneTitle = 'Your timeline starts today';
  static const noneLine = 'No papers came in yet. What you told us is already here.';
  static const today = 'Today';
  static const noneSlot = 'Papers land here: from your ABHA, a photo, or a report you forward.';
  static const snap = 'Snap a paper';
  static const sendIn = 'Send one in';
  static const medNote = 'It goes in your records, not on your day. Only a doctor adds it there.';
  static const allergyNote = 'You told us this too.';
  static const labRange = 'Lab’s range';
  static const labMarked = 'Lab marked';
  static String moreValues(int n) => n == 1 ? '1 more value' : '$n more values';
  static String nameOnPaper(String name) => 'Name on the paper: $name';
}

/// What came in for Priya through her ABHA: the papers as they arrived, copies included.
final htPapers = <HtItem>[
  HtItem(
    id: 'visit',
    kind: HtKind.visit,
    title: 'Dr Anjali Mehta',
    madeBy: 'Shalby Hospital',
    date: DateTime(2026, 3, 12),
    detail: 'General medicine · Visit note, 2 pages',
    cameFrom: const ['Shalby Hospital'],
  ),
  HtItem(
    id: 'allergy',
    kind: HtKind.allergy,
    title: 'Penicillin',
    madeBy: 'Shalby Hospital',
    date: DateTime(2026, 3, 12),
    detail: 'Written in Dr Anjali Mehta’s visit note',
    cameFrom: const ['Shalby Hospital'],
    note: HtWords.allergyNote,
  ),
  HtItem(
    id: 'medicine',
    kind: HtKind.medicine,
    title: 'Paracetamol 650',
    madeBy: 'Shalby Hospital',
    date: DateTime(2026, 3, 12),
    detail: '${Sample.meds[1].amount} ${Sample.meds[1].when}',
    cameFrom: const ['Shalby Hospital'],
    note: HtWords.medNote,
  ),
  for (final (id, place) in const [('count-1', 'Neuberg Supratech'), ('count-2', 'Shalby Hospital')])
    HtItem(
      id: id,
      kind: HtKind.test,
      title: 'Blood count',
      madeBy: 'Neuberg Supratech',
      date: DateTime(2026, 3, 14),
      values: _count,
      cameFrom: [place],
    ),
  HtItem(
    id: 'vitamin',
    kind: HtKind.test,
    title: 'Vitamin D',
    madeBy: 'Neuberg Supratech',
    date: DateTime(2025, 9, 2),
    values: const [HtValue('25-OH Vitamin D', '18.2 ng/mL', range: '30–100', mark: 'Low')],
    cameFrom: const ['Neuberg Supratech'],
    nameOnPaper: 'Priya Shah',
  ),
  HtItem(
    id: 'vaccine',
    kind: HtKind.vaccine,
    title: 'Td vaccine',
    madeBy: 'Shalby Hospital',
    date: DateTime(2025, 6, 3),
    detail: 'Tetanus and diphtheria · 1 dose',
    cameFrom: const ['Shalby Hospital'],
  ),
  HtItem(
    id: 'xray',
    kind: HtKind.xray,
    title: 'Chest X-ray',
    madeBy: 'CIMS Hospital',
    date: DateTime(2025, 1, 20),
    detail: '1 image and the radiologist’s report',
    cameFrom: const ['CIMS Hospital'],
  ),
];

/// The blood count as Neuberg printed it, with Neuberg's own ranges.
const _count = [
  HtValue('Haemoglobin', '12.8 g/dL', range: '12.0–15.5'),
  HtValue('Platelet count', '2.10 lakh/cumm', range: '1.50–4.10'),
  HtValue('WBC count', '7,400 /cumm', range: '4,000–11,000'),
  HtValue('RBC count', '4.52 million/cumm', range: '3.80–4.80'),
  HtValue('PCV', '38.6 %', range: '36–46'),
  HtValue('MCV', '85.4 fL', range: '83–101'),
];

/// What the deck holds: the papers with their copies merged.
final htSample = mergeCopies(htPapers);

// ----------------------------------------------------------------------------------------------------------- the flow

/// Where the atlas opens it.
enum HtAt { start, merge, fix, name, done, none }

class PutTogetherFlow extends StatefulWidget {
  const PutTogetherFlow({super.key, this.at = HtAt.start, this.items});

  final HtAt at;

  /// What came in; the sample when null.
  final List<HtItem>? items;

  @override
  State<PutTogetherFlow> createState() => PutTogetherState();
}

enum _Move { none, right, aside }

@visibleForTesting
class PutTogetherState extends State<PutTogetherFlow> with TickerProviderStateMixin {
  late List<HtItem> _deck;
  final _kept = <HtItem>[];
  final _aside = <HtItem>[];
  final _order = <String, int>{};
  late int _total;
  bool _done = false;
  bool _none = false;
  bool _fixing = false;
  String? _said;
  ({HtItem item, bool kept})? _last;
  final _fresh = <String>{};
  final _typed = <String, TextEditingController>{};
  _Move _move = _Move.none;

  late final AnimationController _leave = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  late final AnimationController _merge = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final AnimationController _play = AnimationController(vsync: this, duration: const Duration(seconds: 2));

  /// What's on the timeline, for tests.
  List<HtItem> get kept => List.unmodifiable(_kept);
  List<HtItem> get aside => List.unmodifiable(_aside);
  List<HtItem> get deck => List.unmodifiable(_deck);

  @override
  void initState() {
    super.initState();
    final all = mergeCopies(widget.items ?? htPapers);
    for (var i = 0; i < all.length; i++) {
      _order[all[i].id] = i;
    }
    _total = all.length;
    // in the real app nothing has come in through ABHA yet (it waits for ABDM): the timeline starts from your words
    final at = context.getInheritedWidgetOfExactType<LiveWorld>() != null && widget.items == null
        ? HtAt.none
        : widget.at;
    switch (at) {
      case HtAt.start:
        _deck = [...all];
      case HtAt.merge || HtAt.fix:
        _kept.addAll(all.take(3));
        _deck = all.sublist(3);
        if (widget.at == HtAt.fix) _openFix();
      case HtAt.name:
        _kept.addAll(all.take(4));
        _deck = all.sublist(4);
      case HtAt.done:
        _deck = [];
        for (final i in all) {
          (i.kind == HtKind.xray ? _aside : _kept).add(i);
        }
        _done = true;
      case HtAt.none:
        _deck = [];
        _none = true;
        _total = 0;
    }
    if (_deck.isEmpty && !_none) _done = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_done) _startPlay();
      if (widget.at == HtAt.merge) _arrive();
    });
  }

  @override
  void dispose() {
    _leave.dispose();
    _merge.dispose();
    _play.dispose();
    _closeFix();
    super.dispose();
  }

  bool get _motion => porcelainMotion(context);

  void _startPlay() {
    if (_motion) {
      _play.duration = Duration(milliseconds: 500 + 160 * _kept.length);
      _play.forward(from: 0);
    } else {
      _play.value = 1;
    }
  }

  /// A new paper on top: copies slide into one (HT-01).
  void _arrive() {
    if (_deck.isEmpty) return;
    if (_deck.first.copies > 1 && _motion) {
      _merge.forward(from: 0);
    } else {
      _merge.value = 1;
    }
  }

  Future<void> _go(_Move m, VoidCallback apply) async {
    if (_leave.isAnimating || _deck.isEmpty) return;
    HapticFeedback.lightImpact();
    if (_motion) {
      setState(() => _move = m);
      await _leave.forward(from: 0);
      if (!mounted) return;
    }
    setState(() {
      apply();
      _move = _Move.none;
      _leave.value = 0;
      if (_deck.isEmpty) {
        _done = true;
        _said = null;
      }
    });
    if (_done) {
      _startPlay();
    } else {
      _arrive();
    }
  }

  void _right() {
    final top = _deck.first;
    _go(_Move.right, () {
      // the paper that flew, not whatever is on top now (an Undo can land mid-flight; HT-09)
      _deck.remove(top);
      if (!_kept.any((i) => i.id == top.id)) _kept.add(top);
      _fresh.add(top.id);
      _last = (item: top, kept: true);
      _said = top.nameOnPaper != null ? HtWords.yours(top.nameOnPaper!) : HtWords.kept(top.heading);
    });
  }

  void _setAside({bool notMine = false}) {
    final top = _deck.first;
    _go(_Move.aside, () {
      _deck.remove(top);
      if (!_aside.any((i) => i.id == top.id)) _aside.add(top);
      _last = (item: top, kept: false);
      _said = notMine ? HtWords.notYours(top.madeBy) : HtWords.setAside(top.heading, top.madeBy);
    });
  }

  void _undo() {
    final l = _last;
    if (l == null || _leave.isAnimating) return;
    HapticFeedback.selectionClick();
    setState(() {
      (l.kept ? _kept : _aside).removeWhere((i) => i.id == l.item.id);
      _deck.insert(0, l.item);
      _done = false;
      _last = null;
      _said = null;
    });
    _arrive();
  }

  void _bringBack(HtItem item) {
    if (_leave.isAnimating) return;
    HapticFeedback.selectionClick();
    setState(() {
      _aside.removeWhere((i) => i.id == item.id);
      _deck.insert(0, item);
      _done = false;
      _last = null;
      _said = null;
    });
    _arrive();
  }

  void _openFix() {
    _closeFix();
    for (final f in _deck.first.fields) {
      _typed[f.key] = TextEditingController(text: f.value)..addListener(_retype);
    }
    _fixing = true;
  }

  void _retype() => setState(() {});

  void _closeFix() {
    for (final t in _typed.values) {
      t.dispose();
    }
    _typed.clear();
    _fixing = false;
  }

  bool get _canSave => _typed.values.every((t) => t.text.trim().isNotEmpty);

  void _saveFix() {
    if (!_canSave) return;
    HapticFeedback.lightImpact();
    setState(() {
      final top = _deck.first;
      final fixed = top.fixed({for (final e in _typed.entries) e.key: e.value.text});
      _deck[0] = fixed;
      _closeFix();
      _last = null;
      _said = fixed.changed.isEmpty ? null : HtWords.fixedNow;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final sorting = !_done && !_none;
    final at = math.min(_total - _deck.length + 1, _total);
    final big = _big;
    final actions = sorting ? _actions() : null;
    final dockChild = sorting ? (big ? null : actions) : dock(HtWords.cont, () => to(context, 'G15'));
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 28),
              children: [
                Entrance(
                  index: 0,
                  child: Row(
                    children: [
                      BackCircle(onPressed: () => back(context)),
                      Expanded(child: Center(child: sorting ? _Count(HtWords.progress(at, _total)) : null)),
                      if (sorting)
                        TextLink(label: HtWords.later, onPressed: () => to(context, 'G15'))
                      else
                        const SizedBox(width: PorcelainSize.touchMin),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Entrance(
                  index: 1,
                  child: Semantics(
                    header: true,
                    child: Text(
                      _none
                          ? HtWords.noneTitle
                          : _done
                          ? HtWords.doneTitle
                          : HtWords.title,
                      style: PorcelainText.greeting.copyWith(color: c.ink),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Entrance(
                  index: 2,
                  child: Text(
                    _none
                        ? HtWords.noneLine
                        : _done
                        ? HtWords.doneLine
                        : HtWords.line,
                    style: PorcelainText.body.copyWith(color: c.muted),
                  ),
                ),
                if (sorting) ...[const SizedBox(height: 10), Entrance(index: 3, child: _deckView(context))],
                if (big && actions != null) ...[const SizedBox(height: 20), actions],
                if (_done) ...[
                  const SizedBox(height: 20),
                  Entrance(
                    index: 3,
                    child: _OneLine(kept: _kept, aside: _aside.length, play: _play),
                  ),
                ],
                const SizedBox(height: 30),
                Entrance(index: 4, child: _none ? _ownWords(context) : _timeline(context)),
                if (_aside.isNotEmpty && !_none) ...[const SizedBox(height: 28), _asideList(context)],
              ],
            ),
          ),
          if (dockChild != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                PorcelainSpace.s5,
                6,
                PorcelainSpace.s5,
                math.max(mq.padding.bottom, 0) + 16,
              ),
              child: dockChild,
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------------------------------------------ the dock

  /// At large text the actions sit under the paper instead of the dock, so the paper still has room.
  bool get _big => MediaQuery.textScalerOf(context).scale(10) > 15;

  Widget? _actions() {
    if (_deck.isEmpty) return null;
    final top = _deck.first;
    final busy = _leave.isAnimating;
    final Widget buttons;
    if (_fixing) {
      buttons = _Buttons(
        ink: HtWords.save,
        onInk: _canSave ? _saveFix : null,
        whites: [(HtWords.cancel, () => setState(_closeFix))],
      );
    } else if (top.nameOnPaper != null) {
      buttons = _Buttons(
        ink: HtWords.mine,
        onInk: busy ? null : _right,
        whites: [(HtWords.notMine, busy ? null : () => _setAside(notMine: true))],
      );
    } else {
      buttons = _Buttons(
        ink: HtWords.right,
        inkIcon: RisoGlyph.check,
        onInk: busy ? null : _right,
        whites: [
          (HtWords.fix, busy ? null : () => setState(_openFix)),
          (HtWords.remove, busy ? null : () => _setAside()),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Said(text: _fixing ? null : _said, onUndo: _last == null ? null : _undo),
        buttons,
      ],
    );
  }

  // ------------------------------------------------------------------------------------------------------ the deck

  Widget _deckView(BuildContext context) {
    final top = _deck.first;
    final behind = math.min(2, _deck.length - 1);
    final motion = _motion;
    return AnimatedSize(
      duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedBuilder(
        animation: Listenable.merge([_leave, _merge]),
        builder: (context, _) {
          final t = _move == _Move.none ? 0.0 : Curves.easeInOutCubic.transform(_leave.value);
          final m = Curves.easeOutCubic.transform(_merge.value);
          final moving = _move != _Move.none;
          final next = moving && _deck.length > 1 ? _deck[1] : null;
          // The paper on top, and while it leaves, the next one showing through as it comes up from the pile. Both are
          // keyed by their paper and built the same way, so the one underneath simply becomes the top one.
          final Matrix4 lift;
          if (_move == _Move.right) {
            lift = Matrix4.translationValues(0, 140 * t, 0)..scaleByDouble(1 - .1 * t, 1 - .1 * t, 1, 1);
          } else if (_move == _Move.aside) {
            lift = Matrix4.translationValues(-170 * t, 18 * t, 0)..rotateZ(-9 * math.pi / 180 * t);
          } else {
            lift = Matrix4.identity();
          }
          final paper = _Lift(
            key: ValueKey('paper-${top.id}'),
            opacity: 1 - const Interval(0, .6).transform(t),
            transform: lift,
            child: _Paper(
              item: top,
              merge: _merge.value,
              fixing: _fixing,
              typed: _typed,
              onFixDone: _saveFix,
              appear: true,
            ),
          );
          return Padding(
            padding: const EdgeInsets.only(top: 26),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = behind; i >= (next == null ? 1 : 2); i--)
                  Positioned.fill(
                    child: _Sheet(
                      layer: i - t,
                      sign: (_order[_deck[i].id] ?? i).isEven ? 1 : -1,
                      from: _deck[i].madeBy,
                    ),
                  ),
                if (next != null)
                  _Lift(
                    key: ValueKey('paper-${next.id}'),
                    opacity: 1,
                    transform: _Sheet.lift(1 - t, (_order[next.id] ?? 1).isEven ? 1 : -1),
                    behind: true,
                    child: _Paper(
                      item: next,
                      merge: next.copies > 1 ? 0 : 1,
                      fixing: false,
                      typed: _typed,
                      onFixDone: _saveFix,
                      ink: const Interval(.45, 1, curve: Curves.easeOut).transform(t),
                    ),
                  ),
                if (top.copies > 1 && m < 1)
                  Positioned.fill(
                    child: Opacity(
                      opacity: 1 - Interval(.75, 1).transform(m),
                      child: Transform.translate(
                        offset: Offset(64 * (1 - m), 6 * (1 - m)),
                        child: Transform.rotate(
                          angle: 6 * math.pi / 180 * (1 - m),
                          child: _Sheet(layer: 0, sign: 1, from: top.cameFrom.last, letterhead: true),
                        ),
                      ),
                    ),
                  ),
                paper,
              ],
            ),
          );
        },
      ),
    );
  }

  // -------------------------------------------------------------------------------------------------- the timeline

  Widget _timeline(BuildContext context) {
    final groups = byMonth(_kept);
    final rows = <Widget>[];
    var k = 0;
    final n = _kept.length;
    for (final (month, items) in groups) {
      rows.add(_MonthLabel(month));
      for (final i in items) {
        final idx = k++;
        rows.add(
          _Appear(
            key: ValueKey('row-${i.id}'),
            animate: _fresh.contains(i.id) && _motion,
            child: AnimatedBuilder(
              animation: _play,
              builder: (context, _) {
                final local = _done ? ((_play.value * (n + 1.5)) - idx).clamp(0.0, 1.0) : 1.0;
                return _Row(
                  title: i.heading,
                  caption: _caption(i),
                  bead: _Bead.kept(pop: local),
                  dim: 1 - .55 * (1 - local),
                );
              },
            ),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Label(_done || _kept.isEmpty ? HtWords.timeline : '${HtWords.timeline} · ${_kept.length}'),
        const SizedBox(height: 14),
        if (_kept.isEmpty)
          const _Row(title: HtWords.empty, bead: _Bead.slot(), quiet: true)
        else
          _Thread(children: rows),
      ],
    );
  }

  String _caption(HtItem i) => [
    '${i.madeBy} · ${htDate(i.date)}',
    if (i.copies > 1) HtWords.merged(i.copies),
    if (i.nameOnPaper case final n?) HtWords.nameOnPaper(n),
    if (i.changed.isNotEmpty) HtWords.changed,
  ].join(' · ');

  Widget _asideList(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Label(HtWords.asideLabel),
      const SizedBox(height: 14),
      for (final i in _aside)
        _Row(
          title: i.heading,
          caption: HtWords.staysAt(i.madeBy),
          bead: const _Bead.aside(),
          quiet: true,
          action: TextLink(label: HtWords.bringBack, onPressed: () => _bringBack(i)),
        ),
    ],
  );

  /// Nothing came in (HT-05): the timeline starts from what the person told us in G8 and G9 (in the real app, what
  /// they really told us; a part they skipped isn't on it).
  Widget _ownWords(BuildContext context) {
    final setup = LiveWorld.maybeOf(context)?.setup;
    final idParts = setup == null
        ? 'Blood group, allergies, what a doctor told you'
        : [
            if (setup.blood != null) 'Blood group ${setup.blood}',
            if (setup.allergies.isNotEmpty) setup.allergies.join(', '),
            if (setup.words.isNotEmpty) 'what a doctor told you',
          ].join(' · ');
    final strips = setup == null ? 3 : setup.strips.length;
    final call = setup == null ? Sample.mumma : setup.call?.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Label(HtWords.timeline),
        const SizedBox(height: 14),
        _Thread(
          children: [
            const _MonthLabel(HtWords.today),
            if (idParts.isNotEmpty)
              _Row(
                title: 'Your medical ID',
                caption: '$idParts · from you',
                bead: const _Bead.kind(RisoGlyph.calendar, PorcelainKind.fam),
              ),
            if (strips > 0)
              _Row(
                title: 'Your medicines',
                caption: setup == null
                    ? '3 strips you showed us'
                    : '$strips you typed from ${strips == 1 ? 'its strip' : 'their strips'}',
                bead: const _Bead.kind(RisoGlyph.capsule, PorcelainKind.now),
              ),
            if (call != null)
              _Row(
                title: 'Who to call',
                caption: '$call · first in an emergency',
                bead: const _Bead.kind(RisoGlyph.phone, PorcelainKind.fam),
              ),
            _Row(
              title: HtWords.noneSlot,
              bead: const _Bead.slot(),
              quiet: true,
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CapsuleButton(
                    label: HtWords.snap,
                    tone: CapsuleTone.white,
                    icon: RisoGlyph.plus,
                    onPressed: () => to(context, 'R4'),
                  ),
                  CapsuleButton(label: HtWords.sendIn, tone: CapsuleTone.white, onPressed: () => to(context, 'SEND')),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------- the pieces

/// "2 of 7": how far through the deck.
class _Count extends StatelessWidget {
  const _Count(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.pill)),
      child: Text(
        text,
        style: PorcelainText.label.copyWith(
          color: c.ink,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w800, letterSpacing: 1.2),
      ),
    );
  }
}

/// A paper in the deck, moved: the same build whether it's on top or coming up from underneath, so it keeps its state.
class _Lift extends StatelessWidget {
  const _Lift({super.key, required this.opacity, required this.transform, required this.child, this.behind = false});

  final double opacity;
  final Matrix4 transform;
  final bool behind;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    excluding: behind,
    child: Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform(transform: transform, alignment: Alignment.center, child: child),
    ),
  );
}

/// A paper further down the deck: blank, its maker's name faint across the top, tilted a little.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.layer, required this.sign, required this.from, this.letterhead = false});

  /// 0 on top, 1 just behind, 2 behind that; fractional while the deck moves up.
  final double layer;
  final int sign;
  final String from;
  final bool letterhead;

  /// Where a paper sits at [layer], for a paper coming up from the pile (its height isn't known here, so no cap).
  static Matrix4 lift(double layer, int sign) {
    final l = layer.clamp(0.0, 2.0);
    final angle = (1.6 + .9 * l) * math.pi / 180 * math.min(l, 1);
    final scale = 1 - .025 * l;
    return Matrix4.translationValues(sign * 5 * l, -9 * l, 0)
      ..rotateZ(sign * angle)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final l = layer.clamp(0.0, 2.0);
    return LayoutBuilder(
      builder: (context, box) {
        // The corners move about 12 px whatever the paper's height, so a tall paper (large text) doesn't swing wide.
        final most = math.atan(12 / math.max(box.maxHeight / 2, 1));
        final angle = math.min((1.6 + .9 * l) * math.pi / 180, most) * math.min(l, 1);
        return Transform.translate(
          offset: Offset(sign * 5 * l, -9 * l),
          child: Transform.rotate(
            angle: sign * angle,
            child: Transform.scale(scale: 1 - .025 * l, child: _blank(context)),
          ),
        );
      },
    );
  }

  Widget _blank(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      alignment: Alignment.topLeft,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.hero),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatCard,
      ),
      child: letterhead
          ? ExcludeSemantics(
              child: Text(
                from.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: PorcelainText.label.copyWith(color: c.faint, fontWeight: FontWeight.w800, letterSpacing: 1.2),
              ),
            )
          : null,
    );
  }
}

/// The paper on top: its letterhead (who made it, the date), what it is, what it says as printed, and the way it came.
class _Paper extends StatelessWidget {
  const _Paper({
    required this.item,
    required this.merge,
    required this.fixing,
    required this.typed,
    required this.onFixDone,
    this.ink = 1,
    this.appear = false,
  });

  final HtItem item;
  final double merge;

  /// How much of what's printed shows: the next paper's words come up as the one on top leaves.
  final double ink;

  /// Fades in when it first arrives on top (back from Undo); the one coming up from the pile is already there.
  final bool appear;
  final bool fixing;
  final Map<String, TextEditingController> typed;
  final VoidCallback onFixDone;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final pal = item.kind.pastel.palette(c);
    final pop = Curves.easeOutBack.transform(const Interval(.62, 1).transform(merge));
    final name = item.nameOnPaper;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: appear && porcelainMotion(context) ? 0 : 1, end: 1),
      duration: PorcelainTimes.quick,
      curve: Curves.easeOut,
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: Container(
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.hero),
          border: Border.all(color: c.hairline),
          boxShadow: p.shadows.floatHero,
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
        child: Opacity(
          opacity: ink,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (name != null && !fixing) ...[
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: c.warning,
                    borderRadius: BorderRadius.circular(PorcelainRadius.chip),
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(HtWords.says(name), style: PorcelainText.row.copyWith(color: c.warningDeep)),
                        const SizedBox(height: 2),
                        Text(HtWords.yourName(Sample.meFull), style: PorcelainText.sub.copyWith(color: c.warningDeep)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 10,
                runSpacing: 2,
                children: [
                  Text(
                    item.madeBy.toUpperCase(),
                    style: PorcelainText.label.copyWith(
                      color: c.muted,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    htDate(item.date),
                    style: PorcelainText.label.copyWith(
                      color: c.muted,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: c.hairline),
              const SizedBox(height: 16),
              Row(
                children: [
                  IconCircle(glyph: item.kind.glyph, kind: item.kind.pastel, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.kind.label.toUpperCase(),
                          style: PorcelainText.caption.copyWith(
                            color: pal.deep,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(item.heading, style: PorcelainText.title.copyWith(color: c.ink)),
                      ],
                    ),
                  ),
                ],
              ),
              if (fixing) ..._fixFields(context) else ..._reading(context, pop),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _reading(BuildContext context, double pop) {
    final c = Porcelain.of(context).colors;
    final shown = item.values.take(2).toList();
    return [
      if (item.detail case final d? when item.kind != HtKind.test) ...[
        const SizedBox(height: 12),
        Text(d, style: PorcelainText.body.copyWith(color: item.kind == HtKind.medicine ? c.ink : c.muted)),
      ],
      if (shown.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) Container(height: 1, color: c.hairline),
          _ValueLine(shown[i]),
        ],
        if (item.values.length > shown.length)
          Text(
            HtWords.moreValues(item.values.length - shown.length),
            style: PorcelainText.sub.copyWith(color: c.muted),
          ),
      ],
      if (item.note case final n?) ...[
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: RisoIcon(
                n == HtWords.allergyNote ? RisoGlyph.check : RisoGlyph.lock,
                size: 18,
                color: n == HtWords.allergyNote ? c.mintDeep : c.muted,
                printed: false,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                n,
                style: PorcelainText.sub.copyWith(
                  color: n == HtWords.allergyNote ? c.mintDeep : c.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
      if (item.copies > 1) ...[
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: Transform.scale(
            scale: .6 + .4 * pop,
            alignment: Alignment.centerLeft,
            child: Opacity(opacity: pop.clamp(0.0, 1.0), child: _Pill(HtWords.merged(item.copies))),
          ),
        ),
        const SizedBox(height: 6),
        Text(HtWords.from(item.cameFrom), style: PorcelainText.sub.copyWith(color: c.muted)),
      ],
      if (item.changed.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Align(alignment: Alignment.centerLeft, child: _Pill(HtWords.changed)),
      ],
      const SizedBox(height: 16),
      Text(
        HtWords.via,
        style: PorcelainText.caption.copyWith(color: c.faint, fontWeight: FontWeight.w600),
      ),
    ];
  }

  List<Widget> _fixFields(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return [
      const SizedBox(height: 14),
      Text(HtWords.fixLine, style: PorcelainText.sub.copyWith(color: c.muted)),
      for (final f in item.fields)
        if (typed[f.key] case final t?) ...[
          const SizedBox(height: 14),
          Text(
            f.label,
            style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          _FixField(controller: t, label: f.label, onDone: onFixDone),
        ],
    ];
  }
}

/// One value as printed: the number big and tabular, the lab's range and the lab's mark under it. No words of ours.
class _ValueLine extends StatelessWidget {
  const _ValueLine(this.v);

  final HtValue v;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final under = [
      if (v.range case final r?) '${HtWords.labRange} $r',
      if (v.mark case final m?) '${HtWords.labMarked} $m',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(v.name, style: PorcelainText.body.copyWith(color: c.muted)),
              Text(
                v.value,
                style: PorcelainText.headline.copyWith(
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (under.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(under, style: PorcelainText.caption.copyWith(color: c.muted)),
          ],
        ],
      ),
    );
  }
}

class _FixField extends StatelessWidget {
  const _FixField({required this.controller, required this.label, required this.onDone});

  final TextEditingController controller;
  final String label;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final style = PorcelainText.body.copyWith(color: c.ink);
    final empty = controller.text.trim().isEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(PorcelainRadius.chip),
        border: Border.all(color: empty ? c.errorDeep : c.hairlineStrong),
      ),
      child: Semantics(
        textField: true,
        label: label,
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            controller: controller,
            style: style,
            cursorColor: c.ink,
            minLines: 1,
            maxLines: 3,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onDone(),
            decoration: InputDecoration(
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              hintText: 'As it’s printed',
              hintStyle: style.copyWith(color: c.faint),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(PorcelainRadius.pill)),
      child: Text(
        text,
        style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// The ink action, and the white ones under it side by side.
class _Buttons extends StatelessWidget {
  const _Buttons({required this.ink, required this.onInk, required this.whites, this.inkIcon});

  final String ink;
  final VoidCallback? onInk;
  final RisoGlyph? inkIcon;
  final List<(String, VoidCallback?)> whites;

  @override
  Widget build(BuildContext context) {
    final stack = MediaQuery.textScalerOf(context).scale(10) > 15;
    final white = [
      for (final (label, onTap) in whites)
        CapsuleButton(label: label, onPressed: onTap, tone: CapsuleTone.white, expand: true),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CapsuleButton(label: ink, icon: inkIcon, onPressed: onInk, large: true, expand: true),
        const SizedBox(height: 8),
        if (stack)
          for (var i = 0; i < white.length; i++) ...[if (i > 0) const SizedBox(height: 8), white[i]]
        else
          Row(
            children: [
              for (var i = 0; i < white.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: white[i]),
              ],
            ],
          ),
      ],
    );
  }
}

/// What just happened, said once, with Undo while it can be undone.
class _Said extends StatelessWidget {
  const _Said({required this.text, required this.onUndo});

  final String? text;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = text;
    return AnimatedSize(
      duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: t == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t,
                        style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (onUndo != null) ...[const SizedBox(width: 8), TextLink(label: HtWords.undo, onPressed: onUndo)],
                  ],
                ),
              ),
            ),
    );
  }
}

/// Today in the sample world.
final htToday = DateTime(2026, 12, 8);

/// Done: your health drawn as one line, from the first thing on it to today. The line draws itself, each bead pops in
/// as it passes, things from the same weeks stack up, and the a waits at today's end.
class _OneLine extends StatelessWidget {
  const _OneLine({required this.kept, required this.aside, required this.play});

  final List<HtItem> kept;
  final int aside;
  final Animation<double> play;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final first = kept.map((i) => i.date).reduce((a, b) => a.isBefore(b) ? a : b);
    return PorcelainCard(
      hero: true,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 10,
            children: [
              Text(
                '${kept.length}',
                style: PorcelainText.display.copyWith(
                  color: c.ink,
                  height: 1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(HtWords.onTimeline, style: PorcelainText.headline.copyWith(color: c.ink)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(HtWords.since(first, aside), style: PorcelainText.sub.copyWith(color: c.muted)),
          const SizedBox(height: 18),
          ExcludeSemantics(
            child: AnimatedBuilder(
              animation: play,
              builder: (context, _) => _Spine(kept: kept, from: first, v: play.value),
            ),
          ),
        ],
      ),
    );
  }
}

class _Spine extends StatelessWidget {
  const _Spine({required this.kept, required this.from, required this.v});

  final List<HtItem> kept;
  final DateTime from;
  final double v;

  static const bead = 22.0;
  static const gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final start = DateTime(from.year, from.month);
    final span = htToday.difference(start).inDays.toDouble();
    final sorted = [...kept]..sort((a, b) => a.date.compareTo(b.date));
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth - 30;
        final placed = <(double, int)>[];
        double? lastX;
        var height = 0;
        for (final i in sorted) {
          final x = 8 + (w - 16) * (i.date.difference(start).inDays / span);
          if (lastX != null && (x - lastX).abs() < bead * .9) {
            height += 1;
            placed.add((lastX, height));
          } else {
            height = 0;
            lastX = x;
            placed.add((x, 0));
          }
        }
        final tall = placed.map((p) => p.$2).fold(0, math.max);
        final lineY = (tall + 1) * (bead + gap) + 6;
        final drawn = Curves.easeInOutCubic.transform((v * 1.15).clamp(0.0, 1.0)) * w;
        final years = [for (var y = start.year + (start.month == 1 ? 0 : 1); y <= htToday.year; y++) y];
        final labelStyle = PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700);
        return SizedBox(
          height: lineY + 30,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: lineY - 1,
                width: w,
                height: 2,
                child: ColoredBox(color: c.hairline),
              ),
              Positioned(
                left: 0,
                top: lineY - 1.5,
                width: drawn,
                height: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              for (final y in years)
                if ((DateTime(y).difference(start).inDays / span) case final f when f > .04 && f < .86) ...[
                  Positioned(
                    left: (w - 16) * f + 8 - .5,
                    top: lineY + 3,
                    width: 1,
                    height: 7,
                    child: ColoredBox(color: c.hairlineStrong),
                  ),
                  Positioned(
                    left: (w - 16) * f + 8 - 20,
                    width: 40,
                    top: lineY + 12,
                    child: Text('$y', textAlign: TextAlign.center, style: labelStyle),
                  ),
                ],
              Positioned(
                left: 0,
                top: lineY + 12,
                child: Text('${_monthShort(start)} ${start.year}', style: labelStyle),
              ),
              Positioned(
                right: 0,
                top: lineY + 12,
                child: Text(HtWords.today, style: labelStyle.copyWith(color: c.ink)),
              ),
              for (final (x, level) in placed)
                Positioned(
                  left: x - bead / 2,
                  top: lineY - (level + 1) * (bead + gap) - 2,
                  child: _Bead.kept(pop: ((drawn - x) / 36).clamp(0.0, 1.0), size: bead),
                ),
              Positioned(
                right: -2,
                top: lineY - 26,
                child: Transform.scale(
                  scale: Curves.easeOutBack.transform(((v - .8) / .2).clamp(0.0, 1.0)),
                  alignment: Alignment.bottomCenter,
                  child: const AMark(size: 30),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _monthShort(DateTime d) => _monthNames[d.month - 1].substring(0, 3);

/// The thread down the timeline: a hairline through the beads.
class _Thread extends StatelessWidget {
  const _Thread({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Stack(
      children: [
        Positioned(
          left: _Bead.standard / 2 - .5,
          top: 10,
          bottom: 22,
          width: 1,
          child: ColoredBox(color: c.hairlineStrong),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ],
    );
  }
}

class _MonthLabel extends StatelessWidget {
  const _MonthLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: _Bead.standard,
            child: Center(
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: c.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.hairlineStrong, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: PorcelainText.label.copyWith(color: c.ink, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

enum _BeadLook { kept, aside, slot, kind }

/// A bead on the thread: a mint tick once it's right; grey when set aside; dashed where papers will land; a kind's
/// pastel for the person's own words.
class _Bead extends StatelessWidget {
  const _Bead.kept({this.pop = 1, this.size = 32}) : look = _BeadLook.kept, glyph = null, kind = null;
  const _Bead.aside() : look = _BeadLook.aside, pop = 1, size = 32, glyph = null, kind = null;
  const _Bead.slot() : look = _BeadLook.slot, pop = 1, size = 32, glyph = null, kind = null;
  const _Bead.kind(this.glyph, this.kind) : look = _BeadLook.kind, pop = 1, size = 32;

  static const standard = 32.0;

  final double size;

  final _BeadLook look;
  final double pop;
  final RisoGlyph? glyph;
  final PorcelainKind? kind;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    switch (look) {
      case _BeadLook.kept:
        final s = Curves.easeOutBack.transform(pop.clamp(0.0, 1.0));
        return SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: c.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.hairlineStrong),
                ),
              ),
              Transform.scale(
                scale: s,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(color: c.mint, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: RisoIcon(RisoGlyph.check, size: size * .5, color: c.mintDeep, printed: false),
                ),
              ),
            ],
          ),
        );
      case _BeadLook.aside:
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: c.stack1,
            shape: BoxShape.circle,
            border: Border.all(color: c.hairline),
          ),
          alignment: Alignment.center,
          child: RisoIcon(RisoGlyph.records, size: 16, color: c.muted, printed: false),
        );
      case _BeadLook.slot:
        return CustomPaint(size: Size.square(size), painter: _DashedRing(c.faint, c.surface));
      case _BeadLook.kind:
        return IconCircle(glyph: glyph!, kind: kind, size: size);
    }
  }
}

class _DashedRing extends CustomPainter {
  _DashedRing(this.color, this.fill);

  final Color color;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1;
    final o = size.center(Offset.zero);
    canvas.drawCircle(o, r, Paint()..color = fill);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: o, radius: r), a, math.pi / n * .9, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color || old.fill != fill;
}

/// One row on the thread.
class _Row extends StatelessWidget {
  const _Row({required this.title, required this.bead, this.caption, this.quiet = false, this.action, this.dim = 1});

  final String title;
  final String? caption;
  final Widget bead;
  final bool quiet;
  final Widget? action;
  final double dim;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final cap = caption;
    final act = action;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Opacity(
        opacity: dim.clamp(0.0, 1.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bead,
            const SizedBox(width: 14),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: quiet
                          ? PorcelainText.body.copyWith(color: c.muted)
                          : PorcelainText.row.copyWith(color: c.ink),
                    ),
                    if (cap != null) ...[
                      const SizedBox(height: 2),
                      Text(cap, style: PorcelainText.sub.copyWith(color: c.muted)),
                    ],
                    if (act != null) ...[const SizedBox(height: 8), act],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row that has just landed opens its place and its bead pops (only for what was just checked).
class _Appear extends StatefulWidget {
  const _Appear({super.key, required this.animate, required this.child});

  final bool animate;
  final Widget child;

  @override
  State<_Appear> createState() => _AppearState();
}

class _AppearState extends State<_Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: widget.animate ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grow = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return SizeTransition(
      sizeFactor: grow,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: grow,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, -.4), end: Offset.zero).animate(grow),
          child: widget.child,
        ),
      ),
    );
  }
}
