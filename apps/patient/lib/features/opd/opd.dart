// An OPD token from a hospital's desk on the patient's own phone (G19 "I have a token already"; deep 15 OS3, OS4), on
// `20261225140000_hospital_opd` (HOP-07, HOP-10). The desk writes a six-letter code on the slip; the patient types it,
// sees which hospital, doctor and number before anything links, and then follows their place live. A move to a shorter
// queue of the same department is asked here, and happens only with their yes and the other doctor's; saying no keeps
// their place and they're not asked again.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../pro/machines.dart' show MAnswer;

export '../pro/machines.dart' show MAnswer;

/// A move the hospital asked about: to whom, the room, and the minutes now and then (the hospital's own count).
class OpdMove {
  const OpdMove({
    required this.id,
    required this.state,
    required this.to,
    this.room,
    required this.minutesNow,
    required this.minutesThen,
  });

  factory OpdMove.from(Map<String, dynamic> j) => OpdMove(
    id: '${j['id']}',
    state: '${j['state']}',
    to: '${j['to']}',
    room: j['room'] as String?,
    minutesNow: _int(j['minutes_now']),
    minutesThen: _int(j['minutes_then']),
  );

  final String id;

  /// asked (waiting for their yes) or patient_yes (waiting for the other doctor).
  final String state;
  final String to;
  final String? room;
  final int minutesNow;
  final int minutesThen;
  bool get asked => state == 'asked';
}

/// One bead of the doctor's day: a token number and where it stands (never a name).
typedef OpdBead = ({int token, String state});

class OpdToken {
  const OpdToken({
    required this.id,
    required this.token,
    required this.status,
    required this.name,
    required this.hospital,
    this.city,
    required this.doctor,
    this.department,
    this.room,
    this.nowSeeing,
    this.ahead,
    this.waitMinutes,
    this.movedFrom,
    required this.asOf,
    this.beads = const [],
    this.move,
  });

  factory OpdToken.from(Map<String, dynamic> j) => OpdToken(
    id: '${j['id']}',
    token: _int(j['token']),
    status: '${j['status']}',
    name: '${j['name']}',
    hospital: '${j['hospital']}',
    city: j['city'] as String?,
    doctor: '${j['doctor']}',
    department: j['department'] as String?,
    room: j['room'] as String?,
    nowSeeing: (j['now_seeing'] as num?)?.toInt(),
    ahead: (j['ahead'] as num?)?.toInt(),
    waitMinutes: (j['wait_minutes'] as num?)?.toInt(),
    movedFrom: (j['moved_from'] as num?)?.toInt(),
    asOf: DateTime.tryParse('${j['as_of']}')?.toLocal() ?? DateTime.now(),
    beads: [
      for (final b in (j['beads'] as List? ?? const [])) (token: _int((b as Map)['token']), state: '${b['state']}'),
    ],
    move: j['move'] is Map ? OpdMove.from((j['move'] as Map).cast()) : null,
  );

  final String id;
  final int token;

  /// waiting, called, in_room, seen, missed or cancelled.
  final String status;

  /// As the desk typed it.
  final String name;
  final String hospital;
  final String? city;
  final String doctor;
  final String? department;
  final String? room;
  final int? nowSeeing;
  final int? ahead;
  final int? waitMinutes;

  /// The number it had before a move.
  final int? movedFrom;
  final DateTime asOf;
  final List<OpdBead> beads;
  final OpdMove? move;
  bool get open => status == 'waiting' || status == 'called' || status == 'in_room';
}

/// Who asks, before any yes: never the name on the token.
typedef OpdPreview = ({
  String hospital,
  String? city,
  String doctor,
  String? room,
  int token,
  String status,
  bool yours,
});

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// A slip's code typed any way: case, spaces and dashes.
String opdCodeOf(String typed) => typed.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');

abstract class OpdService {
  Future<MAnswer<OpdPreview>> preview(String code);
  Future<MAnswer<String>> join(String code);
  Future<MAnswer<List<OpdToken>>> mine();
  Future<MAnswer<bool>> answer(String move, {required bool yes});
  Future<MAnswer<bool>> leave(String token);
}

class SupabaseOpdService implements OpdService {
  SupabaseOpdService(SupabaseClient this.client) : rpc = null;

  /// Every call through [rpc] instead of a client (tests check each against the deployed functions).
  SupabaseOpdService.withRpc(Future<Object?> Function(String fn, Map<String, Object?>? params) this.rpc)
    : client = null;

  final SupabaseClient? client;
  final Future<Object?> Function(String fn, Map<String, Object?>? params)? rpc;

  Future<MAnswer<T>> _call<T>(String fn, Map<String, Object?>? params, T? Function(Object? raw) read) async {
    try {
      final raw = await (rpc?.call(fn, params) ?? client!.rpc<dynamic>(fn, params: params)).timeout(
        const Duration(seconds: 12),
      );
      final v = read(raw);
      return v == null ? const MAnswer.no('failed') : MAnswer.ok(v);
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return const MAnswer.no('off');
      return MAnswer.no(e.message);
    } catch (_) {
      return const MAnswer.no('failed');
    }
  }

  @override
  Future<MAnswer<OpdPreview>> preview(String code) => _call('opd_preview', {'p_code': code}, (r) {
    if (r is! Map) return null;
    return (
      hospital: '${r['hospital']}',
      city: r['city'] as String?,
      doctor: '${r['doctor']}',
      room: r['room'] as String?,
      token: _int(r['token']),
      status: '${r['status']}',
      yours: r['yours'] == true,
    );
  });

  @override
  Future<MAnswer<String>> join(String code) => _call('opd_join', {'p_code': code}, (r) => r == null ? null : '$r');

  @override
  Future<MAnswer<List<OpdToken>>> mine() =>
      _call('my_opd_tokens', null, (r) => [for (final m in (r as List? ?? const [])) OpdToken.from((m as Map).cast())]);

  @override
  Future<MAnswer<bool>> answer(String move, {required bool yes}) =>
      _call('opd_move_answer', {'p_move': move, 'p_yes': yes}, (_) => true);

  @override
  Future<MAnswer<bool>> leave(String token) => _call('opd_leave', {'p_token': token}, (_) => true);
}

final opdServiceProvider = Provider<OpdService>((ref) => SupabaseOpdService(ref.watch(supabaseProvider)));

/// The server's rules in memory, for the atlas and the screen tests: one slip's code at Sahyog Hospital (Pooja Patel,
/// token 20 with Dr Karan Shah), and, once followed, the hospital asking whether Dr Anjali Mehta may see her sooner.
class MemoryOpdService implements OpdService {
  MemoryOpdService({this.code = 'K7M2QP', this.usedElsewhere = false, this.asked = true});

  /// Already followed on this phone.
  factory MemoryOpdService.sample({bool asked = true}) {
    final s = MemoryOpdService(asked: asked);
    s.tokens.add(sampleOpdToken(asked: asked));
    return s;
  }

  final String code;

  /// Another account already follows this slip.
  final bool usedElsewhere;
  final bool asked;
  final List<OpdToken> tokens = [];
  final List<String> calls = [];

  @override
  Future<MAnswer<OpdPreview>> preview(String typed) async {
    calls.add('preview');
    if (opdCodeOf(typed) != code) return const MAnswer.no('code_wrong');
    if (usedElsewhere) return const MAnswer.no('code_used');
    return MAnswer.ok((
      hospital: 'Sahyog Hospital',
      city: 'Ahmedabad',
      doctor: 'Dr Karan Shah',
      room: 'Room 5',
      token: 20,
      status: 'waiting',
      yours: tokens.isNotEmpty,
    ));
  }

  @override
  Future<MAnswer<String>> join(String typed) async {
    calls.add('join');
    final p = await preview(typed);
    if (!p.ok) return MAnswer.no(p.word!);
    if (tokens.isEmpty) tokens.add(sampleOpdToken(asked: asked));
    return MAnswer.ok(tokens.first.id);
  }

  @override
  Future<MAnswer<List<OpdToken>>> mine() async {
    calls.add('mine');
    return MAnswer.ok([...tokens]);
  }

  @override
  Future<MAnswer<bool>> answer(String move, {required bool yes}) async {
    calls.add('answer:$yes');
    final i = tokens.indexWhere((t) => t.move?.id == move);
    if (i < 0) return const MAnswer.no('not_found');
    final t = tokens[i];
    if (!t.move!.asked) return const MAnswer.no('already_answered');
    tokens[i] = _with(t, yes ? _moveWith(t.move!, 'patient_yes') : null);
    return const MAnswer.ok(true);
  }

  @override
  Future<MAnswer<bool>> leave(String token) async {
    calls.add('leave');
    final before = tokens.length;
    tokens.removeWhere((t) => t.id == token);
    return before == tokens.length ? const MAnswer.no('not_found') : const MAnswer.ok(true);
  }

  static OpdMove _moveWith(OpdMove m, String state) =>
      OpdMove(id: m.id, state: state, to: m.to, room: m.room, minutesNow: m.minutesNow, minutesThen: m.minutesThen);

  static OpdToken _with(OpdToken t, OpdMove? move) => OpdToken(
    id: t.id,
    token: t.token,
    status: t.status,
    name: t.name,
    hospital: t.hospital,
    city: t.city,
    doctor: t.doctor,
    department: t.department,
    room: t.room,
    nowSeeing: t.nowSeeing,
    ahead: t.ahead,
    waitMinutes: t.waitMinutes,
    movedFrom: t.movedFrom,
    asOf: t.asOf,
    beads: t.beads,
    move: move,
  );
}

/// Pooja Patel's token 20 with Dr Karan Shah: 13 ahead, token 7 with the doctor.
OpdToken sampleOpdToken({bool asked = true}) => OpdToken(
  id: 'opd-1',
  token: 20,
  status: 'waiting',
  name: 'Pooja Patel',
  hospital: 'Sahyog Hospital',
  city: 'Ahmedabad',
  doctor: 'Dr Karan Shah',
  department: 'General medicine',
  room: 'Room 5',
  nowSeeing: 7,
  ahead: 13,
  waitMinutes: 104,
  asOf: DateTime(2026, 12, 25, 10, 30),
  beads: [
    for (var n = 1; n <= 20; n++)
      (
        token: n,
        state: n == 20
            ? 'you'
            : n == 7
            ? 'now'
            : n < 7
            ? 'seen'
            : 'waiting',
      ),
  ],
  move: asked
      ? const OpdMove(
          id: 'mv-1',
          state: 'asked',
          to: 'Dr Anjali Mehta',
          room: 'Room 4',
          minutesNow: 104,
          minutesThen: 24,
        )
      : null,
);
