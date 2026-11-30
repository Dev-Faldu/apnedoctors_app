import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart' show AMood;
import '../../shared/widgets/primary_button.dart';
import '../consent/consent_parts.dart' show KpSwitch;
import 'application_screen.dart' show ProFieldBox;
import '../book/book.dart' show Department, Facility, locationSourceProvider;
import 'practice.dart';
import 'pro_art.dart' show ProType;
import 'pro_kit.dart';

enum _Step { practice, hours }

/// PR9 · your practice, then your hours (docs/product/specs/book.md): two steps on the partner page, each saved to
/// the server before the next. Everything is checked as typed by the server's own rules; nothing is sent that would
/// be refused.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key, required this.onBack, required this.onDone, this.startAtHours = false});
  final VoidCallback onBack;

  /// Both saved: back to the doctor's home.
  final VoidCallback onDone;

  /// Opened to change only the hours.
  final bool startAtHours;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  late _Step _step = widget.startAtHours ? _Step.hours : _Step.practice;
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;
  String? _note;

  final _text = {for (final f in practiceFields) f.key: TextEditingController()};
  final _focus = {for (final f in practiceFields) f.key: FocusNode()};
  final _errors = <String, String>{};
  final _languages = <String>{};
  int _visit = 15;
  String _department = 'general';
  int _followUp = 0;
  final _facilities = <String>{};
  String? _deskCode;
  bool _hasLocation = false;
  bool _locating = false;
  String? _locationNote;

  /// The week, by weekday (1–7): no times is a closed day.
  final _week = {for (var d = 1; d <= 7; d++) d: <HoursRange>[]};

  @override
  void initState() {
    super.initState();
    for (final f in _focus.values) {
      f.addListener(() => setState(() {}));
    }
    _load();
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final m = await ref.read(practiceServiceProvider).mine();
      if (!mounted) return;
      final p = m.practice;
      if (p != null) {
        _text['fee_rupees']!.text = '${p.feeRupees}';
        _text['clinic_name']!.text = p.clinicName;
        _text['address']!.text = p.address;
        _text['city']!.text = p.city;
        _text['pincode']!.text = p.pincode;
        _text['about']!.text = p.about ?? '';
        _languages
          ..clear()
          ..addAll(p.languages);
        _visit = p.visitMinutes;
        _text['room']!.text = p.room ?? '';
        _department = p.department;
        _followUp = p.followUpDays;
        _facilities
          ..clear()
          ..addAll(p.facilities);
        _deskCode = p.deskCode;
        _hasLocation = p.lat != null;
      }
      for (final d in _week.keys) {
        _week[d] = [
          for (final h in m.hours)
            if (h.weekday == d) h,
        ]..sort((a, b) => a.starts - b.starts);
      }
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  // ---- step 1: the practice --------------------------------------------------------------------------------

  Future<void> _savePractice() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final errors = <String, String>{
      for (final f in practiceFields)
        if (f.check(_text[f.key]!.text) case final String why) f.key: why,
    };
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
      _note = _languages.isEmpty ? PracticeCopy.pickLanguage : null;
    });
    if (errors.isNotEmpty || _languages.isEmpty) return;
    setState(() => _busy = true);
    final about = _text['about']!.text.trim();
    final r = await ref
        .read(practiceServiceProvider)
        .save(
          Practice(
            feeRupees: int.parse(_text['fee_rupees']!.text.trim()),
            clinicName: _text['clinic_name']!.text,
            address: _text['address']!.text,
            city: _text['city']!.text,
            pincode: _text['pincode']!.text,
            about: about.isEmpty ? null : about,
            languages: [
              for (final l in practiceLanguages)
                if (_languages.contains(l)) l,
            ],
            visitMinutes: _visit,
            department: _department,
            followUpDays: _followUp,
            room: _text['room']!.text,
            facilities: [
              for (final f in Facility.values)
                if (_facilities.contains(f.key)) f.key,
            ],
          ),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case PracticeSaved():
        HapticFeedback.selectionClick();
        setState(() {
          _step = _Step.hours;
          _note = null;
        });
      case PracticeRefused(word: 'field_invalid', :final what?):
        final f = practiceFields.where((f) => f.key == what).firstOrNull;
        setState(() => f == null ? _note = PracticeCopy.notSaved : _errors[what] = f.rule);
      case PracticeRefused(word: 'languages_needed'):
        setState(() => _note = PracticeCopy.pickLanguage);
      case PracticeRefused():
        setState(() => _note = PracticeCopy.notSaved);
    }
  }

  // ---- step 2: the hours -----------------------------------------------------------------------------------

  List<HoursRange> get _hours => [for (final d in _week.keys) ..._week[d]!];

  void _setDay(int d, bool open) {
    setState(() {
      _note = null;
      _week[d] = open ? [HoursRange(d, 10 * 60, 13 * 60)] : [];
    });
  }

  void _addEvening(int d) {
    final morning = _week[d]!.first;
    final start = (morning.ends + 60).clamp(morning.ends, 23 * 60 + 45 - _visit);
    final end = (start + 3 * 60).clamp(start + _visit, 23 * 60 + 45);
    setState(() {
      _note = null;
      _week[d] = [morning, HoursRange(d, start, end)];
    });
  }

  void _removeEvening(int d) => setState(() {
    _note = null;
    _week[d] = [_week[d]!.first];
  });

  void _sameEveryWeekday() {
    HapticFeedback.selectionClick();
    setState(() {
      _note = null;
      for (var d = 2; d <= 6; d++) {
        _week[d] = [for (final h in _week[1]!) HoursRange(d, h.starts, h.ends)];
      }
    });
  }

  Future<void> _saveHours() async {
    if (_busy) return;
    final problem = hoursProblem(_hours, _visit);
    if (problem != null) return setState(() => _note = PracticeCopy.dayProblem(problem, _visit));
    setState(() {
      _busy = true;
      _note = null;
    });
    final r = await ref.read(practiceServiceProvider).saveHours(_hours);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case PracticeSaved():
        HapticFeedback.mediumImpact();
        widget.onDone();
      case PracticeRefused(word: 'hours_invalid', :final what) when int.tryParse(what ?? '') != null:
        setState(() => _note = PracticeCopy.dayProblem(int.parse(what!), _visit));
      case PracticeRefused():
        setState(() => _note = PracticeCopy.notSaved);
    }
  }

  // ---- the page --------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final practice = _step == _Step.practice;
    return ProPage(
      onBack: practice || widget.startAtHours ? widget.onBack : () => setState(() => _step = _Step.practice),
      backLabel: practice || widget.startAtHours ? 'Back' : 'Back to your practice',
      body: (context, time) {
        if (_loading || _failed) {
          return ProScroll(
            top: [
              ProHeadline(practice ? PracticeCopy.practice : PracticeCopy.hours),
              const SizedBox(height: 18),
              if (_failed) ...[
                Semantics(liveRegion: true, child: Text(PracticeCopy.couldNotLoad, style: ProType.bad)),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ProQuiet(label: PracticeCopy.tryAgain, onTap: _load),
                ),
              ] else
                const SizedBox(
                  height: 140,
                  child: Center(child: StethoscopeA(size: 72, mood: AMood.listening)),
                ),
            ],
          );
        }
        return ProScroll(top: practice ? _practiceBody() : _hoursBody());
      },
      dock: _loading || _failed
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_note != null) ...[
                  Semantics(liveRegion: true, child: Text(_note!, style: ProType.bad)),
                  const SizedBox(height: 8),
                ],
                PrimaryButton(
                  label: practice ? PracticeCopy.next : PracticeCopy.saveHours,
                  busyLabel: PracticeCopy.saving,
                  loading: _busy,
                  tone: ButtonTone.pro,
                  onPressed: practice ? _savePractice : _saveHours,
                ),
              ],
            ),
    );
  }

  List<Widget> _practiceBody() => [
    Text('STEP 1 OF 2 · YOUR PRACTICE', style: ProType.step),
    const SizedBox(height: 10),
    const ProHeadline(PracticeCopy.practice),
    const SizedBox(height: 12),
    Text(PracticeCopy.practiceLede, style: ProType.lede),
    const SizedBox(height: 20),
    for (final (i, f) in practiceFields.indexed) ...[
      ProFieldBox(
        field: f,
        controller: _text[f.key]!,
        focusNode: _focus[f.key]!,
        error: _errors[f.key],
        last: i == practiceFields.length - 1,
        onSubmitted: () {
          if (i + 1 < practiceFields.length) _focus[practiceFields[i + 1].key]!.requestFocus();
        },
      ),
      const SizedBox(height: 14),
    ],
    const SizedBox(height: 8),
    _Label(PracticeCopy.languages),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final l in practiceLanguages)
          _Chip(
            label: l,
            on: _languages.contains(l),
            onTap: () => setState(() {
              _note = null;
              _languages.contains(l) ? _languages.remove(l) : _languages.add(l);
            }),
          ),
      ],
    ),
    const SizedBox(height: 22),
    _Label(PracticeCopy.visit),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final m in visitLengths)
          _Chip(label: PracticeCopy.minutes(m), on: _visit == m, onTap: () => setState(() => _visit = m)),
      ],
    ),
    const SizedBox(height: 22),
    _Label(PracticeCopy.kind),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final d in Department.values)
          _Chip(label: d.label, on: _department == d.key, onTap: () => setState(() => _department = d.key)),
      ],
    ),
    const SizedBox(height: 22),
    _Label(PracticeCopy.followUp),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final n in const [0, 3, 7, 15])
          _Chip(label: PracticeCopy.followUpDays(n), on: _followUp == n, onTap: () => setState(() => _followUp = n)),
      ],
    ),
    const SizedBox(height: 22),
    _Label(PracticeCopy.onSite),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in Facility.values)
          _Chip(
            label: f.label,
            on: _facilities.contains(f.key),
            onTap: () =>
                setState(() => _facilities.contains(f.key) ? _facilities.remove(f.key) : _facilities.add(f.key)),
          ),
      ],
    ),
    if (_deskCode != null) ...[
      const SizedBox(height: 22),
      _ClinicCard(
        title: PracticeCopy.location,
        line: _hasLocation ? PracticeCopy.hasLocation : PracticeCopy.noLocation,
        note: _locationNote,
        action: _locating ? PracticeCopy.locating : PracticeCopy.useLocation,
        onAction: _locating ? null : _useLocation,
      ),
      const SizedBox(height: 12),
      _ClinicCard(title: PracticeCopy.deskCode, big: _deskCode, line: PracticeCopy.deskLine(_deskCode!)),
    ],
    const SizedBox(height: 12),
  ];

  Future<void> _useLocation() async {
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    final here = await ref.read(locationSourceProvider).here();
    if (!mounted) return;
    if (here == null) {
      setState(() {
        _locating = false;
        _locationNote = PracticeCopy.locationFailed;
      });
      return;
    }
    final r = await ref.read(practiceServiceProvider).setLocation(here.lat, here.lng);
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (r is PracticeSaved) {
        HapticFeedback.selectionClick();
        _hasLocation = true;
      } else {
        _locationNote = PracticeCopy.locationFailed;
      }
    });
  }

  List<Widget> _hoursBody() => [
    if (!widget.startAtHours) ...[Text('STEP 2 OF 2 · YOUR HOURS', style: ProType.step), const SizedBox(height: 10)],
    const ProHeadline(PracticeCopy.hours),
    const SizedBox(height: 12),
    Text(PracticeCopy.hoursLede, style: ProType.lede),
    const SizedBox(height: 20),
    for (var d = 1; d <= 7; d++) ...[
      _DayCard(
        weekday: d,
        ranges: _week[d]!,
        visit: _visit,
        onOpen: (open) => _setDay(d, open),
        onChange: (i, r) => setState(() {
          _note = null;
          _week[d] = [..._week[d]!]..[i] = r;
        }),
        onAddEvening: () => _addEvening(d),
        onRemoveEvening: () => _removeEvening(d),
      ),
      if (d == 1 && _week[1]!.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: ProQuiet(label: PracticeCopy.sameEveryWeekday, onTap: _sameEveryWeekday),
        ),
      const SizedBox(height: 12),
    ],
  ];
}

/// A section's name in caps.
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text.toUpperCase(),
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      style: KpType.sectionLabel,
    ),
  );
}

/// A choice as a chip; chosen, it takes the partner indigo.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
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

/// One day of the week: open or closed, and its one or two times.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.weekday,
    required this.ranges,
    required this.visit,
    required this.onOpen,
    required this.onChange,
    required this.onAddEvening,
    required this.onRemoveEvening,
  });
  final int weekday;
  final List<HoursRange> ranges;
  final int visit;
  final ValueChanged<bool> onOpen;
  final void Function(int index, HoursRange range) onChange;
  final VoidCallback onAddEvening;
  final VoidCallback onRemoveEvening;

  static const _last = 23 * 60 + 45;

  @override
  Widget build(BuildContext context) {
    final day = weekdays[weekday - 1];
    final open = ranges.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 10),
      decoration: const BoxDecoration(
        color: AdColors.white,
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: AdShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(day, style: ProType.tileTitle)),
              if (!open) Text(PracticeCopy.closed, style: ProType.tileSub),
              const SizedBox(width: 6),
              KpSwitch(value: open, label: '$day open', onColour: AdColors.proIndigo, onChanged: onOpen),
            ],
          ),
          for (final (i, r) in ranges.indexed) ...[
            if (i == 1) const ColoredBox(color: AdColors.softLine, child: SizedBox(height: 1)),
            _TimeStepper(
              label: PracticeCopy.from,
              spoken: '$day ${i == 0 ? 'first' : 'second'} time, from',
              minutes: r.starts,
              min: i == 1 ? ranges[0].ends : 0,
              max: r.ends - visit,
              onChanged: (v) => onChange(i, r.copyWith(starts: v)),
            ),
            _TimeStepper(
              label: PracticeCopy.to,
              spoken: '$day ${i == 0 ? 'first' : 'second'} time, to',
              minutes: r.ends,
              min: r.starts + visit,
              max: i == 0 && ranges.length > 1 ? ranges[1].starts : _last,
              onChanged: (v) => onChange(i, r.copyWith(ends: v)),
            ),
          ],
          if (open)
            Align(
              alignment: Alignment.centerLeft,
              child: ranges.length == 1
                  ? (ranges[0].ends + visit <= _last
                        ? ProQuiet(label: PracticeCopy.addEvening, onTap: onAddEvening)
                        : const SizedBox.shrink())
                  : ProQuiet(label: PracticeCopy.remove, color: AdColors.errorText, onTap: onRemoveEvening),
            ),
        ],
      ),
    );
  }
}

/// A time, a quarter hour at a time: − and + either side of it. A screen reader can turn it up and down.
class _TimeStepper extends StatelessWidget {
  const _TimeStepper({
    required this.label,
    required this.spoken,
    required this.minutes,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final String label;
  final String spoken;
  final int minutes;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final down = minutes - 15 >= min ? () => onChanged(minutes - 15) : null;
    final up = minutes + 15 <= max ? () => onChanged(minutes + 15) : null;
    return Semantics(
      label: spoken,
      value: clock12(minutes),
      increasedValue: up == null ? null : clock12(minutes + 15),
      decreasedValue: down == null ? null : clock12(minutes - 15),
      onIncrease: up,
      onDecrease: down,
      excludeSemantics: true,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            SizedBox(width: 52, child: Text(label, style: ProType.label)),
            _Round(glyph: AdGlyph.plus, minus: true, onTap: down),
            Expanded(
              child: Center(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Text(clock12(minutes), style: ProType.tileTitle.copyWith(fontSize: 18)),
                ),
              ),
            ),
            _Round(glyph: AdGlyph.plus, onTap: up),
          ],
        ),
      ),
    );
  }
}

/// A round − or + button, 44 px, quiet when it can't go further.
class _Round extends StatelessWidget {
  const _Round({required this.glyph, required this.onTap, this.minus = false});
  final AdGlyph glyph;
  final VoidCallback? onTap;
  final bool minus;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final colour = on ? AdColors.proIndigo : AdColors.fieldBorder;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: on ? AdColors.proWash : AdColors.lockedFill),
            child: minus
                ? Container(
                    width: 14,
                    height: 2.4,
                    decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(2)),
                  )
                : AdIcon(glyph, size: 18, color: colour, weight: 2.4),
          ),
        ),
      ),
    );
  }
}

/// On the verified doctor's home: their practice in one line, or what's missing; opens PR9.
class YourPracticeTile extends ConsumerStatefulWidget {
  const YourPracticeTile({super.key, required this.onOpen});

  /// Opens PR9; returns when it closes, so the tile shows what changed.
  final Future<void> Function() onOpen;

  @override
  ConsumerState<YourPracticeTile> createState() => _YourPracticeTileState();
}

class _YourPracticeTileState extends ConsumerState<YourPracticeTile> {
  MyPractice? _mine;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final m = await ref.read(practiceServiceProvider).mine();
      if (mounted) setState(() => _mine = m);
    } catch (_) {
      // the tile simply waits; the practice screen itself says when it can't load
    }
  }

  Future<void> _open() async {
    await widget.onOpen();
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final m = _mine;
    if (m == null) return const SizedBox.shrink();
    final ready = m.ready;
    final line = m.practice == null
        ? PracticeCopy.notReady
        : m.hours.isEmpty
        ? '${PracticeCopy.summary(m)}. ${PracticeCopy.noHours}'
        : '${PracticeCopy.summary(m)}. ${PracticeCopy.bookingNext}';
    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                PracticeCopy.tile,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
              ),
            ),
            const SizedBox(height: 8),
            Text(line, style: ProType.body.copyWith(color: AdColors.ink)),
            ProQuiet(label: ready || m.practice != null ? PracticeCopy.change : PracticeCopy.setUp, onTap: _open),
          ],
        ),
      ),
    );
  }
}

/// A card on the practice: the clinic's location, or its desk code (big, to read off and print).
class _ClinicCard extends StatelessWidget {
  const _ClinicCard({required this.title, required this.line, this.big, this.note, this.action, this.onAction});
  final String title;
  final String line;
  final String? big;
  final String? note;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(16, 14, 16, action == null ? 14 : 4),
    decoration: const BoxDecoration(
      color: AdColors.white,
      borderRadius: BorderRadius.all(Radius.circular(22)),
      boxShadow: AdShadow.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
            style: KpType.sectionLabel.copyWith(color: AdColors.proIndigo),
          ),
        ),
        if (big != null) ...[
          const SizedBox(height: 6),
          Semantics(
            label: big!.split('').join(' '),
            excludeSemantics: true,
            child: Text(big!, style: KpType.ticketTime.copyWith(letterSpacing: 4)),
          ),
        ],
        const SizedBox(height: 6),
        Text(line, style: ProType.body.copyWith(color: AdColors.ink)),
        if (note != null) ...[
          const SizedBox(height: 6),
          Semantics(liveRegion: true, child: Text(note!, style: ProType.bad)),
        ],
        if (action != null) ProQuiet(label: action!, onTap: onAction),
      ],
    ),
  );
}
