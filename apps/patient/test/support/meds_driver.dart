import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/pad/rx.dart';

import 'book_driver.dart' show bookNow;

/// ORS, three times a day for 3 days, from Asha Rao.
const orsItem = RxItem(
  id: 'i-ors',
  name: 'ORS sachet',
  unit: 'sachet',
  morning: true,
  afternoon: true,
  night: true,
  days: 3,
  purpose: 'to keep fluids up',
);

/// Cetirizine at night for 5 days, with the doctor's missed-dose note.
const cetItem = RxItem(
  id: 'i-cet',
  name: 'Cetirizine 10 mg',
  night: true,
  days: 5,
  purpose: 'for the runny nose',
  missedNote: 'If you miss it, skip it and take the next one at night.',
);

/// Paracetamol when needed: at most 3 a day, 6 hours apart.
const paraItem = RxItem(
  id: 'i-para',
  name: 'Paracetamol 650 mg',
  schedule: 'needed',
  whenNeeded: 'temperature above 100°F',
  maxPerDay: 3,
  gapHours: 6,
  food: 'after',
  days: 3,
  purpose: 'for fever',
);

/// A doctor's medicine started [daysAgo] days before [bookNow]'s India day.
Medicine docMed(RxItem item, {int daysAgo = 1, int startMinute = 0, String doctor = 'Asha Rao', Stock? stock}) {
  final start = istDay(bookNow).subtract(Duration(days: daysAgo));
  return Medicine(
    key: 'rx:${item.id}',
    item: item,
    doctor: doctor,
    doctorId: 'doc-asha',
    prescriptionId: 'rx-1',
    visitId: 'visit-1',
    startDay: start,
    startMinute: startMinute,
    endDay: item.days == null ? null : start.add(Duration(days: item.days! - 1)),
    stock: stock,
  );
}

/// The medicines on a pretend server: every rule the migration enforces that the screens depend on.
class FakeMedsService implements MedsService {
  FakeMedsService({
    List<Medicine> medicines = const [],
    Map<String, List<Medicine>> forPeople = const {},
    this.people = const [],
    List<Dose> doses = const [],
    Map<String?, MedDay> days = const {},
    List<Arrived> arrived = const [],
    List<MedNote> notes = const [],
    this.now,
    this.unreachable = false,
  }) : _meds = {
         null: [...medicines],
         for (final e in forPeople.entries) e.key: [...e.value],
       },
       doses = [...doses],
       days = {...days},
       arrived = [...arrived],
       notes = [...notes];

  final Map<String?, List<Medicine>> _meds;
  final List<MedPerson> people;
  final List<Dose> doses;
  final Map<String?, MedDay> days;
  final List<Arrived> arrived;
  final List<MedNote> notes;
  final Map<String, (int, int)> stockSet = {}; // key → (count, doses already taken when set)
  final DateTime? now;
  bool unreachable;
  final seenRx = <String>[];
  final added = <(String?, RxItem, String?)>[];
  final stopped = <String>[];
  var _n = 100;

  DateTime get _now => now ?? bookNow;

  Medicine? _find(String key) {
    for (final list in _meds.values) {
      for (final m in list) {
        if (m.key == key) return m;
      }
    }
    return null;
  }

  int _taken(String key) => doses.where((d) => d.key == key && d.status == DoseStatus.taken).length;

  @override
  Future<MedsView> view({String? personId}) async {
    if (unreachable) throw StateError('unreachable');
    final today = istDay(_now);
    final meds = [
      for (final m in _meds[personId] ?? const <Medicine>[])
        if (m.endDay == null || !m.endDay!.isBefore(today.subtract(const Duration(days: 14))))
          () {
            final st = stockSet[m.key];
            return st == null
                ? m
                : Medicine(
                    key: m.key,
                    item: m.item,
                    source: m.source,
                    doctor: m.doctor,
                    doctorId: m.doctorId,
                    prescriptionId: m.prescriptionId,
                    visitId: m.visitId,
                    startDay: m.startDay,
                    startMinute: m.startMinute,
                    endDay: m.endDay,
                    toldBy: m.toldBy,
                    stock: Stock(count: st.$1, left: st.$1 - m.item.amount * (_taken(m.key) - st.$2)),
                  );
          }(),
    ];
    final keys = {for (final m in meds) m.key};
    MedPerson? person;
    for (final p in people) {
      if (p.id == personId) person = p;
    }
    return MedsView(
      today: today,
      person: person,
      people: people,
      day: days[personId],
      medicines: meds,
      doses: [
        for (final d in doses)
          if (keys.contains(d.key)) d,
      ],
      arrived: personId == null ? arrived : const [],
      notes: [
        for (final n in notes)
          if (keys.contains(n.key)) n,
      ],
    );
  }

  @override
  Future<String?> saveDay(String? personId, MedDay day) async {
    if (unreachable) return 'failed';
    if (!day.valid) return 'field_invalid';
    days[personId] = day;
    return null;
  }

  @override
  Future<DoseResult> log(String key, DateTime day, Slot slot, DoseStatus status, {DateTime? at}) async {
    if (unreachable) return (dose: null, word: 'failed');
    final m = _find(key);
    if (m == null) return (dose: null, word: 'not_found');
    final today = istDay(_now);
    if (day.isAfter(today) || !m.runsOn(day)) return (dose: null, word: 'not_in_course');
    if (m.needed ? (slot != Slot.needed || status != DoseStatus.taken) : !m.slots.contains(slot)) {
      return (dose: null, word: 'field_invalid');
    }
    DateTime when;
    switch (status) {
      case DoseStatus.later:
        if (day != today || at == null) return (dose: null, word: 'field_invalid');
        final mins = at.difference(_now).inMinutes;
        if (mins < 29 || mins > 181) return (dose: null, word: 'field_invalid');
        when = at;
      case DoseStatus.taken:
        when = at ?? _now;
        if (when.isAfter(_now.add(const Duration(minutes: 1))) || istDay(when) != day) {
          return (dose: null, word: 'field_invalid');
        }
      case DoseStatus.skipped:
        when = _now;
    }
    if (slot != Slot.needed) doses.removeWhere((d) => d.key == key && d.day == day && d.slot == slot);
    final d = Dose(id: 'dose-${_n++}', key: key, day: day, slot: slot, status: status, at: when);
    doses.add(d);
    return (dose: d, word: null);
  }

  @override
  Future<String?> undo(String doseId) async {
    final before = doses.length;
    doses.removeWhere((d) => d.id == doseId);
    return doses.length == before ? 'not_found' : null;
  }

  @override
  Future<String?> setStock(String key, int count) async {
    if (_find(key) == null) return 'not_found';
    if (count < 0 || count > 999) return 'field_invalid';
    stockSet[key] = (count, _taken(key));
    return null;
  }

  @override
  Future<String?> note(String key, String text) async {
    if (_find(key) == null) return 'not_found';
    final t = text.trim();
    if (t.length < 2 || t.length > 300) return 'field_invalid';
    notes.insert(0, MedNote(key: key, text: t, at: _now));
    return null;
  }

  @override
  Future<String?> addOwn(String? personId, RxItem item, {String? toldBy}) async {
    if (item.name.trim().length < 2) return 'field_invalid';
    if (!item.needed && !(item.morning || item.afternoon || item.night)) return 'field_invalid';
    added.add((personId, item, toldBy));
    final id = 'own-${_n++}';
    final start = istDay(_now);
    (_meds[personId] ??= []).add(
      Medicine(
        key: 'own:$id',
        item: item,
        source: 'self',
        startDay: start,
        endDay: item.days == null ? null : start.add(Duration(days: item.days! - 1)),
        toldBy: toldBy,
      ),
    );
    return null;
  }

  @override
  Future<String?> stop(String key) async {
    if (!key.startsWith('own:')) return 'not_yours_to_stop';
    stopped.add(key);
    return null;
  }

  @override
  Future<void> seen(String prescriptionId) async {
    seenRx.add(prescriptionId);
    arrived.removeWhere((a) => a.prescriptionId == prescriptionId);
  }
}
