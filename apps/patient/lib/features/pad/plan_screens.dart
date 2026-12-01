import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/living_a.dart';
import '../../shared/widgets/primary_button.dart';
import '../book/book.dart' show BookCopy, Visit, bookClockProvider, istDay;
import '../book/book_kit.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../parent/parent.dart' show openerProvider;
import 'rx.dart';
import 'rx_paper.dart';

/// Hands text to the phone's own share sheet. True when it was offered. Tests swap it.
final textSharerProvider = Provider<Future<bool> Function(String text)>(
  (ref) => (text) async {
    try {
      await SharePlus.instance.share(ShareParams(text: text));
      return true;
    } catch (_) {
      return false;
    }
  },
);

/// The signed prescription as plain text, for Share: only what the doctor wrote, in the same words as the paper.
String planText(Prescription rx) {
  final d = rx.doctor, p = rx.patient;
  return [
    'Prescription from ${d.fullName}${d.speciality == null ? '' : ', ${d.speciality}'}',
    if (d.council != null && d.registrationNumber != null) '${d.council}, registration ${d.registrationNumber}',
    if (rx.place.name.isNotEmpty)
      [rx.place.name, rx.place.address, rx.place.city].where((s) => s.isNotEmpty).join(', '),
    '',
    'For ${p.name}${p.age == null ? '' : ', ${p.age}'}${p.day == null ? '' : ' · ${BookCopy.date(p.day!)}'}'
        '${p.token == null ? '' : ' · token ${p.token}'}',
    if (p.allergies.isNotEmpty) 'Allergy: ${p.allergies.join(', ')}',
    if (rx.items.isNotEmpty) ...[
      '',
      'Medicines',
      for (final (n, i) in rx.items.indexed)
        '${n + 1}. ${i.name}${i.purpose == null ? '' : ' (${i.purpose})'}: ${i.howToRead}',
    ],
    if (rx.tests.isNotEmpty) ...['', 'Tests', for (final t in rx.tests) '· $t'],
    if (rx.advice.isNotEmpty) ...['', 'Advice', for (final a in rx.advice) '· $a'],
    if (rx.reviewDays != null) ...['', RxCopy.seeAgainIn(rx.reviewDays!)],
    if (rx.comeBackIf.isNotEmpty) ...['', 'Come back straight away if', for (final c in rx.comeBackIf) '· $c'],
    if (rx.note != null && rx.note!.isNotEmpty) ...['', rx.note!],
    if (rx.signedAt != null) ...['', 'Signed ${BookCopy.date(rx.signedAt!)}, ${BookCopy.time(rx.signedAt!)}'],
    '',
    'Sent with ApneDoctors',
  ].join('\n');
}

// ---------------------------------------------------------------------------------------------------------------------
// V5 · sharing for today

/// V5: after checking in. What, why, how long; nothing pre-ticked. Saying no changes nothing.
class ShareAskCard extends StatelessWidget {
  const ShareAskCard({super.key, required this.doctor, required this.busy, required this.onAnswer});
  final String doctor;
  final bool busy;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) => CareCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(RxCopy.shareTitle(doctor), style: KpType.cardTitle)),
        const SizedBox(height: 14),
        const CareFact(glyph: AdGlyph.doc, title: RxCopy.shareWhat, sub: RxCopy.shareWhatLine),
        const CareFact(glyph: AdGlyph.stethoscope, title: RxCopy.shareWhy, sub: RxCopy.shareWhyLine),
        const CareFact(glyph: AdGlyph.clock, title: RxCopy.shareHow, sub: RxCopy.shareHowLine, last: true),
        const SizedBox(height: 14),
        Text(RxCopy.shareNo, style: KpType.help),
        const SizedBox(height: 14),
        PrimaryButton(label: RxCopy.shareYes, onPressed: busy ? null : () => onAnswer(true)),
        const SizedBox(height: 10),
        PrimaryButton(
          label: RxCopy.shareNotNow,
          onPressed: busy ? null : () => onAnswer(false),
          tone: ButtonTone.outline,
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// V11 · in the room, V12 · the plan arriving

/// V11: the room, as an ink object on the page: the a with its eyes closed, how long you've been in, and your words
/// to show the doctor. Nothing is recorded.
class InRoomCard extends StatelessWidget {
  const InRoomCard({super.key, required this.minutes, required this.onWords});
  final int minutes;

  /// Null when they didn't write anything when booking.
  final VoidCallback? onWords;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
    decoration: const BoxDecoration(
      color: AdColors.ink,
      borderRadius: BorderRadius.all(Radius.circular(24)),
      boxShadow: AdShadow.deep,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AdColors.paper, shape: BoxShape.circle),
              child: const LivingA(mood: AMood.asleep, size: 36),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  'In the room · ${RxCopy.minutes(minutes)}',
                  style: KpType.tileTitle.copyWith(color: AdColors.white),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(RxCopy.quiet, style: KpType.why.copyWith(color: AdColors.paperDim)),
        if (onWords != null) CareQuiet(label: RxCopy.showWords, onTap: onWords, color: AdColors.haldi),
        if (onWords == null) const SizedBox(height: 10),
      ],
    ),
  );
}

/// Your words, big, for the doctor to read (V11).
class WordsOverlay extends StatelessWidget {
  const WordsOverlay({super.key, required this.words, required this.onClose});
  final String words;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: ColoredBox(
      color: AdColors.white,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AdSpace.side, 40, AdSpace.side, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text(RxCopy.yourWords, style: KpType.h1())),
              const SizedBox(height: 20),
              Expanded(
                child: SingleChildScrollView(
                  child: Text('“$words”', style: KpType.why.copyWith(fontSize: 32, height: 1.3, color: AdColors.ink)),
                ),
              ),
              PrimaryButton(label: 'Done', onPressed: onClose, tone: ButtonTone.outline),
            ],
          ),
        ),
      ),
    ),
  );
}

/// V12: the plan as the doctor writes it. Each line appears the moment it's added; only the doctor adds.
class PlanArriving extends StatelessWidget {
  const PlanArriving({super.key, required this.rx, required this.doctor, this.onSee});
  final Prescription? rx;
  final String doctor;

  /// Signed: open it.
  final VoidCallback? onSee;

  @override
  Widget build(BuildContext context) {
    final r = rx;
    return CareCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CareLabel(RxCopy.arriving(doctor)),
          const SizedBox(height: 10),
          if (r == null || !r.hasSomething)
            Text(r == null ? RxCopy.writingLine(doctor) : RxCopy.nothingYet, style: KpType.why)
          else ...[
            for (final (n, i) in r.items.indexed)
              Arrive(
                key: ValueKey('m${i.id ?? i.name}'),
                child: _Line(n: '${n + 1}', title: i.name, sub: i.howToRead),
              ),
            for (final t in r.tests)
              Arrive(
                key: ValueKey('t$t'),
                child: _Line(n: '+', title: t, sub: 'Test'),
              ),
            for (final a in r.advice)
              Arrive(
                key: ValueKey('a$a'),
                child: _Line(n: '·', title: a),
              ),
            if (r.reviewDays != null)
              Arrive(
                key: ValueKey('r${r.reviewDays}'),
                child: _Line(n: '↺', title: RxCopy.seeAgainIn(r.reviewDays!)),
              ),
          ],
          const SizedBox(height: 8),
          Text(RxCopy.onlyDoctor(doctor), style: KpType.help),
          if (onSee != null) ...[const SizedBox(height: 14), PrimaryButton(label: RxCopy.seePlan, onPressed: onSee)],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.n, required this.title, this.sub});
  final String n;
  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 28,
          child: DecoratedBox(
            decoration: const BoxDecoration(color: AdColors.cream, shape: BoxShape.circle),
            child: Center(
              child: MediaQuery.withNoTextScaling(child: Text(n, style: KpType.pill)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: KpType.tileTitle),
              if (sub != null) Text(sub!, style: KpType.why),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Fades and rises in the first time it's built (a line arriving); still with reduced motion.
class Arrive extends StatefulWidget {
  const Arrive({super.key, required this.child});
  final Widget child;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final t = Curves.easeOutCubic.transform(_c.value);
      return Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
      );
    },
    child: widget.child,
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// V13, V14, V20 · your plan

/// V13 (here's your plan), V14 (your medicines across the day) and V20 (all done: the next few days, did you feel
/// heard). Everything in it is the doctor's: the app phrases their own fields and adds nothing.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({
    super.key,
    required this.visit,
    required this.firstName,
    required this.onBack,
    required this.onChemist,
    required this.onFollowUp,
    this.onMedicines,
  });
  final Visit visit;
  final String firstName;
  final VoidCallback onBack;
  final ValueChanged<Prescription> onChemist;

  /// Book the follow-up with the same doctor, from around this day.
  final ValueChanged<DateTime> onFollowUp;

  /// The medicines, placed in your day (V14 → medicines.md).
  final VoidCallback? onMedicines;

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  Prescription? _rx;
  bool _loaded = false;
  bool _failed = false;
  String? _heard;
  String? _note;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final rx = await ref.read(planServiceProvider).plan(widget.visit.id);
      if (mounted) {
        setState(() {
          _rx = rx;
          _loaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _share(Prescription rx) async {
    final ok = await ref.read(textSharerProvider)(planText(rx));
    if (!ok && mounted) setState(() => _note = RxCopy.shareFailed);
  }

  Future<void> _sayHeard(String h) async {
    HapticFeedback.selectionClick();
    setState(() => _heard = h);
    await ref.read(planServiceProvider).heard(widget.visit.id, h);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.visit;
    final rx = _rx;
    final first = v.forSelf ? widget.firstName : v.visitorName.split(' ').first;
    final signed = rx != null && rx.signed;
    final doctor = rx?.doctor.fullName ?? v.doctor.fullName;
    final now = ref.read(bookClockProvider)();
    final review = signed && rx.reviewDays != null ? istDay(rx.signedAt!).add(Duration(days: rx.reviewDays!)) : null;
    return CarePage(
      label: RxCopy.planLabel,
      onBack: widget.onBack,
      dock: signed
          ? PrimaryButton(
              label: rx.items.isEmpty ? RxCopy.share : RxCopy.showChemist,
              onPressed: () => rx.items.isEmpty ? _share(rx) : widget.onChemist(rx),
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          if (_failed)
            CareRetry(text: RxCopy.planCouldNotLoad, onRetry: _load)
          else if (!_loaded)
            const CareSkeleton(cards: 3)
          else if (!signed) ...[
            CareHeadline(RxCopy.writing, time: time, mood: GsMood.listening),
            const SizedBox(height: 12),
            Text(RxCopy.notSignedYet, style: KpType.why),
          ] else ...[
            CareHeadline(RxCopy.planTitle(first), time: time),
            const SizedBox(height: 16),
            _Hero(rx: rx),
            const SizedBox(height: 14),
            _Tiles(rx: rx, review: review),
            if (rx.items.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(RxCopy.yourMedicines),
              const SizedBox(height: 10),
              DayArc(items: rx.items, now: now),
              const SizedBox(height: 12),
              for (final i in rx.items) ...[MedicineCard(item: i), const SizedBox(height: 10)],
              Text(RxCopy.dosesOnly(doctor), style: KpType.help),
              if (widget.onMedicines != null) CareQuiet(label: RxCopy.inYourDay, onTap: widget.onMedicines),
            ],
            if (rx.tests.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(RxCopy.yourTests),
              const SizedBox(height: 10),
              CareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in rx.tests) _Bullet(t),
                    const SizedBox(height: 4),
                    Text(RxCopy.testsLater, style: KpType.help),
                  ],
                ),
              ),
            ],
            if (rx.advice.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(RxCopy.theirAdvice),
              const SizedBox(height: 10),
              CareCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final a in rx.advice) _Bullet(a)],
                ),
              ),
            ],
            if (rx.comeBackIf.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(RxCopy.comeBackNow),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                decoration: const BoxDecoration(
                  color: AdColors.white,
                  borderRadius: BorderRadius.all(Radius.circular(22)),
                  boxShadow: AdShadow.card,
                  border: Border.fromBorderSide(BorderSide(color: AdColors.vermilion, width: 1.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final c in rx.comeBackIf) _Bullet(c),
                    Text(RxCopy.emergency, style: KpType.help),
                    CareQuiet(
                      label: RxCopy.call108,
                      onTap: () => ref.read(openerProvider)(Uri(scheme: 'tel', path: '108')),
                    ),
                  ],
                ),
              ),
            ],
            if (rx.note != null && rx.note!.isNotEmpty) ...[
              const SizedBox(height: 22),
              const CareLabel(RxCopy.doctorsNote),
              const SizedBox(height: 10),
              CareCard(
                child: Text(rx.note!, style: KpType.why.copyWith(color: AdColors.ink)),
              ),
            ],
            const SizedBox(height: 12),
            Text(RxCopy.signedBy(rx.doctor, rx.signedAt!), style: KpType.help),
            if (_note != null) ...[const SizedBox(height: 10), Text(_note!, style: KpType.helpBad)],
            const SizedBox(height: 8),
            Wrap(
              spacing: 18,
              children: [
                if (rx.items.isNotEmpty) CareQuiet(label: RxCopy.share, onTap: () => _share(rx)),
                if (review != null)
                  CareQuiet(label: RxCopy.bookFollowUp(review), onTap: () => widget.onFollowUp(review)),
              ],
            ),
            const SizedBox(height: 22),
            const CareLabel(RxCopy.nextDays),
            const SizedBox(height: 12),
            _Thread(
              steps: [
                if (rx.items.isNotEmpty) RxCopy.firstDoses,
                RxCopy.checkTomorrow,
                if (rx.tests.isNotEmpty) RxCopy.testsToDo,
                if (review != null) RxCopy.followUp(review),
              ],
            ),
            const SizedBox(height: 22),
            _Heard(heard: _heard, onSay: _sayHeard),
          ],
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          // the dot sits on the first line's middle, at any text size
          padding: EdgeInsets.only(top: MediaQuery.textScalerOf(context).scale(9), right: 10),
          child: const SizedBox.square(
            dimension: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(color: AdColors.vermilion, shape: BoxShape.circle),
            ),
          ),
        ),
        Expanded(
          child: Text(text, style: KpType.why.copyWith(color: AdColors.ink)),
        ),
      ],
    ),
  );
}

/// The doctor, on a vermilion object: who wrote it, where and when.
class _Hero extends StatelessWidget {
  const _Hero({required this.rx});
  final Prescription rx;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: const BoxDecoration(
      color: AdColors.vermilion,
      borderRadius: BorderRadius.all(Radius.circular(24)),
      boxShadow: AdShadow.deep,
    ),
    child: Row(
      children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AdColors.white, shape: BoxShape.circle),
          child: const AdIcon(AdGlyph.stethoscope, size: 28, color: AdColors.vermilion),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rx.doctor.fullName, style: KpType.tileTitle.copyWith(color: AdColors.white)),
              Text(
                [
                  if (rx.doctor.speciality != null) rx.doctor.speciality!,
                  if (rx.place.name.isNotEmpty) rx.place.name,
                ].join(' · '),
                style: KpType.help.copyWith(color: AdColors.white),
              ),
              if (rx.signedAt != null)
                Text(BookCopy.date(rx.signedAt!), style: KpType.help.copyWith(color: AdColors.white)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Medicines, tests, back on, watch for: four small tiles.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.rx, required this.review});
  final Prescription rx;
  final DateTime? review;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (AdGlyph.pill, RxCopy.medicinesTile(rx.items.length)),
      (AdGlyph.flask, RxCopy.testsTile(rx.tests.length)),
      (AdGlyph.calendar, review == null ? RxCopy.noReview : RxCopy.backOn(review!)),
      if (rx.comeBackIf.isNotEmpty) (AdGlyph.eye, RxCopy.watchFor(rx.comeBackIf.length)),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        // two a row; one a row when large text would break a word
        final big = MediaQuery.textScalerOf(context).scale(10) > 13;
        final w = big ? c.maxWidth : (c.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (g, t) in tiles)
              Container(
                width: w,
                constraints: const BoxConstraints(minHeight: 84),
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: AdColors.white,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                  boxShadow: AdShadow.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdIcon(g, size: 22, color: AdColors.vermilion),
                    const SizedBox(height: 8),
                    Text(t, style: KpType.tileTitle),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One medicine as the patient reads it: the name as prescribed, the doctor's "for …", the line in plain words, its
/// times.
class MedicineCard extends StatelessWidget {
  const MedicineCard({super.key, required this.item});
  final RxItem item;

  @override
  Widget build(BuildContext context) => CareCard(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: Semantics(
      container: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AdColors.cream, shape: BoxShape.circle),
            child: const AdIcon(AdGlyph.pill, size: 22, color: AdColors.vermilion),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: KpType.tileTitle),
                if (item.purpose != null) Text(item.purpose!, style: KpType.help),
                const SizedBox(height: 4),
                Text(item.howToRead, style: KpType.why.copyWith(color: AdColors.ink)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.needed)
                      const CarePill(RxCopy.whenNeededLabel)
                    else
                      for (final t in item.timeWords) CarePill(t),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// V14: the day as an arc, morning to night, each scheduled medicine at its times and the sun at now (India time).
class DayArc extends StatelessWidget {
  const DayArc({super.key, required this.items, required this.now});
  final List<RxItem> items;
  final DateTime now;

  static const _slots = ['Morning', 'Afternoon', 'Night'];

  List<String> _at(int slot) => [
    for (final i in items)
      if (!i.needed && [i.morning, i.afternoon, i.night][slot]) i.name.split(' ').first,
  ];

  @override
  Widget build(BuildContext context) {
    final ist = now.toUtc().add(const Duration(hours: 5, minutes: 30));
    final sun = ((ist.hour + ist.minute / 60 - 6) / 16).clamp(0.0, 1.0);
    final needed = [
      for (final i in items)
        if (i.needed) i.name,
    ];
    final counts = [for (var s = 0; s < 3; s++) _at(s)];
    final label = [
      for (var s = 0; s < 3; s++)
        if (counts[s].isNotEmpty) '${_slots[s]}: ${counts[s].join(', ')}',
      if (needed.isNotEmpty) '${RxCopy.whenNeededLabel}: ${needed.join(', ')}',
    ].join('. ');
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: CareCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          children: [
            SizedBox(
              height: 92,
              width: double.infinity,
              child: CustomPaint(
                painter: _ArcPainter(sun: sun, on: [for (final c in counts) c.length]),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var s = 0; s < 3; s++)
                  Expanded(
                    child: Column(
                      children: [
                        Text(_slots[s], style: KpType.tileTitle, textAlign: TextAlign.center),
                        Text(
                          counts[s].isEmpty ? '—' : counts[s].join(', '),
                          style: KpType.help,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (needed.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('${RxCopy.whenNeededLabel}: ${needed.join(', ')}', style: KpType.help, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({required this.sun, required this.on});
  final double sun;
  final List<int> on;

  Offset _at(Size s, double t) {
    // a half ellipse from left to right, its top at the middle
    final a = math.pi * (1 - t);
    final cx = s.width / 2, rx = s.width / 2 - 14, ry = s.height - 22;
    return Offset(cx + rx * math.cos(a), s.height - 8 - ry * math.sin(a));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(_at(size, 0).dx, _at(size, 0).dy);
    for (var i = 1; i <= 60; i++) {
      final p = _at(size, i / 60);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AdColors.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    // the stations: morning, afternoon, night
    for (final (k, t) in const [0.12, 0.5, 0.88].indexed) {
      final p = _at(size, t);
      final has = on[k] > 0;
      canvas.drawCircle(p, has ? 11 : 6, Paint()..color = has ? AdColors.haldi : AdColors.line);
      if (has) {
        canvas.drawCircle(
          p,
          11,
          Paint()
            ..color = AdColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
    }
    // the sun at now
    final s = _at(size, sun);
    canvas.drawCircle(s, 7, Paint()..color = AdColors.vermilion);
    for (var r = 0; r < 8; r++) {
      final a = r * math.pi / 4;
      canvas.drawLine(
        s + Offset(math.cos(a), math.sin(a)) * 10,
        s + Offset(math.cos(a), math.sin(a)) * 13,
        Paint()
          ..color = AdColors.vermilion
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.sun != sun || !listEquals(old.on, on);
}

/// V20: the next few days as a bead thread.
class _Thread extends StatelessWidget {
  const _Thread({required this.steps});
  final List<String> steps;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (n, s) in steps.indexed)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: n == 0 ? AdColors.vermilion : AdColors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AdColors.vermilion, width: 2),
                      ),
                    ),
                    if (n < steps.length - 1) Expanded(child: Container(width: 2, color: AdColors.line)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(s, style: KpType.why.copyWith(color: AdColors.ink)),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// V20 · did you feel heard: once, private to the clinic (FB-01).
class _Heard extends StatelessWidget {
  const _Heard({required this.heard, required this.onSay});
  final String? heard;
  final ValueChanged<String> onSay;

  @override
  Widget build(BuildContext context) => CareCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(RxCopy.heardQuestion, style: KpType.cardTitle)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (k, l) in const [
              ('yes', RxCopy.heardYes),
              ('somewhat', RxCopy.heardSomewhat),
              ('no', RxCopy.heardNo),
            ])
              CareChip(label: l, on: heard == k, onTap: heard == null ? () => onSay(k) : () {}),
          ],
        ),
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(heard == null ? RxCopy.heardPrivate : RxCopy.heardThanks, style: KpType.help),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// show at the chemist

/// The signed prescription as paper, big enough to read across a counter; Share as text.
class ChemistScreen extends ConsumerStatefulWidget {
  const ChemistScreen({super.key, required this.rx, required this.onBack});
  final Prescription rx;
  final VoidCallback onBack;

  @override
  ConsumerState<ChemistScreen> createState() => _ChemistScreenState();
}

class _ChemistScreenState extends ConsumerState<ChemistScreen> {
  String? _note;

  @override
  Widget build(BuildContext context) => CarePage(
    label: RxCopy.chemistLabel,
    onBack: widget.onBack,
    dock: PrimaryButton(
      label: RxCopy.share,
      tone: ButtonTone.outline,
      onPressed: () async {
        final ok = await ref.read(textSharerProvider)(planText(widget.rx));
        if (!ok && mounted) setState(() => _note = RxCopy.shareFailed);
      },
    ),
    body: (context, time) => CareScroll(
      top: [
        Text(RxCopy.chemistLine, style: KpType.why),
        if (_note != null) ...[const SizedBox(height: 8), Text(_note!, style: KpType.helpBad)],
        const SizedBox(height: 14),
        RxPaper(rx: widget.rx, big: true),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// V21 · the next morning

/// V21: how are you since seeing the doctor? Better, Same, Worse, once (CI-02). Worse: the doctor is told; book an
/// earlier visit; 108.
class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({
    super.key,
    required this.checkin,
    required this.firstName,
    required this.onBack,
    required this.onBookEarlier,
  });
  final Checkin checkin;
  final String firstName;
  final VoidCallback onBack;
  final ValueChanged<String> onBookEarlier;

  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen> {
  String? _answer;
  bool _busy = false;
  String? _failed;

  Future<void> _say(String a) async {
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _failed = null;
    });
    String? word;
    try {
      word = await ref.read(planServiceProvider).answer(widget.checkin.visitId, a);
    } catch (_) {
      word = 'failed';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      // kept, or kept before: either way it's answered
      if (word == null || word == 'already_answered') {
        _answer = a;
      } else {
        _failed = RxCopy.notSaved;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.checkin;
    final first = c.forSelf ? widget.firstName : c.visitorName.split(' ').first;
    return CarePage(
      label: RxCopy.checkinLabel,
      onBack: widget.onBack,
      // after Worse, 108 leads on the page; Back still goes to Today
      dock: _answer == null || _answer == 'worse'
          ? null
          : PrimaryButton(label: RxCopy.backToday, onPressed: widget.onBack),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(
            RxCopy.checkinTitle(first, c.doctor),
            time: time,
            mood: _answer == 'worse' ? GsMood.worried : (_answer == null ? GsMood.listening : GsMood.happy),
          ),
          const SizedBox(height: 10),
          Text(RxCopy.checkinLede(c.doctor), style: KpType.why),
          const SizedBox(height: 20),
          for (final (k, l, g) in const [
            ('better', RxCopy.better, AdGlyph.sun),
            ('same', RxCopy.same, AdGlyph.waves),
            ('worse', RxCopy.worse, AdGlyph.cloud),
          ]) ...[
            _Choice(label: l, glyph: g, on: _answer == k, onTap: _answer != null || _busy ? null : () => _say(k)),
            const SizedBox(height: 10),
          ],
          if (_failed != null) Semantics(liveRegion: true, child: Text(_failed!, style: KpType.helpBad)),
          if (_answer != null) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(switch (_answer) {
                'better' => RxCopy.thanksBetter,
                'same' => RxCopy.thanksSame,
                _ => RxCopy.thanksWorse(c.doctor),
              }, style: KpType.why.copyWith(color: AdColors.ink)),
            ),
            if (_answer == 'worse') ...[
              const SizedBox(height: 14),
              PrimaryButton(
                label: RxCopy.call108,
                onPressed: () => ref.read(openerProvider)(Uri(scheme: 'tel', path: '108')),
              ),
              if (c.doctorId.isNotEmpty) ...[
                const SizedBox(height: 10),
                PrimaryButton(
                  label: RxCopy.bookEarlier,
                  tone: ButtonTone.outline,
                  onPressed: () => widget.onBookEarlier(c.doctorId),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.glyph, required this.on, required this.onTap});
  final String label;
  final AdGlyph glyph;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          color: on ? AdColors.tileOn : AdColors.white,
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: AdShadow.card,
          border: on ? Border.all(color: AdColors.ink, width: 2) : null,
        ),
        child: Row(
          children: [
            AdIcon(glyph, size: 28, color: on ? AdColors.ink : AdColors.vermilion),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: KpType.tileTitle)),
            if (on) const AdIcon(AdGlyph.check, size: 22, color: AdColors.ink, weight: 2.4),
          ],
        ),
      ),
    ),
  );
}
