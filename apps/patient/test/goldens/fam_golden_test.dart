// Fam (FM): every screen at 360x640 and 390x844, text at 100% and 200%. Reduced motion, so every frame is exact.
// Regenerate after an approved design change:
//   flutter test --update-goldens test/goldens/fam_golden_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/fam/fam.dart';
import 'package:apnedoctors/features/fam/fam_screens.dart';

import '../support/fam_driver.dart';
import '../support/fonts.dart';

const _sizes = [Size(360, 640), Size(390, 844)];
const _scales = [1.0, 2.0];

String _name(Size s, double scale) => '${s.width.toInt()}x${s.height.toInt()}_text${(scale * 100).toInt()}';

typedef _Setup = Future<void> Function(WidgetTester tester, Size size, double scale, GlobalKey key);

Widget _home(void Function(String) went) =>
    FamScreen(onAdd: () async {}, onJoin: () async {}, onMember: (_) {}, onWhoLooked: () {});

FakeFamService _full({bool okay = false}) => FakeFamService(
  sharesOkay: okay,
  lookOutFor: [
    FamLink(
      id: 'l1',
      name: 'Papa',
      relation: FamRelation.father,
      active: true,
      shares: {FamShare.okay, FamShare.visits, FamShare.medicines},
      okayAt: DateTime.utc(2026, 11, 29, 3, 10),
    ),
    const FamLink(id: 'l2', name: 'Ba', relation: FamRelation.grandmother, active: true, shares: {FamShare.okay}),
    const FamLink(id: 'l3', name: 'Riya', relation: FamRelation.sibling, active: false, code: 'ABCD2345'),
  ],
  lookOutForMe: [
    const FamWatcher(id: 'w1', name: 'Mummy', relation: FamRelation.mother, shares: {FamShare.visits}),
  ],
);

final Map<String, _Setup> _states = {
  'fam': (tester, size, scale, key) async {
    await pumpFam(tester, _home, fam: _full(), size: size, textScale: scale, key: key);
  },
  'fam_okay': (tester, size, scale, key) async {
    await pumpFam(tester, _home, fam: _full(okay: true), size: size, textScale: scale, key: key);
  },
  'fam_empty': (tester, size, scale, key) async {
    await pumpFam(tester, _home, size: size, textScale: scale, key: key);
  },
  'fam_shares_sheet': (tester, size, scale, key) async {
    await pumpFam(tester, _home, fam: _full(), size: size, textScale: scale, key: key);
    await famTap(tester, find.text('Mummy'));
  },
  'add': (tester, size, scale, key) async {
    await pumpFam(tester, (w) => const AddFamScreen(), size: size, textScale: scale, key: key);
  },
  'add_code': (tester, size, scale, key) async {
    await pumpFam(tester, (w) => const AddFamScreen(), size: size, textScale: scale, key: key);
    await tester.enterText(find.byType(EditableText), 'Papa');
    await famTap(tester, find.text(FamCopy.makeCode));
  },
  'join_code': (tester, size, scale, key) async {
    await pumpFam(tester, (w) => const JoinFamScreen(), size: size, textScale: scale, key: key);
    await tester.enterText(find.byType(EditableText), 'ABCD-2345');
    await tester.pump();
  },
  'join_choose': (tester, size, scale, key) async {
    await pumpFam(tester, (w) => const JoinFamScreen(), size: size, textScale: scale, key: key);
    await tester.enterText(find.byType(EditableText), 'ABCD-2345');
    await tester.pump();
    await famTap(tester, find.text(FamCopy.check));
    await famTap(tester, find.text(FamShare.visits.label));
  },
  'member': (tester, size, scale, key) async {
    await pumpFam(
      tester,
      (w) => const FamMemberScreen(
        link: FamLink(id: 'l1', name: 'Papa', relation: FamRelation.father, active: true),
      ),
      fam: FakeFamService(member_: papaShares()),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'who_looked': (tester, size, scale, key) async {
    await pumpFam(
      tester,
      (w) => const WhoLookedScreen(),
      fam: FakeFamService(
        looked: [
          Looked(who: 'Priya', what: FamShare.records, at: DateTime.utc(2026, 11, 29, 4, 10)),
          Looked(who: 'Priya', what: FamShare.okay, at: DateTime.utc(2026, 11, 29, 4, 10)),
          Looked(who: 'Mummy', what: FamShare.visits, at: DateTime.utc(2026, 11, 27, 12)),
        ],
      ),
      size: size,
      textScale: scale,
      key: key,
    );
  },
  'teen': (tester, size, scale, key) async {
    await pumpFam(tester, _home, fam: FakeFamService(teen: true), size: size, textScale: scale, key: key);
  },
};

void main() {
  setUpAll(loadAppFonts);

  for (final entry in _states.entries) {
    for (final size in _sizes) {
      for (final scale in _scales) {
        testWidgets('fam ${entry.key} ${_name(size, scale)}', (tester) async {
          final key = GlobalKey();
          await entry.value(tester, size, scale, key);
          await expectLater(find.byKey(key), matchesGoldenFile('fam/${entry.key}_${_name(size, scale)}.png'));
        });
      }
    }
  }
}
