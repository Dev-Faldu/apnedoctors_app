// G13–14, ABHA: your records come home. Your papers sit scattered in hospitals and labs, drawn as small sheets drifting
// round an empty, dashed place for your ABHA. Find it by mobile (a code from ABDM; several ABHAs on one number are told
// apart by name and year of birth only, G13-01) or make one with Aadhaar (a code to the number on Aadhaar, which may not
// be the sign-up number, G13-02). The pass lands in the empty place; its address is written on it like a username
// you claim; with your yes the papers fly in one by one and settle behind it, counted. A teen waits for a parent's
// okay (G13-03); ABDM not answering never stops setup (G13-04). The Aadhaar number is checked on the phone (12 digits,
// never 0 or 1 first, UIDAI's Verhoeff check digit) and never kept. The same for everyone, women and men.
// 2026: ABDM counted about 94 crore ABHA numbers by July 2026 and 25 crore OPD registrations through Scan and Register by
// August 2026 (PIB, NHA); sources in deep layer 01.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show InputBorder, InputDecoration, Material, MaterialType, TextField;

import '../../features/get_started/pz_code.dart' show CodeLook, CodeTiles;
import '../kit.dart';
import '../sample.dart';

// ------------------------------------------------------------------------------------------------------------ the rules

const _verhoeffD = [
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
  [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
  [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
  [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
  [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
  [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
  [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
  [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
  [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
  [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
];
const _verhoeffP = [
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
  [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
  [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
  [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
  [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
  [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
  [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
  [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
];

/// UIDAI's check: the last of an Aadhaar number's 12 digits is a Verhoeff check digit, so one wrong digit or two
/// swapped neighbours are caught on the phone, before anything is sent.
bool verhoeffOk(String digits) {
  var c = 0;
  final r = digits.split('').reversed.toList();
  for (var i = 0; i < r.length; i++) {
    c = _verhoeffD[c][_verhoeffP[i % 8][int.parse(r[i])]];
  }
  return c == 0;
}

/// What's wrong with an Aadhaar number, in words; null when it can be sent. Fewer than 12 digits isn't wrong yet, just
/// not finished ([aadhaarProgress] says how far).
String? aadhaarIssue(String digits) {
  if (digits.isEmpty) return null;
  if (digits[0] == '0' || digits[0] == '1') return 'An Aadhaar number never starts with 0 or 1.';
  if (digits.length < 12) return null;
  if (!verhoeffOk(digits)) return 'That isn’t an Aadhaar number. Check the 12 digits.';
  return null;
}

String aadhaarProgress(String digits) => '12 digits. ${digits.length} so far.';

bool aadhaarReady(String digits) => digits.length == 12 && aadhaarIssue(digits) == null;

/// An Aadhaar number grouped as it's printed: "2345 6789 0124".
String aadhaarGrouped(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && i % 4 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

/// ABHA addresses end in this (the sandbox uses @sbx).
const abhaDomain = '@abdm';

/// What's wrong with the part of an ABHA address before [abhaDomain], in words; null when ABDM can be asked if it's
/// free. The rule is the one ABDM's API states, 4 to 32 characters (deep layer 01: to confirm in the sandbox), with at
/// most one dot and one underscore, never first or last.
String? handleIssue(String h) {
  if (h.isEmpty) return null;
  if (!RegExp(r'^[a-z0-9._]*$').hasMatch(h)) return 'Only letters, numbers, a dot or an underscore.';
  if (RegExp(r'^[._]|[._]$').hasMatch(h)) return 'A dot or underscore can’t start or end it.';
  if ('.'.allMatches(h).length > 1 || '_'.allMatches(h).length > 1) return 'One dot and one underscore at most.';
  if (h.length < 4) return 'At least 4 characters.';
  if (h.length > 32) return 'At most 32 characters.';
  return null;
}

bool handleReady(String h) => h.isNotEmpty && handleIssue(h) == null;

/// Free addresses made from the name and the year of birth, the way people make usernames.
List<String> handleIdeas(String fullName, int born) {
  final parts = fullName
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .map((p) => p.replaceAll(RegExp(r'[^a-z0-9]'), ''))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return const [];
  final yy = (born % 100).toString().padLeft(2, '0');
  final first = parts.first, last = parts.length > 1 ? parts.last : null;
  final ideas = <String>[
    if (last != null) ...['$first.$last$yy', '$first$last$born', '$last.$first$yy', '${first}_$last$yy'],
    if (last == null) ...['$first$yy', '$first$born', '$first.$born'],
  ];
  return {
    for (final i in ideas)
      if (handleReady(i)) i,
  }.toList();
}

/// Addresses already taken, in the sample world.
const sampleTakenHandles = {'priya', 'priya.sharma', 'priyasharma', 'priya_sharma', 'sharma.priya'};

// ---------------------------------------------------------------------------------------------------- the sample world

/// An ABHA as its card shows it.
class AbhaPass {
  const AbhaPass({required this.name, required this.born, required this.number, this.handle});

  final String name;
  final int born;

  /// 14 digits, printed 91-4823-7716-3456.
  final String number;

  /// Before [abhaDomain]; none yet on an ABHA just made.
  final String? handle;

  /// Only the first two and the last four, so a family sharing one number never opens someone else's (G13-01).
  String get masked => '${number.substring(0, 2)}-••••-••••-${number.substring(number.length - 4)}';

  AbhaPass withHandle(String h) => AbhaPass(name: name, born: born, number: number, handle: h);
}

const abhaPriya = AbhaPass(name: 'Priya Sharma', born: 2004, number: '91-4823-7716-3456', handle: 'priya.sharma04');
const abhaAsha = AbhaPass(name: 'Asha Sharma', born: 1979, number: '91-6602-1189-7741', handle: 'asha.sharma79');

/// Made today with Aadhaar: no address yet, nothing linked.
const abhaNew = AbhaPass(name: 'Priya Sharma', born: 2004, number: '91-5310-2297-8864');

/// A place that has linked papers to the ABHA, and how many.
class AbhaPlace {
  const AbhaPlace(this.name, this.what, this.papers);

  final String name;
  final String what;
  final int papers;
}

const abhaPlaces = [
  AbhaPlace('Shalby Hospital', 'Visit notes, prescriptions', 6),
  AbhaPlace('Neuberg Supratech', 'Lab reports', 4),
  AbhaPlace('CIMS Hospital', 'An X-ray', 1),
];

const abhaKinds = ['Visit notes', 'Prescriptions', 'Lab reports', 'Scans', 'Discharge papers', 'Vaccines'];
const abhaRanges = ['1 year', '2 years', '5 years', 'Everything'];

/// The sheets drawn in the picture: what each is and which place it came from.
const _sheets = [
  (glyph: RisoGlyph.ticket, place: 0),
  (glyph: RisoGlyph.tube, place: 1),
  (glyph: RisoGlyph.capsule, place: 0),
  (glyph: RisoGlyph.records, place: 2),
  (glyph: RisoGlyph.calendar, place: 1),
];

String papersFrom(int papers, int places) =>
    '$papers ${papers == 1 ? 'paper' : 'papers'} from $places ${places == 1 ? 'place' : 'places'}';

// ------------------------------------------------------------------------------------------------------------ the flow

enum AbhaStep { start, findCode, pick, aadhaar, aadhaarCode, teen, down, handle, records, home, none }

class AbhaFlow extends StatefulWidget {
  const AbhaFlow({
    super.key,
    this.step = AbhaStep.start,
    this.pass,
    this.handle = '',
    this.aadhaar = '',
    this.agreed = false,
  });

  final AbhaStep step;
  final AbhaPass? pass;

  /// What's typed for a new address.
  final String handle;
  final String aadhaar;
  final bool agreed;

  @override
  State<AbhaFlow> createState() => _AbhaFlowState();
}

enum _Check { none, checking, free, taken }

class _AbhaFlowState extends State<AbhaFlow> {
  late AbhaStep _step = widget.step;
  late AbhaPass? _pass = widget.pass;
  late final _handle = TextEditingController(text: widget.handle)..addListener(_handleChanged);
  late final _aadhaar = TextEditingController(text: aadhaarGrouped(widget.aadhaar))..addListener(_redraw);
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  late bool _agreed = widget.agreed;

  /// In the real app, tapped Find or Make: ABDM needs ApneDoctors registered first, so it says so (never a fake code).
  var _soon = false;

  /// Find or Make: in the real app it waits for ABDM, and says so.
  void _choose(AbhaStep s) => LiveWorld.read(context) != null ? setState(() => _soon = true) : _go(s);
  var _codeLook = CodeLook.typing;
  var _check = _Check.none;
  var _stamped = false;
  int? _picked;
  final _places = {0, 1, 2};
  final _kinds = {0, 1, 2, 3, 4, 5};
  var _range = 1;
  Timer? _timer;

  bool get _claimed => _pass?.handle != null;
  String get _typed => _handle.text.trim().toLowerCase();
  String get _digits => _aadhaar.text.replaceAll(' ', '');

  @override
  void initState() {
    super.initState();
    _code.addListener(_codeChanged);
    if (widget.handle.isNotEmpty) _handleChanged();
    if (_isCode) _focusSoon();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _handle.dispose();
    _aadhaar.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _redraw() => setState(() {});

  bool get _isCode => _step == AbhaStep.findCode || _step == AbhaStep.aadhaarCode;

  void _focusSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _isCode) _codeFocus.requestFocus();
  });

  void _go(AbhaStep s) {
    _timer?.cancel();
    setState(() {
      _step = s;
      _codeLook = CodeLook.typing;
      _stamped = false;
    });
    if (_isCode) {
      _code.clear();
      _focusSoon();
    } else {
      _codeFocus.unfocus();
    }
  }

  /// Six digits are checked by ABDM: the tiles lift in a wave, then the ABHAs found (or the one just made) arrive.
  void _codeChanged() {
    setState(() {});
    if (_code.text.length < CodeTiles.length || _codeLook != CodeLook.typing) return;
    setState(() => _codeLook = CodeLook.checking);
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      if (_step == AbhaStep.findCode) {
        _picked = null;
        _go(AbhaStep.pick);
      } else {
        _pass = abhaNew;
        _handle.text = '';
        _go(AbhaStep.handle);
      }
    });
  }

  /// A ready address is asked about after a short pause in typing; anything else says what's wrong at once.
  void _handleChanged() {
    _timer?.cancel();
    final h = _typed;
    if (_claimed || !handleReady(h)) {
      if (mounted) setState(() => _check = _Check.none);
      return;
    }
    setState(() => _check = _Check.checking);
    _timer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _typed != h) return;
      setState(() => _check = sampleTakenHandles.contains(h) ? _Check.taken : _Check.free);
    });
  }

  /// The number goes to ABDM once, for the code, and is forgotten here at once.
  void _sendAadhaar() {
    _aadhaar.clear();
    _agreed = false;
    _go(AbhaStep.aadhaarCode);
  }

  void _claim() {
    final pass = _pass;
    if (pass == null) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _pass = pass.withHandle(_typed);
      _stamped = true;
    });
    _timer = Timer(Duration(milliseconds: porcelainMotion(context) ? 1100 : 300), () {
      if (mounted) _go(AbhaStep.none);
    });
  }

  void _back() => switch (_step) {
    AbhaStep.start || AbhaStep.teen => back(context),
    AbhaStep.findCode || AbhaStep.pick || AbhaStep.aadhaar || AbhaStep.down => _go(AbhaStep.start),
    AbhaStep.aadhaarCode => _go(AbhaStep.aadhaar),
    AbhaStep.handle => _go(_pass == abhaNew || _stamped ? AbhaStep.start : AbhaStep.pick),
    AbhaStep.records => _go(AbhaStep.handle),
    AbhaStep.home => back(context),
    AbhaStep.none => _go(AbhaStep.handle),
  };

  int get _count => [for (final i in _places) abhaPlaces[i].papers].fold(0, (a, b) => a + b);

  String get _question => switch (_step) {
    AbhaStep.start => 'Bring your records home',
    AbhaStep.findCode || AbhaStep.aadhaarCode => 'Enter the code',
    AbhaStep.pick => 'Which one is you?',
    AbhaStep.aadhaar => 'Your Aadhaar number',
    AbhaStep.teen => 'First, a parent’s okay',
    AbhaStep.down => 'ABHA isn’t answering',
    AbhaStep.handle => _claimed && !_stamped ? 'Your ABHA address' : 'Pick your ABHA address',
    AbhaStep.records => 'Bring them in?',
    AbhaStep.home => 'Your records are home',
    AbhaStep.none => 'Your ABHA is ready',
  };

  String get _line => switch (_step) {
    AbhaStep.start => 'They sit in hospitals and labs. ABHA, India’s free health ID, gathers them here.',
    AbhaStep.findCode => 'ABDM sent it to ${Sample.phone}.',
    AbhaStep.aadhaarCode => 'Sent to the number on your Aadhaar, ending 47.',
    AbhaStep.pick => 'Two ABHAs use this number. Families often share one.',
    AbhaStep.aadhaar => 'ABDM sends a code to the number on it. We never keep it.',
    AbhaStep.teen => 'Under 18, ABHA waits for a parent’s yes. Everything else keeps going.',
    AbhaStep.down => 'Try later. Setup goes on without it.',
    AbhaStep.handle =>
      _claimed && !_stamped
          ? 'Already yours. Hospitals send your papers to it.'
          : 'Like a username for your health. Hospitals send your papers to it.',
    AbhaStep.records => '${abhaPlaces.length} places have papers for you. You choose what comes.',
    AbhaStep.home => '${papersFrom(_count, _places.length)}. Check each one next.',
    AbhaStep.none => 'No papers yet: it’s new. Show it at a hospital desk and what they write can come here.',
  };

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final motion = porcelainMotion(context);
    final showHero = !_isCode && _step != AbhaStep.aadhaar;
    final stage = switch (_step) {
      AbhaStep.handle || AbhaStep.records || AbhaStep.none => HomeStage.pass,
      AbhaStep.home => HomeStage.home,
      _ => HomeStage.empty,
    };
    final pass = _pass;
    final shown = pass == null
        ? null
        : _step == AbhaStep.handle && !_claimed
        ? pass.withHandle(_typed)
        : pass;
    final faded = pass == abhaNew || pass?.handle != null && _step == AbhaStep.none
        ? {0, 1, 2}
        : {
            for (var i = 0; i < abhaPlaces.length; i++)
              if (!_places.contains(i)) i,
          };
    final (dockLabel, dockTap) = _dock();
    final footer = _footer();
    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 24),
              children: [
                Entrance(
                  index: 0,
                  child: Row(
                    children: [
                      BackCircle(onPressed: _back),
                      const Spacer(),
                    ],
                  ),
                ),
                Entrance(
                  index: 1,
                  child: AnimatedSize(
                    duration: motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topCenter,
                    child: showHero
                        ? Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: RecordsHome(
                              stage: stage,
                              pass: shown,
                              faded: faded,
                              count: _count,
                              stamped: _stamped || _step == AbhaStep.none,
                              typing: _step == AbhaStep.handle && !_claimed,
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ),
                const SizedBox(height: 22),
                AnimatedSwitcher(
                  duration: motion ? PorcelainTimes.quick : const Duration(microseconds: 1),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      for (final p in previous) Positioned(left: 0, right: 0, top: 0, child: p),
                      ?current,
                    ],
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(_question, style: PorcelainText.greeting.copyWith(color: c.ink)),
                        ),
                        const SizedBox(height: 8),
                        Text(_line, style: PorcelainText.body.copyWith(color: c.muted)),
                        const SizedBox(height: 22),
                        _body(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (dockLabel != null || footer != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                PorcelainSpace.s5,
                8,
                PorcelainSpace.s5,
                math.max(mq.padding.bottom, 0) + (footer == null ? 20 : 8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [?(dockLabel == null ? null : dock(dockLabel, dockTap)), ?footer],
              ),
            ),
        ],
      ),
    );
  }

  (String?, VoidCallback?) _dock() => switch (_step) {
    AbhaStep.start when _soon => ('Go on', () => to(context, 'HT')),
    AbhaStep.start || AbhaStep.findCode || AbhaStep.aadhaarCode => (null, null),
    AbhaStep.pick => (
      'This is me',
      _picked == null
          ? null
          : () {
              _pass = _picked == 0 ? abhaPriya : abhaAsha;
              _go(AbhaStep.handle);
            },
    ),
    AbhaStep.aadhaar => ('Send the code', aadhaarReady(_digits) && _agreed ? _sendAadhaar : null),
    AbhaStep.teen => ('Ask a parent', () => to(context, 'G11')),
    AbhaStep.down => ('Go on without it', () => to(context, 'HT')),
    AbhaStep.handle =>
      _claimed
          ? (_stamped ? 'Yours' : 'Next', _stamped ? null : () => _go(AbhaStep.records))
          : ('Make it mine', _check == _Check.free ? _claim : null),
    AbhaStep.records => (
      _places.isEmpty ? 'Choose a place' : 'Bring them in',
      _places.isEmpty || _kinds.isEmpty ? null : () => _go(AbhaStep.home),
    ),
    AbhaStep.home => ('Look through them', () => to(context, 'HT')),
    AbhaStep.none => ('Go on', () => to(context, 'HT')),
  };

  Widget? _footer() => switch (_step) {
    AbhaStep.start || AbhaStep.teen => TextLink(label: 'Later', onPressed: () => to(context, 'HT')),
    AbhaStep.pick => TextLink(label: 'Neither is me', onPressed: () => _go(AbhaStep.aadhaar)),
    AbhaStep.down => TextLink(label: 'Try again', onPressed: () => _go(AbhaStep.start)),
    AbhaStep.records => TextLink(label: 'Not now', onPressed: () => to(context, 'HT')),
    _ => null,
  };

  Widget _body() {
    switch (_step) {
      case AbhaStep.start:
        return Stacked([
          _Choice(
            glyph: RisoGlyph.phone,
            kind: PorcelainKind.visit,
            title: 'Find my ABHA',
            sub: 'Already have one',
            onTap: () => _choose(AbhaStep.findCode),
          ),
          _Choice(
            glyph: RisoGlyph.plus,
            kind: PorcelainKind.report,
            title: 'Make my ABHA',
            sub: 'With your Aadhaar, free',
            onTap: () => _choose(AbhaStep.aadhaar),
          ),
          if (_soon)
            const SoonCard(
              title: 'ABHA switches on soon',
              line:
                  'It needs ApneDoctors to be registered with ABDM first. Go on for now: your records can come in later, '
                  'and nothing you’ve told us is lost.',
            ),
          const _Note(
            glyph: RisoGlyph.lock,
            text: 'Run by the Government of India. We never keep your Aadhaar number.',
          ),
        ], gap: 12);
      case AbhaStep.findCode:
      case AbhaStep.aadhaarCode:
        return Stacked([
          CodeTiles(controller: _code, focusNode: _codeFocus, look: _codeLook),
          if (_step == AbhaStep.aadhaarCode)
            const _Note(
              glyph: RisoGlyph.phone,
              text: 'Not the number you signed up with? That’s fine: it’s the one on your Aadhaar.',
            )
          else
            Txt.sub(
              _codeLook == CodeLook.checking ? 'ABDM is checking it…' : 'It comes from ABDM, not from us.',
              muted: true,
            ),
        ], gap: 18);
      case AbhaStep.pick:
        return Stacked([
          for (final (i, p) in const [(0, abhaPriya), (1, abhaAsha)])
            _Candidate(pass: p, chosen: _picked == i, onTap: () => setState(() => _picked = i)),
          const Txt.caption('Only names and years are shown, so nobody’s ABHA opens by mistake.'),
        ], gap: 12);
      case AbhaStep.aadhaar:
        final d = _digits;
        final issue = aadhaarIssue(d);
        final ready = aadhaarReady(d);
        return Stacked([
          _AadhaarField(controller: _aadhaar, error: issue != null),
          _Status(
            text: issue ?? (ready ? 'Looks right.' : aadhaarProgress(d)),
            tone: issue != null
                ? _Tone.wrong
                : ready
                ? _Tone.good
                : _Tone.quiet,
          ),
          _Agree(on: _agreed, onTap: () => setState(() => _agreed = !_agreed)),
          const _Note(glyph: RisoGlyph.lock, text: 'Only ABDM sees it. It isn’t saved here or on our server.'),
        ], gap: 14);
      case AbhaStep.teen:
        return const _Note(glyph: RisoGlyph.fam, text: 'One okay, sent from your phone like before.');
      case AbhaStep.down:
        return const _Note(glyph: RisoGlyph.clock, text: '“Bring your records home” waits on Today. Try it any time.');
      case AbhaStep.handle:
        return _handleBody();
      case AbhaStep.records:
        return _recordsBody();
      case AbhaStep.home:
        return Stacked([
          for (final (k, i) in (_places.toList()..sort()).indexed)
            Entrance(
              index: 2 + k,
              child: _Arrived(place: abhaPlaces[i]),
            ),
          const _Note(
            glyph: RisoGlyph.records,
            mint: true,
            text: 'Nothing joins your records till you tick it. Fix or remove what looks wrong.',
          ),
        ], gap: 12);
      case AbhaStep.none:
        return const _Note(
          glyph: RisoGlyph.ticket,
          mint: true,
          text: 'Each time a hospital sends a paper, you choose if it comes in.',
        );
    }
  }

  Widget _handleBody() {
    final pass = _pass ?? abhaNew;
    if (_claimed && !_stamped) {
      return Stacked([
        _HandleField(controller: TextEditingController(text: pass.handle), readOnly: true),
        const _Status(text: 'Already yours.', tone: _Tone.good),
      ], gap: 12);
    }
    final h = _typed;
    final issue = handleIssue(h);
    final ideas = handleIdeas(pass.name, pass.born);
    final status = switch ((issue, _check)) {
      (final String i, _) => _Status(text: i, tone: _Tone.wrong),
      (_, _Check.checking) => const _Status(text: 'Checking it’s free…', tone: _Tone.quiet),
      (_, _Check.free) => _Status(text: _stamped ? 'It’s yours.' : 'Yours to take.', tone: _Tone.good),
      (_, _Check.taken) => const _Status(text: 'Taken. Try one below.', tone: _Tone.wrong),
      _ => const _Status(text: '4 to 32 letters or numbers. A dot or underscore can sit inside.', tone: _Tone.quiet),
    };
    return Stacked([
      _HandleField(controller: _handle, readOnly: _stamped),
      status,
      if (!_stamped) ...[
        const SizedBox(height: 2),
        Wrapped([
          for (final i in ideas.where((i) => !sampleTakenHandles.contains(i)))
            _Idea(
              label: i,
              on: h == i,
              onTap: () => _handle.value = TextEditingValue(
                text: i,
                selection: TextSelection.collapsed(offset: i.length),
              ),
            ),
        ]),
        const Txt.caption('Free. You can add another later.'),
      ],
    ], gap: 12);
  }

  Widget _recordsBody() {
    final c = Porcelain.of(context).colors;
    return Stacked([
      const _Label('From'),
      PorcelainCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          children: [
            for (var i = 0; i < abhaPlaces.length; i++) ...[
              if (i > 0) Container(height: 1, color: c.hairline),
              _PlaceRow(
                place: abhaPlaces[i],
                on: _places.contains(i),
                onTap: () => setState(() => _places.contains(i) ? _places.remove(i) : _places.add(i)),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 4),
      const _Label('What kinds'),
      Wrapped([
        for (var i = 0; i < abhaKinds.length; i++)
          _Idea(
            label: abhaKinds[i],
            on: _kinds.contains(i),
            tick: true,
            onTap: () => setState(() => _kinds.contains(i) ? _kinds.remove(i) : _kinds.add(i)),
          ),
      ]),
      const SizedBox(height: 4),
      const _Label('How far back'),
      Wrapped([
        for (var i = 0; i < abhaRanges.length; i++)
          _Idea(label: abhaRanges[i], on: _range == i, onTap: () => setState(() => _range = i)),
      ]),
      const SizedBox(height: 4),
      const _Note(
        glyph: RisoGlyph.lock,
        mint: true,
        text: 'Only you see them here. A doctor sees one only when you share it.',
      ),
      const Txt.caption('This yes lasts a year. Take it back any time in You.'),
    ], gap: 10);
  }
}

// --------------------------------------------------------------------------------------------- the picture: coming home

enum HomeStage { empty, pass, home }

/// Your papers, and the place they come home to. Empty: a dashed place for the ABHA, the papers drifting round it.
/// Pass: the ABHA in its place (the address written live as it's typed). Home: the papers fly in one by one and settle
/// behind it, counted. Papers from places not chosen stay faint, and leave.
class RecordsHome extends StatefulWidget {
  const RecordsHome({
    super.key,
    required this.stage,
    this.pass,
    this.faded = const {},
    this.count = 0,
    this.stamped = false,
    this.typing = false,
  });

  final HomeStage stage;
  final AbhaPass? pass;

  /// Places whose papers are faint (not chosen, or not linked to a new ABHA).
  final Set<int> faded;
  final int count;

  /// The address was just claimed: YOURS comes down on the pass.
  final bool stamped;

  /// The address is being typed (an empty one shows a faint example).
  final bool typing;

  @override
  State<RecordsHome> createState() => _RecordsHomeState();
}

class _RecordsHomeState extends State<RecordsHome> with TickerProviderStateMixin {
  late final _drift = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  late final _stamp = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  var _motion = true;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = porcelainMotion(context);
    if (_motion) {
      if (!_drift.isAnimating) _drift.repeat();
    } else {
      _drift.stop();
    }
    if (!_started) {
      _started = true;
      if (widget.stage == HomeStage.home) _motion ? _fly.forward() : _fly.value = 1;
      if (widget.stamped) _stamp.value = 1;
    }
  }

  @override
  void didUpdateWidget(RecordsHome old) {
    super.didUpdateWidget(old);
    if (widget.stage != old.stage) {
      if (widget.stage == HomeStage.home) {
        _motion ? _fly.forward(from: 0) : _fly.value = 1;
      } else {
        _fly.value = 0;
      }
    }
    if (widget.stamped != old.stamped) {
      if (widget.stamped) {
        _motion ? _stamp.forward(from: 0) : _stamp.value = 1;
      } else {
        _stamp.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    _fly.dispose();
    _stamp.dispose();
    super.dispose();
  }

  String get _label {
    final p = widget.pass;
    return switch (widget.stage) {
      HomeStage.empty => 'Your papers, scattered across hospitals and labs, round an empty place for your ABHA.',
      HomeStage.pass =>
        'Your ABHA, ${p?.handle == null || p!.handle!.isEmpty ? 'number ${p?.number ?? ''}' : '${p.handle}$abhaDomain'}, '
            '${p?.name ?? ''}, born ${p?.born ?? ''}.',
      HomeStage.home => 'Your ABHA with ${papersFrom(widget.count, 3 - widget.faded.length)} home behind it.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _label,
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              final h = (w * .62).clamp(200.0, 236.0);
              final pw = math.min(266.0, w * .7);
              final ph = pw * .6;
              final centre = Offset(w / 2, h / 2 + 12);
              const sw = 44.0, sh = 56.0;
              // Scattered round the place (fractions of the pass), and the fan they settle into behind it.
              const spots = [
                (-.66, -.34, -12.0),
                (.64, -.42, 10.0),
                (-.62, .36, 8.0),
                (.66, .30, -9.0),
                (.06, -.70, 4.0),
              ];
              return SizedBox(
                height: h,
                width: w,
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_drift, _fly, _stamp]),
                    builder: (context, _) {
                      final t = _drift.value;
                      final f = _fly.value;
                      final pass = widget.pass;
                      final papers = <Widget>[];
                      for (var i = 0; i < _sheets.length; i++) {
                        final s = _sheets[i];
                        final (fx, fy, rot) = spots[i];
                        final drift = Offset(
                          3 * math.sin(2 * math.pi * (t + i * .21)),
                          4 * math.cos(2 * math.pi * (t + i * .17)),
                        );
                        var at = centre + Offset(fx * pw, fy * ph) + drift;
                        at = Offset(at.dx.clamp(sw / 2 + 2, w - sw / 2 - 2), at.dy.clamp(sh / 2, h - sh / 2));
                        var angle = rot + 1.5 * math.sin(2 * math.pi * (t + i * .3));
                        final out = widget.faded.contains(s.place);
                        var alpha = out ? .32 : 1.0;
                        var scale = 1.0;
                        if (widget.stage == HomeStage.home) {
                          final k = Curves.easeInOutCubic.transform(((f - i * .1) / .55).clamp(0.0, 1.0));
                          final home = centre + Offset((i - 2) * 30.0, -ph / 2 - 12 + (i - 2).abs() * 6.0);
                          final lift = -22 * math.sin(math.pi * k);
                          at = Offset.lerp(at, home, k)! + Offset(0, lift);
                          angle = angle + ((i - 2) * 9.0 - angle) * k;
                          scale = 1 - .12 * k;
                          alpha = out ? .32 * (1 - k) : 1.0;
                        }
                        papers.add(
                          Positioned(
                            left: at.dx - sw / 2,
                            top: at.dy - sh / 2,
                            child: Opacity(
                              opacity: alpha,
                              child: Transform.rotate(
                                angle: angle * math.pi / 180,
                                child: Transform.scale(
                                  scale: scale,
                                  child: _Sheet(glyph: s.glyph),
                                ),
                              ),
                            ),
                          ),
                        );
                      }
                      final stampK = Curves.easeOutBack.transform(_stamp.value.clamp(0.0, 1.0));
                      final countK = ((f - .55) / .45).clamp(0.0, 1.0);
                      final ring = widget.stage == HomeStage.home ? ((f - .6) / .4).clamp(0.0, 1.0) : 0.0;
                      final c = Porcelain.of(context).colors;
                      final passRect = Rect.fromCenter(center: centre, width: pw, height: ph);
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          ...papers,
                          // The pass's riso print: mint, set off down and right, as on every riso icon.
                          Positioned.fromRect(
                            rect: passRect.shift(const Offset(6, 7)),
                            child: AnimatedOpacity(
                              opacity: widget.stage == HomeStage.empty || pass == null ? 0 : 1,
                              duration: _motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: c.mintPrint,
                                  borderRadius: BorderRadius.circular(PorcelainRadius.card),
                                ),
                              ),
                            ),
                          ),
                          // Home: one mint ring leaves the pass as the last paper lands.
                          if (ring > 0 && ring < 1)
                            Positioned.fromRect(
                              rect: passRect.inflate(4 + 22 * ring),
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(PorcelainRadius.card + 22 * ring),
                                    border: Border.all(color: c.mintDeep.withValues(alpha: .5 * (1 - ring)), width: 2),
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            left: centre.dx - pw / 2,
                            top: centre.dy - ph / 2,
                            width: pw,
                            height: ph,
                            child: AnimatedSwitcher(
                              duration: _motion ? PorcelainTimes.glide : const Duration(microseconds: 1),
                              switchInCurve: Curves.easeOutBack,
                              transitionBuilder: (child, a) => FadeTransition(
                                opacity: a,
                                child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: child),
                              ),
                              child: widget.stage == HomeStage.empty || pass == null
                                  ? _EmptyPlace(key: const ValueKey('empty'), march: t)
                                  : _PassCard(key: const ValueKey('pass'), pass: pass, typing: widget.typing),
                            ),
                          ),
                          if (_stamp.value > 0)
                            Positioned(
                              right: centre.dx - pw / 2 - 10,
                              top: centre.dy + ph / 2 - 36,
                              child: Opacity(
                                opacity: _stamp.value.clamp(0.0, 1.0),
                                child: Transform.rotate(
                                  angle: -8 * math.pi / 180,
                                  child: Transform.scale(
                                    scale: 1.6 - .6 * stampK,
                                    child: const _Stamp(text: 'YOURS'),
                                  ),
                                ),
                              ),
                            ),
                          if (widget.stage == HomeStage.home && countK > 0)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: centre.dy + ph / 2 - 6,
                              child: Center(
                                child: Opacity(
                                  opacity: countK,
                                  child: Transform.translate(
                                    offset: Offset(0, 8 * (1 - countK)),
                                    child: _Stamp(
                                      text: '${(widget.count * countK).round()} papers home',
                                      check: true,
                                      soft: true,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One paper: a small white sheet with a hairline, its kind printed riso style, and two lines of "writing".
class _Sheet extends StatelessWidget {
  const _Sheet({required this.glyph});

  final RisoGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      width: 44,
      height: 56,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.hairlineStrong),
        boxShadow: p.shadows.floatCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RisoIcon(glyph, size: 22),
          const Spacer(),
          Container(height: 2, width: 26, color: c.hairlineStrong),
          const SizedBox(height: 4),
          Container(height: 2, width: 18, color: c.hairlineStrong),
        ],
      ),
    );
  }
}

/// The empty place for the ABHA: a dashed card outline whose dashes slowly march round.
class _EmptyPlace extends StatelessWidget {
  const _EmptyPlace({super.key, required this.march});

  final double march;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return CustomPaint(
      painter: _DashedCard(color: c.faint, phase: march),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RisoIcon(RisoGlyph.records, size: 26, color: c.faint),
              const SizedBox(height: 6),
              Text(
                'Your ABHA',
                style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedCard extends CustomPainter {
  _DashedCard({required this.color, required this.phase});

  final Color color;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(PorcelainRadius.card));
    final path = Path()..addRRect(r.deflate(1));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const dash = 7.0, gap = 6.0;
    for (final m in path.computeMetrics()) {
      var d = (phase * (dash + gap) * 6) % (dash + gap);
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCard old) => old.phase != phase || old.color != color;
}

/// The ABHA as a card: ABHA and a small QR on top, the address big (or the number, before there's one), the number
/// and the name and year under it.
class _PassCard extends StatelessWidget {
  const _PassCard({super.key, required this.pass, this.typing = false});

  final AbhaPass pass;
  final bool typing;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final h = pass.handle;
    final hasHandle = h != null && h.isNotEmpty;
    final tab = const [FontFeature.tabularFigures()];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 13),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: c.mintDeep, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'ABHA',
                          style: PorcelainText.caption.copyWith(
                            color: c.mintDeep,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${pass.name}, ${pass.born}',
                        maxLines: 1,
                        style: PorcelainText.sub.copyWith(color: c.ink, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox.square(
                dimension: 34,
                child: CustomPaint(
                  painter: _MiniQr(ink: c.ink, ground: c.card, seed: pass.number.hashCode),
                ),
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: hasHandle || typing
                ? Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: hasHandle ? h : 'your.name',
                          style: TextStyle(color: hasHandle ? c.ink : c.faint),
                        ),
                        TextSpan(
                          text: abhaDomain,
                          style: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    style: PorcelainText.title.copyWith(fontWeight: FontWeight.w800),
                  )
                : Text(
                    pass.number,
                    maxLines: 1,
                    style: PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w800, fontFeatures: tab),
                  ),
          ),
          if (hasHandle || typing) ...[
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                pass.number,
                maxLines: 1,
                style: PorcelainText.sub.copyWith(color: c.muted, fontFeatures: tab),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// A small QR drawn for the card (an ABHA card carries one; the real one comes from ABDM).
class _MiniQr extends CustomPainter {
  _MiniQr({required this.ink, required this.ground, required this.seed});

  final Color ink;
  final Color ground;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 15;
    final m = size.width / n;
    final p = Paint()..color = ink;
    var x = seed.abs() % 2147483647;
    bool finder(int i, int j) => (i < 5 && j < 5) || (i < 5 && j >= n - 5) || (i >= n - 5 && j < 5);
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        x = (x * 1103515245 + 12345) % 2147483648;
        if (!finder(i, j) && x % 5 < 2) canvas.drawRect(Rect.fromLTWH(j * m, i * m, m, m), p);
      }
    }
    for (final (i, j) in const [(0, 0), (0, n - 4), (n - 4, 0)]) {
      final o = Offset(j * m, i * m);
      canvas.drawRect(o & Size(4 * m, 4 * m), p);
      canvas.drawRect(o + Offset(m * .8, m * .8) & Size(m * 2.4, m * 2.4), Paint()..color = ground);
      canvas.drawRect(o + Offset(m * 1.4, m * 1.4) & Size(m * 1.2, m * 1.2), p);
    }
  }

  @override
  bool shouldRepaint(_MiniQr old) => old.ink != ink || old.ground != ground || old.seed != seed;
}

/// A mint stamp: YOURS when the address is claimed; the count when the papers are home.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.text, this.check = false, this.soft = false});

  final String text;
  final bool check;
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: soft ? 14 : 10, vertical: soft ? 7 : 5),
      decoration: BoxDecoration(
        color: soft ? c.mint : c.card,
        borderRadius: BorderRadius.circular(soft ? 99 : 8),
        border: soft ? null : Border.all(color: c.mintDeep, width: 2),
        boxShadow: soft ? p.shadows.floatCard : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (check) ...[RisoIcon(RisoGlyph.check, size: 16, color: c.mintDeep), const SizedBox(width: 6)],
          Text(
            text,
            style: PorcelainText.label.copyWith(
              color: c.mintDeep,
              fontWeight: FontWeight.w800,
              letterSpacing: soft ? 0 : 1.6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- pieces

/// One of the two big white cards on the first step.
class _Choice extends StatelessWidget {
  const _Choice({required this.glyph, required this.kind, required this.title, required this.sub, required this.onTap});

  final RisoGlyph glyph;
  final PorcelainKind kind;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      button: true,
      label: '$title. $sub',
      child: ExcludeSemantics(
        child: PorcelainCard(
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(18, 20, 16, 20),
          child: Row(
            children: [
              IconCircle(glyph: glyph, kind: kind, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(sub, style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              RisoIcon(RisoGlyph.forward, size: 20, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// G13-01: one of the ABHAs on this number, shown by name and year of birth, its number masked.
class _Candidate extends StatelessWidget {
  const _Candidate({required this.pass, required this.chosen, required this.onTap});

  final AbhaPass pass;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Semantics(
      button: true,
      selected: chosen,
      label: '${pass.name}, born ${pass.born}',
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: PorcelainTimes.quick,
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(PorcelainRadius.card),
              border: Border.all(color: chosen ? c.mintDeep : c.hairline, width: chosen ? 2 : 1),
              boxShadow: p.shadows.floatCard,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pass.name,
                        style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Born ${pass.born}  ·  ${pass.masked}',
                        style: PorcelainText.sub.copyWith(
                          color: c.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _Tick(on: chosen, round: true),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round or square tick: mint with a check when on, a hairline when off.
class _Tick extends StatelessWidget {
  const _Tick({required this.on, this.round = false});

  final bool on;
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return AnimatedContainer(
      duration: PorcelainTimes.quick,
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: on ? c.mintDeep : c.card,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(8),
        border: Border.all(color: on ? c.mintDeep : c.hairlineStrong, width: 1.5),
      ),
      alignment: Alignment.center,
      child: on ? RisoIcon(RisoGlyph.check, size: 16, color: c.card) : null,
    );
  }
}

/// The Aadhaar number, typed in groups of four as it's printed, in big tabular digits.
class _AadhaarField extends StatelessWidget {
  const _AadhaarField({required this.controller, this.error = false});

  final TextEditingController controller;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final style = PorcelainText.title.copyWith(
      color: c.ink,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
      letterSpacing: 1,
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: error ? c.errorDeep : c.hairline, width: error ? 2 : 1),
        boxShadow: p.shadows.floatChrome,
      ),
      alignment: Alignment.centerLeft,
      child: Semantics(
        label: 'Aadhaar number, 12 digits',
        child: _Field(
          controller: controller,
          style: style,
          hint: '0000 0000 0000',
          keyboard: TextInputType.number,
          formatters: const [_AadhaarFormatter()],
        ),
      ),
    );
  }
}

/// Keeps digits only, at most 12, and puts a space after every four.
class _AadhaarFormatter extends TextInputFormatter {
  const _AadhaarFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 12) d = d.substring(0, 12);
    final g = aadhaarGrouped(d);
    return TextEditingValue(
      text: g,
      selection: TextSelection.collapsed(offset: g.length),
    );
  }
}

/// The address: what's typed, then @abdm fixed beside it.
class _HandleField extends StatelessWidget {
  const _HandleField({required this.controller, this.readOnly = false});

  final TextEditingController controller;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final style = PorcelainText.title.copyWith(color: c.ink, fontWeight: FontWeight.w700);
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatChrome,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: 'ABHA address',
              child: _Field(
                controller: controller,
                style: style,
                hint: 'your.name',
                readOnly: readOnly,
                keyboard: TextInputType.emailAddress,
                formatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  LengthLimitingTextInputFormatter(32),
                  TextInputFormatter.withFunction((o, n) => n.copyWith(text: n.text.toLowerCase())),
                ],
              ),
            ),
          ),
          Text(
            abhaDomain,
            style: style.copyWith(color: c.muted, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// A bare text field in Porcelain's ink.
class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.style,
    required this.hint,
    this.readOnly = false,
    this.keyboard,
    this.formatters = const [],
  });

  final TextEditingController controller;
  final TextStyle style;
  final String hint;
  final bool readOnly;
  final TextInputType? keyboard;
  final List<TextInputFormatter> formatters;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: controller,
        readOnly: readOnly,
        style: style,
        cursorColor: c.ink,
        keyboardType: keyboard,
        autocorrect: false,
        enableSuggestions: false,
        inputFormatters: formatters,
        maxLines: 1,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: style.copyWith(color: c.faint),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }
}

enum _Tone { quiet, good, wrong }

/// A live line under a field: what's needed, what's wrong in words, or that it's right.
class _Status extends StatelessWidget {
  const _Status({required this.text, required this.tone});

  final String text;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final color = switch (tone) {
      _Tone.quiet => c.muted,
      _Tone.good => c.mintDeep,
      _Tone.wrong => c.errorDeep,
    };
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tone == _Tone.good) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: RisoIcon(RisoGlyph.check, size: 18, color: color),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              text,
              style: PorcelainText.sub.copyWith(
                color: color,
                fontWeight: tone == _Tone.quiet ? FontWeight.w500 : FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The yes ABDM asks for before Aadhaar is used to make an ABHA.
class _Agree extends StatelessWidget {
  const _Agree({required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      checked: on,
      button: true,
      label: 'I agree to share my Aadhaar with ABDM to make my ABHA.',
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Tick(on: on),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'I agree to share my Aadhaar with ABDM to make my ABHA.',
                    style: PorcelainText.body.copyWith(color: c.ink),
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

/// A capsule: an address idea, a kind of paper or how far back. Mint when on.
class _Idea extends StatelessWidget {
  const _Idea({required this.label, required this.on, required this.onTap, this.tick = false});

  final String label;
  final bool on;
  final VoidCallback onTap;
  final bool tick;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: PorcelainTimes.quick,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: on ? c.mint : c.card,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? c.mint : c.hairlineStrong),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tick && on) ...[RisoIcon(RisoGlyph.check, size: 16, color: c.mintDeep), const SizedBox(width: 6)],
                Flexible(
                  child: Text(
                    label,
                    style: PorcelainText.sub.copyWith(
                      color: on ? c.mintDeep : c.ink,
                      fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A place with papers for you, ticked to bring its papers in.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.on, required this.onTap});

  final AbhaPlace place;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final n = place.papers;
    return Semantics(
      checked: on,
      button: true,
      label: '${place.name}. ${place.what}, $n ${n == 1 ? 'paper' : 'papers'}',
      child: ExcludeSemantics(
        child: Pressable(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                _Tick(on: on),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${place.what}  ·  $n ${n == 1 ? 'paper' : 'papers'}',
                        style: PorcelainText.sub.copyWith(color: c.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A place whose papers came home.
class _Arrived extends StatelessWidget {
  const _Arrived({required this.place});

  final AbhaPlace place;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final n = place.papers;
    return PorcelainCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  place.name,
                  style: PorcelainText.row.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(place.what, style: PorcelainText.sub.copyWith(color: c.muted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$n',
            style: PorcelainText.title.copyWith(
              color: c.mintDeep,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: PorcelainText.label.copyWith(color: c.muted, fontWeight: FontWeight.w800, letterSpacing: 1.2),
      ),
    );
  }
}

/// A soft note: lilac for what's quiet, mint for what's good to know.
class _Note extends StatelessWidget {
  const _Note({required this.glyph, required this.text, this.mint = false});

  final RisoGlyph glyph;
  final String text;
  final bool mint;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = mint ? PorcelainKind.report.palette(c) : PorcelainKind.later.palette(c);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
      decoration: BoxDecoration(color: pal.fill, borderRadius: BorderRadius.circular(PorcelainRadius.tileIcon)),
      child: Row(
        children: [
          RisoIcon(glyph, size: 22, color: pal.deep),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: PorcelainText.sub.copyWith(color: pal.deep, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
