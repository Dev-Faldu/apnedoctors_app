// What Pro says and the fixed tables it reads from (plan/deep/11 P2, P3, S1–S3; deep 12 for the specialty sets): the
// professions that are clinicians in Pro, their councils, a degree to a specialty, and each specialty's tools. Pure.
// The specialty is read from the degrees (S1), never chosen from a list; a person checks it against the register.

/// A clinician in Pro (P2). Anyone else (a pharmacy, a lab, a hospital's staff) joins as a partner.
enum Profession {
  doctor('doctor', 'Doctor', 'MBBS, and MD, MS, DM or MCh'),
  dentist('dentist', 'Dentist', 'BDS or MDS'),
  ayurveda('ayurveda', 'Ayurveda', 'BAMS or MD (Ayurveda)'),
  homoeopathy('homoeopathy', 'Homoeopathy', 'BHMS or MD (Hom)'),
  unani('unani', 'Unani', 'BUMS'),
  siddha('siddha', 'Siddha', 'BSMS'),
  physiotherapist('physiotherapist', 'Physiotherapist', 'BPT or MPT'),
  psychologist('psychologist', 'Clinical psychologist', 'M.Phil Clinical Psychology'),
  optometrist('optometrist', 'Optometrist', 'B.Optom or M.Optom');

  const Profession(this.server, this.label, this.degrees);
  final String server;
  final String label;

  /// The degrees it usually means, as a hint.
  final String degrees;

  bool get ayush => this == ayurveda || this == homoeopathy || this == unani || this == siddha;

  /// A clinician with no prescription pad (S41: clinical psychology has no pad).
  bool get pad => this != psychologist;

  /// The councils that register this profession (deep 11, P3), the national one first.
  List<String> get councils => switch (this) {
    doctor => const ['National Medical Commission', 'A state medical council'],
    dentist => const ['Dental Council of India', 'A state dental council'],
    ayurveda || unani || siddha => const ['NCISM', 'A state board of Indian medicine'],
    homoeopathy => const ['National Commission for Homoeopathy', 'A state homoeopathy council'],
    psychologist => const ['Rehabilitation Council of India'],
    physiotherapist || optometrist => const ['NCAHP', 'A state allied health council'],
  };

  static Profession? from(Object? s) {
    for (final p in values) {
      if (p.server == s) return p;
    }
    return null;
  }
}

/// The states and union territories whose council can register a clinician (P3: "registered in two states" keeps both).
const indianStates = [
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chhattisgarh',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jammu and Kashmir',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Puducherry',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

/// The council as it's written on the application: "Gujarat Medical Council" for a state one.
String councilName(Profession p, String council, {String? state}) {
  if (!council.startsWith('A state')) return council;
  final s = (state ?? '').trim();
  if (s.isEmpty) return '';
  return switch (p) {
    Profession.doctor => '$s Medical Council',
    Profession.dentist => '$s State Dental Council',
    Profession.ayurveda || Profession.unani || Profession.siddha => '$s Board of Indian Medicine',
    Profession.homoeopathy => '$s Homoeopathy Council',
    _ => '$s Allied Health Council',
  };
}

/// One specialty a degree points to, with the words used for it.
class Specialty {
  const Specialty(this.key, this.label, this.person);
  final String key;
  final String label;

  /// How they're set up: "a cardiologist".
  final String person;
}

const _s = {
  'general_medicine': Specialty('general_medicine', 'General medicine', 'a physician'),
  'general_practice': Specialty('general_practice', 'General practice', 'a general practitioner'),
  'family_medicine': Specialty('family_medicine', 'Family medicine', 'a family physician'),
  'paediatrics': Specialty('paediatrics', 'Paediatrics', 'a paediatrician'),
  'obgyn': Specialty('obgyn', 'Obstetrics and gynaecology', 'an obstetrician and gynaecologist'),
  'orthopaedics': Specialty('orthopaedics', 'Orthopaedics', 'an orthopaedic surgeon'),
  'general_surgery': Specialty('general_surgery', 'General surgery', 'a general surgeon'),
  'dermatology': Specialty('dermatology', 'Dermatology', 'a dermatologist'),
  'psychiatry': Specialty('psychiatry', 'Psychiatry', 'a psychiatrist'),
  'ent': Specialty('ent', 'ENT', 'an ENT surgeon'),
  'ophthalmology': Specialty('ophthalmology', 'Ophthalmology', 'an ophthalmologist'),
  'anaesthesia': Specialty('anaesthesia', 'Anaesthesia', 'an anaesthetist'),
  'radiology': Specialty('radiology', 'Radiology', 'a radiologist'),
  'pathology': Specialty('pathology', 'Pathology', 'a pathologist'),
  'cardiology': Specialty('cardiology', 'Cardiology', 'a cardiologist'),
  'neurology': Specialty('neurology', 'Neurology', 'a neurologist'),
  'neurosurgery': Specialty('neurosurgery', 'Neurosurgery', 'a neurosurgeon'),
  'nephrology': Specialty('nephrology', 'Nephrology', 'a nephrologist'),
  'endocrinology': Specialty('endocrinology', 'Endocrinology', 'an endocrinologist'),
  'gastroenterology': Specialty('gastroenterology', 'Gastroenterology', 'a gastroenterologist'),
  'pulmonology': Specialty('pulmonology', 'Pulmonology', 'a pulmonologist'),
  'rheumatology': Specialty('rheumatology', 'Rheumatology', 'a rheumatologist'),
  'oncology': Specialty('oncology', 'Oncology', 'an oncologist'),
  'haematology': Specialty('haematology', 'Haematology', 'a haematologist'),
  'emergency': Specialty('emergency', 'Emergency medicine', 'an emergency physician'),
  'geriatrics': Specialty('geriatrics', 'Geriatrics', 'a geriatrician'),
  'plastic_surgery': Specialty('plastic_surgery', 'Plastic surgery', 'a plastic surgeon'),
  'dentistry': Specialty('dentistry', 'Dentistry', 'a dentist'),
  'ayurveda': Specialty('ayurveda', 'Ayurveda', 'an Ayurveda doctor'),
  'homoeopathy': Specialty('homoeopathy', 'Homoeopathy', 'a homoeopathy doctor'),
  'unani': Specialty('unani', 'Unani', 'a Unani doctor'),
  'siddha': Specialty('siddha', 'Siddha', 'a Siddha doctor'),
  'physiotherapy': Specialty('physiotherapy', 'Physiotherapy', 'a physiotherapist'),
  'clinical_psychology': Specialty('clinical_psychology', 'Clinical psychology', 'a clinical psychologist'),
  'optometry': Specialty('optometry', 'Optometry', 'an optometrist'),
};

Specialty specialty(String key) => _s[key]!;

/// The fixed table (S1): words in a degree to a specialty, the narrowest first. Matched on letters only, any case.
const _table = <(String, String)>[
  (r'\bdm\b.*cardio|cardiology', 'cardiology'),
  (r'\bdm\b.*neuro(?!surg)|neurology', 'neurology'),
  (r'mch.*neuro|neurosurg', 'neurosurgery'),
  (r'nephro', 'nephrology'),
  (r'endocrin', 'endocrinology'),
  (r'gastro', 'gastroenterology'),
  (r'pulmon|respiratory|tb ?(and|&) ?chest|chest medicine', 'pulmonology'),
  (r'rheumat', 'rheumatology'),
  (r'oncolog', 'oncology'),
  (r'haematol|hematol', 'haematology'),
  (r'mch.*plastic|plastic surg', 'plastic_surgery'),
  (r'geriatric', 'geriatrics'),
  (r'emergency', 'emergency'),
  (r'family medicine', 'family_medicine'),
  (r'paediatric|pediatric|\bdch\b', 'paediatrics'),
  (r'obstet|gynae|gyne|\bobg\b|\bobgy?\b|\bdgo\b', 'obgyn'),
  (r'ortho', 'orthopaedics'),
  (r'dermat|venereo|\bdvd\b|\bddvl\b', 'dermatology'),
  (r'psychiat|\bdpm\b', 'psychiatry'),
  (r'\bent\b|otorhino|\bdlo\b', 'ent'),
  (r'ophthalm', 'ophthalmology'),
  (r'anaesth|anesth', 'anaesthesia'),
  (r'radiol|radio-?diag|\bdmrd\b', 'radiology'),
  (r'patholog|\bdcp\b', 'pathology'),
  (r'\bms (general )?surgery|general surgery', 'general_surgery'),
  (r'\bmd (general |internal )?medicine|general medicine|internal medicine', 'general_medicine'),
  (r'\bmds\b|\bbds\b', 'dentistry'),
  (r'\bbams\b|ayurved', 'ayurveda'),
  (r'\bbhms\b|homoeo|homeo', 'homoeopathy'),
  (r'\bbums\b|unani', 'unani'),
  (r'\bbsms\b|siddha', 'siddha'),
  (r'\bbpt\b|\bmpt\b|physiother', 'physiotherapy'),
  (r'clinical psycholog', 'clinical_psychology'),
  (r'optom', 'optometry'),
];

/// The specialties a clinician's degrees point to (S1), several allowed, narrowest first; with none found, their
/// profession's own (a doctor with only MBBS: general practice).
List<Specialty> specialtiesFrom(String? degrees, Profession p) {
  final text = (degrees ?? '').toLowerCase().replaceAll(RegExp(r'[().,/]'), ' ').replaceAll(RegExp(r'\s+'), ' ');
  final found = <String>[];
  for (final (pattern, key) in _table) {
    if (RegExp(pattern).hasMatch(text) && !found.contains(key)) found.add(key);
  }
  // a profession's degrees only count for that profession (an MDS isn't a physician)
  final own = switch (p) {
    Profession.doctor => null,
    Profession.dentist => 'dentistry',
    Profession.ayurveda => 'ayurveda',
    Profession.homoeopathy => 'homoeopathy',
    Profession.unani => 'unani',
    Profession.siddha => 'siddha',
    Profession.physiotherapist => 'physiotherapy',
    Profession.psychologist => 'clinical_psychology',
    Profession.optometrist => 'optometry',
  };
  if (own != null) return [specialty(own)];
  const notDoctors = {
    'dentistry',
    'ayurveda',
    'homoeopathy',
    'unani',
    'siddha',
    'physiotherapy',
    'clinical_psychology',
    'optometry',
  };
  final mine = [
    for (final k in found)
      if (!notDoctors.contains(k)) specialty(k),
  ];
  return mine.isEmpty ? [specialty('general_practice')] : mine.take(3).toList();
}

/// What goes in the application's speciality field (80 letters at most), from the specialties found.
String specialityField(List<Specialty> found) {
  var out = '';
  for (final s in found) {
    final next = out.isEmpty ? s.label : '$out, ${s.label}';
    if (next.length > 80) break;
    out = next;
  }
  return out;
}

/// How a doctor practises (S2).
enum Practise {
  opd('opd', 'OPD', 'Patients come to your clinic'),
  procedures('procedures', 'Procedures', 'In your clinic or a day-care room'),
  ot('ot', 'Operations', 'In an operating theatre'),
  rounds('rounds', 'Ward rounds', 'Patients admitted under you'),
  video('video', 'Video visits', 'From your phone or laptop'),
  home('home', 'Home visits', 'You go to them');

  const Practise(this.server, this.label, this.line);
  final String server;
  final String label;
  final String line;

  static Practise? from(Object? s) {
    for (final p in values) {
      if (p.server == s) return p;
    }
    return null;
  }
}

/// One tool in Pro (S3): its key (what's kept when turned off), its name, what it does, and whether it works now.
class ProTool {
  const ProTool(this.key, this.name, this.line, {this.built = false, this.needs});
  final String key;
  final String name;
  final String line;
  final bool built;

  /// What it waits for, when not built.
  final String? needs;
}

/// Everyone's tools.
List<ProTool> coreTools(Profession p) => [
  const ProTool(
    'today',
    'Today and your queue',
    'Call the next patient in, the desk code, pause new bookings.',
    built: true,
  ),
  const ProTool('brief', 'Morning brief', 'Today’s patients and what changed since you last saw them.', built: true),
  const ProTool('patients', 'Your patients', 'Who needs you first, then everyone, by name.', built: true),
  const ProTool('watch', 'Follow-up watchlist', 'How they were the day after, worse first.', built: true),
  if (p.pad)
    const ProTool('pad', 'Prescription pad', 'In your patient’s words, checked line by line, signed.', built: true),
  if (p.pad) const ProTool('templates', 'Templates', 'Your own prescriptions, saved to use again.', built: true),
  const ProTool('desk', 'Booking link and desk code', 'Patients check in at your desk with your code.', built: true),
  const ProTool(
    'scribe',
    'Scribe',
    'Writes the note as you talk, for you to accept.',
    needs: 'a private speech service',
  ),
  const ProTool(
    'messages',
    'Messages',
    'Questions from your patients, with a drafted reply.',
    needs: 'messages with patients',
  ),
];

/// A specialty's own set (deep 12), each said honestly: built, or what it waits for.
List<ProTool> specialtyTools(Specialty s) => switch (s.key) {
  'general_medicine' || 'general_practice' || 'family_medicine' => const [
    ProTool('overdue_reviews', 'Overdue reviews', 'Who’s past the review you set, with Ask them back.', built: true),
    ProTool(
      'one_list',
      'One medicine list',
      'Every doctor’s medicines in one place, duplicates flagged.',
      needs: 'a drug database',
    ),
  ],
  'paediatrics' => const [
    ProTool('growth', 'Growth chart', 'WHO curves with the child’s own points.', needs: 'a paediatrician’s review'),
    ProTool('vaccines_due', 'Vaccines due', 'As you or the centre set them.', needs: 'a paediatrician’s review'),
  ],
  'obgyn' => const [
    ProTool(
      'pregnancy_line',
      'The pregnancy line',
      'Visits and scans on one line; missed visits flagged.',
      needs: 'a gynaecologist’s review',
    ),
  ],
  'orthopaedics' => const [
    ProTool(
      'ot_today',
      'Today’s OT',
      'Consent, fitness, implant, investigations, the WHO checklist.',
      needs: 'hospital partners',
    ),
    ProTool('op_note', 'Op note', 'Dictated in sections; implants scanned.', needs: 'a private speech service'),
  ],
  'cardiology' => const [
    ProTool('ecg', 'ECGs and home BP', 'ECG images as cards; home readings as dots.', needs: 'device partners'),
  ],
  'endocrinology' => const [
    ProTool(
      'glucose_profile',
      '14-day glucose profile',
      'The median and spread from their own readings.',
      needs: 'device partners',
    ),
  ],
  'psychiatry' => const [
    ProTool(
      'scales',
      'PHQ-9 and GAD-7',
      'Over time; item 9 above zero alerts you at once.',
      needs: 'a psychiatrist’s review',
    ),
    ProTool('locked_notes', 'Private notes', 'Behind their own lock.', needs: 'encrypted notes'),
  ],
  'clinical_psychology' => const [
    ProTool('session_notes', 'Session notes', 'Encrypted; there’s no pad.', needs: 'encrypted notes'),
  ],
  'dermatology' => const [
    ProTool('body_map', 'Body map', 'Pins with a photo timeline for each.', needs: 'private photo storage for doctors'),
  ],
  'dentistry' => const [
    ProTool(
      'tooth_chart',
      'Tooth chart',
      'All 32 teeth; tap to plan; the estimate adds up.',
      needs: 'a dentist’s review',
    ),
  ],
  'ophthalmology' || 'optometry' => const [
    ProTool(
      'refraction',
      'Refraction',
      'Sphere, cylinder, axis, add and PD to a glasses prescription.',
      needs: 'an optometrist’s review',
    ),
  ],
  'physiotherapy' => const [
    ProTool(
      'home_plan',
      'Home exercise plan',
      'Video cards; their ticks as beads, never streaks.',
      needs: 'exercise videos',
    ),
  ],
  'ayurveda' => const [
    ProTool('ayush_pad', 'Ayurveda pad', 'Ayurveda formulations only, with NAMASTE codes.', needs: 'the NAMASTE list'),
  ],
  'homoeopathy' => const [
    ProTool('potency_log', 'Case notes and potency log', 'Homoeopathy only.', needs: 'a homoeopath’s review'),
  ],
  _ => [
    ProTool(
      '${s.key}_set',
      '${s.label} tools',
      'The tools for ${s.label.toLowerCase()} in the plan.',
      needs: 'a specialist’s review',
    ),
  ],
};

/// Pro's words.
abstract final class ProWords {
  static const part = 'Pro: getting in';
  static const dayPart = 'Pro: the day';
  static const padPart = 'Pro: the pad';
  static const peoplePart = 'Pro: patients, inbox and you';
  static const tryAgain = 'Try again';
  static const cantReach = 'Can’t reach ApneDoctors right now.';
  static const stale = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const asPatient = 'Use ApneDoctors as a patient';
  static const partners = 'Run a pharmacy, lab or other service?';
  static const neverRanked = 'Patients find you by distance and wait. Ranking is never for sale.';
  static const selfieGone = 'Deleted once a person decides. Only the result is kept.';
  static const personChecks = 'A person at ApneDoctors checks the register by hand.';
  static const hprSoon = 'Looked up in the register automatically once ApneDoctors is registered with ABDM.';
  static const maskedAadhaar =
      'Using Aadhaar? Send a masked Aadhaar (the first 8 digits hidden). Download one from myAadhaar.';
  static const notApproved = 'Not approved';

  /// The server's words, said so a clinician knows what to do.
  static String refused(String? word) => switch (word) {
    null => 'That didn’t go through. Try again.',
    'registration_taken' => 'That registration is already verified on another account.',
    'application_locked' || 'field_locked' => 'This is with the person checking it now, so it can’t change.',
    'field_invalid' => 'Something here isn’t in the right form. Check it and try again.',
    'document_kind_unknown' => 'That document isn’t asked for here.',
    'practise_needed' => 'Choose at least one way you practise.',
    'practise_unknown' || 'tool_unknown' => 'That didn’t save. Try again.',
    'brief_time' => 'Choose a time between 5 am and noon.',
    'not_a_verified_doctor' => 'This opens once you’re verified.',
    'visit_not_seen' => 'You can ask once you’ve seen them.',
    'asked_already' => 'You’ve already asked them about that visit.',
    'note_length' => 'Write a little more, or leave it empty.',
    'visit_not_open' => 'That visit isn’t one of yours.',
    'search_too_long' => 'Use fewer letters to search.',
    'bookings_paused' => 'New bookings are paused.',
    _ => 'That didn’t go through. Try again.',
  };
}
