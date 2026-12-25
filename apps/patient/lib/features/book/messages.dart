// MSG: messages with your doctor (plan/deep/04-visit-day-and-care.md MSG; 20261225180000_patient_messages), both
// sides, as the server sends them. Only with a doctor who has seen that person and takes messages; the doctor types
// every reply; nothing here writes for them. PM-01 … PM-09 on the server, MSGF on the phone.

/// A doctor who has seen this person: whether they take messages, how quickly they usually reply, the last message.
class MsgDoctor {
  const MsgDoctor({
    required this.id,
    required this.name,
    required this.takes,
    required this.replyHours,
    this.seen,
    this.last,
    this.unread = 0,
  });

  final String id;
  final String name;
  final bool takes;
  final int replyHours;
  final DateTime? seen;
  final Msg? last;
  final int unread;
}

/// One message, as typed. [fromDoctor] says whose; [seenAt] is when the other side read it.
class Msg {
  const Msg({this.id = '', required this.fromDoctor, required this.text, required this.at, this.seenAt});

  final String id;
  final bool fromDoctor;
  final String text;
  final DateTime at;
  final DateTime? seenAt;
}

/// One conversation as the patient reads it.
class MsgThread {
  const MsgThread({required this.doctor, required this.messages});
  final MsgDoctor doctor;
  final List<Msg> messages;
}

/// A conversation in the doctor's list: the person by their visit name only, waiting since their first unanswered
/// message.
class DoctorMsgRow {
  const DoctorMsgRow({required this.id, required this.name, this.last, this.unread = 0, this.waitingSince});

  final String id;
  final String name;
  final Msg? last;
  final int unread;
  final DateTime? waitingSince;
}

class DoctorMsgs {
  const DoctorMsgs({required this.takes, required this.replyHours, required this.threads});
  final bool takes;
  final int replyHours;
  final List<DoctorMsgRow> threads;
}

/// One conversation as its doctor reads it.
class DoctorMsgThread {
  const DoctorMsgThread({required this.id, required this.name, this.seen, required this.messages});
  final String id;
  final String name;
  final DateTime? seen;
  final List<Msg> messages;
}

DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v) : null;

Msg? _msg(Object? raw) {
  if (raw is! Map) return null;
  final at = _at(raw['at']);
  if (at == null) return null;
  return Msg(
    id: '${raw['id'] ?? ''}',
    fromDoctor: raw['from_doctor'] == true,
    text: '${raw['text'] ?? ''}',
    at: at,
    seenAt: _at(raw['seen_at']),
  );
}

List<Msg> _msgs(Object? raw) => [
  if (raw is List)
    for (final m in raw) ?_msg(m),
];

int _int(Object? v, int or) => v is num ? v.toInt() : or;

MsgDoctor? _doctor(Object? raw) {
  if (raw is! Map || raw['id'] == null) return null;
  return MsgDoctor(
    id: '${raw['id']}',
    name: '${raw['name'] ?? ''}',
    takes: raw['takes'] == true,
    replyHours: _int(raw['reply_hours'], 48),
    seen: _at(raw['seen']),
    last: _msg(raw['last']),
    unread: _int(raw['unread'], 0),
  );
}

/// `msg_doctors`: seen most recently first.
List<MsgDoctor> msgDoctorsFrom(Object? raw) => [
  if (raw is List)
    for (final d in raw) ?_doctor(d),
];

/// `msg_thread`.
MsgThread? msgThreadFrom(Object? raw) {
  if (raw is! Map) return null;
  final d = _doctor(raw['doctor']);
  if (d == null) return null;
  return MsgThread(doctor: d, messages: _msgs(raw['messages']));
}

/// `doctor_threads`: waiting longest first, then newest.
DoctorMsgs doctorMsgsFrom(Object? raw) {
  final m = raw is Map ? raw : const {};
  return DoctorMsgs(
    takes: m['takes'] == true,
    replyHours: _int(m['reply_hours'], 48),
    threads: [
      if (m['threads'] is List)
        for (final t in m['threads'] as List)
          if (t is Map && t['id'] != null)
            DoctorMsgRow(
              id: '${t['id']}',
              name: '${t['name'] ?? ''}',
              last: _msg(t['last']),
              unread: _int(t['unread'], 0),
              waitingSince: _at(t['waiting_since']),
            ),
    ],
  );
}

/// `doctor_thread`.
DoctorMsgThread? doctorMsgThreadFrom(Object? raw) {
  if (raw is! Map || raw['id'] == null) return null;
  return DoctorMsgThread(
    id: '${raw['id']}',
    name: '${raw['name'] ?? ''}',
    seen: _at(raw['seen']),
    messages: _msgs(raw['messages']),
  );
}

/// MSG-01: the patient's last message has gone unanswered past the doctor's own usual reply time.
bool noReplyInTime(MsgThread t, DateTime now) {
  if (t.messages.isEmpty) return false;
  final last = t.messages.last;
  if (last.fromDoctor) return false;
  final firstWaiting = t.messages.reversed.takeWhile((m) => !m.fromDoctor).last;
  return now.difference(firstWaiting.at) > Duration(hours: t.doctor.replyHours);
}

/// The three optional prompts (MSG: help to write a clear message), joined into the words that are sent, in the order
/// the doctor reads them. Empty prompts are left out; anything typed below them comes last.
String writeClearly({String happening = '', String since = '', String tried = '', String more = ''}) => [
  if (happening.trim().isNotEmpty) '${MsgCopy.happening}: ${happening.trim()}',
  if (since.trim().isNotEmpty) '${MsgCopy.since}: ${since.trim()}',
  if (tried.trim().isNotEmpty) '${MsgCopy.tried}: ${tried.trim()}',
  if (more.trim().isNotEmpty) more.trim(),
].join('\n');

abstract final class MsgCopy {
  static const title = 'Messages with your doctors';
  static const line =
      'Only with a doctor who has seen you. They reply when they can; for anything urgent, call 112 or 108.';
  static const reading = 'Reading your messages';
  static const cantReach = 'Can’t reach ApneDoctors right now. Try again in a moment.';
  static const tryAgain = 'Try again';
  static const lastRead = 'Showing what was read last';
  static const noDoctors = 'Messages open with a doctor once they’ve seen you.';
  static const findDoctor = 'Find a doctor';
  static const you = 'You';
  static String takes(int hours) => 'Usually replies within ${hours == 24 ? 'a day' : '$hours hours'}';
  static const notTaking = 'Not taking messages right now';
  static const notTakingLine = 'Book a visit to see them, or call 112 or 108 for anything urgent.';
  static const noneYet = 'No messages yet. Say what’s happening, since when, and what you’ve tried.';
  static String unread(int n) => n == 1 ? '1 new' : '$n new';
  static String writeTo(String doctor) => 'Write to $doctor';
  static const send = 'Send';
  static const helpWrite = 'Help me write it';
  static const happening = 'What’s happening';
  static const since = 'Since when';
  static const tried = 'What I’ve tried';
  static const happeningHint = 'What’s happening, in your words';
  static const sinceHint = 'Since when';
  static const triedHint = 'What you’ve tried';
  static const crisisFirst = 'Please call now. Your doctor reads messages when they can, not straight away.';
  static String sendAnyway(String doctor) => 'Send it to $doctor too';
  static String noReply(String doctor, int hours) =>
      '$doctor hasn’t replied in their usual ${hours == 24 ? 'day' : '$hours hours'}. A visit is quicker.';
  static const bookVisit = 'Book a visit';
  static const seen = 'Seen';
  static String refused(String word) => switch (word) {
    'not_your_doctor' => 'Messages open with a doctor once they’ve seen you.',
    'not_taking' => 'They aren’t taking messages right now. Book a visit, or call 112 or 108 for anything urgent.',
    'parent_needed' => 'A parent’s yes comes first for messages with doctors.',
    'consent_needed' => 'Agree to your rules first, then you can message your doctor.',
    'field_invalid' => 'Write something first (1,000 letters at most).',
    'too_many' => 'That’s ten messages today. Your doctor will read them; for anything urgent, call 112 or 108.',
    'not_found' => 'That conversation isn’t there any more.',
    _ => 'Can’t send that right now. Try again in a moment.',
  };

  // the doctor's side
  static const inboxTitle = 'Patients’ messages';
  static const inboxNone = 'No messages from patients yet.';
  static const inboxOff = 'You aren’t taking messages. Patients you’ve seen can’t write to you until you turn it on.';
  static const takeMessages = 'Take messages from patients you’ve seen';
  static const replyIn = 'You usually reply within';
  static String hours(int h) => h == 24 ? 'a day' : '$h hours';
  static String waiting(String since) => 'Waiting since $since';
  static const replyHint = 'Your reply, in your words';
  static const reply = 'Reply';
  static const replyRule = 'Only you write replies. Nothing is drafted or sent for you.';
  static String seenLast(String day) => 'Seen $day';
}
