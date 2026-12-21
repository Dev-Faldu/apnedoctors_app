import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/app/live_host.dart' show porcelainHomeProvider;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/parent/parent_answer_screen.dart';
import 'package:apnedoctors/features/parent/parent_screen.dart';
import 'package:apnedoctors/shared/indian_phone.dart';

import 'harness.dart';

/// Stands in for the server's side of a parent's yes. [statuses] are answered in turn (the last one repeats).
class FakeParentService implements ParentService {
  FakeParentService({
    this.askResult = const Asked(),
    List<ParentStatus>? statuses,
    this.requests = const [],
    this.answerResult,
  }) : statuses = statuses ?? [const ParentStatus(state: ParentState.needed)];

  AskResult askResult;
  List<ParentStatus> statuses;
  List<ParentRequest> requests;
  AnswerResult? answerResult;
  final asked = <String>[];
  final answers = <(String, bool)>[];
  int statusCalls = 0;

  @override
  Future<AskResult> ask(PhoneOk parent) async {
    asked.add(parent.e164);
    return askResult;
  }

  @override
  Future<ParentStatus?> status() async {
    final s = statuses[statusCalls < statuses.length ? statusCalls : statuses.length - 1];
    statusCalls++;
    return s;
  }

  @override
  Future<List<ParentRequest>?> pending() async => requests;

  @override
  Future<AnswerResult> answer(String requestId, {required bool approve}) async {
    answers.add((requestId, approve));
    return answerResult ?? Answered(approved: approve);
  }
}

final parentPhone = parseIndianPhone('98765 43210') as PhoneOk;

/// Opens a parent's yes (the teen's side) on its own.
Future<({MemoryLaunchStore store, FakeParentService service, List<Uri> opened, List<String> done})> pumpParent(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeParentService? service,
  bool reduced = true,
  double textScale = 1,
  bool resume = false,
  bool opens = true,
  Key? key,
}) async {
  setPhone(tester, size);
  final store = MemoryLaunchStore();
  final s = service ?? FakeParentService();
  final opened = <Uri>[];
  final done = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        ParentScreen(
          arrival: ParentArrival(firstName: 'Aarav', age: 15, resume: resume),
          onDone: () => done.add('consent'),
        ),
        overrides: [
          parentServiceProvider.overrideWithValue(s),
          launchStoreProvider.overrideWithValue(store),
          porcelainHomeProvider.overrideWithValue(false),
          openerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return opens;
          }),
        ],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  return (store: store, service: s, opened: opened, done: done);
}

/// Opens a parent's answer (the parent's side) on its own.
Future<({FakeParentService service, List<String> done})> pumpAnswer(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  FakeParentService? service,
  List<ParentRequest> requests = const [ParentRequest(id: 'r1', firstName: 'Aarav', age: 15)],
  bool reduced = true,
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final s = service ?? FakeParentService();
  final done = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        ParentAnswerScreen(requests: requests, onFinished: () => done.add('about')),
        overrides: [parentServiceProvider.overrideWithValue(s)],
        reducedMotion: reduced,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  return (service: s, done: done);
}

Future<void> settle(WidgetTester tester, [Duration d = const Duration(milliseconds: 800)]) async {
  await tester.pump();
  await tester.pump(d);
}
