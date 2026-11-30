import 'dart:async';

import 'package:apnedoctors/features/pro/doctor.dart';
import 'package:apnedoctors/features/pro/practice.dart';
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

/// Stands in for the server's practice functions: keeps what was saved, refuses what it's told to, remembers calls.
class FakePracticeService implements PracticeService {
  FakePracticeService({MyPractice? mine, this.unreachable = false, this.refuse, this.refuseHours})
    : mine_ = mine ?? const MyPractice();

  MyPractice mine_;
  bool unreachable;
  PracticeRefused? refuse;
  PracticeRefused? refuseHours;
  final saved = <Practice>[];
  final savedHours = <List<HoursRange>>[];

  @override
  Future<MyPractice> mine() async {
    if (unreachable) throw TimeoutException('offline');
    return mine_;
  }

  @override
  Future<PracticeSave> save(Practice p) async {
    if (unreachable) return const PracticeRefused('failed');
    final r = refuse;
    if (r != null) return r;
    saved.add(p);
    mine_ = MyPractice(practice: p, hours: mine_.hours);
    return const PracticeSaved();
  }

  final locations = <(double, double)>[];

  @override
  Future<PracticeSave> setLocation(double lat, double lng) async {
    if (unreachable) return const PracticeRefused('failed');
    locations.add((lat, lng));
    final p = mine_.practice;
    if (p != null) {
      mine_ = MyPractice(
        practice: Practice(
          feeRupees: p.feeRupees,
          clinicName: p.clinicName,
          address: p.address,
          city: p.city,
          pincode: p.pincode,
          about: p.about,
          languages: p.languages,
          visitMinutes: p.visitMinutes,
          department: p.department,
          followUpDays: p.followUpDays,
          room: p.room,
          facilities: p.facilities,
          deskCode: p.deskCode,
          lat: lat,
          lng: lng,
        ),
        hours: mine_.hours,
      );
    }
    return const PracticeSaved();
  }

  @override
  Future<PracticeSave> saveHours(List<HoursRange> hours) async {
    if (unreachable) return const PracticeRefused('failed');
    final r = refuseHours;
    if (r != null) return r;
    savedHours.add(hours);
    mine_ = MyPractice(practice: mine_.practice, hours: hours);
    return const PracticeSaved();
  }
}

const ashaPractice = Practice(
  feeRupees: 500,
  clinicName: 'Rao Clinic',
  address: '12 Station Road, Navrangpura',
  city: 'Ahmedabad',
  pincode: '380009',
  about: 'General physician. I listen first.',
  languages: ['English', 'Gujarati', 'Hindi'],
  visitMinutes: 15,
);
