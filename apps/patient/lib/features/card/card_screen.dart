import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/css_paragraph.dart';
import '../../core/theme/tokens.dart';
import '../../shared/step_pace.dart';
import '../../shared/headline_fit.dart';
import '../../shared/indian_phone.dart';
import '../../shared/widgets/docked_action.dart';
import '../../shared/widgets/fill_column.dart';
import '../../shared/widgets/kp_icons.dart';
import '../../shared/widgets/phone_field.dart';
import '../../shared/widgets/primary_button.dart';
import '../about_you/about_you_parts.dart' show NameField, TextLinkButton;
import '../get_started/get_started_a.dart';
import '../get_started/petals.dart';
import '../get_started/toran.dart';
import '../launch/launch_store.dart';
import '../space/space.dart' show SpaceKind;
import 'card.dart';
import 'card_art.dart';
import 'card_words.dart';

/// GS7 your emergency card. The card is the hero from the first second: it rises and turns into place, and every
/// answer lands on it as you give it (the blood group stamps on, allergies drop in as pills, the people to call appear
/// on its back as it flips round). Last, you make it yours: pick its colour, tilt it, flip it. Saved, a bright shine
/// sweeps across it and the a jumps for joy. Kept on this phone so it works offline, and in your account.
class CardScreen extends ConsumerStatefulWidget {
  const CardScreen({
    super.key,
    required this.kind,
    this.teen = false,
    this.firstName = '',
    this.clockFrom = 0,
    this.onDone,
  });

  final SpaceKind kind;
  final bool teen;
  final String firstName;
  final double clockFrom;

  /// Setup goes on, to the step the server named ('notifications').
  final ValueChanged<String>? onDone;

  @override
  ConsumerState<CardScreen> createState() => _CardScreenState();
}

class _CardScreenState extends ConsumerState<CardScreen> with TickerProviderStateMixin, StepPace {
  late final _clock = ValueNotifier<double>(widget.clockFrom);
  late final Ticker _ticker = createTicker((e) => _clock.value = widget.clockFrom + e.inMicroseconds / 1e6);
  final _scroll = ScrollController();
  final _dockKey = GlobalKey();
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _sheet = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 280),
  );

  /// "Say it in your words" is open (GS7b).
  bool _words = false;

  CardStep _step = CardStep.blood;
  EmergencyCard _card = const EmergencyCard();
  bool _flipped = false;
  bool _busy = false;
  String? _note;
  String _next = 'notifications';
  double? _shineAt;
  double? _petalsAt;
  double _dockHeight = 150;

  final _item = TextEditingController();
  final _itemFocus = FocusNode();
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  final _phone = TextEditingController();
  final _phoneFocus = FocusNode();
  Relation? _relation;
  PhoneParse _phoneParse = const PhoneBad(PhoneProblem.empty);

  @override
  void initState() {
    super.initState();
    // a card started before (closed half way) comes back as it was
    final saved = EmergencyCard.decode(ref.read(launchStoreProvider).emergencyCard);
    if (saved != null) _card = saved;
    Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      _reduced ? _enter.value = 1 : _enter.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && _ticker.isActive) _ticker.stop();
    if (!reduced && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _enter.dispose();
    _sheet.dispose();
    _clock.dispose();
    _scroll.dispose();
    for (final c in [_item, _name, _phone]) {
      c.dispose();
    }
    for (final f in [_itemFocus, _nameFocus, _phoneFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// Every change is kept on the phone at once, so closing the app loses nothing.
  void _set(EmergencyCard c) {
    setState(() {
      _card = c;
      _note = null;
    });
    ref.read(launchStoreProvider).setEmergencyCard(c.encode());
  }

  void _go(CardStep s) {
    FocusManager.instance.primaryFocus?.unfocus();
    stepMoved();
    _item.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _step = s;
      _note = null;
      // the people to call live on the card's back: it turns round to show them land
      _flipped = s == CardStep.contacts;
    });
  }

  // ---- your card, from your words (GS7b) -----------------------------------------------------------------

  void _openWords() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _words = true);
    _reduced ? _sheet.value = 1 : _sheet.forward(from: 0);
  }

  Future<void> _closeWords() async {
    FocusManager.instance.primaryFocus?.unfocus();
    _reduced ? _sheet.value = 0 : await _sheet.reverse();
    if (mounted) setState(() => _words = false);
  }

  /// What they kept of what was heard lands on the card with a shine; then the next thing still to do: the blood
  /// group if none was said, who to call if nobody was, otherwise making it yours (GI-121, GI-128).
  Future<void> _applyHeard(EmergencyCard heard) async {
    final merged = mergeHeard(_card, heard);
    _set(merged);
    await _closeWords();
    if (!mounted) return;
    setState(() => _shineAt = _clock.value + .1);
    _go(
      merged.blood == null
          ? CardStep.blood
          : merged.contacts.isEmpty
          ? CardStep.contacts
          : CardStep.colour,
    );
  }

  CardStep get _after => CardStep.values[math.min(_step.index + 1, CardStep.values.length - 1)];
  CardStep? get _before => _step.index == 0 || _step == CardStep.ready ? null : CardStep.values[_step.index - 1];

  // ---- the lists ------------------------------------------------------------------------------------------

  List<String> get _list => _step == CardStep.allergies ? _card.allergies : _card.conditions;

  void _setList(List<String> l) =>
      _set(_step == CardStep.allergies ? _card.copyWith(allergies: l) : _card.copyWith(conditions: l));

  /// Adds what's typed; true when something was added.
  bool _addItem() {
    final t = tidyItem(_item.text);
    if (t == null) return false;
    if (_list.length >= EmergencyCard.maxItems) {
      setState(() => _note = CardCopy.full);
      return false;
    }
    HapticFeedback.lightImpact();
    _setList(withItem(_list, t));
    _item.clear();
    return true;
  }

  // ---- who to call ----------------------------------------------------------------------------------------

  bool get _contactReady => _relation != null && tidyItem(_name.text) != null && _phoneParse is PhoneOk;

  bool _addContact() {
    if (!_contactReady || _card.contacts.length >= EmergencyCard.maxContacts) return false;
    final p = CardContact(name: tidyItem(_name.text)!, relation: _relation!, phone: (_phoneParse as PhoneOk).national);
    HapticFeedback.lightImpact();
    _set(_card.copyWith(contacts: [..._card.contacts.where((c) => c.phone != p.phone), p]));
    FocusManager.instance.primaryFocus?.unfocus();
    _name.clear();
    _phone.clear();
    setState(() {
      _relation = null;
      _phoneParse = const PhoneBad(PhoneProblem.empty);
    });
    return true;
  }

  // ---- moving on ------------------------------------------------------------------------------------------

  void _continue() {
    if (stepSettling) return; // a quick double tap moves one step, never skips one (J-13)
    switch (_step) {
      case CardStep.allergies || CardStep.conditions:
        _addItem();
      case CardStep.contacts:
        _addContact();
      case CardStep.colour:
        _save();
        return;
      case CardStep.ready:
        leave(() => widget.onDone?.call(_next));
        return;
      case CardStep.blood:
        break;
    }
    _go(_after);
  }

  void _skip() {
    if (stepSettling) return;
    switch (_step) {
      case CardStep.blood:
        _set(_card.copyWith(clearBlood: true));
      case CardStep.allergies:
        _set(_card.copyWith(allergies: const []));
      case CardStep.conditions:
        _set(_card.copyWith(conditions: const []));
      case CardStep.contacts || CardStep.colour || CardStep.ready:
        break;
    }
    _go(_after);
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final store = ref.read(launchStoreProvider);
    await store.setEmergencyCard(_card.encode());
    final r = await ref.read(cardServiceProvider).save(_card);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case CardSaved(:final nextStep):
        _next = nextStep;
        await store.setOnboardingStep(nextStep);
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        setState(() {
          _shineAt = _clock.value + .25;
          _petalsAt = _clock.value + .35;
        });
        _go(CardStep.ready);
      case CardRefused(:final word):
        setState(() => _note = CardCopy.refused(word));
      case CardFailed(:final message):
        setState(() => _note = message);
    }
  }

  // ---- drawing --------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final width = mq.size.width;
    final height = mq.size.height;
    final safeTop = mq.padding.top;
    final short = height < 700;
    final bigText = mq.textScaler.scale(10) / 10 > 1.3;
    final route = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final dock = _dockKey.currentContext?.findRenderObject() as RenderBox?;
      if (mounted && dock != null && dock.hasSize && (dock.size.height - _dockHeight).abs() > .5) {
        setState(() => _dockHeight = dock.size.height);
      }
    });

    final room = width - 2 * AdSpace.side;
    final cardWidth = math.min(room, short ? 272.0 : 342.0);
    final h1 = HeadlineFit.fittedAll(KpType.h1(compact: short), [
      for (final s in CardStep.values) ...CardCopy.headline(s).split('\n'),
    ], room);
    Widget headline(String text) => Semantics(
      header: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: HeadlineFit.grow(h1, HeadlineFit.longestWord(h1, text), room),
        child: CssParagraph(bigText ? HeadlineFit.flow(text) : text, style: h1),
      ),
    );

    final hero = SizedBox(
      width: cardWidth,
      height: CardStage.heightFor(cardWidth) + 30,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 30,
            child: CardStage(
              card: _card,
              name: widget.firstName,
              kind: widget.kind,
              time: _clock,
              width: cardWidth,
              flipped: _flipped,
              enter: _enter,
              onFlip: () => setState(() => _flipped = !_flipped),
              shineAt: _shineAt,
              reduced: reduced,
            ),
          ),
          // back, in the room above the card's left edge
          if (_before != null)
            Positioned(
              left: -12 - (room - cardWidth) / 2,
              top: -16,
              child: KpBackButton(onTap: () => _go(_before!), label: 'Back'),
            ),
          // the a perches on the card's top edge, watching it fill
          Positioned(
            right: 66,
            top: 30 + 7 - GetStartedA.size.height,
            child: IgnorePointer(
              child: FadeTransition(
                opacity: CurvedAnimation(parent: _enter, curve: const Interval(.5, 1)),
                child: Transform.scale(
                  scale: .5,
                  alignment: Alignment.bottomRight,
                  child: SizedBox.fromSize(
                    size: GetStartedA.size,
                    child: GetStartedA(
                      time: _clock,
                      mood: _busy
                          ? GsMood.thinking
                          : _step == CardStep.ready
                          ? GsMood.celebrating
                          : _note != null
                          ? GsMood.worried
                          : GsMood.happy,
                      reduced: reduced,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // five steps, five small drops filling as you go
    final progress = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 5; i++)
          AnimatedContainer(
            duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 260),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _step.index ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i <= _step.index || _step == CardStep.ready ? AdColors.vermilion : AdColors.line,
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
          ),
      ],
    );

    final body = KeyedSubtree(
      key: ValueKey(_step),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headline(CardCopy.headline(_step)),
          const SizedBox(height: 10),
          Text(CardCopy.lede(_step, teen: widget.teen), style: KpType.why),
          SizedBox(height: short ? 14 : 20),
          ..._input(room),
        ],
      ),
    );

    final skip = switch (_step) {
      CardStep.blood => CardCopy.skipBlood,
      CardStep.allergies || CardStep.conditions => CardCopy.skipList,
      CardStep.contacts => CardCopy.skipContacts,
      CardStep.colour || CardStep.ready => null,
    };
    final action = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PrimaryButton(
          label: switch (_step) {
            CardStep.colour => CardCopy.save,
            _ => CardCopy.next,
          },
          busyLabel: CardCopy.saving,
          loading: _busy,
          onPressed: _step == CardStep.blood && _card.blood == null ? null : _continue,
        ),
        if (skip != null) ...[
          const SizedBox(height: 4),
          Center(
            child: TextLinkButton(label: skip, onTap: _skip),
          ),
        ],
      ],
    );

    return Stack(
      children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: route, curve: const Interval(.6, 1)),
            child: const ColoredBox(color: AdColors.paper),
          ),
        ),
        SingleChildScrollView(
          controller: _scroll,
          child: Stack(
            children: [
              Positioned(
                top: safeTop,
                left: 0,
                right: 0,
                child: Toran(time: _clock, reduced: reduced),
              ),
              FillColumn(
                minHeight: height,
                top: Padding(
                  padding: EdgeInsets.fromLTRB(AdSpace.side, safeTop + 46, AdSpace.side, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: hero),
                      SizedBox(height: short ? 12 : 16),
                      ExcludeSemantics(child: progress),
                      SizedBox(height: short ? 14 : 20),
                      AnimatedSwitcher(
                        duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 380),
                        switchInCurve: const Interval(.3, 1, curve: Curves.easeOutCubic),
                        switchOutCurve: const Interval(.6, 1),
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(begin: const Offset(.08, 0), end: Offset.zero).animate(a),
                            child: child,
                          ),
                        ),
                        layoutBuilder: (current, previous) =>
                            Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
                        child: body,
                      ),
                    ],
                  ),
                ),
                bottom: SizedBox(height: _dockHeight + 8),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DockedAction(
            key: _dockKey,
            route: route,
            reduced: reduced,
            hidden: false,
            bottomPad: math.max(20, mq.padding.bottom),
            note: _note,
            child: AnimatedSwitcher(
              duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 300),
              switchInCurve: const Interval(.4, 1, curve: Curves.easeOutCubic),
              switchOutCurve: const Interval(.6, 1),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
              child: KeyedSubtree(
                key: ValueKey('${_step.name}${skip != null}'),
                child: SizedBox(width: double.infinity, child: action),
              ),
            ),
          ),
        ),
        if (_words) ...[
          Positioned.fill(
            child: FadeTransition(
              opacity: _sheet,
              child: GestureDetector(
                onTap: _closeWords,
                child: const ColoredBox(color: AdColors.scrim),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: mq.viewInsets.bottom,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: _sheet, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
              child: WordsSheet(
                time: _clock,
                reduced: reduced,
                bottomPad: math.max(20, mq.viewInsets.bottom > 0 ? 16 : mq.padding.bottom),
                onApply: _applyHeard,
                onClose: _closeWords,
              ),
            ),
          ),
        ],
        if (_petalsAt != null && !reduced)
          Positioned.fill(
            child: IgnorePointer(
              child: PetalBurst(
                time: _clock,
                firedAt: _petalsAt,
                origin: Offset(width / 2, safeTop + 46 + 30 + CardStage.heightFor(cardWidth) / 2),
              ),
            ),
          ),
      ],
    );
  }

  /// What you answer with, for this step.
  List<Widget> _input(double room) {
    switch (_step) {
      case CardStep.blood:
        final gap = (room - 4 * 64) / 3;
        return [
          // with the assistant turned off in You, there's nothing to ask (YOU-08)
          if (!ref.read(launchStoreProvider).assistantOff) ...[
            SayItPill(time: _clock, reduced: _reduced, onTap: _openWords),
            const SizedBox(height: 18),
          ],
          Wrap(
            spacing: gap,
            runSpacing: 10,
            children: [
              for (final b in BloodGroup.values)
                DropToken(
                  group: b,
                  on: _card.blood == b,
                  onTap: () => _set(_card.copyWith(blood: b)),
                ),
            ],
          ),
        ];
      case CardStep.allergies || CardStep.conditions:
        final allergies = _step == CardStep.allergies;
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: NameField(
                  controller: _item,
                  focusNode: _itemFocus,
                  label: allergies ? CardCopy.allergyLabel : CardCopy.conditionLabel,
                  placeholder: allergies ? CardCopy.allergyHint : CardCopy.conditionHint,
                  autofill: '',
                  action: TextInputAction.done,
                  onChanged: (_) => setState(() => _note = null),
                  onSubmitted: (_) {
                    _addItem();
                    _itemFocus.requestFocus();
                  },
                ),
              ),
              const SizedBox(width: 10),
              _AddButton(label: CardCopy.add, onTap: _addItem),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final x in _list)
                _Sticker(key: ValueKey(x), text: x, onRemove: () => _setList([..._list.where((y) => y != x)])),
            ],
          ),
        ];
      case CardStep.contacts:
        return [
          for (final p in _card.contacts)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ContactRow(
                contact: p,
                onRemove: () => _set(_card.copyWith(contacts: [..._card.contacts.where((c) => c != p)])),
              ),
            ),
          if (_card.contacts.length < EmergencyCard.maxContacts) ...[
            if (_card.contacts.isNotEmpty) const SizedBox(height: 8),
            Text(CardCopy.relationLabel, style: KpType.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in Relation.values)
                  _RelationChip(
                    label: r.label,
                    on: _relation == r,
                    onTap: () => setState(() => _relation = _relation == r ? null : r),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            NameField(
              controller: _name,
              focusNode: _nameFocus,
              label: CardCopy.nameLabel,
              placeholder: CardCopy.nameHint,
              autofill: 'name',
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _phoneFocus.requestFocus(),
            ),
            const SizedBox(height: 14),
            PhoneField(
              controller: _phone,
              focusNode: _phoneFocus,
              validHelp: CardCopy.numberHelp,
              onChanged: (p) => setState(() => _phoneParse = p),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: CardCopy.addContact,
              tone: ButtonTone.outline,
              onPressed: _contactReady ? _addContact : null,
            ),
          ],
        ];
      case CardStep.colour:
        return [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final c in CardColour.values)
                ColourSwatch(
                  colour: c,
                  on: _card.colour == c,
                  onTap: () => _set(_card.copyWith(colour: c)),
                ),
            ],
          ),
        ];
      case CardStep.ready:
        return const [];
    }
  }
}

/// The round "+" beside a list's field.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: AdColors.ink, borderRadius: BorderRadius.all(Radius.circular(18))),
        child: const CustomPaint(size: Size.square(22), painter: _PlusPainter()),
      ),
    ),
  );
}

class _PlusPainter extends CustomPainter {
  const _PlusPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = AdColors.paper;
    canvas
      ..drawLine(Offset(size.width / 2, 2), Offset(size.width / 2, size.height - 2), p)
      ..drawLine(Offset(2, size.height / 2), Offset(size.width - 2, size.height / 2), p);
  }

  @override
  bool shouldRepaint(_PlusPainter old) => false;
}

/// Something added to a list: a sticker with a die-cut white edge, tilted a little, with a cross to take it off.
class _Sticker extends StatelessWidget {
  const _Sticker({super.key, required this.text, required this.onRemove});
  final String text;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final tilt = ((text.hashCode % 7) - 3) * .012;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduced ? const Duration(microseconds: 1) : const Duration(milliseconds: 380),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Transform.scale(scale: .6 + .4 * v, child: child),
      child: Transform.rotate(
        angle: tilt,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
          decoration: BoxDecoration(
            color: AdColors.noteFill,
            borderRadius: const BorderRadius.all(Radius.circular(22)),
            border: Border.all(color: AdColors.white, width: 3),
            boxShadow: const [BoxShadow(color: AdColors.stickerShadow, blurRadius: 5, offset: Offset(0, 2))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(text, style: KpType.toggleTitle)),
              Semantics(
                button: true,
                label: CardCopy.remove(text),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRemove,
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: CustomPaint(size: Size.square(12), painter: _CrossPainter()),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CrossPainter extends CustomPainter {
  const _CrossPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = AdColors.ink;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, size.height), p)
      ..drawLine(Offset(size.width, 0), Offset(0, size.height), p);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => false;
}

/// Who they are to you: a pill that turns ink when picked.
class _RelationChip extends StatelessWidget {
  const _RelationChip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quick = MediaQuery.disableAnimationsOf(context)
        ? const Duration(microseconds: 1)
        : const Duration(milliseconds: 180);
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: quick,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: on ? AdColors.ink : AdColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            border: Border.all(color: on ? AdColors.ink : AdColors.fieldBorder, width: 1.5),
          ),
          child: Text(label, style: KpType.toggleTitle.copyWith(color: on ? AdColors.paper : AdColors.ink)),
        ),
      ),
    );
  }
}

/// Someone on the card: their name and who they are, the number, a cross to take them off.
class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact, required this.onRemove});
  final CardContact contact;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
    decoration: BoxDecoration(
      color: AdColors.white,
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      border: Border.all(color: AdColors.line, width: 1.5),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${contact.name} · ${contact.relation.label}', style: KpType.rowTitle),
              Text(contact.printed, style: KpType.rowSub),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: CardCopy.remove(contact.name),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRemove,
            child: const SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: CustomPaint(size: Size.square(12), painter: _CrossPainter()),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
