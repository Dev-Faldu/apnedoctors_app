import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../shared/widgets/ad_icon.dart';
import '../../shared/widgets/primary_button.dart';
import '../get_started/get_started_a.dart' show GsMood;
import '../parent/parent.dart' show openerProvider;
import 'book.dart';
import 'book_kit.dart';
import '../reminders/reminders.dart' show reminderSyncProvider;

/// Who a token is for: me (null person) or someone I manage.
typedef Who = ({Person? person, String name, int? age});

// ---------------------------------------------------------------------------------------------------------------------
// BK-04 · who

/// BK-04: who the visit is for: me, the people I manage, or add a family member (adults only). Their details go with
/// the token, not mine.
class WhoScreen extends ConsumerStatefulWidget {
  const WhoScreen({
    super.key,
    required this.doctor,
    required this.token,
    required this.firstName,
    this.teen = false,
    required this.onBack,
    required this.onChoose,
  });
  final DoctorProfile doctor;
  final TokenTime token;
  final String firstName;
  final bool teen;
  final VoidCallback onBack;
  final ValueChanged<Who> onChoose;

  @override
  ConsumerState<WhoScreen> createState() => _WhoScreenState();
}

class _WhoScreenState extends ConsumerState<WhoScreen> {
  List<Person>? _people;
  bool _failed = false;
  String? _chosen = 'me';
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final p = await ref.read(bookServiceProvider).people();
      if (mounted) setState(() => _people = p);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Who get _who {
    final p = _people?.where((x) => x.id == _chosen).firstOrNull;
    return p == null ? (person: null, name: widget.firstName, age: null) : (person: p, name: p.name, age: p.age);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final who = _who;
    return CarePage(
      label: BookCopy.bookLabel,
      onBack: widget.onBack,
      dock: PrimaryButton(
        label: BookCopy.continueWith(
          who.person == null ? (widget.firstName.isEmpty ? 'me' : widget.firstName) : who.name,
        ),
        onPressed: () => widget.onChoose(who),
      ),
      overlay: _adding
          ? _AddPersonSheet(
              onClose: () => setState(() => _adding = false),
              onAdded: (p) => setState(() {
                _adding = false;
                _people = [...?_people, p];
                _chosen = p.id;
              }),
            )
          : null,
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.who, time: time, mood: GsMood.thinking),
          const SizedBox(height: 10),
          Text(BookCopy.whoLede, style: KpType.why),
          const SizedBox(height: 14),
          _Summary(doctor: widget.doctor, token: widget.token, now: now),
          const SizedBox(height: 18),
          _WhoRow(
            title: widget.firstName.isEmpty ? BookCopy.meLine(null) : 'Me, ${widget.firstName}',
            sub: BookCopy.meLine(null),
            initials: widget.firstName,
            on: _chosen == 'me',
            onTap: () => setState(() => _chosen = 'me'),
          ),
          if (_failed)
            CareRetry(text: BookCopy.couldNotLoad, onRetry: _load, retryLabel: BookCopy.tryAgain)
          else
            for (final p in _people ?? const <Person>[])
              _WhoRow(
                title: p.name,
                sub: '${relationLabel(p.relation)} · ${BookCopy.managedLine(p)}',
                initials: p.name,
                on: _chosen == p.id,
                onTap: () => setState(() => _chosen = p.id),
              ),
          if (!widget.teen)
            _WhoRow(
              title: BookCopy.addSomeone,
              sub: BookCopy.addSomeoneLine,
              initials: '+',
              on: false,
              onTap: () => setState(() => _adding = true),
            ),
          if (widget.teen && _chosen == 'me') ...[const SizedBox(height: 6), _Note(text: BookCopy.teenNote)],
        ],
      ),
    );
  }
}

class _WhoRow extends StatelessWidget {
  const _WhoRow({
    required this.title,
    required this.sub,
    required this.initials,
    required this.on,
    required this.onTap,
  });
  final String title;
  final String sub;
  final String initials;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Semantics(
      button: true,
      selected: on,
      label: '$title. $sub',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 160),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: on ? AdColors.tileOn : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
            border: Border.all(color: on ? AdColors.ink : AdColors.whiteClear, width: 2),
            boxShadow: on ? null : AdShadow.card,
          ),
          child: Row(
            children: [
              initials == '+'
                  ? Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AdColors.cream, shape: BoxShape.circle),
                      child: const AdIcon(AdGlyph.plus, size: 20, color: AdColors.ink),
                    )
                  : DoctorRound(name: initials, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: KpType.rowTitle),
                    Text(sub, style: KpType.help),
                  ],
                ),
              ),
              if (on) const AdIcon(AdGlyph.check, size: 20, color: AdColors.ink, weight: 2.6),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: const BoxDecoration(color: AdColors.noteFill, borderRadius: BorderRadius.all(Radius.circular(18))),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdIcon(AdGlyph.family, size: 22, color: AdColors.ink),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: KpType.why)),
      ],
    ),
  );
}

/// The doctor, the place and the token picked, small, at the top of the booking steps.
class _Summary extends StatelessWidget {
  const _Summary({required this.doctor, required this.token, required this.now});
  final DoctorProfile doctor;
  final TokenTime token;
  final DateTime now;

  @override
  Widget build(BuildContext context) => CareCard(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        DoctorRound(name: doctor.fullName, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${BookCopy.when(token.at, now)} · token ${token.token}', style: KpType.rowTitle),
              Text(doctor.fullName, style: KpType.tileSub),
              Text(doctor.place.name, style: KpType.help),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Add a family member: name, relation, birth year (BK-04).
class _AddPersonSheet extends ConsumerStatefulWidget {
  const _AddPersonSheet({required this.onClose, required this.onAdded});
  final VoidCallback onClose;
  final ValueChanged<Person> onAdded;

  @override
  ConsumerState<_AddPersonSheet> createState() => _AddPersonSheetState();
}

class _AddPersonSheetState extends ConsumerState<_AddPersonSheet> {
  final _name = TextEditingController();
  final _year = TextEditingController();
  final _nameFocus = FocusNode();
  final _yearFocus = FocusNode();
  String _relation = 'grandmother';
  bool _tried = false;
  bool _busy = false;
  String? _refused;
  String? _field;

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    _nameFocus.dispose();
    _yearFocus.dispose();
    super.dispose();
  }

  int get _thisYear => istDay(ref.read(bookClockProvider)()).year;
  String? get _nameProblem => _name.text.trim().length >= 2 ? null : BookCopy.nameNeeded;
  String? get _yearProblem {
    final y = int.tryParse(_year.text.trim());
    return y == null || y < _thisYear - 120 || y > _thisYear ? BookCopy.yearNeeded(_thisYear) : null;
  }

  Future<void> _add() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tried = true;
      _refused = null;
      _field = null;
    });
    if (_nameProblem != null || _yearProblem != null) return;
    setState(() => _busy = true);
    final r = await ref
        .read(bookServiceProvider)
        .savePerson(name: _name.text.trim(), relation: _relation, birthYear: int.parse(_year.text.trim()));
    if (!mounted) return;
    setState(() => _busy = false);
    final p = r.person;
    if (p != null) {
      HapticFeedback.mediumImpact();
      widget.onAdded(p);
    } else {
      setState(() {
        _field = r.what;
        _refused = r.word == 'field_invalid' ? null : BookCopy.refused(r.word ?? 'failed');
      });
    }
  }

  @override
  Widget build(BuildContext context) => CareSheet(
    title: BookCopy.addTitle,
    onClose: widget.onClose,
    children: [
      const SizedBox(height: 16),
      CareField(
        label: BookCopy.theirName,
        controller: _name,
        focusNode: _nameFocus,
        words: true,
        max: 60,
        error: _field == 'name' ? BookCopy.nameNeeded : (_tried ? _nameProblem : null),
        onChanged: (_) => setState(() {}),
        onSubmitted: _yearFocus.requestFocus,
      ),
      const SizedBox(height: 14),
      Text(BookCopy.relation, style: KpType.label),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in relations)
            CareChip(label: relationLabel(r), on: _relation == r, onTap: () => setState(() => _relation = r)),
        ],
      ),
      const SizedBox(height: 14),
      CareField(
        label: BookCopy.bornIn,
        hint: BookCopy.bornHint,
        controller: _year,
        focusNode: _yearFocus,
        digits: true,
        max: 4,
        last: true,
        error: _field == 'birth_year' ? BookCopy.yearNeeded(_thisYear) : (_tried ? _yearProblem : null),
        onChanged: (_) => setState(() {}),
        onSubmitted: _add,
      ),
      if (_refused != null) ...[
        const SizedBox(height: 10),
        Semantics(liveRegion: true, child: Text(_refused!, style: KpType.helpBad)),
      ],
      const SizedBox(height: 18),
      PrimaryButton(label: BookCopy.add, onPressed: _add, loading: _busy, busyLabel: BookCopy.add),
    ],
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// BK-05 · confirm

/// BK-05: confirm the token: who, the doctor, room and place; the token's time and be there by; the fee (₹0 booking
/// fee), paid at the desk; what it's about (optional, only the doctor reads it).
class ConfirmScreen extends ConsumerStatefulWidget {
  const ConfirmScreen({
    super.key,
    required this.doctor,
    required this.token,
    required this.who,
    this.teen = false,
    required this.onBack,
    required this.onBooked,
    required this.onPickAnother,
  });
  final DoctorProfile doctor;
  final TokenTime token;
  final Who who;
  final bool teen;
  final VoidCallback onBack;
  final ValueChanged<Visit> onBooked;

  /// The token went to someone else: back to the doctor's tokens.
  final VoidCallback onPickAnother;

  @override
  ConsumerState<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends ConsumerState<ConfirmScreen> {
  final _reason = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _refused;
  String? _word;

  @override
  void dispose() {
    _reason.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _book() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_reason.text.trim().length > 200) {
      setState(() => _refused = BookCopy.reasonLong);
      return;
    }
    setState(() {
      _busy = true;
      _refused = null;
      _word = null;
    });
    final r = await ref
        .read(bookServiceProvider)
        .book(
          doctorId: widget.doctor.id,
          startsAt: widget.token.at,
          personId: widget.who.person?.id,
          reason: _reason.text,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case BookDone(:final visit):
        HapticFeedback.heavyImpact();
        ref.read(reminderSyncProvider).sync();
        widget.onBooked(visit);
      case BookRefused(:final word):
        setState(() {
          _word = word;
          _refused = BookCopy.refused(word);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final d = widget.doctor;
    final t = widget.token;
    final by = t.at.subtract(const Duration(minutes: 15));
    final gone = _word == 'time_taken' || _word == 'time_invalid' || _word == 'doctor_paused';
    final name = widget.who.person?.name ?? (widget.who.name.isEmpty ? 'you' : widget.who.name);
    return CarePage(
      label: BookCopy.bookLabel,
      onBack: widget.onBack,
      dock: gone
          ? PrimaryButton(label: 'Pick another time', onPressed: widget.onPickAnother, tone: ButtonTone.ink)
          : PrimaryButton(
              label: BookCopy.getToken(t.token),
              onPressed: _book,
              loading: _busy,
              busyLabel: BookCopy.booking,
            ),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.confirm, time: time),
          const SizedBox(height: 16),
          CareCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    DoctorRound(name: d.fullName, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.fullName, style: KpType.rowTitle),
                          Text([d.place.name, ?d.room, BookCopy.forWhom(name)].join(' · '), style: KpType.help),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _Stat(value: '${t.token}', label: 'token'),
                    ),
                    Expanded(
                      child: _Stat(value: BookCopy.time(t.at), label: BookCopy.day(t.at, now).toLowerCase()),
                    ),
                    Expanded(
                      child: _Stat(value: BookCopy.time(by), label: BookCopy.beThereBy),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          CareCard(
            child: Column(
              children: [
                _Line(label: BookCopy.visitFeeRow, value: BookCopy.fee(d.row.feeRupees)),
                _Line(label: BookCopy.bookingFee, value: '₹0'),
                const SizedBox(height: 6),
                Container(height: 1, color: AdColors.softLine),
                const SizedBox(height: 6),
                _Line(label: BookCopy.toPay, value: BookCopy.fee(d.row.feeRupees), strong: true),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AdIcon(AdGlyph.hospital, size: 20, color: AdColors.ink),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(BookCopy.payAtDesk, style: KpType.toggleTitle),
                          Text(BookCopy.payAtDeskLine, style: KpType.help),
                          if (d.followUpDays > 0) Text(BookCopy.followUpFree, style: KpType.help),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          CareField(
            label: BookCopy.reason,
            hint: BookCopy.reasonHint,
            controller: _reason,
            focusNode: _focus,
            max: 200,
            lines: 3,
          ),
          if (widget.teen && widget.who.person == null) ...[const SizedBox(height: 14), _Note(text: BookCopy.teenNote)],
          if (_refused != null) ...[
            const SizedBox(height: 14),
            Semantics(liveRegion: true, child: Text(_refused!, style: KpType.helpBad)),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(value, style: KpType.ticketDay),
      ),
      Text(label, style: KpType.help),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.strong = false});
  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label, style: strong ? KpType.rowTitle : KpType.why)),
        Text(value, style: strong ? KpType.rowTitle : KpType.why),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------------------------------------------------
// BK-06 · your token, and the ticket

/// A token as a ticket: the number big, the day and time, for whom and with whom, where (VD, CR).
class TokenTicket extends StatelessWidget {
  const TokenTicket({super.key, required this.visit, required this.now, this.stamp});
  final Visit visit;
  final DateTime now;
  final String? stamp;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    final off = v.status == VisitStatus.cancelled || v.status == VisitStatus.missed;
    return Semantics(
      container: true,
      label: 'Token ${v.token}. ${BookCopy.when(v.startsAt, now)}. ${BookCopy.forLine(v)}. ${v.place.name}',
      child: Container(
        decoration: const BoxDecoration(
          color: AdColors.white,
          borderRadius: BorderRadius.all(Radius.circular(26)),
          boxShadow: AdShadow.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // the stub: ink, the token in vermilion
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              decoration: const BoxDecoration(
                color: AdColors.ink,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(BookCopy.tokenLabel, style: KpType.sectionLabel.copyWith(color: AdColors.paperDim)),
                        Text(
                          '${v.token}',
                          style: KpType.ticketTime.copyWith(
                            color: off ? AdColors.paperDim : AdColors.haldi,
                            decoration: off ? TextDecoration.lineThrough : null,
                            decorationColor: AdColors.paperDim,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(BookCopy.day(v.startsAt, now), style: KpType.ticketDay.copyWith(color: AdColors.white)),
                      Text(BookCopy.time(v.startsAt), style: KpType.help.copyWith(color: AdColors.paperSoft)),
                      if (stamp != null) ...[const SizedBox(height: 6), CarePill(stamp!, fill: AdColors.haldi)],
                    ],
                  ),
                ],
              ),
            ),
            const TicketTear(notch: AdColors.paper),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DoctorRound(name: v.doctor.fullName, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(v.doctor.fullName, style: KpType.rowTitle),
                            Text(
                              [
                                v.doctor.speciality ?? v.doctor.department?.label ?? '',
                                ?v.doctor.room,
                              ].where((s) => s.isNotEmpty).join(' · '),
                              style: KpType.help,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  CareFact(glyph: AdGlyph.hospital, title: v.place.name, sub: v.place.where),
                  CareFact(
                    glyph: AdGlyph.family,
                    title: v.forSelf
                        ? 'For you'
                        : 'For ${v.visitorName}${v.visitorAge == null ? '' : ', ${v.visitorAge}'}',
                  ),
                  CareFact(
                    glyph: AdGlyph.check,
                    title: v.feeRupees == 0 ? 'Free visit' : '₹${v.feeRupees}, paid at the desk',
                    sub: v.followUp ? 'A free follow-up' : 'Nothing is paid in the app.',
                    last: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// BK-06: you're in. The token as a ticket, be there by, check in at the desk with its code; follow my place.
class TokenScreen extends ConsumerStatefulWidget {
  const TokenScreen({super.key, required this.visit, required this.onFollow, required this.onDone});
  final Visit visit;
  final VoidCallback onFollow;
  final VoidCallback onDone;

  @override
  ConsumerState<TokenScreen> createState() => _TokenScreenState();
}

class _TokenScreenState extends ConsumerState<TokenScreen> with SingleTickerProviderStateMixin {
  late final _land = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _land.value = 1;
    } else if (_land.value == 0 && !_land.isAnimating) {
      _land.forward();
    }
  }

  @override
  void dispose() {
    _land.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(bookClockProvider)();
    final v = widget.visit;
    final by = v.live?.beThereBy ?? v.startsAt.subtract(const Duration(minutes: 15));
    return CarePage(
      label: BookCopy.visitLabel,
      dock: PrimaryButton(label: BookCopy.followPlace, onPressed: widget.onFollow),
      body: (context, time) => CareScroll(
        top: [
          CareHeadline(BookCopy.youreIn, time: time, mood: GsMood.celebrating),
          const SizedBox(height: 18),
          AnimatedBuilder(
            animation: _land,
            builder: (context, child) {
              final e = Curves.easeOutBack.transform(_land.value.clamp(0.0, 1.0));
              return Opacity(
                opacity: _land.value.clamp(0.0, 1.0),
                child: Transform.translate(offset: Offset(0, (1 - e) * 40), child: child),
              );
            },
            child: TokenTicket(visit: v, now: now),
          ),
          const SizedBox(height: 18),
          _Step(n: 1, text: BookCopy.steps1(by)),
          _Step(n: 2, text: BookCopy.steps2),
          const SizedBox(height: 4),
          Wrap(
            spacing: 18,
            children: [
              CareQuiet(label: BookCopy.directions, onTap: () => ref.read(openerProvider)(v.place.directions)),
              CareQuiet(label: BookCopy.done, onTap: widget.onDone, color: AdColors.muted),
            ],
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.n, required this.text});
  final int n;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 28,
          child: DecoratedBox(
            decoration: const BoxDecoration(color: AdColors.tileOn, shape: BoxShape.circle),
            child: Center(
              child: MediaQuery.withNoTextScaling(child: Text('$n', style: KpType.pill)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(text, style: KpType.why),
          ),
        ),
      ],
    ),
  );
}
