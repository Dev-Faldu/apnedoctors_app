// What Today keeps on this phone (plan/deep/02-home-and-ask.md TODAY-02): the last answer of each read it needs, exactly
// as the server sent it and with when it came, so a phone opened without a connection shows the last read, marked with
// its time, instead of nothing. Read only when the account can't be reached; cleared on sign out (`clearPhone`).
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/launch/launch_store.dart';

class KeptReads {
  KeptReads(this._store, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final LaunchStore _store;
  final DateTime Function() _now;

  Map<String, Object?> _all() {
    try {
      final j = jsonDecode(_store.keptReads ?? '{}');
      return j is Map ? j.cast<String, Object?>() : {};
    } catch (_) {
      return {};
    }
  }

  /// Keeps [raw] (a server function's answer, already JSON) under [key], with now.
  Future<void> put(String key, Object? raw) async {
    final all = _all()..[key] = {'at': _now().toUtc().toIso8601String(), 'raw': raw};
    try {
      await _store.setKeptReads(jsonEncode(all));
    } catch (_) {
      // a phone that can't keep it simply has nothing kept; the read itself already worked
    }
  }

  /// The answer kept under [key] and when it came, or null.
  ({Object? raw, DateTime at})? get(String key) {
    final e = _all()[key];
    if (e is! Map) return null;
    final at = DateTime.tryParse('${e['at']}');
    return at == null ? null : (raw: e['raw'], at: at);
  }
}

/// The phone's kept reads; null when no store can be read (some tests).
final keptReadsProvider = Provider<KeptReads?>((ref) {
  try {
    return KeptReads(ref.read(launchStoreProvider));
  } catch (_) {
    return null;
  }
});
