import 'dart:async';

import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/you/you.dart';

/// Stands in for the account in You: answers [data] (null: can't reach it), [save] for every switch, and [doc] for the
/// export; remembers what was asked.
class FakeYouService implements YouService {
  FakeYouService({
    this.data = const YouData(notify: NotifyChoices()),
    this.save = YouSave.saved,
    this.doc = const {'about': 'test'},
    this.holdSave = false,
    YouDeletion? deletion,
  }) : deletion = deletion ?? DeletionSet(DateTime.utc(2026, 12, 29, 18));
  YouDeletion deletion;
  int deletions = 0;
  YouData? data;
  YouSave save;
  Map<String, Object?>? doc;
  bool holdSave;
  int loads = 0;
  final uses = <(String, bool)>[];
  final notifies = <(NotifyChoices, bool)>[];
  int exports = 0;
  Completer<YouSave>? pending;

  @override
  Future<YouData?> load() async {
    loads++;
    return data;
  }

  @override
  Future<YouSave> setUse(String purpose, bool on) {
    uses.add((purpose, on));
    if (holdSave) return (pending = Completer<YouSave>()).future;
    return Future.value(save);
  }

  @override
  Future<YouSave> saveNotify(NotifyChoices c, {required bool osAllowed}) async {
    notifies.add((c, osAllowed));
    return save;
  }

  @override
  Future<YouDeletion> requestDeletion() async {
    deletions++;
    return deletion;
  }

  @override
  Future<Map<String, Object?>?> export() async {
    exports++;
    return doc;
  }
}
