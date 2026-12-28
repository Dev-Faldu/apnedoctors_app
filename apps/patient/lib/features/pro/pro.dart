import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/theme/tokens.dart';
import '../../shared/legal.dart';
import '../launch/launch_state.dart' show ProStatus;

/// Partners (docs/product/specs/pro.md, PR0–PR5): the kinds, what each tells us, the documents, and the live server's
/// `save_pro_application`, `pro-docs`, `attach_pro_document` and `submit_pro_application`.

/// The kinds of partner, as the server names them.
enum ProKind {
  doctor('doctor', 'Doctor', 'Your registration, checked once.', AdColors.haldi),
  pharmacy('pharmacy', 'Pharmacy', 'Your drug licences and your pharmacist.', AdColors.proPharmacy),
  lab('lab', 'Lab', 'Your lab’s licence or registration.', AdColors.proLab),
  hospital('hospital', 'Hospital or clinic', 'Your registration and someone to talk to.', AdColors.proHospital),
  imaging('imaging', 'Imaging centre', 'Your PCPNDT registration and AERB licence.', AdColors.proHospital),
  homecare('homecare', 'Home care', 'Your establishment registration.', AdColors.proLab),
  ambulance('ambulance', 'Ambulance', 'Your vehicle’s registration.', AdColors.proHospital),
  bloodbank('bloodbank', 'Blood bank', 'Your blood centre licence.', AdColors.proPharmacy),
  equipment('equipment', 'Equipment rentals', 'Your shop’s registration.', AdColors.proLab),
  optician('optician', 'Optician', 'Your shop’s registration and optometrist.', AdColors.proPharmacy);

  /// The four the older partners' screens offered (PR1); every kind applies in Porcelain (PT1).
  static const legacy = [doctor, pharmacy, lab, hospital];

  /// A partner, not a doctor: its home is the Partners app (deep 14).
  bool get partner => this != doctor;

  const ProKind(this.server, this.label, this.asks, this.accent);
  final String server;
  final String label;

  /// One line on what it asks for (PR1).
  final String asks;

  /// The kind's accent on the ink card (doctors: haldi, as ink on ink wouldn't show).
  final Color accent;

  static ProKind? from(Object? s) {
    for (final k in values) {
      if (k.server == s) return k;
    }
    return null;
  }
}

/// The field that names each kind (as the server's `private.pro_title`).
String proTitleKey(ProKind k) => switch (k) {
  ProKind.doctor => 'full_name',
  ProKind.lab => 'lab_name',
  ProKind.hospital => 'name',
  ProKind.imaging || ProKind.bloodbank => 'centre_name',
  ProKind.homecare => 'agency_name',
  ProKind.ambulance => 'service_name',
  ProKind.pharmacy || ProKind.equipment || ProKind.optician => 'store_name',
};

/// One thing a partner tells us. [pattern] is the server's own (`private.pro_fields`), checked on the trimmed value.
@immutable
class ProField {
  const ProField(
    this.key,
    this.label,
    this.pattern,
    this.rule, {
    this.required = true,
    this.hint,
    this.digits = false,
    this.max,
    this.lines = 1,
  });
  final String key;
  final String label;
  final String pattern;

  /// What to do when it doesn't fit, in plain words.
  final String rule;
  final bool required;
  final String? hint;
  final bool digits;

  /// The most letters it takes (otherwise read from the pattern).
  final int? max;

  /// How many lines it may grow to (a short story, like "about you").
  final int lines;

  RegExp get regex => RegExp(pattern);

  /// Null when it's fine (or optional and empty); otherwise what to fix.
  String? check(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return required ? 'Needed.' : null;
    return regex.hasMatch(v) ? null : rule;
  }
}

const _code = r'^[A-Za-z0-9/ .-]{3,24}$';
const _code40 = r'^[A-Za-z0-9/ .-]{3,40}$';
const _codeRule = 'Use letters, numbers and / . - only.';

/// What each kind tells us, in order. The patterns are the server's, character for character (tested).
const proFields = <ProKind, List<ProField>>{
  ProKind.doctor: [
    ProField('full_name', 'Full name, as registered', r'^.{2,120}$', 'Your name as it is on your registration.'),
    ProField(
      'council',
      'Medical council',
      r'^.{2,80}$',
      'The council you are registered with.',
      hint: 'NMC, or your state’s medical council',
    ),
    ProField('registration_number', 'Registration number', _code, _codeRule),
    ProField(
      'registration_year',
      'Year of registration',
      r'^(19[5-9][0-9]|20[0-9][0-9])$',
      'A year like 2014.',
      digits: true,
    ),
    ProField('speciality', 'Speciality', r'^.{2,80}$', 'Your speciality, for example general medicine.'),
    ProField('hpr_id', 'HPR ID (optional)', r'^[0-9]{14}$', 'An HPR ID is 14 digits.', required: false, digits: true),
  ],
  ProKind.pharmacy: [
    ProField('store_name', 'Store name', r'^.{2,120}$', 'The name on your licence.'),
    ProField('drug_licence_20', 'Drug licence (Form 20)', _code40, _codeRule),
    ProField('drug_licence_21', 'Drug licence (Form 21)', _code40, _codeRule),
    ProField(
      'gstin',
      'GSTIN',
      r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
      'A GSTIN is 15 characters, like 24ABCDE1234F1Z5.',
    ),
    ProField('pharmacist_registration', 'Pharmacist’s registration', _code40, _codeRule),
  ],
  ProKind.lab: [
    ProField('lab_name', 'Lab name', r'^.{2,120}$', 'The name on your licence.'),
    ProField('licence', 'Licence or registration', _code40, _codeRule),
    ProField('nabl_number', 'NABL number (optional)', _code40, _codeRule, required: false),
  ],
  ProKind.imaging: [
    ProField('centre_name', 'Centre name', r'^.{2,120}$', 'The name on your registration.'),
    ProField('pcpndt_registration', 'PCPNDT registration (for ultrasound)', _code40, _codeRule, required: false),
    ProField('aerb_licence', 'AERB licence (for X-ray and CT)', _code40, _codeRule, required: false),
  ],
  ProKind.homecare: [
    ProField('agency_name', 'Agency name', r'^.{2,120}$', 'The name on your registration.'),
    ProField('establishment_registration', 'Clinical establishment registration', _code40, _codeRule),
  ],
  ProKind.ambulance: [
    ProField('service_name', 'Service name', r'^.{2,120}$', 'The name your ambulance runs under.'),
    ProField(
      'vehicle_registration',
      'Vehicle registration',
      r'^[A-Z]{2}[ -]?[0-9]{1,2}[ -]?[A-Z]{0,3}[ -]?[0-9]{1,4}$',
      'As on the number plate, like GJ 01 AB 1234.',
    ),
  ],
  ProKind.bloodbank: [
    ProField('centre_name', 'Blood centre name', r'^.{2,120}$', 'The name on your licence.'),
    ProField('blood_centre_licence', 'Blood centre licence', _code40, _codeRule),
  ],
  ProKind.equipment: [
    ProField('store_name', 'Store name', r'^.{2,120}$', 'The name on your registration.'),
    ProField('shop_registration', 'Shop registration', _code40, _codeRule),
  ],
  ProKind.optician: [
    ProField('store_name', 'Store name', r'^.{2,120}$', 'The name on your registration.'),
    ProField('shop_registration', 'Shop registration', _code40, _codeRule),
    ProField('optometrist_registration', 'Optometrist’s registration (optional)', _code40, _codeRule, required: false),
  ],
  ProKind.hospital: [
    ProField('name', 'Name', r'^.{2,120}$', 'The name on your registration.'),
    ProField(
      'hfr_id',
      'HFR ID (optional)',
      r'^[A-Za-z0-9]{8,20}$',
      'An HFR ID is 8 to 20 letters and numbers.',
      required: false,
    ),
    ProField('registration_number', 'Registration number', _code40, _codeRule),
    ProField('contact_person', 'Contact person', r'^.{2,80}$', 'Someone we can talk to about it.'),
  ],
};

/// The three documents every partner sends.
enum ProDoc {
  certificate('certificate', 'Your registration certificate', 'Or licence, for a pharmacy, lab or hospital.'),
  governmentId('government_id', 'A government ID', 'Aadhaar, PAN, passport or voter ID.'),
  selfie('selfie', 'A selfie', 'A clear photo of your face, so a person can match it to your ID.');

  const ProDoc(this.server, this.label, this.why);
  final String server;
  final String label;
  final String why;

  static ProDoc? from(Object? s) {
    for (final d in values) {
      if (d.server == s) return d;
    }
    return null;
  }
}

/// A partner's application, as the server keeps it.
@immutable
class ProApplication {
  const ProApplication({
    required this.id,
    required this.kind,
    this.status = ProStatus.draft,
    this.details = const {},
    this.fixFields = const [],
    this.reason,
    this.documents = const {},
    this.fresh = const {},
  });
  final String id;
  final ProKind kind;
  final ProStatus status;
  final Map<String, String> details;

  /// Needs changes: only these fields and documents open.
  final List<String> fixFields;
  final String? reason;
  final Set<ProDoc> documents;

  /// Needs changes: documents sent since the decision (a new one, as asked).
  final Set<ProDoc> fresh;

  bool get open => status == ProStatus.draft || status == ProStatus.needsChanges;
  bool canEdit(String key) =>
      status == ProStatus.draft || (status == ProStatus.needsChanges && fixFields.contains(key));

  /// Every required field filled, by the server's rules.
  bool get detailsDone => proFields[kind]!.every((f) => f.check(details[f.key]) == null);
  bool get documentsDone => ProDoc.values.every(documents.contains);

  ProApplication copyWith({
    Map<String, String>? details,
    Set<ProDoc>? documents,
    Set<ProDoc>? fresh,
    ProStatus? status,
  }) => ProApplication(
    id: id,
    kind: kind,
    status: status ?? this.status,
    details: details ?? this.details,
    fixFields: fixFields,
    reason: reason,
    documents: documents ?? this.documents,
    fresh: fresh ?? this.fresh,
  );
}

/// Reads an application and its documents from the server's rows. Pure, so every shape is tested.
ProApplication? proApplicationFrom(Object? row, Object? docs) {
  if (row is! Map || row['id'] is! String) return null;
  final kind = ProKind.from(row['kind']);
  if (kind == null) return null;
  final raw = row['details'];
  final details = <String, String>{
    if (raw is Map)
      for (final e in raw.entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
  };
  final decided = row['decided_at'] is String ? DateTime.tryParse(row['decided_at'] as String) : null;
  const statuses = {
    'draft': ProStatus.draft,
    'submitted': ProStatus.submitted,
    'checking': ProStatus.checking,
    'needs_changes': ProStatus.needsChanges,
    'approved': ProStatus.approved,
    'rejected': ProStatus.rejected,
  };
  return ProApplication(
    id: row['id'] as String,
    kind: kind,
    status: statuses[row['status']] ?? ProStatus.draft,
    details: details,
    fixFields: [
      for (final f in (row['fix_fields'] is List ? row['fix_fields'] as List : const [])) ?(f is String ? f : null),
    ],
    reason: row['reason'] is String ? row['reason'] as String : null,
    documents: {
      for (final d in (docs is List ? docs : const []))
        if (d is Map) ?ProDoc.from(d['kind']),
    },
    fresh: {
      if (decided != null)
        for (final d in (docs is List ? docs : const []))
          if (d is Map && _after(d['uploaded_at'], decided)) ?ProDoc.from(d['kind']),
    },
  );
}

bool _after(Object? raw, DateTime than) {
  final t = raw is String ? DateTime.tryParse(raw) : null;
  return t != null && t.isAfter(than);
}

/// A file someone picked, before it goes anywhere.
@immutable
class PickedDoc {
  const PickedDoc({required this.name, required this.bytes, this.knownSize});
  final String name;
  final Uint8List bytes;

  /// The file's size when it was too big to read at all.
  final int? knownSize;

  int get size => knownSize ?? bytes.length;

  /// PDF, JPG or PNG, by its name; null for anything else.
  String? get mime => switch (name.split('.').last.toLowerCase()) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    _ => null,
  };

  String get extension => switch (mime) {
    'application/pdf' => 'pdf',
    'image/png' => 'png',
    _ => 'jpg',
  };

  static const maxBytes = 10485760;

  /// Null when it can go; otherwise why not (PR-08).
  String? get problem {
    if (mime == null) return ProCopy.wrongType;
    if (size > maxBytes) return ProCopy.tooBig;
    if (bytes.isEmpty) return ProCopy.emptyFile;
    return null;
  }
}

/// The words of the partner screens.
abstract final class ProCopy {
  static const welcome = 'care for patients,\nyour way.';
  static const welcomeLede =
      'Doctors, pharmacies, labs and hospitals join ApneDoctors here. A person checks every partner before anyone can '
      'find them.';
  static const join = 'Join as a partner';
  static const back = 'Back to ApneDoctors';
  static const who = 'join as a\npartner.';
  static const whoNext =
      'You add your details and three documents. A person checks them. Come back here to see where '
      'it stands.';
  static String details(ProKind k) => switch (k) {
    ProKind.doctor => 'your\nregistration.',
    ProKind.pharmacy => 'your\npharmacy.',
    ProKind.lab => 'your\nlab.',
    ProKind.hospital => 'your hospital\nor clinic.',
    ProKind.imaging => 'your imaging\ncentre.',
    ProKind.homecare => 'your home\ncare.',
    ProKind.ambulance => 'your\nambulance.',
    ProKind.bloodbank => 'your blood\nbank.',
    ProKind.equipment => 'your\nrentals.',
    ProKind.optician => 'your\nshop.',
  };
  static const detailsLede = 'Exactly as on your papers. It lands on your card as you type.';
  static const next = 'Continue';
  static const saving = 'Saving';
  static const documents = 'three\ndocuments.';
  static const documentsLede = 'PDF, JPG or PNG, up to 10 MB each. Only the people who check partners see them.';
  static const chooseFile = 'Choose a file';
  static const takePhoto = 'Take a photo';
  static const uploading = 'Sending';
  static const attached = 'Attached';
  static const replace = 'Replace';
  static const tryAgain = 'Try again';
  static const send = 'Send for checking';
  static const sending = 'Sending';
  static const wrongType = 'That file can’t be sent. Use a PDF, JPG or PNG.';
  static const emptyFile = 'That file is empty. Choose another.';
  static const tooBig = 'That file is over 10 MB. Choose a smaller one.';
  static const uploadFailed = 'That didn’t send. Check your connection and try again.';
  static String missingField(String label) => 'Still needed: $label.';
  static String missingDoc(String label) => 'Still needed: ${label.toLowerCase()}.';
  static const failed = 'That didn’t go through. Try again in a moment.';
  static const locked = 'This is with the people who check it now, so it can’t change.';

  // where it stands
  static const status = 'where it\nstands.';
  static const statusLede = 'A person at ApneDoctors checks every partner. Come back here to see where it stands.';
  static const sent = 'Sent';
  static const checking = 'Checking';
  static const approved = 'Approved';
  static const verified = 'You’re verified.';
  static const verifiedNext = 'Your partner home is being built next.';
  static const needsChanges = 'A few things to fix.';
  static const fix = 'Fix and send again';
  static const rejected = 'Not approved.';
  static const rejectedAsk =
      'To ask about it, write to our grievance officer, ${Legal.grievanceOfficer}, at ${Legal.grievanceEmailShown}.';
  static const asPatient = 'Use ApneDoctors as a patient';
  static const couldNotLoad = 'Where it stands couldn’t load just now.';

  // the card
  static String cardKind(ProKind k) => k.label.toUpperCase();
  static const cardSeal = 'checking';
  static const cardVerified = 'verified';
}

/// What saving came to.
sealed class ProSave {
  const ProSave();
}

class ProSaved extends ProSave {
  const ProSaved(this.id);
  final String id;
}

/// The server refused [field] (or the whole thing: field null) with [word].
class ProSaveRefused extends ProSave {
  const ProSaveRefused(this.word, {this.field});
  final String word;
  final String? field;
}

/// What sending for checking came to.
sealed class ProSubmit {
  const ProSubmit();
}

class ProSubmitted extends ProSubmit {
  const ProSubmitted();
}

/// Missing [what] (a field key or a document), or refused with [word].
class ProSubmitRefused extends ProSubmit {
  const ProSubmitRefused(this.word, {this.what});
  final String word;
  final String? what;
}

/// A refusal from the database, read: the error word and the field or document it names. Pure.
({String word, String? what}) proRefusal(PostgrestException e) =>
    (word: e.message, what: e.details is String ? e.details as String : null);

/// Talks to the server for partners. Screens ask; tests swap in their own.
abstract class ProService {
  /// This person's application of [kind] (with its documents), or null when there's none. Throws when unreachable.
  Future<ProApplication?> mine(ProKind kind);
  Future<ProSave> save(ProKind kind, Map<String, String?> details);

  /// Uploads to `pro-docs/<your id>/…` and attaches it. Null when it worked; otherwise what to say.
  Future<String?> upload(String applicationId, ProDoc doc, PickedDoc file);
  Future<ProSubmit> submit(String applicationId);
}

class SupabaseProService implements ProService {
  SupabaseProService(this.client, {this.timeout = const Duration(seconds: 20)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<ProApplication?> mine(ProKind kind) async {
    final me = client.auth.currentUser?.id;
    if (me == null) return null;
    final row = await client
        .from('pro_applications')
        .select('id, kind, status, details, fix_fields, reason, decided_at')
        .eq('user_id', me)
        .eq('kind', kind.server)
        .maybeSingle()
        .timeout(timeout);
    if (row == null) return null;
    final docs = await client
        .from('pro_documents')
        .select('kind, uploaded_at')
        .eq('application_id', row['id'])
        .timeout(timeout);
    return proApplicationFrom(row, docs);
  }

  @override
  Future<ProSave> save(ProKind kind, Map<String, String?> details) async {
    try {
      final r = await client
          .rpc<dynamic>(
            'save_pro_application',
            params: {
              'kind': kind.server,
              'details': {for (final e in details.entries) e.key: e.value?.trim()},
            },
          )
          .timeout(timeout);
      return r is Map && r['id'] is String ? ProSaved(r['id'] as String) : const ProSaveRefused('failed');
    } on PostgrestException catch (e) {
      final r = proRefusal(e);
      return ProSaveRefused(r.word, field: r.what);
    } catch (_) {
      return const ProSaveRefused('failed');
    }
  }

  @override
  Future<String?> upload(String applicationId, ProDoc doc, PickedDoc file) async {
    final problem = file.problem;
    if (problem != null) return problem;
    final me = client.auth.currentUser?.id;
    if (me == null) return ProCopy.uploadFailed;
    final path = '$me/${doc.server}-${DateTime.now().millisecondsSinceEpoch}.${file.extension}';
    try {
      await client.storage
          .from('pro-docs')
          .uploadBinary(path, file.bytes, fileOptions: FileOptions(contentType: file.mime))
          .timeout(const Duration(seconds: 90));
      await client
          .rpc<dynamic>(
            'attach_pro_document',
            params: {'application_id': applicationId, 'kind': doc.server, 'storage_path': path},
          )
          .timeout(timeout);
      return null;
    } on PostgrestException catch (e) {
      return switch (e.message) {
        'application_locked' || 'field_locked' => ProCopy.locked,
        'document_invalid' => ProCopy.wrongType,
        _ => ProCopy.uploadFailed,
      };
    } catch (_) {
      return ProCopy.uploadFailed;
    }
  }

  @override
  Future<ProSubmit> submit(String applicationId) async {
    try {
      await client.rpc<dynamic>('submit_pro_application', params: {'application_id': applicationId}).timeout(timeout);
      return const ProSubmitted();
    } on PostgrestException catch (e) {
      final r = proRefusal(e);
      return ProSubmitRefused(r.word, what: r.what);
    } catch (_) {
      return const ProSubmitRefused('failed');
    }
  }
}

final proServiceProvider = Provider<ProService>((ref) => SupabaseProService(ref.read(supabaseProvider)));

/// Picks a document: a file (PDF, JPG, PNG) or a photo from the camera. Tests swap it.
abstract class DocPicker {
  Future<PickedDoc?> chooseFile();
  Future<PickedDoc?> takePhoto({bool front = false});
}

class DevicePicker implements DocPicker {
  const DevicePicker();

  @override
  Future<PickedDoc?> chooseFile() async {
    try {
      final r = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      final f = r.isEmpty ? null : r.first;
      if (f == null) return null;
      // a file over the limit is refused before it is read (PR-08)
      final size = await f.length();
      if (size != null && size > PickedDoc.maxBytes) {
        return PickedDoc(name: f.name, bytes: Uint8List(0), knownSize: size);
      }
      return PickedDoc(name: f.name, bytes: await f.readAsBytes());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PickedDoc?> takePhoto({bool front = false}) async {
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: front ? CameraDevice.front : CameraDevice.rear,
        imageQuality: 85,
        maxWidth: 2400,
      );
      if (x == null) return null;
      final name = x.name.contains('.') ? x.name : '${x.name}.jpg';
      return PickedDoc(name: name, bytes: await x.readAsBytes());
    } catch (_) {
      return null;
    }
  }
}

final docPickerProvider = Provider<DocPicker>((ref) => const DevicePicker());
