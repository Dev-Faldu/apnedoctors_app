import 'package:flutter/foundation.dart';

import 'basics.dart';

/// G7 · the short name: what Today calls you, worked out from the whole name as typed in one field, and shown for the
/// person to confirm ("We'll call you Priya. Change").
///
/// - Titles at the start are dropped: Dr, Mr, Mrs, Ms, Shri, Smt, Kumari, Sardar, with or without a dot.
/// - A single letter is an initial: "K. Priya", "K Priya" and "Priya K" give Priya.
/// - "Priya Sharma" gives Priya; "Mary Ann Joseph" asks "Mary or Mary Ann?".
/// - "Rameshbhai" and "Priyaben" are kept as typed, and so is a "bhai" or "ben" typed as its own word.
/// - A one-word name is used as it is; so is a name that is only initials.
/// - Scripts are kept exactly (G7-01): Devanagari and Gujarati have no capitals and no initials with dots.
///
/// The short name is saved as `first_name` and everything else, in the order typed, as `last_name`, so the whole name
/// on a doctor's paper is still the person's own.
@immutable
class ShortName {
  const ShortName({required this.called, required this.rest, this.choices = const [], this.asks = false});

  /// What Today calls you. Empty when the rule asks and nothing has been picked yet.
  final String called;

  /// Everything else, in the order typed (titles dropped).
  final String rest;

  /// What it could be, shortest first ("Priya", "Priya Sharma"): shown when the person taps Change.
  final List<String> choices;

  /// The rule can't tell ("Mary or Mary Ann?"): the first two [choices] are asked, and nothing is used until one is
  /// picked.
  final bool asks;

  /// Shortened from what was typed, so it's worth saying ("We'll call you Priya").
  bool get shortened => choices.length > 1;

  /// Each part fits what the server keeps (40 each, G7-03).
  bool get fits => called.length <= NameRules.maxLength && rest.length <= NameRules.maxLength;

  @override
  bool operator ==(Object other) =>
      other is ShortName &&
      other.called == called &&
      other.rest == rest &&
      other.asks == asks &&
      listEquals(other.choices, choices);

  @override
  int get hashCode => Object.hash(called, rest, asks, Object.hashAll(choices));

  @override
  String toString() => 'ShortName($called | $rest${asks ? ', asks' : ''} $choices)';
}

abstract final class ShortNames {
  static const titles = {'dr', 'mr', 'mrs', 'ms', 'shri', 'smt', 'kumari', 'sardar'};

  /// Words that belong with the name before them: how people want to be called.
  static const suffixes = {'bhai', 'ben'};

  /// The longest whole name the field takes: a short name and the rest, 40 each.
  static const fieldMax = NameRules.maxLength * 2 + 1;

  static final _initial = RegExp(r"^\p{L}\p{M}*(?:\.\p{L}\p{M}*)*\.?$", unicode: true);
  static final _glued = RegExp(r"^((?:\p{L}\.)+)(\p{L}\p{M}*\p{L}.*)$", unicode: true);
  static final _letter = RegExp(r'\p{L}', unicode: true);

  /// The words as typed, tidied ("priya sharma" → "Priya Sharma"), with initials glued to a name split off
  /// ("K.Priya" → "K.", "Priya").
  static List<String> words(String raw) {
    final n = NameRules.tidy(raw);
    if (n.isEmpty) return const [];
    return [
      for (final w in n.split(' '))
        if (_glued.firstMatch(w) case final m?) ...[m.group(1)!, m.group(2)!] else w,
    ];
  }

  /// "K", "K.", "A.R.": every part a single letter.
  static bool isInitial(String w) =>
      _initial.hasMatch(w) && _letter.allMatches(w).length == w.split('.').where((p) => p.isNotEmpty).length;

  static bool _title(String w) => titles.contains(w.toLowerCase().replaceAll('.', ''));

  /// The rule, with [picked] when the person chose one of the choices (or the rule's question).
  static ShortName of(String raw, {String? picked}) {
    var w = words(raw);
    if (w.isEmpty) return const ShortName(called: '', rest: '');
    // titles at the start, never the last word left (someone named Kumari keeps her name)
    while (w.length > 1 && _title(w.first)) {
      w = w.sublist(1);
    }
    if (w.length == 1) return ShortName(called: w.single, rest: '', choices: [w.single]);
    final start = w.indexWhere((x) => !isInitial(x));
    if (start < 0) {
      final all = w.join(' ');
      return ShortName(called: all, rest: '', choices: [all]);
    }
    // the core: the first name, with a bhai or ben typed after it
    var coreEnd = start + 1;
    if (coreEnd < w.length && suffixes.contains(w[coreEnd].toLowerCase())) coreEnd++;
    // the choices grow word by word over the names after the core (initials stay in the rest), three at most
    final taken = <List<int>>[
      [for (var i = start; i < coreEnd; i++) i],
    ];
    for (var i = coreEnd; i < w.length && taken.length < 3; i++) {
      if (isInitial(w[i])) continue;
      taken.add([...taken.last, i]);
    }
    String say(List<int> idx) => idx.map((i) => w[i]).join(' ');
    String restOf(List<int> idx) => [
      for (var i = 0; i < w.length; i++)
        if (!idx.contains(i)) w[i],
    ].join(' ');
    final choices = [for (final t in taken) say(t)];
    // "Mary Ann Joseph": a name right after the core and another after that, so it may be a double first name
    final namesAfter = [
      for (var i = coreEnd; i < w.length; i++)
        if (!isInitial(w[i])) i,
    ];
    final asks = coreEnd < w.length && !isInitial(w[coreEnd]) && namesAfter.length >= 2;
    final at = picked == null ? -1 : choices.indexOf(picked);
    if (at >= 0) return ShortName(called: choices[at], rest: restOf(taken[at]), choices: choices, asks: asks);
    if (asks) return ShortName(called: '', rest: '', choices: choices, asks: true);
    return ShortName(called: choices.first, rest: restOf(taken.first), choices: choices);
  }
}
