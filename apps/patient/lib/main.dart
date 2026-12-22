import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/backend/backend.dart';
import 'core/porcelain/scaffolds.dart' show statusBarFor;
import 'features/account/account.dart';
import 'features/launch/launch_store.dart';
import 'features/mind/mind.dart' show SecureJournalStore, journalStoreProvider;
import 'features/reminders/reminders.dart' show onReminderTap;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicences();

  // White all the way to the edges, under the island, notch or camera and the gesture bar, with dark icons like the
  // native splash; each Porcelain page then sets the icons for its own ground (light ones at night).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(statusBarFor(const Color(0xFFFFFFFF)));
  // Phones stay portrait; tablets may rotate (EC-LAUNCH-16).
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  if (view.physicalSize.shortestSide / view.devicePixelRatio < 600) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  await connectBackend();
  final store = PrefsLaunchStore(await SharedPreferences.getInstance());
  final kind = store.openedBefore ? LaunchKind.returning : LaunchKind.firstOpen;
  // the account this phone remembers for Welcome back (GI-02), from the Keychain / Keystore (GI-118)
  final memory = SecureAccountMemory();
  final remembered = await memory.read();

  // RE-07: a tapped reminder opens where it points (medicines, your care)
  onReminderTap = (route) => router.push(route);

  runApp(
    ProviderScope(
      overrides: [
        launchStoreProvider.overrideWithValue(store),
        launchKindProvider.overrideWithValue(kind),
        accountMemoryProvider.overrideWithValue(memory),
        journalStoreProvider.overrideWithValue(SecureJournalStore()),
        rememberedAtLaunchProvider.overrideWithValue(remembered),
      ],
      child: const ApneDoctorsApp(),
    ),
  );
}

void _registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final f in const [
      ('Anek Latin', 'assets/fonts/OFL-AnekLatin.txt'),
      ('Kaushan Script', 'assets/fonts/OFL-KaushanScript.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([f.$1], await rootBundle.loadString(f.$2));
    }
  });
}
