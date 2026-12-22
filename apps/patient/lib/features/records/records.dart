import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../book/book.dart' show Visit, VisitStatus;
import '../her/her.dart' show dayWord, herToday, parseDay;
import '../her/her_deep.dart' show HerDeepCopy;

/// Your records (wave G, part 1; docs/product/specs/records.md: RC), from the canvas rows R1–R11, M9 and the fam
/// records boards: one thread of everything kept for you (visits, papers, vaccines), search the way you remember it,
/// a paper read back in your own typing with its photos, a report as the lab wrote it, vaccines as your doctor set them,
/// readings with no verdicts, and your health ID. We copy; we never interpret. ABHA linking waits for ABDM.

enum RecordKind {
  report('report', 'Report'),
  prescription('prescription', 'Prescription'),
  bill('bill', 'Bill'),
  scan('scan', 'Scan or X-ray'),
  discharge('discharge', 'Discharge summary'),
  letter('letter', 'Letter'),
  other('other', 'Something else');

  const RecordKind(this.server, this.label);
  final String server;
  final String label;
  static RecordKind of(Object? w) => values.where((x) => x.server == w).firstOrNull ?? other;
}

/// A value as the lab printed it. [flag] is the lab's own mark, never ours.
@immutable
class RecordValue {
  const RecordValue({required this.name, required this.value, this.unit = '', this.range = '', this.flag});
  final String name;
  final String value;
  final String unit;
  final String range;
  final String? flag; // 'low' | 'high' | null

  Map<String, Object?> toJson() => {
    'name': name,
    'value': value,
    if (unit.isNotEmpty) 'unit': unit,
    if (range.isNotEmpty) 'range': range,
    'flag': flag ?? 'none',
  };

  static RecordValue? fromJson(Object? j) => j is Map && j['name'] is String && j['value'] is String
      ? RecordValue(
          name: j['name'] as String,
          value: j['value'] as String,
          unit: j['unit'] is String ? j['unit'] as String : '',
          range: j['range'] is String ? j['range'] as String : '',
          flag: j['flag'] == 'low' || j['flag'] == 'high' ? j['flag'] as String : null,
        )
      : null;

  /// Where the value sits in the lab's printed range, 0..1 (outside: below 0 or above 1), when both are plain numbers.
  /// Only for drawing the bar; never turned into words.
  double? get place {
    double? n(String s) => double.tryParse(s.replaceAll(',', '').trim());
    final v = n(value);
    final m = RegExp(r'^\s*([\d.,]+)\s*[–-]\s*([\d.,]+)\s*$').firstMatch(range);
    if (v == null || m == null) return null;
    final lo = n(m.group(1)!), hi = n(m.group(2)!);
    if (lo == null || hi == null || hi <= lo) return null;
    return (v - lo) / (hi - lo);
  }
}

@immutable
class PaperRecord {
  const PaperRecord({
    required this.id,
    required this.kind,
    required this.title,
    required this.on,
    this.personId,
    this.place,
    this.doctor,
    this.values = const [],
    this.files = const [],
  });
  final String id;
  final String? personId;
  final RecordKind kind;
  final String title;
  final String? place;
  final String? doctor;
  final DateTime on;
  final List<RecordValue> values;
  final List<String> files;

  static PaperRecord? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || parseDay(j['on']) == null) return null;
    return PaperRecord(
      id: j['id'] as String,
      personId: j['person_id'] as String?,
      kind: RecordKind.of(j['kind']),
      title: '${j['title']}',
      place: j['place'] as String?,
      doctor: j['doctor'] as String?,
      on: parseDay(j['on'])!,
      values: [for (final v in (j['vals'] is List ? j['vals'] as List : const [])) ?RecordValue.fromJson(v)],
      files: [for (final f in (j['files'] is List ? j['files'] as List : const [])) '$f'],
    );
  }
}

@immutable
class Vaccine {
  const Vaccine({required this.id, required this.name, this.dose, this.of, this.givenOn, this.dueOn, this.place});
  final String id;
  final String name;
  final int? dose;
  final int? of;
  final DateTime? givenOn;
  final DateTime? dueOn;
  final String? place;

  bool get done => givenOn != null;

  static Vaccine? fromJson(Object? j) => j is Map && j['id'] is String
      ? Vaccine(
          id: j['id'] as String,
          name: '${j['name']}',
          dose: (j['dose'] as num?)?.toInt(),
          of: (j['of'] as num?)?.toInt(),
          givenOn: parseDay(j['given_on']),
          dueOn: parseDay(j['due_on']),
          place: j['place'] as String?,
        )
      : null;
}

enum ReadingKind {
  bp('bp', 'Blood pressure', 'mmHg'),
  sugar('sugar', 'Sugar', 'mg/dL'),
  pulse('pulse', 'Pulse', 'beats a minute');

  const ReadingKind(this.server, this.label, this.unit);
  final String server;
  final String label;
  final String unit;
  static ReadingKind? of(Object? w) => values.where((x) => x.server == w).firstOrNull;

  /// What the server accepts (the same limits): a mistyped 1180 never becomes a reading.
  (int, int) get range => switch (this) {
    bp => (50, 260),
    sugar => (20, 600),
    pulse => (30, 220),
  };
}

enum SugarWhen {
  fasting('fasting', 'Fasting'),
  afterFood('after_food', 'After food'),
  random('random', 'Any time');

  const SugarWhen(this.server, this.label);
  final String server;
  final String label;
  static SugarWhen? of(Object? w) => values.where((x) => x.server == w).firstOrNull;
}

@immutable
class Reading {
  const Reading({required this.id, required this.kind, required this.a, required this.at, this.b, this.when});
  final String id;
  final ReadingKind kind;
  final int a;
  final int? b;
  final SugarWhen? when;
  final DateTime at;

  String get text => kind == ReadingKind.bp ? '$a/$b' : '$a';

  static Reading? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || ReadingKind.of(j['kind']) == null) return null;
    final at = DateTime.tryParse('${j['at']}');
    return at == null
        ? null
        : Reading(
            id: j['id'] as String,
            kind: ReadingKind.of(j['kind'])!,
            a: (j['a'] as num).toInt(),
            b: (j['b'] as num?)?.toInt(),
            when: SugarWhen.of(j['context']),
            at: at.toUtc(),
          );
  }
}

@immutable
class RecordsView {
  const RecordsView({
    required this.today,
    this.records = const [],
    this.vaccines = const [],
    this.readings = const [],
    this.on = true,
  });
  final DateTime today;

  /// False while keeping papers, vaccines and readings isn't switched on in the account yet (the records migration
  /// waits for the founder's yes): the screens say so, never an error and never a sample.
  final bool on;
  final List<PaperRecord> records;
  final List<Vaccine> vaccines;
  final List<Reading> readings;

  static RecordsView? fromReply(Object? r, {required DateTime fallbackToday}) {
    if (r is! Map) return null;
    List<T> all<T>(String key, T? Function(Object?) read) => [
      for (final x in (r[key] is List ? r[key] as List : const [])) ?read(x),
    ];
    return RecordsView(
      today: parseDay(r['today']) ?? fallbackToday,
      records: all('records', PaperRecord.fromJson),
      vaccines: all('vaccines', Vaccine.fromJson),
      readings: all('readings', Reading.fromJson),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------------
// one thread

enum ThreadKind { visit, paper, vaccine }

/// One knot on the thread: a visit (from your care), a paper you kept, or a vaccine given.
@immutable
class ThreadItem {
  const ThreadItem({
    required this.kind,
    required this.day,
    required this.title,
    required this.sub,
    this.paper,
    this.visit,
    this.vaccine,
  });
  final ThreadKind kind;
  final DateTime day;
  final String title;
  final String sub;
  final PaperRecord? paper;
  final Visit? visit;
  final Vaccine? vaccine;

  /// The words search reads: everything shown, and every value's name and number on a paper.
  String get words => [
    title,
    sub,
    ?paper?.place,
    ?paper?.doctor,
    for (final v in paper?.values ?? const <RecordValue>[]) '${v.name} ${v.value} ${v.unit}',
  ].join(' ').toLowerCase();
}

/// RC-01: everything kept, newest first: your visits that happened, your papers, the vaccines given.
List<ThreadItem> thread(RecordsView v, List<Visit> visits) {
  final out = <ThreadItem>[
    for (final x in visits)
      if (x.status == VisitStatus.done)
        ThreadItem(
          kind: ThreadKind.visit,
          day: herToday(x.startsAt),
          title: 'Visit with Dr ${x.doctor.fullName}',
          sub: [x.place.name, if (x.plan == 'signed') 'Prescription'].join(' · '),
          visit: x,
        ),
    for (final p in v.records)
      ThreadItem(
        kind: ThreadKind.paper,
        day: p.on,
        title: p.title,
        sub: [if (p.kind.label != p.title) p.kind.label, ?p.place, ?p.doctor].join(' · '),
        paper: p,
      ),
    for (final x in v.vaccines)
      if (x.givenOn != null)
        ThreadItem(
          kind: ThreadKind.vaccine,
          day: x.givenOn!,
          title: x.name,
          sub: [if (x.dose != null) RecordsCopy.doseOf(x.dose!, x.of), ?x.place].join(' · '),
          vaccine: x,
        ),
  ];
  out.sort((a, b) => b.day.compareTo(a.day));
  return out;
}

// ---------------------------------------------------------------------------------------------------------------------
// search the way you remember it

/// RC-03: what a search understood: months (from a season or a month's name), a kind, and the rest as words.
@immutable
class Understood {
  const Understood({this.months = const {}, this.kind, this.words = const [], this.season});
  final Set<int> months;
  final ThreadKind? kind;
  final List<String> words;
  final String? season;
}

const _seasons = {
  'summer': ('April to June', {4, 5, 6}),
  'monsoon': ('July to September', {7, 8, 9}),
  'rains': ('July to September', {7, 8, 9}),
  'winter': ('December to February', {12, 1, 2}),
};
const _monthNames = [
  'january', 'february', 'march', 'april', 'may', 'june', //
  'july', 'august', 'september', 'october', 'november', 'december',
];
const _filler = {'that', 'the', 'a', 'an', 'my', 'from', 'in', 'of', 'for', 'last', 'this', 'with', 'and', 'dr', 'dr.'};

Understood understand(String query) {
  final months = <int>{};
  String? season;
  ThreadKind? kind;
  final words = <String>[];
  for (final w in query.toLowerCase().split(RegExp(r'[^a-z0-9./+-]+')).where((w) => w.isNotEmpty)) {
    final s = _seasons[w];
    if (s != null) {
      months.addAll(s.$2);
      season = '“$w” as ${s.$1}';
      continue;
    }
    final m = w.length < 3 ? -1 : _monthNames.indexWhere((n) => n.startsWith(w));
    if (m >= 0) {
      months.add(m + 1);
      continue;
    }
    if (const {'visit', 'visits', 'consult'}.contains(w)) {
      kind = ThreadKind.visit;
      continue;
    }
    if (const {'vaccine', 'vaccines', 'jab', 'shot'}.contains(w)) {
      kind = ThreadKind.vaccine;
      continue;
    }
    if (_filler.contains(w)) continue;
    if (const {'report', 'reports', 'test', 'tests'}.contains(w)) continue; // most papers are reports: not a filter
    words.add(w);
  }
  return Understood(months: months, kind: kind, words: words, season: season);
}

/// The items a search finds: every word somewhere in the item, in the months asked, of the kind asked.
List<ThreadItem> search(List<ThreadItem> items, Understood u) => [
  for (final i in items)
    if ((u.months.isEmpty || u.months.contains(i.day.month)) &&
        (u.kind == null || u.kind == i.kind) &&
        u.words.every((w) => i.words.contains(w) || (w == 'bp' && i.words.contains('blood pressure'))))
      i,
];

// ---------------------------------------------------------------------------------------------------------------------
// the words

abstract final class RecordsCopy {
  static const label = 'YOUR RECORDS';
  static const couldNotLoad = 'Your records couldn’t load. Check your connection, then try again.';
  static const notSaved = 'That didn’t save. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const saved = 'Saved to your records.';

  // RC-01
  static const title = 'your\nrecords.';
  static String whose(String? name) =>
      name == null ? 'Everything kept for you, in one place.' : 'Everything kept for $name.';
  static const searchLabel = 'Search your records';
  static const searchHint = 'Try “that BP report from summer”';
  static const healthId = 'Health ID';
  static const readings = 'Readings';
  static const vaccines = 'Vaccines';
  static const chips = ['All', 'Visits', 'Papers', 'Vaccines'];
  static const empty = 'Nothing here yet. Add a paper report, and your visits show up after you’re seen.';
  static const noMatch = 'Nothing matches. Try fewer words.';
  static String understood(Understood u) => [
    'We looked for',
    [
      if (u.season != null) u.season!,
      if (u.season == null && u.months.isNotEmpty)
        (u.months.toList()..sort()).map((m) => HerDeepCopy.months[m - 1]).join(', '),
      if (u.kind == ThreadKind.visit) 'visits',
      if (u.kind == ThreadKind.vaccine) 'vaccines',
      ...u.words.map((w) => '“$w”'),
    ].join(', '),
    'inside every paper, not just its name.',
  ].join(' ');
  static const addPaper = 'Add a paper report';
  static const fullMonths = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static String monthLabel(DateTime d) => '${fullMonths[d.month - 1]} ${d.year}'.toUpperCase();
  static const abha = 'Records from hospitals come in once ApneDoctors is part of ABDM (your ABHA).';

  // RC-04 add a paper
  static const addTitle = 'add a\npaper.';
  static const addWhy = 'Type what’s printed. We copy it; we never read it for meaning.';
  static const kindLabel = 'WHAT IS IT';
  static const nameField = 'What it’s called';
  static const nameHint = 'Blood test, X-ray chest';
  static const placeField = 'Lab or hospital';
  static const doctorField = 'Doctor (if printed)';
  static const dateAsk = 'The date on it';
  static const photosLabel = 'PHOTOS';
  static const photosWhy = 'Up to 5. PDF, JPG or PNG, up to 10 MB each. Only you can open them.';
  static const addPhoto = 'Take a photo';
  static const addFile = 'Choose a file';
  static const tooBig = 'That file is over 10 MB. Try a smaller photo.';
  static const notAllowed = 'Only PDF, JPG or PNG.';
  static const valuesLabel = 'VALUES, AS PRINTED';
  static const valuesWhy = 'Optional. Copy the name, the number, the unit, the lab’s range and its own mark.';
  static const valueName = 'Name';
  static const valueValue = 'Value';
  static const valueUnit = 'Unit';
  static const valueRange = 'Lab range';
  static const flags = ['No mark', 'Lab marked low', 'Lab marked high'];
  static const addValue = 'Add a value';
  static const save = 'Save to my records';
  static const needName = 'Give it a name, as printed.';

  // RC-04 the paper
  static String labMarked(String f) => 'Lab marked: $f';
  static const withinRange = 'Within the lab’s range';
  static const flagsAreTheLabs =
      'Flags and ranges are the lab’s. We don’t explain or interpret reports. Ask your doctor.';
  static const askDoctor = 'Ask a doctor about this';
  static const delete = 'Delete this paper';
  static const deleteTitle = 'delete this\npaper?';
  static const deleteWhy = 'It and its photos go from your records for good.';
  static const deleteYes = 'Delete it';
  static const notNow = 'Not now';
  static const openPhoto = 'Open the photo';

  // RC-05 vaccines
  static const vaccinesTitle = 'your\nvaccines.';
  static const vaccinesWhy = 'Dates come from your doctor or the vaccination centre. We remind you a week before.';
  static const due = 'DUE';
  static const done = 'DONE';
  static const noVaccines = 'No vaccines here yet. Add one from your card or certificate.';
  static String doseOf(int d, int? of) => of == null ? 'Dose $d' : 'Dose $d of $of';
  static String dueOn(DateTime d) => 'Due ${HerDeepCopy.longDate(d)}, as set';
  static String givenOn(DateTime d) => 'Given ${HerDeepCopy.longDate(d)}';
  static const book = 'Book it';
  static const addVaccine = 'Add a vaccine';
  static const vaccineName = 'Vaccine';
  static const vaccineNameHint = 'Hepatitis B, HPV, Td';
  static const givenAsk = 'Given on';
  static const dueAsk = 'Next due, as your doctor set';
  static const gotIt = 'I had it';
  static const isDue = 'It’s due';
  static const vaccineWhere = 'Where (optional)';

  // RC-06 readings
  static const readingsTitle = 'your\nreadings.';
  static const readingsWhy = 'As they were measured. We don’t judge them; your doctor reads the same chart.';
  static const noReadings = 'No readings yet.';
  static const addReading = 'Add a reading';
  static const top = 'Top number';
  static const bottom = 'Bottom number';
  static const value = 'Reading';
  static const sugarWhen = 'WHEN';
  static String readingSemantics(ReadingKind k, List<Reading> r) =>
      '${k.label}, ${r.length} readings. ${r.isEmpty ? '' : 'Latest ${r.first.text} ${k.unit}.'}';

  // RC-09 health ID
  static const idTitle = 'your\nhealth ID.';
  static const idWhy = 'What a doctor or a helper sees first. From your emergency card.';
  static const blood = 'Blood group';
  static const allergies = 'Allergies';
  static const conditions = 'What a doctor told you';
  static const callFirst = 'Call first';
  static const none = 'None added';
  static const changeCard = 'Change it on your card';
  static const abhaLine = 'Your ABHA (India’s health ID) links here once ApneDoctors is registered with ABDM.';
  static const noCard = 'No emergency card yet. Make one: it works even without the internet.';
  static const makeCard = 'Make my card';
}

// ---------------------------------------------------------------------------------------------------------------------
// the server

abstract class RecordsService {
  /// What a write answers while the account can't keep records yet ([RecordsView.on] is false).
  static const off = 'records_off';

  /// Null when the account can't be reached.
  Future<RecordsView?> view({String? personId});

  /// Uploads one photo to your own folder as `<you>/<record>-<n>.<ext>`; its path, or null when it failed.
  Future<String?> upload(String recordId, int n, String name, Uint8List bytes);
  Future<String?> saveRecord(PaperRecord r);
  Future<String?> deleteRecord(String id);
  Future<String?> saveVaccine(Vaccine v, {String? personId});
  Future<String?> deleteVaccine(String id);
  Future<String?> addReading(ReadingKind kind, int a, int? b, SugarWhen? when, DateTime at, {String? personId});
  Future<String?> deleteReading(String id);

  /// A link to one of your photos that works for a minute.
  Future<String?> photoLink(String path);
}

class SupabaseRecordsService implements RecordsService {
  SupabaseRecordsService(this.client, {DateTime Function()? now}) : now = now ?? DateTime.now;
  final SupabaseClient client;
  final DateTime Function() now;
  static const _limit = Duration(seconds: 15);

  /// The account doesn't have this function yet (PostgREST's "not in the schema cache"): switched on later.
  static bool _missing(PostgrestException e) => e.code == 'PGRST202' || e.code == '42883';

  Future<String?> _write(String fn, Map<String, Object?> params) async {
    try {
      await client.rpc<dynamic>(fn, params: params).timeout(_limit);
      return null;
    } on PostgrestException catch (e) {
      return _missing(e) ? RecordsService.off : e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<RecordsView?> view({String? personId}) async {
    try {
      return RecordsView.fromReply(
        await client.rpc<dynamic>('my_records', params: {'person_id': personId}).timeout(_limit),
        fallbackToday: herToday(now()),
      );
    } on PostgrestException catch (e) {
      return _missing(e) ? RecordsView(today: herToday(now()), on: false) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> upload(String recordId, int n, String name, Uint8List bytes) async {
    final me = client.auth.currentUser?.id;
    final ext = name.toLowerCase().split('.').last.replaceAll('jpeg', 'jpg');
    if (me == null || !const {'pdf', 'jpg', 'png'}.contains(ext)) return null;
    final path = '$me/$recordId-$n.$ext';
    try {
      await client.storage
          .from('records')
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: ext == 'pdf' ? 'application/pdf' : (ext == 'png' ? 'image/png' : 'image/jpeg'),
              upsert: true,
            ),
          )
          .timeout(const Duration(seconds: 60));
      return path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> saveRecord(PaperRecord r) => _write('save_record', {
    'id': r.id,
    'person_id': r.personId,
    'kind': r.kind.server,
    'title': r.title,
    'place': r.place,
    'doctor': r.doctor,
    'on_day': dayWord(r.on),
    'vals': [for (final v in r.values) v.toJson()],
    'files': r.files,
  });

  @override
  Future<String?> deleteRecord(String id) async {
    try {
      final res = await client.rpc<dynamic>('delete_record', params: {'id': id}).timeout(_limit);
      final files = res is Map && res['files'] is List ? [for (final f in res['files'] as List) '$f'] : <String>[];
      if (files.isNotEmpty) {
        try {
          await client.storage.from('records').remove(files).timeout(_limit);
        } catch (_) {} // left behind: they go when the account is erased
      }
      return null;
    } on PostgrestException catch (e) {
      return _missing(e) ? RecordsService.off : e.message;
    } catch (_) {
      return 'failed';
    }
  }

  @override
  Future<String?> saveVaccine(Vaccine v, {String? personId}) => _write('save_vaccine', {
    'id': v.id,
    'person_id': personId,
    'name': v.name,
    'dose': v.dose,
    'of_doses': v.of,
    'given_on': v.givenOn == null ? null : dayWord(v.givenOn!),
    'due_on': v.dueOn == null ? null : dayWord(v.dueOn!),
    'place': v.place,
  });

  @override
  Future<String?> deleteVaccine(String id) => _write('delete_vaccine', {'id': id});

  @override
  Future<String?> addReading(ReadingKind kind, int a, int? b, SugarWhen? when, DateTime at, {String? personId}) =>
      _write('add_reading', {
        'person_id': personId,
        'kind': kind.server,
        'a': a,
        'b': b,
        'context': when?.server,
        'at': at.toUtc().toIso8601String(),
      });

  @override
  Future<String?> deleteReading(String id) => _write('delete_reading', {'id': id});

  @override
  Future<String?> photoLink(String path) async {
    try {
      return await client.storage.from('records').createSignedUrl(path, 60).timeout(_limit);
    } catch (_) {
      return null;
    }
  }
}

final recordsServiceProvider = Provider<RecordsService>((ref) => SupabaseRecordsService(ref.read(supabaseProvider)));
