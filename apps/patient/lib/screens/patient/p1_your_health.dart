// G8, your health: the medical ID card builds itself as you answer. The blood group stamps on big, each allergy sticks
// on as a peach chip (tap one on the card to take it off), and what a doctor told you appears in quotes, in your words.
// Allergies autocomplete from a list, a misspelling is asked about ("Did you mean penicillin?"), and anything not on
// the list is kept as typed. Conditions are never picked from a list. The card is what shows on the lock screen in an
// emergency (PF7).
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialType, TextField, InputDecoration, InputBorder;

import '../kit.dart';
import '../sample.dart';

/// A sample of the allergen list, until the NRCeS SNOMED CT release and a doctor's review replace it (deep 01, G8).
const allergenSample = <(String, String)>[
  ('Penicillin', 'medicine'),
  ('Amoxicillin', 'medicine'),
  ('Sulfa medicines', 'medicine'),
  ('Aspirin', 'medicine'),
  ('Ibuprofen', 'medicine'),
  ('Peanuts', 'food'),
  ('Tree nuts', 'food'),
  ('Milk', 'food'),
  ('Eggs', 'food'),
  ('Wheat', 'food'),
  ('Soy', 'food'),
  ('Fish', 'food'),
  ('Shellfish', 'food'),
  ('Dust', 'around you'),
  ('Pollen', 'around you'),
  ('Latex', 'around you'),
  ('Bee stings', 'around you'),
];

/// What "No known allergies" is saved as: as said, never as "none" (G8-01).
const noKnownAllergies = 'No known allergies';

/// The list's word closest to [typed] when it looks like a slip of the keys (two letters off at most, four letters or
/// more, not already a word on the list), else null.
String? didYouMean(String typed) {
  final t = typed.trim().toLowerCase();
  if (t.length < 4) return null;
  String? best;
  var bestD = 3;
  for (final (name, _) in allergenSample) {
    final n = name.toLowerCase();
    if (n == t || n.startsWith(t)) return null;
    final d = _distance(t, n);
    if (d < bestD) {
      bestD = d;
      best = name;
    }
  }
  return best;
}

int _distance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      cur[j] = math.min(math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
    }
    prev = cur;
  }
  return prev[b.length];
}

/// Blood groups as people say them, and "Not sure".
const _groups = ['A+', 'A−', 'B+', 'B−', 'O+', 'O−', 'AB+', 'AB−'];
const _notSure = 'Not sure';

/// G8. Opens with whatever was already given (the atlas shows Priya part way: B+, peanuts, dust, and "penicilin"
/// being typed).
class YourHealth extends StatefulWidget {
  const YourHealth({super.key, this.blood, this.allergies = const [], this.typing = '', this.words = ''});

  final String? blood;
  final List<String> allergies;
  final String typing;
  final String words;

  @override
  State<YourHealth> createState() => _YourHealthState();
}

class _YourHealthState extends State<YourHealth> with SingleTickerProviderStateMixin {
  late String? _blood = widget.blood;
  late final _allergies = [...widget.allergies];
  late final _query = TextEditingController(text: widget.typing);
  late final _words = TextEditingController(text: widget.words);
  final _queryFocus = FocusNode();

  /// The card leans in a little each time something lands on it.
  late final _bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  /// In the real app: what setup kept is where this starts, and Continue keeps it ([LiveWorld]).
  var _fromSetup = false;
  var _saving = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    _words.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final live = LiveWorld.maybeOf(context);
    if (live == null || _fromSetup) return;
    _fromSetup = true;
    final s = live.setup;
    _blood = s.blood;
    _allergies
      ..clear()
      ..addAll(s.allergies);
    _words.text = s.words;
  }

  /// Continue: kept for real (in the real app), then on to the strips.
  Future<void> _continue({bool skip = false}) async {
    final live = LiveWorld.read(context);
    if (live == null) return to(context, 'G9');
    if (_saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final wrong = await live.save(
      skip
          ? SaveHealth(blood: live.setup.blood, allergies: live.setup.allergies, words: live.setup.words)
          : SaveHealth(blood: _blood, allergies: [..._allergies], words: _words.text.trim()),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = wrong;
    });
    if (wrong == null) to(context, 'G9');
  }

  @override
  void dispose() {
    _query.dispose();
    _words.dispose();
    _queryFocus.dispose();
    _bump.dispose();
    super.dispose();
  }

  void _landed() {
    HapticFeedback.selectionClick();
    if (porcelainMotion(context)) _bump.forward(from: 0);
  }

  void _pickBlood(String g) {
    setState(() => _blood = g);
    _landed();
  }

  void _add(String name) {
    final tidy = name.trim();
    if (tidy.isEmpty) return;
    final label = tidy == tidy.toLowerCase() ? tidy[0].toUpperCase() + tidy.substring(1) : tidy;
    setState(() {
      _allergies.remove(noKnownAllergies);
      if (!_allergies.any((a) => a.toLowerCase() == label.toLowerCase())) _allergies.add(label);
      _query.clear();
    });
    _landed();
  }

  void _none() {
    setState(() {
      _allergies
        ..clear()
        ..add(noKnownAllergies);
      _query.clear();
    });
    _landed();
  }

  void _remove(String a) => setState(() => _allergies.remove(a));

  /// What's typed so far, matched against the list: names that start with it first, then names that hold it.
  List<(String, String)> get _matches {
    final q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    bool taken(String n) => _allergies.any((a) => a.toLowerCase() == n.toLowerCase());
    final starts = [
      for (final e in allergenSample)
        if (e.$1.toLowerCase().startsWith(q) && !taken(e.$1)) e,
    ];
    final holds = [
      for (final e in allergenSample)
        if (!e.$1.toLowerCase().startsWith(q) && e.$1.toLowerCase().contains(q) && !taken(e.$1)) e,
    ];
    return [...starts, ...holds].take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final typed = _query.text.trim();
    final guess = didYouMean(typed);
    final matches = _matches;
    return FlowStepScaffold(
      onBack: () => back(context),
      question: 'Your health',
      line: 'Your medical ID builds as you answer.',
      action: dock('Continue', _saving ? null : _continue, busy: _saving),
      footer: Center(
        child: TextLink(label: 'Skip for now', onPressed: _saving ? null : () => _continue(skip: true)),
      ),
      body: Stacked([
        if (_note != null) Text(_note!, style: PorcelainText.sub.copyWith(color: c.ink)),
        AnimatedBuilder(
          animation: _bump,
          builder: (context, child) => Transform.scale(scale: 1 + .018 * math.sin(math.pi * _bump.value), child: child),
          child: _IdCard(blood: _blood, allergies: _allergies, words: _words.text.trim(), onRemove: _remove),
        ),
        Section(
          'Blood group',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in _groups) _Drop(g, on: _blood == g, onTap: () => _pickBlood(g)),
              _Pill(_notSure, on: _blood == _notSure, onTap: () => _pickBlood(_notSure)),
            ],
          ),
        ),
        Section(
          'Allergies',
          child: Stacked([
            _Field(
              controller: _query,
              focus: _queryFocus,
              hint: 'Type one, like penicillin',
              icon: RisoGlyph.search,
              onSubmitted: (v) {
                if (didYouMean(v) == null) _add(v);
              },
            ),
            AnimatedSize(
              duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
              alignment: Alignment.topCenter,
              child: guess != null
                  ? _Question(guess: guess, typed: typed, onYes: () => _add(guess), onKeep: () => _add(typed))
                  : matches.isNotEmpty
                  ? _Matches(matches: matches, onPick: _add)
                  : const SizedBox(width: double.infinity),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (typed.isNotEmpty && guess == null && matches.isEmpty)
                  _Pill('Add “$typed”', onTap: () => _add(typed)),
                _Pill(noKnownAllergies, on: _allergies.contains(noKnownAllergies), onTap: _none),
              ],
            ),
          ], gap: 10),
        ),
        Section(
          'What a doctor told you',
          child: Stacked([
            _Field(controller: _words, hint: 'In your own words', lines: 3),
            Text(
              'Only your words. We never pick it from a list.',
              style: PorcelainText.caption.copyWith(color: c.muted),
            ),
          ], gap: 8),
        ),
      ]),
    );
  }
}

/// The medical ID, as it will show on the lock screen: name and birth, the blood group big beside its drop, the
/// allergies as peach chips, and their words in quotes.
class _IdCard extends StatelessWidget {
  const _IdCard({required this.blood, required this.allergies, required this.words, required this.onRemove});

  final String? blood;
  final List<String> allergies;
  final String words;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final live = LiveWorld.maybeOf(context);
    final motion = porcelainMotion(context);
    final quick = motion ? PorcelainTimes.quick : const Duration(microseconds: 1);
    final b = blood;
    final known = b != null && b != _notSure;
    final small = PorcelainText.caption.copyWith(color: c.muted, fontWeight: FontWeight.w700, letterSpacing: 1.6);
    return Semantics(
      container: true,
      label: 'Your medical ID',
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(PorcelainRadius.hero),
          border: Border.all(color: c.hairline),
          boxShadow: p.shadows.floatHero,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('MEDICAL ID', style: small)),
                const AMark(size: 20),
              ],
            ),
            const SizedBox(height: 8),
            Text(live?.me.name ?? Sample.meFull, style: PorcelainText.headline.copyWith(color: c.ink)),
            if (live == null || live.me.born.isNotEmpty)
              Text('Born ${live?.me.born ?? 'March 2004'}', style: PorcelainText.sub.copyWith(color: c.muted)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 116,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _DropMark(size: 34, filled: known),
                          const SizedBox(width: 6),
                          Flexible(
                            child: AnimatedSwitcher(
                              duration: motion ? const Duration(milliseconds: 420) : const Duration(microseconds: 1),
                              switchInCurve: Curves.easeOutBack,
                              transitionBuilder: (child, a) => ScaleTransition(
                                scale: Tween(begin: 1.6, end: 1.0).animate(a),
                                child: FadeTransition(opacity: a, child: child),
                              ),
                              child: Text(
                                known ? b : '?',
                                key: ValueKey(b),
                                maxLines: 1,
                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                                style: PorcelainText.display.copyWith(
                                  fontSize: 44,
                                  height: 1,
                                  color: known ? c.ink : c.faint,
                                  letterSpacing: -1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(b == _notSure ? 'NOT SURE' : 'BLOOD', style: small),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('ALLERGIES', style: small),
                      const SizedBox(height: 8),
                      AnimatedSize(
                        duration: quick,
                        alignment: Alignment.topLeft,
                        child: allergies.isEmpty
                            ? Text('Add any you have', style: PorcelainText.sub.copyWith(color: c.faint))
                            : Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final a in allergies)
                                    _Pop(
                                      key: ValueKey(a),
                                      child: _CardChip(a, onRemove: () => onRemove(a)),
                                    ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: quick,
              alignment: Alignment.topLeft,
              child: words.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('“$words”', style: PorcelainText.body.copyWith(color: c.ink)),
                          const SizedBox(height: 4),
                          Text('IN MY WORDS', style: small),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            Container(height: 1, color: c.hairline),
            const SizedBox(height: 10),
            Row(
              children: [
                RisoIcon(RisoGlyph.lock, size: 16, color: c.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'On your lock screen in an emergency',
                    style: PorcelainText.caption.copyWith(color: c.muted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// An allergy on the card: peach, and tapping it takes it off.
class _CardChip extends StatelessWidget {
  const _CardChip(this.label, {required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final none = label == noKnownAllergies;
    final pal = PorcelainKind.now.palette(c);
    return Pressable(
      onTap: onRemove,
      semanticLabel: none ? label : '$label. Tap to take it off',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
        decoration: ShapeDecoration(
          shape: StadiumBorder(side: BorderSide(color: none ? c.hairline : pal.print)),
          color: none ? c.card : pal.fill,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                style: PorcelainText.label.copyWith(color: none ? c.ink : pal.deep, fontWeight: FontWeight.w700),
              ),
            ),
            if (!none) ...[const SizedBox(width: 4), RisoIcon(RisoGlyph.close, size: 12, color: pal.deep)],
          ],
        ),
      ),
    );
  }
}

/// Something that pops in the first time it's built (a chip landing on the card).
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: porcelainMotion(context) ? 0 : 1, end: 1),
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutBack,
    builder: (context, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: .5 + .5 * t, child: child),
    ),
    child: child,
  );
}

/// A blood group to pick: a round chip; chosen, it fills blush with the drop beside the group.
class _Drop extends StatelessWidget {
  const _Drop(this.group, {required this.on, required this.onTap});

  final String group;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainKind.fam.palette(c);
    return Semantics(
      selected: on,
      button: true,
      label: 'Blood group ${group.replaceAll('−', ' negative').replaceAll('+', ' positive')}',
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
          constraints: const BoxConstraints(minWidth: 60, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: on ? pal.print : c.hairline)),
            color: on ? pal.fill : c.card,
          ),
          child: ExcludeSemantics(
            child: Text(
              group,
              textAlign: TextAlign.center,
              style: PorcelainText.row.copyWith(color: on ? pal.deep : c.ink, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

/// A plain choice capsule ("Not sure", "No known allergies", "Add …").
class _Pill extends StatelessWidget {
  const _Pill(this.label, {this.on = false, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Semantics(
      selected: on,
      button: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: porcelainMotion(context) ? PorcelainTimes.quick : const Duration(microseconds: 1),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: ShapeDecoration(
            shape: StadiumBorder(side: BorderSide(color: on ? c.ink : c.hairline)),
            color: on ? c.ink : c.card,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (on) ...[
                RisoIcon(RisoGlyph.check, size: 16, color: c.inkOn, printed: false),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  style: PorcelainText.sub.copyWith(color: on ? c.inkOn : c.ink, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Did you mean penicillin?" with Yes and Keep mine: always a question, and what was typed stays theirs (G8-02).
class _Question extends StatelessWidget {
  const _Question({required this.guess, required this.typed, required this.onYes, required this.onKeep});

  final String guess;
  final String typed;
  final VoidCallback onYes;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(color: c.lilac, borderRadius: BorderRadius.circular(PorcelainRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Did you mean '),
                TextSpan(
                  text: guess.toLowerCase(),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(text: '?'),
              ],
            ),
            style: PorcelainText.body.copyWith(color: c.lilacDeep),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CapsuleButton(label: 'Yes, $guess', onPressed: onYes),
              CapsuleButton(label: 'Keep “$typed”', onPressed: onKeep, tone: CapsuleTone.white),
            ],
          ),
        ],
      ),
    );
  }
}

/// The list's names that fit what's typed, in a white card under the field.
class _Matches extends StatelessWidget {
  const _Matches({required this.matches, required this.onPick});

  final List<(String, String)> matches;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(PorcelainRadius.card),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatChrome,
      ),
      child: Column(
        children: [
          for (var i = 0; i < matches.length; i++) ...[
            if (i > 0) Container(height: 1, margin: const EdgeInsets.only(left: 18), color: c.hairline),
            Pressable(
              onTap: () => onPick(matches[i].$1),
              semanticLabel: '${matches[i].$1}, ${matches[i].$2}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(matches[i].$1, style: PorcelainText.row.copyWith(color: c.ink)),
                    ),
                    Text(matches[i].$2, style: PorcelainText.caption.copyWith(color: c.muted)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A white field holding a controller (the allergy search, their words).
class _Field extends StatelessWidget {
  const _Field({required this.controller, required this.hint, this.focus, this.icon, this.lines = 1, this.onSubmitted});

  final TextEditingController controller;
  final FocusNode? focus;
  final String hint;
  final RisoGlyph? icon;
  final int lines;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final c = p.colors;
    final style = PorcelainText.body.copyWith(color: c.ink);
    final g = icon;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(lines > 1 ? PorcelainRadius.card : 26),
        border: Border.all(color: c.hairline),
        boxShadow: p.shadows.floatChrome,
      ),
      child: Row(
        crossAxisAlignment: lines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          if (g != null) ...[RisoIcon(g, size: 20, color: c.muted), const SizedBox(width: 10)],
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: controller,
                focusNode: focus,
                minLines: lines,
                maxLines: lines == 1 ? 1 : null,
                style: style,
                cursorColor: c.ink,
                textInputAction: lines == 1 ? TextInputAction.done : TextInputAction.newline,
                onSubmitted: onSubmitted,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: style.copyWith(color: c.faint),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A blood drop drawn riso style: an ink line over a blush print a little off register; empty until a group is known.
class _DropMark extends StatelessWidget {
  const _DropMark({required this.size, required this.filled});

  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final pal = PorcelainKind.fam.palette(c);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: filled ? 1 : 0),
      duration: porcelainMotion(context) ? const Duration(milliseconds: 420) : const Duration(microseconds: 1),
      builder: (context, t, _) => CustomPaint(
        size: Size(size * .78, size),
        painter: _DropPainter(ink: filled ? c.ink : c.faint, print: pal.print, fill: t),
      ),
    );
  }
}

class _DropPainter extends CustomPainter {
  _DropPainter({required this.ink, required this.print, required this.fill});

  final Color ink;
  final Color print;
  final double fill;

  Path _drop(Size s, Offset o) {
    final w = s.width, h = s.height;
    return Path()
      ..moveTo(o.dx + w / 2, o.dy + h * .04)
      ..cubicTo(o.dx + w * .62, o.dy + h * .26, o.dx + w * .96, o.dy + h * .5, o.dx + w * .96, o.dy + h * .66)
      ..arcToPoint(Offset(o.dx + w * .04, o.dy + h * .66), radius: Radius.circular(w * .46))
      ..cubicTo(o.dx + w * .04, o.dy + h * .5, o.dx + w * .38, o.dy + h * .26, o.dx + w / 2, o.dy + h * .04)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (fill > 0) {
      canvas.drawPath(_drop(size, Offset(2 * fill, 2 * fill)), Paint()..color = print.withValues(alpha: fill));
    }
    canvas.drawPath(
      _drop(size, Offset.zero),
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.ink != ink || old.print != print || old.fill != fill;
}
