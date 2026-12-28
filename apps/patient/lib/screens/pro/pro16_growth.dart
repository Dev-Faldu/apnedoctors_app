// S8, paediatrics' growth and vaccines, on the live server (`20261229100000_pro_tool_growth`, GR-01 … GR-08): one
// child's date of birth as on their card and which WHO chart, every measurement as she typed it with its z-score on
// the WHO Child Growth Standards (2006) worked out on the phone (the table and formula named), doses as written on
// their card or given here, a mistake struck with her reason. Nothing here says what a number means.

part of 'pro15_tools.dart';

String _dmy(DateTime d) => '${d.day} ${BookCopy.chipMonth(d)} ${d.year}';

/// An instant for an India day she picked: now for today, else that day's India noon.
DateTime _atFor(DateTime day, DateTime today) =>
    day == today ? clock.now() : DateTime.utc(day.year, day.month, day.day, 6, 30);

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// S8 for one child, opened from their page.
class LiveGrowth extends StatefulWidget {
  const LiveGrowth({super.key, this.sample});

  final LiveTools? sample;

  @override
  State<LiveGrowth> createState() => _LiveGrowthState();
}

class _LiveGrowthState extends State<LiveGrowth> with _ToolRead<LiveGrowth> {
  var _kind = GrowthKind.weight;
  String? _said;
  var _busy = false;

  @override
  LiveTools? get sample => widget.sample;

  String? get _key => tools?.patientKey;

  @override
  Future<void> load() async {
    final t = tools!;
    final key = _key;
    if (key == null) return;
    final r = await t.service.entries(key, 'S8');
    if (r.value case final v?) t.entries[(key, 'S8')] = v;
    final n = await t.service.lastNote(key, 'S8');
    if (n.value case final v?) t.notes[(key, 'S8')] = v.at;
    final m = await t.service.mine();
    if (m.value case final v?) t.mine = v;
    outcome(r);
  }

  /// The timetable she follows, as she set it on the server: 'uip', 'iap2023', or not set yet.
  String? get _schedule {
    for (final s in tools?.mine?.tools ?? const <ToolState>[]) {
      if (s.info.id == 'S8') return s.prefs?['schedule'] as String?;
    }
    return null;
  }

  Future<void> _setSchedule(String to) async {
    setState(() => _busy = true);
    final r = await tools!.service.setPrefs('S8', {'schedule': to});
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok ? null : ToolWords.refusal(r.word);
    });
    if (r.ok) await again();
  }

  void _wholeTimetable(DateTime born) => showPorcelainSheet<void>(
    context,
    title: GrowthWords.iapAll,
    builder: (context) => _IapSheet(born: born, today: istDay(clock.now())),
  );

  /// Where the child is on the timetable she follows, never matched to the doses recorded.
  List<Widget> _timetable(BuildContext context, GrowthChild? child, DateTime today) {
    final s = _schedule;
    final c = Porcelain.of(context).colors;
    if (s == null) {
      return [
        const Txt.label(GrowthWords.schedulePick, muted: true),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PzChip(GrowthWords.iapChip, onTap: _busy ? null : () => _setSchedule('iap2023')),
            PzChip(GrowthWords.uipChip, onTap: _busy ? null : () => _setSchedule('uip')),
          ],
        ),
      ];
    }
    final change = ListCard(
      children: [
        ListRow(
          title: GrowthWords.timetable,
          subtitle: s == 'uip' ? GrowthWords.uipChip : GrowthWords.iapChip,
          onTap: _busy ? null : () => _setSchedule(s == 'uip' ? 'iap2023' : 'uip'),
          trailing: Txt.label(GrowthWords.changeTimetable, color: c.ink, bold: true),
          chevron: false,
        ),
      ],
    );
    if (s == 'uip' || child == null) {
      return [if (s == 'uip') const Txt.label(GrowthWords.uipSoon, muted: true), const SizedBox(height: 12), change];
    }
    final at = iapAt(child.born, today);
    return [
      const Txt.label(GrowthWords.iapTitle, muted: true),
      const SizedBox(height: 8),
      ListCard(
        children: [
          for (final r in at.now)
            ListRow(
              title: GrowthWords.iapAge(r.age),
              subtitle: '${r.vaccines}\n${GrowthWords.iapBegan(_dmy(r.fromDay(child.born)))}',
              chevron: false,
            ),
          for (final r in at.next)
            ListRow(
              title: GrowthWords.iapAge(r.age),
              subtitle: '${r.vaccines}\n${GrowthWords.iapBegins(_dmy(r.fromDay(child.born)))}',
              chevron: false,
            ),
          ListRow(title: GrowthWords.iapAll, onTap: () => _wholeTimetable(child.born)),
        ],
      ),
      const SizedBox(height: 8),
      const Txt.caption(GrowthWords.iapNot),
      const Txt.caption(GrowthWords.iapNotes),
      const Txt.caption(iap2023Source),
      const SizedBox(height: 12),
      change,
    ];
  }

  /// Keeps one entry, then reads the record again; a refusal is said where she's looking.
  Future<bool> _add(String kind, Map<String, Object?> data, DateTime at) async {
    final t = tools!;
    final key = _key!;
    setState(() => _busy = true);
    final r = await t.service.add(key, 'S8', kind, data, at);
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _said = r.ok ? null : ToolWords.refusal(r.word);
    });
    if (r.ok) await again();
    return r.ok;
  }

  Future<void> _born(GrowthChild? now) async {
    final today = istDay(clock.now());
    final got = await showPorcelainSheet<(DateTime, WhoChart)>(
      context,
      title: GrowthWords.setBorn,
      builder: (context) => _BornSheet(today: today, initial: now),
    );
    if (got == null || !mounted) return;
    await _add('child', {'born_on': _isoDay(got.$1), 'chart': got.$2.name}, clock.now());
  }

  Future<void> _measure(GrowthRecord rec) async {
    final today = istDay(clock.now());
    final got = await showPorcelainSheet<(Map<String, Object?>, DateTime)>(
      context,
      title: GrowthWords.measureTitle,
      builder: (context) => _MeasureSheet(today: today, born: rec.child!.born),
    );
    if (got == null || !mounted) return;
    await _add('measure', got.$1, _atFor(got.$2, today));
  }

  Future<void> _dose(GrowthRecord rec) async {
    final today = istDay(clock.now());
    final got = await showPorcelainSheet<(String, bool, DateTime)>(
      context,
      title: GrowthWords.doseTitle,
      builder: (context) => _DoseSheet(today: today, born: rec.child?.born),
    );
    if (got == null || !mounted) return;
    await _add('vaccine', {'name': got.$1, 'from': got.$2 ? 'card' : 'here'}, _atFor(got.$3, today));
  }

  /// One entry, read in full; Strike only from there.
  Future<void> _open(String id, String title, List<String> lines, String what) async {
    final strike = await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (context) => Stacked([
        for (final l in lines) Txt.sub(l),
        CapsuleButton(
          label: GrowthWords.notRight,
          tone: CapsuleTone.white,
          expand: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ], gap: 10),
    );
    if (strike == true && mounted) await _strike(id, what);
  }

  List<String> _measureLines(GrowthRecord rec, GrowthMeasure m) => [
    for (final k in GrowthKind.values)
      if (m.value(k) case final v?) ...[
        [
          k == GrowthKind.head ? 'Head ${GrowthWords.value(k, v)}' : GrowthWords.value(k, v),
          if (k == GrowthKind.length && m.lying != null) m.lying! ? 'lying' : 'standing',
        ].join(', '),
        if (rec.zOf(m, k) case final z?) ...[GrowthWords.zLine(rec.child!.chart, z), ?z.note],
      ],
  ];

  Future<void> _strike(String id, String what) async {
    final reason = await showPorcelainSheet<String>(
      context,
      title: GrowthWords.strikeTitle,
      builder: (context) => _ReasonSheet(what: what),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final r = await tools!.service.strike(id, reason);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = r.ok ? null : ToolWords.refusal(r.word);
    });
    if (r.ok) await again();
  }

  Future<void> _askCard(String first) async {
    final world = LiveWorld.maybeOf(context);
    final doctor = world?.pro?.me?.fullName ?? world?.me.full ?? '';
    final surname = doctor.trim().split(' ').where((w) => w.isNotEmpty).lastOrNull;
    final text = await showPorcelainSheet<String>(
      context,
      title: GrowthWords.noteTitle,
      builder: (context) => _NoteSheet(text: GrowthWords.cardNote(first, surname == null ? '' : 'Dr $surname')),
    );
    if (text == null || !mounted) return;
    final key = _key!;
    setState(() => _busy = true);
    final r = await tools!.service.note(key, 'S8', text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.value case final at?) {
        tools!.notes[(key, 'S8')] = at;
        _said = null;
      } else {
        _said = r.word == 'too_soon' ? GrowthWords.tooSoon : ToolWords.refusal(r.word);
      }
    });
  }

  Widget _noKey(BuildContext context) => DetailScaffold(
    title: GrowthWords.title,
    onBack: () => back(context),
    hero: const Txt.sub(GrowthWords.openLine, muted: true),
    sections: [
      Align(
        alignment: Alignment.centerLeft,
        child: CapsuleButton(label: GrowthWords.openPatients, onPressed: () => to(context, 'PLIST')),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final key = _key;
    if (tools != null && key == null) return _noKey(context);
    final entries = key == null ? null : tools?.entries[(key, 'S8')];
    if (entries == null) {
      return DetailScaffold(
        title: GrowthWords.title,
        onBack: () => back(context),
        sections: [waiting(GrowthWords.reading)],
      );
    }
    final rec = GrowthRecord.from(entries);
    final today = istDay(clock.now());
    final name = tools!.patientName ?? GrowthWords.thisChild;
    final first = name.split(' ').first;
    final child = rec.child;
    final noted = tools!.notes[(key, 'S8')];
    return DetailScaffold(
      title: GrowthWords.title,
      onBack: () => back(context),
      hero: Txt.sub(GrowthWords.who(name, child, today), bold: true),
      sections: [
        if (failed) const Txt.label(ToolWords.cantRead, muted: true),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.label(s, color: c.warningDeep, bold: true)),
        if (child == null)
          PorcelainCard(
            child: Stacked([
              const ProIconCircle(RisoGlyph.calendar),
              const Txt.title(GrowthWords.setBorn),
              const Txt.label(GrowthWords.setBornLine, muted: true),
              Align(
                alignment: Alignment.centerLeft,
                child: CapsuleButton(label: GrowthWords.setBorn, busy: _busy, onPressed: () => _born(null)),
              ),
            ], gap: 8),
          )
        else ...[
          _GrowthCard(
            rec: rec,
            kind: _kind,
            today: today,
            onKind: (k) => setState(() => _kind = k),
            measure: CapsuleButton(label: GrowthWords.measure, busy: _busy, onPressed: () => _measure(rec)),
          ),
          Section(
            GrowthWords.every,
            child: rec.measures.isEmpty
                ? const Txt.label(GrowthWords.none, muted: true)
                : ListCard(
                    children: [
                      for (final m in rec.measures.reversed)
                        ListRow(
                          title: _dmy(m.at),
                          subtitle: GrowthWords.measureLine(rec, m),
                          onTap: () =>
                              _open(m.id, _dmy(m.at), _measureLines(rec, m), GrowthWords.measureWhat(m, _dmy(m.at))),
                        ),
                    ],
                  ),
          ),
          Section(
            GrowthWords.bornSection,
            child: ListCard(
              children: [
                ListRow(
                  title: _dmy(child.born),
                  subtitle: GrowthWords.chartLine(child.chart),
                  onTap: () => _born(child),
                  trailing: Txt.label(GrowthWords.changeBorn, color: c.ink, bold: true),
                  chevron: false,
                ),
              ],
            ),
          ),
        ],
        Section(
          GrowthWords.vaccines,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._timetable(context, child, today),
              const SizedBox(height: 16),
              if (rec.doses.isEmpty)
                const Txt.sub(GrowthWords.noDoses)
              else
                ListCard(
                  children: [
                    for (final d in rec.doses)
                      ListRow(
                        title: d.name,
                        subtitle: GrowthWords.doseLine(d, _dmy(d.at)),
                        onTap: () => _open(d.id, d.name, [
                          GrowthWords.doseLine(d, _dmy(d.at)),
                        ], GrowthWords.doseWhat(d, _dmy(d.at))),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CapsuleButton(
                    label: GrowthWords.recordDose,
                    tone: CapsuleTone.white,
                    busy: _busy,
                    onPressed: () => _dose(rec),
                  ),
                  if (rec.doses.isEmpty && noted == null)
                    CapsuleButton(
                      label: GrowthWords.askCard,
                      tone: CapsuleTone.white,
                      busy: _busy,
                      onPressed: () => _askCard(first),
                    ),
                ],
              ),
              if (noted != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: TakenPill(label: GrowthWords.asked(BookCopy.when(noted, clock.now()))),
                ),
              ],
            ],
          ),
        ),
        if (rec.struck.isNotEmpty)
          Section(
            GrowthWords.struck,
            child: Stacked([for (final s in rec.struck) Txt.label(GrowthWords.struckLine(s), muted: true)], gap: 6),
          ),
        const Txt.label(GrowthWords.rule, muted: true),
      ],
    );
  }
}

/// The chart for one kind: the latest value and its z-score, the WHO −2, 0 and +2 curves, every point, the table and
/// formula named.
class _GrowthCard extends StatelessWidget {
  const _GrowthCard({
    required this.rec,
    required this.kind,
    required this.today,
    required this.onKind,
    required this.measure,
  });

  final GrowthRecord rec;
  final GrowthKind kind;
  final DateTime today;
  final ValueChanged<GrowthKind> onKind;
  final Widget measure;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final child = rec.child!;
    final ms = rec.of(kind);
    final last = ms.lastOrNull;
    final lastZ = last == null ? null : rec.zOf(last, kind);
    final days = ageDays(child.born, today);
    final points = <(double, double)>[
      for (final m in ms)
        if (rec.zOf(m, kind) case final z?) (ageDays(child.born, m.at).toDouble(), z.used),
    ];
    return PorcelainCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in GrowthKind.values)
                PzChip(GrowthWords.chip(k), on: kind == k, palette: p.palette, onTap: () => onKind(k)),
            ],
          ),
          const SizedBox(height: 16),
          if (last == null)
            const Txt.label(GrowthWords.noneOfKind, muted: true)
          else ...[
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(GrowthWords.value(kind, last.value(kind)!), style: PorcelainText.display.copyWith(color: c.ink)),
                if (lastZ != null) KindPill(label: GrowthWords.z(lastZ.z), palette: p.palette),
              ],
            ),
            Txt.label(
              GrowthWords.measuredWhen(_dmy(last.at), GrowthWords.age(ageDays(child.born, last.at))),
              muted: true,
            ),
            const SizedBox(height: 4),
            if (lastZ != null) ...[
              Txt.caption(GrowthWords.standard(child.chart, lastZ.table)),
              if (lastZ.note case final a?) Txt.caption(a),
            ] else
              Txt.caption(ageDays(child.born, last.at) < 0 ? GrowthWords.beforeBirth : GrowthWords.after5),
          ],
          if (days <= whoLastDay) ...[
            const SizedBox(height: 12),
            Semantics(
              label: [
                for (final m in ms)
                  if (rec.zOf(m, kind) case final z?)
                    '${_dmy(m.at)}: ${GrowthWords.value(kind, m.value(kind)!)}, ${GrowthWords.z(z.z)}',
              ].join('. '),
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 220,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _WhoPainter(
                        kind: kind,
                        chart: child.chart,
                        upTo: days.toDouble(),
                        points: points,
                        ink: c.ink,
                        line: p.palette.deep,
                        hair: c.hairline,
                        curve: c.hairlineStrong,
                        muted: c.muted,
                        card: c.card,
                        text: MediaQuery.textScalerOf(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (points.length == 1) ...[const SizedBox(height: 8), const Txt.label(GrowthWords.firstLine, muted: true)],
          ] else ...[
            const SizedBox(height: 8),
            const Txt.label(GrowthWords.after5, muted: true),
          ],
          const SizedBox(height: 12),
          Txt.caption(GrowthWords.formula),
          if (kind == GrowthKind.weight) const Txt.caption(GrowthWords.weightRule),
          const SizedBox(height: 14),
          Align(alignment: Alignment.centerLeft, child: measure),
        ],
      ),
    );
  }
}

/// WHO's −2, 0 and +2 curves for one kind from birth to a little past the child's age, and their points.
class _WhoPainter extends CustomPainter {
  _WhoPainter({
    required this.kind,
    required this.chart,
    required this.upTo,
    required this.points,
    required this.ink,
    required this.line,
    required this.hair,
    required this.curve,
    required this.muted,
    required this.card,
    required this.text,
  });

  final GrowthKind kind;
  final WhoChart chart;

  /// The child's age today, in days.
  final double upTo;
  final List<(double, double)> points;
  final Color ink;
  final Color line;
  final Color hair;
  final Color curve;
  final Color muted;
  final Color card;
  final TextScaler text;

  static const _month = 30.4375;

  TextPainter _label(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: PorcelainText.caption.copyWith(color: muted, fontSize: text.scale(12).clamp(12, 16)),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// The tables a kind is drawn from, each with the days it covers.
  List<(String, double, double)> get _tables => switch (kind) {
    GrowthKind.weight => [('weight', 0, whoLastDay.toDouble())],
    GrowthKind.head => [('head', 0, whoLastDay.toDouble())],
    GrowthKind.length => [('length', 0, 730.5), ('height', 730.5, whoLastDay.toDouble())],
  };

  @override
  void paint(Canvas canvas, Size size) {
    // months shown: at least 2 years, the child's age rounded up to 6 months, at most 5 years
    final months = math.min(60, math.max(24, ((upTo / _month) / 6).ceil() * 6)).toDouble();
    final maxDay = math.min(months * _month, whoLastDay.toDouble());
    double? at(String table, double day, double z) => whoLms(table, chart, day)?.at(z);
    // the curves, sampled every half month
    final curves = <double, List<List<Offset>>>{-2: [], 0: [], 2: []};
    var lo = double.infinity, hi = -double.infinity;
    for (final (table, from, to) in _tables) {
      if (from >= maxDay) continue;
      for (final z in curves.keys) {
        final seg = <Offset>[];
        for (var d = from; d <= math.min(to, maxDay) + 0.01; d += _month / 2) {
          final v = at(table, math.min(d, math.min(to, maxDay)), z);
          if (v == null) continue;
          seg.add(Offset(d, v));
          lo = math.min(lo, v);
          hi = math.max(hi, v);
        }
        curves[z]!.add(seg);
      }
    }
    for (final pt in points) {
      lo = math.min(lo, pt.$2);
      hi = math.max(hi, pt.$2);
    }
    if (!lo.isFinite || !hi.isFinite) return;
    final step = switch (kind) {
      GrowthKind.weight => hi - lo > 12 ? 5.0 : 2.0,
      _ => hi - lo > 40 ? 10.0 : 5.0,
    };
    lo = (lo / step).floor() * step;
    hi = (hi / step).ceil() * step;
    final left = _label(hi.toInt().toString()).width + 10;
    final right = _label('+2').width + 10;
    final bottom = _label('60 mo').height + 6;
    final box = Rect.fromLTRB(left, 8, size.width - right, size.height - bottom);
    double x(double day) => box.left + box.width * day / maxDay;
    double y(double v) => box.bottom - box.height * (v - lo) / (hi - lo);
    final grid = Paint()
      ..color = hair
      ..strokeWidth = 1;
    for (var v = lo; v <= hi + 0.001; v += step) {
      canvas.drawLine(Offset(box.left, y(v)), Offset(box.right, y(v)), grid);
      final t = _label(v.toInt().toString());
      t.paint(canvas, Offset(box.left - t.width - 6, y(v) - t.height / 2));
    }
    final tick = months <= 24 ? 6 : 12;
    for (var m = 0; m <= months; m += tick) {
      final t = _label(m == months ? '$m mo' : '$m');
      t.paint(canvas, Offset((x(m * _month) - t.width / 2).clamp(0, size.width - t.width), box.bottom + 6));
    }
    for (final MapEntry(key: z, value: segs) in curves.entries) {
      final paint = Paint()
        ..color = curve
        ..style = PaintingStyle.stroke
        ..strokeWidth = z == 0 ? 1.6 : 1.1;
      for (final seg in segs) {
        if (seg.length < 2) continue;
        final path = Path()..moveTo(x(seg.first.dx), y(seg.first.dy));
        for (final o in seg.skip(1)) {
          path.lineTo(x(o.dx), y(o.dy));
        }
        canvas.drawPath(path, paint);
      }
      final end = segs.where((s) => s.isNotEmpty).lastOrNull?.last;
      if (end != null) {
        final t = _label(z == 0 ? '0' : (z > 0 ? '+2' : '−2'));
        t.paint(canvas, Offset(box.right + 6, y(end.dy) - t.height / 2));
      }
    }
    if (points.length > 1) {
      final path = Path()..moveTo(x(points.first.$1), y(points.first.$2));
      for (final pt in points.skip(1)) {
        path.lineTo(x(pt.$1), y(pt.$2));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round,
      );
    }
    for (final pt in points) {
      if (pt.$1 > maxDay) continue;
      final o = Offset(x(pt.$1), y(pt.$2));
      canvas.drawCircle(o, 4.5, Paint()..color = card);
      canvas.drawCircle(o, 3.5, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_WhoPainter old) =>
      old.kind != kind ||
      old.chart != chart ||
      old.upTo != upTo ||
      old.points.length != points.length ||
      old.ink != ink ||
      old.line != line ||
      old.text != text;
}

/// Day, month and year wheels for a date from [first] to [last].
class _DayWheels extends StatelessWidget {
  const _DayWheels({required this.first, required this.last, required this.value, required this.onChanged});

  final DateTime first;
  final DateTime last;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  static int _daysIn(int y, int m) => DateTime.utc(y, m + 1, 0).day;

  DateTime _clamp(int y, int m, int d) {
    final v = DateTime.utc(y, m, math.min(d, _daysIn(y, m)));
    return v.isBefore(first) ? first : (v.isAfter(last) ? last : v);
  }

  @override
  Widget build(BuildContext context) {
    final years = last.year - first.year + 1;
    return Row(
      children: [
        Expanded(
          child: WheelPicker(
            count: _daysIn(value.year, value.month),
            selected: value.day - 1,
            label: (i) => '${i + 1}',
            onChanged: (i) => onChanged(_clamp(value.year, value.month, i + 1)),
            semanticLabel: GrowthWords.dayWheel,
            tabular: true,
          ),
        ),
        Expanded(
          flex: 2,
          child: WheelPicker(
            count: 12,
            selected: value.month - 1,
            label: (i) => BookCopy.chipMonth(DateTime.utc(2026, i + 1)),
            onChanged: (i) => onChanged(_clamp(value.year, i + 1, value.day)),
            semanticLabel: GrowthWords.monthWheel,
          ),
        ),
        Expanded(
          flex: 2,
          child: WheelPicker(
            count: years,
            selected: value.year - first.year,
            label: (i) => '${first.year + i}',
            onChanged: (i) => onChanged(_clamp(first.year + i, value.month, value.day)),
            semanticLabel: GrowthWords.yearWheel,
            tabular: true,
          ),
        ),
      ],
    );
  }
}

/// The date of birth as on their card, and which WHO chart.
class _BornSheet extends StatefulWidget {
  const _BornSheet({required this.today, this.initial});

  final DateTime today;
  final GrowthChild? initial;

  @override
  State<_BornSheet> createState() => _BornSheetState();
}

class _BornSheetState extends State<_BornSheet> {
  late var _born = widget.initial?.born ?? widget.today;
  late WhoChart? _chart = widget.initial?.chart;

  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(widget.today.year - 18, 1, 1);
    return Stacked([
      const Txt.label(GrowthWords.born, bold: true),
      _DayWheels(first: first, last: widget.today, value: _born, onChanged: (d) => setState(() => _born = d)),
      const Txt.label(GrowthWords.whichChart, bold: true),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (c, label) in [(WhoChart.girls, GrowthWords.girls), (WhoChart.boys, GrowthWords.boys)])
            ChoiceCapsule(label: label, selected: _chart == c, expand: false, onTap: () => setState(() => _chart = c)),
        ],
      ),
      CapsuleButton(
        label: GrowthWords.save,
        expand: true,
        onPressed: _chart == null ? null : () => Navigator.of(context).pop((_born, _chart!)),
      ),
    ], gap: 14);
  }
}

/// What she measured, on a day from the date of birth to today.
class _MeasureSheet extends StatefulWidget {
  const _MeasureSheet({required this.today, required this.born});

  final DateTime today;
  final DateTime born;

  @override
  State<_MeasureSheet> createState() => _MeasureSheetState();
}

class _MeasureSheetState extends State<_MeasureSheet> {
  final _weight = TextEditingController();
  final _length = TextEditingController();
  final _head = TextEditingController();
  bool? _lying;
  late var _on = widget.today;
  String? _wrong;

  @override
  void dispose() {
    _weight.dispose();
    _length.dispose();
    _head.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _save() {
    final w = _num(_weight), l = _num(_length), h = _num(_head);
    final data = <String, Object?>{
      if (w != null) 'weight_kg': (w * 100).round() / 100,
      if (l != null) 'length_cm': (l * 10).round() / 10,
      if (l != null) 'how': _lying == null ? null : (_lying! ? 'lying' : 'standing'),
      if (h != null) 'head_cm': (h * 10).round() / 10,
    };
    String? wrong;
    if (data.isEmpty) {
      wrong = GrowthWords.atLeastOne;
    } else if (l != null && _lying == null) {
      wrong = GrowthWords.howTaken;
    } else if (w != null && (w < 0.3 || w > 150)) {
      wrong = GrowthWords.outOfRange('That weight');
    } else if (l != null && (l < 30 || l > 200)) {
      wrong = GrowthWords.outOfRange('That length');
    } else if (h != null && (h < 20 || h > 70)) {
      wrong = GrowthWords.outOfRange('That head circumference');
    } else if (!growthEntryOk('measure', data, widget.today)) {
      wrong = ToolWords.refusal('field_invalid');
    }
    if (wrong != null) {
      setState(() => _wrong = wrong);
      return;
    }
    Navigator.of(context).pop((data, _on));
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    const numbers = TextInputType.numberWithOptions(decimal: true);
    return Stacked([
      const Txt.label(GrowthWords.weightField, bold: true),
      PzInput(controller: _weight, keyboardType: numbers, hint: '9.8'),
      const Txt.label(GrowthWords.lengthField, bold: true),
      PzInput(controller: _length, keyboardType: numbers, hint: '79.0'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (lying, label) in [(true, GrowthWords.lying), (false, GrowthWords.standing)])
            ChoiceCapsule(
              label: label,
              selected: _lying == lying,
              expand: false,
              onTap: () => setState(() => _lying = lying),
            ),
        ],
      ),
      const Txt.label(GrowthWords.headField, bold: true),
      PzInput(controller: _head, keyboardType: numbers, hint: '45.2'),
      const Txt.label(GrowthWords.measuredOnLabel, bold: true),
      _DayWheels(first: widget.born, last: widget.today, value: _on, onChanged: (d) => setState(() => _on = d)),
      if (_wrong case final w?) Semantics(liveRegion: true, child: Txt.label(w, color: c.warningDeep, bold: true)),
      CapsuleButton(label: GrowthWords.save, expand: true, onPressed: _save),
    ], gap: 10);
  }
}

/// A dose as written on their card, or given here, and the day.
class _DoseSheet extends StatefulWidget {
  const _DoseSheet({required this.today, this.born});

  final DateTime today;
  final DateTime? born;

  @override
  State<_DoseSheet> createState() => _DoseSheetState();
}

class _DoseSheetState extends State<_DoseSheet> {
  final _name = TextEditingController();
  var _card = true;
  late var _on = widget.today;
  String? _wrong;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final first = widget.born ?? DateTime.utc(widget.today.year - 18, 1, 1);
    return Stacked([
      const Txt.label(GrowthWords.doseName, bold: true),
      PzInput(controller: _name, hint: GrowthWords.doseHint),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (card, label) in [(true, GrowthWords.fromCard), (false, GrowthWords.givenHere)])
            ChoiceCapsule(
              label: label,
              selected: _card == card,
              expand: false,
              onTap: () => setState(() => _card = card),
            ),
        ],
      ),
      const Txt.label(GrowthWords.givenOn, bold: true),
      _DayWheels(first: first, last: widget.today, value: _on, onChanged: (d) => setState(() => _on = d)),
      if (_wrong case final w?) Semantics(liveRegion: true, child: Txt.label(w, color: c.warningDeep, bold: true)),
      CapsuleButton(
        label: GrowthWords.save,
        expand: true,
        onPressed: () {
          final n = _name.text.trim();
          if (n.length < 2 || n.length > 80) {
            setState(() => _wrong = GrowthWords.nameShort);
            return;
          }
          Navigator.of(context).pop((n, _card, _on));
        },
      ),
    ], gap: 10);
  }
}

/// Why she strikes an entry; it stays, marked.
class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet({required this.what});

  final String what;

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.sub(widget.what, bold: true),
    const Txt.label(GrowthWords.strikeLine, muted: true),
    PzInput(controller: _reason, hint: GrowthWords.reasonHint, onChanged: (_) => setState(() {})),
    CapsuleButton(
      label: GrowthWords.strikeIt,
      expand: true,
      onPressed: _reason.text.trim().length < 3 ? null : () => Navigator.of(context).pop(_reason.text.trim()),
    ),
  ], gap: 10);
}

/// Her note, drafted, hers to change.
class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.text});

  final String text;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _words = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    const Txt.label(GrowthWords.noteLine, muted: true),
    PzInput(controller: _words, lines: 4, onChanged: (_) => setState(() {})),
    CapsuleButton(
      label: GrowthWords.send,
      expand: true,
      onPressed: _words.text.trim().isEmpty ? null : () => Navigator.of(context).pop(_words.text.trim()),
    ),
  ], gap: 10);
}

/// Every row of IAP's 2023 timetable as printed, with the day each begins for this child.
class _IapSheet extends StatelessWidget {
  const _IapSheet({required this.born, required this.today});

  final DateTime born;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      ListCard(
        children: [
          for (final r in iap2023)
            ListRow(
              title: GrowthWords.iapAge(r.age),
              subtitle:
                  '${r.vaccines}\n${r.fromDay(born).isAfter(today) ? GrowthWords.iapBegins(_dmy(r.fromDay(born))) : GrowthWords.iapBegan(_dmy(r.fromDay(born)))}',
              chevron: false,
            ),
        ],
      ),
      const SizedBox(height: 8),
      const Txt.caption(GrowthWords.iapNotes),
      const Txt.caption(iap2023Source),
    ],
  );
}
