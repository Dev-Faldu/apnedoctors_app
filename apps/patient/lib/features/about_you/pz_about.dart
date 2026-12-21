import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../../core/porcelain/porcelain.dart';
import '../../core/porcelain/riso_icon.dart';
import '../../core/porcelain/scaffolds.dart';
import '../../core/porcelain/wheel.dart';
import '../../core/porcelain/widgets.dart';
import '../../shared/safety_screen.dart';
import '../../shared/step_pace.dart';
import '../../shared/widgets/living_a.dart';
import '../launch/launch_store.dart';
import '../space/space.dart' show SpaceCopy;
import 'basics.dart';
import 'helpline.dart';
import 'short_name.dart';

/// Every word on About you and See you at 13.
abstract final class PzAboutCopy {
  // G7 · your name (board SignName)
  static const nameQuestion = 'What should we call you?';
  static const nameLine = 'Your first name is enough.';
  static const nameField = 'Your name';
  static const greets = 'How Today will greet you';
  static const tomorrow = 'Tomorrow morning';
  static const goodMorning = 'Good morning';
  static String greeting(String called) => called.isEmpty ? goodMorning : '$goodMorning, $called';
  static String callYou(String called) => 'We’ll call you $called.';
  static const change = 'Change';
  static String whichOne(String a, String b) => '$a or $b?';
  static const notLetters = 'Use letters for your name.';
  static const notReal = 'Use your real name. It goes on your doctor’s papers.';
  static const tooLong = 'That’s longer than we can keep. Use a shorter form of your name.';
  static const screened = 'When you’re ready, type the name you’d like us to use.';
  static String call(String n) => 'Call $n';

  // BM · born (board SignBorn)
  static const birthQuestion = 'When were you born?';
  static const birthLine = 'Month and year. It keeps your care right for your age.';
  static const month = 'Birth month';
  static const year = 'Birth year';
  static const thirteen = 'ApneDoctors is for 13 and up. If you’re 13 to 17, a parent says okay first.';
  static const future = 'That date hasn’t happened yet.';
  static const thisYear = 'That’s this year. Pick the year you were born.';
  static const onlyAge = 'Only know your age?';
  static const locked = 'Your birth date is already saved, so it can’t change here. Our support team can fix it.';
  static const under18 = 'For anyone under 18 we need the birth month and year, so we can follow the law on consent.';

  // only your age (adults, GI-46)
  static const ageQuestion = 'About how old are you?';
  static const ageLine = 'No birth certificate? That’s okay. A close number is enough.';
  static const ageWheel = 'Your age';
  static String estimate(int n) => 'Doctors will see “about $n”, so they know it’s an estimate.';
  static const useMonth = 'Under 18? Use your birth month and year';

  // the confirm sheet (GI-42, BM-02, BM-03)
  static String confirmBirth(int month, int year) => 'Born in ${monthNames[month - 1]} $year?';
  static String confirmAge(int age) => 'About $age?';
  static String makesYou(int n) => 'That makes you $n.';
  static const over100 = 'That’s over 100. Is that right? Check the year once more.';
  static const confirmWhy =
      'You can’t change this later, so every doctor sees the right age. If it’s wrong, our support team can fix it.';
  static const yes = 'Yes, that’s right';
  static const changeIt = 'Change it';
  static const checking = 'Checking';

  // GN · gender
  static const genderQuestion = 'Which fits you best?';
  static const otherGenders = 'Other options';
  static const genderLine = 'This only decides which private space we offer you. Only you and your doctors see it.';

  static const next = 'Next';
  static const saving = 'Saving';
  static const saved = 'Saved';
  static const slow = 'This is taking longer than usual.';

  // G12 · under 13
  static const seeYou = 'See you at 13';
  static const seeYouLine =
      'ApneDoctors is for people 13 and up. Until then, a parent can add you to their family here and book care for you.';
  static const showGrownUp = 'Show a grown-up';
  static const grownUpTitle = 'For a grown-up';
  static const grownUpLine =
      'They’re under 13, so they can’t have an account of their own yet. In your own ApneDoctors, add them as a family '
      'member when you book, and you can look after their care.';
  static const talk = 'Want to talk to someone?';
  static const childline = 'Childline, free, any time';
  static const childlineNumber = '1098';
}

/// What About you hands to the screen after it.
class AboutHandOff {
  const AboutHandOff({this.firstName = '', this.age});

  /// The short name as saved ("Priya"), for a teen's message to their parent and Welcome back.
  final String firstName;

  /// The age as saved (a teen's request says "You're 15").
  final int? age;
}

enum AboutStep { name, birth, age, gender }

/// G7 your name, BM born, GN gender, in Porcelain (boards SignName and SignBorn; 6a), as three flow steps on one
/// screen. Signed in already, so the first step has no way back.
///
/// - The name: one field for the whole name; the short-name rule shows how Today will greet you, says "We'll call you
///   Priya" with Change when it shortened something, and asks "Mary or Mary Ann?" when it can't tell (G7). Letters in
///   any script (G7-01, G7-02); 40 each for the short name and the rest (G7-03); a crisis or abuse phrase gets real help
///   and is never shown back (G7-04); a stand-in name ("Test User") or an abuse word asks for your real name (G7-05).
/// - Born: a month wheel and a year wheel, the 13+ note; "Only know your age?" for adults (GI-46). Next asks "Born in
///   March 2005?" on a sheet, because it can't change later (GI-42); over 100 asks once more (BM-02); closing the sheet
///   saves nothing (BM-03). Ages are counted in India's time; 13 from the first of the birthday month (BM-01).
/// - Under 13: only the birth date goes to the server, which keeps nothing; the account waits 24 h and this phone 7
///   days; See you at 13 (G12, GI-41).
/// - Gender: Woman and Man, with Transgender and "I'd rather not say" under "Other options"; white capsules that fill
///   lilac when chosen, a warm line for each; it only decides which private space
///   is offered (GN).
/// - Everything is saved at once by `public.set_basics`, which checks every rule again. What's typed is kept on the
///   phone until then (GI-05, GI-64).
class PzAboutScreen extends ConsumerStatefulWidget {
  const PzAboutScreen({super.key, this.draft, this.onDone, this.onTooYoung});

  /// What was typed before the app was closed.
  final BasicsDraft? draft;

  /// Saved; the next onboarding step follows (your rules, or a parent's yes for a teen).
  final void Function(Saved saved, AboutHandOff handOff)? onDone;

  /// Under 13: nothing is kept and this phone waits 7 days. Default: See you at 13 replaces this screen.
  final VoidCallback? onTooYoung;

  @override
  ConsumerState<PzAboutScreen> createState() => _PzAboutScreenState();
}

class _PzAboutScreenState extends ConsumerState<PzAboutScreen> with StepPace {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();

  late AboutStep _step;
  late final DateTime _today = istToday(clock.now());
  String? _called; // the short name picked when the rule asked or Change was tapped
  bool _choosing = false;
  int _month = 3;
  late int _year = _today.year - 22;
  bool _ageOnly = false;
  int _age = 30;
  Gender? _gender;

  /// "Other options" opened on the gender step.
  var _otherGenders = false;
  bool _over100 = false;

  bool _checking = false;
  bool _saving = false;
  bool _savedBeat = false;
  bool _slow = false;
  bool _tooYoung = false;
  String? _note; // a failure, above Next
  String? _birthNote; // the server turned the birth date down (GI-42, GI-46)

  Timer? _slowTimer;
  Timer? _draftTimer;
  Animation<double>? _route;
  bool _focusedOnce = false;

  @override
  void initState() {
    super.initState();
    final d = widget.draft;
    if (d != null) {
      _name.text = [d.first, d.last].where((x) => x.trim().isNotEmpty).join(' ');
      _called = d.called;
      if (d.month != null) _month = d.month!.clamp(1, 12);
      if (d.year != null) _year = d.year!.clamp(_today.year - AgeRules.oldest, _today.year);
      _ageOnly = d.ageOnly;
      if (d.age != null) _age = d.age!.clamp(AgeRules.estimateFrom, AgeRules.oldest);
      _gender = d.gender;
    }
    final named = _nameReady;
    _step = switch (d?.step) {
      'birth' when named => AboutStep.birth,
      'age' when named => AboutStep.age,
      // the birth date was never confirmed before the app closed: back to it
      'gender' when named => _ageOnly ? AboutStep.age : AboutStep.birth,
      _ => AboutStep.name,
    };
    _name.addListener(_typed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the keyboard comes up once the page has arrived
    final route = ModalRoute.of(context)?.animation;
    if (_focusedOnce || (route != null && route == _route)) return;
    _route?.removeStatusListener(_arrived);
    _route = route;
    if (route == null || route.isCompleted) {
      _focusSoon();
    } else {
      route.addStatusListener(_arrived);
    }
  }

  void _arrived(AnimationStatus s) {
    if (s == AnimationStatus.completed) _focusSoon();
  }

  void _focusSoon() {
    if (_focusedOnce) return;
    _focusedOnce = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _step == AboutStep.name) _nameFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _route?.removeStatusListener(_arrived);
    _slowTimer?.cancel();
    _draftTimer?.cancel();
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  // ---- the name -------------------------------------------------------------------------------------------------

  ShortName get _short => ShortNames.of(_name.text, picked: _called);

  /// G7-04: a crisis or abuse phrase typed as a name gets help, never an echo.
  Screened? get _screened => _name.text.trim().isEmpty ? null : screenText(_name.text);

  /// What's wrong with the name, in words (G7-02, G7-03).
  String? get _nameProblem {
    if (_name.text.trim().isEmpty || _screened != null) return null;
    if (!NameRules.letters(_name.text)) return PzAboutCopy.notLetters;
    if (NameRules.notReal(_name.text)) return PzAboutCopy.notReal;
    if (!_short.fits) return PzAboutCopy.tooLong;
    return null;
  }

  bool get _nameReady =>
      NameRules.letters(_name.text) &&
      !NameRules.notReal(_name.text) &&
      _screened == null &&
      _short.fits &&
      _short.called.isNotEmpty;

  void _typed() {
    if (mounted) setState(() {});
    _keepDraft();
  }

  void _pick(String called) {
    HapticFeedback.selectionClick();
    setState(() {
      _called = called;
      _choosing = false;
    });
    _keepDraft();
  }

  // ---- born -----------------------------------------------------------------------------------------------------

  Birth get _birth => _ageOnly ? AgeOnly(_age) : BirthMonth(_year, _month);
  int get _years => ageFrom(_birth, _today);
  BirthCheck get _birthCheck => checkBirth(BirthMonth(_year, _month), _today);

  int get _firstYear => _today.year - AgeRules.oldest;

  // ---- the draft (GI-05, GI-64) ------------------------------------------------------------------------------------

  void _keepDraft() {
    if (_tooYoung || _savedBeat) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 250), () {
      // saved, or under 13, since this was scheduled: nothing is kept
      if (!mounted || _tooYoung || _savedBeat) return;
      ref
          .read(launchStoreProvider)
          .setBasicsDraft(
            BasicsDraft(
              step: _step.name,
              first: _name.text,
              month: _month,
              year: _year,
              ageOnly: _ageOnly,
              age: _age,
              gender: _gender,
              called: _called,
            ).toJson(),
          );
    });
  }

  // ---- moving between steps -------------------------------------------------------------------------------------

  void _go(AboutStep next) {
    if (next == _step) return;
    FocusManager.instance.primaryFocus?.unfocus();
    stepMoved();
    setState(() {
      _step = next;
      _note = null;
      _choosing = false;
    });
    _keepDraft();
  }

  bool get _busy => _checking || _saving || _savedBeat;

  VoidCallback? get _back => switch (_step) {
    AboutStep.name => null,
    AboutStep.birth || AboutStep.age => () => _busy ? null : _go(AboutStep.name),
    AboutStep.gender => () => _busy ? null : _go(_ageOnly ? AboutStep.age : AboutStep.birth),
  };

  void _next() {
    // a quick double tap moves one step, never two (J-13)
    if (_busy || stepSettling || _asking) return;
    switch (_step) {
      case AboutStep.name:
        if (_nameReady) _go(_ageOnly ? AboutStep.age : AboutStep.birth);
      case AboutStep.birth:
        if (_birthCheck == BirthCheck.ok) unawaited(_confirm());
      case AboutStep.age:
        unawaited(_confirm());
      case AboutStep.gender:
        unawaited(_save());
    }
  }

  void _useAgeOnly() {
    setState(() {
      _ageOnly = true;
      _birthNote = null;
    });
    _go(AboutStep.age);
  }

  void _useBirthMonth({String? note}) {
    setState(() {
      _ageOnly = false;
      _birthNote = note;
    });
    _go(AboutStep.birth);
  }

  // ---- the confirm sheet ------------------------------------------------------------------------------------------

  /// The sheet that asks is open: it opens once (J-13).
  bool _asking = false;

  Future<void> _confirm() async {
    if (_asking) return;
    _asking = true;
    final years = _years;
    final title = switch (_birth) {
      BirthMonth(:final month, :final year) => PzAboutCopy.confirmBirth(month, year),
      AgeOnly(:final age) => PzAboutCopy.confirmAge(age),
    };
    final yes = await showPorcelainSheet<bool>(
      context,
      title: title,
      builder: (context) => _ConfirmSheet(years: years, over100: years > AgeRules.confirmAbove),
    );
    _asking = false;
    // BM-03: closed without a yes, nothing is saved
    if (yes != true || !mounted) return;
    if (years < AgeRules.minimum) return _under13();
    setState(() => _over100 = years > AgeRules.confirmAbove);
    _go(AboutStep.gender);
  }

  /// GI-41: only the birth date goes to the server, which keeps nothing and makes the account wait.
  Future<void> _under13() async {
    setState(() => _checking = true);
    final r = await ref.read(basicsSaverProvider).save(Basics.birthOnly(_birth));
    if (!mounted) return;
    setState(() => _checking = false);
    if (r case SaveRefused(kind: Refusal.nameNeeded || Refusal.genderNeeded)) {
      // the server counts 13 or more (this phone's clock is off, GI-54): carry on
      _go(AboutStep.gender);
      return;
    }
    // anything else, even no network: this phone stops here
    await _stopHere();
  }

  Future<void> _stopHere() async {
    final store = ref.read(launchStoreProvider);
    _draftTimer?.cancel();
    setState(() => _tooYoung = true);
    await store.setUnder13Until(clock.now().add(const Duration(days: 7)));
    await store.setBasicsDraft(null);
    await store.setOnboardingStep(null);
    unawaited(ref.read(basicsSaverProvider).signOut());
    if (!mounted) return;
    // nothing about the child stays on the screen either
    _name.clear();
    _gender = null;
    widget.onTooYoung?.call();
    if (mounted) setState(() {});
  }

  // ---- saving -------------------------------------------------------------------------------------------------------

  Future<void> _save() async {
    final g = _gender;
    final short = _short;
    if (g == null || _saving) return;
    setState(() {
      _saving = true;
      _slow = false;
      _note = null;
    });
    _slowTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _saving) setState(() => _slow = true);
    });
    final r = await ref
        .read(basicsSaverProvider)
        .save(
          Basics(firstName: short.called, lastName: short.rest, gender: g, birth: _birth, confirmOver100: _over100),
        );
    _slowTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _slow = false;
    });
    switch (r) {
      case Saved():
        _draftTimer?.cancel();
        setState(() => _savedBeat = true);
        HapticFeedback.mediumImpact();
        final store = ref.read(launchStoreProvider);
        await store.setBasicsDraft(null);
        await store.setOnboardingStep(r.nextStep);
        await store.setSavedBasics(
          jsonEncode({
            'first': short.called,
            'full': [short.called, short.rest].where((p) => p.trim().isNotEmpty).join(' '),
            'gender': g.server,
            'teen': r.teen,
            if (_birth case BirthMonth(:final year, :final month)) 'birth': '$year-${month.toString().padLeft(2, '0')}',
            'age': _years,
          }),
        );
        // a beat of "Saved" on the capsule, then on
        await Future<void>.delayed(const Duration(milliseconds: 450));
        if (!mounted) return;
        widget.onDone?.call(r, AboutHandOff(firstName: short.called, age: _years));
      case TooYoung():
        await _stopHere();
      case SaveRefused(:final kind):
        switch (kind) {
          case Refusal.nameNeeded:
            _go(AboutStep.name);
          case Refusal.genderNeeded:
            setState(() => _gender = null);
          case Refusal.birthInvalid:
            _useBirthMonth(note: PzAboutCopy.future);
          case Refusal.exactBirthNeeded:
            _useBirthMonth(note: PzAboutCopy.under18);
          case Refusal.birthLocked:
            _go(_ageOnly ? AboutStep.age : AboutStep.birth);
            setState(() => _birthNote = PzAboutCopy.locked);
          case Refusal.confirmAge:
            unawaited(_confirm());
        }
      case SaveFailed(:final message):
        setState(() => _note = message);
    }
  }

  // ---- layout -------------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_tooYoung && widget.onTooYoung == null) return const PzSeeYouAt13();
    final (question, line, body, ready) = switch (_step) {
      AboutStep.name => (PzAboutCopy.nameQuestion, PzAboutCopy.nameLine, _nameBody(), _nameReady),
      AboutStep.birth => (PzAboutCopy.birthQuestion, PzAboutCopy.birthLine, _birthBody(), _birthCheck == BirthCheck.ok),
      AboutStep.age => (PzAboutCopy.ageQuestion, PzAboutCopy.ageLine, _ageBody(), true),
      AboutStep.gender => (PzAboutCopy.genderQuestion, PzAboutCopy.genderLine, _genderBody(), _gender != null),
    };
    final Widget action = _savedBeat
        ? CapsuleButton(label: PzAboutCopy.saved, icon: RisoGlyph.check, large: true, expand: true, onPressed: () {})
        : _saving
        ? CapsuleButton(label: PzAboutCopy.saving, large: true, expand: true, onPressed: () {})
        : _checking
        ? CapsuleButton(label: PzAboutCopy.checking, large: true, expand: true, onPressed: () {})
        : CapsuleButton(label: PzAboutCopy.next, large: true, expand: true, onPressed: ready ? _next : null);
    final note = _slow ? PzAboutCopy.slow : _note;
    return FlowStepScaffold(
      page: _step,
      onBack: _back,
      step: switch (_step) {
        AboutStep.name => 2,
        AboutStep.birth || AboutStep.age => 3,
        AboutStep.gender => 4,
      },
      total: 5,
      question: question,
      line: line,
      body: body,
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Line(text: note, bad: _note != null && !_slow, key: const ValueKey('about-note'), bottom: 10),
          action,
        ],
      ),
    );
  }

  Widget _nameBody() {
    final short = _short;
    final help = _screened;
    final problem = _nameProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NameCard(controller: _name, focusNode: _nameFocus, bad: problem != null, onSubmitted: _next),
        _Line(text: problem ?? (help == null ? null : PzAboutCopy.screened), bad: problem != null, top: 10),
        const SizedBox(height: 30),
        _Switch(
          child: help != null
              ? _HelpCard(key: const ValueKey('help'), screened: help)
              : Column(
                  key: const ValueKey('greets'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 10),
                      child: Text(
                        PzAboutCopy.greets,
                        style: PorcelainText.caption.copyWith(color: Porcelain.of(context).colors.muted),
                      ),
                    ),
                    _GreetingCard(
                      short: problem == null ? short : const ShortName(called: '', rest: ''),
                      choosing: _choosing,
                      onChange: () => setState(() => _choosing = true),
                      onPick: _pick,
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _birthBody() {
    final c = Porcelain.of(context).colors;
    final rows = MediaQuery.sizeOf(context).height < 700 ? 3 : 5;
    final check = _birthCheck;
    final problem = switch (check) {
      BirthCheck.future => PzAboutCopy.future,
      BirthCheck.thisYear => PzAboutCopy.thisYear,
      BirthCheck.ok => null,
    };
    final noteText = problem ?? _birthNote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: WheelPicker(
                count: 12,
                selected: _month - 1,
                label: (i) => monthNames[i],
                semanticLabel: PzAboutCopy.month,
                rows: rows,
                onChanged: (i) {
                  setState(() {
                    _month = i + 1;
                    _birthNote = null;
                  });
                  _keepDraft();
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WheelPicker(
                count: AgeRules.oldest + 1,
                selected: _year - _firstYear,
                label: (i) => '${_firstYear + i}',
                semanticLabel: PzAboutCopy.year,
                rows: rows,
                tabular: true,
                onChanged: (i) {
                  setState(() {
                    _year = _firstYear + i;
                    _birthNote = null;
                  });
                  _keepDraft();
                },
              ),
            ),
          ],
        ),
        _Line(text: noteText, bad: noteText != null, top: 12, key: const ValueKey('birth-line')),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: c.stack1, borderRadius: BorderRadius.circular(20)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: RisoIcon(RisoGlyph.lock, size: 18, color: c.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(PzAboutCopy.thirteen, style: PorcelainText.label.copyWith(color: c.muted)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextLink(label: PzAboutCopy.onlyAge, onPressed: _busy ? null : _useAgeOnly),
        ),
      ],
    );
  }

  Widget _ageBody() {
    final c = Porcelain.of(context).colors;
    final rows = MediaQuery.sizeOf(context).height < 700 ? 3 : 5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: WheelPicker(
              count: AgeRules.oldest - AgeRules.estimateFrom + 1,
              selected: _age - AgeRules.estimateFrom,
              label: (i) => '${AgeRules.estimateFrom + i}',
              semanticLabel: PzAboutCopy.ageWheel,
              rows: rows,
              tabular: true,
              onChanged: (i) {
                setState(() => _age = AgeRules.estimateFrom + i);
                _keepDraft();
              },
            ),
          ),
        ),
        _Line(text: _birthNote, bad: _birthNote != null, top: 12, key: const ValueKey('age-line')),
        const SizedBox(height: 14),
        Text(PzAboutCopy.estimate(_age), style: PorcelainText.sub.copyWith(color: c.muted)),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextLink(label: PzAboutCopy.useMonth, onPressed: _busy ? null : _useBirthMonth),
        ),
      ],
    );
  }

  /// Woman and Man first; "Other options" opens Transgender and "I'd rather not say" (founder, 2026-12-14).
  Widget _genderBody() {
    final c = Porcelain.of(context).colors;
    final g = _gender;
    final open = _otherGenders || g == Gender.another || g == Gender.undisclosed;
    Widget choice(Gender x) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ChoiceCapsule(
        label: x.label,
        selected: g == x,
        onTap: _busy
            ? null
            : () {
                HapticFeedback.selectionClick();
                setState(() => _gender = x);
                _keepDraft();
              },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choice(Gender.woman),
        choice(Gender.man),
        _Switch(
          child: open
              ? Column(
                  key: const ValueKey('more'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [choice(Gender.another), choice(Gender.undisclosed)],
                )
              : Align(
                  key: const ValueKey('link'),
                  alignment: Alignment.centerLeft,
                  child: TextLink(
                    label: PzAboutCopy.otherGenders,
                    onPressed: _busy ? null : () => setState(() => _otherGenders = true),
                  ),
                ),
        ),
        const SizedBox(height: 4),
        _Switch(
          child: g == null
              ? const SizedBox(key: ValueKey('none'), width: double.infinity)
              : Semantics(
                  key: ValueKey(g),
                  liveRegion: true,
                  child: Text(
                    SpaceCopy.genderNote(g.server),
                    style: PorcelainText.body.copyWith(color: c.ink, fontWeight: FontWeight.w500),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Fades between two children and lets the height follow.
class _Switch extends StatelessWidget {
  const _Switch({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    return AnimatedSize(
      duration: quick,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: quick,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final p in previous) Positioned(left: 0, right: 0, top: 0, child: p),
            ?current,
          ],
        ),
        child: child,
      ),
    );
  }
}

/// A live line: what's wrong, in words, with an error dot (never a red field alone), or a calm note.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.text, this.bad = false, this.top = 0, this.bottom = 0});

  final String? text;
  final bool bad;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final t = text;
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    return AnimatedSize(
      duration: quick,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: t == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: EdgeInsets.only(top: top, bottom: bottom, left: 4),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (bad) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: c.errorDeep, shape: BoxShape.circle),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(t, style: PorcelainText.sub.copyWith(color: bad ? c.errorDeep : c.muted)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// The name in one white card (64 px, radius 20): `hairline-strong`, ink while typing, `error-deep` when the line
/// names a problem.
class _NameCard extends StatelessWidget {
  const _NameCard({required this.controller, required this.focusNode, required this.bad, required this.onSubmitted});

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool bad;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final quick = porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1);
    return ListenableBuilder(
      listenable: focusNode,
      builder: (context, _) {
        final focused = focusNode.hasFocus;
        final ring = bad
            ? c.errorDeep
            : focused
            ? c.ink
            : c.hairlineStrong;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: focusNode.requestFocus,
          child: AnimatedContainer(
            duration: quick,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ring, width: focused || bad ? 1.5 : 1),
              boxShadow: p.shadows.floatCard,
            ),
            child: Semantics(
              label: PzAboutCopy.nameField,
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.name],
                  inputFormatters: [LengthLimitingTextInputFormatter(ShortNames.fieldMax)],
                  style: PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                  cursorColor: c.ink,
                  cursorWidth: 2,
                  cursorRadius: const Radius.circular(1),
                  maxLines: null,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: PzAboutCopy.nameField,
                    hintStyle: PorcelainText.title.copyWith(color: c.faint, fontWeight: FontWeight.w500),
                  ),
                  onSubmitted: (_) => onSubmitted(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// How Today will greet you: a floating card, "Tomorrow morning", "Good morning, Priya"; and, when the rule shortened
/// the name, "We'll call you Priya." with Change, or, when it can't tell, "Mary or Mary Ann?" with both as capsules.
class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.short, required this.choosing, required this.onChange, required this.onPick});

  final ShortName short;
  final bool choosing;
  final VoidCallback onChange;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final asking = short.asks && short.called.isEmpty;
    final showChoices = asking || (choosing && short.shortened);
    final choices = asking ? short.choices.take(2).toList() : short.choices;
    return Drift(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.card),
          border: Border.all(color: c.hairline),
          boxShadow: p.shadows.floatHero,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                RisoIcon(RisoGlyph.today, size: 18, alive: true),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(PzAboutCopy.tomorrow, style: PorcelainText.label.copyWith(color: c.muted)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                PzAboutCopy.greeting(short.called),
                key: const ValueKey('greeting'),
                style: PorcelainText.greeting.copyWith(fontSize: 28, height: 34 / 28, letterSpacing: -1, color: c.ink),
              ),
            ),
            if (showChoices || short.shortened) ...[
              const SizedBox(height: 14),
              Container(height: 1, color: c.hairline),
              const SizedBox(height: 12),
              if (asking)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    PzAboutCopy.whichOne(choices[0], choices[1]),
                    style: PorcelainText.row.copyWith(color: c.ink),
                  ),
                ),
              if (showChoices)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final x in choices)
                      ChoiceCapsule(label: x, selected: x == short.called, expand: false, onTap: () => onPick(x)),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(PzAboutCopy.callYou(short.called), style: PorcelainText.sub.copyWith(color: c.muted)),
                    ),
                    TextLink(label: PzAboutCopy.change, onPressed: onChange),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// G7-04: what someone typed as their name was a cry for help. The same human-written reply as the server's, with
/// the numbers to call; what they typed is never shown back.
class _HelpCard extends ConsumerWidget {
  const _HelpCard({super.key, required this.screened});

  final Screened screened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Porcelain.of(context).colors;
    return PorcelainCard(
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(screened.reply, style: PorcelainText.body.copyWith(color: c.ink)),
          ),
          const SizedBox(height: 16),
          for (final (i, n) in screened.calls.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            CapsuleButton(
              label: PzAboutCopy.call(n),
              icon: RisoGlyph.phone,
              tone: i == 0 ? CapsuleTone.ink : CapsuleTone.white,
              expand: true,
              onPressed: () => ref.read(diallerProvider)(n),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Born in March 2005? That makes you 21." Yes pops true; Change it or closing it saves nothing (BM-03).
class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({required this.years, required this.over100});

  final int years;
  final bool over100;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(PzAboutCopy.makesYou(years), style: PorcelainText.headline.copyWith(color: c.ink)),
        if (over100) ...[
          const SizedBox(height: 8),
          Text(PzAboutCopy.over100, style: PorcelainText.body.copyWith(color: c.ink)),
        ],
        const SizedBox(height: 8),
        Text(PzAboutCopy.confirmWhy, style: PorcelainText.body.copyWith(color: c.muted)),
        const SizedBox(height: 22),
        CapsuleButton(
          label: PzAboutCopy.yes,
          large: true,
          expand: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 6),
        Center(
          child: TextLink(label: PzAboutCopy.changeIt, onPressed: () => Navigator.of(context).pop(false)),
        ),
      ],
    );
  }
}

/// G12 · under 13, a full moment: calm, no red. The a asleep in a white circle, "See you at 13", one line on why,
/// Childline 1098 a tap away, and a link to show a grown-up what they can do (GI-41). Nothing about the child is kept;
/// this phone waits 7 days, the account 24 hours.
class PzSeeYouAt13 extends ConsumerWidget {
  const PzSeeYouAt13({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return FullMoment(
      hero: Container(
        width: 132,
        height: 132,
        decoration: ShapeDecoration(shape: const CircleBorder(), color: c.card, shadows: p.shadows.floatHero),
        alignment: Alignment.center,
        child: const _SleepingA(),
      ),
      title: PzAboutCopy.seeYou,
      line: PzAboutCopy.seeYouLine,
      actions: [
        _Childline(onCall: () => ref.read(diallerProvider)(PzAboutCopy.childlineNumber)),
        TextLink(
          label: PzAboutCopy.showGrownUp,
          onPressed: () => showPorcelainSheet<void>(
            context,
            title: PzAboutCopy.grownUpTitle,
            builder: (context) => Text(PzAboutCopy.grownUpLine, style: PorcelainText.body.copyWith(color: c.ink)),
          ),
        ),
      ],
    );
  }
}

/// The a, asleep: closed eyes, breathing slowly (still with reduced motion).
class _SleepingA extends StatelessWidget {
  const _SleepingA();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(child: LivingA(mood: AMood.asleep, size: 72));
}

/// "Want to talk to someone? Childline, free, any time. 1098": one white card, tap to call.
class _Childline extends StatelessWidget {
  const _Childline({required this.onCall});

  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final big = MediaQuery.textScalerOf(context).scale(10) / 10 > 1.3;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(PzAboutCopy.talk, style: PorcelainText.row.copyWith(color: c.ink)),
        const SizedBox(height: 2),
        Text(PzAboutCopy.childline, style: PorcelainText.sub.copyWith(color: c.muted)),
        if (big) ...[
          const SizedBox(height: 4),
          Text(PzAboutCopy.childlineNumber, style: PorcelainText.title.copyWith(color: c.ink)),
        ],
      ],
    );
    return Semantics(
      button: true,
      label: '${PzAboutCopy.call('Childline, ${PzAboutCopy.childlineNumber}')}. Free, any time.',
      excludeSemantics: true,
      child: PorcelainCard(
        onTap: onCall,
        padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
        child: Row(
          children: [
            IconCircle(glyph: RisoGlyph.phone, kind: PorcelainKind.later),
            const SizedBox(width: 14),
            Expanded(child: words),
            if (!big) ...[
              const SizedBox(width: 10),
              Text(
                PzAboutCopy.childlineNumber,
                style: PorcelainText.title.copyWith(color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
