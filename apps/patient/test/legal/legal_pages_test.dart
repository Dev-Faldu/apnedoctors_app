// The web pages Google Play asks for (LEGAL-01, LEGAL-02) are the app's own words: site/ (the pages apnedoctors.in serves) must
// be exactly what WebPages writes. After the notice changes: flutter test --dart-define=UPDATE_LEGAL=true test/legal
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/consent/consent.dart';
import 'package:apnedoctors/features/consent/terms.dart';
import 'package:apnedoctors/features/consent/web_pages.dart';

const _update = bool.fromEnvironment('UPDATE_LEGAL');

void _same(String name, String html) {
  final file = File('../../site/$name');
  if (_update) file.writeAsStringSync(html);
  expect(file.readAsStringSync(), html, reason: 'site/$name differs from the app: run with UPDATE_LEGAL=true');
}

void main() {
  test('LEGAL-01 the privacy policy on the web is the notice people agree to, every section', () {
    final html = WebPages.privacy();
    for (final s in Notice.sections) {
      expect(html, contains(s.heading));
    }
    expect(html, contains(Notice.version));
    expect(html, contains('dev.faldu@apnedoctors.in'));
    expect(html, isNot(contains('<script')));
    _same('privacy.html', html);
  });

  test('LEGAL-02 the deletion page says how, in the app and without it, and what is erased and kept', () {
    final html = WebPages.deleteAccount();
    expect(html, contains('Export and delete'));
    expect(html, contains('type DELETE'));
    expect(html, contains('30 days later'));
    expect(html, contains('mailto:dev.faldu@apnedoctors.in'));
    _same('delete-account.html', html);
  });

  test(
    'LEGAL-03 the front page of the site links both pages, says help in a crisis, and claims nothing the app does not',
    () {
      final html = WebPages.home();
      expect(html, contains('href="privacy.html"'));
      expect(html, contains('href="delete-account.html"'));
      expect(html, contains('14416'));
      expect(html, contains('112'));
      expect(html, contains('never diagnoses'));
      expect(html, isNot(contains('<script')));
      _same('index.html', html);
    },
  );

  test('LEGAL-05 no page has a blank left: who runs it, where, and who to write to are filled in', () {
    for (final html in [WebPages.home(), WebPages.privacy(), WebPages.deleteAccount(), WebPages.terms()]) {
      expect(html, isNot(contains('<mark>')));
      expect(html, isNot(matches(RegExp(r'\[[A-Z ,]+\]'))));
      expect(html, contains('Dev Faldu'));
    }
  });

  test(
    'LEGAL-07 the Terms of use on the web are the same as in the app, with what nobody may post (IT Rules 3(1)(b))',
    () {
      final html = WebPages.terms();
      for (final s in Terms.sections) {
        expect(html, contains(s.heading));
      }
      expect(html, contains(Terms.version));
      expect(html, contains('pretends to be someone else'));
      expect(html, contains('Not for emergencies'));
      expect(WebPages.home(), contains('href="terms.html"'));
      _same('terms.html', html);
    },
  );
}
