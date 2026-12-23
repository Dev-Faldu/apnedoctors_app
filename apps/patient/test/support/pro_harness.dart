// Opens a Pro screen the way the atlas does (Porcelain by day or night, Pro's role) inside a tiny router: `/s/<id>`
// shows "opened <id>", so a test sees exactly where a button goes.
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:apnedoctors/core/backend/online.dart';
import 'package:apnedoctors/core/porcelain/porcelain.dart';
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/screens/pro/pro_kit.dart';

import 'harness.dart';

Widget proPage(Widget child, {bool reduced = true, double text = 1, bool night = false, List overrides = const []}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => PorcelainScope(
          mode: night ? PorcelainMode.night : PorcelainMode.day,
          child: ProScope(child: child),
        ),
      ),
      GoRoute(path: '/s/:id', builder: (context, state) => Text('opened ${state.pathParameters['id']}')),
    ],
  );
  return phone(
    Router.withConfig(config: router),
    reducedMotion: reduced,
    textScale: text,
    overrides: [
      onlineProvider.overrideWith((ref) => Stream.value(true)),
      launchStoreProvider.overrideWithValue(MemoryLaunchStore()),
      ...overrides,
    ],
  );
}
