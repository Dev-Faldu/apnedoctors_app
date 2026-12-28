part of 'abroad.dart';

// Care from abroad, part 2 (plan deep 18; AB-16 … AB-25, `20261228120000_abroad_trip`): the trip after the person's yes.
// Papers and flights as they type them (never a passport number), the hospital's signed invitation letter, the case
// manager's pickup and stay, "I've landed" and one check-in a day, the treating doctor's fit-to-fly note and records
// for home, the follow-ups the hospital dates, and "I'm home". Every word is the hospital's, the case manager's or the
// person's own.

/// The visa as the person has it: not yet, applied for (and when), granted (and until when).
enum AbVisa {
  notYet('not_yet', 'Not applied yet'),
  applied('applied', 'Applied'),
  granted('granted', 'Granted');

  const AbVisa(this.key, this.label);
  final String key;
  final String label;
  static AbVisa from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => notYet);
}

/// AB10, AB12: papers and flights as typed, and the case manager's pickup and stay.
class AbTravel {
  const AbTravel({
    this.passportName,
    this.passportUntil,
    this.attendants = const [],
    this.visa = AbVisa.notYet,
    this.visaOn,
    this.visaUntil,
    this.flyInAt,
    this.flyInWords,
    this.flyHomeAt,
    this.flyHomeWords,
    this.pickupWords,
    this.stayWords,
    this.landedAt,
    this.homeAt,
  });

  static AbTravel? from(Object? v) {
    if (v is! Map) return null;
    final r = v.cast<String, dynamic>();
    return AbTravel(
      passportName: r['passport_name'] as String?,
      passportUntil: _day(r['passport_until']),
      attendants: _strs(r['attendants']),
      visa: AbVisa.from(r['visa']),
      visaOn: _day(r['visa_on']),
      visaUntil: _day(r['visa_until']),
      flyInAt: _t(r['fly_in_at']),
      flyInWords: r['fly_in_words'] as String?,
      flyHomeAt: _t(r['fly_home_at']),
      flyHomeWords: r['fly_home_words'] as String?,
      pickupWords: r['pickup_words'] as String?,
      stayWords: r['stay_words'] as String?,
      landedAt: _t(r['landed_at']),
      homeAt: _t(r['home_at']),
    );
  }

  /// As printed on the passport; never its number.
  final String? passportName;
  final DateTime? passportUntil;
  final List<String> attendants;
  final AbVisa visa;
  final DateTime? visaOn;
  final DateTime? visaUntil;
  final DateTime? flyInAt;
  final String? flyInWords;
  final DateTime? flyHomeAt;
  final String? flyHomeWords;

  /// The case manager's own words.
  final String? pickupWords;
  final String? stayWords;
  final DateTime? landedAt;
  final DateTime? homeAt;
}

/// The hospital's invitation letter, signed for the names as printed then.
class AbInvitation {
  const AbInvitation({
    required this.id,
    required this.hospital,
    this.city,
    this.forNames = const [],
    required this.words,
    required this.signedName,
    this.signedAt,
  });
  static AbInvitation? from(Object? v) {
    if (v is! Map) return null;
    final r = v.cast<String, dynamic>();
    return AbInvitation(
      id: '${r['id']}',
      hospital: '${r['hospital'] ?? ''}',
      city: r['city'] as String?,
      forNames: _strs(r['for_names']),
      words: '${r['words'] ?? ''}',
      signedName: '${r['signed_name'] ?? ''}',
      signedAt: _t(r['signed_at']),
    );
  }

  final String id;
  final String hospital;
  final String? city;
  final List<String> forNames;
  final String words;
  final String signedName;
  final DateTime? signedAt;
}

/// One day's check-in, India's day.
class AbCheckin {
  const AbCheckin({required this.day, required this.okay, this.words, this.at});
  factory AbCheckin.from(Map<String, dynamic> r) =>
      AbCheckin(day: _day(r['day'])!, okay: r['okay'] == true, words: r['words'] as String?, at: _t(r['at']));
  final DateTime day;
  final bool okay;
  final String? words;
  final DateTime? at;
}

/// Fit to fly: the treating doctor's own note and the earliest day home.
class AbFit {
  const AbFit({
    required this.id,
    required this.hospital,
    required this.earliest,
    required this.words,
    required this.signedName,
    this.signedAt,
  });
  static AbFit? from(Object? v) {
    if (v is! Map) return null;
    final r = v.cast<String, dynamic>();
    return AbFit(
      id: '${r['id']}',
      hospital: '${r['hospital'] ?? ''}',
      earliest: _day(r['earliest'])!,
      words: '${r['words'] ?? ''}',
      signedName: '${r['signed_name'] ?? ''}',
      signedAt: _t(r['signed_at']),
    );
  }

  final String id;
  final String hospital;
  final DateTime earliest;
  final String words;
  final String signedName;
  final DateTime? signedAt;
}

/// An implant as printed on its card.
class AbImplant {
  const AbImplant({required this.name, this.maker, this.model, this.lot});
  factory AbImplant.from(Map<String, dynamic> r) => AbImplant(
    name: '${r['name'] ?? ''}',
    maker: _blank(r['maker']),
    model: _blank(r['model']),
    lot: _blank(r['lot']),
  );
  final String name;
  final String? maker;
  final String? model;
  final String? lot;
  Map<String, Object?> get json => {'name': name, 'maker': ?maker, 'model': ?model, 'lot': ?lot};

  /// "BL 4.1 · lot L2391 · As printed on the card"
  String get line => [?model, if (lot case final l?) 'lot $l', ?maker].join(' · ');
}

/// An image the hospital keeps, opened in its own viewer.
class AbImage {
  const AbImage({required this.what, required this.link});
  factory AbImage.from(Map<String, dynamic> r) => AbImage(what: '${r['what'] ?? ''}', link: '${r['link'] ?? ''}');
  final String what;
  final String link;
  Map<String, Object?> get json => {'what': what, 'link': link};
}

/// A medicine for home by its generic name, as the doctor writes it.
class AbHomeMed {
  const AbHomeMed({required this.generic, required this.how, this.days});
  factory AbHomeMed.from(Map<String, dynamic> r) =>
      AbHomeMed(generic: '${r['generic'] ?? ''}', how: '${r['how'] ?? ''}', days: _blank(r['days']));
  final String generic;
  final String how;
  final String? days;
  Map<String, Object?> get json => {'generic': generic, 'how': how, 'days': ?days};
}

String? _blank(Object? v) {
  final s = v == null ? '' : '$v'.trim();
  return s.isEmpty ? null : s;
}

/// Records for home: one pack for the person's own doctor, as the treating doctor signed it.
class AbRecords {
  const AbRecords({
    required this.id,
    required this.hospital,
    this.city,
    required this.procedureOn,
    required this.opNote,
    this.implants = const [],
    this.imaging = const [],
    this.medicines = const [],
    this.warnIf = const [],
    required this.signedName,
    this.signedAt,
  });
  static AbRecords? from(Object? v) {
    if (v is! Map) return null;
    final r = v.cast<String, dynamic>();
    return AbRecords(
      id: '${r['id']}',
      hospital: '${r['hospital'] ?? ''}',
      city: r['city'] as String?,
      procedureOn: _day(r['procedure_on'])!,
      opNote: '${r['op_note'] ?? ''}',
      implants: [for (final x in _maps(r['implants'])) AbImplant.from(x)],
      imaging: [for (final x in _maps(r['imaging'])) AbImage.from(x)],
      medicines: [for (final x in _maps(r['medicines'])) AbHomeMed.from(x)],
      warnIf: _strs(r['warn_if']),
      signedName: '${r['signed_name'] ?? ''}',
      signedAt: _t(r['signed_at']),
    );
  }

  final String id;
  final String hospital;
  final String? city;
  final DateTime procedureOn;
  final String opNote;
  final List<AbImplant> implants;
  final List<AbImage> imaging;
  final List<AbHomeMed> medicines;

  /// "Come back straight away if", in the doctor's words.
  final List<String> warnIf;
  final String signedName;
  final DateTime? signedAt;
}

/// What the doctor writes in a pack (sent as `p_pack`).
class AbRecordsDraft {
  const AbRecordsDraft({
    required this.procedureOn,
    required this.opNote,
    this.implants = const [],
    this.imaging = const [],
    this.medicines = const [],
    this.warnIf = const [],
  });
  final DateTime procedureOn;
  final String opNote;
  final List<AbImplant> implants;
  final List<AbImage> imaging;
  final List<AbHomeMed> medicines;
  final List<String> warnIf;

  Map<String, Object?> get json => {
    'procedure_on': dayKey(procedureOn),
    'op_note': opNote.trim(),
    'implants': [for (final i in implants) i.json],
    'imaging': [for (final i in imaging) i.json],
    'medicines': [for (final m in medicines) m.json],
    'warn_if': [
      for (final w in warnIf)
        if (w.trim().isNotEmpty) w.trim(),
    ],
  };
}

enum AbFollowupKind {
  video('video', 'A video call with the hospital'),
  homeDoctor('home_doctor', 'With your own doctor at home'),
  scan('scan', 'A scan'),
  test('test', 'A test'),
  other('other', 'Something else');

  const AbFollowupKind(this.key, this.label);
  final String key;
  final String label;
  static AbFollowupKind from(Object? k) => values.firstWhere((x) => x.key == k, orElse: () => other);
}

/// A follow-up the hospital dates (India's day).
class AbFollowup {
  const AbFollowup({required this.id, required this.dueOn, required this.kind, required this.words, this.doneAt});
  factory AbFollowup.from(Map<String, dynamic> r) => AbFollowup(
    id: '${r['id']}',
    dueOn: _day(r['due_on'])!,
    kind: AbFollowupKind.from(r['kind']),
    words: '${r['words'] ?? ''}',
    doneAt: _t(r['done_at']),
  );
  final String id;
  final DateTime dueOn;
  final AbFollowupKind kind;
  final String words;
  final DateTime? doneAt;
  bool get done => doneAt != null;
}

/// The trip as the server sends it beside a case (the person's, their case manager's or the agreed hospital's read).
class AbJourney {
  const AbJourney({
    this.travel,
    this.invitation,
    this.checkins = const [],
    this.fit,
    this.records,
    this.followups = const [],
  });
  factory AbJourney.from(Map<String, dynamic> r) => AbJourney(
    travel: AbTravel.from(r['travel']),
    invitation: AbInvitation.from(r['invitation']),
    checkins: [for (final x in _maps(r['checkins'])) AbCheckin.from(x)],
    fit: AbFit.from(r['fit']),
    records: AbRecords.from(r['records']),
    followups: [for (final x in _maps(r['followups'])) AbFollowup.from(x)],
  );
  final AbTravel? travel;
  final AbInvitation? invitation;

  /// Newest first.
  final List<AbCheckin> checkins;
  final AbFit? fit;
  final AbRecords? records;
  final List<AbFollowup> followups;

  bool get landed => travel?.landedAt != null;
  bool get home => travel?.homeAt != null;

  /// Today's check-in (India's day), if there is one.
  AbCheckin? today(DateTime now) {
    final d = abIndiaDay(now);
    return checkins.where((c) => c.day == d).firstOrNull;
  }

  /// The flight home is booked before the day the doctors say is safe (AB-21).
  bool get flightBeforeFit {
    final f = fit, at = travel?.flyHomeAt;
    return f != null && at != null && abIndiaDay(at).isBefore(f.earliest);
  }

  List<AbFollowup> get waiting => [
    for (final f in followups)
      if (!f.done) f,
  ];
}

/// India's calendar day for a moment.
DateTime abIndiaDay(DateTime t) {
  final i = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return DateTime.utc(i.year, i.month, i.day);
}

/// India's e-Medical visa asks for a passport valid six months from arrival (AB-16; the official portal decides).
bool passportShort(AbTravel? t, DateTime arrive) {
  final until = t?.passportUntil;
  if (until == null) return false;
  final need = DateTime.utc(arrive.year, arrive.month + 6, arrive.day);
  return until.isBefore(need);
}

/// Day N since the procedure (day 1 is the day itself).
int daysSince(DateTime procedureOn, DateTime now) => abIndiaDay(now).difference(procedureOn).inDays + 1;

/// The trip's words (AB10, AB12–AB16).
abstract final class TripWords {
  static const papers = 'Visa and papers';
  static const portal =
      'Rules change. Check the official e-Visa portal, indianvisaonline.\u200Bgov.in, before you apply. We never apply '
      'for you and never keep a passport number.';
  static const passportName = 'Your name as printed on your passport';
  static const passportUntil = 'Passport valid until';
  static const passportShort =
      'India’s e-Medical visa asks for a passport valid six months from the day you arrive. Check the official portal.';
  static const attendants = 'Who comes with you, as printed on their passport';
  static const flyIn = 'Your flight to India';
  static const flyHome = 'Your flight home';
  static const invitation = 'The hospital’s invitation letter';
  static const noInvitation =
      'The hospital writes it once your name as printed on your passport is here. It names exactly the people listed.';
  static String forNames(List<String> n) => 'For ${n.join(' and ')}';
  static const landing = 'Landing';
  static const pickup = 'Who meets you';
  static const stay = 'Where you stay';
  static const noPickup = 'Your case manager writes who meets you and where you stay.';
  static const landed = 'I’ve landed';
  static const checkIn = 'How are you today?';
  static const okay = 'I’m okay';
  static const notOkay = 'Not okay';
  static const notOkayLine = 'Tell your case manager what’s happening, in your words.';
  static const told = 'Your case manager has it. They’ll reply here.';
  static const inIndia = 'In India';
  static const linkStay = 'Link your stay with the code from the desk';
  static const tokenDesk = 'A token from the hospital’s desk';
  static const fit = 'Fit to fly';
  static const noFit = 'Your treating doctor writes this once they’ve seen how you’re healing. Book home after it.';
  static String earliest(String day) => 'Earliest day home: $day';
  static const flightBefore =
      'Your flight home is before the day your doctors say is safe. Talk to your case manager before you change it.';
  static const records = 'Records for home';
  static const noRecords = 'Your treating doctor signs one pack for your own doctor at home.';
  static const forHomeDoctor = 'For your doctor at home';
  static const opNote = 'The operation note';
  static const implants = 'Implants, as printed on their cards';
  static const imaging = 'Images, in the hospital’s own viewer';
  static const medicines = 'Medicines, by their generic names';
  static const warnIf = 'Come back straight away if';
  static const imHome = 'I’m home';
  static const homeAsk = 'Say you’re home? Check-ins and follow-ups go on from there.';
  static const homeBeforeFit = 'Your doctors haven’t said you’re fit to fly yet. Say you’re home anyway?';
  static const home = 'Home again';
  static String dayN(int n) => 'Day $n since your procedure';
  static const followups = 'Your follow-ups';
  static const noFollowups = 'The hospital dates your follow-ups. They show here.';
  static const done = 'Done';
  static const markDone = 'Mark done';
  static const visitDay = 'Your visit day';
  static const visitDayLine = 'Your token, your place, your medicines';
  static const video = 'Video calls switch on soon. The hospital calls you on the number you gave them until then.';
  static const yourDoctor = 'Your doctor at home can have all of it: share the pack below.';

  static String refusal(String? w) => switch (w) {
    'not_agreed' => 'This comes once you’ve said yes to a plan.',
    'not_landed' => 'Say you’ve landed first.',
    'already_landed' => 'You’ve already said you landed.',
    'already_home' => 'You’ve already said you’re home.',
    'passport_name_needed' => 'Their name as printed on the passport isn’t here yet. Ask them to add it.',
    'already_done' => 'They’ve already done this one.',
    _ => AbroadWords.refusal(w),
  };
}
