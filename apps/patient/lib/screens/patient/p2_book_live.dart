// Booking a token in the real app (plan/deep/03-find-and-book.md, F3 → F8), on the live booking service: the same drawn
// screens as the atlas, with the real kinds of doctor, places, doctors, tokens and people. Never ranked by who pays; no
// stars; distance worked out on the phone; paid at the desk (nothing is paid in the app until payments switch on). Each
// read waits as a skeleton and, when it can't reach the account, says what to do (Try again), never a sample.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/abroad/abroad.dart' show AbroadWords;
import '../../features/book/book.dart' hide Bead;
import '../../features/book/book.dart' as booking show Bead;
import '../../features/pad/plan_screens.dart' show planText;
import '../../features/pad/rx.dart';
import '../../features/pad/rx_paper.dart' show RxCopy;
import '../../features/network/network.dart' show NetWords, RefStatus, Referral;
import '../../shared/safety_screen.dart' show screenText;
import '../kit.dart';

part 'p2_visit_live.dart';

/// The booking holder of the real app; these screens are only built inside one.
LiveBook _bookOf(BuildContext context) => LiveWorld.read(context)!.book!;

// ---------------------------------------------------------------------------------------------------------- reading

/// One read from the live service: a skeleton while it comes, Try again when it can't (EN's rule, SK-01).
class _Read<T> extends StatefulWidget {
  const _Read({super.key, required this.read, required this.skeleton, required this.builder});

  final Future<T> Function() read;
  final Widget skeleton;
  final Widget Function(BuildContext context, T value, VoidCallback again) builder;

  @override
  State<_Read<T>> createState() => _ReadState<T>();
}

class _ReadState<T> extends State<_Read<T>> {
  late Future<T> _read = widget.read();

  void _again() => setState(() {
    _read = widget.read();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _read,
    builder: (context, s) {
      if (s.hasError) return _CantReach(onRetry: _again);
      if (s.connectionState != ConnectionState.done) return widget.skeleton;
      return widget.builder(context, s.data as T, _again);
    },
  );
}

class _CantReach extends StatelessWidget {
  const _CantReach({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Stacked([
    const OfflinePill(label: 'Can’t reach ApneDoctors right now.'),
    const Txt.sub(BookCopy.couldNotLoad),
    CapsuleButton(label: BookCopy.tryAgain, tone: CapsuleTone.white, onPressed: onRetry),
  ], gap: 12);
}

/// A card still to come: its title and two lines as soft blocks.
class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({this.label, this.seed = 0});

  final String? label;
  final int seed;

  @override
  Widget build(BuildContext context) => PorcelainCard(
    child: Skeleton(
      label: label,
      child: Stacked([
        SkeletonLine(style: PorcelainText.row, widthFactor: const [.62, .5, .72][seed % 3]),
        SkeletonLine(style: PorcelainText.sub, widthFactor: const [.8, .7, .76][seed % 3]),
        SkeletonLine(style: PorcelainText.label, widthFactor: const [.44, .5, .38][seed % 3]),
      ], gap: 6),
    ),
  );
}

Widget _skeletons(String label, {int n = 3}) => Column(
  children: [
    for (var i = 0; i < n; i++) ...[_CardSkeleton(label: i == 0 ? label : null, seed: i), const SizedBox(height: 12)],
  ],
);

/// A choice that shows what's picked (the atlas's chip, kept in step with the screen's own state).
Widget _choice(String label, {required bool on, required VoidCallback onTap, bool faded = false}) {
  final chip = PzChip(label, key: ValueKey((label, on)), on: on, kind: PorcelainKind.visit, onTap: onTap);
  return faded ? Opacity(opacity: .4, child: IgnorePointer(child: chip)) : chip;
}

// ------------------------------------------------------------------------------------------------ F3 which kind

/// F3: what it's about, in their words, finds the kind of doctor from our own descriptions (never a diagnosis); crisis
/// and emergency words are screened first, with the numbers to call.
class LiveDepartment extends StatefulWidget {
  const LiveDepartment({super.key});

  /// The kinds whose own words share a word with what was typed (3 letters or more, never a filler word like "and");
  /// when more than one fits, general medicine first (F3-01).
  static List<DepartmentCount> matching(List<DepartmentCount> all, String typed) {
    final words = typedWords(typed);
    if (words.isEmpty) return all;
    final out = [
      for (final d in all)
        if (words.any((w) => _fits(kindWords(d.department), w))) d,
    ];
    out.sort((a, b) => (a.department == Department.general ? 0 : 1) - (b.department == Department.general ? 0 : 1));
    return out;
  }

  /// A word, or its plain singular ("knees" as "knee").
  static bool _fits(Set<String> kind, String w) =>
      kind.contains(w) || (w.length > 3 && w.endsWith('s') && kind.contains(w.substring(0, w.length - 1)));

  /// What was typed as plain words, without the ones that say nothing about where to go.
  static List<String> typedWords(String typed) => [
    for (final w in typed.toLowerCase().split(RegExp(r'[^a-z]+')))
      if (w.length >= 3 && !_filler.contains(w)) w,
  ];

  static const _filler = {
    'and', 'the', 'for', 'with', 'have', 'has', 'had', 'since', 'from', 'very', 'not', 'but', 'my', 'her', 'his',
    'its', 'was', 'are', 'got', 'get', 'some', 'lot', 'bit', 'day', 'days', 'week', 'weeks', 'feel', 'feeling', 'like',
    'also', 'too', 'all', 'any', 'can', 'cant', 'dont', 'what', 'when', 'how', 'this', 'that', 'there', 'want', 'need',
  };

  /// A kind's own words, and the everyday words people use for it (ours, never a condition's name).
  static Set<String> kindWords(Department d) => {
    for (final w in '${d.label} ${d.line}'.toLowerCase().split(RegExp(r'[^a-z]+')))
      if (w.length >= 3 && !_filler.contains(w)) ...{w, if (w.endsWith('s')) w.substring(0, w.length - 1)},
    ...?_everyday[d],
  };

  static const _everyday = {
    Department.general: {'cold', 'cough', 'temperature', 'headache', 'tired', 'vomiting', 'loose'},
    Department.skin: {'rash', 'itch', 'itching', 'acne', 'pimple', 'pimples', 'hair'},
    Department.mind: {
      'anxious', 'anxiety', 'panic', 'sad', 'low', 'stressed', 'lonely', 'overthinking', 'worried', 'worry', 'mood',
      'sleep', 'angry', 'anger', 'focus',
    },
    Department.women: {'period', 'pregnant', 'pregnancy', 'breast', 'vaginal'},
    Department.eyes: {'eye', 'vision', 'blurry'},
    Department.teeth: {'tooth', 'toothache', 'gum'},
    Department.ent: {'ear', 'throat', 'nose', 'sinus'},
    Department.bones: {'bone', 'joint', 'knee', 'back', 'sprain', 'shoulder'},
    Department.children: {'baby', 'child', 'kid', 'son', 'daughter'},
  };

  /// F3-03: private topics, for which a woman doctor is offered (only on this phone).
  static bool privateTopic(String typed) =>
      typedWords(typed).any(const {'period', 'periods', 'pregnant', 'pregnancy', 'breast', 'vaginal', 'sex', 'sexual',
          'private', 'discharge', 'contraception'}.contains);

  @override
  State<LiveDepartment> createState() => _LiveDepartmentState();
}

class _LiveDepartmentState extends State<LiveDepartment> {
  final _words = TextEditingController();

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  void _pick(Department? d) {
    final book = _bookOf(context);
    book
      ..department = d
      ..startOver();
    to(context, 'F1-list');
  }

  void _dial(String number) => LiveWorld.read(context)?.save(OpenLink(Uri(scheme: 'tel', path: number)));

  @override
  Widget build(BuildContext context) {
    final book = _bookOf(context);
    final typed = _words.text;
    final crisis = typed.trim().isEmpty ? null : screenText(typed);
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'What’s it about?',
      line: BookCopy.whichKindLede,
      action: dock('See all places near you', () => _pick(null)),
      footer: TextLink(label: 'Not sure? Start with general medicine', onPressed: () => _pick(Department.general)),
      body: Stacked([
        PzInput(
          controller: _words,
          hint: 'Like “eye”, “skin”, “fever”',
          icon: RisoGlyph.search,
          onChanged: (_) => setState(() {}),
        ),
        if (crisis != null)
          PorcelainCard(
            child: Stacked([
              Txt.sub(crisis.reply),
              for (final n in crisis.calls)
                CapsuleButton(label: 'Call $n', tone: CapsuleTone.sos, expand: true, onPressed: () => _dial(n)),
            ], gap: 10),
          ),
        _Read<List<DepartmentCount>>(
          read: book.service.departments,
          skeleton: _skeletons('Finding the kinds of doctor'),
          builder: (context, all, _) {
            final shown = LiveDepartment.matching(all, typed);
            final mind = crisis == null && shown.isNotEmpty && shown.first.department == Department.mind;
            final private = LiveDepartment.privateTopic(typed);
            if (shown.isEmpty) {
              return const Txt.sub('None of our kinds of doctor use those words. Start with general medicine below.');
            }
            return Stacked([
              // F3-02: a mind phrase that isn't a crisis: the kind of doctor for it, and someone to talk to now
              if (mind)
                const Txt.sub(BookCopy.mindLine),
              if (mind)
                CapsuleButton(
                  label: 'Call 14416, Tele-MANAS',
                  tone: CapsuleTone.white,
                  expand: true,
                  onPressed: () => _dial('14416'),
                ),
              // F3-03: a private topic: a woman doctor, chosen only on this phone
              if (private)
                ListCard(
                  children: [
                    ToggleRow(
                      BookCopy.womenOnly,
                      subtitle: (LiveWorld.read(context)?.me.teen ?? false)
                          ? BookCopy.womenOnlyTeen
                          : BookCopy.womenOnlyLine,
                      on: book.womenOnly,
                      glyph: RisoGlyph.lock,
                      kind: PorcelainKind.later,
                      onChanged: (v) => setState(() => book.womenOnly = v),
                    ),
                  ],
                ),
              for (final d in shown)
                PorcelainCard(
                  onTap: () => _pick(d.department),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const IconCircle(glyph: RisoGlyph.care, kind: PorcelainKind.visit),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Stacked([
                          Txt.row(d.department.label),
                          Txt.sub(d.department.line, muted: true),
                          Txt.label(
                            d.doctors == 0
                                ? 'No doctors here yet'
                                : (d.today > 0 ? BookCopy.inToday(d.today) : 'Book for when they’re in'),
                          ),
                        ], gap: 4),
                      ),
                    ],
                  ),
                ),
            ], gap: 12);
          },
        ),
        SosStrip(onTap: () => to(context, 'SOS')),
      ]),
    );
  }
}

// -------------------------------------------------------------------------------------------------- F1 places

/// F1 as a list: places for that kind of doctor, shortest wait or nearest (worked out on the phone), never by who pays.
class LivePlaces extends StatefulWidget {
  const LivePlaces({super.key});

  @override
  State<LivePlaces> createState() => _LivePlacesState();
}

class _LivePlacesState extends State<LivePlaces> {
  var _nearest = false;
  var _openOnly = false;
  late final LiveBook _book = _bookOf(context);
  Future<List<Place>> _read() => _book.service.places(department: _book.department);

  Future<void> _sort(bool nearest) async {
    if (!nearest) return setState(() => _nearest = false);
    if (_book.here == null) {
      // LP first: what location is for, then the phone's own ask on Allow; or an area typed instead (LP-03)
      await GoRouter.of(context).push<void>('/s/LP');
      if (!mounted) return;
      if (_book.here == null) return setState(() {});
    }
    setState(() => _nearest = true);
  }

  List<Place> _ordered(List<Place> all) {
    final here = _book.here;
    final area = _book.area;
    final shown = [
      for (final p in all)
        if ((!_openOnly || p.openNow) && (area == null || (p.info.pincode == area.pin && p.info.city == area.name))) p,
    ];
    int byWait(Place a, Place b) {
      if (a.openNow != b.openNow) return a.openNow ? -1 : 1;
      final wa = a.shortest?.today.waitMinutes ?? 1 << 20, wb = b.shortest?.today.waitMinutes ?? 1 << 20;
      return wa != wb ? wa.compareTo(wb) : a.info.name.compareTo(b.info.name);
    }

    return shown..sort(
      _nearest && here != null ? (a, b) => (a.info.kmFrom(here) ?? 1e9).compareTo(b.info.kmFrom(here) ?? 1e9) : byWait,
    );
  }

  Widget _card(BuildContext context, Place p, DateTime now) {
    final km = p.info.kmFrom(_book.here);
    final best = p.shortest;
    return PorcelainCard(
      onTap: () {
        _book.placeId = p.info.id;
        to(context, 'F2');
      },
      child: Stacked([
        Row(
          children: [
            Expanded(child: Txt.row(p.info.name)),
            if (km != null) Txt.label(BookCopy.km(km), muted: true, tabular: true),
          ],
        ),
        Row(
          children: [
            if (p.openNow) ...[const LiveDot(), const SizedBox(width: 8)],
            Expanded(
              child: Txt.sub(
                p.openNow && best != null
                    ? '${BookCopy.wait(best.today)} · ${BookCopy.inToday(p.inToday.length)}'
                    : BookCopy.nextAt(p.nextFree, now),
                muted: true,
              ),
            ),
          ],
        ),
        Txt.label(
          [
            if (p.openTill case final m? when p.openNow) BookCopy.openTill(m),
            BookCopy.feeRange(p.feeMin, p.feeMax),
            if (p.info.city.isNotEmpty) p.info.city,
          ].join(' · '),
          muted: true,
        ),
      ], gap: 6),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = clock.now();
    return PlainPage(
      title: _book.department?.label ?? 'Care near you',
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedCapsule<bool>(
                options: const [(false, BookCopy.shortestWait), (true, BookCopy.nearest)],
                selected: _nearest,
                onChanged: _sort,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrapped([_choice(BookCopy.openNow, on: _openOnly, onTap: () => setState(() => _openOnly = !_openOnly))]),
        if (_book.area case final a?) ...[
          const SizedBox(height: 10),
          Txt.caption(BookCopy.inArea(a.name, a.pin)),
          const SizedBox(height: 8),
          Wrapped([_choice(BookCopy.everywhere, on: false, onTap: () => setState(() => _book.area = null))]),
        ],
        const SizedBox(height: 14),
        _Read<List<Place>>(
          read: _read,
          skeleton: _skeletons('Finding care near you', n: 4),
          builder: (context, all, _) {
            final shown = _ordered(all);
            if (all.isEmpty) {
              return InfoCard(title: 'No doctors here yet', lines: const [BookCopy.nobodyYetWhy]);
            }
            if (shown.isEmpty) {
              return Stacked([
                const Txt.sub(BookCopy.nothingMatches),
                CapsuleButton(
                  label: BookCopy.clearFilters,
                  tone: CapsuleTone.white,
                  onPressed: () => setState(() {
                    _openOnly = false;
                    _book.area = null;
                  }),
                ),
              ], gap: 10);
            }
            return Column(
              children: [
                for (final p in shown) ...[_card(context, p, now), const SizedBox(height: 12)],
              ],
            );
          },
        ),
        const Txt.caption(
          'Sorted by wait and distance only. Never by who pays us. Distance is worked out on your phone.',
        ),
        const SizedBox(height: 14),
        // a code from a place's desk or poster finds it directly (V4)
        CapsuleButton(label: BookCopy.typeCode, tone: CapsuleTone.white, onPressed: () => to(context, 'V4')),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------- F2 the place

/// F2: the place, open till when, what's on site, and today's doctors, shortest wait first.
class LivePlace extends StatelessWidget {
  const LivePlace({super.key});

  @override
  Widget build(BuildContext context) {
    final book = _bookOf(context);
    final id = book.placeId;
    final now = clock.now();
    return _Read<Place?>(
      read: () async => id == null ? null : book.service.place(id),
      skeleton: DetailScaffold(
        title: '',
        onBack: () => back(context),
        hero: const _CardSkeleton(label: 'Opening the place'),
      ),
      builder: (context, p, again) {
        if (p == null) {
          return DetailScaffold(
            title: 'This place',
            onBack: () => back(context),
            hero: const Txt.sub('Nobody here can take a booking right now. Pick another place.'),
          );
        }
        final c = Porcelain.of(context).colors;
        bool shows(DoctorRow d) => !book.womenOnly || d.woman;
        final inToday = [
          for (final d in p.inToday)
            if (shows(d)) d,
        ]..sort((a, b) => a.today.waitMinutes.compareTo(b.today.waitMinutes));
        final later = [
          for (final d in p.doctors)
            if (!d.today.inToday && shows(d)) d,
        ];
        void pick(DoctorRow d) {
          book.doctorId = d.id;
          book.token = null;
          to(context, 'F5');
        }

        return DetailScaffold(
          title: p.info.name,
          onBack: () => back(context),
          topRight: CapsuleButton(
            label: BookCopy.directions,
            icon: RisoGlyph.pin,
            tone: CapsuleTone.white,
            onPressed: () => LiveWorld.read(context)?.save(OpenLink(p.info.directions)),
          ),
          hero: Stacked([
            Row(
              children: [
                if (p.openNow) ...[const LiveDot(), const SizedBox(width: 8)],
                Expanded(
                  child: Txt.sub(
                    [
                      if (p.openTill case final m? when p.openNow) BookCopy.openTill(m) else 'Closed now',
                      if (p.info.where.isNotEmpty) p.info.where,
                    ].join(' · '),
                  ),
                ),
              ],
            ),
            if (p.info.facilities.isNotEmpty)
              Wrapped([
                for (final f in p.info.facilities) KindPill(label: f.label, palette: PorcelainKind.visit.palette(c)),
              ]),
          ], gap: 8),
          sections: [
            // F3-03: only women doctors, as chosen on F3 (on this phone only)
            if (book.womenOnly)
              Stacked([
                Txt.sub(inToday.isEmpty && later.isEmpty ? BookCopy.noWomenHere : BookCopy.womenOnlyOn),
                CapsuleButton(
                  label: BookCopy.showEveryone,
                  tone: CapsuleTone.white,
                  onPressed: () {
                    book.womenOnly = false;
                    again();
                  },
                ),
              ], gap: 10),
            if (inToday.isNotEmpty)
              Section(
                'Doctors in today, shortest wait first',
                child: ListCard(
                  children: [
                    for (final d in inToday)
                      personRow(
                        d.fullName,
                        sub:
                            '${d.speciality ?? d.department.label} · ${_todayWords(d.today, now)} · '
                            '${BookCopy.fee(d.feeRupees)}'
                            // F2-02: a paused doctor says so here too, not only on their own page
                            '${_pausedTail(d, now)}',
                        kind: PorcelainKind.visit,
                        live: true,
                        onTap: () => pick(d),
                      ),
                  ],
                ),
              ),
            if (later.isNotEmpty)
              Section(
                'Not in today',
                child: ListCard(
                  children: [
                    for (final d in later)
                      personRow(
                        d.fullName,
                        sub:
                            '${d.speciality ?? d.department.label} · ${BookCopy.nextAt(d.nextFree, now)}'
                            '${_pausedTail(d, now)}',
                        kind: PorcelainKind.visit,
                        onTap: () => pick(d),
                      ),
                  ],
                ),
              ),
            const Txt.caption('No stars or reviews. Waits come from today’s real queue.'),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------------------------------------------- F5 the doctor

/// F5: who they are (registration checked), today at the place, and their tokens for the next two weeks.
class LiveDoctor extends StatefulWidget {
  const LiveDoctor({super.key});

  @override
  State<LiveDoctor> createState() => _LiveDoctorState();
}

class _LiveDoctorState extends State<LiveDoctor> {
  late final LiveBook _book = _bookOf(context);
  late final DateTime _now = clock.now();
  late final List<DateTime> _days = bookingDays(_now);
  late DateTime _day = _book.token == null ? _days.first : istDay(_book.token!.at);

  @override
  Widget build(BuildContext context) {
    final id = _book.doctorId;
    return _Read<DoctorProfile?>(
      read: () async => id == null ? null : _book.service.doctor(id),
      skeleton: DetailScaffold(
        title: '',
        onBack: () => back(context),
        hero: const _CardSkeleton(label: 'Opening the doctor'),
      ),
      builder: (context, d, _) {
        if (d == null) {
          return DetailScaffold(title: 'This doctor', onBack: () => back(context), hero: const Txt.sub(BookCopy.gone));
        }
        final r = d.row;
        final paused = r.pausedUntil != null && r.pausedUntil!.isAfter(_now);
        final token = _book.token;
        return DetailScaffold(
          title: d.fullName,
          onBack: () => back(context),
          action: d.own
              ? null
              : dock(
                  token == null ? BookCopy.pickATime : BookCopy.takeToken(token.token),
                  token == null ? null : () => to(context, 'F6'),
                ),
          hero: Stacked([
            Row(
              children: [
                Initial(d.fullName, kind: PorcelainKind.visit, size: 64),
                const SizedBox(width: 14),
                Expanded(
                  child: Stacked([
                    Txt.row([r.speciality ?? r.department.label, BookCopy.years(r.since, _now)].join(' · ')),
                    Txt.sub(r.department.line, muted: true),
                  ], gap: 4),
                ),
              ],
            ),
            Txt.label('${BookCopy.registered(d.council, d.registrationNumber)} · ${BookCopy.checked}', muted: true),
            if (r.languages.isNotEmpty) Txt.label(r.languages.join(' · ')),
            if (d.own) const Txt.sub(BookCopy.own),
            if (paused) Txt.sub(BookCopy.backAt(r.pausedUntil!, _now)),
            // F5-01: nothing free in the 14 days that can be booked: said once, with others like them
            if (!d.own && !paused && r.nextFree == null) ...[
              Txt.row(BookCopy.fullyBooked(_now)),
              CapsuleButton(
                label: BookCopy.findOthers,
                tone: CapsuleTone.white,
                onPressed: () {
                  _book.department = r.department;
                  to(context, 'F1-list');
                },
              ),
            ],
          ], gap: 10),
          sections: [
            Section(
              'At ${d.place.name}',
              child: ListCard(
                indent: 16,
                children: [
                  ListRow(
                    title: '${BookCopy.visitFee(r.feeRupees)}, paid at the desk',
                    subtitle: '${BookCopy.followUpLabel}: ${BookCopy.followUp(d.followUpDays).toLowerCase()}',
                    chevron: false,
                  ),
                  if (r.today.inToday)
                    ListRow(
                      title: d.room ?? 'In today',
                      subtitle: r.today.notStarted(_now)
                          ? BookCopy.startsAt(r.today.inFrom!)
                          : '${BookCopy.nowSeeing(r.today.nowSeeing)} · ${_todayWords(r.today, _now)}',
                      live: true,
                      chevron: false,
                    ),
                ],
              ),
            ),
            if (!d.own)
              Section(
                'Tokens',
                child: Stacked([
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final day in _days)
                          _choice(
                            day == _days.first ? 'Today' : '${BookCopy.chipWeekday(day, _now)} ${day.day}',
                            on: day == _day,
                            onTap: () => setState(() => _day = day),
                          ),
                      ],
                    ),
                  ),
                  _Read<List<TokenTime>>(
                    key: ValueKey(_day),
                    read: () => _book.service.tokens(d.id, _day),
                    skeleton: Skeleton(
                      label: 'Finding free tokens',
                      child: Wrapped([
                        for (var i = 0; i < 6; i++)
                          const SizedBox(width: 96, child: SkeletonLine(style: PorcelainText.row)),
                      ]),
                    ),
                    builder: (context, tokens, _) {
                      if (tokens.isEmpty) return const Txt.sub(BookCopy.closedThatDay);
                      if (!tokens.any((t) => t.free)) return const Txt.sub(BookCopy.noTimesThatDay);
                      return Wrapped([
                        for (final t in tokens)
                          _choice(
                            '${t.token} · ${BookCopy.time(t.at)}',
                            on: token?.token == t.token && token?.at == t.at,
                            faded: !t.free,
                            onTap: () => setState(() => _book.token = t),
                          ),
                      ]);
                    },
                  ),
                  const Txt.caption(BookCopy.indiaTime),
                ], gap: 12),
              ),
            const Txt.caption(BookCopy.noStars),
          ],
        );
      },
    );
  }
}

// --------------------------------------------------------------------------------------------------------- F6 who

/// F6: who the token is for (you, or someone whose visits you manage; adults add family), and their words for the
/// doctor (optional, only the doctor reads them).
class LiveWho extends StatefulWidget {
  const LiveWho({super.key});

  @override
  State<LiveWho> createState() => _LiveWhoState();
}

class _LiveWhoState extends State<LiveWho> {
  late final LiveBook _book = _bookOf(context);
  late final _reason = TextEditingController(text: _book.reason);
  final _name = TextEditingController();
  final _year = TextEditingController();
  var _adding = false;
  var _saving = false;
  String _relation = 'mother';
  String? _wrong;
  List<Person> _added = const [];

  @override
  void dispose() {
    _reason.dispose();
    _name.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final year = int.tryParse(_year.text.trim());
    final now = clock.now().year;
    if (_name.text.trim().length < 2) return setState(() => _wrong = BookCopy.nameNeeded);
    if (year == null || year < now - 120 || year > now) return setState(() => _wrong = BookCopy.yearNeeded(now));
    setState(() {
      _saving = true;
      _wrong = null;
    });
    final r = await _book.service.savePerson(name: _name.text.trim(), relation: _relation, birthYear: year);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.person case final p?) {
        _added = [..._added, p];
        _book.person = p;
        _adding = false;
        _name.clear();
        _year.clear();
      } else {
        _wrong = BookCopy.refused(r.word ?? 'failed');
      }
    });
  }

  Widget _who(String name, String sub, {required bool on, required VoidCallback onTap}) => PorcelainCard(
    onTap: onTap,
    child: Semantics(
      selected: on,
      child: Row(
        children: [
          Initial(name, size: 44),
          const SizedBox(width: 14),
          Expanded(child: Stacked([Txt.row(name), Txt.sub(sub, muted: true)], gap: 2)),
          if (on) const RisoIcon(RisoGlyph.check, size: 22),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final me = LiveWorld.maybeOf(context)!.me;
    final chosen = _book.person;
    final long = _reason.text.length > 200;
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'Who is this visit for?',
      line: BookCopy.whoLede,
      action: dock(BookCopy.continueWith(chosen?.name ?? (me.first.isEmpty ? 'you' : me.first)), () {
        if (_reason.text.length > 200) return;
        _book.reason = _reason.text.trim();
        to(context, 'F7');
      }),
      body: Stacked([
        _who(
          me.first.isEmpty ? 'You' : me.first,
          BookCopy.meLine(me.age),
          on: chosen == null,
          onTap: () => setState(() => _book.person = null),
        ),
        _Read<List<Person>>(
          read: _book.service.people,
          skeleton: const _CardSkeleton(),
          builder: (context, people, _) {
            final all = [
              ...people,
              for (final p in _added)
                if (!people.any((x) => x.id == p.id)) p,
            ];
            return Stacked([
              for (final p in all)
                _who(
                  p.name,
                  BookCopy.managedLine(p),
                  on: chosen?.id == p.id,
                  onTap: () => setState(() => _book.person = p),
                ),
            ], gap: 12);
          },
        ),
        if (me.teen)
          const Txt.caption(BookCopy.adultsOnly)
        else if (!_adding)
          CapsuleButton(
            label: BookCopy.addSomeone,
            icon: RisoGlyph.plus,
            tone: CapsuleTone.white,
            onPressed: () => setState(() => _adding = true),
          )
        else
          PorcelainCard(
            child: Stacked([
              const Txt.row(BookCopy.addSomeone),
              PzInput(controller: _name, hint: BookCopy.theirName),
              const Txt.label(BookCopy.relation),
              Wrapped([
                for (final r in relations)
                  _choice(relationLabel(r), on: _relation == r, onTap: () => setState(() => _relation = r)),
              ]),
              PzInput(controller: _year, hint: BookCopy.bornHint, keyboardType: TextInputType.number),
              if (_wrong case final w?) StatePill(w, tone: Tone.error),
              CapsuleButton(label: BookCopy.add, busy: _saving, expand: true, onPressed: _saving ? null : _add),
            ], gap: 10),
          ),
        Section(
          BookCopy.reason,
          child: Stacked([
            PzInput(controller: _reason, hint: BookCopy.reasonHint, lines: 3, onChanged: (_) => setState(() {})),
            if (long) const StatePill(BookCopy.reasonLong, tone: Tone.warning),
          ], gap: 8),
        ),
        if (me.teen && chosen == null) const InfoCard(title: 'For a teen', lines: [BookCopy.teenNote]),
      ]),
    );
  }
}

// ----------------------------------------------------------------------------------------------------- F7 confirm

/// F7: the token, what it costs (paid at the desk; nothing is paid in the app), and one button that books it once.
class LiveConfirm extends StatefulWidget {
  const LiveConfirm({super.key});

  @override
  State<LiveConfirm> createState() => _LiveConfirmState();
}

class _LiveConfirmState extends State<LiveConfirm> {
  late final LiveBook _book = _bookOf(context);
  var _busy = false;
  String? _refused;

  Future<void> _take(DoctorProfile d, TokenTime t) async {
    // one token per press: busy while it books, and once booked never again from here
    final done = _book.booked;
    if (_busy || (done != null && done.doctor.id == d.id && done.startsAt == t.at)) return;
    setState(() {
      _busy = true;
      _refused = null;
    });
    BookResult r;
    try {
      r = await _book.service.book(
        doctorId: d.id,
        startsAt: t.at,
        personId: _book.person?.id,
        reason: _book.reason.isEmpty ? null : _book.reason,
      );
    } catch (_) {
      r = const BookRefused('offline');
    }
    if (!mounted) return;
    switch (r) {
      case BookDone(:final visit):
        _book.booked = visit;
        _book.onBooked?.call(visit);
        // booked from a referral: it moves on to booked (REF)
        if (_book.referral case final id?) {
          _book.referral = null;
          final net = LiveWorld.read(context)?.net;
          if (net != null) {
            unawaited(net.service.booked(id, visit.id).then((_) => net.mine = null));
          }
        }
        if (!mounted) return;
        to(context, 'F8');
      case BookRefused(:final word):
        setState(() {
          _busy = false;
          _refused = BookCopy.refused(word);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = _book.doctorId, t = _book.token;
    final me = LiveWorld.maybeOf(context)!.me;
    final now = clock.now();
    final done = _book.booked;
    return _Read<DoctorProfile?>(
      read: () async => id == null ? null : _book.service.doctor(id),
      skeleton: DetailScaffold(title: 'Confirm', onBack: () => back(context), hero: const _CardSkeleton()),
      builder: (context, d, _) {
        if (d == null || t == null) {
          return DetailScaffold(title: 'Confirm', onBack: () => back(context), hero: const Txt.sub(BookCopy.gone));
        }
        final whom = _book.person?.name ?? (me.first.isEmpty ? 'you' : me.first);
        final already = done != null && done.doctor.id == d.id && done.startsAt == t.at;
        return DetailScaffold(
          title: 'Confirm',
          onBack: () => back(context),
          action: already
              ? dock('See your token', () => to(context, 'F8'))
              : dock(BookCopy.getToken(t.token), _busy ? null : () => _take(d, t), busy: _busy),
          hero: Row(
            children: [
              const IconCircle(glyph: RisoGlyph.ticket, kind: PorcelainKind.visit),
              const SizedBox(width: 14),
              Expanded(
                child: Stacked([
                  Txt.row('${d.fullName} · token ${t.token}'),
                  Txt.sub(
                    '${BookCopy.when(t.at, now)} · ${d.place.name} · be there by '
                    '${BookCopy.time(t.at.subtract(const Duration(minutes: 15)))}',
                    muted: true,
                  ),
                  Txt.label(BookCopy.forWhom(whom)),
                ], gap: 4),
              ),
            ],
          ),
          sections: [
            if (_refused case final w?) StatePill(w, tone: Tone.error),
            Section(
              'What it costs',
              child: PorcelainCard(
                child: Stacked([
                  Line2(BookCopy.visitFeeRow, BookCopy.fee(d.row.feeRupees)),
                  const Line2(BookCopy.bookingFee, '₹0'),
                  Container(height: 1, color: Porcelain.of(context).colors.hairline),
                  Line2(BookCopy.toPay, BookCopy.fee(d.row.feeRupees), bold: true),
                ], gap: 10),
              ),
            ),
            const Txt.caption(BookCopy.payAtDeskLine),
            if (d.followUpDays > 0) const Txt.caption(BookCopy.followUpFree),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------------------------------- F8 you're in

/// F8: the token as a ticket, when to be there, and the desk code at check-in.
class LiveYoureIn extends StatelessWidget {
  const LiveYoureIn({super.key});

  @override
  Widget build(BuildContext context) {
    final v = _bookOf(context).booked;
    final c = Porcelain.of(context).colors;
    if (v == null) {
      return FullMoment(
        hero: const ACircle(),
        title: 'No token yet',
        line: 'Pick a doctor and a time first.',
        onClose: () => to(context, 'TODAY'),
        actions: [dock('Find care', () => to(context, 'F3'))],
      );
    }
    final by = v.live?.beThereBy ?? v.startsAt.subtract(const Duration(minutes: 15));
    return FullMoment(
      hero: Semantics(
        label: 'Token ${v.token}, ${v.doctor.fullName}, ${BookCopy.when(v.startsAt, clock.now())}',
        excludeSemantics: true,
        child: Container(
          width: 220,
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
          decoration: BoxDecoration(color: c.sky, borderRadius: BorderRadius.circular(PorcelainRadius.hero)),
          child: Column(
            children: [
              Txt.label(BookCopy.tokenLabel, color: c.skyDeep, bold: true),
              Txt.display('${v.token}', color: c.skyDeep, tabular: true),
              Txt.label('${v.doctor.fullName} · ${BookCopy.time(v.startsAt)}', color: c.skyDeep),
              Txt.label(BookCopy.day(v.startsAt, clock.now()), color: c.skyDeep),
            ],
          ),
        ),
      ),
      title: 'You’re in',
      line: '${BookCopy.steps1(by)} ${BookCopy.steps2}',
      onClose: () => to(context, 'TODAY'),
      actions: [
        dock2(
          BookCopy.followPlace,
          () {
            _bookOf(context).following = v;
            to(context, 'V6');
          },
          BookCopy.done,
          () => to(context, 'TODAY'),
        ),
      ],
    );
  }
}

/// A doctor's today in a line: when their day starts (F2-01), stepped out (V6-01), or the wait.
String _todayWords(DoctorToday t, DateTime now) {
  if (t.notStarted(now)) return BookCopy.startsAt(t.inFrom!);
  if (t.note?.kind == QueueNoteKind.steppedOut) return BookCopy.steppedOutTitle;
  return BookCopy.wait(t);
}

/// F2-02: ". Taking new bookings again …" after a paused doctor's line, or nothing.
String _pausedTail(DoctorRow d, DateTime now) {
  final u = d.pausedUntil;
  return u != null && u.isAfter(now) ? '. ${BookCopy.backAt(u, now)}' : '';
}
