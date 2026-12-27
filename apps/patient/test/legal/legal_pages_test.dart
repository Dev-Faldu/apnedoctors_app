// The web pages Google Play asks for (LEGAL-01, LEGAL-02) are the app's own words: docs/legal/ must be exactly what
// WebPages writes. After the notice changes: flutter test --dart-define=UPDATE_LEGAL=true test/legal
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/web_pages.dart';

const _update = bool.fromEnvironment('UPDATE_LEGAL');

void _same(String name, String html) {
  final file = File('../../docs/legal/$name');
  if (_update) file.writeAsStringSync(html);
  expect(file.readAsStringSync(), html, reason: 'docs/legal/$name differs from the app: run with UPDATE_LEGAL=true');
}

void main() {
  test('LEGAL-01 the privacy policy on the web is the notice people agree to, every section, blanks marked', () {
    final html = WebPages.privacy();
    for (final s in Notice.sections) {
      expect(html, contains(s.heading));
    }
    expect(html, contains(Notice.version));
    expect(html, contains('<mark>[EMAIL]</mark>'));
    expect(html, isNot(contains('<script')));
    _same('privacy.html', html);
  });

  test('LEGAL-02 the deletion page says how, in the app and without it, and what is erased and kept', () {
    final html = WebPages.deleteAccount();
    expect(html, contains('Export and delete'));
    expect(html, contains('type DELETE'));
    expect(html, contains('30 days later'));
    expect(html, contains('<mark>[EMAIL]</mark>'));
    _same('delete-account.html', html);
  });
}
