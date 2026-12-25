// Type the hospital code (V4; plan/deep/01-getting-in.md V4, Porcelain 6a). The code on the poster or the desk goes into
// one wide capsule, six characters in two groups (SHAL · 7K), and the page reads it the way you meant it: any case,
// spaces and dashes dropped, 0 read as O and 1 as I (codes never use the digits), with a small line saying so. At the
// sixth character it looks the code up. Found: the capsule rings mint and the place rises under it, name and address,
// to confirm. One letter off: never changed quietly; "Did you mean SHAL7K?" with the letter it changed marked and the
// one you typed struck above it, and the place's name and address to confirm. An old code says it changed (X7). Too
// many codes that match nothing in a row: a minute's wait, so codes can't be guessed through the app.
//
// In the real app (a LiveWorld with booking) the server reads the code (`place_lookup`, PC-01–PC-05) and keeps the
// count of misses; "Yes, this one" opens that place's live page with its doctors and their tokens (F2), which is what
// the hospital landing (G18) shows.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration;

import '../../features/book/book.dart' show CodeFound, CodeLookup, CodeNear, CodeNone, CodePlace, CodeWait;
import '../kit.dart';

/// Which moment the atlas opens on.
enum HcAt { type, found, fix, wait }

abstract final class HcWords {
  static const title = 'Type the hospital code';
  static const line = 'It’s on the poster and at the desk: six letters and numbers.';
  static const field = 'Hospital code';
  static const readDigits = 'Read 0 as O and 1 as I. Codes never use those digits.';
  static const checking = 'Looking it up';
  static const found = 'FOUND';
  static String didYouMean(String code) => 'Did you mean $code?';
  static String none(String code) => 'No place has the code $code. Check the poster, or ask at the desk.';
  static const old = 'This code has changed. Type the one on the desk now.';
  static String wait(int s) =>
      'Too many codes in a row. Try again in ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}.';
  static const yes = 'Yes, this one';
  static String yesPlace(String name) => 'Yes, $name';
  static const checkIn = 'Check me in here';
  static const again = 'No, type it again';
  static String bookable(int n) => n == 1 ? '1 doctor you can book' : '$n doctors you can book';
  static const nobody = 'Nobody here takes bookings in the app yet. Ask at the desk.';
  static const offline = 'Can’t reach ApneDoctors. Check your connection, then type the last character again.';
}

/// A place a code belongs to (the sample world's).
class HcPlace {
  const HcPlace(
    this.code,
    this.name,
    this.address,
    this.open,
    this.doctorsIn, {
    this.open24 = false,
    this.id,
    this.bookable,
  });

  /// A place the server found: its id, and how many of its doctors can be booked in the app (no opening hours of its
  /// own; each doctor's hours are on their page).
  factory HcPlace.live(CodePlace p, String code) => HcPlace(
    code,
    p.name,
    [p.address, p.city].where((x) => x.trim().isNotEmpty).join(', '),
    '',
    0,
    id: p.id,
    bookable: p.doctors,
  );

  final String code;
  final String name;
  final String address;
  final String open;
  final int doctorsIn;
  final bool open24;
  final String? id;
  final int? bookable;
}

/// The sample world's desk codes: four letters of the place's name and two characters, never 0, O, 1 or I in those two.
const hcPlaces = [
  HcPlace('SHAL7K', 'Shalby Hospital', 'SG Highway, Ahmedabad', 'Open till 9 pm', 6),
  HcPlace('STER4P', 'Sterling Hospital', 'Gurukul, Ahmedabad', 'Open 24 hours', 9, open24: true),
  HcPlace('CIMS9X', 'CIMS Hospital', 'Science City, Ahmedabad', 'Open 24 hours', 12, open24: true),
  HcPlace('CITY2M', 'City Clinic', 'Navrangpura, Ahmedabad', 'Open till 1 pm', 2),
];

/// Codes a place used before; they say they changed.
const hcOldCodes = {'SHAL2B'};

/// What was typed, read the way it was meant.
class HcRead {
  const HcRead(this.code, this.readDigit);

  /// Up to six characters, A–Z and 2–9.
  final String code;

  /// For each character, whether it was typed as 0 or 1.
  final List<bool> readDigit;
}

/// Reads a typed code (V4-01, V4-02): capitals, spaces, dashes and dots dropped, 0 as O and 1 as I, six at most.
HcRead readHospitalCode(String typed, {int most = 6}) {
  final out = StringBuffer();
  final digits = <bool>[];
  for (final ch in typed.toUpperCase().split('')) {
    if (out.length >= most) break;
    final read = switch (ch) {
      '0' => 'O',
      '1' => 'I',
      _ => ch,
    };
    if (!RegExp(r'[A-Z2-9]').hasMatch(read)) continue;
    out.write(read);
    digits.add(ch == '0' || ch == '1');
  }
  return HcRead(out.toString(), digits);
}

/// What a six-character code turned out to be.
sealed class HcResult {
  const HcResult();
}

class HcFound extends HcResult {
  const HcFound(this.place);

  final HcPlace place;
}

/// One character off a single place's code (V4-03): offered, never taken without a yes.
class HcFix extends HcResult {
  const HcFix(this.place, this.at, this.typed);

  final HcPlace place;

  /// Where it differs, and what was typed there.
  final int at;
  final String typed;
}

class HcOld extends HcResult {
  const HcOld();
}

class HcNone extends HcResult {
  const HcNone();
}

/// The server's answer could not be read: nothing found, nothing counted on this phone.
class HcOffline extends HcResult {
  const HcOffline();
}

/// The server's answer as this screen draws it; a wait locks the field for its seconds.
HcResult hcFromServer(CodeLookup r, String typed) => switch (r) {
  CodeFound(:final place) => HcFound(HcPlace.live(place, typed)),
  CodeNear(:final place, :final code, :final at) => HcFix(
    HcPlace.live(place, code),
    at,
    at < typed.length ? typed[at] : '',
  ),
  CodeWait() || CodeNone() => const HcNone(),
};

/// Looks a code up. One wrong character is forgiven only when exactly one place is that close (V4-04).
HcResult lookUpHospitalCode(String code) {
  for (final p in hcPlaces) {
    if (p.code == code) return HcFound(p);
  }
  if (hcOldCodes.contains(code)) return const HcOld();
  final close = <HcFix>[];
  for (final p in hcPlaces) {
    if (p.code.length != code.length) continue;
    var diff = -1;
    var count = 0;
    for (var i = 0; i < code.length; i++) {
      if (p.code[i] != code[i]) {
        count++;
        diff = i;
      }
    }
    if (count == 1) close.add(HcFix(p, diff, code[diff]));
  }
  return close.length == 1 ? close.single : const HcNone();
}

class HospitalCode extends StatefulWidget {
  const HospitalCode({super.key, this.at = HcAt.type, this.checkIn = false});

  final HcAt at;

  /// Opened from the desk (V3) to check in, rather than from a poster to see the place.
  final bool checkIn;

  @override
  State<HospitalCode> createState() => _HospitalCodeState();
}

class _HospitalCodeState extends State<HospitalCode> with TickerProviderStateMixin {
  static const _length = 6;

  /// Codes that matched nothing before the minute's wait (V4-06).
  static const _tries = 5;

  late final _text = TextEditingController(
    text: switch (widget.at) {
      HcAt.type || HcAt.wait => '',
      HcAt.found => 'shal-7k',
      HcAt.fix => 'Shal 7x',
    },
  );
  final _focus = FocusNode();

  late var _read = readHospitalCode(_text.text);
  HcResult? _result;
  var _checking = false;
  var _misses = 0;
  var _waitLeft = 0;
  String? _missed;

  late final _caret = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  Timer? _look;
  Timer? _tick;
  var _motion = true;

  @override
  void initState() {
    super.initState();
    if (_read.code.length == _length) _result = lookUpHospitalCode(_read.code);
    if (widget.at == HcAt.wait) _lockFor(58);
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = porcelainMotion(context);
    _motion ? _caret.repeat() : _caret.stop();
  }

  @override
  void dispose() {
    _look?.cancel();
    _tick?.cancel();
    _text.dispose();
    _focus.dispose();
    _caret.dispose();
    _shake.dispose();
    super.dispose();
  }

  bool get _locked => _waitLeft > 0;

  void _lockFor(int seconds) {
    _waitLeft = seconds;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _waitLeft = math.max(0, _waitLeft - 1));
      if (_waitLeft == 0) {
        _tick?.cancel();
        _misses = 0;
      }
    });
  }

  void _changed(String typed) {
    final read = readHospitalCode(typed);
    if (read.code != typed) {
      _text.value = TextEditingValue(
        text: read.code,
        selection: TextSelection.collapsed(offset: read.code.length),
      );
    }
    // Keep each character's "typed as a digit" mark through later typing; a fresh read only knows the new ones.
    final marks = [
      for (var i = 0; i < read.code.length; i++)
        i < _read.readDigit.length && i < _read.code.length && _read.code[i] == read.code[i]
            ? _read.readDigit[i] || read.readDigit[i]
            : read.readDigit[i],
    ];
    _look?.cancel();
    setState(() {
      _read = HcRead(read.code, marks);
      _result = null;
      _missed = null;
      _checking = read.code.length == _length;
    });
    if (read.code.length == _length) {
      _look = Timer(const Duration(milliseconds: 500), _land);
    }
  }

  Future<void> _land() async {
    if (!mounted) return;
    final code = _read.code;
    final book = LiveWorld.read(context)?.book;
    final HcResult r;
    if (book == null) {
      r = lookUpHospitalCode(code);
    } else {
      // the server reads it and counts the misses (PC-04); its wait locks the field here
      CodeLookup? answer;
      try {
        answer = await book.service.lookupCode(code);
      } catch (_) {
        answer = null;
      }
      if (!mounted || _read.code != code) return;
      if (answer case CodeWait(:final seconds)) {
        setState(() {
          _checking = false;
          _result = null;
          _missed = null;
          _lockFor(seconds);
        });
        return;
      }
      r = answer == null ? const HcOffline() : hcFromServer(answer, code);
    }
    setState(() {
      _checking = false;
      if (r is HcNone || r is HcOld) {
        _missed = _read.code;
        if (book == null) {
          _misses++;
          if (r is HcNone && _misses >= _tries) _lockFor(60);
        }
      }
      _result = r;
    });
    if (r is HcFound || r is HcFix) {
      _focus.unfocus();
      HapticFeedback.lightImpact();
    } else if (_motion) {
      _shake.forward(from: 0);
    }
  }

  void _again() {
    _text.clear();
    setState(() {
      _read = const HcRead('', []);
      _result = null;
      _missed = null;
    });
    _focus.requestFocus();
  }

  void _yes() {
    final book = LiveWorld.read(context)?.book;
    final place = switch (_result) {
      HcFound(:final place) => place,
      HcFix(:final place) => place,
      _ => null,
    };
    if (book != null && !widget.checkIn && place?.id != null) {
      // the place's live page: its doctors and their tokens, as the hospital landing shows it (G18)
      book.startOver();
      book.placeId = place!.id;
      to(context, 'F2');
      return;
    }
    to(context, widget.checkIn ? 'V3-done' : 'G18');
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final big = MediaQuery.textScalerOf(context).scale(16) > 24;
    final short = mq.size.height < 700;
    final top = math.max(mq.padding.top, 16.0) + 4;
    final r = _result;

    final place = switch (r) {
      HcFound(:final place) => place,
      HcFix(:final place) => place,
      _ => null,
    };
    // a place on ApneDoctors where nobody can be booked in the app yet: said, with nothing to tap but the desk
    final nobody = place != null && place.bookable == 0 && !widget.checkIn;
    final (line, warn) = _locked
        ? (HcWords.wait(_waitLeft), true)
        : switch (r) {
            _ when nobody && r is HcFound => (HcWords.nobody, true),
            HcNone() => (HcWords.none(_missed ?? _read.code), true),
            HcOld() => (HcWords.old, true),
            HcOffline() => (HcWords.offline, true),
            _ => (HcWords.line, false),
          };
    final Widget? action = switch (r) {
      _ when nobody => r is HcFix ? dock(HcWords.again, _again) : null,
      HcFound() => dock(widget.checkIn ? HcWords.checkIn : HcWords.yes, _yes),
      HcFix(:final place) => dock2(
        widget.checkIn ? HcWords.checkIn : HcWords.yesPlace(place.name),
        _yes,
        HcWords.again,
        _again,
      ),
      _ => null,
    };

    final page = <Widget>[
      Entrance(
        index: 0,
        child: Align(
          alignment: Alignment.centerLeft,
          child: BackCircle(onPressed: () => back(context)),
        ),
      ),
      SizedBox(height: short ? 14 : 24),
      Entrance(
        index: 1,
        child: Semantics(
          header: true,
          child: Text(
            HcWords.title,
            style: PorcelainText.greeting.copyWith(color: c.ink, fontSize: short ? 28 : 34),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: true,
        child: AnimatedSwitcher(
          duration: PorcelainTimes.quick,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topLeft, children: [...previous, ?current]),
          child: Text(
            line,
            key: ValueKey(line),
            style: PorcelainText.body.copyWith(
              color: warn ? c.ink : c.muted,
              fontWeight: warn ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
      SizedBox(height: short ? 18 : 28),
      Entrance(
        index: 2,
        child: AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(offset: Offset(_nudge(_shake.value), 0), child: child),
          child: _Capsule(
            read: _read,
            result: r,
            checking: _checking,
            locked: _locked,
            focused: _focus.hasFocus,
            caret: _caret,
            field: _field(),
            onTap: _locked ? null : _focus.requestFocus,
          ),
        ),
      ),
      AnimatedSize(
        duration: PorcelainTimes.quick,
        alignment: Alignment.topCenter,
        child: _read.readDigit.contains(true)
            ? Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: c.lilacPrint, shape: BoxShape.circle),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(HcWords.readDigits, style: PorcelainText.label.copyWith(color: c.lilacDeep)),
                    ),
                  ],
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
      AnimatedSize(
        duration: PorcelainTimes.glide,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: place == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 20),
                child: _Rise(
                  key: ValueKey(place.code),
                  child: _PlaceCard(place: place, fix: r is HcFix ? r : null),
                ),
              ),
      ),
      if (big && action != null) ...[const SizedBox(height: 24), action],
    ];

    return PorcelainPage(
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                PorcelainSpace.s5,
                top,
                PorcelainSpace.s5,
                big ? math.max(mq.padding.bottom, 16) + 8 : 16,
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: page),
            ),
          ),
          if (!big && action != null)
            Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, math.max(mq.padding.bottom, 12)),
              child: _Rise(child: action),
            ),
        ],
      ),
    );
  }

  /// The real field, invisible over the capsule: the phone's keyboard types into it, the capsule draws it.
  Widget _field() => Semantics(
    label: HcWords.field,
    child: Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: _text,
        focusNode: _focus,
        readOnly: _locked || _checking,
        autofocus: widget.at == HcAt.type,
        showCursor: false,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.visiblePassword,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [LengthLimitingTextInputFormatter(14)],
        onChanged: _changed,
        style: const TextStyle(color: Color(0x00000000), fontSize: 16),
        decoration: const InputDecoration.collapsed(hintText: null),
      ),
    ),
  );

  static double _nudge(double t) {
    const xs = [0.0, -7.0, 6.0, -3.0, 0.0];
    final p = t * 4;
    final i = math.min(3, p.floor());
    final f = Curves.easeInOut.transform(p - i);
    return xs[i] + (xs[i + 1] - xs[i]) * f;
  }
}

/// The one wide capsule: six places in two groups, the caret in the next, and how the look-up went in its ring.
class _Capsule extends StatelessWidget {
  const _Capsule({
    required this.read,
    required this.result,
    required this.checking,
    required this.locked,
    required this.focused,
    required this.caret,
    required this.field,
    required this.onTap,
  });

  final HcRead read;
  final HcResult? result;
  final bool checking;
  final bool locked;
  final bool focused;
  final Animation<double> caret;
  final Widget field;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final r = result;
    final (ring, width, fill) = switch (r) {
      _ when locked => (c.hairline, 1.0, c.stack1),
      HcFound() => (c.mintDeep, 2.0, c.card),
      HcFix() => (c.lilacDeep, 2.0, c.card),
      HcNone() || HcOld() => (c.ink, 2.0, c.card),
      _ => (focused ? c.ink : c.hairlineStrong, focused ? 2.0 : 1.0, c.card),
    };
    final fix = r is HcFix ? r : null;
    final code = read.code;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: PorcelainTimes.quick,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        decoration: ShapeDecoration(
          color: fill,
          shape: StadiumBorder(
            side: BorderSide(color: ring, width: width),
          ),
          shadows: locked ? null : p.shadows.floatCard,
        ),
        child: Stack(
          children: [
            ExcludeSemantics(
              child: LayoutBuilder(
                builder: (context, box) {
                  final mark = r is HcFound
                      ? RisoIcon(RisoGlyph.check, size: 24, color: c.mintDeep)
                      : checking
                      ? BreathingDots(color: c.muted)
                      : locked
                      ? RisoIcon(RisoGlyph.lock, size: 22, color: c.muted)
                      : null;
                  final slot = math.min(34.0, (box.maxWidth - 30 - 40) / 6);
                  final font = slot * .92;
                  Widget place(int i) {
                    final has = i < code.length;
                    final current = !has && i == code.length && focused && !locked;
                    final changed = fix != null && fix.at == i;
                    final ink = locked
                        ? c.muted
                        : changed
                        ? c.lilacDeep
                        : r is HcFound
                        ? c.mintDeep
                        : c.ink;
                    final ch = changed ? fix.place.code[i] : (has ? code[i] : '');
                    return SizedBox(
                      width: slot,
                      height: font * 1.9,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          if (has)
                            AnimatedSwitcher(
                              duration: PorcelainTimes.quick,
                              transitionBuilder: (child, a) => FadeTransition(
                                opacity: a,
                                child: ScaleTransition(scale: Tween(begin: .6, end: 1.0).animate(a), child: child),
                              ),
                              child: FittedBox(
                                key: ValueKey('$i$ch'),
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  ch,
                                  style: PorcelainText.display.copyWith(
                                    color: ink,
                                    fontSize: font,
                                    letterSpacing: 0,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            )
                          else if (current)
                            BlinkCaret(
                              clock: caret,
                              child: Container(
                                width: 2,
                                height: font,
                                decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(1)),
                              ),
                            )
                          else
                            Positioned(
                              bottom: font * .45,
                              child: Container(
                                width: slot * .56,
                                height: 2,
                                decoration: BoxDecoration(
                                  color: c.hairlineStrong,
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              ),
                            ),
                          // A character typed as 0 or 1: a lilac dot under it.
                          if (has && i < read.readDigit.length && read.readDigit[i])
                            Positioned(
                              bottom: font * .12,
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(color: c.lilacPrint, shape: BoxShape.circle),
                              ),
                            ),
                          // The character it changed, struck through above the one it offers.
                          if (changed)
                            Positioned(
                              top: -font * .34,
                              child: Text(
                                fix.typed,
                                style: PorcelainText.label.copyWith(
                                  color: c.muted,
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: c.ink,
                                  decorationThickness: 2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  }

                  return Row(
                    children: [
                      const SizedBox(width: 6),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < 4; i++) place(i),
                            SizedBox(
                              width: 22,
                              child: Center(
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(color: c.hairlineStrong, shape: BoxShape.circle),
                                ),
                              ),
                            ),
                            for (var i = 4; i < 6; i++) place(i),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 30,
                        child: Center(
                          child: AnimatedSwitcher(duration: PorcelainTimes.quick, child: mark ?? const SizedBox()),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Positioned.fill(child: Opacity(opacity: 0, alwaysIncludeSemantics: true, child: field)),
          ],
        ),
      ),
    );
  }
}

/// The place the code belongs to, to confirm: found, or "Did you mean".
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.place, this.fix});

  final HcPlace place;
  final HcFix? fix;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final f = fix;
    final head = f == null
        ? Text(
            HcWords.found,
            style: PorcelainText.caption.copyWith(color: c.mintDeep, fontWeight: FontWeight.w700, letterSpacing: 1.2),
          )
        : Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Did you mean '),
                for (var i = 0; i < place.code.length; i++)
                  TextSpan(
                    text: place.code[i],
                    style: TextStyle(
                      color: i == f.at ? c.lilacDeep : c.ink,
                      fontWeight: FontWeight.w800,
                      decoration: i == f.at ? TextDecoration.underline : null,
                      decorationColor: c.lilacDeep,
                      decorationThickness: 2,
                    ),
                  ),
                const TextSpan(text: '?'),
              ],
            ),
            semanticsLabel: HcWords.didYouMean(place.code),
            style: PorcelainText.headline.copyWith(color: c.ink),
          );
    return PorcelainCard(
      hero: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          head,
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconCircle(glyph: RisoGlyph.pin, kind: PorcelainKind.visit),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(place.name, style: PorcelainText.title.copyWith(color: c.ink)),
                    const SizedBox(height: 2),
                    Text(place.address, style: PorcelainText.sub.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (place.bookable case final n?)
            Text(HcWords.bookable(n), style: PorcelainText.label.copyWith(color: c.muted))
          else
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                  decoration: ShapeDecoration(color: c.mint, shape: const StadiumBorder()),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LiveDot(),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          place.open,
                          style: PorcelainText.label.copyWith(color: c.mintDeep, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                Text('${place.doctorsIn} doctors in today', style: PorcelainText.label.copyWith(color: c.muted)),
              ],
            ),
        ],
      ),
    );
  }
}

/// Rises into place once, softly.
class _Rise extends StatelessWidget {
  const _Rise({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!porcelainMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: PorcelainTimes.glide,
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}
