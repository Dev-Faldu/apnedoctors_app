import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/pro.dart';

/// Reviewing partners (docs/product/specs/pro.md, PR6–PR7, PR-23–PR-34): the people at ApneDoctors who check every
/// application. The server decides who is a reviewer (`private.reviewers`); the app only asks.

/// Who has an application in the queue open right now.
enum Checking { nobody, you, someone }

/// One application waiting to be checked.
@immutable
class QueueItem {
  const QueueItem({
    required this.id,
    required this.kind,
    required this.title,
    this.submittedAt,
    this.checking = Checking.nobody,
    this.own = false,
  });
  final String id;
  final ProKind kind;
  final String title;
  final DateTime? submittedAt;
  final Checking checking;

  /// The reviewer's own application: someone else checks it (PR-27).
  final bool own;
}

/// The queue, read from the server's rows. Pure, so every shape is tested; rows it can't read are left out.
List<QueueItem> queueFrom(Object? raw) => [
  if (raw is List)
    for (final r in raw)
      if (r is Map && r['id'] is String && ProKind.from(r['kind']) != null)
        QueueItem(
          id: r['id'] as String,
          kind: ProKind.from(r['kind'])!,
          title: r['title'] is String && (r['title'] as String).trim().isNotEmpty
              ? (r['title'] as String).trim()
              : ProKind.from(r['kind'])!.label,
          submittedAt: r['submitted_at'] is String ? DateTime.tryParse(r['submitted_at'] as String) : null,
          checking: switch (r['checking']) {
            'you' => Checking.you,
            'someone' => Checking.someone,
            _ => Checking.nobody,
          },
          own: r['own'] == true,
        ),
];

/// One document of an application, to open.
@immutable
class ReviewDoc {
  const ReviewDoc({required this.doc, required this.path, required this.mime, required this.bytes});
  final ProDoc doc;
  final String path;
  final String mime;
  final int bytes;

  bool get isImage => mime == 'image/jpeg' || mime == 'image/png';

  /// "PDF · 1.2 MB", "Photo · 640 KB".
  String get about {
    final kind = isImage ? 'Photo' : 'PDF';
    final size = bytes >= 1024 * 1024
        ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(bytes / 1024).ceil()} KB';
    return '$kind · $size';
  }
}

/// Something asked of them before (without who asked).
@immutable
class Asked {
  const Asked({required this.decision, this.reason, this.fixFields = const [], this.at});
  final String decision;
  final String? reason;
  final List<String> fixFields;
  final DateTime? at;
}

/// An application opened for checking: everything a reviewer needs.
@immutable
class OpenedApplication {
  const OpenedApplication({
    required this.id,
    required this.kind,
    required this.details,
    this.submittedAt,
    this.registrationTaken = false,
    this.documents = const [],
    this.history = const [],
  });
  final String id;
  final ProKind kind;
  final Map<String, String> details;
  final DateTime? submittedAt;

  /// The registration is already on someone else's verified entry (PR-30).
  final bool registrationTaken;
  final List<ReviewDoc> documents;
  final List<Asked> history;

  String get title {
    final key = switch (kind) {
      ProKind.doctor => 'full_name',
      ProKind.pharmacy => 'store_name',
      ProKind.lab => 'lab_name',
      ProKind.hospital => 'name',
    };
    final t = details[key]?.trim();
    return t == null || t.isEmpty ? kind.label : t;
  }
}

/// An opened application, read from the server's reply. Pure.
OpenedApplication? openedFrom(Object? raw) {
  if (raw is! Map || raw['id'] is! String) return null;
  final kind = ProKind.from(raw['kind']);
  if (kind == null) return null;
  final d = raw['details'];
  return OpenedApplication(
    id: raw['id'] as String,
    kind: kind,
    details: {
      if (d is Map)
        for (final e in d.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
    },
    submittedAt: raw['submitted_at'] is String ? DateTime.tryParse(raw['submitted_at'] as String) : null,
    registrationTaken: raw['registration_taken'] == true,
    documents: [
      for (final x in (raw['documents'] is List ? raw['documents'] as List : const []))
        if (x is Map && ProDoc.from(x['kind']) != null && x['path'] is String)
          ReviewDoc(
            doc: ProDoc.from(x['kind'])!,
            path: x['path'] as String,
            mime: x['mime'] is String ? x['mime'] as String : 'application/pdf',
            bytes: x['bytes'] is int ? x['bytes'] as int : 0,
          ),
    ],
    history: [
      for (final h in (raw['history'] is List ? raw['history'] as List : const []))
        if (h is Map && h['action'] is String)
          Asked(
            decision: h['action'] as String,
            reason: h['reason'] is String ? h['reason'] as String : null,
            fixFields: [
              for (final f in (h['fix_fields'] is List ? h['fix_fields'] as List : const [])) ?(f is String ? f : null),
            ],
            at: h['at'] is String ? DateTime.tryParse(h['at'] as String) : null,
          ),
    ],
  );
}

/// A reviewer's decision.
enum Decision {
  approve('approved'),
  changes('needs_changes'),
  reject('rejected');

  const Decision(this.server);
  final String server;
}

/// What deciding (or opening) came to.
sealed class ReviewResult {
  const ReviewResult();
}

class ReviewDone extends ReviewResult {
  const ReviewDone();
}

/// The server said no, with [word] (`application_not_open`, `registration_taken`, …).
class ReviewRefused extends ReviewResult {
  const ReviewRefused(this.word);
  final String word;
}

/// Couldn't reach the server.
class ReviewFailed extends ReviewResult {
  const ReviewFailed();
}

/// The words of the review screens.
abstract final class ReviewCopy {
  static const label = 'APNEDOCTORS TEAM';
  static const forTheTeam = 'FOR THE TEAM';
  static const entry = 'Review partners';
  static const entryWhy = 'Doctors, pharmacies, labs and hospitals waiting to be checked.';

  static const queue = 'partners\nwaiting.';
  static const queueLede = 'Oldest first. Opening one tells them it’s being checked.';
  static const empty = 'nobody’s\nwaiting.';
  static const emptyLede = 'New applications land here, oldest first.';
  static const checkAgain = 'Check again';
  static const couldNotLoad = 'The queue couldn’t load just now. Check your connection, then try again.';
  static const tryAgain = 'Try again';
  static const isNew = 'New';
  static const youreChecking = 'You’re checking it';
  static const someoneChecking = 'Someone’s checking it';
  static const yours = 'Yours: someone else checks it';

  static String sent(DateTime? at, DateTime now) {
    if (at == null) return 'Sent';
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(at.year, at.month, at.day)).inDays;
    return switch (days) {
      <= 0 => 'Sent today',
      1 => 'Sent yesterday',
      _ => 'Sent $days days ago',
    };
  }

  static const application = 'check this\napplication.';
  static const opening = 'Opening it';
  static const details = 'WHAT THEY TOLD US';
  static const documents = 'DOCUMENTS';
  static const before = 'ASKED BEFORE';
  static const notGiven = 'Not given';
  static const open = 'Open';
  static const fileFailed = 'That file didn’t open. Try again.';
  static const taken = 'This registration is already on a verified doctor. Don’t approve it until you know why.';
  static const approve = 'Approve';
  static const askChanges = 'Ask for changes';
  static const notApproved = 'Not approved';

  static const approveTitle = 'approve this\npartner?';
  static String approveWhat(OpenedApplication a) => switch (a.kind) {
    ProKind.doctor => '${a.title} becomes a verified doctor. Patients see them when they go online.',
    _ => '${a.title} becomes a verified ${a.kind.label.toLowerCase()}. Their partner home comes next.',
  };
  static const notYet = 'Not yet';
  static const changesTitle = 'what needs\nfixing?';
  static const changesWhy = 'Only what you pick opens for them.';
  static const rejectTitle = 'not\napproved.';
  static const rejectWhy = 'They see what you write, with how to ask about it.';
  static const reasonLabel = 'Tell them why';
  static const reasonHint = 'For example: the selfie is too dark to match the ID.';
  static const send = 'Send';
  static const sending = 'Sending';
  static const deciding = 'Saving';
  static const pickOne = 'Pick at least one thing to fix.';
  static const sayWhy = 'Say why, so they know what to do.';
  static const tooLong = 'Keep it to 500 letters.';
  static const reasonMax = 500;

  static String done(Decision d, String title) => switch (d) {
    Decision.approve => 'Approved. $title is verified now.',
    Decision.changes => 'Sent back to $title with what to fix.',
    Decision.reject => 'Not approved. $title sees why.',
  };

  static String refused(String word) => switch (word) {
    'application_not_open' => 'Someone already decided this one.',
    'own_application' => 'That’s your own application. Someone else checks it.',
    'registration_taken' => 'That registration is already on a verified doctor.',
    'not_a_reviewer' => 'Only reviewers can do this.',
    'reason_needed' => sayWhy,
    'fix_fields_needed' => pickOne,
    'reason_too_long' => tooLong,
    _ => 'That didn’t go through. Try again in a moment.',
  };

  static const failed = 'That didn’t go through. Check your connection, then try again.';
}

/// Talks to the server for reviewers. Screens ask; tests swap in their own.
abstract class ReviewService {
  /// Whether the signed-in person is a reviewer; false when it can't be known.
  Future<bool> amReviewer();

  /// The applications waiting, oldest first. Throws when unreachable.
  Future<List<QueueItem>> queue();

  /// Opens one for checking (it moves to Checking). Returns the application, or a refusal word.
  Future<(OpenedApplication?, ReviewResult)> open(String id);
  Future<ReviewResult> decide(String id, Decision decision, {String? reason, List<String> fix = const []});

  /// A link to a document that lasts a minute (PR-28), or null.
  Future<Uri?> link(String path);
}

class SupabaseReviewService implements ReviewService {
  SupabaseReviewService(this._client);
  final SupabaseClient _client;

  @override
  Future<bool> amReviewer() async {
    try {
      return await _client.rpc<dynamic>('am_i_reviewer').timeout(const Duration(seconds: 8)) == true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<QueueItem>> queue() async =>
      queueFrom(await _client.rpc<dynamic>('review_queue').timeout(const Duration(seconds: 10)));

  @override
  Future<(OpenedApplication?, ReviewResult)> open(String id) async {
    try {
      final r = await _client.rpc<dynamic>('open_application', params: {'application_id': id});
      final app = openedFrom(r);
      return (app, app == null ? const ReviewFailed() : const ReviewDone());
    } on PostgrestException catch (e) {
      return (null, ReviewRefused(e.message));
    } catch (_) {
      return (null, const ReviewFailed());
    }
  }

  @override
  Future<ReviewResult> decide(String id, Decision decision, {String? reason, List<String> fix = const []}) async {
    try {
      await _client.rpc<dynamic>(
        'decide_application',
        params: {'application_id': id, 'decision': decision.server, 'reason': reason, 'fix_fields': fix},
      );
      return const ReviewDone();
    } on PostgrestException catch (e) {
      return ReviewRefused(e.message);
    } catch (_) {
      return const ReviewFailed();
    }
  }

  @override
  Future<Uri?> link(String path) async {
    try {
      return Uri.parse(await _client.storage.from('pro-docs').createSignedUrl(path, 60));
    } catch (_) {
      return null;
    }
  }
}

final reviewServiceProvider = Provider<ReviewService>((ref) => SupabaseReviewService(ref.read(supabaseProvider)));
