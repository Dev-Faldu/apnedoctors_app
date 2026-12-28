// The IAP-ACVIP Immunization Timetable 2023 (Table I, "Vaccines for Routine Use"), as printed in Indian Pediatrics,
// 15 February 2024, volume 61, pages 113–125 (Rao et al, "From the Academy"). Only its Age and Vaccine columns, each
// row as printed; its comments and footnotes (a)–(l) are read there. Checked row by row against the published PDF's
// own text. Nothing here is matched to a child's doses: the doctor reads it beside their card.

import 'package:flutter/foundation.dart';

/// The table's ages are "in completed wk/mo/y".
enum IapUnit { week, month, year }

@immutable
class IapRow {
  const IapRow(this.age, this.from, this.unit, this.vaccines, {this.until});

  /// As printed in the Age column: "6 wk", "16-18 mo".
  final String age;

  /// When the row begins, and where a range ends, in its own unit.
  final int from;
  final int? until;
  final IapUnit unit;

  /// As printed in the Vaccine column.
  final String vaccines;

  /// The day a child born on [born] completes [from] of this row's unit.
  DateTime fromDay(DateTime born) => iapAfter(born, from, unit);

  /// The day a range ends for a child born on [born]; a row of one age has none.
  DateTime? untilDay(DateTime born) => until == null ? null : iapAfter(born, until!, unit);
}

/// [born] plus [n] completed weeks, months or years; a month that has no such day ends on its last.
DateTime iapAfter(DateTime born, int n, IapUnit unit) {
  DateTime months(int m) {
    final y = born.year + (born.month - 1 + m) ~/ 12;
    final mo = (born.month - 1 + m) % 12 + 1;
    final last = DateTime.utc(y, mo + 1, 0).day;
    return DateTime.utc(y, mo, born.day > last ? last : born.day);
  }

  return switch (unit) {
    IapUnit.week => DateTime.utc(born.year, born.month, born.day + 7 * n),
    IapUnit.month => months(n),
    IapUnit.year => months(12 * n),
  };
}

const iap2023Source =
    'IAP-ACVIP Immunization Timetable 2023, Table I: vaccines for routine use. Indian Pediatrics, '
    '15 Feb 2024; 61:113–125.';

const iap2023 = <IapRow>[
  IapRow('Birth', 0, IapUnit.week, 'BCG, OPV, Hepatitis B-1'),
  IapRow('6 wk', 6, IapUnit.week, 'DTwP/DTaP-1, IPV-1, Hib-1, Hep B-2, Rotavirus-1, PCV-1'),
  IapRow('10 wk', 10, IapUnit.week, 'DTwP/DTaP-2, IPV-2, Hib-2, Hep B-3, Rotavirus-2, PCV-2'),
  IapRow('14 wk', 14, IapUnit.week, 'DTwP/DTaP-3, IPV-3, Hib-3, Hep B-4, Rotavirus-3, PCV-3'),
  IapRow('6 mo', 6, IapUnit.month, 'Influenza (IIV)-1'),
  IapRow('7 mo', 7, IapUnit.month, 'Influenza (IIV)-2'),
  IapRow('6-9 mo', 6, IapUnit.month, 'Typhoid conjugate vaccine', until: 9),
  IapRow('9 mo', 9, IapUnit.month, 'MMR-1'),
  IapRow('12 mo', 12, IapUnit.month, 'Hepatitis A vaccine'),
  IapRow('15 mo', 15, IapUnit.month, 'MMR-2, Varicella-1, PCV-Booster'),
  IapRow('16-18 mo', 16, IapUnit.month, 'DTwP/DTaP-B1, Hib-B1, IPV-B1', until: 18),
  IapRow('18-19 mo', 18, IapUnit.month, 'Hepatitis A-2, Varicella-2', until: 19),
  IapRow('4-6 y', 4, IapUnit.year, 'DTwP/DTaP-B2, IPV-B2, MMR-3', until: 6),
  IapRow('9-14 y', 9, IapUnit.year, 'HPV', until: 14),
  IapRow('10 y', 10, IapUnit.year, 'Tdap'),
  IapRow('15-18 y', 15, IapUnit.year, 'HPV', until: 18),
  IapRow('16-18 y', 16, IapUnit.year, 'Td', until: 18),
];

/// Where a child born on [born] is on the timetable on [today]: every row begun on the latest day already reached,
/// with any range still open, and every row that begins on the next day to come. Both in the table's own order.
({List<IapRow> now, List<IapRow> next}) iapAt(DateTime born, DateTime today) {
  DateTime? latest;
  DateTime? soonest;
  for (final r in iap2023) {
    final d = r.fromDay(born);
    if (!d.isAfter(today)) {
      if (latest == null || d.isAfter(latest)) latest = d;
    } else if (soonest == null || d.isBefore(soonest)) {
      soonest = d;
    }
  }
  return (
    now: [
      for (final r in iap2023)
        if (r.fromDay(born) == latest ||
            (!r.fromDay(born).isAfter(today) && (r.untilDay(born)?.isAfter(today) ?? false)))
          r,
    ],
    next: [
      for (final r in iap2023)
        if (r.fromDay(born) == soonest) r,
    ],
  );
}
