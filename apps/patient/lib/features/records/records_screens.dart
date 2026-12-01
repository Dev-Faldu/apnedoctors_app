import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart';
import '../book/book_kit.dart';
import '../card/card.dart' show EmergencyCard;
import '../get_started/get_started_a.dart' show GsMood;
import '../her/her.dart' show herClockProvider, herToday;
import '../her/her_deep.dart' show HerDeepCopy;
import '../launch/launch_store.dart';
import '../parent/parent.dart' show openerProvider;
import '../pro/pro.dart' show PickedDoc, docPickerProvider;
import 'records.dart';

String _newId() {
  final r = math.Random.secure();
  String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
}

/// Each paper's mark and its colour edge, as the canvas has it (report haldi, prescription vermilion, bill green, scan
/// indigo, discharge haldi).
(AdGlyph, Color) paperMark(RecordKind k) => switch (k) {
  RecordKind.report => (AdGlyph.flask, AdColors.haldi),
  RecordKind.prescription => (AdGlyph.doc, AdColors.vermilion),
  RecordKind.bill => (AdGlyph.doc, AdColors.green),
  RecordKind.scan => (AdGlyph.eye, AdColors.indigo),
  RecordKind.discharge => (AdGlyph.hospital, AdColors.haldi),
  RecordKind.letter => (AdGlyph.certificate, AdColors.ink),
  RecordKind.other => (AdGlyph.doc, AdColors.muted),
};

// ---------------------------------------------------------------------------------------------------------------------
// RC-01 your records, one thread

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({
    super.key,
    this.personId,
    this.personName,
    this.onBack,
    this.onPaper,
    this.onVisit,
    this.onAdd,
    this.onVaccines,
    this.onReadings,
    this.onHealthId,
  });
  final String? personId;
  final String? personName;
  final VoidCallback? onBack;
  final Future<void> Function(PaperRecord)? onPaper;
  final ValueChanged<Visit>? onVisit;
  final Future<void> Function()? onAdd;
  final Future<void> Function()? onVaccines;
  final VoidCallback? onReadings;
  final VoidCallback? onHealthId;

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  RecordsView? _view;
  List<Visit> _visits = const [];
  bool _failed = false;
  int _chip = 0;
  final _query = TextEditingController();
  final _queryFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    _queryFocus.dispose();
    super.dispose();
  }

  /// Opens something, and reads the records again when it comes back (a paper added or deleted).
  Future<void> _back(Future<void> going) async {
    await going;
    if (mounted) await _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final r = await Future.wait<Object?>([
      ref.read(recordsServiceProvider).view(personId: widget.personId),
      ref.read(bookServiceProvider).visits().then<Object?>((v) => v, onError: (_) => const <Visit>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _view = r[0] as RecordsView?;
      _visits = [
        for (final v in r[1] as List<Visit>)
          if (widget.personId == null ? v.forSelf : v.personId == widget.personId) v,
      ];
      _failed = _view == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    return CarePage(
      label: RecordsCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: v == null
          ? null
          : PrimaryButton(
              label: RecordsCopy.addPaper,
              onPressed: widget.onAdd == null ? null : () => _back(widget.onAdd!()),
            ),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(RecordsCopy.title, time: time, mood: GsMood.happy),
          const SizedBox(height: 10),
          Text(RecordsCopy.whose(widget.personName), style: KpType.why),
          const SizedBox(height: 18),
          if (v == null)
            _failed
                ? CareRetry(text: RecordsCopy.couldNotLoad, onRetry: _load, retryLabel: RecordsCopy.tryAgain)
                : const CareSkeleton(cards: 3)
          else
            ..._body(v),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _body(RecordsView v) {
    final all = thread(v, _visits);
    final q = _query.text.trim();
    final u = q.isEmpty ? null : understand(q);
    final chipKind = switch (_chip) {
      1 => ThreadKind.visit,
      2 => ThreadKind.paper,
      3 => ThreadKind.vaccine,
      _ => null,
    };
    final shown = [
      for (final i in u == null ? all : search(all, u))
        if (chipKind == null || i.kind == chipKind) i,
    ];
    final tiles = [
      if (widget.personId == null) (AdGlyph.idCard, RecordsCopy.healthId, widget.onHealthId),
      (AdGlyph.heart, RecordsCopy.readings, widget.onReadings),
      (AdGlyph.shield, RecordsCopy.vaccines, widget.onVaccines == null ? null : () => _back(widget.onVaccines!())),
    ];
    return [
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (glyph, label, onTap) in tiles)
            CareCard(
              label: label,
              onTap: onTap,
              padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CareRound(glyph: glyph),
                  const SizedBox(width: 10),
                  Text(label, style: KpType.rowTitle),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      CareField(
        label: RecordsCopy.searchLabel,
        hint: RecordsCopy.searchHint,
        controller: _query,
        focusNode: _queryFocus,
        max: 80,
        onChanged: (_) => setState(() {}),
        leading: const AdIcon(AdGlyph.search, size: 20, color: AdColors.muted),
        last: true,
      ),
      if (u != null) ...[const SizedBox(height: 8), Text(RecordsCopy.understood(u), style: KpType.help)],
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, c) in RecordsCopy.chips.indexed)
            CareChip(label: c, on: _chip == i, onTap: () => setState(() => _chip = i)),
        ],
      ),
      const SizedBox(height: 18),
      if (all.isEmpty)
        Text(RecordsCopy.empty, style: KpType.why)
      else if (shown.isEmpty)
        Text(RecordsCopy.noMatch, style: KpType.why)
      else
        for (final (n, i) in shown.indexed) ...[
          if (n == 0 || shown[n - 1].day.month != i.day.month || shown[n - 1].day.year != i.day.year)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 10),
              child: CareLabel(RecordsCopy.monthLabel(i.day)),
            ),
          _ThreadCard(
            item: i,
            onTap: switch (i.kind) {
              ThreadKind.paper => widget.onPaper == null ? null : () => _back(widget.onPaper!(i.paper!)),
              ThreadKind.visit => () => widget.onVisit?.call(i.visit!),
              ThreadKind.vaccine => widget.onVaccines == null ? null : () => _back(widget.onVaccines!()),
            },
          ),
          const SizedBox(height: 10),
        ],
      const SizedBox(height: 8),
      Text(RecordsCopy.abha, style: KpType.help),
    ];
  }
}

class _ThreadCard extends StatelessWidget {
  const _ThreadCard({required this.item, required this.onTap});
  final ThreadItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (glyph, edge) = switch (item.kind) {
      ThreadKind.visit => (AdGlyph.stethoscope, AdColors.vermilion),
      ThreadKind.vaccine => (AdGlyph.shield, AdColors.indigo),
      ThreadKind.paper => paperMark(item.paper!.kind),
    };
    final date = HerDeepCopy.longDate(item.day);
    return CareCard(
      label: '${item.title}. ${item.sub}. $date',
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 5,
              decoration: BoxDecoration(
                color: edge,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(22)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 16, 14),
                child: CareRow(glyph: glyph, title: item.title, line: '${item.sub} · $date', chevron: onTap != null),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// RC-04 add a paper

class AddPaperScreen extends ConsumerStatefulWidget {
  const AddPaperScreen({super.key, this.personId, this.onBack, this.onSaved});
  final String? personId;
  final VoidCallback? onBack;
  final VoidCallback? onSaved;

  @override
  ConsumerState<AddPaperScreen> createState() => _AddPaperScreenState();
}

class _ValueRow {
  final name = TextEditingController();
  final value = TextEditingController();
  final unit = TextEditingController();
  final range = TextEditingController();
  final nameF = FocusNode(), valueF = FocusNode(), unitF = FocusNode(), rangeF = FocusNode();
  int flag = 0;

  void dispose() {
    for (final c in [name, value, unit, range]) {
      c.dispose();
    }
    for (final f in [nameF, valueF, unitF, rangeF]) {
      f.dispose();
    }
  }

  RecordValue? get value_ => name.text.trim().isEmpty || value.text.trim().isEmpty
      ? null
      : RecordValue(
          name: name.text.trim(),
          value: value.text.trim(),
          unit: unit.text.trim(),
          range: range.text.trim(),
          flag: const [null, 'low', 'high'][flag],
        );
}

class _AddPaperScreenState extends ConsumerState<AddPaperScreen> {
  final _id = _newId();
  RecordKind _kind = RecordKind.report;
  final _name = TextEditingController(), _place = TextEditingController(), _doctor = TextEditingController();
  final _nameF = FocusNode(), _placeF = FocusNode(), _doctorF = FocusNode();
  DateTime? _on;
  final List<PickedDoc> _photos = [];
  final List<_ValueRow> _rows = [];
  bool _busy = false;
  String? _bad;
  bool _tried = false;

  @override
  void dispose() {
    for (final c in [_name, _place, _doctor]) {
      c.dispose();
    }
    for (final f in [_nameF, _placeF, _doctorF]) {
      f.dispose();
    }
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  DateTime get _today => herToday(ref.read(herClockProvider)());

  Future<void> _pick({required bool photo}) async {
    final picker = ref.read(docPickerProvider);
    final d = photo ? await picker.takePhoto() : await picker.chooseFile();
    if (d == null || !mounted) return;
    setState(() {
      _bad = d.mime == null ? RecordsCopy.notAllowed : (d.size > 10 * 1024 * 1024 ? RecordsCopy.tooBig : null);
      if (_bad == null && _photos.length < 5) _photos.add(d);
    });
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_name.text.trim().length < 2) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _bad = null;
    });
    final svc = ref.read(recordsServiceProvider);
    final files = <String>[];
    for (final (i, p) in _photos.indexed) {
      final path = await svc.upload(_id, i + 1, p.name, p.bytes);
      if (path == null) {
        if (mounted) {
          setState(() {
            _busy = false;
            _bad = RecordsCopy.notSaved;
          });
        }
        return;
      }
      files.add(path);
    }
    final word = await svc.saveRecord(
      PaperRecord(
        id: _id,
        personId: widget.personId,
        kind: _kind,
        title: _name.text.trim(),
        place: _place.text.trim().isEmpty ? null : _place.text.trim(),
        doctor: _doctor.text.trim().isEmpty ? null : _doctor.text.trim(),
        on: _on ?? _today,
        values: [for (final r in _rows) ?r.value_],
        files: files,
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : RecordsCopy.notSaved;
    });
    if (word == null) widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) => CarePage(
    label: RecordsCopy.label,
    onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
    dock: PrimaryButton(label: RecordsCopy.save, loading: _busy, onPressed: _busy ? null : _save),
    body: (context, time) => CareScroll(
      top: [
        CareHeadline(RecordsCopy.addTitle, time: time, mood: _busy ? GsMood.thinking : GsMood.listening),
        const SizedBox(height: 10),
        Text(RecordsCopy.addWhy, style: KpType.why),
        const SizedBox(height: 20),
        const CareLabel(RecordsCopy.kindLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in RecordKind.values)
              CareChip(label: k.label, on: _kind == k, onTap: () => setState(() => _kind = k)),
          ],
        ),
        const SizedBox(height: 18),
        CareField(
          label: RecordsCopy.nameField,
          hint: RecordsCopy.nameHint,
          controller: _name,
          focusNode: _nameF,
          max: 80,
          words: true,
          error: _tried && _name.text.trim().length < 2 ? RecordsCopy.needName : null,
          onChanged: (_) => setState(() {}),
        ),
        CareField(label: RecordsCopy.placeField, controller: _place, focusNode: _placeF, max: 80, words: true),
        CareField(
          label: RecordsCopy.doctorField,
          controller: _doctor,
          focusNode: _doctorF,
          max: 60,
          words: true,
          last: true,
        ),
        const SizedBox(height: 14),
        CareDatePick(
          label: RecordsCopy.dateAsk,
          value: _on ?? _today,
          first: DateTime.utc(1950),
          last: _today,
          onChanged: (d) => setState(() => _on = d),
          longDate: HerDeepCopy.longDate,
          byDay: HerDeepCopy.byDay,
          byWeek: HerDeepCopy.byWeek,
        ),
        const SizedBox(height: 22),
        const CareLabel(RecordsCopy.photosLabel),
        const SizedBox(height: 4),
        Text(RecordsCopy.photosWhy, style: KpType.help),
        const SizedBox(height: 10),
        for (final (i, p) in _photos.indexed) ...[
          CareCard(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                const CareRound(glyph: AdGlyph.doc),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(p.name, style: KpType.rowTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                CareQuiet(
                  label: RecordsCopy.delete.split(' ').first,
                  color: AdColors.muted,
                  onTap: () => setState(() => _photos.removeAt(i)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_photos.length < 5)
          Wrap(
            spacing: 18,
            children: [
              CareQuiet(label: RecordsCopy.addPhoto, onTap: _busy ? null : () => _pick(photo: true)),
              CareQuiet(label: RecordsCopy.addFile, onTap: _busy ? null : () => _pick(photo: false)),
            ],
          ),
        const SizedBox(height: 18),
        const CareLabel(RecordsCopy.valuesLabel),
        const SizedBox(height: 4),
        Text(RecordsCopy.valuesWhy, style: KpType.help),
        const SizedBox(height: 10),
        for (final r in _rows) ...[
          CareCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CareField(label: RecordsCopy.valueName, controller: r.name, focusNode: r.nameF, max: 40, words: true),
                CareField(label: RecordsCopy.valueValue, controller: r.value, focusNode: r.valueF, max: 20),
                CareField(label: RecordsCopy.valueUnit, controller: r.unit, focusNode: r.unitF, max: 15),
                CareField(label: RecordsCopy.valueRange, controller: r.range, focusNode: r.rangeF, max: 30, last: true),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (i, f) in RecordsCopy.flags.indexed)
                      CareChip(label: f, on: r.flag == i, onTap: () => setState(() => r.flag = i)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_rows.length < 40)
          CareQuiet(label: RecordsCopy.addValue, onTap: () => setState(() => _rows.add(_ValueRow()))),
        if (_bad != null) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
        ],
        const SizedBox(height: 8),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// a paper, as printed

class PaperScreen extends ConsumerStatefulWidget {
  const PaperScreen({super.key, required this.paper, this.onBack, this.onAsk, this.onDeleted});
  final PaperRecord paper;
  final VoidCallback? onBack;
  final VoidCallback? onAsk;
  final VoidCallback? onDeleted;

  @override
  ConsumerState<PaperScreen> createState() => _PaperScreenState();
}

class _PaperScreenState extends ConsumerState<PaperScreen> {
  bool _sheet = false;
  bool _busy = false;
  String? _bad;

  Future<void> _delete() async {
    setState(() {
      _sheet = false;
      _busy = true;
    });
    final word = await ref.read(recordsServiceProvider).deleteRecord(widget.paper.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : RecordsCopy.notSaved;
    });
    if (word == null) widget.onDeleted?.call();
  }

  Future<void> _open(String path) async {
    final link = await ref.read(recordsServiceProvider).photoLink(path);
    if (link != null) await ref.read(openerProvider)(Uri.parse(link));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.paper;
    final (glyph, _) = paperMark(p.kind);
    return CarePage(
      label: RecordsCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      overlay: _sheet
          ? CareSheet(
              title: RecordsCopy.deleteTitle,
              onClose: () => setState(() => _sheet = false),
              children: [
                const SizedBox(height: 8),
                Text(RecordsCopy.deleteWhy, style: KpType.why),
                const SizedBox(height: 18),
                PrimaryButton(label: RecordsCopy.deleteYes, onPressed: _delete),
                Center(
                  child: CareQuiet(label: RecordsCopy.notNow, onTap: () => setState(() => _sheet = false)),
                ),
              ],
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(p.title.toLowerCase(), time: time, mood: _busy ? GsMood.thinking : GsMood.listening),
          const SizedBox(height: 10),
          Text([p.kind.label, ?p.place, ?p.doctor, HerDeepCopy.longDate(p.on)].join(' · '), style: KpType.why),
          const SizedBox(height: 18),
          if (p.values.isNotEmpty) ...[
            for (final v in p.values) ...[_ValueCard(value: v), const SizedBox(height: 10)],
            Text(RecordsCopy.flagsAreTheLabs, style: KpType.help),
            const SizedBox(height: 16),
          ],
          for (final (i, f) in p.files.indexed) ...[
            CareCard(
              label: '${RecordsCopy.openPhoto} ${i + 1}',
              onTap: () => _open(f),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: CareRow(
                glyph: glyph,
                title: '${RecordsCopy.openPhoto} ${i + 1}',
                line: f.split('.').last.toUpperCase(),
                chevron: true,
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          CareCard(
            label: RecordsCopy.askDoctor,
            onTap: widget.onAsk,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: const CareRow(
              glyph: AdGlyph.stethoscope,
              title: RecordsCopy.askDoctor,
              line: 'Verified doctors near you, no stars',
              chevron: true,
            ),
          ),
          if (_bad != null) ...[const SizedBox(height: 12), Text(_bad!, style: KpType.helpBad)],
          const SizedBox(height: 10),
          CareQuiet(
            label: RecordsCopy.delete,
            color: AdColors.muted,
            onTap: _busy ? null : () => setState(() => _sheet = true),
          ),
        ],
      ),
    );
  }
}

/// A value as printed: the name, the number and its unit, the lab's range as a bar with the value's dot, and the lab's
/// own mark (in its words, never ours).
class _ValueCard extends StatelessWidget {
  const _ValueCard({required this.value});
  final RecordValue value;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final at = v.place;
    final mark = v.flag == null
        ? (at != null && at >= 0 && at <= 1 ? RecordsCopy.withinRange : null)
        : RecordsCopy.labMarked(v.flag!);
    return CareCard(
      label: [v.name, '${v.value} ${v.unit}', if (v.range.isNotEmpty) 'Lab range ${v.range}', ?mark].join('. '),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(v.name, style: KpType.rowTitle),
            const SizedBox(height: 2),
            Text('${v.value} ${v.unit}'.trim(), style: KpType.tileTitle),
            if (v.range.isNotEmpty) ...[
              const SizedBox(height: 10),
              if (at != null) _RangeBar(at: at),
              const SizedBox(height: 6),
              Text('Lab range ${v.range}', style: KpType.help),
            ],
            if (mark != null) Text(mark, style: KpType.help.copyWith(color: AdColors.ink)),
          ],
        ),
      ),
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({required this.at});
  final double at;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 16,
    width: double.infinity,
    child: CustomPaint(painter: _RangePainter(at)),
  );
}

class _RangePainter extends CustomPainter {
  const _RangePainter(this.at);
  final double at;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    // the lab's range is the middle half of the bar; outside it, the bar's faint ends
    final lo = size.width * .25, hi = size.width * .75;
    canvas.drawLine(
      Offset(4, y),
      Offset(size.width - 4, y),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = AdColors.line,
    );
    canvas.drawLine(
      Offset(lo, y),
      Offset(hi, y),
      Paint()
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = AdColors.cream,
    );
    final x = (lo + (hi - lo) * at).clamp(6.0, size.width - 6);
    canvas.drawCircle(Offset(x, y), 6, Paint()..color = AdColors.ink);
  }

  @override
  bool shouldRepaint(_RangePainter old) => old.at != at;
}

// ---------------------------------------------------------------------------------------------------------------------
// RC-05 vaccines

class VaccinesScreen extends ConsumerStatefulWidget {
  const VaccinesScreen({super.key, this.personId, this.onBack, this.onBook});
  final String? personId;
  final VoidCallback? onBack;
  final VoidCallback? onBook;

  @override
  ConsumerState<VaccinesScreen> createState() => _VaccinesScreenState();
}

class _VaccinesScreenState extends ConsumerState<VaccinesScreen> {
  RecordsView? _view;
  bool _failed = false;
  bool _adding = false;
  bool _busy = false;
  String? _bad;
  String? _good;

  // the vaccine being added
  final _name = TextEditingController(), _place = TextEditingController();
  final _nameF = FocusNode(), _placeF = FocusNode();
  int? _dose;
  int? _of;
  bool _given = true;
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    _nameF.dispose();
    _placeF.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final v = await ref.read(recordsServiceProvider).view(personId: widget.personId);
    if (mounted) {
      setState(() {
        _view = v;
        _failed = v == null;
      });
    }
  }

  Future<void> _save() async {
    final today = _view!.today;
    if (_name.text.trim().length < 2) {
      setState(() => _bad = RecordsCopy.needName);
      return;
    }
    setState(() {
      _busy = true;
      _bad = null;
    });
    final d = _date ?? today;
    final word = await ref
        .read(recordsServiceProvider)
        .saveVaccine(
          Vaccine(
            id: _newId(),
            name: _name.text.trim(),
            dose: _dose,
            of: _of,
            givenOn: _given ? d : null,
            dueOn: _given ? null : d,
            place: _place.text.trim().isEmpty ? null : _place.text.trim(),
          ),
          personId: widget.personId,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : RecordsCopy.notSaved;
      _good = word == null ? RecordsCopy.saved : null;
      if (word == null) {
        _adding = false;
        _name.clear();
        _place.clear();
        _dose = null;
        _of = null;
        _date = null;
      }
    });
    if (word == null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final due = [
      for (final x in v?.vaccines ?? const <Vaccine>[])
        if (!x.done) x,
    ]..sort((a, b) => a.dueOn!.compareTo(b.dueOn!));
    final done = [
      for (final x in v?.vaccines ?? const <Vaccine>[])
        if (x.done) x,
    ];
    return CarePage(
      label: RecordsCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: v == null
          ? null
          : _adding
          ? PrimaryButton(label: RecordsCopy.save, loading: _busy, onPressed: _busy ? null : _save)
          : PrimaryButton(label: RecordsCopy.addVaccine, onPressed: () => setState(() => _adding = true)),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(RecordsCopy.vaccinesTitle, time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
          const SizedBox(height: 10),
          Text(RecordsCopy.vaccinesWhy, style: KpType.why),
          const SizedBox(height: 18),
          if (v == null)
            _failed
                ? CareRetry(text: RecordsCopy.couldNotLoad, onRetry: _load, retryLabel: RecordsCopy.tryAgain)
                : const CareSkeleton(cards: 2)
          else if (_adding)
            ..._add(v)
          else ...[
            if (_good != null) ...[CareGood(_good!), const SizedBox(height: 12)],
            if (due.isEmpty && done.isEmpty) Text(RecordsCopy.noVaccines, style: KpType.why),
            if (due.isNotEmpty) ...[
              const CareLabel(RecordsCopy.due),
              const SizedBox(height: 10),
              for (final x in due) ...[
                CareCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CareRow(
                        glyph: AdGlyph.shield,
                        title: x.name,
                        line: [
                          if (x.dose != null) RecordsCopy.doseOf(x.dose!, x.of),
                          RecordsCopy.dueOn(x.dueOn!),
                        ].join(' · '),
                        wash: AdColors.noteFill,
                        ink: AdColors.vermilion,
                      ),
                      CareQuiet(label: RecordsCopy.book, onTap: widget.onBook),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
            ],
            if (done.isNotEmpty) ...[
              const CareLabel(RecordsCopy.done),
              const SizedBox(height: 10),
              for (final x in done) ...[
                CareCard(
                  child: CareRow(
                    glyph: AdGlyph.check,
                    title: x.name,
                    line: [
                      if (x.dose != null) RecordsCopy.doseOf(x.dose!, x.of),
                      RecordsCopy.givenOn(x.givenOn!),
                      ?x.place,
                    ].join(' · '),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ],
          if (_bad != null) ...[const SizedBox(height: 12), Text(_bad!, style: KpType.helpBad)],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _add(RecordsView v) => [
    CareField(
      label: RecordsCopy.vaccineName,
      hint: RecordsCopy.vaccineNameHint,
      controller: _name,
      focusNode: _nameF,
      max: 60,
      words: true,
    ),
    CareField(
      label: RecordsCopy.vaccineWhere,
      controller: _place,
      focusNode: _placeF,
      max: 80,
      words: true,
      last: true,
    ),
    const SizedBox(height: 14),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        CareChip(
          label: RecordsCopy.gotIt,
          on: _given,
          onTap: () => setState(() {
            _given = true;
            _date = null;
          }),
        ),
        CareChip(
          label: RecordsCopy.isDue,
          on: !_given,
          onTap: () => setState(() {
            _given = false;
            _date = null;
          }),
        ),
      ],
    ),
    const SizedBox(height: 14),
    CareDatePick(
      label: _given ? RecordsCopy.givenAsk : RecordsCopy.dueAsk,
      value: _date ?? v.today,
      first: _given ? DateTime.utc(1920) : v.today,
      last: _given ? v.today : v.today.add(const Duration(days: 9131)),
      onChanged: (d) => setState(() => _date = d),
      longDate: HerDeepCopy.longDate,
      byDay: HerDeepCopy.byDay,
      byWeek: HerDeepCopy.byWeek,
    ),
    const SizedBox(height: 14),
    Text('DOSE', style: KpType.sectionLabel),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (d, of) in [(null, null), (1, 1), (1, 2), (2, 2), (1, 3), (2, 3), (3, 3)])
          CareChip(
            label: d == null ? 'Not printed' : RecordsCopy.doseOf(d, of),
            on: _dose == d && _of == of,
            onTap: () => setState(() {
              _dose = d;
              _of = of;
            }),
          ),
      ],
    ),
    const SizedBox(height: 8),
    CareQuiet(label: RecordsCopy.notNow, color: AdColors.muted, onTap: () => setState(() => _adding = false)),
  ];
}

// ---------------------------------------------------------------------------------------------------------------------
// RC-06 readings

class ReadingsScreen extends ConsumerStatefulWidget {
  const ReadingsScreen({super.key, this.personId, this.onBack});
  final String? personId;
  final VoidCallback? onBack;

  @override
  ConsumerState<ReadingsScreen> createState() => _ReadingsScreenState();
}

class _ReadingsScreenState extends ConsumerState<ReadingsScreen> {
  RecordsView? _view;
  bool _failed = false;
  ReadingKind _kind = ReadingKind.bp;
  bool _adding = false;
  bool _busy = false;
  String? _bad;
  int _a = 120, _b = 80;
  SugarWhen _when = SugarWhen.fasting;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final v = await ref.read(recordsServiceProvider).view(personId: widget.personId);
    if (mounted) {
      setState(() {
        _view = v;
        _failed = v == null;
      });
    }
  }

  void _start(ReadingKind k) => setState(() {
    _kind = k;
    _adding = true;
    final (a, b) = switch (k) {
      ReadingKind.bp => (120, 80),
      ReadingKind.sugar => (100, 0),
      ReadingKind.pulse => (72, 0),
    };
    _a = a;
    _b = b;
  });

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _bad = null;
    });
    final word = await ref
        .read(recordsServiceProvider)
        .addReading(
          _kind,
          _a,
          _kind == ReadingKind.bp ? _b : null,
          _kind == ReadingKind.sugar ? _when : null,
          ref.read(herClockProvider)(),
          personId: widget.personId,
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _bad = word == null ? null : RecordsCopy.notSaved;
      _adding = word != null;
    });
    if (word == null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final mine = [
      for (final r in v?.readings ?? const <Reading>[])
        if (r.kind == _kind) r,
    ];
    // a tap steps by one; a long press by ten (never past what the server accepts)
    Widget stepper(String label, int value, ValueChanged<int> set, (int, int) range, int step) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Stepper(
        label: label,
        value: value,
        onMinus: value - step < range.$1 ? null : () => set(value - step),
        onPlus: value + step > range.$2 ? null : () => set(value + step),
        onMinusTen: () => set(math.max(range.$1, value - 10)),
        onPlusTen: () => set(math.min(range.$2, value + 10)),
      ),
    );
    return CarePage(
      label: RecordsCopy.label,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      dock: v == null
          ? null
          : _adding
          ? PrimaryButton(label: RecordsCopy.save, loading: _busy, onPressed: _busy ? null : _save)
          : PrimaryButton(label: RecordsCopy.addReading, onPressed: () => _start(_kind)),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(RecordsCopy.readingsTitle, time: time, mood: _busy ? GsMood.thinking : GsMood.happy),
          const SizedBox(height: 10),
          Text(RecordsCopy.readingsWhy, style: KpType.why),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in ReadingKind.values)
                CareChip(
                  label: k.label,
                  on: _kind == k,
                  onTap: () => setState(() {
                    _kind = k;
                    _adding = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (v == null)
            _failed
                ? CareRetry(text: RecordsCopy.couldNotLoad, onRetry: _load, retryLabel: RecordsCopy.tryAgain)
                : const CareSkeleton(cards: 2)
          else if (_adding) ...[
            CareCard(
              child: Column(
                children: [
                  if (_kind == ReadingKind.bp) ...[
                    stepper(RecordsCopy.top, _a, (x) => setState(() => _a = x), (math.max(50, _b + 1), 260), 1),
                    stepper(RecordsCopy.bottom, _b, (x) => setState(() => _b = x), (30, math.min(160, _a - 1)), 1),
                  ] else
                    stepper(RecordsCopy.value, _a, (x) => setState(() => _a = x), _kind.range, 1),
                  Text(_kind.unit, style: KpType.help),
                ],
              ),
            ),
            if (_kind == ReadingKind.sugar) ...[
              const SizedBox(height: 14),
              const CareLabel(RecordsCopy.sugarWhen),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in SugarWhen.values)
                    CareChip(label: w.label, on: _when == w, onTap: () => setState(() => _when = w)),
                ],
              ),
            ],
            CareQuiet(label: RecordsCopy.notNow, color: AdColors.muted, onTap: () => setState(() => _adding = false)),
          ] else ...[
            CareCard(
              child: Semantics(
                label: RecordsCopy.readingSemantics(_kind, mine),
                excludeSemantics: true,
                child: mine.isEmpty
                    ? Text(RecordsCopy.noReadings, style: KpType.why)
                    : SizedBox(
                        height: 140,
                        width: double.infinity,
                        child: CustomPaint(painter: _Chart(mine, _kind)),
                      ),
              ),
            ),
            const SizedBox(height: 14),
            for (final r in mine.take(10)) ...[
              CareCard(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        [BookCopy.date(r.at), BookCopy.time(r.at), ?r.when?.label].join(' · '),
                        style: KpType.help.copyWith(color: AdColors.ink),
                      ),
                    ),
                    Text('${r.text} ${_kind == ReadingKind.pulse ? '' : _kind.unit}'.trim(), style: KpType.rowTitle),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (_bad != null) ...[const SizedBox(height: 12), Text(_bad!, style: KpType.helpBad)],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.onMinusTen,
    this.onPlusTen,
  });
  final String label;
  final int value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final VoidCallback? onMinusTen;
  final VoidCallback? onPlusTen;

  @override
  Widget build(BuildContext context) {
    Widget round(String g, VoidCallback? onTap, [VoidCallback? onLong]) => GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap();
            },
      onLongPress: onTap == null || onLong == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              onLong();
            },
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: onTap == null ? AdColors.lockedFill : AdColors.cream, shape: BoxShape.circle),
        child: Text(g, style: KpType.tileTitle.copyWith(color: onTap == null ? AdColors.muted : AdColors.vermilion)),
      ),
    );
    return Semantics(
      label: label,
      value: '$value',
      increasedValue: onPlus == null ? null : '${value + 1}',
      decreasedValue: onMinus == null ? null : '${value - 1}',
      onIncrease: onPlus,
      onDecrease: onMinus,
      excludeSemantics: true,
      child: Row(
        children: [
          round('−', onMinus, onMinusTen),
          Expanded(
            child: Column(
              children: [
                Text('$value', style: KpType.tileTitle),
                Text(label, style: KpType.help),
              ],
            ),
          ),
          round('+', onPlus, onPlusTen),
        ],
      ),
    );
  }
}

/// The readings as dots over time, oldest on the left; blood pressure as a line from the bottom number to the top one.
/// No bands, no colours that judge.
class _Chart extends CustomPainter {
  _Chart(this.readings, this.kind);
  final List<Reading> readings;
  final ReadingKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final r = readings.reversed.toList();
    final lo = r.map((x) => x.b ?? x.a).reduce(math.min) - 10;
    final hi = r.map((x) => x.a).reduce(math.max) + 10;
    double y(int v) => size.height - 8 - (v - lo) / math.max(1, hi - lo) * (size.height - 16);
    final step = r.length == 1 ? 0.0 : (size.width - 24) / (r.length - 1);
    final ink = Paint()..color = AdColors.ink;
    for (var i = 0; i < r.length; i++) {
      final x = 12 + step * i;
      if (kind == ReadingKind.bp) {
        canvas.drawLine(
          Offset(x, y(r[i].b!)),
          Offset(x, y(r[i].a)),
          Paint()
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = AdColors.line,
        );
        canvas.drawCircle(Offset(x, y(r[i].b!)), 4.5, ink);
      }
      canvas.drawCircle(Offset(x, y(r[i].a)), 4.5, ink);
    }
  }

  @override
  bool shouldRepaint(_Chart old) => old.readings != readings;
}

// ---------------------------------------------------------------------------------------------------------------------
// RC-09 your health ID

class HealthIdScreen extends ConsumerWidget {
  const HealthIdScreen({super.key, this.onBack, this.onCard});
  final VoidCallback? onBack;
  final VoidCallback? onCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = EmergencyCard.decode(ref.read(launchStoreProvider).emergencyCard);
    return CarePage(
      label: RecordsCopy.label,
      onBack: onBack ?? () => Navigator.of(context).maybePop(),
      dock: PrimaryButton(label: card == null ? RecordsCopy.makeCard : RecordsCopy.changeCard, onPressed: onCard),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(RecordsCopy.idTitle, time: time),
          const SizedBox(height: 10),
          Text(RecordsCopy.idWhy, style: KpType.why),
          const SizedBox(height: 18),
          if (card == null)
            Text(RecordsCopy.noCard, style: KpType.why)
          else
            CareCard(
              child: Column(
                children: [
                  CareFact(glyph: AdGlyph.drop, title: RecordsCopy.blood, sub: card.blood?.printed ?? RecordsCopy.none),
                  CareFact(
                    glyph: AdGlyph.shield,
                    title: RecordsCopy.allergies,
                    sub: card.allergies.isEmpty ? RecordsCopy.none : card.allergies.join(', '),
                  ),
                  CareFact(
                    glyph: AdGlyph.stethoscope,
                    title: RecordsCopy.conditions,
                    sub: card.conditions.isEmpty ? RecordsCopy.none : card.conditions.join(', '),
                  ),
                  CareFact(
                    glyph: AdGlyph.phone,
                    title: RecordsCopy.callFirst,
                    sub: card.contacts.isEmpty
                        ? RecordsCopy.none
                        : card.contacts.map((c) => '${c.name} · ${c.printed}').join('\n'),
                    last: true,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Text(RecordsCopy.abhaLine, style: KpType.help),
        ],
      ),
    );
  }
}
