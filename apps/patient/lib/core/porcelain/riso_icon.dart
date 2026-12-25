import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'porcelain.dart';
import 'svg_path.dart';

/// Porcelain's icons (3-icons.md): round ink lines on a 24 grid with one small pastel shape printed slightly off the
/// line, like a riso print. Each shows the real thing. Paths are copied from the founder's boards.
enum RisoGlyph {
  /// Today: a sun rising on a horizon line (print: peach half disc).
  today,

  /// Discover: a four-point sparkle with a small plus.
  discover,

  /// Fam: the bow with two loops, tails and a knot (print: blush loops).
  fam,

  /// Care: a stethoscope whose loop echoes the a.
  care,

  /// A visit or token: a ticket with notches and a dotted tear line (print: sky).
  ticket,

  /// A lab test or report: a tube, half filled, with a bubble (print: mint liquid).
  tube,

  /// A medicine: a capsule at an angle (print: peach half).
  capsule,

  /// Later, time: a clock (print: lilac disc).
  clock,

  /// Updates: a bell with a clapper.
  bell,

  /// Search: a lens.
  search,

  /// A place: a pin with a hollow centre.
  pin,

  /// Private: a padlock (print: lilac body).
  lock,

  /// A message, the body's chat: a bubble with three dots (print: peach).
  chat,

  /// Records: a sheet with a folded corner (print: mint).
  records,

  /// An allergy: a medical tag with a hole and an exclamation mark (print: blush).
  allergy,

  /// A vaccine: a syringe at an angle, half filled (print: sky).
  vaccine,

  /// Steps: two footprints, one a step ahead (print: mint).
  steps,

  /// Heart rate: a heart with a pulse through it (print: blush).
  heart,

  /// Blood pressure: a gauge with its needle (print: sky).
  pressure,

  /// Glucose: a drop with a shine (print: peach).
  drop,

  /// A watch on its strap (print: lilac face).
  watch,

  /// This phone (print: sky screen).
  mobile,
  rupee,

  /// A day or a list: a card with lines (print: sky).
  calendar,

  /// Night: a crescent (print: lilac).
  moon,

  /// Weather: the turning sun.
  sun,

  /// Pro's patients: two people, one behind the other (board ProToday's bar; print: the role's fill).
  patients,

  /// Pro's studio: a video camera (board ProToday's bar).
  studio,

  /// Take a photo: a camera with its lens.
  camera,

  /// A degree: a graduation cap.
  degree,

  /// A photo ID card.
  idcard,

  /// A call.
  phone,

  /// Speak.
  mic,

  /// Done: a check.
  check,

  /// Back.
  back,

  /// A row's chevron.
  forward,

  /// Open below.
  down,

  /// Close.
  close,

  /// Add.
  plus,

  /// The body's chat: Brain, two halves and a fold (board Your body's chat; print: lilac).
  brain,

  /// The body's chat: Gut, one gentle loop (board Your body's chat; print: a peach band).
  gut,

  /// The body's chat: Eyes, an eye with its pupil (board Your body's chat; print: sky).
  eyes;

  _GlyphData get _data => _glyphs[this]!;
}

class _GlyphData {
  const _GlyphData({
    this.lines = const [],
    this.print,
    this.printCircles = const [],
    this.rings = const [],
    this.dots = const [],
    this.dotted = const [],
    this.stroke = 1.7,
    this.printOffset = 1.3,
    this.printKind,
    this.capsule = false,
    this.printStroke,
  });

  /// The print drawn as a band of this width along [print] instead of filled (the board's Gut).
  final double? printStroke;

  /// The capsule (board: Widgets): a 16 × 7 pill turned −30° about (12, 12.5), drawn as a rounded rect.
  final bool capsule;

  /// Stroked ink paths.
  final List<String> lines;

  /// The filled pastel shape, drawn first and shifted right and down.
  final String? print;
  final List<(double, double, double)> printCircles;

  /// Stroked circles (x, y, r).
  final List<(double, double, double)> rings;

  /// Solid ink dots (x, y, r).
  final List<(double, double, double)> dots;

  /// Dotted lines (the ticket's tear line).
  final List<String> dotted;
  final double stroke;
  final double printOffset;

  /// The pastel this icon prints in when no role says otherwise.
  final PorcelainKind? printKind;
}

const _ticket =
    'M4 8a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v1.5a2.5 2.5 0 0 0 0 5V16a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-1.5a2.5 2.5 0 0 0 0-5z';
const _bow = 'M12 11C9 6.5 3.5 6.5 3.5 10.5S9 14 12 11zM12 11c3-4.5 8.5-4.5 8.5-.5S15 14 12 11z';
const _chat =
    'M4.5 6.5a2.5 2.5 0 0 1 2.5-2.5h10a2.5 2.5 0 0 1 2.5 2.5v7a2.5 2.5 0 0 1-2.5 2.5H10l-4 3.5V16h0a1.5 1.5 0 0 1-1.5-1.5z';
const _sheet = 'M7 3.5h7l4.5 4.5v11A1.5 1.5 0 0 1 17 20.5H7A1.5 1.5 0 0 1 5.5 19V5A1.5 1.5 0 0 1 7 3.5z';
const _card = 'M6 4.5h12a1.5 1.5 0 0 1 1.5 1.5v13a1.5 1.5 0 0 1-1.5 1.5H6A1.5 1.5 0 0 1 4.5 19V6A1.5 1.5 0 0 1 6 4.5z';
const _tag = 'M9 3.5h6l3 3v12a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2v-12z';
const _moon = 'M15.5 4.5a7.5 7.5 0 1 0 4 12.5 6.5 6.5 0 0 1-4-12.5z';
const _sparkle = 'M11 4c.7 3.8 2.4 5.5 6.2 6.2-3.8.7-5.5 2.4-6.2 6.2-.7-3.8-2.4-5.5-6.2-6.2C8.6 9.5 10.3 7.8 11 4z';
const _glyphs = <RisoGlyph, _GlyphData>{
  RisoGlyph.today: _GlyphData(
    lines: ['M7 16.5a5 5 0 0 1 10 0M3.5 16.5h17M12 7V5M6.6 10.1 5.2 8.7M17.4 10.1l1.4-1.4M8.5 19.5h7'],
    print: 'M7 16.5a5 5 0 0 1 10 0z',
    printOffset: 1.2,
    printKind: PorcelainKind.now,
  ),
  RisoGlyph.discover: _GlyphData(
    lines: [_sparkle, 'M18.5 15.5v4M16.5 17.5h4'],
    print: _sparkle,
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.fam: _GlyphData(
    lines: [_bow, 'M11 12l-2.5 7M13 12l2.5 7'],
    print: _bow,
    dots: [(12, 11.3, 1.4)],
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.fam,
  ),
  RisoGlyph.care: _GlyphData(
    lines: ['M5.5 3.5v5a4 4 0 0 0 8 0v-5M9.5 12.5v2a4.5 4.5 0 0 0 9 0V13'],
    rings: [(18.5, 11, 2)],
    printCircles: [(18.5, 11, 2)],
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.ticket: _GlyphData(
    lines: [_ticket],
    print: _ticket,
    dotted: ['M14.5 7.5v9'],
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.tube: _GlyphData(
    lines: ['M8 3.5h8M9.5 3.5v13a2.5 2.5 0 0 0 5 0v-13M9.5 11h5'],
    print: 'M9.5 11h5v5.5a2.5 2.5 0 0 1-5 0z',
    dots: [(12, 7.5, 0.95)],
    printOffset: 1.4,
    printKind: PorcelainKind.report,
  ),
  RisoGlyph.capsule: _GlyphData(capsule: true, stroke: 1.8, printKind: PorcelainKind.now),
  RisoGlyph.clock: _GlyphData(
    lines: ['M12 8v4.5l3 2'],
    rings: [(12, 12, 8)],
    printCircles: [(12, 12, 8)],
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.bell: _GlyphData(
    lines: ['M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z', 'M10 20.5a2.2 2.2 0 0 0 4 0'],
    stroke: 1.6,
  ),
  RisoGlyph.search: _GlyphData(lines: ['M16 16l4 4'], rings: [(11, 11, 6.5)]),
  RisoGlyph.pin: _GlyphData(lines: ['M12 21s-6-5.6-6-11a6 6 0 0 1 12 0c0 5.4-6 11-6 11z'], rings: [(12, 10, 2.2)]),
  RisoGlyph.lock: _GlyphData(
    lines: ['M8 10.5V8a4 4 0 0 1 8 0v2.5', 'M8 10.5h8a3 3 0 0 1 3 3v4a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3v-4a3 3 0 0 1 3-3z'],
    print: 'M8 10.5h8a3 3 0 0 1 3 3v4a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3v-4a3 3 0 0 1 3-3z',
    stroke: 1.8,
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.chat: _GlyphData(
    lines: [_chat],
    print: _chat,
    dots: [(9, 10, 1), (12, 10, 1), (15, 10, 1)],
    printKind: PorcelainKind.now,
  ),
  RisoGlyph.records: _GlyphData(
    lines: [_sheet, 'M14 3.5V8h4.5M8.5 13h7M8.5 16.5h5'],
    print: _sheet,
    printKind: PorcelainKind.report,
  ),
  RisoGlyph.allergy: _GlyphData(
    lines: [_tag, 'M12 10.5v4.2'],
    print: _tag,
    rings: [(12, 6.9, 1.1)],
    dots: [(12, 17.4, 1)],
    printKind: PorcelainKind.fam,
  ),
  RisoGlyph.vaccine: _GlyphData(
    lines: ['M5.6 15.6l7.5-7.5 2.8 2.8-7.5 7.5z', 'M7 17l-3 3M14.5 9.5l3-3M15.8 4.8l3.4 3.4M12.3 7.3l5.4 5.4'],
    print: 'M5.6 15.6l3.8-3.8 2.8 2.8-3.8 3.8z',
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.steps: _GlyphData(
    lines: [
      'M7.6 4.5c1.8 0 2.8 1.8 2.8 4.2 0 2-.7 3.5-1.1 4.9H6.2C5.7 12.2 4.8 10.7 4.8 8.7c0-2.4 1-4.2 2.8-4.2z',
      'M6.3 15.4h2.9v1.2a1.45 1.45 0 0 1-2.9 0z',
      'M16.4 7.5c1.8 0 2.8 1.8 2.8 4.2 0 2-.9 3.5-1.4 4.9h-2.9c-.4-1.4-1.1-2.9-1.1-4.9 0-2.4 1-4.2 2.6-4.2z',
      'M14.9 18.4h2.9v1.2a1.45 1.45 0 0 1-2.9 0z',
    ],
    print: 'M7.6 4.5c1.8 0 2.8 1.8 2.8 4.2 0 2-.7 3.5-1.1 4.9H6.2C5.7 12.2 4.8 10.7 4.8 8.7c0-2.4 1-4.2 2.8-4.2z',
    printKind: PorcelainKind.report,
  ),
  RisoGlyph.heart: _GlyphData(
    lines: [
      'M12 19.6s-7.3-4.4-7.3-9.9A4 4 0 0 1 12 7.4a4 4 0 0 1 7.3 2.3c0 5.5-7.3 9.9-7.3 9.9z',
      'M7.4 12.4h2.3l1.3-2.2 1.9 4.3 1.3-2.1h2.4',
    ],
    print: 'M12 19.6s-7.3-4.4-7.3-9.9A4 4 0 0 1 12 7.4a4 4 0 0 1 7.3 2.3c0 5.5-7.3 9.9-7.3 9.9z',
    printKind: PorcelainKind.fam,
  ),
  RisoGlyph.brain: _GlyphData(
    lines: [
      'M8.5 18.5a3.5 3.5 0 0 1-3-5.3 3.5 3.5 0 0 1 1.6-5.6A3.3 3.3 0 0 1 12 5.5a3.3 3.3 0 0 1 4.9 2.1 3.5 3.5 0 0 1 1.6 5.6 3.5 3.5 0 0 1-3 5.3z',
      'M12 5.8v12.4M9 11.5c1.2 0 2-.7 3-1.6M15 13c-1.2 0-2 .6-3 1.4',
    ],
    print: 'M8.5 18.5a3.5 3.5 0 0 1-3-5.3 3.5 3.5 0 0 1 1.6-5.6A3.3 3.3 0 0 1 12 5.5a3.3 3.3 0 0 1 4.9 2.1 3.5 3.5 0 0 1 1.6 5.6 3.5 3.5 0 0 1-3 5.3z',
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.gut: _GlyphData(
    lines: ['M7 6.5h8.5a3 3 0 0 1 0 6H9a2.5 2.5 0 0 0 0 5h8'],
    print: 'M7 6.5h8.5a3 3 0 0 1 0 6H9a2.5 2.5 0 0 0 0 5h8',
    printStroke: 3.4,
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.now,
  ),
  RisoGlyph.eyes: _GlyphData(
    lines: ['M3.5 12s3.2-5.5 8.5-5.5 8.5 5.5 8.5 5.5-3.2 5.5-8.5 5.5S3.5 12 3.5 12z'],
    print: 'M3.5 12s3.2-5.5 8.5-5.5 8.5 5.5 8.5 5.5-3.2 5.5-8.5 5.5S3.5 12 3.5 12z',
    dots: [(12, 12, 2.4)],
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.pressure: _GlyphData(
    lines: ['M12 12.5l3.4-3.3', 'M7.3 12.5h1.5M15.2 12.5h1.5M12 7.8v1.5M8.7 9.2l1 1', 'M9.2 17.6h5.6'],
    rings: [(12, 12.5, 7.6)],
    dots: [(12, 12.5, 1.1)],
    printCircles: [(12, 12.5, 7.6)],
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.drop: _GlyphData(
    lines: [
      'M12 3.6c3 3.7 5.7 6.9 5.7 10.2a5.7 5.7 0 0 1-11.4 0c0-3.3 2.7-6.5 5.7-10.2z',
      'M9.4 14.4a2.7 2.7 0 0 0 2.3 2.5',
    ],
    print: 'M12 3.6c3 3.7 5.7 6.9 5.7 10.2a5.7 5.7 0 0 1-11.4 0c0-3.3 2.7-6.5 5.7-10.2z',
    printKind: PorcelainKind.now,
  ),
  RisoGlyph.watch: _GlyphData(
    lines: [
      'M8.6 6.8h6.8a2.1 2.1 0 0 1 2.1 2.1v6.2a2.1 2.1 0 0 1-2.1 2.1H8.6a2.1 2.1 0 0 1-2.1-2.1V8.9a2.1 2.1 0 0 1 2.1-2.1z',
      'M9.2 6.8l.6-3.3h4.4l.6 3.3M9.2 17.2l.6 3.3h4.4l.6-3.3',
      'M17.5 11h1',
      'M12 9.6V12l1.5 1',
    ],
    print: 'M8.6 6.8h6.8a2.1 2.1 0 0 1 2.1 2.1v6.2a2.1 2.1 0 0 1-2.1 2.1H8.6a2.1 2.1 0 0 1-2.1-2.1V8.9a2.1 2.1 0 0 1 2.1-2.1z',
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.mobile: _GlyphData(
    lines: [
      'M8.6 3.4h6.8a1.6 1.6 0 0 1 1.6 1.6v14a1.6 1.6 0 0 1-1.6 1.6H8.6A1.6 1.6 0 0 1 7 19V5a1.6 1.6 0 0 1 1.6-1.6z',
      'M10.8 17.8h2.4',
    ],
    print: 'M8.6 5.4h6.8v10.6H8.6z',
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.rupee: _GlyphData(
    lines: ['M9.2 7.4h5.6', 'M9.2 10.2h5.6', 'M10.6 7.4c2.4 0 3.4 1.2 3.4 2.8s-1.2 2.8-3.4 2.8H9.4l5 4.8'],
    rings: [(12, 12, 8.6)],
    printCircles: [(12, 12, 8.6)],
    printKind: PorcelainKind.now,
  ),
  RisoGlyph.calendar: _GlyphData(
    lines: [_card, 'M8.5 9h7M8.5 12.5h7M8.5 16h4'],
    print: _card,
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.moon: _GlyphData(lines: [_moon], print: _moon, printKind: PorcelainKind.later),
  RisoGlyph.sun: _GlyphData(
    lines: ['M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4'],
    rings: [(12, 12, 4)],
  ),
  RisoGlyph.patients: _GlyphData(
    lines: ['M3.5 19a5.5 5.5 0 0 1 11 0M15.5 5.5a3 3 0 0 1 0 5.5M17.5 14a5 5 0 0 1 3 5'],
    rings: [(9, 8, 3)],
    printCircles: [(9, 8, 3)],
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.studio: _GlyphData(
    lines: ['M4.5 7.5a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-8a2 2 0 0 1-2-2z', 'M16.5 10.5l3.5-2v7l-3.5-2'],
    print: 'M4.5 7.5a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-8a2 2 0 0 1-2-2z',
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.camera: _GlyphData(
    lines: ['M3.5 9a2 2 0 0 1 2-2h2.2l1.6-2.2h5.4L16.3 7h2.2a2 2 0 0 1 2 2v8.5a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z'],
    print: 'M3.5 9a2 2 0 0 1 2-2h2.2l1.6-2.2h5.4L16.3 7h2.2a2 2 0 0 1 2 2v8.5a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z',
    rings: [(12, 13, 3.4)],
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.visit,
  ),
  RisoGlyph.degree: _GlyphData(
    lines: ['M2.5 9.5L12 5l9.5 4.5L12 14z', 'M6.5 11.8v3.7c0 1.6 2.5 3 5.5 3s5.5-1.4 5.5-3v-3.7M21.5 9.5v5'],
    print: 'M2.5 9.5L12 5l9.5 4.5L12 14z',
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.later,
  ),
  RisoGlyph.idcard: _GlyphData(
    lines: ['M3.5 7a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z', 'M13.5 10h4M13.5 13.5h3'],
    print: 'M3.5 7a2 2 0 0 1 2-2h13a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z',
    rings: [(8.5, 10.5, 2)],
    stroke: 1.6,
    printOffset: 1.2,
    printKind: PorcelainKind.fam,
  ),
  RisoGlyph.phone: _GlyphData(
    lines: [
      'M6.5 3.5h3l1.5 4-2 1.3a10 10 0 0 0 5.2 5.2l1.3-2 4 1.5v3a2 2 0 0 1-2 2A16 16 0 0 1 4.5 5.5a2 2 0 0 1 2-2z',
    ],
    stroke: 1.8,
  ),
  RisoGlyph.mic: _GlyphData(
    lines: ['M12 3.5a3 3 0 0 1 3 3v5a3 3 0 0 1-6 0v-5a3 3 0 0 1 3-3z', 'M6 11.5a6 6 0 0 0 12 0M12 17.5v3'],
    stroke: 1.8,
  ),
  RisoGlyph.check: _GlyphData(lines: ['M5 12.5l4.5 4.5L19 7.5'], stroke: 2.4),
  RisoGlyph.back: _GlyphData(lines: ['M15 5l-7 7 7 7'], stroke: 2),
  RisoGlyph.forward: _GlyphData(lines: ['M9 6l6 6-6 6'], stroke: 2),
  RisoGlyph.down: _GlyphData(lines: ['M6 9l6 6 6-6'], stroke: 2),
  RisoGlyph.close: _GlyphData(lines: ['M6 6l12 12M18 6L6 18'], stroke: 2),
  RisoGlyph.plus: _GlyphData(lines: ['M12 5v14M5 12h14'], stroke: 2),
};

final _pathCache = <String, Path>{};
Path _path(String d) => _pathCache.putIfAbsent(d, () => parseSvgPath(d));

/// One Porcelain icon. [print] overrides the pastel (a role's fill); `null` uses the icon's own kind. Inactive tabs
/// pass `printed: false` and a muted [color]. With [alive], the icon makes its one small move (3-icons.md), unless
/// motion is off.
class RisoIcon extends StatefulWidget {
  const RisoIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.print,
    this.printed = true,
    this.alive = false,
    this.semanticLabel,
  });

  final RisoGlyph glyph;
  final double size;
  final Color? color;
  final Color? print;
  final bool printed;
  final bool alive;
  final String? semanticLabel;

  @override
  State<RisoIcon> createState() => _RisoIconState();
}

class _RisoIconState extends State<RisoIcon> with TickerProviderStateMixin {
  AnimationController? _move;

  Duration? get _period => switch (widget.glyph) {
    RisoGlyph.ticket => const Duration(seconds: 7),
    RisoGlyph.tube => const Duration(milliseconds: 3200),
    RisoGlyph.fam => const Duration(milliseconds: 4500),
    RisoGlyph.bell => const Duration(seconds: 8),
    RisoGlyph.sun => const Duration(seconds: 18),
    RisoGlyph.today => const Duration(seconds: 4),
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RisoIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final want = widget.alive && _period != null && porcelainMotion(context);
    if (want && _move == null) {
      _move = AnimationController(vsync: this, duration: _period)..repeat();
    } else if (!want && _move != null) {
      _move!.dispose();
      _move = null;
    }
  }

  @override
  void dispose() {
    _move?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final data = widget.glyph._data;
    final print = widget.printed ? (widget.print ?? data.printKind?.palette(p.colors).print) : null;
    // Moving, the painter repaints itself from the clock (no rebuild a frame) on its own layer, so an icon's one move
    // never redraws the card or the page it sits on.
    final painter = CustomPaint(
      size: Size.square(widget.size),
      painter: _RisoPainter(widget.glyph, widget.color ?? p.colors.ink, print, _move),
    );
    final child = _move == null ? painter : RepaintBoundary(child: painter);
    return Semantics(
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel == null,
      child: SizedBox.square(dimension: widget.size, child: child),
    );
  }
}

class _RisoPainter extends CustomPainter {
  _RisoPainter(this.glyph, this.ink, this.print, this.move) : super(repaint: move);

  final RisoGlyph glyph;
  final Color ink;
  final Color? print;

  /// The icon's one move, 0..1 through it; null when still.
  final Animation<double>? move;

  @override
  void paint(Canvas canvas, Size size) {
    final t = move?.value ?? 0;
    final d = glyph._data;
    canvas.save();
    canvas.scale(size.width / 24);

    // The one move (3-icons.md / 2-motion.md).
    double rotate = 0, printRotate = 0, printLift = 0;
    var pivot = const Offset(12, 12);
    switch (glyph) {
      case RisoGlyph.ticket: // tilts −8° and back, once every 7 s
        rotate = _blip(t, .82, .88, .94) * -8;
      case RisoGlyph.fam: // sways ±4°
        rotate = math.sin(t * 2 * math.pi) * 4;
        pivot = const Offset(12, 11);
      case RisoGlyph.bell: // swings once every 8 s
        rotate = _swing(t);
        pivot = const Offset(12, 4);
      case RisoGlyph.sun: // one turn per 18 s
        rotate = t * 360;
      case RisoGlyph.tube: // the liquid sloshes ±5°
        printRotate = math.sin(t * 2 * math.pi) * 5;
      case RisoGlyph.today: // the sun rises 1.4 px and settles
        printLift = -(0.5 - 0.5 * math.cos(t * 2 * math.pi)) * 1.4;
      default:
    }
    if (rotate != 0) {
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(rotate * math.pi / 180);
      canvas.translate(-pivot.dx, -pivot.dy);
    }

    if (d.capsule) {
      _capsuleIcon(canvas, d);
      canvas.restore();
      return;
    }

    final p = print;
    if (p != null) {
      final fill = Paint()
        ..color = p
        ..isAntiAlias = true;
      canvas.save();
      canvas.translate(d.printOffset, d.printOffset + printLift);
      if (printRotate != 0) {
        canvas.translate(12, 14);
        canvas.rotate(printRotate * math.pi / 180);
        canvas.translate(-12, -14);
      }
      if (d.printStroke case final w?) {
        fill
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round;
      }
      if (d.print != null) canvas.drawPath(_path(d.print!), fill);
      for (final (x, y, r) in d.printCircles) {
        canvas.drawCircle(Offset(x, y), r, fill);
      }
      canvas.restore();
    }

    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = d.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final s in d.lines) {
      canvas.drawPath(_path(s), line);
    }
    for (final (x, y, r) in d.rings) {
      canvas.drawCircle(Offset(x, y), r, line);
    }
    final dot = Paint()..color = ink;
    for (final (x, y, r) in d.dots) {
      canvas.drawCircle(Offset(x, y), r, dot);
    }
    // A dotted line: round dots 3.1 apart (the board's dasharray 0.1 3 with round caps).
    for (final s in d.dotted) {
      for (final m in _path(s).computeMetrics()) {
        for (var at = 0.0; at <= m.length + .01; at += 3.1) {
          final pos = m.getTangentForOffset(at.clamp(0, m.length))!.position;
          canvas.drawCircle(pos, 0.9, dot);
        }
      }
    }
    canvas.restore();
  }

  void _capsuleIcon(Canvas canvas, _GlyphData d) {
    const pill = RRect.fromLTRBXY(-8, -3.5, 8, 3.5, 3.5, 3.5);
    final p = print;
    if (p != null) {
      canvas.save();
      canvas.translate(12 + d.printOffset, 12.5 + d.printOffset);
      canvas.rotate(-30 * math.pi / 180);
      canvas.clipRect(const Rect.fromLTRB(-8, -3.5, 0, 3.5));
      canvas.drawRRect(pill, Paint()..color = p);
      canvas.restore();
    }
    canvas.save();
    canvas.translate(12, 12.5);
    canvas.rotate(-30 * math.pi / 180);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = d.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(pill, line);
    canvas.drawLine(const Offset(0, -3.5), const Offset(0, 3.5), line);
    canvas.restore();
  }

  /// 0 → 1 → −0.6 → 0 across three marks (a quick tilt and back), still otherwise.
  static double _blip(double t, double a, double b, double c) {
    if (t < a || t > 1) return 0;
    if (t < b) return (t - a) / (b - a);
    if (t < c) return 1 - 1.6 * (t - b) / (c - b);
    return -0.6 * (1 - (t - c) / (1 - c));
  }

  /// The bell's swing: 14°, −11°, 6°, rest (keyframes 86–100%).
  static double _swing(double t) {
    const keys = [(0.86, 0.0), (0.89, 14.0), (0.92, -11.0), (0.95, 6.0), (1.0, 0.0)];
    if (t < keys.first.$1) return 0;
    for (var i = 1; i < keys.length; i++) {
      if (t <= keys[i].$1) {
        final (t0, v0) = keys[i - 1];
        final (t1, v1) = keys[i];
        return v0 + (v1 - v0) * (t - t0) / (t1 - t0);
      }
    }
    return 0;
  }

  @override
  bool shouldRepaint(_RisoPainter old) =>
      old.move != move || old.ink != ink || old.print != print || old.glyph != glyph;
}
