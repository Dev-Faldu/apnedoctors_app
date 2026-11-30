import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../parent/parent.dart' show openerProvider;
import 'book.dart';
import 'book_kit.dart';

// ---------------------------------------------------------------------------------------------------------------------
// FC-01 · where to start

/// FC-01: which kind of doctor, in plain words, with how many are in today. "Not sure?" starts with General medicine.
/// It only picks the kind of doctor and says so; 108 is always there.
class WhereToStartScreen extends ConsumerStatefulWidget {
  const WhereToStartScreen({super.key, required this.onBack, required this.onPick});
  final VoidCallback onBack;

  /// A kind picked; null: every kind.
  final ValueChanged<Department?> onPick;

  @override
  ConsumerState<WhereToStartScreen> createState() => _WhereToStartScreenState();
}

class _WhereToStartScreenState extends ConsumerState<WhereToStartScreen> {
  List<DepartmentCount>? _counts;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final c = await ref.read(bookServiceProvider).departments();
      if (mounted) setState(() => _counts = c);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = {for (final c in _counts ?? const <DepartmentCount>[]) c.department: c};
    return CarePage(
      label: BookCopy.findLabel,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.whichKind, time: time, mood: GsMood.listening),
          const SizedBox(height: 12),
          Text(BookCopy.whichKindLede, style: KpType.why),
          const SizedBox(height: 18),
          Call108(
            question: BookCopy.veryUnwell,
            action: BookCopy.call108,
            onCall: () => ref.read(openerProvider)(Uri.parse('tel:108')),
          ),
          const SizedBox(height: 18),
          CareCard(
            onTap: () => widget.onPick(Department.general),
            label: '${BookCopy.notSure} ${BookCopy.notSureLine}',
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: AdColors.tileOn, shape: BoxShape.circle),
                  child: const AdIcon(AdGlyph.stethoscope, size: 24, color: AdColors.ink),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(BookCopy.notSure, style: KpType.tileTitle),
                      const SizedBox(height: 2),
                      Text(BookCopy.notSureLine, style: KpType.help),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const CareChevron(),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _load, retryLabel: BookCopy.tryAgain)
          else
            for (final d in Department.values) ...[
              _KindRow(department: d, count: _counts == null ? null : counts[d], onTap: () => widget.onPick(d)),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _KindRow extends StatelessWidget {
  const _KindRow({required this.department, required this.count, required this.onTap});
  final Department department;
  final DepartmentCount? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = count;
    final line = c == null ? '' : BookCopy.freeToday(c.today, c.doctors);
    return CareCard(
      onTap: onTap,
      label: '${department.label}. ${department.line} $line',
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(department.label, style: KpType.rowTitle),
                Text(department.line, style: KpType.help),
              ],
            ),
          ),
          if (c != null) ...[
            const SizedBox(width: 10),
            CarePill(
              line,
              fill: c.today > 0 ? AdColors.okFill : AdColors.lockedFill,
              ink: c.today > 0 ? AdColors.okText : AdColors.muted,
            ),
          ],
          const SizedBox(width: 6),
          const CareChevron(),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// FC-02–FC-07 · places near you

enum _Sort { wait, near }

/// FC-02–FC-07: places with a doctor of that kind, by shortest wait (or nearest, with the phone's location, which never
/// leaves it), with filters. Never by who pays, and the screen says so.
class PlacesScreen extends ConsumerStatefulWidget {
  const PlacesScreen({super.key, required this.department, required this.onBack, required this.onOpen});
  final Department? department;
  final VoidCallback onBack;
  final ValueChanged<Place> onOpen;

  @override
  ConsumerState<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends ConsumerState<PlacesScreen> {
  List<Place>? _places;
  bool _failed = false;
  _Sort _sort = _Sort.wait;
  Here? _here;
  bool _finding = false;
  bool _noHere = false;
  bool _openNow = false;
  bool _under500 = false;
  bool _woman = false;
  bool _wheelchair = false;
  bool _lab = false;
  String? _language;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final p = await ref.read(bookServiceProvider).places(department: widget.department);
      if (mounted) setState(() => _places = p);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _nearest() async {
    if (_here != null) {
      setState(() => _sort = _Sort.near);
      return;
    }
    setState(() {
      _finding = true;
      _noHere = false;
    });
    final h = await ref.read(locationSourceProvider).here();
    if (!mounted) return;
    setState(() {
      _finding = false;
      _here = h;
      _noHere = h == null;
      _sort = h == null ? _Sort.wait : _Sort.near;
    });
  }

  List<DoctorRow> _doctorsOf(Place p) => [
    for (final d in p.doctors)
      if ((widget.department == null || d.department == widget.department) &&
          (!_under500 || d.feeRupees < 500) &&
          (!_woman || d.woman) &&
          (_language == null || d.languages.contains(_language)))
        d,
  ];

  bool get _filtered => _openNow || _under500 || _woman || _wheelchair || _lab || _language != null;

  void _clear() => setState(() {
    _openNow = _under500 = _woman = _wheelchair = _lab = false;
    _language = null;
  });

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final all = _places;
    final shown = <(Place, List<DoctorRow>)>[
      for (final p in all ?? const <Place>[])
        if (_doctorsOf(p).isNotEmpty &&
            (!_wheelchair || p.info.facilities.contains(Facility.wheelchair)) &&
            (!_lab || p.info.facilities.contains(Facility.lab)) &&
            (!_openNow || p.openNow))
          (p, _doctorsOf(p)),
    ];
    int waitOf(Place p) => p.shortest?.today.waitMinutes ?? 1 << 20;
    shown.sort((a, b) {
      if (_sort == _Sort.near) {
        final ka = a.$1.info.kmFrom(_here) ?? double.infinity, kb = b.$1.info.kmFrom(_here) ?? double.infinity;
        final c = ka.compareTo(kb);
        if (c != 0) return c;
      }
      // open places first, then the shortest wait, then the soonest next token
      final o = (b.$1.openNow ? 1 : 0) - (a.$1.openNow ? 1 : 0);
      if (o != 0) return o;
      final w = waitOf(a.$1).compareTo(waitOf(b.$1));
      if (w != 0) return w;
      final na = a.$1.nextFree?.at, nb = b.$1.nextFree?.at;
      if (na == null || nb == null) return na == null ? 1 : -1;
      return na.compareTo(nb);
    });
    final languages = {for (final p in all ?? const <Place>[]) ...p.languages}.toList()..sort();
    final nobodyYet = all != null && all.isEmpty;
    final nobodyOpen = !nobodyYet && all != null && !all.any((p) => p.openNow) && !_filtered;
    return CarePage(
      label: widget.department?.label.toUpperCase() ?? BookCopy.findLabel,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(
            nobodyYet
                ? BookCopy.nobodyYet
                : nobodyOpen
                ? BookCopy.nobodyOpen
                : BookCopy.places,
            time: time,
            mood: all == null ? GsMood.listening : GsMood.happy,
          ),
          const SizedBox(height: 10),
          Text(
            nobodyYet
                ? BookCopy.nobodyYetWhy
                : nobodyOpen
                ? BookCopy.nobodyOpenWhy
                : BookCopy.neverPaid,
            style: KpType.why,
          ),
          if (!nobodyYet && all != null) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                CareChip(
                  label: BookCopy.shortestWait,
                  on: _sort == _Sort.wait,
                  onTap: () => setState(() => _sort = _Sort.wait),
                ),
                CareChip(
                  label: _finding ? BookCopy.findingYou : BookCopy.nearest,
                  on: _sort == _Sort.near,
                  onTap: _finding ? null : _nearest,
                ),
              ],
            ),
            if (_noHere) ...[const SizedBox(height: 8), Text(BookCopy.noLocation, style: KpType.help)],
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final (label, on, flip) in <(String, bool, VoidCallback)>[
                    (BookCopy.openNow, _openNow, () => _openNow = !_openNow),
                    ('${BookCopy.under} ₹500', _under500, () => _under500 = !_under500),
                    (BookCopy.womanDoctor, _woman, () => _woman = !_woman),
                    (BookCopy.wheelchair, _wheelchair, () => _wheelchair = !_wheelchair),
                    (BookCopy.labOnSite, _lab, () => _lab = !_lab),
                    if (languages.length > 1)
                      for (final l in languages)
                        ('${BookCopy.speaks} $l', _language == l, () => _language = _language == l ? null : l),
                  ]) ...[CareChip(label: label, on: on, onTap: () => setState(flip)), const SizedBox(width: 8)],
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _load, retryLabel: BookCopy.tryAgain)
          else if (all == null)
            const CareSkeleton(cards: 3)
          else if (nobodyYet)
            CareQuiet(label: BookCopy.tryAgain, onTap: _load)
          else if (shown.isEmpty) ...[
            Text(BookCopy.nothingMatches, style: KpType.why),
            CareQuiet(label: BookCopy.clearFilters, onTap: _clear),
          ] else
            for (final (p, doctors) in shown) ...[
              _PlaceCard(place: p, doctors: doctors, now: now, here: _here, onTap: () => widget.onOpen(p)),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

/// One place in the list: name, area and distance, open now and till when (or when it opens), fee, the wait, doctors
/// in today (FC-04).
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.place,
    required this.doctors,
    required this.now,
    required this.here,
    required this.onTap,
  });
  final Place place;
  final List<DoctorRow> doctors;
  final DateTime now;
  final Here? here;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = place, info = p.info;
    final km = info.kmFrom(here);
    final where = [info.city, if (km != null) BookCopy.km(km)].join(' · ');
    final open = Place(info, doctors);
    final shortest = open.shortest;
    final status = open.openNow && open.openTill != null
        ? BookCopy.openTill(open.openTill!)
        : (open.nextFree == null ? BookCopy.noTimes : BookCopy.opensAt(open.nextFree!, now));
    final fees = BookCopy.feeRange(open.feeMin, open.feeMax);
    final wait = shortest == null ? null : BookCopy.wait(shortest.today);
    final inToday = open.inToday.length;
    return CareCard(
      onTap: onTap,
      label: [info.name, where, status, '$fees visit', ?wait, if (inToday > 0) BookCopy.inToday(inToday)].join('. '),
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: open.openNow ? AdColors.okFill : AdColors.lockedFill,
              shape: BoxShape.circle,
            ),
            child: AdIcon(AdGlyph.hospital, size: 26, color: open.openNow ? AdColors.okText : AdColors.muted),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(info.name, style: KpType.tileTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(where, style: KpType.help),
                const SizedBox(height: 2),
                Text(status, style: open.openNow ? KpType.helpGood : KpType.help),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    CarePill('$fees visit'),
                    if (wait != null) CarePill(wait, fill: AdColors.okFill, ink: AdColors.okText, dot: AdColors.green),
                    if (inToday > 0) CarePill(BookCopy.inToday(inToday), fill: AdColors.avatarIndigo),
                  ],
                ),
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
// BK-01 · the place

/// BK-01: one place: open status, the wait right now, doctors in today, fee range, what's on site, kinds as chips, the
/// doctors in today shortest wait first, then the rest with their next time; directions.
class PlaceScreen extends ConsumerStatefulWidget {
  const PlaceScreen({super.key, required this.id, this.department, required this.onBack, required this.onDoctor});
  final String id;
  final Department? department;
  final VoidCallback onBack;
  final ValueChanged<DoctorRow> onDoctor;

  @override
  ConsumerState<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends ConsumerState<PlaceScreen> {
  Place? _place;
  bool _failed = false;
  bool _gone = false;
  late Department? _kind = widget.department;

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
      final p = await ref.read(bookServiceProvider).place(widget.id);
      if (!mounted) return;
      setState(() {
        _place = p;
        _gone = p == null;
        if (p != null && _kind != null && !p.doctors.any((d) => d.department == _kind)) _kind = null;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final p = _place;
    final kinds = p == null
        ? const <Department>[]
        : Department.values.where((k) => p.doctors.any((d) => d.department == k)).toList();
    final doctors = [
      for (final d in p?.doctors ?? const <DoctorRow>[])
        if (_kind == null || d.department == _kind) d,
    ];
    final inToday = [
      for (final d in doctors)
        if (d.today.inToday) d,
    ]..sort((a, b) => a.today.waitMinutes.compareTo(b.today.waitMinutes));
    final later = [
      for (final d in doctors)
        if (!d.today.inToday) d,
    ];
    return CarePage(
      label: BookCopy.placeLabel,
      onBack: widget.onBack,
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _load, retryLabel: BookCopy.tryAgain)
          else if (_gone)
            Text(BookCopy.gone, style: KpType.helpBad)
          else if (p == null)
            const CareSkeleton(cards: 3)
          else ...[
            _PlaceHeader(place: p, now: now, onDirections: () => ref.read(openerProvider)(p.info.directions)),
            if (kinds.length > 1) ...[
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    for (final k in [null, ...kinds]) ...[
                      CareChip(
                        label: k?.label ?? BookCopy.everyone,
                        on: _kind == k,
                        onTap: () => setState(() => _kind = k),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ],
            if (inToday.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(BookCopy.inTodayLabel),
              const SizedBox(height: 10),
              for (final d in inToday) ...[
                DoctorRowCard(doctor: d, now: now, onTap: () => widget.onDoctor(d)),
                const SizedBox(height: 12),
              ],
            ],
            if (later.isNotEmpty) ...[
              const SizedBox(height: 14),
              const CareLabel(BookCopy.laterLabel),
              const SizedBox(height: 10),
              for (final d in later) ...[
                DoctorRowCard(doctor: d, now: now, onTap: () => widget.onDoctor(d)),
                const SizedBox(height: 12),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _PlaceHeader extends StatelessWidget {
  const _PlaceHeader({required this.place, required this.now, required this.onDirections});
  final Place place;
  final DateTime now;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final p = place, info = p.info;
    final shortest = p.shortest;
    final emergency = info.facilities.contains(Facility.emergency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(info.name, style: KpType.doctorName)),
        const SizedBox(height: 4),
        Text(info.where, style: KpType.help),
        const SizedBox(height: 14),
        CareCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CareFact(
                glyph: AdGlyph.clock,
                title: p.openNow && p.openTill != null
                    ? BookCopy.openTill(p.openTill!)
                    : (p.nextFree == null ? BookCopy.noTimes : BookCopy.opensAt(p.nextFree!, now)),
                sub: emergency ? Facility.emergency.label : null,
              ),
              if (shortest != null)
                CareFact(
                  glyph: AdGlyph.family,
                  title: BookCopy.waitRightNow(shortest.today),
                  sub: BookCopy.inToday(p.inToday.length),
                ),
              CareFact(glyph: AdGlyph.check, title: '${BookCopy.feeRange(p.feeMin, p.feeMax)} visit fee', last: true),
            ],
          ),
        ),
        if (info.facilities.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in info.facilities)
                if (f != Facility.emergency) CarePill(f.label, fill: AdColors.white),
            ],
          ),
        ],
        const SizedBox(height: 6),
        CareQuiet(label: BookCopy.directions, onTap: onDirections),
      ],
    );
  }
}

/// A doctor as a row in a place: round, name, kind and years, today's queue or their next time, fee.
class DoctorRowCard extends StatelessWidget {
  const DoctorRowCard({super.key, required this.doctor, required this.now, required this.onTap});
  final DoctorRow doctor;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = doctor;
    final years = BookCopy.years(d.since, now);
    final kind = [d.speciality ?? d.department.label, if (years.isNotEmpty) years].join(' · ');
    final paused = d.pausedUntil;
    final today = d.today.inToday && d.today.inTill != null
        ? '${BookCopy.inTill(d.today.inTill!)} · ${BookCopy.wait(d.today)}'
        : BookCopy.nextAt(d.nextFree, now);
    return CareCard(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      label: [
        d.fullName,
        kind,
        today,
        if (paused != null) BookCopy.backAt(paused, now),
        BookCopy.visitFee(d.feeRupees),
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
                Row(
                  children: [
                    Flexible(
                      child: Text(d.fullName, style: KpType.tileTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 6),
                    const AdIcon(AdGlyph.shield, size: 18, color: AdColors.okText, weight: 2),
                  ],
                ),
                const SizedBox(height: 2),
                Text(kind, style: KpType.tileSub),
                const SizedBox(height: 4),
                Text(today, style: d.today.inToday ? KpType.helpGood : KpType.help),
                if (paused != null) Text(BookCopy.backAt(paused, now), style: KpType.help),
                const SizedBox(height: 8),
                CarePill(BookCopy.visitFee(d.feeRupees)),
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
