// Journeys J-66 … J-77: her space in the real app, through the production routes, against stand-ins that keep the
// server's rules (FakeHerService, FakeHerDeepService, FakeSpaceService, FakeYouService). Who opens it (HO-01–HO-03:
// Woman now, the Aadhaar check at the door later; a man or someone who chose another answer never meets a "for women"
// door on Today); her rhythm from her own logs with Undo (HS); log today and her cup's nudge (HD-03); tell someone
// (HD-05); where she is and a loss (HD-08, HD-10); a teen (HD-11); yours only yours, the opt-in to make ApneDoctors
// better and delete it all (HD-13); her changes and the page for her doctor (HD-12); the account out of reach; both
// phone sizes at 100% and 200%.
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/account/account.dart';
import 'package:apnedoctors/features/consent/consent.dart' show ConsentCopy;
import 'package:apnedoctors/features/her/her.dart';
import 'package:apnedoctors/features/her/her_deep.dart';
import 'package:apnedoctors/features/launch/launch_state.dart' show OnboardingStep;
import 'package:apnedoctors/features/launch/launch_store.dart';
import 'package:apnedoctors/features/notify/notify.dart' show NotifyChoices;
import 'package:apnedoctors/features/space/space.dart' show GenderCheck, HerStage;
import 'package:apnedoctors/features/you/you.dart' show YouData;
import 'package:apnedoctors/screens/live.dart' show LiveHer, LiveWorld;
import 'package:apnedoctors/screens/patient/p1_home_ask.dart' show TodayHome;
import 'package:apnedoctors/screens/patient/p3_her_live.dart';

import '../support/her_deep_driver.dart';
import '../support/her_driver.dart';
import '../support/returning_driver.dart';
import '../support/space_driver.dart';

/// India's clock from [start], running with the test's fake time.
Clock _from(DateTime start) {
  final fake = clock;
  final at = fake.now();
  return Clock(() => start.add(fake.now().difference(at)));
}

void _journey(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async => withClock(_from(bookNow), () => body(tester)));

/// Her space in depth, kept in step with her rhythm's service the way the server keeps one row for both: where she is
/// and a loss change the stage both read.
class _Deep extends FakeHerDeepService {
  _Deep(this.her, {super.teen, super.life}) : super(stage: her.stage);
  final FakeHerService her;

  @override
  Future<String?> setStage(HerStage s) async {
    final r = await super.setStage(s);
    if (r == null) her.stage = s;
    return r;
  }

  @override
  Future<String?> lostPregnancy() async {
    final r = await super.lostPregnancy();
    if (r == null) her.stage = HerStage.justCare;
    return r;
  }
}

/// Opens with Woman chosen in About you (HO-01: the door is open without Aadhaar while the check isn't at it).
const _openDoor = GenderCheck(checked: false, woman: false, opens: true, needsCheck: false);

MemoryLaunchStore _done({String gender = 'woman', bool teen = false}) => MemoryLaunchStore()
  ..openedBefore = true
  ..onboardingStep = 'done'
  ..savedBasics = jsonEncode({'first': 'Priya', 'full': 'Priya Sharma', 'gender': gender, 'teen': teen});

Future<AppFlow> _open(
  WidgetTester tester, {
  FakeHerService? her,
  FakeHerDeepService? deep,
  GenderCheck door = _openDoor,
  FakeYouService? you,
  String gender = 'woman',
  bool teen = false,
  MemoryLaunchStore? store,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final h = her ?? herWithCycles();
  final f = await pumpFlow(
    tester,
    restore: true,
    signedIn: true,
    store: store ?? _done(gender: gender, teen: teen),
    porcelainHome: true,
    size: size,
    textScale: textScale,
    her: h,
    herDeep: deep ?? _Deep(h, teen: teen),
    space: FakeSpaceService(check: door),
    you: you,
    account: FakeAccountService(
      answer: AccountLoaded(account(step: OnboardingStep.done, first: 'Priya', gender: gender, teen: teen)),
    ),
  );
  await play(tester, 2);
  expect(where(f), '/s/TODAY');
  expect(find.byType(TodayHome), findsOneWidget);
  return f;
}

/// The real app's her-space holder, read from the page on screen.
LiveHer _liveHer(WidgetTester tester) => LiveWorld.read(tester.element(find.byType(LiveHerHome)))!.her!;

Future<void> _tap(WidgetTester tester, Finder f, [int ms = 700]) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

Future<void> _visible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 40);
  }
  expect(f, findsWidgets);
}

/// Opens her space at [id] on top of Today, the way a tile or a reminder does.
Future<void> _go(WidgetTester tester, AppFlow f, String id) async {
  f.router.push('/s/$id');
  await play(tester, 3);
  expect(where(f), '/s/$id');
}

void main() {
  _journey('J-66 HO-01: a woman opens her space from Today: the promise in true words, where she is, her ring', (
    tester,
  ) async {
    final her = herWithCycles()..stage = null;
    final f = await _open(tester, her: her);
    expect(find.text('Ready when you are. Yours only.'), findsOneWidget);
    await _tap(tester, find.text('Her space'));
    await play(tester, 3);
    expect(where(f), '/s/H2');
    expect(find.byType(LiveHerTurnOn), findsOneWidget);
    expect(find.text('Only you can see this.'), findsOneWidget);
    expect(find.text('Kept private in your account'), findsOneWidget);
    // the founder's call (2026-12-22): kept in her account, so nothing says it never leaves the phone
    expect(find.textContaining('never leaves your phone'), findsNothing);

    await _tap(tester, find.text('Turn it on'));
    await play(tester, 3);
    expect(where(f), '/s/H8');
    await _tap(tester, find.text(HerStage.periods.label));
    await _tap(tester, find.text('Done'));
    await play(tester, 4);
    expect(where(f), '/s/H1');
    expect(find.byType(LiveHerHome), findsOneWidget);
    // day 13: her last period began 12 days ago, from her own logs
    expect(find.text('Day 13'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Day 13')), findsWidgets);

    f.router.pop();
    await play(tester, 3);
    expect(find.text('Day 13. Yours only.'), findsOneWidget);
  });

  _journey('J-67 HO-02: a man sees his own space on Today; her door, opened anyway, says plainly it’s for women', (
    tester,
  ) async {
    final her = herWithCycles()
      ..loads = false
      ..refusal = 'her_needs_check';
    final f = await _open(
      tester,
      her: her,
      gender: 'man',
      door: const GenderCheck(checked: false, woman: false, opens: false, needsCheck: false),
    );
    // his space is gone (founder, 2026-12-27): a man's Today has no space tile at all
    expect(find.text('His space'), findsNothing);
    expect(find.text('Her space'), findsNothing);
    expect(find.text('Your space'), findsNothing);
    await _go(tester, f, 'H2');
    expect(find.text('This space is for women'), findsOneWidget);
    expect(find.text('Turn it on'), findsNothing);
  });

  _journey(
    'J-68 HO-02: Transgender or “I’d rather not say” get their own space tile, never a door that turns them away',
    (tester) async {
      await _open(tester, gender: 'another');
      expect(find.text('Your space'), findsOneWidget);
      expect(find.text('Her space'), findsNothing);
      expect(find.text('His space'), findsNothing);
    },
  );

  _journey('J-69 HO-03: with the Aadhaar check at the door, her space says so and that confirming switches on soon', (
    tester,
  ) async {
    final her = herWithCycles()
      ..loads = false
      ..refusal = 'her_needs_check';
    final f = await _open(
      tester,
      her: her,
      door: const GenderCheck(checked: false, woman: false, opens: false, needsCheck: true),
    );
    await _go(tester, f, 'H1');
    expect(find.text('Her space opens with Aadhaar'), findsOneWidget);
    expect(find.textContaining('switches on soon'), findsOneWidget);
    expect(find.text(HerCopy.started), findsNothing);
  });

  _journey('J-70 HS: her period started today, kept at once with Undo; Undo takes it back; how today feels, saved', (
    tester,
  ) async {
    final her = herWithCycles();
    final f = await _open(tester, her: her);
    await _go(tester, f, 'H1');
    expect(find.text('Day 13'), findsOneWidget);

    await _tap(tester, find.text(HerCopy.started));
    await play(tester, 2);
    expect(her.calls, contains('started ${dayWord(herDay)}'));
    expect(find.text('Day 1'), findsOneWidget);
    await _tap(tester, find.text(HerCopy.undo));
    await play(tester, 2);
    expect(her.calls, contains('undo ${dayWord(herDay)}'));
    expect(find.text('Day 13'), findsOneWidget);

    await _tap(tester, find.text(Feeling.cramps.label));
    await play(tester, 2);
    expect(her.calls.last, 'day ${dayWord(herDay)} calm,cramps');
  });

  testWidgets('HS-40 midnight in India while her space is open: today moves on by itself', (tester) async {
    // 11:58 pm in India on 1 December
    await withClock(_from(DateTime.utc(2026, 12, 1, 18, 28)), () async {
      final her = herWithCycles();
      final f = await _open(tester, her: her);
      await _go(tester, f, 'H1');
      final before = her.calls.where((c) => c == 'load').length;
      await tester.pump(const Duration(minutes: 3));
      await play(tester, 2);
      expect(her.calls.where((c) => c == 'load').length, greaterThan(before), reason: 'read again for the new day');
      expect(where(f), '/s/H1');
    });
  });

  _journey('J-71 HD-03: log today with a cup: kept, and its 8-hour nudge set on this phone; without a cup it goes', (
    tester,
  ) async {
    final her = herWithCycles();
    final deep = _Deep(her);
    final store = _done();
    final f = await _open(tester, her: her, deep: deep, store: store);
    await _go(tester, f, 'H3');
    expect(find.byType(LiveHerLog), findsOneWidget);
    await _tap(tester, find.text(HerFlow.values[1].label));
    await _tap(tester, find.text(Product.cup.label));
    expect(find.text(HerDeepCopy.cupNudge), findsOneWidget);
    await _tap(tester, find.text(HerDeepCopy.saveToday));
    await play(tester, 3);
    expect(deep.calls.where((c) => c.startsWith('body')).single, contains(' cup '));
    expect(store.cupAt, isNotNull);
    expect(where(f), '/s/TODAY');

    await _go(tester, f, 'H3');
    await _tap(tester, find.text(Product.pad.label));
    await _tap(tester, find.text(HerDeepCopy.saveToday));
    await play(tester, 3);
    expect(store.cupAt, isNull);
  });

  _journey('J-72 HD-05: tell someone: her draft, changed by her, sent by her on WhatsApp', (tester) async {
    final f = await _open(tester);
    await _go(tester, f, 'H5');
    await _tap(tester, find.text(TellWho.values.last.label));
    expect(find.text(tellDraft(TellWho.values.last)), findsOneWidget);
    await _tap(tester, find.text(HerDeepCopy.sendWhatsApp));
    await play(tester, 2);
    final sent = f.opened.single;
    expect(sent.host, 'wa.me');
    expect(sent.queryParameters['text'], tellDraft(TellWho.values.last));
  });

  _journey('J-73 HD-10: a loss: asked first, everything about pregnancy put away, gentle days, one message for her', (
    tester,
  ) async {
    final her = herWithCycles()..stage = HerStage.pregnant;
    final deep = _Deep(her, life: HerLife(dueOn: herDay.add(const Duration(days: 120))));
    final f = await _open(tester, her: her, deep: deep);
    await _go(tester, f, 'H8');
    await _tap(tester, find.text(HerDeepCopy.lostPregnancy));
    await play(tester, 2);
    expect(deep.calls, isNot(contains('lost')));
    await _tap(tester, find.text(HerDeepCopy.lostConfirm));
    await play(tester, 3);
    expect(deep.calls, contains('lost'));
    expect(her.stage, HerStage.justCare);
    expect(where(f), '/s/H11');
    expect(find.text('We’re so sorry.'), findsOneWidget);

    await _tap(tester, find.text(HerDeepCopy.tellForMe));
    await play(tester, 3);
    expect(where(f), '/s/H5');
    expect(find.text(tellDraft(TellWho.mumma, loss: true)), findsOneWidget);
  });

  _journey('J-74 HD-11: a teen: no adult parts, the parts for later said kindly, Childline first in her safe circle', (
    tester,
  ) async {
    final her = herWithCycles()
      ..teen = true
      ..stage = HerStage.periods;
    final f = await _open(tester, her: her, teen: true, deep: _Deep(her, teen: true));
    await _go(tester, f, 'H1');
    for (final adult in [HerPart.trying, HerPart.after, HerPart.change]) {
      expect(find.text(HerDeepCopy.tile(adult).$1), findsNothing);
    }
    await _go(tester, f, 'H9');
    expect(find.text('This part is for later'), findsOneWidget);
    expect(find.text(HerDeepCopy.notForAge), findsOneWidget);
    f.router.pop();
    await play(tester, 2);
    await _go(tester, f, 'H14');
    final childline = tester.getTopLeft(find.textContaining('1098').first).dy;
    final women = tester.getTopLeft(find.textContaining('181').first).dy;
    expect(childline, lessThan(women));
  });

  _journey('J-75 HD-13: yours only yours: better ApneDoctors only when she turns it on; delete it all asks first', (
    tester,
  ) async {
    final her = herWithCycles();
    final deep = _Deep(her);
    final you = FakeYouService(data: const YouData(notify: NotifyChoices()));
    final store = _done()..cupAt = DateTime.utc(2026, 12, 1, 3);
    final f = await _open(tester, her: her, deep: deep, you: you, store: store);
    await _go(tester, f, 'H13');
    expect(find.text('Private, in your account'), findsOneWidget);
    expect(find.text('Your assistant doesn’t read it'), findsOneWidget);
    await _tap(tester, find.text(ConsentCopy.improve));
    await play(tester, 2);
    expect(you.uses, [('improve', true)]);

    await _tap(tester, find.text(HerDeepCopy.deleteAll));
    await play(tester, 2);
    expect(deep.calls, isNot(contains('clear')));
    await _tap(tester, find.text(HerDeepCopy.deleteYes));
    await play(tester, 3);
    expect(deep.calls, contains('clear'));
    expect(store.cupAt, isNull);
    await _visible(tester, find.text(HerDeepCopy.deleted));
  });

  _journey('J-76 HD-12: her changes, four taps a day; the page for her doctor from her own logs, shared by her', (
    tester,
  ) async {
    final her = herWithCycles()..stage = HerStage.changing;
    final deep = _Deep(her);
    final f = await _open(tester, her: her, deep: deep);
    await _go(tester, f, 'H12');
    await _tap(tester, find.text(Change.levels.last).first);
    await play(tester, 2);
    expect(deep.calls.where((c) => c.startsWith('change')).single, 'change ${dayWord(herDay)} 2,null,null,null');
    await _tap(tester, find.text('Take this to a doctor'));
    await play(tester, 3);
    expect(where(f), '/s/H12-sum');
    expect(find.text('1 day of 90'), findsOneWidget);
    await _tap(tester, find.text('Share as text'));
    await play(tester, 2);
    expect(f.sharedText.single, startsWith('From my own logs in ApneDoctors'));
    expect(f.sharedText.single, contains('Hot flushes: 1 day of 90'));
    // H12-PDF: the same page as a PDF, its file named only "for my doctor"
    await _tap(tester, find.text('Share as a PDF'));
    await play(tester, 2);
    final pdf = f.sharedPdfs.single;
    expect(pdf.words, contains('1 day of 90'));
    expect(pdf.fileName, startsWith('ApneDoctors for my doctor '));
  });

  _journey('J-77: the account out of reach: Try again; read once, then the last read with the offline line', (
    tester,
  ) async {
    final her = herWithCycles()..loads = false;
    final f = await _open(tester, her: her);
    await _go(tester, f, 'H1');
    expect(find.text(HerDeepCopy.tryAgain), findsOneWidget);
    her.loads = true;
    await _tap(tester, find.text(HerDeepCopy.tryAgain));
    await play(tester, 2);
    expect(find.text('Day 13'), findsOneWidget);
    f.router.pop();
    await play(tester, 2);
    her.loads = false;
    await _go(tester, f, 'H1');
    expect(find.text('Day 13'), findsOneWidget);
    expect(find.text('Can’t reach ApneDoctors. Showing what was read last.'), findsOneWidget);
    expect(_liveHer(tester).kept, isNotNull);
  });

  for (final (size, scale) in [(const Size(360, 640), 2.0), (const Size(390, 844), 1.0), (const Size(390, 844), 2.0)]) {
    _journey('J-78: her space at ${size.width.toInt()}×${size.height.toInt()}, text ${(scale * 100).toInt()}%', (
      tester,
    ) async {
      final her = herWithCycles()..stage = HerStage.changing;
      final f = await _open(tester, her: her, size: size, textScale: scale);
      for (final id in [
        'H2',
        'H1',
        'H3',
        'H4',
        'H5',
        'H6',
        'H7',
        'H8',
        'H9',
        'H10',
        'H11',
        'H12',
        'H12-sum',
        'H13',
        'H14',
        'H15',
      ]) {
        await _go(tester, f, id);
        expect(tester.takeException(), isNull, reason: id);
        f.router.pop();
        await play(tester, 2);
      }
    });
  }

  test('HO-01 an older server’s answer reads as it was: Aadhaar only', () {
    final old = GenderCheck.fromReply({'checked': false, 'woman': false})!;
    expect(old.opens, isFalse);
    expect(old.needsCheck, isTrue);
    final now = GenderCheck.fromReply({'checked': false, 'woman': false, 'opens': true, 'needs_check': false})!;
    expect(now.opens, isTrue);
    expect(now.needsCheck, isFalse);
    expect(GenderCheck.fromReply(null), isNull);
  });

  test('HD-12 the page for her doctor counts only what she logged, in the last 90 days', () {
    final logs = {
      herDay: HerLog(day: herDay, change: const {Change.hotFlushes: 2, Change.moodDips: 0}),
      herAgo(10): HerLog(day: herAgo(10), change: const {Change.hotFlushes: 1}),
      herAgo(120): HerLog(day: herAgo(120), change: const {Change.hotFlushes: 2}),
    };
    final s = herSummary(logs, [HerPeriod(herAgo(70)), HerPeriod(herAgo(40)), HerPeriod(herAgo(200))], herDay);
    expect(s.days[Change.hotFlushes], 2);
    expect(s.days[Change.moodDips], 0);
    expect(s.periods, 2);
    expect(s.gaps, [30]);
  });
}
