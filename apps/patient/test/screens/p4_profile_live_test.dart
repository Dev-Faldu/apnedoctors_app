// Profile and SOS on the account (PF-L01 … PF-L12, SOS-L01 … SOS-L03): the drawn screens in the real app read the
// person, their card on this phone, the account's rules and choices, the assistant and what it remembers; nothing is a
// sample, and what isn't known is said so.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/about_you/helpline.dart';
import 'package:apnedoctors/features/card/card.dart';
import 'package:apnedoctors/features/companion/companion.dart';
import 'package:apnedoctors/features/companion/did.dart';
import 'package:apnedoctors/features/companion/threads.dart';
import 'package:apnedoctors/features/notify/notify.dart';
import 'package:apnedoctors/features/parent/parent.dart';
import 'package:apnedoctors/features/you/you.dart';
import 'package:apnedoctors/screens/atlas.dart';
import 'package:apnedoctors/screens/kit.dart';
import 'package:apnedoctors/screens/patient/p4_plans_system.dart' show PlanWords;
import 'package:apnedoctors/screens/patient/p4_sos.dart' show cardWords;

import '../support/harness.dart';

class _You implements YouService {
  YouData? data = YouData(
    lastName: 'Sharma',
    since: DateTime.utc(2026, 11, 3),
    careSince: DateTime.utc(2026, 12, 21, 5),
    notify: const NotifyChoices(),
  );
  final uses = <(String, bool)>[];
  final notifies = <NotifyChoices>[];
  YouSave answer = YouSave.saved;
  YouDeletion deletion = DeletionSet(DateTime.utc(2027, 1, 24));
  var exported = 0;

  @override
  Future<YouData?> load() async => data;

  @override
  Future<YouSave> setUse(String purpose, bool on) async {
    uses.add((purpose, on));
    return answer;
  }

  @override
  Future<YouSave> saveNotify(NotifyChoices c, {required bool osAllowed}) async {
    notifies.add(c);
    return answer;
  }

  @override
  Future<Map<String, Object?>?> export() async {
    exported++;
    return {'profile': 'Priya'};
  }

  @override
  Future<YouDeletion> requestDeletion() async => deletion;
}

class _Companion implements CompanionService {
  var view0 = CompanionView(
    memory: [MemoryFact(id: 'm1', text: 'Ba prefers mornings', at: DateTime.utc(2026, 12, 18, 6))],
  );
  final forgot = <String?>[];
  final saved = <AiSettings>[];
  var unreachable = false;

  @override
  Future<CompanionView> view() async {
    if (unreachable) throw Exception('offline');
    return view0;
  }

  @override
  Future<String?> saveSettings(AiSettings s) async {
    saved.add(s);
    view0 = CompanionView(settings: s, memory: view0.memory);
    return null;
  }

  @override
  Future<String?> forget([String? id]) async {
    forgot.add(id);
    view0 = CompanionView(
      settings: view0.settings,
      memory: [
        for (final m in view0.memory)
          if (m.id != id) m,
      ],
    );
    return null;
  }

  @override
  Future<({MemoryFact? fact, String? word})> remember(String text) async => (fact: null, word: null);
  @override
  Future<String?> log(String intent, String summary, String outcome) async => null;
  @override
  Future<String?> logStep({
    required String intent,
    required String summary,
    required String outcome,
    String? personId,
    String? refKind,
    List<String> refIds = const [],
    String? reason,
  }) async => null;
  @override
  Future<List<AiStep>> aiLog() async => const [];
  @override
  Future<String?> undoStep(String id) async => null;
  @override
  Future<List<ThreadPick>> threadPicks() async => const [];
  @override
  Future<String?> threadName(String key, String? name) async => null;
  @override
  Future<String?> threadClose(String key, {required bool closed}) async => null;
  @override
  Future<String?> threadMerge(String key, String? into) async => null;
  @override
  Future<String?> setAutomation(AutoKind kind, bool enabled, {String? personId}) async => null;
  @override
  Future<void> seen() async {}

  /// No paid plan unless a test gives one (the assistant comes with Plus, Family or Pro).
  AiUse use = const AiUse();

  @override
  Future<AiUse> aiUse() async => use;

  FamilyPlan family = const FamilyPlan();
  final aiCalls = <String>[];

  @override
  Future<String?> setAiModel(String id) async {
    aiCalls.add('model $id');
    use = AiUse(
      plan: use.plan,
      endsAt: use.endsAt,
      cancelled: use.cancelled,
      session: use.session,
      week: use.week,
      model: id,
      models: use.models,
      creditRupees: use.creditRupees,
      sharedBy: use.sharedBy,
      members: use.members,
    );
    return null;
  }

  @override
  Future<FamilyPlan> familyPlan() async => family;

  @override
  Future<String?> familyPlanSet(String linkId, {required bool on}) async {
    aiCalls.add('family $linkId $on');
    final all = [...family.on, ...family.canAdd];
    final who = all.firstWhere((p) => p.linkId == linkId);
    final onPlan = [...family.on.where((p) => p.linkId != linkId), if (on) who];
    family = FamilyPlan(
      family: true,
      room: 4 - onPlan.length,
      on: onPlan,
      canAdd: [...family.canAdd.where((p) => p.linkId != linkId), if (!on) who],
    );
    return null;
  }

  @override
  Future<String?> familyPlanLeave() async {
    aiCalls.add('leave');
    use = const AiUse();
    return null;
  }
}

const _card = EmergencyCard(
  blood: BloodGroup.oNeg,
  allergies: ['Penicillin'],
  conditions: ['inhaler in my bag'],
  contacts: [CardContact(name: 'Asha Sharma', relation: Relation.mumma, phone: '9825012314')],
);

class _World {
  _World({this.card = _card});
  final EmergencyCard? card;
  final you = _You();
  final companion = _Companion();
  final opened = <String>[];
  final shared = <String>[];
  var signedOut = <bool>[];
  var off = false;
  var look = 'auto';
  var reduce = false;
  var reviewer = false;

  late final live = LiveYou(
    you: () => you,
    companion: () => companion,
    card: () => card,
    share: (name, bytes) async {
      shared.add(name);
      return true;
    },
    signOut: (context, {forget = false}) async => signedOut.add(forget),
    assistantOff: () => off,
    setAssistantOff: (v) async => off = v,
    look: () => look,
    setLook: (v) async => look = v,
    reduceMotion: () => reduce,
    setReduceMotion: (v) async => reduce = v,
    reviewer: () async => reviewer,
  );

  Widget at(
    String id, {
    String gender = 'woman',
    List overrides = const [],
    double textScale = 1,
    PorcelainMode mode = PorcelainMode.day,
    bool nav = false,
  }) => phone(
    LiveWorld(
      me: LiveMe(first: 'Priya', full: 'Priya Sharma', born: 'March 2005', phone: '+91 98••• ••214', gender: gender),
      setup: LiveSetup(),
      save: (_) async => null,
      go: (context, id) {
        opened.add(id);
        return true;
      },
      you: live,
      child: PorcelainScope(
        mode: mode,
        child: nav
            ? Navigator(
                onGenerateRoute: (_) =>
                    PageRouteBuilder<void>(pageBuilder: (context, _, _) => Builder(builder: screenById(id)!.build)),
              )
            : Builder(builder: screenById(id)!.build),
      ),
    ),
    overrides: overrides,
    textScale: textScale,
  );
}

Future<void> _open(
  WidgetTester tester,
  _World w,
  String id, {
  String gender = 'woman',
  List overrides = const [],
  bool nav = false,
}) async {
  setPhone(tester, const Size(390, 844));
  await tester.pumpWidget(w.at(id, gender: gender, overrides: overrides, nav: nav));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final f = find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('PF-L01 the profile is the person on this phone: name, number, here since, their own card', (
    tester,
  ) async {
    final w = _World();
    await _open(tester, w, 'PF1');
    expect(find.text('Priya Sharma'), findsWidgets);
    expect(find.textContaining('+91 98••• ••214 · here since November 2026'), findsOneWidget);
    expect(find.text('Your medical ID · O-'), findsOneWidget);
    expect(find.text('B+'), findsNothing, reason: 'never the sample person');
    expect(find.text('The trust console'), findsNothing, reason: 'only for the team');
  });

  testWidgets('PF-L02 no card on this phone says so; a reviewer sees the team row', (tester) async {
    final w = _World(card: null)..reviewer = true;
    await _open(tester, w, 'PF1');
    expect(find.text('Your medical ID · not on this phone yet'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('The trust console'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('The trust console'), findsOneWidget);
    await _tapText(tester, 'The trust console');
    expect(w.opened, ['TS10']);
  });

  testWidgets('PF-L03 details are as the account knows them; born can’t change here', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF2', gender: 'man');
    expect(find.text('Man'), findsOneWidget);
    expect(find.text('His space'), findsNothing); // his space is gone (founder, 2026-12-27)
    expect(find.text('Your space'), findsNothing);
    expect(find.textContaining('March 2005 · it can’t change here'), findsOneWidget);
  });

  testWidgets('PF-L04 the optional uses save for real, and go back when they don’t save (YOU-04)', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF3');
    expect(find.text('You agreed on 21 December 2026'), findsOneWidget);
    await _tapText(tester, YouCopy.improve);
    expect(w.you.uses, [('improve', true)]);
    w.you.answer = YouSave.failed;
    await _tapText(tester, YouCopy.research);
    expect(w.you.uses.last, ('research', true));
    expect(find.text(YouCopy.notSaved), findsOneWidget);
  });

  testWidgets('PF-L05 a teen waiting for a parent can’t turn an optional use on (YOU-05)', (tester) async {
    final w = _World();
    w.you.data = const YouData(teenWaiting: true);
    await _open(tester, w, 'PF3');
    await _tapText(tester, YouCopy.improve);
    expect(w.you.uses, isEmpty);
    expect(find.text(YouCopy.parentFirst), findsOneWidget);
  });

  testWidgets('PF-L06 notifications are the account’s kinds, saved as chosen', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF4');
    await _tapText(tester, NotifyKind.medicines.label);
    expect(w.you.notifies.single.medicines, isFalse);
    expect(w.you.notifies.single.visits, isTrue);
  });

  testWidgets('PF-L07 the look is kept on this phone: Night, then Auto; reduce motion too', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF5');
    await _tapText(tester, 'Night');
    expect(w.look, 'night');
    await _tapText(tester, 'Reduce motion');
    expect(w.reduce, isTrue);
  });

  testWidgets('PF-L08 AI settings save on the account; her space is never read', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF6');
    expect(find.text('The assistant never reads it. Only you can open it.'), findsOneWidget);
    await _tapText(tester, CompanionCopy.readCare);
    expect(w.companion.saved.single.readCare, isFalse);
    await _tapText(tester, YouCopy.useIt);
    expect(w.off, isTrue);
  });

  testWidgets('AIPF-05 AI settings say the assistant comes with a plan, then show its window and week', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF6');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(AiPlanCopy.comesWith), findsOneWidget);
    await _tapText(tester, AiPlanCopy.comesWith);
    expect(w.opened.last, 'PL1');
    final now = DateTime.now().toUtc();
    w.companion.use = AiUse(
      plan: 'plus',
      endsAt: now.add(const Duration(days: 20)),
      session: AiLimit(used: 26, resetsAt: now.add(const Duration(hours: 3))),
    );
    await tester.pumpWidget(const SizedBox());
    await _open(tester, w, 'PF6');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(AiPlanCopy.yourPlan.toUpperCase()), findsOneWidget); // the member card's eyebrow
    expect(find.byType(MemberCard), findsOneWidget);
    expect(find.textContaining('Plus, renews'), findsOneWidget);
    expect(find.textContaining('26% used · resets'), findsOneWidget);
    expect(find.text(AiPlanCopy.fresh), findsOneWidget); // the week starts with the next question
    expect(find.text(AiPlanCopy.comesWith), findsNothing);
    expect(find.textContaining('₹'), findsNothing); // a share used, never money
  });

  testWidgets('AIPF-08 AI settings: pick a model, extra usage, a family plan shared or yours to fill', (tester) async {
    final w = _World();
    final now = DateTime.now().toUtc();
    const models = [
      AiModel(id: 'claude-haiku-5-5', label: 'Fast'),
      AiModel(id: 'claude-sonnet-5-6', label: 'Deeper', faster: 20),
      AiModel(id: 'claude-opus-5-6', label: 'Deepest', faster: 40),
    ];
    w.companion.use = AiUse(
      plan: 'pro',
      endsAt: now.add(const Duration(days: 20)),
      model: 'claude-haiku-5-5',
      models: models,
    );
    await _open(tester, w, 'PF6', nav: true);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('In use. Quick answers'), findsOneWidget);
    await _tapText(tester, 'Deeper');
    expect(w.companion.aiCalls, ['model claude-sonnet-5-6']);
    expect(find.textContaining('In use. Thinks deeper'), findsOneWidget);
    expect(find.text(AiPlanCopy.extra), findsOneWidget);
    expect(find.textContaining('Adding credit switches on soon'), findsOneWidget);

    // on someone else's Family plan: whose it is, and leaving asks first
    w.companion.use = AiUse(
      plan: 'family',
      endsAt: now.add(const Duration(days: 9)),
      sharedBy: 'Priya',
      models: models,
    );
    await tester.pumpWidget(const SizedBox());
    await _open(tester, w, 'PF6', nav: true);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text(AiPlanCopy.sharedPlan('Priya')), findsOneWidget);
    await _tapText(tester, AiPlanCopy.leave('Priya'));
    expect(w.companion.aiCalls, isNot(contains('leave')), reason: 'asked first');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.widgetWithText(CapsuleButton, AiPlanCopy.leave('Priya')).last);
    await tester.pumpAndSettle();
    expect(w.companion.aiCalls.last, 'leave');
    expect(find.text(AiPlanCopy.comesWith), findsOneWidget);

    // your own Family plan: add someone from your fam
    w.companion.use = AiUse(plan: 'family', endsAt: now.add(const Duration(days: 9)), models: models, members: 0);
    w.companion.family = const FamilyPlan(family: true, room: 4, canAdd: [(linkId: 'l1', name: 'Papa')]);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, w, 'PF6', nav: true);
    await tester.pump(const Duration(milliseconds: 50));
    await _tapText(tester, AiPlanCopy.peopleOn);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.widgetWithText(CapsuleButton, AiPlanCopy.add));
    await tester.pumpAndSettle();
    expect(w.companion.aiCalls.last, 'family l1 true');
    expect(find.text('Papa · 3 more can join'), findsWidgets);
  });

  testWidgets('PF-L09 what it remembers is the account’s own, and Forget forgets it', (tester) async {
    final w = _World();
    await _open(tester, w, 'REMEMBER');
    expect(find.text('Ba prefers mornings'), findsOneWidget);
    expect(find.text('You like morning visits'), findsNothing, reason: 'never the sample memory');
    await _tapText(tester, CompanionCopy.forget);
    expect(w.companion.forgot, ['m1']);
    expect(find.text('Ba prefers mornings'), findsNothing);
    expect(find.text(CompanionCopy.memoryNone), findsOneWidget);
  });

  testWidgets('PF-L10 the medical ID is the card on this phone, word for word', (tester) async {
    final w = _World();
    await _open(tester, w, 'PF7');
    expect(find.text('O-'), findsOneWidget);
    expect(find.text('Penicillin'), findsOneWidget);
    expect(find.text('“inhaler in my bag”'), findsOneWidget);
    expect(find.text('Call first: Mumma (Asha Sharma)'), findsOneWidget);
  });

  testWidgets('PF-L11 download it all hands the file to the phone; delete needs DELETE, then signs out', (
    tester,
  ) async {
    final w = _World();
    await _open(tester, w, 'PF8');
    await _tapText(tester, YouCopy.download);
    expect(w.you.exported, 1);
    expect(w.shared.single, startsWith('apnedoctors'));
    await _tapText(tester, YouCopy.deleteAccount);
    await tester.enterText(find.byType(EditableText), 'delete');
    await tester.pump();
    await _tapText(tester, YouCopy.confirmDelete);
    expect(find.text('Locked now. Erased on 24 January 2027.'), findsOneWidget);
    await _tapText(tester, YouCopy.okay);
    expect(w.signedOut, [false]);
  });

  testWidgets('PF-L12 switch account signs out for real, or forgets this phone too', (tester) async {
    final w = _World();
    await _open(tester, w, 'PS2');
    await _tapText(tester, YouCopy.signOutForget);
    expect(w.signedOut, [true]);
  });

  testWidgets('SOS-L01 what to say comes from your own card; your spot is read only when you tap', (tester) async {
    final w = _World();
    final dialled = <String>[];
    await _open(tester, w, 'SOS2', overrides: [diallerProvider.overrideWithValue((n) async => dialled.add(n))]);
    expect(find.text('Blood group O-'), findsOneWidget);
    expect(find.textContaining('Vastrapur'), findsNothing, reason: 'never the sample address');
    await _tapText(tester, 'Call 112');
    expect(dialled, ['112']);
  });

  testWidgets('SOS-L02 I’m safe now is a text from your own phone to the people on your card', (tester) async {
    final w = _World();
    final opened = <Uri>[];
    await _open(
      tester,
      w,
      'SOS5',
      overrides: [
        openerProvider.overrideWithValue((u) async {
          opened.add(u);
          return true;
        }),
      ],
    );
    await _tapText(tester, 'Tell them I’m safe');
    expect(opened.single.scheme, 'sms');
    expect(opened.single.toString(), contains('+919825012314'));
    expect(find.text('Sent from your phone.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  for (final id in const [
    'PF1', 'PF2', 'PF3', 'PF4', 'PF5', 'PF6', 'REMEMBER', 'PF7', 'PF8', 'PS2', 'PS7', 'SOS2', 'SOS5', 'SOS6', //
    'PL2', 'PL5', 'PF1b',
  ]) {
    for (final night in [false, true]) {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        testWidgets('PF-L13 $id fits at ${size.width.toInt()} wide, 200% text, ${night ? 'night' : 'day'}', (
          tester,
        ) async {
          final w = _World()..reviewer = true;
          setPhone(tester, size);
          await tester.pumpWidget(w.at(id, textScale: 2, mode: night ? PorcelainMode.night : PorcelainMode.day));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
          await tester.pump(const Duration(seconds: 2));
        });
      }
    }
  }

  testWidgets('PF-L15 a member wears the plan’s badge on Profile, and it opens their plan', (tester) async {
    final w = _World();
    w.companion.use = AiUse(plan: 'family', endsAt: DateTime.now().toUtc().add(const Duration(days: 9)));
    await _open(tester, w, 'PF1');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MemberBadge), findsOneWidget);
    await tester.tap(find.text('Family'));
    await tester.pump();
    expect(w.opened.last, 'PL5');
    // no plan, no badge
    w.companion.use = const AiUse();
    w.live.aiUseKept = null;
    await tester.pumpWidget(const SizedBox());
    await _open(tester, w, 'PF1');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MemberBadge), findsNothing);
  });

  testWidgets('PF-L16 Your plan is the account’s own: its member card and limits, or Free and paying soon', (
    tester,
  ) async {
    final w = _World();
    final now = DateTime.now().toUtc();
    w.companion.use = AiUse(
      plan: 'plus',
      endsAt: now.add(const Duration(days: 20)),
      session: AiLimit(used: 40, resetsAt: now.add(const Duration(hours: 2))),
    );
    await _open(tester, w, 'PL5');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MemberCard), findsOneWidget);
    expect(find.text('Plus'), findsOneWidget);
    expect(find.textContaining('Plus, renews'), findsOneWidget);
    expect(find.textContaining('40% used'), findsOneWidget);
    w.companion.use = const AiUse();
    w.live.aiUseKept = null;
    await tester.pumpWidget(const SizedBox());
    await _open(tester, w, 'PL5');
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MemberCard), findsNothing);
    expect(find.text(PlanWords.free), findsOneWidget);
    expect(find.text(PlanWords.plansSoon), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  test('SOS-L03 the lock screen’s words are the card’s, and nothing when there is no card', () {
    expect(
      cardWords('Priya Sharma', _card),
      'Priya Sharma. Blood group O-. Allergies: Penicillin. In my words: inhaler in my bag. '
      'Call Mumma (Asha Sharma) +91 9825012314.',
    );
    expect(cardWords('Priya Sharma', null), 'Priya Sharma.');
  });
}
