import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:apnedoctors/features/fam/fam.dart';
import 'package:apnedoctors/features/her/her.dart' show herClockProvider;
import 'package:apnedoctors/features/meds/meds.dart' show MedsView, MedDay;
import 'package:apnedoctors/features/parent/parent.dart' show openerProvider;
import 'package:apnedoctors/features/records/records.dart';

import 'harness.dart';
import 'her_driver.dart' show herDay;

/// Stands in for the server's side of fam (`supabase/migrations/20261207090000_fam.sql`).
class FakeFamService implements FamService {
  FakeFamService({
    List<FamLink>? lookOutFor,
    List<FamWatcher>? lookOutForMe,
    this.sharesOkay = false,
    this.okayAt,
    this.teen = false,
    this.loads = true,
    this.member_,
    Map<String, FamMember>? members,
    List<Looked>? looked,
    this.off = false,
    this.week,
  }) : members = {...?members},
       lookOutFor = [...?lookOutFor],
       lookOutForMe = [...?lookOutForMe],
       looked = [...?looked];
  List<FamLink> lookOutFor;
  List<FamWatcher> lookOutForMe;
  bool sharesOkay;
  DateTime? okayAt;
  bool teen;
  bool loads;
  FamMember? member_;

  /// What each link shares, when a test has more than one person ([member_] answers for any other).
  final Map<String, FamMember> members;
  List<Looked> looked;
  String? refuse;

  /// The account can't keep fam yet (the migration isn't deployed): the view says so, writes answer [FamService.off].
  bool off;

  String? get _no => off ? FamService.off : refuse;

  /// What WEEKLY reads (null: it can't be read).
  FamWeek? week;

  @override
  Future<FamWeek?> weekly() async {
    calls.add('weekly');
    return loads ? week : null;
  }

  /// What a code answers: who asks, or a refusal word.
  Map<String, String> codes = {'ABCD2345': 'Priya'};
  final calls = <String>[];

  @override
  Future<FamView?> view() async {
    calls.add('view');
    if (loads && off) return FamView(today: herDay, on: false);
    return loads
        ? FamView(
            today: herDay,
            teen: teen,
            lookOutFor: [...lookOutFor],
            lookOutForMe: [...lookOutForMe],
            okayToday: okayAt,
            sharesOkay: sharesOkay,
          )
        : null;
  }

  @override
  Future<({String? code, String? word})> invite(String name, FamRelation relation) async {
    calls.add('invite $name ${relation.server}');
    if (_no != null) return (code: null, word: _no);
    lookOutFor = [
      ...lookOutFor,
      FamLink(id: 'l${lookOutFor.length}', name: name, relation: relation, active: false, code: 'WXYZ6789'),
    ];
    return (code: 'WXYZ6789', word: null);
  }

  @override
  Future<({String? from, String? word, String? sentBy})> preview(String code) async {
    calls.add('preview $code');
    if (_no != null) return (from: null, word: _no, sentBy: null);
    if (expired[code] case final by?) return (from: null, word: 'expired', sentBy: by);
    final from = codes[code];
    return from == null ? (from: null, word: 'not_found', sentBy: null) : (from: from, word: null, sentBy: null);
  }

  /// Codes that ran out, with who sent each (OP2-02).
  final expired = <String, String>{};

  @override
  Future<String?> join(String code, Set<FamShare> shares) async {
    calls.add(
      'join $code ${[for (final s in FamShare.values)
        if (shares.contains(s)) s.server].join(',')}',
    );
    return _no;
  }

  @override
  Future<String?> setShares(String linkId, Set<FamShare> shares) async {
    calls.add(
      'shares $linkId ${[for (final s in FamShare.values)
        if (shares.contains(s)) s.server].join(',')}',
    );
    if (_no != null) return _no;
    lookOutForMe = [
      for (final w in lookOutForMe)
        w.id == linkId ? FamWatcher(id: w.id, name: w.name, relation: w.relation, shares: shares) : w,
    ];
    return null;
  }

  @override
  Future<String?> leave(String linkId) async {
    calls.add('leave $linkId');
    if (_no != null) return _no;
    lookOutFor = lookOutFor.where((l) => l.id != linkId).toList();
    lookOutForMe = lookOutForMe.where((l) => l.id != linkId).toList();
    return null;
  }

  @override
  Future<FamMember?> member(String linkId) async {
    calls.add('member $linkId');
    if (!loads) return null;
    return members[linkId] ?? member_;
  }

  @override
  Future<DateTime?> okayToday() async {
    calls.add('okay');
    if (_no != null) return null;
    return okayAt ??= DateTime.utc(2026, 11, 29, 3, 10);
  }

  @override
  Future<List<Looked>?> whoLooked() async {
    calls.add('looked');
    return loads ? [...looked] : null;
  }
}

/// Papa, who shares his visits, medicines today, records and "I'm okay" with you.
FamMember papaShares() => FamMember(
  id: 'l1',
  name: 'Papa',
  relation: FamRelation.father,
  today: herDay,
  shares: FamShare.values.toSet(),
  okayAt: DateTime.utc(2026, 11, 29, 3, 10),
  visits: [FamVisit(startsAt: DateTime.utc(2026, 12, 2, 5), token: 6, doctor: 'Anand Mehta', place: 'Shanti Clinic')],
  meds: MedsView(today: herDay, day: MedDay.defaults, medicines: const [], doses: const []),
  records: [
    PaperRecord(
      id: 'p1',
      kind: RecordKind.report,
      title: 'ECG',
      place: 'City Heart Clinic',
      on: DateTime.utc(2026, 8, 14),
    ),
  ],
);

typedef FamRun = ({FakeFamService fam, List<Uri> opened, List<String> went});

Future<FamRun> pumpFam(
  WidgetTester tester,
  Widget Function(void Function(String) went) screen, {
  FakeFamService? fam,
  Size size = const Size(390, 844),
  double textScale = 1,
  Key? key,
}) async {
  setPhone(tester, size);
  final f = fam ?? FakeFamService();
  final opened = <Uri>[];
  final went = <String>[];
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: phone(
        screen(went.add),
        overrides: [
          famServiceProvider.overrideWithValue(f),
          herClockProvider.overrideWithValue(() => DateTime.utc(2026, 11, 29, 6)),
          openerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        reducedMotion: true,
        textScale: textScale,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  return (fam: f, opened: opened, went: went);
}

Future<void> famTap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}
