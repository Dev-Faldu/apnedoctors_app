import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

/// For a screen that changes its step in place, under a button that stays put (About you, the card, your space, a
/// parent's yes): a step that has just arrived ignores taps for a beat, so a quick double tap moves one step, never
/// two. Without it, a double tap on Next after the name skipped the birth step and asked "Born in March 2004?" about a
/// date nobody picked; a third tap could save it, and a birth date can't change once saved (J-13).
mixin StepPace<T extends StatefulWidget> on State<T> {
  /// Long enough to swallow the second tap of a double tap; far shorter than anyone needs to read a new step.
  static const beat = Duration(milliseconds: 400);

  DateTime? _movedAt;
  var _left = false;

  /// Call when the step changes.
  void stepMoved() => _movedAt = clock.now();

  /// True while the step that just arrived is still settling, or once this screen has handed off to the next page:
  /// taps on its actions are ignored.
  bool get stepSettling {
    if (_left) return true;
    final at = _movedAt;
    return at != null && clock.now().difference(at) < beat;
  }

  /// Hands off to the next page, once: while this page is still leaving (its route's move takes most of a second), a
  /// second tap would hand off again, and save again on the way (J-13).
  void leave(VoidCallback go) {
    if (_left) return;
    _left = true;
    go();
  }
}
