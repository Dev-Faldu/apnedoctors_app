// Discover's shorts (plan/deep/10 SHORT, T1, DOC, T7, T9; deep 13 P8a–P8c) on the live server
// (20261228180000_shorts). Free and open source, as the founder chose: recorded and compressed on the phone (the camera
// records H.264 at 720p and a capped bitrate), kept in Supabase Storage (the private `shorts` bucket, the doctor's own
// folder), played as a file through a link that lasts an hour. No paid video service. Patients never talk to other
// patients, so shorts have no comments.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/machines.dart' show MAnswer;

/// The doctor of a short, as verified.
@immutable
class ShortDoctor {
  const ShortDoctor({required this.id, required this.name, this.speciality, this.council, this.registration});

  final String id;
  final String name;
  final String? speciality;
  final String? council;
  final String? registration;

  /// "Dr Asha Rao", Dr once however the record writes it.
  String get title => name.startsWith('Dr ') ? name : 'Dr $name';

  /// "Gujarat Medical Council G-24518".
  String get verified => [council, registration].whereType<String>().join(' ');

  static ShortDoctor? from(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    return ShortDoctor(
      id: raw['id'] as String,
      name: '${raw['name'] ?? ''}',
      speciality: raw['speciality'] as String?,
      council: raw['council'] as String?,
      registration: raw['registration'] as String?,
    );
  }

  static List<ShortDoctor> list(Object? raw) => [for (final x in (raw is List ? raw : const [])) ?from(x)];
}

enum ShortStatus {
  review,
  published,
  removed;

  static ShortStatus of(Object? w) => switch (w) {
    'published' => published,
    'removed' => removed,
    _ => review,
  };
}

/// One short, as the server sends it; the status, kept line and reports only on the doctor's own and the team's.
@immutable
class Short {
  const Short({
    required this.id,
    required this.topic,
    required this.title,
    required this.captions,
    required this.videoPath,
    required this.seconds,
    required this.doctor,
    this.publishedAt,
    this.following = false,
    this.status = ShortStatus.published,
    this.firstFive = false,
    this.keptLine,
    this.keepReason,
    this.reviewReason,
    this.createdAt,
    this.openReports = 0,
    this.reports = const [],
  });

  final String id;
  final String topic;
  final String title;
  final List<String> captions;
  final String videoPath;
  final int seconds;
  final ShortDoctor doctor;
  final DateTime? publishedAt;
  final bool following;
  final ShortStatus status;
  final bool firstFive;
  final String? keptLine;
  final String? keepReason;
  final String? reviewReason;
  final DateTime? createdAt;
  final int openReports;

  /// The team's view of a reported short: why, in the reporters' own words, never who.
  final List<({String why, String? words, DateTime? at})> reports;

  Short copyWith({bool? following, ShortStatus? status, String? reviewReason, int? openReports}) => Short(
    id: id,
    topic: topic,
    title: title,
    captions: captions,
    videoPath: videoPath,
    seconds: seconds,
    doctor: doctor,
    publishedAt: publishedAt,
    following: following ?? this.following,
    status: status ?? this.status,
    firstFive: firstFive,
    keptLine: keptLine,
    keepReason: keepReason,
    reviewReason: reviewReason ?? this.reviewReason,
    createdAt: createdAt,
    openReports: openReports ?? this.openReports,
    reports: reports,
  );

  static Short? from(Object? raw) {
    if (raw is! Map || raw['id'] is! String) return null;
    final doctor = ShortDoctor.from(raw['doctor']);
    if (doctor == null) return null;
    final reps = raw['reports'];
    return Short(
      id: raw['id'] as String,
      topic: '${raw['topic'] ?? ''}',
      title: '${raw['title'] ?? ''}',
      captions: [for (final l in (raw['captions'] is List ? raw['captions'] as List : const [])) '$l'],
      videoPath: '${raw['video_path'] ?? ''}',
      seconds: (raw['duration_s'] as num?)?.toInt() ?? 0,
      doctor: doctor,
      publishedAt: DateTime.tryParse('${raw['published_at']}'),
      following: raw['following'] == true,
      status: ShortStatus.of(raw['status'] ?? 'published'),
      firstFive: raw['first_five'] == true,
      keptLine: raw['kept_line'] as String?,
      keepReason: raw['keep_reason'] as String?,
      reviewReason: raw['review_reason'] as String?,
      createdAt: DateTime.tryParse('${raw['created_at']}'),
      openReports: reps is num ? reps.toInt() : (reps is List ? reps.length : 0),
      reports: [
        for (final r in (reps is List ? reps : const []))
          if (r is Map) (why: '${r['why']}', words: r['words'] as String?, at: DateTime.tryParse('${r['at']}')),
      ],
    );
  }

  static List<Short> list(Object? raw) => [for (final x in (raw is List ? raw : const [])) ?from(x)];
}

/// A report the person made, and what the team decided.
@immutable
class ShortReport {
  const ShortReport({required this.shortId, required this.title, required this.why, this.at, this.outcome});

  final String shortId;
  final String title;
  final String why;
  final DateTime? at;

  /// 'kept', 'removed' or null while the team looks.
  final String? outcome;

  static List<ShortReport> list(Object? raw) => [
    for (final r in (raw is List ? raw : const []))
      if (r is Map && r['short_id'] is String)
        ShortReport(
          shortId: r['short_id'] as String,
          title: '${r['title'] ?? ''}',
          why: '${r['why']}',
          at: DateTime.tryParse('${r['at']}'),
          outcome: r['outcome'] as String?,
        ),
  ];
}

/// What waits for the trust team: shorts in review (oldest first) and published shorts someone reported.
@immutable
class TrustShorts {
  const TrustShorts({this.review = const [], this.reported = const []});

  final List<Short> review;
  final List<Short> reported;

  static TrustShorts from(Object? raw) => raw is Map
      ? TrustShorts(review: Short.list(raw['review']), reported: Short.list(raw['reported']))
      : const TrustShorts();
}

/// A short she recorded, ready to post.
@immutable
class ShortDraft {
  const ShortDraft({
    required this.topic,
    required this.title,
    required this.lines,
    required this.file,
    required this.seconds,
    this.keptLine,
    this.keepReason,
  });

  final String topic;
  final String title;
  final List<String> lines;

  /// The recording on this phone.
  final String file;
  final int seconds;
  final String? keptLine;
  final String? keepReason;

  String get captions => [
    for (final l in lines)
      if (l.trim().isNotEmpty) l.trim(),
  ].join('\n');
}

/// The topics a short can have, the server's own list (`private.anon_topics`); a teen sees only [teenTopics].
const shortTopics = [
  'Periods',
  'Skin',
  'Hair',
  'Sleep',
  'Mind',
  'Stomach',
  'Eyes',
  'Heart',
  'Bones and joints',
  'Fitness',
  'Sexual health',
  'Pregnancy',
  'Children',
  'Other',
];
const teenTopics = [
  'Periods',
  'Skin',
  'Hair',
  'Sleep',
  'Mind',
  'Stomach',
  'Eyes',
  'Heart',
  'Bones and joints',
  'Fitness',
  'Children',
  'Other',
];

/// How long a short may be, and the file's ceiling: the server's own limits.
const shortMinSeconds = 5;
const shortMaxSeconds = 90;
const shortMaxBytes = 41943040;

/// How the camera records: 720p H.264 at about 1.5 Mbit/s and 64 kbit/s sound, so 90 seconds stay near 18 MB.
const shortVideoBitrate = 1500000;
const shortAudioBitrate = 64000;

abstract final class ShortWords {
  // patients
  static const shortsTitle = 'Shorts from verified doctors';
  static const reading = 'Reading today’s shorts…';
  static const none = 'Shorts show here as verified doctors post them, five a day. None yet.';
  static const caughtUp = 'You’re caught up. See you tomorrow.';
  static String length(int s) => s < 60 ? '$s sec' : '${s ~/ 60} min${s % 60 == 0 ? '' : ' ${s % 60} sec'}';
  static String ofFive(int i, int n) => '${i + 1} of $n';
  static const captions = 'What she says';
  static const follow = 'Follow';
  static const following = 'Following';
  static const followLine = 'Following never tells the doctor who you are.';
  static const report = 'Report';
  static const doctorPage = 'See their page';
  static const play = 'Play';
  static const pause = 'Pause';
  static const cantPlay = 'This short didn’t play. Check your internet and try again.';
  static const gone = 'This short isn’t here any more.';
  static const education =
      'For learning, not for your own care. A doctor who sees you can tell you what fits you. '
      'In an emergency, call 112.';
  static const noComments = 'No comments here: on ApneDoctors, people never talk to each other, only to their doctors.';
  static const reportTitle = 'What’s wrong with it?';
  static const reportWhy = {
    'false_claim': 'A false health claim',
    'harmful': 'It could harm someone',
    'abuse': 'Abuse or hate',
    'other': 'Something else',
  };
  static const reportSent = 'Sent to the ApneDoctors team. We’ll tell you what they decide.';
  static const reportOnce = 'You’ve reported this one already. We’ll tell you what they decide.';
  static const yourReports = 'What you reported';
  static String outcome(String? o) => switch (o) {
    'removed' => 'Taken down',
    'kept' => 'Kept up: the team found it within the rules',
    _ => 'The team is looking',
  };
  static const followingTitle = 'Doctors you follow';
  static const followingNone = 'Nobody yet. Follow a doctor from their page or a short.';
  static const unfollow = 'Unfollow';
  static const doctorShorts = 'Their shorts';

  // the doctor
  static const writeTitle = 'Your short';
  static const writeLine = 'Write what you’ll say, a line at a time. It shows beside the lens while you record.';
  static const topic = 'Topic';
  static const titleHint = 'A title, e.g. “Sleep and your skin”';
  static const scriptHint = 'What you’ll say, one line each';
  static const toCamera = 'Open the camera';
  static const record = 'Record';
  static const stop = 'Stop';
  static const retake = 'Retake';
  static const useThis = 'Use this take';
  static String recording(int s) => '0:${s.toString().padLeft(2, '0')} of 1:30';
  static const tooShortTake = 'At least 5 seconds. Record again.';
  static const cameraOff =
      'The camera didn’t open. Allow the camera and microphone for ApneDoctors in your phone’s settings.';
  static const captionsLine = 'Your script is your captions. Change any line to match what you said.';
  static const sending = 'Sending your short…';
  static const toTeam =
      'With the ApneDoctors team. Your first five, and any line you kept, are read by a person before anyone sees them.';
  static const out = 'Out on Discover now.';
  static const mineTitle = 'Your shorts';
  static const mineNone = 'No shorts yet. Record one from Studio.';
  static String status(Short s) => switch (s.status) {
    ShortStatus.review => 'With the team',
    ShortStatus.published => s.openReports > 0 ? 'Out, and reported: the team is looking' : 'Out on Discover',
    ShortStatus.removed => 'Taken down${s.reviewReason == null ? '' : ': ${s.reviewReason}'}',
  };
  static const delete = 'Delete it';
  static const deleteAsk = 'Delete this short? It goes from Discover and from your phone’s list. This can’t be undone.';
  static const deleted = 'Deleted.';
  static const newShort = 'Record a short';

  // the team
  static const teamTitle = 'Shorts to look at';
  static const teamNone = 'Nothing waiting.';
  static const firstFive = 'One of their first five';
  static String kept(String line, String reason) => 'Kept “$line”: $reason';
  static const publish = 'Put it out';
  static const takeDown = 'Take it down';
  static const keepUp = 'Keep it up';
  static const reasonHint = 'Why, in a line (they read it)';

  static String refusal(String? w) => switch (w) {
    null => '',
    'not_a_verified_doctor' => 'Only verified doctors post shorts.',
    'looks_like_patient' => 'This looks like a patient’s details. Take them out of your captions.',
    'field_invalid' => 'Something here doesn’t fit: a topic, a title of 3 to 80 letters, 5 to 90 seconds.',
    'already_posted' => 'This one is posted already.',
    'already_reported' => reportOnce,
    'reason_needed' => 'Say why in a line.',
    'not_your_own' => 'Someone else on the team decides your own short.',
    'not_a_reviewer' => 'Only the ApneDoctors team opens this.',
    'slow_down' => 'That’s a lot for one day. Try again tomorrow.',
    'not_found' => gone,
    'too_big' => 'This take is too big to send. Record a shorter one.',
    'offline' => 'Can’t reach ApneDoctors. Check your internet and try again.',
    _ => 'That didn’t go through. Try again in a moment.',
  };
}

abstract class ShortsService {
  Future<MAnswer<List<Short>>> today();
  Future<MAnswer<List<Short>>> doctorShorts(String doctorId);
  Future<MAnswer<Short>> one(String id);
  Future<String?> follow(String doctorId, {required bool on});
  Future<MAnswer<List<ShortDoctor>>> following();
  Future<String?> report(String id, String why, {String? words});
  Future<MAnswer<List<ShortReport>>> myReports();

  /// Uploads the recording into her folder, then posts it; a refused post removes the upload.
  Future<MAnswer<Short>> post(ShortDraft d);
  Future<MAnswer<List<Short>>> mine();

  /// Deletes the short, then its file.
  Future<String?> delete(String id);

  /// A link to play the file for an hour; null when it can't be read.
  Future<Uri?> videoUrl(String path);
  Future<MAnswer<TrustShorts>> trust();
  Future<String?> decide(String id, {required bool out, String? reason});
}

typedef ShortsRpc = Future<Object?> Function(String fn, Map<String, Object?>? params);

/// The Storage side: put a file, a link to read one, take one away.
abstract class ShortsFiles {
  String get me;
  Future<void> upload(String path, String file);
  Future<Uri> link(String path);
  Future<void> remove(String path);
}

class SupabaseShortsFiles implements ShortsFiles {
  SupabaseShortsFiles(this._client);

  final SupabaseClient _client;

  @override
  String get me => _client.auth.currentUser?.id ?? '';

  @override
  Future<void> upload(String path, String file) => _client.storage
      .from('shorts')
      .upload(path, File(file), fileOptions: FileOptions(contentType: _mime(file), upsert: false));

  @override
  Future<Uri> link(String path) async => Uri.parse(await _client.storage.from('shorts').createSignedUrl(path, 3600));

  @override
  Future<void> remove(String path) => _client.storage.from('shorts').remove([path]);

  static String _mime(String file) => file.toLowerCase().endsWith('.mov') ? 'video/quicktime' : 'video/mp4';
}

class SupabaseShortsService implements ShortsService {
  SupabaseShortsService(SupabaseClient client)
    : _rpc = ((fn, params) => client.rpc(fn, params: params)),
      _files = SupabaseShortsFiles(client);
  SupabaseShortsService.withRpc(this._rpc, this._files);

  final ShortsRpc _rpc;
  final ShortsFiles _files;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final v = read(await _rpc(fn, params).timeout(const Duration(seconds: 12)));
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('offline');
    }
  }

  Future<String?> _write(String fn, Map<String, Object?> params) async => (await _call(fn, params, (_) => true)).word;

  @override
  Future<MAnswer<List<Short>>> today() => _call('discover_today', null, Short.list);

  @override
  Future<MAnswer<List<Short>>> doctorShorts(String doctorId) =>
      _call('doctor_shorts', {'p_doctor': doctorId}, Short.list);

  @override
  Future<MAnswer<Short>> one(String id) => _call('short_one', {'p_id': id}, Short.from);

  @override
  Future<String?> follow(String doctorId, {required bool on}) =>
      _write('short_follow', {'p_doctor': doctorId, 'p_on': on});

  @override
  Future<MAnswer<List<ShortDoctor>>> following() => _call('my_following', null, ShortDoctor.list);

  @override
  Future<String?> report(String id, String why, {String? words}) =>
      _write('short_report', {'p_id': id, 'p_why': why, 'p_words': words});

  @override
  Future<MAnswer<List<ShortReport>>> myReports() => _call('my_short_reports', null, ShortReport.list);

  @override
  Future<MAnswer<Short>> post(ShortDraft d) async {
    final ext = d.file.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
    final path = '${_files.me}/${DateTime.now().toUtc().microsecondsSinceEpoch}.$ext';
    try {
      if (await File(d.file).length() > shortMaxBytes) return const MAnswer.no('too_big');
      await _files.upload(path, d.file).timeout(const Duration(minutes: 3));
    } on StorageException catch (e) {
      return MAnswer.no(e.statusCode == '413' ? 'too_big' : 'failed');
    } catch (_) {
      return const MAnswer.no('offline');
    }
    final r = await _call('short_post', {
      'p_topic': d.topic,
      'p_title': d.title.trim(),
      'p_captions': d.captions,
      'p_video_path': path,
      'p_duration_s': d.seconds,
      'p_kept_line': d.keptLine,
      'p_keep_reason': d.keepReason,
    }, Short.from);
    if (!r.ok) {
      try {
        await _files.remove(path);
      } catch (_) {}
    }
    return r;
  }

  @override
  Future<MAnswer<List<Short>>> mine() => _call('my_shorts', null, Short.list);

  @override
  Future<String?> delete(String id) async {
    final r = await _call('short_delete', {'p_id': id}, (v) => v is String ? v : null);
    if (!r.ok) return r.word;
    try {
      await _files.remove(r.value!);
    } catch (_) {
      // the short is gone from everywhere; the file is removed with her folder at the latest
    }
    return null;
  }

  @override
  Future<Uri?> videoUrl(String path) async {
    try {
      return await _files.link(path).timeout(const Duration(seconds: 12));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<MAnswer<TrustShorts>> trust() => _call('trust_shorts', null, TrustShorts.from);

  @override
  Future<String?> decide(String id, {required bool out, String? reason}) =>
      _write('trust_short_decide', {'p_id': id, 'p_out': out, 'p_reason': reason});
}

/// The real app's shorts on the live server; tests and journeys replace it with `MemoryShortsService`.
final shortsServiceProvider = Provider<ShortsService>((ref) => SupabaseShortsService(ref.watch(supabaseProvider)));
