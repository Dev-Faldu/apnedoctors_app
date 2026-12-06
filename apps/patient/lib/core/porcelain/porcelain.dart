import 'package:flutter/widgets.dart';

import 'porcelain_tokens.g.dart';

export 'porcelain_tokens.g.dart';

/// Porcelain, the look of every ApneDoctors app (docs/design/porcelain/system). One white ground, one type, the same
/// shapes and motion everywhere; what changes is the theme (day or night) and one role colour pair.

/// Day, Night or Auto (follow the phone). Auto is the default (Profile → Appearance).
enum PorcelainMode { day, night, auto }

/// A role's colour pair: a soft fill, its text colour and the pastel printed inside icons.
@immutable
class RolePalette {
  const RolePalette({required this.fill, required this.deep, required this.print});
  final Color fill;
  final Color deep;
  final Color print;
}

/// Who the screen belongs to (1-roles.md). Each shows itself with one pair, only in small places.
enum PorcelainRole {
  patient,
  plus,
  pro,
  pharmacy,
  lab,
  imaging,
  homecare,
  ambulance,
  bloodbank,
  equipment,
  optician,
  hospital,
  trust,
  her,
  mind;

  RolePalette palette(PorcelainColors c) => switch (this) {
    PorcelainRole.patient => RolePalette(fill: c.peach, deep: c.peachDeep, print: c.peachPrint),
    PorcelainRole.plus => RolePalette(fill: c.plus, deep: c.plusDeep, print: c.plusPrint),
    PorcelainRole.pro => RolePalette(fill: c.pro, deep: c.proDeep, print: c.pro),
    PorcelainRole.pharmacy => RolePalette(fill: c.pharmacy, deep: c.pharmacyDeep, print: c.pharmacy),
    PorcelainRole.lab => RolePalette(fill: c.lab, deep: c.labDeep, print: c.lab),
    PorcelainRole.imaging => RolePalette(fill: c.imaging, deep: c.imagingDeep, print: c.imaging),
    PorcelainRole.homecare => RolePalette(fill: c.homecare, deep: c.homecareDeep, print: c.homecare),
    PorcelainRole.ambulance => RolePalette(fill: c.ambulance, deep: c.ambulanceDeep, print: c.ambulance),
    PorcelainRole.bloodbank => RolePalette(fill: c.bloodbank, deep: c.bloodbankDeep, print: c.bloodbank),
    PorcelainRole.equipment => RolePalette(fill: c.equipment, deep: c.equipmentDeep, print: c.equipment),
    PorcelainRole.optician => RolePalette(fill: c.optician, deep: c.opticianDeep, print: c.optician),
    PorcelainRole.hospital => RolePalette(fill: c.hospital, deep: c.hospitalDeep, print: c.hospital),
    PorcelainRole.trust => RolePalette(fill: c.trust, deep: c.trustDeep, print: c.trust),
    PorcelainRole.her => RolePalette(fill: c.her, deep: c.herDeep, print: c.her),
    PorcelainRole.mind => RolePalette(fill: c.mind, deep: c.mindDeep, print: c.lilacPrint),
  };
}

/// What kind of thing a patient is looking at (README, principle 4): the pastel that says so.
enum PorcelainKind {
  /// Now, medicines, the body's chat.
  now,

  /// Later, calm, time.
  later,

  /// A visit, a token.
  visit,

  /// A report, a test, done.
  report,

  /// Fam.
  fam;

  RolePalette palette(PorcelainColors c) => switch (this) {
    PorcelainKind.now => RolePalette(fill: c.peach, deep: c.peachDeep, print: c.peachPrint),
    PorcelainKind.later => RolePalette(fill: c.lilac, deep: c.lilacDeep, print: c.lilacPrint),
    PorcelainKind.visit => RolePalette(fill: c.sky, deep: c.skyDeep, print: c.skyPrint),
    PorcelainKind.report => RolePalette(fill: c.mint, deep: c.mintDeep, print: c.mintPrint),
    PorcelainKind.fam => RolePalette(fill: c.blush, deep: c.blushDeep, print: c.blushPrint),
  };
}

/// Everything a Porcelain widget needs from its surroundings.
@immutable
class PorcelainData {
  const PorcelainData({
    required this.colors,
    required this.shadows,
    required this.night,
    this.role = PorcelainRole.patient,
  });

  final PorcelainColors colors;
  final PorcelainShadows shadows;
  final bool night;
  final PorcelainRole role;

  static const day = PorcelainData(colors: PorcelainColors.day, shadows: PorcelainShadows.day, night: false);
  static const nightTheme = PorcelainData(colors: PorcelainColors.night, shadows: PorcelainShadows.night, night: true);

  RolePalette get palette => role.palette(colors);

  PorcelainData withRole(PorcelainRole r) => PorcelainData(colors: colors, shadows: shadows, night: night, role: r);

  /// A text style in ink (or another colour of this theme).
  TextStyle ink(TextStyle s) => s.copyWith(color: colors.ink);
  TextStyle muted(TextStyle s) => s.copyWith(color: colors.muted);

  @override
  bool operator ==(Object other) =>
      other is PorcelainData && other.night == night && other.role == role && other.colors == colors;

  @override
  int get hashCode => Object.hash(night, role, colors);
}

/// Puts Porcelain's day or night theme, and the role, under [child]. [PorcelainMode.auto] follows the phone.
class PorcelainScope extends StatelessWidget {
  const PorcelainScope({
    super.key,
    this.mode = PorcelainMode.auto,
    this.role = PorcelainRole.patient,
    required this.child,
  });

  final PorcelainMode mode;
  final PorcelainRole role;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final night = switch (mode) {
      PorcelainMode.day => false,
      PorcelainMode.night => true,
      PorcelainMode.auto => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    final data = (night ? PorcelainData.nightTheme : PorcelainData.day).withRole(role);
    return Porcelain(
      data: data,
      child: DefaultTextStyle.merge(
        style: PorcelainText.body.copyWith(color: data.colors.ink),
        child: child,
      ),
    );
  }
}

class Porcelain extends InheritedWidget {
  const Porcelain({super.key, required this.data, required super.child});

  final PorcelainData data;

  /// The nearest theme; day for the patient app when nothing is set.
  static PorcelainData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Porcelain>()?.data ?? PorcelainData.day;

  @override
  bool updateShouldNotify(Porcelain oldWidget) => oldWidget.data != data;
}

/// Motion is on unless the phone (or the app) asked for less. Every Porcelain animation checks this (2-motion.md, 7).
bool porcelainMotion(BuildContext context) => !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// Porcelain's curves (2-motion.md, timing tokens).
abstract final class PorcelainCurves {
  /// `ease-out-soft`: glides, entrances, sheets.
  static const easeOutSoft = Cubic(0.2, 0.8, 0.2, 1);

  /// The rolling text and the a's glide.
  static const roll = Cubic(0.65, 0, 0.25, 1);

  /// The Welcome glass sheet and the push.
  static const sheet = Cubic(0.2, 0.9, 0.25, 1);
}

/// Porcelain's timings (2-motion.md).
abstract final class PorcelainTimes {
  static const press = Duration(milliseconds: 150);
  static const quick = Duration(milliseconds: 250);
  static const glide = Duration(milliseconds: 550);
  static const enter = Duration(milliseconds: 700);
  static const draw = Duration(milliseconds: 450);
  static const breathe = Duration(milliseconds: 2600);
  static const pulse = Duration(milliseconds: 1800);
  static const rotate = Duration(milliseconds: 4200);
}
