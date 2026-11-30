import 'dart:async';

import 'package:apnedoctors/features/pro/doctor.dart';
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/features/review/review.dart';

/// A doctor's application as the server would open it for a reviewer.
OpenedApplication openedDoctor({
  String id = 'app-1',
  bool taken = false,
  List<Asked> history = const [],
  List<ReviewDoc>? docs,
}) => OpenedApplication(
  id: id,
  kind: ProKind.doctor,
  details: const {
    'full_name': 'Asha Rao',
    'council': 'Gujarat Medical Council',
    'registration_number': 'G-28411',
    'registration_year': '2014',
    'speciality': 'General medicine',
  },
  registrationTaken: taken,
  history: history,
  documents:
      docs ??
      const [
        ReviewDoc(doc: ProDoc.certificate, path: 'u/certificate.pdf', mime: 'application/pdf', bytes: 1258291),
        ReviewDoc(doc: ProDoc.governmentId, path: 'u/government_id.jpg', mime: 'image/jpeg', bytes: 655360),
        ReviewDoc(doc: ProDoc.selfie, path: 'u/selfie.jpg', mime: 'image/jpeg', bytes: 420000),
      ],
);

/// Stands in for the server's review functions, remembering every call.
class FakeReviewService implements ReviewService {
  FakeReviewService({
    this.reviewer = true,
    List<QueueItem>? items,
    this.opened,
    this.openRefusal,
    this.decideRefusal,
    this.unreachable = false,
    this.linkWorks = true,
  }) : items = items ?? const [];

  bool reviewer;
  List<QueueItem> items;
  OpenedApplication? opened;
  String? openRefusal;
  String? decideRefusal;
  bool unreachable;
  bool linkWorks;
  Completer<ReviewResult>? holdDecide;

  int queueLoads = 0;
  final opens = <String>[];
  final decisions = <(String, Decision, String?, List<String>)>[];
  final links = <String>[];

  @override
  Future<bool> amReviewer() async => reviewer;

  @override
  Future<List<QueueItem>> queue() async {
    queueLoads++;
    if (unreachable) throw TimeoutException('offline');
    return items;
  }

  @override
  Future<(OpenedApplication?, ReviewResult)> open(String id) async {
    opens.add(id);
    if (unreachable) return (null, const ReviewFailed());
    final r = openRefusal;
    if (r != null) return (null, ReviewRefused(r));
    return (opened ?? openedDoctor(id: id), const ReviewDone());
  }

  @override
  Future<ReviewResult> decide(String id, Decision decision, {String? reason, List<String> fix = const []}) async {
    decisions.add((id, decision, reason, fix));
    final hold = holdDecide;
    if (hold != null) return hold.future;
    if (unreachable) return const ReviewFailed();
    final r = decideRefusal;
    if (r != null) return ReviewRefused(r);
    items = [
      for (final i in items)
        if (i.id != id) i,
    ];
    return const ReviewDone();
  }

  @override
  Future<Uri?> link(String path) async {
    links.add(path);
    return linkWorks ? Uri.parse('https://example.test/signed/$path') : null;
  }
}

/// Stands in for the doctor's presence: whether they're verified, and every here/away sent.
class FakeDoctorService implements DoctorService {
  FakeDoctorService({this.verified = true, this.online = false, this.works = true});
  bool verified;
  bool online;
  bool works;
  final sent = <bool>[];

  @override
  Future<MyDoctor?> me() async => verified ? MyDoctor(fullName: 'Asha Rao', online: online) : null;

  @override
  Future<bool> here(bool on) async {
    sent.add(on);
    if (!works) return false;
    online = on;
    return true;
  }
}
