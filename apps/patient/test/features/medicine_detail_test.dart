// MDX-F01 … MDX-F08: the three things a doctor writes in more detail (MD7 doses in steps, MD8 the gap between drops,
// MD9 injection sites), as the server sends them, phrased only from the doctor's fields, and every call named exactly
// as deployed (`20261226090000_medicine_detail`).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/book/book.dart' show istDay;
import 'package:apnedoctors/features/meds/meds.dart';
import 'package:apnedoctors/features/notify/notify.dart' show NotifyChoices;
import 'package:apnedoctors/features/pad/pad_memory.dart';
import 'package:apnedoctors/features/pad/rx.dart';
import 'package:apnedoctors/features/reminders/reminders.dart';

import '../support/book_driver.dart' show bookNow;
import '../support/meds_driver.dart';

/// Every public function the migrations deploy, with its argument names, the last definition winning.
Map<String, Set<String>> _serverFunctions() {
  final out = <String, Set<String>>{};
  final files = Directory('../../supabase/migrations').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final re = RegExp(r'create (?:or replace )?function public\.(\w+)\s*\(([^)]*)\)', caseSensitive: false);
  for (final f in files) {
    for (final m in re.allMatches(f.readAsStringSync())) {
      out[m[1]!] = {
        for (final p in m[2]!.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty)) p.split(RegExp(r'\s+')).first,
      };
    }
  }
  return out;
}

/// Prednisolone: 4 tablets for 2 days, then 2 for 2, then 1 for 2, each morning after food.
const pred = RxItem(
  id: 'i-pred',
  name: 'Prednisolone 10 mg',
  amount: 4,
  morning: true,
  food: 'after',
  days: 6,
  steps: [RxStep(4, 2), RxStep(2, 2), RxStep(1, 2)],
);

const drops = RxItem(
  id: 'i-drop',
  name: 'Moxifloxacin eye drops',
  unit: 'drop',
  amount: 1,
  morning: true,
  night: true,
  days: 5,
  gapSeconds: 300,
);

const insulin = RxItem(
  id: 'i-ins',
  name: 'Insulin glargine',
  unit: 'unit',
  amount: 10,
  morning: true,
  sites: ['belly_left', 'belly_right', 'thigh_left', 'thigh_right'],
);

void main() {
  final today = istDay(bookNow);

  test('MDX-F01 every call names a deployed function with exactly its arguments', () async {
    final fns = _serverFunctions();
    final sent = <(String, Map<String, Object?>)>[];
    Future<Object?> rpc(String fn, Map<String, Object?> params) async {
      sent.add((fn, params));
      return fn == 'med_site'
          ? {'id': 's-1', 'key': 'rx:i-ins', 'site': 'belly_left', 'at': '2026-12-01T04:30:00Z'}
          : null;
    }

    await SupabasePadService.withRpc(rpc).saveItem('rx-1', pred);
    final meds = SupabaseMedsService.withRpc(rpc);
    await meds.site('rx:i-ins', 'belly_left', day: today, slot: Slot.morning);
    await meds.undoSite('s-1');
    expect([for (final s in sent) s.$1], ['pad_save_line', 'med_site', 'med_site_undo']);
    for (final (fn, params) in sent) {
      expect(fns[fn], {...params.keys}, reason: fn);
    }
    final item = sent.first.$2['item']! as Map<String, Object?>;
    expect(item['steps'], [
      {'amount': 4, 'days': 2},
      {'amount': 2, 'days': 2},
      {'amount': 1, 'days': 2},
    ]);
    expect(sent[1].$2['slot'], 'morning');
  });

  test('MDX-F02 read as the server sends it: steps, the gap and known sites only; the sites given, newest first', () {
    final p = prescriptionFrom({
      'id': 'rx-1',
      'visit_id': 'v-1',
      'items': [
        {...pred.toJson(), 'id': 'i-pred'},
        {...drops.toJson(), 'id': 'i-drop'},
        {
          ...insulin.toJson(),
          'id': 'i-ins',
          'sites': ['belly_left', 'elbow', 'thigh_left'],
        },
      ],
      'patient': {'name': 'Priya', 'age': 24},
    })!;
    expect(p.items[0].steps, pred.steps);
    expect(p.items[1].gapSeconds, 300);
    expect(p.items[2].sites, ['belly_left', 'thigh_left'], reason: 'a site the app doesn’t know is never drawn');
    final v = medsViewFrom({
      'medicines': const [],
      'sites': [
        {'id': 's-2', 'key': 'rx:i-ins', 'site': 'belly_right', 'at': '2026-12-01T04:30:00Z', 'dose_id': 'd-1'},
        {'id': 's-1', 'key': 'rx:i-ins', 'site': 'belly_left', 'at': '2026-11-30T04:30:00Z'},
        {'id': 'bad', 'key': 'rx:i-ins'},
      ],
    }, today);
    expect([for (final s in v.sites) s.site], ['belly_right', 'belly_left']);
    expect(v.sites.first.doseId, 'd-1');
  });

  test('MDX-F03 how a patient reads it: every step, the gap and the sites, only from the doctor’s fields', () {
    expect(
      pred.howToRead,
      'Take 4 tablets every morning, after food, for 2 days, then 2 tablets for 2 days, then 1 tablet for 2 days.',
    );
    expect(drops.howToRead, contains('Wait 5 minutes between drops.'));
    expect(
      insulin.howToRead,
      endsWith(
        'Take turns in this order: the left side of your belly, then the right side of your belly, then your left '
        'thigh, then your right thigh.',
      ),
    );
    for (final s in insulin.sites) {
      expect(insulin.howToRead.toLowerCase(), contains(siteWord(s).toLowerCase()));
    }
  });

  test('MDX-F04 today’s step, its amount and the evening before a change, day by day', () {
    final m = docMed(pred, daysAgo: 3);
    expect(m.stepOn(today), 1);
    expect(m.doseOn(today), '2 tablets');
    expect(m.changesTomorrow(today), 1, reason: 'day 5 starts the last step');
    expect(
      m.changesTomorrow(today.subtract(const Duration(days: 1))),
      isNull,
      reason: 'step 2’s first day to its second',
    );
    expect(m.doseOn(m.startDay), '4 tablets');
    expect(notation(pred, amount: m.amountOn(today)), '2–0–0');
  });

  test('MDX-F05 the strip walks the steps: 5 tablets on step 2 last three mornings (2, 2, then 1)', () {
    final m = docMed(pred, daysAgo: 2, stock: const Stock(count: 9, left: 5));
    expect(daysLeft(m, today), 3);
  });

  test('MDX-F09 an amount is never rounded: quarters as written, anything else exactly', () {
    expect(amountWord(.75), '¾');
    expect(amountWord(1.75), '1¾');
    expect(amountWord(12.5), '12½');
    expect(amountWord(.3), '0.3');
    expect(amountWord(2.0), '2');
    expect(
      docMed(pred.copyWith(steps: const [RxStep(1, 2), RxStep(.75, 2)])).doseOn(istDay(bookNow)),
      isNot('0.8 tablet'),
    );
  });

  test('MDX-F06 sites in the doctor’s order after the last one, never the same twice in a row', () {
    final m = docMed(insulin);
    expect(nextSite(m, const []), 'belly_left');
    MedSite at(String s) => MedSite(id: s, key: m.key, site: s, at: bookNow);
    expect(nextSite(m, [at('belly_left')]), 'belly_right');
    expect(nextSite(m, [at('thigh_right'), at('belly_left')]), 'belly_left', reason: 'the newest is first');
    expect(nextSite(docMed(drops), const []), isNull);
  });

  test('MDX-F07 the memory pad keeps the server’s rules: steps 2 to 6, the gap only on drops, sites only on units', () {
    expect(MemoryPadService.detailIssue(pred), isNull);
    expect(MemoryPadService.detailIssue(pred.copyWith(steps: const [RxStep(2, 2), RxStep(2, 3)])), 'steps');
    expect(MemoryPadService.detailIssue(pred.copyWith(steps: const [RxStep(2, 2)])), 'steps');
    expect(MemoryPadService.detailIssue(pred.copyWith(gapSeconds: 300)), 'gap_seconds');
    expect(MemoryPadService.detailIssue(drops.copyWith(gapSeconds: 5)), 'gap_seconds');
    expect(MemoryPadService.detailIssue(insulin.copyWith(sites: const ['belly_left'])), 'sites');
    expect(MemoryPadService.detailIssue(insulin.copyWith(sites: const ['belly_left', 'belly_left'])), 'sites');
    expect(MemoryPadService.detailIssue(drops.copyWith(sites: const ['belly_left', 'thigh_left'])), 'sites');
  });

  test('MDX-F08 reminders: 7 pm the evening before a step changes, and the gap’s end even in quiet hours, both in '
      'private words', () {
    final view = MedsView(today: today, medicines: [docMed(pred, daysAgo: 3)]);
    final set = planReminders(
      meds: view,
      visits: const [],
      choices: const NotifyChoices(),
      gapAt: bookNow.add(const Duration(minutes: 5)),
      now: bookNow,
    ).set;
    final change = set.where((r) => r.kind == ReminderKind.change).toList();
    expect(change, hasLength(1));
    expect(change.single.title, ReminderCopy.changeTitle);
    expect('${change.single.title} ${change.single.body}', isNot(contains('Prednisolone')));
    final gap = set.where((r) => r.kind == ReminderKind.gap).single;
    expect(gap.at, bookNow.add(const Duration(minutes: 5)));
    expect(gap.title, ReminderCopy.gapTitle);
    final night = planReminders(
      meds: MedsView(today: today),
      visits: const [],
      choices: const NotifyChoices(),
      gapAt: DateTime.utc(2026, 12, 1, 18, 0), // 11:30 pm in India, inside quiet hours
      now: DateTime.utc(2026, 12, 1, 17, 58),
    ).set;
    expect(night.where((r) => r.kind == ReminderKind.gap), hasLength(1), reason: 'they asked for it a minute ago');
  });
}
