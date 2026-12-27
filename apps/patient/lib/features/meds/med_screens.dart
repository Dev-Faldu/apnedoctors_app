import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart' show BookCopy, bookClockProvider, istDay;
import '../book/book_kit.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../pad/plan_screens.dart' show textSharerProvider;
import '../pad/rx.dart' show RxItem, amountWord, unitWord, units;
import '../pad/rx_paper.dart' show RxCopy;
import 'meds.dart';

// ---------------------------------------------------------------------------------------------------------------------
// MD5 · one medicine

/// MD5: one medicine. How the doctor wrote it, the course as beads, the doctor's word on a missed one, the strip, and
/// how it's going in your own words.
class MedicineScreen extends ConsumerStatefulWidget {
  const MedicineScreen({
    super.key,
    required this.medKey,
    required this.onBack,
    required this.onBookDoctor,
    this.personId,
  });
  final String medKey;
  final String? personId;
  final VoidCallback onBack;

  /// A fresh prescription from the same doctor (MD-08).
  final ValueChanged<String> onBookDoctor;

  @override
  ConsumerState<MedicineScreen> createState() => _MedicineScreenState();
}

class _MedicineScreenState extends ConsumerState<MedicineScreen> {
  MedsView? _view;
  bool _failed = false;
  bool _busy = false;
  bool _counting = false;
  int _count = 10;
  String? _good;
  String? _bad;
  final _words = TextEditingController();
  final _wordsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _words.dispose();
    _wordsFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final v = await ref.read(medsServiceProvider).view(personId: widget.personId);
      if (mounted) setState(() => _view = v);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _do(Future<String?> Function() f, String good) async {
    setState(() {
      _busy = true;
      _bad = null;
    });
    final word = await f();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (word == null) {
        HapticFeedback.selectionClick();
        _good = good;
      } else {
        _bad = MedCopy.refused(word);
      }
    });
    if (word == null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final m = v?.medicine(widget.medKey);
    final now = ref.read(bookClockProvider)();
    final today = istDay(now);
    return CarePage(
      label: MedCopy.label,
      onBack: widget.onBack,
      overlay: _counting && m != null
          ? CareSheet(
              title: MedCopy.setCount.toLowerCase(),
              onClose: () => setState(() => _counting = false),
              children: [
                const SizedBox(height: 14),
                _Stepper(
                  label: MedCopy.strip,
                  value: '$_count ${unitWord(m.item.unit, _count)}',
                  onMinus: _count <= 0 ? null : () => setState(() => _count--),
                  onPlus: _count >= 999 ? null : () => setState(() => _count++),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: RxCopy.done,
                  onPressed: _busy
                      ? null
                      : () async {
                          setState(() => _counting = false);
                          await _do(() => ref.read(medsServiceProvider).setStock(m.key, _count), MedCopy.left(_count));
                        },
                ),
              ],
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: MedCopy.couldNotLoad, onRetry: _load)
          else if (v == null)
            const CareSkeleton(cards: 3)
          else if (m == null)
            Text(MedCopy.couldNotLoad, style: KpType.why)
          else ...[
            CareHeadline('${m.item.name.split(' ').first.toLowerCase()}.', time: time, mood: GsMood.happy),
            const SizedBox(height: 4),
            Text(m.item.name, style: KpType.tileTitle),
            if (m.item.purpose != null) Text(m.item.purpose!, style: KpType.help),
            const SizedBox(height: 16),
            CareCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CareLabel(MedCopy.howWrote(m).toUpperCase()),
                  const SizedBox(height: 8),
                  Text(m.item.howToRead, style: KpType.why.copyWith(color: AdColors.ink)),
                  const SizedBox(height: 10),
                  Text(
                    MedCopy.notationLine(m.item, amount: m.amountOn(today)),
                    style: KpType.tileTitle.copyWith(color: AdColors.vermilion),
                  ),
                ],
              ),
            ),
            if (!m.needed) ...[const SizedBox(height: 14), _CourseBeads(view: v, medicine: m, today: today)],
            const SizedBox(height: 14),
            CareCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(MedCopy.missedOne, style: KpType.tileTitle),
                  const SizedBox(height: 4),
                  Text(
                    m.item.missedNote == null ? MedCopy.noNote(m.by) : '“${m.item.missedNote}” · ${m.by}',
                    style: KpType.why,
                  ),
                ],
              ),
            ),
            if (countable(m.item.unit)) ...[
              const SizedBox(height: 14),
              CareCard(
                label: '${MedCopy.strip}. ${_stockLine(m, today)}',
                onTap: () => setState(() {
                  _count = m.stock?.left.toInt() ?? 10;
                  _counting = true;
                }),
                child: Row(
                  children: [
                    const AdIcon(AdGlyph.pill, size: 24, color: AdColors.vermilion),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.stock == null ? MedCopy.setCount : '${MedCopy.strip}: ${MedCopy.left(m.stock!.left)}',
                            style: KpType.tileTitle,
                          ),
                          Text(_stockLine(m, today), style: KpType.help),
                        ],
                      ),
                    ),
                    const CareChevron(),
                  ],
                ),
              ),
              if (stockState(m, today) == StockState.ended && m.doctorId != null)
                CareQuiet(label: 'Book ${m.doctor}', onTap: () => widget.onBookDoctor(m.doctorId!)),
            ],
            const SizedBox(height: 22),
            const CareLabel('HOW IT’S GOING'),
            const SizedBox(height: 8),
            Text(MedCopy.howGoingLine(m.by), style: KpType.why),
            const SizedBox(height: 10),
            for (final n in v.notes.where((n) => n.key == m.key).take(3)) ...[
              CareCard(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('“${n.text}”', style: KpType.why.copyWith(color: AdColors.ink)),
                    Text(BookCopy.date(n.at), style: KpType.help),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            CareField(
              label: MedCopy.yourWords,
              controller: _words,
              focusNode: _wordsFocus,
              max: 300,
              lines: 3,
              last: true,
            ),
            CareQuiet(
              label: MedCopy.send,
              onTap: _busy
                  ? null
                  : () async {
                      final t = _words.text.trim();
                      if (t.length < 2) return;
                      await _do(() => ref.read(medsServiceProvider).note(m.key, t), MedCopy.sent);
                      if (_bad == null) _words.clear();
                    },
            ),
            if (_good != null) CareGood(_good!),
            if (_bad != null) Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
            if (!m.fromDoctor && (m.endDay == null || !m.endDay!.isBefore(today))) ...[
              const SizedBox(height: 12),
              CareQuiet(
                label: MedCopy.stop,
                color: AdColors.muted,
                onTap: _busy ? null : () => _do(() => ref.read(medsServiceProvider).stop(m.key), MedCopy.stopped),
              ),
            ],
            const SizedBox(height: 10),
            Text(MedCopy.doseRule, style: KpType.help),
          ],
        ],
      ),
    );
  }

  static String _stockLine(Medicine m, DateTime today) {
    final days = daysLeft(m, today);
    return switch (stockState(m, today)) {
      StockState.unknown => 'We count down from it each time you tap Taken.',
      StockState.exact => MedCopy.exact,
      StockState.ended => MedCopy.fresh(m.by),
      StockState.low => '${MedCopy.low} ${MedCopy.reorderSoon}',
      StockState.enough => days == null ? '' : MedCopy.enoughTill(today.add(Duration(days: days))),
    };
  }
}

/// The course as beads: each day's moments taken (filled), skipped (a line), still open (a ring), today (bigger),
/// days to come (faint). Up to the last 14 days.
class _CourseBeads extends StatelessWidget {
  const _CourseBeads({required this.view, required this.medicine, required this.today});
  final MedsView view;
  final Medicine medicine;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final m = medicine;
    final d = view.dayOrDefault;
    final last = m.endDay ?? today;
    final first = last.difference(m.startDay).inDays > 13 ? last.subtract(const Duration(days: 13)) : m.startDay;
    final days = [for (var x = first; !x.isAfter(last); x = x.add(const Duration(days: 1))) x];
    final c = m.course(today);
    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(MedCopy.dayOf(c), style: KpType.tileTitle),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 10,
            children: [
              for (final day in days)
                () {
                  final due = [
                    for (final s in m.slots)
                      if (m.dueAt(day, s, d)) s,
                  ];
                  final ds = [for (final s in due) view.dose(m.key, day, s)];
                  final future = day.isAfter(today);
                  final taken = ds.isNotEmpty && ds.every((x) => x?.status == DoseStatus.taken);
                  final skipped = ds.any((x) => x?.status == DoseStatus.skipped);
                  final word = future
                      ? 'to come'
                      : (taken ? 'taken' : (skipped ? 'one skipped' : (ds.isEmpty ? 'nothing due' : 'open')));
                  return Semantics(
                    label: '${BookCopy.date(day)}: $word',
                    child: Column(
                      children: [
                        Container(
                          width: day == today ? 26 : 20,
                          height: day == today ? 26 : 20,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: taken ? AdColors.vermilion : AdColors.white,
                            border: Border.all(
                              color: future ? AdColors.line : (skipped ? AdColors.ink : AdColors.vermilion),
                              width: day == today ? 3 : 2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        ExcludeSemantics(
                          child: MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.2,
                            child: Text(
                              day == today ? 'Today' : _weekday(day),
                              style: KpType.label.copyWith(color: future ? AdColors.muted : AdColors.ink),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }(),
            ],
          ),
        ],
      ),
    );
  }

  static String _weekday(DateTime d) => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1];
}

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
          child: Text(value, textAlign: TextAlign.center, style: KpType.tileTitle),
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
      decoration: BoxDecoration(color: onTap == null ? AdColors.lockedFill : AdColors.cream, shape: BoxShape.circle),
      child: Text(glyph, style: KpType.tileTitle.copyWith(color: onTap == null ? AdColors.muted : AdColors.vermilion)),
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// MD17 · your day

/// MD17: tell us your day, once. Five times, a quarter hour at a time, each after the one before.
class MedDayScreen extends ConsumerStatefulWidget {
  const MedDayScreen({super.key, required this.onBack, required this.onSaved, this.personId, this.day, this.first});
  final VoidCallback onBack;
  final VoidCallback onSaved;
  final String? personId;
  final MedDay? day;

  /// Ba's first name, when it's her day.
  final String? first;

  @override
  ConsumerState<MedDayScreen> createState() => _MedDayScreenState();
}

class _MedDayScreenState extends ConsumerState<MedDayScreen> {
  late MedDay _day = widget.day ?? MedDay.defaults;
  bool _busy = false;
  String? _bad;

  Future<void> _save() async {
    if (!_day.valid) {
      setState(() => _bad = MedCopy.dayOrder);
      return;
    }
    setState(() {
      _busy = true;
      _bad = null;
    });
    final word = await ref.read(medsServiceProvider).saveDay(widget.personId, _day);
    if (!mounted) return;
    setState(() => _busy = false);
    if (word == null) {
      HapticFeedback.mediumImpact();
      widget.onSaved();
    } else {
      setState(() => _bad = word == 'field_invalid' ? MedCopy.dayOrder : MedCopy.notSaved);
    }
  }

  @override
  Widget build(BuildContext context) => CarePage(
    label: MedCopy.dayLabel,
    onBack: widget.onBack,
    dock: PrimaryButton(label: MedCopy.saveDay, onPressed: _busy ? null : _save, loading: _busy, busyLabel: 'Saving'),
    body: (context, time) => CareScroll(
      top: [
        CareHeadline(MedCopy.dayTitle(widget.first), time: time, mood: GsMood.listening),
        const SizedBox(height: 10),
        Text(MedCopy.dayLede, style: KpType.why),
        const SizedBox(height: 18),
        for (final (i, part) in MedCopy.dayParts.indexed) ...[
          CareCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AdIcon(
                      i == 0 ? AdGlyph.sun : (i == 4 ? AdGlyph.moon : AdGlyph.clock),
                      size: 22,
                      color: i == 4 ? AdColors.indigo : AdColors.vermilion,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(part, style: KpType.tileTitle)),
                  ],
                ),
                const SizedBox(height: 6),
                _Stepper(
                  label: part,
                  value: MedCopy.time(_day.all[i]),
                  onMinus: _day.all[i] - 15 < 0
                      ? null
                      : () => setState(() => _day = _day.withValue(i, _day.all[i] - 15)),
                  onPlus: _day.all[i] + 15 > 1439
                      ? null
                      : () => setState(() => _day = _day.withValue(i, _day.all[i] + 15)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (!_day.valid || _bad != null)
          Semantics(liveRegion: true, child: Text(_bad ?? MedCopy.dayOrder, style: KpType.helpBad)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// MD9 · a medicine you take, in your doctor's words

/// "Type it: your doctor's words". The name as on the strip; how much, when, food, how long, exactly as the doctor told
/// you; who told you. Nothing is suggested or filled in.
class AddMedScreen extends ConsumerStatefulWidget {
  const AddMedScreen({super.key, required this.onBack, required this.onAdded, this.personId});
  final VoidCallback onBack;
  final VoidCallback onAdded;
  final String? personId;

  @override
  ConsumerState<AddMedScreen> createState() => _AddMedScreenState();
}

class _AddMedScreenState extends ConsumerState<AddMedScreen> {
  final _name = TextEditingController();
  final _onlyIf = TextEditingController();
  final _purpose = TextEditingController();
  final _by = TextEditingController();
  final _f = [FocusNode(), FocusNode(), FocusNode(), FocusNode()];
  num _amount = 1;
  String _unit = 'tablet';
  bool _needed = false;
  bool _morning = false, _afternoon = false, _night = false;
  String _food = 'any';
  int? _days;
  bool _busy = false;
  String? _bad;

  @override
  void dispose() {
    for (final c in [_name, _onlyIf, _purpose, _by]) {
      c.dispose();
    }
    for (final f in _f) {
      f.dispose();
    }
    super.dispose();
  }

  RxItem get _item => RxItem(
    name: _name.text.trim(),
    amount: _amount,
    unit: _unit,
    schedule: _needed ? 'needed' : 'fixed',
    morning: _morning,
    afternoon: _afternoon,
    night: _night,
    whenNeeded: _onlyIf.text.trim().isEmpty ? null : _onlyIf.text.trim(),
    food: _food,
    days: _days,
    purpose: _purpose.text.trim().isEmpty ? null : _purpose.text.trim(),
  );

  Future<void> _add() async {
    final it = _item;
    String? why;
    if (it.name.length < 2) {
      why = RxCopy.field('name');
    } else if (_needed && (it.whenNeeded?.length ?? 0) < 2) {
      why = RxCopy.field('when_needed');
    } else if (!_needed && !(_morning || _afternoon || _night)) {
      why = RxCopy.field('times');
    }
    if (why != null) {
      setState(() => _bad = why);
      return;
    }
    setState(() {
      _busy = true;
      _bad = null;
    });
    final word = await ref
        .read(medsServiceProvider)
        .addOwn(widget.personId, it, toldBy: _by.text.trim().isEmpty ? null : _by.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    if (word == null) {
      HapticFeedback.mediumImpact();
      widget.onAdded();
    } else {
      setState(() => _bad = word == 'field_invalid' ? MedCopy.notSaved : MedCopy.refused(word));
    }
  }

  double get _step => _unit == 'ml' ? 2.5 : .5;

  @override
  Widget build(BuildContext context) {
    final it = _item;
    return CarePage(
      label: MedCopy.addLabel,
      onBack: widget.onBack,
      dock: PrimaryButton(label: MedCopy.add, onPressed: _busy ? null : _add, loading: _busy, busyLabel: 'Saving'),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(MedCopy.addTitle, time: time, mood: GsMood.listening),
          const SizedBox(height: 10),
          Text(MedCopy.addLede, style: KpType.why),
          const SizedBox(height: 18),
          CareField(
            label: MedCopy.name,
            controller: _name,
            focusNode: _f[0],
            max: 80,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          const CareLabel('HOW MUCH'),
          const SizedBox(height: 8),
          _Stepper(
            label: 'How much',
            value: '${amountWord(_amount)} ${unitWord(_unit, _amount)}',
            onMinus: _amount - _step < _step - .001 ? null : () => setState(() => _amount -= _step),
            onPlus: _amount + _step > (_unit == 'ml' ? 50 : 10) + .001 ? null : () => setState(() => _amount += _step),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final u in units)
                CareChip(
                  label: RxCopy.unit(u),
                  on: _unit == u,
                  onTap: () => setState(() {
                    _unit = u;
                    _amount = u == 'ml' ? (_amount < 2.5 ? 5 : _amount) : (_amount > 10 ? 1 : _amount);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const CareLabel('WHEN'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CareChip(
                label: RxCopy.morning,
                on: !_needed && _morning,
                onTap: () => setState(() {
                  _needed = false;
                  _morning = !_morning;
                }),
              ),
              CareChip(
                label: RxCopy.afternoon,
                on: !_needed && _afternoon,
                onTap: () => setState(() {
                  _needed = false;
                  _afternoon = !_afternoon;
                }),
              ),
              CareChip(
                label: RxCopy.night,
                on: !_needed && _night,
                onTap: () => setState(() {
                  _needed = false;
                  _night = !_night;
                }),
              ),
              CareChip(label: RxCopy.whenNeeded, on: _needed, onTap: () => setState(() => _needed = !_needed)),
            ],
          ),
          if (_needed) ...[
            const SizedBox(height: 10),
            CareField(
              label: RxCopy.onlyIf,
              hint: 'As your doctor said it.',
              controller: _onlyIf,
              focusNode: _f[1],
              max: 80,
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 18),
          const CareLabel('FOOD'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (k, l) in const [('after', RxCopy.after), ('before', RxCopy.before), ('any', RxCopy.any)])
                CareChip(label: l, on: _food == k, onTap: () => setState(() => _food = k)),
            ],
          ),
          const SizedBox(height: 18),
          const CareLabel('FOR HOW LONG'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in const [3, 5, 7, 14, 30])
                CareChip(label: RxCopy.days(d), on: _days == d, onTap: () => setState(() => _days = d)),
              CareChip(label: RxCopy.untilStop, on: _days == null, onTap: () => setState(() => _days = null)),
            ],
          ),
          const SizedBox(height: 18),
          CareField(
            label: RxCopy.purpose,
            hint: 'Their words, like “for blood pressure”.',
            controller: _purpose,
            focusNode: _f[2],
            max: 60,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          CareField(
            label: MedCopy.toldByLabel,
            hint: MedCopy.toldByHint,
            controller: _by,
            focusNode: _f[3],
            max: 60,
            last: true,
          ),
          const SizedBox(height: 18),
          if (it.name.length >= 2)
            CareCard(
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CareLabel('HOW IT WILL READ'),
                    const SizedBox(height: 6),
                    Text(it.name, style: KpType.tileTitle),
                    Text(it.howToRead, style: KpType.why.copyWith(color: AdColors.ink)),
                  ],
                ),
              ),
            ),
          if (_bad != null) ...[
            const SizedBox(height: 10),
            Semantics(liveRegion: true, child: Text(_bad!, style: KpType.helpBad)),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// MD15 · two weeks

/// MD15: the last 14 days as they were, for your doctors. Moments × days, your notes; nothing added or explained.
class MedReportScreen extends ConsumerStatefulWidget {
  const MedReportScreen({super.key, required this.onBack, this.personId});
  final VoidCallback onBack;
  final String? personId;

  @override
  ConsumerState<MedReportScreen> createState() => _MedReportScreenState();
}

class _MedReportScreenState extends ConsumerState<MedReportScreen> {
  MedsView? _view;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final v = await ref.read(medsServiceProvider).view(personId: widget.personId);
      if (mounted) setState(() => _view = v);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _text(MedsView v, DateTime now) {
    final (due, taken, skipped) = tally(v, now);
    return [
      'Medicines, the last 2 weeks${v.person == null ? '' : ' (${v.person!.name})'}',
      MedCopy.reportLine(taken, due),
      MedCopy.skippedLine(skipped),
      for (final m in v.medicines) '· ${m.item.name}: ${m.item.howToRead}',
      for (final n in v.notes) '“${n.text}” (${BookCopy.date(n.at)})',
      'Sent with ApneDoctors',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final v = _view;
    final now = ref.read(bookClockProvider)();
    return CarePage(
      label: MedCopy.reportLabel,
      onBack: widget.onBack,
      dock: v == null
          ? null
          : PrimaryButton(
              label: MedCopy.shareIt,
              tone: ButtonTone.outline,
              onPressed: () => ref.read(textSharerProvider)(_text(v, now)),
            ),
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: MedCopy.couldNotLoad, onRetry: _load)
          else if (v == null)
            const CareSkeleton(cards: 2)
          else ...[
            CareHeadline(MedCopy.reportTitle, time: time, mood: GsMood.happy),
            const SizedBox(height: 10),
            () {
              final (due, taken, skipped) = tally(v, now);
              return Text('${MedCopy.reportLine(taken, due)} ${MedCopy.skippedLine(skipped)}', style: KpType.why);
            }(),
            const SizedBox(height: 16),
            _Grid(rows: twoWeeks(v, now), today: istDay(now)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final (c, l) in const [
                  (GridCell.taken, 'Taken'),
                  (GridCell.late, 'Late'),
                  (GridCell.skipped, 'Skipped'),
                  (GridCell.open, 'Not marked'),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Cell(cell: c, size: 14),
                      const SizedBox(width: 6),
                      Text(l, style: KpType.help),
                    ],
                  ),
              ],
            ),
            if (v.notes.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(MedCopy.yourNotes),
              const SizedBox(height: 10),
              for (final n in v.notes) ...[
                CareCard(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('“${n.text}”', style: KpType.why.copyWith(color: AdColors.ink)),
                      Text('${v.medicine(n.key)?.item.name ?? ''} · ${BookCopy.date(n.at)}', style: KpType.help),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
            const SizedBox(height: 14),
            Text(MedCopy.sees, style: KpType.help),
          ],
        ],
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.rows, required this.today});
  final List<(DateTime, Map<Slot, GridCell>)> rows;
  final DateTime today;

  @override
  Widget build(BuildContext context) => CareCard(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
    child: LayoutBuilder(
      builder: (context, c) {
        final cell = (c.maxWidth / 14).clamp(12.0, 22.0);
        return Column(
          children: [
            for (final s in Slot.fixed) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.6,
                  child: Text(MedCopy.meal(s), style: KpType.label),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    for (final (day, cells) in rows)
                      Semantics(
                        label: '${MedCopy.meal(s)}, ${BookCopy.date(day)}: ${cells[s]!.name}',
                        child: SizedBox(
                          width: cell,
                          child: Center(
                            child: _Cell(cell: cells[s]!, size: cell - 4, today: day == today),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _Cell extends StatelessWidget {
  const _Cell({required this.cell, required this.size, this.today = false});
  final GridCell cell;
  final double size;
  final bool today;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: switch (cell) {
        GridCell.taken => AdColors.vermilion,
        GridCell.late => AdColors.haldi,
        GridCell.skipped => AdColors.ink,
        GridCell.open || GridCell.none => AdColors.white,
      },
      border: Border.all(
        color: switch (cell) {
          GridCell.none => AdColors.lockedFill,
          GridCell.open => AdColors.muted,
          _ => AdColors.whiteClear,
        },
        width: today ? 2.4 : 1.4,
      ),
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// MD16 · course done

/// MD16: the last dose of a course was marked. How it went, honestly; it moves to history; the doctor sees it finished.
class CourseDoneScreen extends StatelessWidget {
  const CourseDoneScreen({super.key, required this.medicine, required this.tally, required this.onDone});
  final Medicine medicine;
  final (int, int, int) tally;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final m = medicine;
    final days = m.endDay == null ? 0 : m.endDay!.difference(m.startDay).inDays + 1;
    return CarePage(
      label: MedCopy.label,
      onBack: onDone,
      dock: PrimaryButton(label: MedCopy.lovely, onPressed: onDone),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(MedCopy.doneTitle(m), time: time, mood: GsMood.happy),
          const SizedBox(height: 12),
          Text(MedCopy.doneCount(tally, days), style: KpType.tileTitle),
          const SizedBox(height: 4),
          Text(MedCopy.doneHow(tally), style: KpType.why),
          const SizedBox(height: 18),
          CareCard(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < tally.$1; i++)
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < tally.$2 ? AdColors.vermilion : AdColors.white,
                      border: Border.all(color: AdColors.vermilion, width: 2),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(MedCopy.doneMoves(m.fromDoctor ? m.doctor : null), style: KpType.help),
        ],
      ),
    );
  }
}
