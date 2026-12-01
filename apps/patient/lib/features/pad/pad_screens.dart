import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart' show AMood;
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart' show BookCopy, VisitStatus, bookServiceProvider;
import '../book/book_kit.dart' show CareField, CarePill, CareSheet;
import '../pro/pro_art.dart';
import '../pro/pro_kit.dart';
import 'rx.dart';
import 'rx_paper.dart';

// ---------------------------------------------------------------------------------------------------------------------
// P15 · the brief

/// P15: who's coming in: name, age, token; the allergy band when shared for today; their words; checked in or running
/// late; the last visit with this doctor (its words, what was prescribed, how they said they were the day after).
class BriefScreen extends ConsumerStatefulWidget {
  const BriefScreen({super.key, required this.visitId, required this.onBack, required this.onWrite});
  final String visitId;
  final VoidCallback onBack;
  final VoidCallback onWrite;

  @override
  ConsumerState<BriefScreen> createState() => _BriefScreenState();
}

class _BriefScreenState extends ConsumerState<BriefScreen> {
  Brief? _brief;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final b = await ref.read(padServiceProvider).brief(widget.visitId);
      if (mounted) setState(() => _brief = b);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _brief;
    final canWrite = b != null && (b.status == 'called' || b.status == 'in_room' || b.status == 'done');
    return ProPage(
      label: RxCopy.briefLabel,
      onBack: widget.onBack,
      dock: canWrite
          ? PrimaryButton(
              label: b.plan == 'signed' ? RxCopy.seeSigned : (b.plan == 'draft' ? RxCopy.keepWriting : RxCopy.write),
              onPressed: widget.onWrite,
              tone: ButtonTone.pro,
            )
          : null,
      body: (context, time) => ProScroll(
        top: [
          if (_failed) ...[
            Text(RxCopy.notSaved, style: ProType.bad),
            ProQuiet(label: 'Try again', onTap: _load),
          ] else if (b == null)
            const SizedBox(
              height: 120,
              child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
            )
          else ...[
            Semantics(
              header: true,
              child: Text('${b.name}${b.age == null ? '' : ', ${b.age}'}', style: KpType.doctorName),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                CarePill('Token ${b.token}', fill: AdColors.proWash, ink: AdColors.proIndigo),
                if (b.checkedIn) const CarePill('Checked in', fill: AdColors.okFill, ink: AdColors.okText),
                if (b.runningLate) const CarePill('Running late', fill: AdColors.noteFill),
              ],
            ),
            const SizedBox(height: 16),
            AllergyBand(allergies: b.allergies, shared: b.shared),
            if (b.conditions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(RxCopy.conditions(b.conditions), style: ProType.body),
            ],
            const SizedBox(height: 20),
            _Label(RxCopy.theirWords),
            const SizedBox(height: 8),
            _Card(child: Text(b.reason == null ? RxCopy.noWords : '“${b.reason}”', style: ProType.body)),
            if (b.taking != null) ...[
              const SizedBox(height: 20),
              _Label(RxCopy.taking),
              const SizedBox(height: 8),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(RxCopy.takingLine(b.taking!), style: ProType.tileTitle),
                    Text(RxCopy.skippedAt(b.taking!.skippedAt), style: ProType.body),
                    for (final (med, text) in b.taking!.notes.take(3)) ...[
                      const SizedBox(height: 6),
                      Text('“$text”', style: ProType.body.copyWith(color: AdColors.ink)),
                      if (med.isNotEmpty) Text(med, style: ProType.help),
                    ],
                    const SizedBox(height: 6),
                    Text(RxCopy.takingNote, style: ProType.help),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            _Label(RxCopy.lastVisit),
            const SizedBox(height: 8),
            _Card(
              child: b.lastDay == null
                  ? Text(RxCopy.firstVisit, style: ProType.body)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(BookCopy.date(b.lastDay!), style: ProType.tileTitle),
                        if (b.lastReason != null) Text('“${b.lastReason}”', style: ProType.body),
                        if (b.lastMedicines.isNotEmpty) Text(b.lastMedicines.join(', '), style: ProType.help),
                        if (b.lastCheckin != null) Text(RxCopy.dayAfter(b.lastCheckin!), style: ProType.help),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The patient's stated allergies, in vermilion; or a quiet line saying none were shared.
class AllergyBand extends StatelessWidget {
  const AllergyBand({super.key, required this.allergies, this.shared = true});
  final List<String> allergies;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final has = allergies.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: has ? AdColors.noteFill : AdColors.lockedFill,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        border: Border(left: BorderSide(color: has ? AdColors.vermilion : AdColors.lockedBorder, width: 4)),
      ),
      child: Text(
        has ? RxCopy.allergyBand(allergies) : RxCopy.noAllergyShared,
        style: has ? KpType.helpBad.copyWith(color: AdColors.errorText) : ProType.help,
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: const BoxDecoration(
      color: AdColors.white,
      borderRadius: BorderRadius.all(Radius.circular(20)),
      boxShadow: AdShadow.card,
    ),
    child: child,
  );
}

/// A chip on the partner side: chosen, the indigo wash with an indigo edge.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap, this.semantics});
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final String? semantics;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: semantics ?? label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: on ? AdColors.proIndigo : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(99)),
          border: Border.all(color: on ? AdColors.proIndigo : AdColors.fieldBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (on) ...[
              const AdIcon(AdGlyph.check, size: 16, color: AdColors.white, weight: 2.6),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(label, style: AdType.chip.copyWith(color: on ? AdColors.white : AdColors.ink)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// − value +, 48 px buttons; a screen reader turns it up and down.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: value,
    increasedValue: onPlus == null ? null : '+',
    decreasedValue: onMinus == null ? null : '−',
    onIncrease: onPlus,
    onDecrease: onMinus,
    excludeSemantics: true,
    child: Row(
      children: [
        _Round(glyph: '−', onTap: onMinus),
        Expanded(
          child: Text(value, textAlign: TextAlign.center, style: ProType.tileTitle),
        ),
        _Round(glyph: '+', onTap: onPlus),
      ],
    ),
  );
}

class _Round extends StatelessWidget {
  const _Round({required this.glyph, required this.onTap});
  final String glyph;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap!();
          },
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: onTap == null ? AdColors.lockedFill : AdColors.proWash, shape: BoxShape.circle),
      child: Text(glyph, style: ProType.tileTitle.copyWith(color: onTap == null ? AdColors.muted : AdColors.proIndigo)),
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// P16–P23 · the pad

enum _Stage { pad, dose, preview, sent }

enum _Sheet { none, allergy, templates, saveTemplate }

/// P16–P23: the prescription for one visit, line by line. The doctor adds medicines (P17, P18), tests, advice, when to
/// see them again, come back sooner if and a note (P20); Repeat last or a template copies their own lines, each to be
/// checked again; an allergy word in a medicine's name asks (P19); Check it once shows the paper (P21); Sign locks it
/// and sends it (P22, P23). The patient sees each line arrive.
class PadScreen extends ConsumerStatefulWidget {
  const PadScreen({super.key, required this.visitId, required this.onBack, required this.onDone});
  final String visitId;
  final VoidCallback onBack;

  /// After sending: back to Today ([seen] when the doctor marked the visit seen).
  final ValueChanged<bool> onDone;

  @override
  ConsumerState<PadScreen> createState() => _PadScreenState();
}

class _PadScreenState extends ConsumerState<PadScreen> with SingleTickerProviderStateMixin {
  Prescription? _rx;
  DoctorWords _words = const DoctorWords();
  List<RxTemplate>? _templates;
  bool _failed = false;
  bool _busy = false;
  String? _note;
  _Stage _stage = _Stage.pad;
  _Sheet _sheet = _Sheet.none;
  RxItem? _editing;
  String? _clash; // the allergy a just-saved medicine's name holds
  RxItem? _clashItem;
  late final _seal = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  final _test = TextEditingController();
  final _advice = TextEditingController();
  final _sign = TextEditingController();
  final _rxNote = TextEditingController();
  final _templateName = TextEditingController();
  final _testFocus = FocusNode();
  final _adviceFocus = FocusNode();
  final _signFocus = FocusNode();
  final _noteFocus = FocusNode();
  final _templateFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _seal.dispose();
    for (final c in [_test, _advice, _sign, _rxNote, _templateName]) {
      c.dispose();
    }
    for (final f in [_testFocus, _adviceFocus, _signFocus, _noteFocus, _templateFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final r = await ref.read(padServiceProvider).open(widget.visitId);
    if (!mounted) return;
    if (r.rx == null) {
      setState(() {
        _failed = true;
        _note = RxCopy.refused(r.word ?? 'failed');
      });
      return;
    }
    setState(() {
      _rx = r.rx;
      _rxNote.text = r.rx!.note ?? '';
      if (r.rx!.signed) _stage = _Stage.preview;
    });
    try {
      final w = await ref.read(padServiceProvider).words();
      if (mounted) setState(() => _words = w);
    } catch (_) {
      // their own words are a help, never needed
    }
  }

  bool _apply(PadResult r) {
    if (r.rx != null) {
      setState(() {
        _rx = r.rx;
        _note = null;
      });
      return true;
    }
    setState(() => _note = RxCopy.refused(r.word ?? 'failed'));
    return false;
  }

  Future<void> _run(Future<PadResult> Function(PadService s) f) async {
    setState(() => _busy = true);
    final r = await f(ref.read(padServiceProvider));
    if (!mounted) return;
    setState(() => _busy = false);
    _apply(r);
  }

  Future<void> _saveRest({
    List<String>? advice,
    List<String>? tests,
    int? review,
    bool clearReview = false,
    List<String>? comeBack,
  }) async {
    final rx = _rx!;
    await _run(
      (s) => s.saveRest(
        rx.id,
        advice: advice ?? rx.advice,
        tests: tests ?? rx.tests,
        reviewDays: clearReview ? null : (review ?? rx.reviewDays),
        comeBackIf: comeBack ?? rx.comeBackIf,
        note: _rxNote.text,
      ),
    );
  }

  Future<String?> _saveItem(RxItem item) async {
    final rx = _rx!;
    setState(() => _busy = true);
    final r = await ref.read(padServiceProvider).saveItem(rx.id, item);
    if (!mounted) return null;
    setState(() => _busy = false);
    if (r.rx == null) {
      return r.word == 'field_invalid' ? RxCopy.field(r.what ?? '') : RxCopy.refused(r.word ?? 'failed');
    }
    _apply(r);
    final clash = allergyClash(item.name, rx.patient.allergies);
    setState(() {
      _stage = _Stage.pad;
      _editing = null;
      if (clash != null && !r.rx!.allergyKept.contains(item.name.trim())) {
        _clash = clash;
        _clashItem = r.rx!.items.lastWhere((i) => i.name == item.name.trim(), orElse: () => item);
        _sheet = _Sheet.allergy;
      }
    });
    return null;
  }

  Future<void> _openTemplates() async {
    setState(() => _sheet = _Sheet.templates);
    try {
      final t = await ref.read(padServiceProvider).templates();
      if (mounted) setState(() => _templates = t);
    } catch (_) {
      if (mounted) setState(() => _templates = const []);
    }
  }

  Future<void> _preview() async {
    await _saveRest();
    if (mounted && _note == null) setState(() => _stage = _Stage.preview);
  }

  Future<void> _signIt() async {
    setState(() => _busy = true);
    final r = await ref.read(padServiceProvider).sign(_rx!.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (_apply(r)) {
      HapticFeedback.heavyImpact();
      if (MediaQuery.disableAnimationsOf(context)) {
        _seal.value = 1;
      } else {
        await _seal.forward(from: 0);
      }
      if (mounted) setState(() => _stage = _Stage.sent);
    }
  }

  Future<void> _seenAndBack() async {
    setState(() => _busy = true);
    await ref.read(bookServiceProvider).advance(widget.visitId, VisitStatus.done);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onDone(true);
  }

  @override
  Widget build(BuildContext context) {
    final rx = _rx;
    if (_stage == _Stage.dose && rx != null) {
      return _DoseEditor(
        item: _editing ?? const RxItem(name: ''),
        patient: rx.patient.name,
        words: _words.medicines,
        onBack: () => setState(() {
          _stage = _Stage.pad;
          _editing = null;
        }),
        onSave: _saveItem,
      );
    }
    return ProPage(
      label: _stage == _Stage.preview ? RxCopy.previewLabel : RxCopy.label,
      onBack: switch (_stage) {
        _Stage.preview when rx != null && !rx.signed => () => setState(() => _stage = _Stage.pad),
        _Stage.sent => null,
        _ => widget.onBack,
      },
      dock: rx == null ? null : _dock(rx),
      overlay: rx == null ? null : _overlay(rx),
      body: (context, time) => ProScroll(
        top: [
          if (_failed) ...[
            Text(_note ?? RxCopy.notSaved, style: ProType.bad),
            ProQuiet(label: 'Try again', onTap: _load),
          ] else if (rx == null)
            const SizedBox(
              height: 120,
              child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
            )
          else
            ...switch (_stage) {
              _Stage.pad => _padBody(rx),
              _Stage.preview => _previewBody(rx),
              _Stage.sent => _sentBody(rx),
              _Stage.dose => const <Widget>[],
            },
        ],
      ),
    );
  }

  Widget? _dock(Prescription rx) => switch (_stage) {
    _Stage.pad => PrimaryButton(
      label: !rx.hasSomething ? RxCopy.writeSomething : (rx.allChecked ? RxCopy.checkOnce : RxCopy.checkCopied),
      onPressed: rx.hasSomething && rx.allChecked && !_busy ? _preview : null,
      tone: ButtonTone.pro,
    ),
    _Stage.preview when !rx.signed => PrimaryButton(
      label: RxCopy.sign,
      onPressed: _busy ? null : _signIt,
      loading: _busy,
      busyLabel: RxCopy.signing,
      tone: ButtonTone.pro,
    ),
    _Stage.sent || _Stage.preview => PrimaryButton(
      label: RxCopy.seenBack,
      onPressed: _busy ? null : _seenAndBack,
      tone: ButtonTone.pro,
    ),
    _ => null,
  };

  Widget? _overlay(Prescription rx) => switch (_sheet) {
    _Sheet.allergy => CareSheet(
      title: RxCopy.allergyTitle,
      onClose: () => setState(() => _sheet = _Sheet.none),
      children: [
        const SizedBox(height: 10),
        Text(RxCopy.allergyWhy(rx.patient.name, _clash ?? '', _clashItem?.name ?? ''), style: ProType.body),
        const SizedBox(height: 18),
        PrimaryButton(
          label: RxCopy.chooseAnother,
          tone: ButtonTone.pro,
          onPressed: () async {
            final id = _clashItem?.id;
            setState(() => _sheet = _Sheet.none);
            if (id != null) await _run((s) => s.removeItem(id));
          },
        ),
        const SizedBox(height: 10),
        PrimaryButton(
          label: RxCopy.keepIt,
          tone: ButtonTone.outline,
          onPressed: () async {
            final name = _clashItem?.name;
            setState(() => _sheet = _Sheet.none);
            if (name != null) await _run((s) => s.keepAllergy(rx.id, name));
          },
        ),
      ],
    ),
    _Sheet.templates => CareSheet(
      title: RxCopy.useTemplate.toLowerCase(),
      onClose: () => setState(() => _sheet = _Sheet.none),
      children: [
        const SizedBox(height: 12),
        if (_templates == null)
          const SizedBox(height: 60)
        else if (_templates!.isEmpty)
          Text(RxCopy.noTemplates, style: ProType.body)
        else
          for (final t in _templates!) ...[
            _TemplateRow(
              template: t,
              onTap: () async {
                setState(() => _sheet = _Sheet.none);
                await _run((s) => s.useTemplate(rx.id, t.id));
              },
            ),
            const SizedBox(height: 10),
          ],
      ],
    ),
    _Sheet.saveTemplate => CareSheet(
      title: RxCopy.saveTemplate.toLowerCase(),
      onClose: () => setState(() => _sheet = _Sheet.none),
      children: [
        const SizedBox(height: 12),
        CareField(
          label: RxCopy.templateName,
          controller: _templateName,
          focusNode: _templateFocus,
          max: 40,
          words: true,
          last: true,
          accent: AdColors.proIndigo,
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: RxCopy.saveTemplate,
          tone: ButtonTone.pro,
          onPressed: () async {
            final word = await ref.read(padServiceProvider).saveTemplate(rx.id, _templateName.text);
            if (!mounted) return;
            setState(() {
              _sheet = _Sheet.none;
              _note = word == null ? RxCopy.templateSaved : RxCopy.refused(word);
            });
          },
        ),
      ],
    ),
    _Sheet.none => null,
  };

  List<Widget> _patientHead(Prescription rx) => [
    Text(
      [
        rx.patient.name,
        if (rx.patient.age != null) '${rx.patient.age}',
        if (rx.patient.token != null) 'token ${rx.patient.token}',
      ].join(' · '),
      style: ProType.tileTitle,
    ),
    const SizedBox(height: 10),
    AllergyBand(allergies: rx.patient.allergies, shared: rx.patient.allergies.isNotEmpty),
  ];

  List<Widget> _padBody(Prescription rx) => [
    ..._patientHead(rx),
    if (_note != null) ...[
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(_note!, style: _note == RxCopy.templateSaved ? ProType.good : ProType.bad),
      ),
    ],
    const SizedBox(height: 20),
    _Label('${RxCopy.medicines} · ${rx.items.length}'),
    const SizedBox(height: 10),
    for (final (n, i) in rx.items.indexed) ...[
      _MedicineCard(
        n: n + 1,
        item: i,
        kept: rx.allergyKept.contains(i.name),
        onEdit: () => setState(() {
          _editing = i;
          _stage = _Stage.dose;
        }),
        onCheck: i.checked || i.id == null ? null : () => _run((s) => s.checkItem(i.id!)),
        onRemove: i.id == null ? null : () => _run((s) => s.removeItem(i.id!)),
      ),
      const SizedBox(height: 10),
    ],
    Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        ProQuiet(
          label: RxCopy.addMedicine,
          onTap: _busy
              ? null
              : () => setState(() {
                  _editing = null;
                  _stage = _Stage.dose;
                }),
        ),
        ProQuiet(label: RxCopy.repeatLast, onTap: _busy ? null : () => _run((s) => s.repeatLast(rx.id))),
        ProQuiet(label: RxCopy.useTemplate, onTap: _busy ? null : _openTemplates),
      ],
    ),
    const SizedBox(height: 16),
    _ListEditor(
      label: RxCopy.tests,
      items: rx.tests,
      often: _words.tests,
      addLabel: RxCopy.addTest,
      controller: _test,
      focus: _testFocus,
      onChange: (l) => _saveRest(tests: l),
    ),
    const SizedBox(height: 16),
    _ListEditor(
      label: RxCopy.advice,
      items: rx.advice,
      often: _words.advice,
      addLabel: RxCopy.addAdvice,
      controller: _advice,
      focus: _adviceFocus,
      onChange: (l) => _saveRest(advice: l),
    ),
    const SizedBox(height: 16),
    _Label(RxCopy.seeAgain),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final d in RxCopy.reviews)
          _Chip(
            label: RxCopy.review(d),
            on: rx.reviewDays == d,
            onTap: _busy ? null : () => d == null ? _saveRest(clearReview: true) : _saveRest(review: d),
          ),
      ],
    ),
    const SizedBox(height: 16),
    _ListEditor(
      label: RxCopy.comeBack,
      items: rx.comeBackIf,
      often: _words.comeBackIf,
      addLabel: RxCopy.addSign,
      controller: _sign,
      focus: _signFocus,
      max: 8,
      onChange: (l) => _saveRest(comeBack: l),
    ),
    const SizedBox(height: 16),
    CareField(
      label: RxCopy.note,
      hint: RxCopy.noteHint,
      controller: _rxNote,
      focusNode: _noteFocus,
      max: 600,
      lines: 4,
      accent: AdColors.proIndigo,
    ),
  ];

  List<Widget> _previewBody(Prescription rx) => [
    Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(color: AdColors.ink, borderRadius: BorderRadius.all(Radius.circular(24))),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          RxPaper(rx: rx),
          if (rx.signed)
            Positioned(
              right: 10,
              bottom: 10,
              child: AnimatedBuilder(
                animation: _seal,
                builder: (context, child) {
                  final t = rx.signed && _seal.value == 0 && !_seal.isAnimating ? 1.0 : _seal.value;
                  final e = Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
                  return Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.rotate(
                      angle: (-24 + 16 * e) * 3.14159 / 180,
                      child: Transform.scale(scale: 1.8 - .8 * e, child: child),
                    ),
                  );
                },
                child: const _Seal(),
              ),
            ),
        ],
      ),
    ),
    if (_note != null) ...[
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(_note!, style: _note == RxCopy.templateSaved ? ProType.good : ProType.bad),
      ),
    ],
    const SizedBox(height: 8),
    Wrap(
      spacing: 16,
      children: [
        if (!rx.signed) ProQuiet(label: RxCopy.edit, onTap: () => setState(() => _stage = _Stage.pad)),
        ProQuiet(label: RxCopy.saveTemplate, onTap: () => setState(() => _sheet = _Sheet.saveTemplate)),
      ],
    ),
  ];

  List<Widget> _sentBody(Prescription rx) => [
    const ProHeadline(RxCopy.sent),
    const SizedBox(height: 12),
    Text(RxCopy.sentLine(rx.signedAt ?? DateTime.now(), rx.patient.name), style: ProType.lede),
    const SizedBox(height: 18),
    _Card(
      child: Row(
        children: [
          const AdIcon(AdGlyph.check, size: 22, color: AdColors.okText, weight: 2.4),
          const SizedBox(width: 10),
          Expanded(child: Text('${rx.patient.name.split(' ').first}’s phone', style: ProType.tileTitle)),
        ],
      ),
    ),
    const SizedBox(height: 8),
    ProQuiet(label: RxCopy.stillWithThem, onTap: () => widget.onDone(false)),
  ];
}

class _Seal extends StatelessWidget {
  const _Seal();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AdColors.vermilion.withValues(alpha: .08),
        border: Border.all(color: AdColors.vermilion, width: 3),
      ),
      child: Text('SIGNED', style: KpType.stamp.copyWith(color: AdColors.vermilion)),
    ),
  );
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({required this.template, required this.onTap});
  final RxTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${template.name}. ${RxCopy.counts(template.medicines, template.tests, 0)}',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(template.name, style: ProType.tileTitle),
            Text(
              [
                RxCopy.counts(template.medicines, template.tests, 0),
                RxCopy.used(template.used),
              ].where((s) => s.isNotEmpty).join(' · '),
              style: ProType.help,
            ),
          ],
        ),
      ),
    ),
  );
}

/// One medicine on the pad: its number, name, the line as the patient will read it, its times; a copied line waits
/// for the doctor's check.
class _MedicineCard extends StatelessWidget {
  const _MedicineCard({
    required this.n,
    required this.item,
    required this.kept,
    required this.onEdit,
    required this.onCheck,
    required this.onRemove,
  });
  final int n;
  final RxItem item;
  final bool kept;
  final VoidCallback onEdit;
  final VoidCallback? onCheck;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    decoration: BoxDecoration(
      color: AdColors.white,
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      boxShadow: AdShadow.card,
      border: item.checked ? null : Border.all(color: AdColors.haldi, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: '${item.name}. ${item.howToRead}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onEdit,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: 28,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: AdColors.proWash, shape: BoxShape.circle),
                    child: Center(
                      child: MediaQuery.withNoTextScaling(
                        child: Text('$n', style: KpType.pill.copyWith(color: AdColors.proIndigo)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: ProType.tileTitle),
                      const SizedBox(height: 2),
                      Text(item.howToRead, style: ProType.body.copyWith(color: AdColors.ink)),
                      if (item.purpose != null) Text(item.purpose!, style: ProType.help),
                      if (kept) Text(RxCopy.allergyNoted, style: ProType.help.copyWith(color: AdColors.errorText)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (item.needed)
                            const CarePill('When needed', fill: AdColors.proWash, ink: AdColors.proIndigo)
                          else
                            for (final t in item.timeWords)
                              CarePill(t, fill: AdColors.proWash, ink: AdColors.proIndigo),
                          if (!item.checked) const CarePill(RxCopy.copiedCheck, fill: AdColors.tileOn),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 16,
          children: [
            if (onCheck != null) ProQuiet(label: RxCopy.checkIt, onTap: onCheck),
            if (onRemove != null) ProQuiet(label: RxCopy.remove, onTap: onRemove, color: AdColors.muted),
          ],
        ),
      ],
    ),
  );
}

/// A list of the doctor's own short lines (tests, advice, come back sooner if): what's on it as chips (tap to take one
/// off), the doctor's often-written lines as chips to add, and a field for a new one.
class _ListEditor extends StatelessWidget {
  const _ListEditor({
    required this.label,
    required this.items,
    required this.often,
    required this.addLabel,
    required this.controller,
    required this.focus,
    required this.onChange,
    this.max = 12,
  });
  final String label;
  final List<String> items;
  final List<String> often;
  final String addLabel;
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<List<String>> onChange;
  final int max;

  void _add() {
    final t = controller.text.trim();
    if (t.length < 2 || items.contains(t) || items.length >= max) return;
    controller.clear();
    onChange([...items, t]);
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = [
      for (final o in often)
        if (!items.contains(o)) o,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Label(label),
        const SizedBox(height: 10),
        if (items.isNotEmpty || suggestions.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in items)
                _Chip(label: i, on: true, semantics: '$i, remove', onTap: () => onChange([...items]..remove(i))),
              for (final s in suggestions.take(6))
                _Chip(label: '+ $s', on: false, onTap: items.length >= max ? null : () => onChange([...items, s])),
            ],
          ),
        const SizedBox(height: 10),
        CareField(
          label: addLabel,
          controller: controller,
          focusNode: focus,
          max: 120,
          last: true,
          accent: AdColors.proIndigo,
          onSubmitted: _add,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: ProQuiet(label: RxCopy.add, onTap: _add),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// P17, P18 · a medicine and its dose

/// P17, P18: one medicine line. The name as the doctor writes it (their own often-written names to pick from); how
/// much; on a schedule or when needed; food; for how long; "for …" in their words. "How Meera will read it" updates as
/// they go: exactly what her app shows. The server checks every field again.
class _DoseEditor extends StatefulWidget {
  const _DoseEditor({
    required this.item,
    required this.patient,
    required this.words,
    required this.onBack,
    required this.onSave,
  });
  final RxItem item;
  final String patient;
  final List<String> words;
  final VoidCallback onBack;

  /// Null when saved; otherwise what to fix.
  final Future<String?> Function(RxItem item) onSave;

  @override
  State<_DoseEditor> createState() => _DoseEditorState();
}

class _DoseEditorState extends State<_DoseEditor> {
  late RxItem _item = widget.item.name.isEmpty
      ? const RxItem(name: '', schedule: 'fixed', morning: true, night: true, food: 'after', days: 3)
      : widget.item;
  late final _name = TextEditingController(text: widget.item.name);
  late final _onlyIf = TextEditingController(text: widget.item.whenNeeded ?? '');
  late final _purpose = TextEditingController(text: widget.item.purpose ?? '');
  late final _missed = TextEditingController(text: widget.item.missedNote ?? '');
  final _nameFocus = FocusNode();
  final _onlyIfFocus = FocusNode();
  final _purposeFocus = FocusNode();
  final _missedFocus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _onlyIf, _purpose, _missed]) {
      c.dispose();
    }
    for (final f in [_nameFocus, _onlyIfFocus, _purposeFocus, _missedFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  /// The line as it stands, with an emptied "only if" or "for …" gone (not kept from before).
  RxItem get _current {
    final need = _onlyIf.text.trim(), purpose = _purpose.text.trim(), missed = _missed.text.trim();
    final i = _item;
    return RxItem(
      id: i.id,
      name: _name.text,
      amount: i.amount,
      unit: i.unit,
      schedule: i.schedule,
      morning: i.morning,
      afternoon: i.afternoon,
      night: i.night,
      whenNeeded: need.isEmpty ? null : need,
      maxPerDay: i.maxPerDay,
      gapHours: i.gapHours,
      food: i.food,
      days: i.days,
      purpose: purpose.isEmpty ? null : purpose,
      missedNote: missed.isEmpty ? null : missed,
      checked: i.checked,
    );
  }

  double get _step => _item.unit == 'ml' ? 2.5 : .5;
  double get _min => _item.unit == 'ml' ? 2.5 : .5;
  double get _max => _item.unit == 'ml' ? 50 : 10;

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final it = _current;
    if (it.name.trim().length < 2) {
      setState(() => _error = RxCopy.field('name'));
      return;
    }
    if (it.needed && (it.whenNeeded?.trim().length ?? 0) < 2) {
      setState(() => _error = RxCopy.field('when_needed'));
      return;
    }
    if (!it.needed && !(it.morning || it.afternoon || it.night)) {
      setState(() => _error = RxCopy.field('times'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final why = await widget.onSave(it);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = why;
    });
  }

  @override
  Widget build(BuildContext context) {
    final it = _current;
    final suggestions = [
      for (final w in widget.words)
        if (_name.text.trim().isEmpty || w.toLowerCase().contains(_name.text.trim().toLowerCase())) w,
    ];
    return ProPage(
      label: RxCopy.medicineLabel,
      onBack: widget.onBack,
      dock: PrimaryButton(
        label: RxCopy.done,
        onPressed: _busy ? null : _save,
        loading: _busy,
        busyLabel: RxCopy.saving,
        tone: ButtonTone.pro,
      ),
      body: (context, time) => ProScroll(
        top: [
          CareField(
            label: RxCopy.name,
            hint: RxCopy.nameHint,
            controller: _name,
            focusNode: _nameFocus,
            max: 80,
            accent: AdColors.proIndigo,
            onChanged: (_) => setState(() {}),
          ),
          if (suggestions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(RxCopy.youOften, style: ProType.label),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final w in suggestions.take(6))
                  _Chip(label: w, on: _name.text.trim() == w, onTap: () => setState(() => _name.text = w)),
              ],
            ),
          ],
          const SizedBox(height: 18),
          _Label(RxCopy.howMuch.toUpperCase()),
          const SizedBox(height: 8),
          _Stepper(
            label: RxCopy.howMuch,
            value: '${amountWord(it.amount)} ${unitWord(it.unit, it.amount)}',
            onMinus: it.amount - _step >= _min - .001
                ? () => setState(() => _item = _item.copyWith(amount: it.amount - _step))
                : null,
            onPlus: it.amount + _step <= _max + .001
                ? () => setState(() => _item = _item.copyWith(amount: it.amount + _step))
                : null,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final u in units)
                _Chip(
                  label: RxCopy.unit(u),
                  on: it.unit == u,
                  onTap: () => setState(() {
                    final amt = u == 'ml' ? (it.amount < 2.5 ? 5 : it.amount) : (it.amount > 10 ? 1 : it.amount);
                    _item = _item.copyWith(unit: u, amount: amt);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 18),
          _Label(RxCopy.when.toUpperCase()),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                label: RxCopy.onSchedule,
                on: !it.needed,
                onTap: () => setState(() => _item = _item.copyWith(schedule: 'fixed')),
              ),
              _Chip(
                label: RxCopy.whenNeeded,
                on: it.needed,
                onTap: () => setState(() => _item = _item.copyWith(schedule: 'needed')),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (!it.needed)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Chip(
                  label: RxCopy.morning,
                  on: it.morning,
                  onTap: () => setState(() => _item = _item.copyWith(morning: !it.morning)),
                ),
                _Chip(
                  label: RxCopy.afternoon,
                  on: it.afternoon,
                  onTap: () => setState(() => _item = _item.copyWith(afternoon: !it.afternoon)),
                ),
                _Chip(
                  label: RxCopy.night,
                  on: it.night,
                  onTap: () => setState(() => _item = _item.copyWith(night: !it.night)),
                ),
              ],
            )
          else ...[
            CareField(
              label: RxCopy.onlyIf,
              hint: RxCopy.onlyIfHint,
              controller: _onlyIf,
              focusNode: _onlyIfFocus,
              max: 80,
              accent: AdColors.proIndigo,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            _Stepper(
              label: RxCopy.atMost,
              value: it.maxPerDay == null ? 'No limit' : '${it.maxPerDay} a day',
              onMinus: it.maxPerDay == null
                  ? null
                  : () => setState(() => _item = it.maxPerDay! <= 1 ? _withMax(null) : _withMax(it.maxPerDay! - 1)),
              onPlus: (it.maxPerDay ?? 0) >= 12
                  ? null
                  : () => setState(() => _item = _withMax((it.maxPerDay ?? 0) + 1)),
            ),
            const SizedBox(height: 10),
            _Stepper(
              label: RxCopy.gap,
              value: it.gapHours == null ? 'Any gap' : '${it.gapHours} hours apart',
              onMinus: it.gapHours == null
                  ? null
                  : () => setState(() => _item = it.gapHours! <= 1 ? _withGap(null) : _withGap(it.gapHours! - 1)),
              onPlus: (it.gapHours ?? 0) >= 24 ? null : () => setState(() => _item = _withGap((it.gapHours ?? 0) + 1)),
            ),
          ],
          const SizedBox(height: 18),
          _Label(RxCopy.food.toUpperCase()),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (k, l) in const [('after', RxCopy.after), ('before', RxCopy.before), ('any', RxCopy.any)])
                _Chip(
                  label: l,
                  on: it.food == k,
                  onTap: () => setState(() => _item = _item.copyWith(food: k)),
                ),
            ],
          ),
          const SizedBox(height: 18),
          _Label(RxCopy.forDays.toUpperCase()),
          const SizedBox(height: 8),
          _Stepper(
            label: RxCopy.forDays,
            value: it.days == null ? RxCopy.untilStop : RxCopy.days(it.days!),
            onMinus: it.days == null || it.days! <= 1
                ? null
                : () => setState(() => _item = _item.copyWith(days: it.days! - 1)),
            onPlus: it.days == null || it.days! >= 90
                ? null
                : () => setState(() => _item = _item.copyWith(days: it.days! + 1)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in const [3, 5, 7, 14, 30])
                _Chip(
                  label: RxCopy.days(d),
                  on: it.days == d,
                  onTap: () => setState(() => _item = _item.copyWith(days: d)),
                ),
              _Chip(
                label: RxCopy.untilStop,
                on: it.days == null,
                onTap: () => setState(() => _item = _item.copyWith(clearDays: true)),
              ),
            ],
          ),
          const SizedBox(height: 18),
          CareField(
            label: RxCopy.purpose,
            hint: RxCopy.purposeHint,
            controller: _purpose,
            focusNode: _purposeFocus,
            max: 60,
            accent: AdColors.proIndigo,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          CareField(
            label: RxCopy.missedLabel,
            hint: RxCopy.missedHint,
            controller: _missed,
            focusNode: _missedFocus,
            max: 200,
            lines: 2,
            accent: AdColors.proIndigo,
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AdColors.proWash,
              borderRadius: BorderRadius.all(Radius.circular(18)),
            ),
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    RxCopy.howTheyRead(widget.patient),
                    style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
                  ),
                  const SizedBox(height: 6),
                  Text(it.name.trim().isEmpty ? '…' : it.name.trim(), style: ProType.tileTitle),
                  Text(it.howToRead, style: ProType.body.copyWith(color: AdColors.ink)),
                ],
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Semantics(liveRegion: true, child: Text(_error!, style: ProType.bad)),
          ],
        ],
      ),
    );
  }

  RxItem _withMax(int? v) => RxItem(
    id: _item.id,
    name: _item.name,
    amount: _item.amount,
    unit: _item.unit,
    schedule: _item.schedule,
    morning: _item.morning,
    afternoon: _item.afternoon,
    night: _item.night,
    whenNeeded: _item.whenNeeded,
    maxPerDay: v,
    gapHours: _item.gapHours,
    food: _item.food,
    days: _item.days,
    purpose: _item.purpose,
    missedNote: _item.missedNote,
  );

  RxItem _withGap(int? v) => RxItem(
    id: _item.id,
    name: _item.name,
    amount: _item.amount,
    unit: _item.unit,
    schedule: _item.schedule,
    morning: _item.morning,
    afternoon: _item.afternoon,
    night: _item.night,
    whenNeeded: _item.whenNeeded,
    maxPerDay: _item.maxPerDay,
    gapHours: v,
    food: _item.food,
    days: _item.days,
    purpose: _item.purpose,
    missedNote: _item.missedNote,
  );
}
