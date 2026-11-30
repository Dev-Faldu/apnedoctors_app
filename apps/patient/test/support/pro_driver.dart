import 'dart:async';
import 'dart:typed_data';

import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/pro/pro.dart';

/// Stands in for the server's partner functions: keeps one application per kind, checks fields with the server's own
/// patterns (as the real `save_pro_application` would), and remembers every call.
class FakeProService implements ProService {
  FakeProService({this.app, this.unreachable = false, this.saveRefusal, this.uploadError, this.submitRefusal});

  ProApplication? app;
  bool unreachable;
  ProSaveRefused? saveRefusal;
  String? uploadError;
  ProSubmitRefused? submitRefusal;
  Completer<ProSubmit>? holdSubmit;
  Completer<String?>? holdUpload;

  int loads = 0;
  final saves = <Map<String, String?>>[];
  final uploads = <(ProDoc, String)>[];
  int submits = 0;

  @override
  Future<ProApplication?> mine(ProKind kind) async {
    loads++;
    if (unreachable) throw TimeoutException('offline');
    final a = app;
    return a != null && a.kind == kind ? a : null;
  }

  @override
  Future<ProSave> save(ProKind kind, Map<String, String?> details) async {
    saves.add(details);
    final r = saveRefusal;
    if (r != null) return r;
    final merged = {...?app?.details};
    details.forEach((k, v) => v == null ? merged.remove(k) : merged[k] = v);
    app = (app ?? ProApplication(id: 'app-1', kind: kind)).copyWith(details: merged);
    return ProSaved(app!.id);
  }

  @override
  Future<String?> upload(String applicationId, ProDoc doc, PickedDoc file) async {
    uploads.add((doc, file.name));
    final hold = holdUpload;
    final err = hold != null ? await hold.future : uploadError;
    if (err == null) app = app!.copyWith(documents: {...app!.documents, doc});
    return err;
  }

  @override
  Future<ProSubmit> submit(String applicationId) async {
    submits++;
    final hold = holdSubmit;
    if (hold != null) return hold.future;
    final r = submitRefusal;
    if (r != null) return r;
    app = app!.copyWith(status: ProStatus.submitted);
    return const ProSubmitted();
  }
}

/// Picks whatever the test hands it next; null: they changed their mind.
class FakePicker implements DocPicker {
  FakePicker({this.file, this.photo});
  PickedDoc? file;
  PickedDoc? photo;
  final fronts = <bool>[];

  @override
  Future<PickedDoc?> chooseFile() async => file;

  @override
  Future<PickedDoc?> takePhoto({bool front = false}) async {
    fronts.add(front);
    return photo;
  }
}

final pdf = PickedDoc(name: 'registration.pdf', bytes: Uint8List.fromList(List.filled(2048, 7)));
final jpg = PickedDoc(name: 'IMG_2041.jpg', bytes: Uint8List.fromList(List.filled(4096, 9)));

/// A doctor's details that the server takes.
const asha = {
  'full_name': 'Asha Rao',
  'council': 'Gujarat Medical Council',
  'registration_number': 'G-28411',
  'registration_year': '2014',
  'speciality': 'General medicine',
};

ProApplication doctorApp({
  ProStatus status = ProStatus.draft,
  Map<String, String> details = asha,
  Set<ProDoc> documents = const {},
  List<String> fixFields = const [],
  String? reason,
  Set<ProDoc> fresh = const {},
}) => ProApplication(
  id: 'app-1',
  kind: ProKind.doctor,
  status: status,
  details: details,
  documents: documents,
  fixFields: fixFields,
  reason: reason,
  fresh: fresh,
);
