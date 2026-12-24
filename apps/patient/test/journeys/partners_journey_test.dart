// Journeys J-119 … J-123: the Partners app in the real app (deep 14), on its real routes. A pharmacy applies from
// "join as a partner." (PT1 → PT2, saved exactly as typed, on to the papers); an approved owner opens their business
// (P4 → Q1), changes a licence's date (Q2) and invites someone by phone, the code sent by them on WhatsApp (PT3); someone
// invited joins with the code as they typed it and lands on the lab's Today as a collector, with no licences in sight;
// the server unreachable is said in words, never a sample business; and every screen fits a small phone at 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'package:apnedoctors/features/launch/launch_state.dart' show ProStatus;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/partners/partners.dart';
import 'package:apnedoctors/core/porcelain/widgets.dart' show BackCircle;
import 'package:apnedoctors/features/pro/pro.dart';
import 'package:apnedoctors/screens/partners/partner_kit.dart' show PartnerWords;
import 'package:apnedoctors/screens/pro/pro1_getting_in.dart' show LiveProWords;

import '../support/returning_driver.dart';

Clock _tuesday() {
  final fake = clock;
  final start = fake.now();
  return Clock(() => bookNow.add(fake.now().difference(start)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_tuesday(), () => body(tester)));

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _back(WidgetTester tester) async {
  final back = find.byType(BackCircle);
  if (back.hitTestable().evaluate().isEmpty) {
    await tester.scrollUntilVisible(back, -300, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.tap(back.first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _type(WidgetTester tester, int i, String text) async {
  final f = find.byType(TextField).at(i);
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(f, text);
  await tester.pump();
}

ProApplication _pharmacy(ProStatus status) =>
    ProApplication(id: 'app-9', kind: ProKind.pharmacy, status: status, details: const {'store_name': 'Shree Medical'});

Future<AppFlow> _start(
  WidgetTester tester, {
  String? kind,
  String initial = '/',
  FakeProService? pro,
  PartnersService? partners,
  Size size = const Size(390, 844),
  double t = 1,
}) async {
  final f = await pumpFlow(
    tester,
    initial: initial,
    restore: initial == '/',
    signedIn: true,
    store: MemoryLaunchStore()
      ..openedBefore = true
      ..proKind = kind
      ..savedBasics = jsonEncode({'first': 'Rakesh', 'full': 'Rakesh Patel', 'gender': 'man', 'teen': false}),
    porcelainHome: true,
    size: size,
    textScale: t,
    pro: pro ?? FakeProService(),
    partners: partners,
  );
  await play(tester, 2);
  return f;
}

void main() {
  _journey('J-119 a pharmacy applies: what it runs, its licences as typed, then the papers', (tester) async {
    final pro = FakeProService();
    final f = await _start(tester, initial: '/partners/join', pro: pro);
    expect(where(f), '/s/PT1');
    // Continue before choosing says so in words
    await _tap(tester, find.text(PartnerWords.next));
    expect(find.text(PartnerWords.pickFirst), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('Pharmacy'));
    await _tap(tester, find.text(PartnerWords.next));
    await play(tester, 2);
    expect(where(f), '/s/PT2');
    expect(f.store.proKind, 'pharmacy', reason: 'the phone reopens as a pharmacy');
    await _type(tester, 0, 'Shree Medical');
    await _type(tester, 1, 'GJ-AHD-20B-1182');
    await _type(tester, 2, 'GJ-AHD-21B-1182');
    await _type(tester, 3, '24ABCDE1234');
    await _type(tester, 4, 'GPC 44102');
    await _tap(tester, find.text(PartnerWords.next));
    // the GSTIN is named, in words, and nothing is sent
    expect(find.text('A GSTIN is 15 characters, like 24ABCDE1234F1Z5.'), findsOneWidget);
    expect(pro.saves, isEmpty);
    await _type(tester, 3, '24ABCDE1234F1Z5');
    await _tap(tester, find.text(PartnerWords.next));
    await play(tester, 2);
    expect(pro.saves.single, {
      'store_name': 'Shree Medical',
      'drug_licence_20': 'GJ-AHD-20B-1182',
      'drug_licence_21': 'GJ-AHD-21B-1182',
      'gstin': '24ABCDE1234F1Z5',
      'pharmacist_registration': 'GPC 44102',
    });
    expect(where(f), '/s/P3c');
  });

  _journey('J-120 an approved owner: their business, a licence’s date, and someone invited by phone', (tester) async {
    final partners = MemoryPartnersService.sample();
    final f = await _start(
      tester,
      kind: 'pharmacy',
      pro: FakeProService(app: _pharmacy(ProStatus.approved)),
      partners: partners,
    );
    expect(where(f), '/s/P4');
    await _tap(tester, find.text(LiveProWords.partnerYesGo));
    await play(tester, 2);
    expect(where(f), '/s/Q1');
    expect(find.textContaining('Rakesh'), findsWidgets);
    expect(find.text('Shree Medical'), findsWidgets);
    // only what's real: the licence running out first, never an order
    expect(find.text('Drug licence, Form 21 runs out in 24 days'), findsOneWidget);
    expect(find.textContaining('12 orders'), findsNothing);
    await _tap(tester, find.text(PartnerWords.seeLicences));
    await play(tester, 2);
    expect(where(f), '/s/Q2');
    await _tap(tester, find.text('Drug licence, Form 21'));
    await play(tester, 1);
    await _type(tester, 1, '31 02 2028');
    await _tap(tester, find.text(PartnerWords.save).last);
    expect(find.text(PartnerWords.dateWrong), findsOneWidget);
    await _type(tester, 1, '17 01 2028');
    await _tap(tester, find.text(PartnerWords.save).last);
    await play(tester, 2);
    expect(find.text('GJ-AHD-21B-1182 · Valid until 17 Jan 2028'), findsOneWidget);
    final kept = await tester.runAsync(() => partners.licences('o-shree'));
    expect(kept!.value!.licences.firstWhere((l) => l.key == 'drug_licence_21').state, LicenceState.ok);
    // the team: invite Mona at the counter; the code goes from the owner's own WhatsApp
    await _back(tester);
    await play(tester, 2);
    await _tap(tester, find.text(PartnerWords.team));
    await play(tester, 2);
    expect(where(f), '/s/PT3');
    await _tap(tester, find.text(PartnerWords.invite));
    await play(tester, 1);
    await _type(tester, 0, 'Arjun');
    await _type(tester, 1, '98765 00999');
    await _tap(tester, find.text(PartnerWords.send));
    expect(find.text(PartnerWords.refusal('role_unknown')), findsOneWidget, reason: 'a role first');
    await _tap(tester, find.text('Delivery').last);
    expect(find.text(TeamRole.delivery.sees), findsWidgets);
    await _tap(tester, find.text(PartnerWords.send));
    await play(tester, 2);
    expect(find.text(PartnerWords.codeTitle('Arjun')), findsOneWidget);
    await _tap(tester, find.text(PartnerWords.sendWhatsApp));
    final sent = f.opened.single;
    expect(sent.host, 'wa.me');
    expect(sent.queryParameters['text'], contains('Shree Medical’s team on ApneDoctors as Delivery'));
    await _tap(tester, find.text(PartnerWords.done));
    await play(tester, 2);
    await tester.scrollUntilVisible(find.text('Arjun'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(PartnerWords.waiting), findsOneWidget);
    expect(find.textContaining('Delivery · until'), findsOneWidget);
  });

  _journey('J-121 someone invited joins with the code as they typed it, and sees only their part', (tester) async {
    final partners = MemoryPartnersService.sample()
      ..me = 'kiran'
      ..waiting['AB2CD3EF'] = ('o-path', 'Kiran', TeamRole.collector);
    final f = await _start(tester, initial: '/partners/join', partners: partners);
    await _tap(tester, find.text(PartnerWords.haveCode));
    await play(tester, 2);
    expect(where(f), '/s/PT3-join');
    await _type(tester, 0, 'ab2c-d3ez');
    await _tap(tester, find.text(PartnerWords.join));
    expect(find.text(PartnerWords.refusal('code_wrong')), findsOneWidget);
    await _type(tester, 0, 'ab2c-d3ef');
    await _tap(tester, find.text(PartnerWords.join));
    await play(tester, 3);
    expect(where(f), '/s/L1');
    expect(f.store.proKind, 'lab');
    expect(find.text('Pathcare Labs'), findsWidgets);
    // a collector never sees the licences
    expect(find.text(PartnerWords.licences), findsNothing);
    expect(find.text(PartnerWords.seeLicences), findsNothing);
  });

  _journey('J-122 the server can’t be reached: said in words with Try again, never a sample business', (tester) async {
    final partners = MemoryPartnersService(offline: true);
    final f = await _start(
      tester,
      kind: 'pharmacy',
      pro: FakeProService(app: _pharmacy(ProStatus.approved)),
      partners: partners,
    );
    await _tap(tester, find.text(LiveProWords.partnerYesGo));
    await play(tester, 2);
    expect(where(f), '/s/Q1');
    expect(find.text(PartnerWords.cantRead), findsOneWidget);
    expect(find.text('Shree Medical'), findsNothing);
    expect(find.text('Pathcare Labs'), findsNothing);
    partners.offline = false;
    await _tap(tester, find.text(PartnerWords.tryAgain));
    await play(tester, 2);
    expect(find.text(PartnerWords.noOrg), findsOneWidget, reason: 'nothing approved on this account yet');
  });

  for (final (w, h) in [(360.0, 640.0), (390.0, 844.0)]) {
    _journey('J-123 a pharmacy owner’s home, licences and team fit a ${w.toInt()}x${h.toInt()} phone at 200%', (
      tester,
    ) async {
      final f = await _start(
        tester,
        kind: 'pharmacy',
        pro: FakeProService(app: _pharmacy(ProStatus.approved)),
        partners: MemoryPartnersService.sample(),
        size: Size(w, h),
        t: 2,
      );
      await _tap(tester, find.text(LiveProWords.partnerYesGo));
      await play(tester, 2);
      expect(where(f), '/s/Q1');
      await _tap(tester, find.text(PartnerWords.seeLicences));
      await play(tester, 2);
      expect(where(f), '/s/Q2');
      await _back(tester);
      await play(tester, 2);
      await _tap(tester, find.text(PartnerWords.team));
      await play(tester, 2);
      expect(where(f), '/s/PT3');
      expect(tester.takeException(), isNull);
    });
  }
}
