import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../parent/parent.dart' show openerProvider;
import 'book.dart';
import '../../shared/widgets/fill_column.dart';
import 'book_kit.dart';
import 'token_screens.dart' show TokenTicket;
import '../pad/plan_screens.dart' show InRoomCard, PlanArriving, ShareAskCard, WordsOverlay;
import '../pad/rx.dart' show Prescription, planServiceProvider;
import '../pad/rx_paper.dart' show RxCopy;
import '../reminders/reminders.dart' show reminderSyncProvider;

/// How often the visit is read again while its day is today and it's still open (VD-03). Tests set their own.
final visitRefreshProvider = Provider<Duration>((ref) => const Duration(seconds: 10));

/// The visit day (VD-01–VD-06): one token, as it stands. Today it's live: your token, now seeing, ahead, about how
/// long, the day as beads, read again every 10 seconds while open; I'm here (the desk code), Running late. Called:
/// it's your turn. Then seen, or didn't come. Before its day: the ticket, move it, cancel.
class VisitScreen extends ConsumerStatefulWidget {
  const VisitScreen({
    super.key,
    required this.visit,
    required this.firstName,
    required this.onBack,
    required this.onMove,
    required this.onBookAgain,
    this.onPlan,
  });
  final Visit visit;
  final String firstName;
  final VoidCallback onBack;

  /// V13: the signed plan.
  final ValueChanged<Visit>? onPlan;

  /// The doctor's tokens, to move it; returns the moved visit, or null.
  final Future<Visit?> Function(Visit visit) onMove;
  final ValueChanged<Visit> onBookAgain;

  @override
  ConsumerState<VisitScreen> createState() => _VisitScreenState();
}

enum _Sheet { none, checkIn, cancel, words }

class _VisitScreenState extends ConsumerState<VisitScreen> {
  late Visit _visit = widget.visit;
  _Sheet _sheet = _Sheet.none;
  bool _busy = false;
  String? _note;
  String? _refused;
  Timer? _tick;

  /// V5: answered on this screen (true: shared), and what came of it.
  bool? _shareSaid;
  String? _shareNote;

  /// V12: the plan as the doctor writes it.
  Prescription? _plan;

  DateTime get _now => ref.read(bookClockProvider)();

  @override
  void initState() {
    super.initState();
    _refresh();
    _tick = Timer.periodic(ref.read(visitRefreshProvider), (_) => _refresh());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!_visit.status.open || !_visit.isToday(_now)) return;
    try {
      final v = await ref.read(bookServiceProvider).live(_visit.id);
      if (!mounted || v == null) return;
      if (v.status == VisitStatus.called && _visit.status != VisitStatus.called) HapticFeedback.heavyImpact();
      if (v.plan == 'signed' && _visit.plan != 'signed') HapticFeedback.mediumImpact();
      setState(() => _visit = v);
      // PL-01: the draft's lines while the doctor writes (a signed plan is opened only by the person, PL-03)
      if (v.plan == 'draft' && (v.status == VisitStatus.inRoom || v.status == VisitStatus.called)) {
        final rx = await ref.read(planServiceProvider).plan(v.id);
        if (mounted && rx != null) setState(() => _plan = rx);
      }
    } catch (_) {
      // the last place stays on screen, with its "as of" time
    }
  }

  Future<void> _share(bool share) async {
    setState(() => _busy = true);
    try {
      final shared = await ref.read(planServiceProvider).share(_visit.id, share: share);
      if (!mounted) return;
      HapticFeedback.selectionClick();
      setState(() {
        _busy = false;
        _shareSaid = share;
        _shareNote = !share ? null : (shared ? RxCopy.shared : RxCopy.nothingShared);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _refused = RxCopy.notSaved;
        });
      }
    }
  }

  void _apply(BookResult r, String good) {
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.mediumImpact();
        setState(() {
          _visit = visit;
          _note = good;
          _refused = null;
          _sheet = _Sheet.none;
        });
      case BookRefused(:final word):
        setState(() => _refused = BookCopy.refused(word));
    }
  }

  Future<void> _late() async {
    setState(() => _busy = true);
    final r = await ref.read(bookServiceProvider).runningLate(_visit.id);
    if (!mounted) return;
    setState(() => _busy = false);
    _apply(r, BookCopy.toldLate);
  }

  Future<void> _cancel() async {
    setState(() => _busy = true);
    final r = await ref.read(bookServiceProvider).cancel(_visit.id);
    if (r is BookDone) ref.read(reminderSyncProvider).sync();
    if (!mounted) return;
    setState(() => _busy = false);
    _apply(r, BookCopy.cancelled);
    if (r is BookRefused) setState(() => _sheet = _Sheet.none);
  }

  Future<void> _move() async {
    final moved = await widget.onMove(_visit);
    if (!mounted || moved == null) return;
    setState(() {
      _visit = moved;
      _note = BookCopy.moved;
      _refused = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = _now;
    final v = _visit;
    if (v.status == VisitStatus.called) {
      return _YourTurn(
        visit: v,
        firstName: v.forSelf ? widget.firstName : v.visitorName.split(' ').first,
        onGoingIn: widget.onBack,
      );
    }
    final today = v.isToday(now) && v.status.open;
    return CarePage(
      label: BookCopy.visitLabel,
      onBack: widget.onBack,
      dock: switch (v.status) {
        VisitStatus.booked when today => PrimaryButton(
          label: BookCopy.imHere,
          onPressed: () => setState(() => _sheet = _Sheet.checkIn),
        ),
        VisitStatus.booked when v.canMove(now) => PrimaryButton(
          label: BookCopy.change,
          onPressed: _move,
          tone: ButtonTone.outline,
        ),
        VisitStatus.done || VisitStatus.inRoom when v.plan == 'signed' && widget.onPlan != null => PrimaryButton(
          label: RxCopy.seePlan,
          onPressed: () => widget.onPlan!(v),
        ),
        VisitStatus.done || VisitStatus.missed || VisitStatus.cancelled => PrimaryButton(
          label: v.status == VisitStatus.done && v.doctor.followUpDays > 0
              ? BookCopy.bookAgainFree(v.doctor.followUpDays)
              : BookCopy.bookAgain,
          onPressed: () => widget.onBookAgain(v),
        ),
        _ => null,
      },
      overlay: switch (_sheet) {
        _Sheet.checkIn => _CheckInSheet(
          visit: v,
          onClose: () => setState(() => _sheet = _Sheet.none),
          onDone: (r) => _apply(r, BookCopy.checkedIn),
        ),
        _Sheet.cancel => CareSheet(
          title: BookCopy.cancelTitle,
          onClose: () => setState(() => _sheet = _Sheet.none),
          children: [
            const SizedBox(height: 12),
            Text(BookCopy.cancelWhy(v, now), style: KpType.why),
            const SizedBox(height: 22),
            PrimaryButton(label: BookCopy.yesCancel, onPressed: _cancel, loading: _busy, busyLabel: BookCopy.yesCancel),
            const SizedBox(height: 10),
            PrimaryButton(
              label: BookCopy.keep,
              onPressed: () => setState(() => _sheet = _Sheet.none),
              tone: ButtonTone.outline,
            ),
          ],
        ),
        _Sheet.words => WordsOverlay(words: v.reason ?? '', onClose: () => setState(() => _sheet = _Sheet.none)),
        _Sheet.none => null,
      },
      body: (context, time) => CareScroll(
        top: [
          if (_note != null) ...[CareGood(_note!), const SizedBox(height: 12)],
          if (_refused != null) ...[
            Semantics(liveRegion: true, child: Text(_refused!, style: KpType.helpBad)),
            const SizedBox(height: 12),
          ],
          ..._state(context, time, v, now, today),
          const SizedBox(height: 8),
          Wrap(
            spacing: 18,
            children: [
              if (v.status.open)
                CareQuiet(label: BookCopy.directions, onTap: () => ref.read(openerProvider)(v.place.directions)),
              if (v.status == VisitStatus.booked && today && !v.runningLate)
                CareQuiet(label: BookCopy.runningLate, onTap: _busy ? null : _late),
              if (today && v.canMove(now)) CareQuiet(label: BookCopy.change, onTap: _move),
              if (v.status == VisitStatus.done && v.plan == 'signed' && widget.onPlan != null)
                CareQuiet(
                  label: v.doctor.followUpDays > 0 ? BookCopy.bookAgainFree(v.doctor.followUpDays) : BookCopy.bookAgain,
                  onTap: () => widget.onBookAgain(v),
                ),
              if (v.canCancel(now))
                CareQuiet(
                  label: BookCopy.cancel,
                  onTap: () => setState(() => _sheet = _Sheet.cancel),
                  color: AdColors.muted,
                ),
            ],
          ),
          if (v.reason != null) ...[
            const SizedBox(height: 18),
            const CareLabel('IN YOUR WORDS'),
            const SizedBox(height: 10),
            CareCard(child: Text(v.reason!, style: KpType.why)),
          ],
        ],
      ),
    );
  }

  List<Widget> _state(BuildContext context, ValueListenable<double> time, Visit v, DateTime now, bool today) {
    switch (v.status) {
      case VisitStatus.done:
        return [
          CareHeadline(BookCopy.seenTitle, time: time, mood: GsMood.happy),
          const SizedBox(height: 10),
          Text(BookCopy.seenLine, style: KpType.why),
          const SizedBox(height: 16),
          TokenTicket(visit: v, now: now),
        ];
      case VisitStatus.missed:
        return [
          CareHeadline(BookCopy.missedTitle, time: time, mood: GsMood.worried),
          const SizedBox(height: 10),
          Text(BookCopy.missedLine, style: KpType.why),
          const SizedBox(height: 16),
          TokenTicket(visit: v, now: now),
        ];
      case VisitStatus.cancelled:
        return [
          CareHeadline(BookCopy.cancelledTitle, time: time, mood: GsMood.worried),
          if (v.cancelledBy == 'doctor') ...[
            const SizedBox(height: 10),
            Text(BookCopy.doctorCancelled, style: KpType.why),
          ],
          const SizedBox(height: 16),
          TokenTicket(visit: v, now: now),
        ];
      case VisitStatus.inRoom:
        final since = v.inRoomAt == null ? 0 : now.difference(v.inRoomAt!).inMinutes.clamp(0, 600);
        return [
          CareHeadline(RxCopy.inRoomTitle(v.doctor.fullName), time: time, mood: GsMood.listening),
          const SizedBox(height: 16),
          InRoomCard(minutes: since, onWords: v.reason == null ? null : () => setState(() => _sheet = _Sheet.words)),
          const SizedBox(height: 14),
          PlanArriving(
            rx: v.plan == null ? null : _plan,
            doctor: v.doctor.fullName,
            onSee: v.plan == 'signed' && widget.onPlan != null ? () => widget.onPlan!(v) : null,
          ),
        ];
      default:
        final live = v.live;
        if (today && live != null) {
          final ask = v.askToShare && _shareSaid == null;
          return [
            if (ask) ...[
              ShareAskCard(doctor: v.doctor.fullName, busy: _busy, onAnswer: _share),
              const SizedBox(height: 16),
            ],
            if (_shareNote != null || (v.shared && _shareSaid == null)) ...[
              CareGood(_shareNote ?? RxCopy.shared),
              const SizedBox(height: 12),
            ],
            _LiveCard(visit: v, live: live, time: time),
            if (v.status == VisitStatus.checkedIn) ...[const SizedBox(height: 12), const CareGood(BookCopy.checkedIn)],
            if (v.runningLate) ...[const SizedBox(height: 12), Text(BookCopy.toldLate, style: KpType.help)],
            const SizedBox(height: 16),
            TokenTicket(visit: v, now: now),
            const SizedBox(height: 12),
            CareFact(glyph: AdGlyph.doc, title: BookCopy.bring, sub: BookCopy.bringList, last: true),
          ];
        }
        return [
          TokenTicket(visit: v, now: now),
          const SizedBox(height: 14),
          CareFact(
            glyph: AdGlyph.clock,
            title: 'Be there by ${BookCopy.time(v.startsAt.subtract(const Duration(minutes: 15)))}',
            sub: BookCopy.keptLine,
          ),
          CareFact(glyph: AdGlyph.doc, title: BookCopy.bring, sub: BookCopy.bringList, last: true),
        ];
    }
  }
}

/// Your place, live: the token big, about how long, now seeing, ahead, the day as beads, and when it was read.
class _LiveCard extends StatelessWidget {
  const _LiveCard({required this.visit, required this.live, required this.time});
  final Visit visit;
  final QueueLive live;
  final ValueListenable<double> time;

  @override
  Widget build(BuildContext context) {
    final beads = [
      for (final b in live.beads)
        (
          b.token,
          switch (b.state) {
            BeadState.seen => MalaBead.seen,
            BeadState.now => MalaBead.now,
            BeadState.you => MalaBead.you,
            BeadState.gone => MalaBead.gone,
            BeadState.waiting => MalaBead.waiting,
          },
        ),
    ];
    return Semantics(
      container: true,
      liveRegion: true,
      label:
          'Your token ${visit.token}. ${BookCopy.nowSeeing(live.nowSeeing)}. ${BookCopy.ahead(live.ahead)}. '
          'About ${live.waitMinutes} minutes. Your turn about ${BookCopy.time(live.turnAt)}.',
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        decoration: const BoxDecoration(
          color: AdColors.ink,
          borderRadius: BorderRadius.all(Radius.circular(26)),
          boxShadow: AdShadow.deep,
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(color: AdColors.green, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(BookCopy.liveAsOf(live.asOf), style: KpType.help.copyWith(color: AdColors.paperDim)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(BookCopy.yourToken, style: KpType.help.copyWith(color: AdColors.paperDim)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('${visit.token}', style: KpType.bigAge.copyWith(color: AdColors.haldi)),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          BookCopy.aboutMin(live.waitMinutes),
                          textAlign: TextAlign.right,
                          style: KpType.ticketDay.copyWith(color: AdColors.white),
                        ),
                        Text(
                          '${BookCopy.yourTurn} ~${BookCopy.time(live.turnAt)}',
                          textAlign: TextAlign.right,
                          style: KpType.help.copyWith(color: AdColors.paperSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Pair(value: BookCopy.nowSeeingBig(live.nowSeeing), label: BookCopy.nowSeeingLabel),
                  ),
                  Expanded(
                    child: _Pair(value: '${live.ahead}', label: BookCopy.aheadLabel),
                  ),
                  Expanded(
                    child: _Pair(value: visit.doctor.room ?? '–', label: 'room'),
                  ),
                ],
              ),
              if (beads.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  decoration: const BoxDecoration(
                    color: AdColors.paper,
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Mala(beads: beads, time: time, perRow: 8),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(value, style: KpType.ticketDay.copyWith(color: AdColors.white)),
      ),
      Text(label, style: KpType.help.copyWith(color: AdColors.paperDim)),
    ],
  );
}

/// VD-02: type the desk code to check in.
class _CheckInSheet extends ConsumerStatefulWidget {
  const _CheckInSheet({required this.visit, required this.onClose, required this.onDone});
  final Visit visit;
  final VoidCallback onClose;
  final ValueChanged<BookResult> onDone;

  @override
  ConsumerState<_CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends ConsumerState<_CheckInSheet> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final code = _code.text.replaceAll(RegExp(r'\s'), '').toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      setState(() => _error = BookCopy.refused('wrong_code'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(bookServiceProvider).checkIn(widget.visit.id, code);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r is BookRefused) {
      setState(() => _error = BookCopy.refused(r.word));
    } else {
      widget.onDone(r);
    }
  }

  @override
  Widget build(BuildContext context) => CareSheet(
    title: BookCopy.checkInTitle,
    onClose: widget.onClose,
    children: [
      const SizedBox(height: 10),
      Text(BookCopy.checkInLede(widget.visit.place.name), style: KpType.why),
      const SizedBox(height: 16),
      CareField(
        label: BookCopy.codeLabel,
        hint: BookCopy.codeHint,
        controller: _code,
        focusNode: _focus,
        max: 8,
        last: true,
        error: _error,
        onSubmitted: _go,
      ),
      const SizedBox(height: 18),
      PrimaryButton(label: BookCopy.checkIn, onPressed: _go, loading: _busy, busyLabel: BookCopy.checkingIn),
    ],
  );
}

/// VD-04: it's your turn: full vermilion, slow rays, the room and the doctor, I'm going in.
class _YourTurn extends StatefulWidget {
  const _YourTurn({required this.visit, required this.firstName, required this.onGoingIn});
  final Visit visit;
  final String firstName;
  final VoidCallback onGoingIn;

  @override
  State<_YourTurn> createState() => _YourTurnState();
}

class _YourTurnState extends State<_YourTurn> with SingleTickerProviderStateMixin {
  late final _rays = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _rays.stop();
    } else if (!_rays.isAnimating) {
      _rays.repeat();
    }
  }

  @override
  void dispose() {
    _rays.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final v = widget.visit;
    final title = BookCopy.yourTurnName(widget.firstName);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: AdColors.vermilion,
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _rays,
                builder: (context, _) => CustomPaint(painter: _RaysPainter(_rays.value)),
              ),
            ),
            LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(AdSpace.side, mq.padding.top + 48, AdSpace.side, mq.padding.bottom + 20),
                child: FillColumn(
                  minHeight: box.maxHeight - mq.padding.top - 48 - mq.padding.bottom - 20,
                  top: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        liveRegion: true,
                        label: title.replaceAll('\n', ' '),
                        excludeSemantics: true,
                        child: Text(title, style: KpType.h1().copyWith(color: AdColors.white)),
                      ),
                      const SizedBox(height: 28),
                      Text('ROOM', style: KpType.sectionLabel.copyWith(color: AdColors.white.withValues(alpha: .8))),
                      Text(
                        v.doctor.room ?? 'The doctor’s room',
                        style: KpType.ticketTime.copyWith(color: AdColors.white),
                      ),
                      const SizedBox(height: 10),
                      Text(v.doctor.fullName, style: KpType.ticketDay.copyWith(color: AdColors.white)),
                      Text(v.place.name, style: KpType.why.copyWith(color: AdColors.white)),
                    ],
                  ),
                  bottom: SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(label: BookCopy.goingIn, onPressed: widget.onGoingIn, tone: ButtonTone.ink),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width * .82, size.height * .2);
    final p = Paint()..color = AdColors.white.withValues(alpha: .07);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 6.283);
    for (var i = 0; i < 12; i++) {
      canvas.rotate(6.283 / 12);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.longestSide, -40)
          ..lineTo(size.longestSide, 40)
          ..close(),
        p,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.t != t;
}
