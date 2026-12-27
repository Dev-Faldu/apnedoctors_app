// GI-65: phones stay in portrait, on both platforms (main.dart asks Flutter; the iPhone's Info.plist allows only
// portrait). Day, night or auto is PF5's (PF-L tests).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GI-65 portrait only, on Android and iPhone', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, contains('setPreferredOrientations([DeviceOrientation.portraitUp])'));
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final phone = RegExp(
      r'<key>UISupportedInterfaceOrientations</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist)!.group(1)!;
    expect(phone.trim(), '<string>UIInterfaceOrientationPortrait</string>');
  });
}
