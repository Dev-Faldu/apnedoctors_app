// WORK, the agent's desk (plan/deep/19-the-agent.md §11): every job in one place, in three groups. Needs you: the
// agent's open loops that are yours to do, and anything a pharmacy, lab, doctor or agency asked of you. Moving: what's
// on its way, each with who it waits on. Done this week: the agent's own done lines, with Undo while it can (DID).
// Someone you manage gets their jobs under their name. Pure: the account's own reads in, the desk out; nothing made up
// (no job is invented to fill it, and an empty desk says so).

import 'package:flutter/foundation.dart';

import '../../agent/agent.dart';
import '../book/book.dart' show BookCopy, MsgDoctor;
import '../network/network.dart' show RefStatus, Referral;
import '../partners/homecare.dart' show CareStatus, MyCareVisit;
import '../partners/imaging.dart' show ScanMine, ScanStatus;
import '../partners/lab.dart' show LabOrderMine, LabStatus, slotLabel;
import '../partners/orders.dart' show OrderStatus, PharmacyOrder;
import 'did.dart';

enum WorkGroup { needsYou, moving, done }

/// What a job is about: its circle's picture and pastel.
enum WorkKind { visit, medicine, test, scan, home, referral, message, agent }

@immutable
class WorkItem {
  const WorkItem({
    required this.key,
    required this.group,
    required this.kind,
    required this.title,
    required this.line,
    required this.at,
    this.waitsOn,
    this.whose,
    this.opens,
    this.step,
    this.source,
  });

  /// Stable across reads (the kind and the record's own id).
  final String key;
  final WorkGroup group;
  final WorkKind kind;
  final String title;
  final String line;

  /// For ordering: when it's due, or when it last moved.
  final DateTime at;

  /// Moving: who it waits on ("Shree Medical", "Asha Rao").
  final String? waitsOn;

  /// Null for the person on this phone; else the name of someone they manage (WORK: their jobs under their name).
  final String? whose;

  /// The plan ID the row opens; null when it opens nothing.
  final String? opens;

  /// A done line, for Undo (DID).
  final AiStep? step;

  /// The record the row stands for (a Loop, an order, a referral, a doctor to message), so opening it opens that one.
  final Object? source;
}

/// What the desk is built from: the account's own reads, each the last one that landed (null: never read).
@immutable
class WorkReads {
  const WorkReads({
    this.loops,
    this.orders,
    this.labs,
    this.scans,
    this.homeCare,
    this.referrals,
    this.messages,
    this.steps,
  });

  final List<Loop>? loops;
  final List<PharmacyOrder>? orders;
  final List<LabOrderMine>? labs;
  final List<ScanMine>? scans;
  final List<MyCareVisit>? homeCare;
  final List<Referral>? referrals;
  final List<MsgDoctor>? messages;
  final List<AiStep>? steps;

  /// Nothing has ever been read.
  bool get none => [loops, orders, labs, scans, homeCare, referrals, messages, steps].every((x) => x == null);

  /// The new reads over the old: a source that couldn't be read keeps its last read.
  WorkReads over(WorkReads old) => WorkReads(
    loops: loops ?? old.loops,
    orders: orders ?? old.orders,
    labs: labs ?? old.labs,
    scans: scans ?? old.scans,
    homeCare: homeCare ?? old.homeCare,
    referrals: referrals ?? old.referrals,
    messages: messages ?? old.messages,
    steps: steps ?? old.steps,
  );
}

/// One person's desk: what needs them, what's moving, what was done this week.
@immutable
class DeskPart {
  const DeskPart(this.whose, this.needsYou, this.moving, this.done);

  /// Null for the person on this phone.
  final String? whose;
  final List<WorkItem> needsYou;
  final List<WorkItem> moving;
  final List<WorkItem> done;

  bool get empty => needsYou.isEmpty && moving.isEmpty && done.isEmpty;
}

/// The desk as the screen shows it: yours first, then each person you manage under their name.
List<DeskPart> deskParts(List<WorkItem> items) {
  final people = <String?>{null, for (final i in items) i.whose}.toList();
  List<WorkItem> of(String? who, WorkGroup g) {
    final out = [
      for (final i in items)
        if (i.whose == who && i.group == g) i,
    ];
    // what needs you soonest first; moving and done newest first
    out.sort((a, b) => g == WorkGroup.needsYou ? a.at.compareTo(b.at) : b.at.compareTo(a.at));
    return out;
  }

  return [
    for (final who in people)
      DeskPart(who, of(who, WorkGroup.needsYou), of(who, WorkGroup.moving), of(who, WorkGroup.done)),
  ]..removeWhere((p) => p.whose != null && p.empty);
}

/// The desk at [now] from [r]. [myName] tells the person on this phone from someone they manage on a record that only
/// carries the name it's for.
List<WorkItem> workDesk(WorkReads r, {required DateTime now, required String myName}) {
  final me = myName.trim().toLowerCase();
  String? whose(String name) {
    final n = name.trim();
    if (n.isEmpty || me.isEmpty) return null;
    final l = n.toLowerCase();
    return l == me || l.startsWith('$me ') || me.startsWith('$l ') ? null : n;
  }

  // the agent's loops are on India's wall clock; everything else is an instant
  DateTime instant(DateTime t) =>
      DateTime.utc(t.year, t.month, t.day, t.hour, t.minute).subtract(const Duration(hours: 5, minutes: 30));
  String day(DateTime d, String slot) => '${BookCopy.day(d.add(const Duration(hours: 1)), now)}, ${slotLabel(slot)}';
  final out = <WorkItem>[];

  // the agent's own open loops: yours to do, or moving with someone else
  for (final l in r.loops ?? const <Loop>[]) {
    if (!l.live) continue;
    final mine = l.owner == Owner.you;
    out.add(
      WorkItem(
        key: 'loop:${l.id}',
        group: mine ? WorkGroup.needsYou : WorkGroup.moving,
        kind: switch (l.kind) {
          LoopKind.dose || LoopKind.refill => WorkKind.medicine,
          LoopKind.visit || LoopKind.followUp => WorkKind.visit,
          LoopKind.report || LoopKind.test => WorkKind.test,
          _ => WorkKind.agent,
        },
        title: l.title,
        line: l.when.isEmpty ? l.line : '${l.when} · ${l.line}',
        at: instant(l.due ?? l.opened),
        waitsOn: mine ? null : l.waitsOn,
        whose: l.whose.me ? null : l.whose.name,
        opens: l.goes,
        source: l,
      ),
    );
  }

  // medicines from a pharmacy
  for (final o in r.orders ?? const <PharmacyOrder>[]) {
    final who = whose(o.forName);
    final name = o.pharmacy.name;
    WorkItem item(WorkGroup g, String title, String line, String opens) => WorkItem(
      key: 'order:${o.id}',
      group: g,
      kind: WorkKind.medicine,
      title: title,
      line: line,
      at: o.handedAt ?? o.sentAt,
      waitsOn: g == WorkGroup.moving ? name : null,
      whose: who,
      opens: opens,
      source: o,
    );
    switch (o.status) {
      case OrderStatus.sent:
        out.add(item(WorkGroup.moving, WorkWords.orderSent, WorkWords.orderSentLine, 'V15'));
      case OrderStatus.accepted when o.swapsAsked.isNotEmpty:
        out.add(item(WorkGroup.needsYou, WorkWords.swap(name), WorkWords.swapLine, 'M4'));
      case OrderStatus.accepted:
        out.add(item(WorkGroup.moving, WorkWords.packing, WorkWords.packingLine, 'V15'));
      case OrderStatus.ready:
        out.add(item(WorkGroup.needsYou, WorkWords.pickUp(name), WorkWords.pickUpLine, 'PICKUP'));
      case OrderStatus.out:
        out.add(item(WorkGroup.moving, WorkWords.onTheWay, WorkWords.showCodeLine, 'PICKUP'));
      case OrderStatus.declined when now.difference(o.sentAt).inDays < 3:
        out.add(item(WorkGroup.needsYou, WorkWords.couldntFill(name), WorkWords.anotherPharmacy, 'V15'));
      default:
    }
  }

  // tests from a lab
  for (final o in r.labs ?? const <LabOrderMine>[]) {
    final who = whose(o.forName);
    final name = o.lab.name;
    WorkItem item(WorkGroup g, String title, String line, String opens) => WorkItem(
      key: 'lab:${o.id}',
      group: g,
      kind: WorkKind.test,
      title: title,
      line: line,
      at: o.testingAt ?? o.receivedAt ?? o.collectedAt ?? o.acceptedAt ?? o.sentAt,
      waitsOn: g == WorkGroup.moving ? name : null,
      whose: who,
      opens: opens,
      source: o,
    );
    switch (o.status) {
      case LabStatus.sent:
        out.add(item(WorkGroup.moving, WorkWords.testsSent, WorkWords.testsSentLine, 'JOURNEY'));
      case LabStatus.accepted:
        out.add(
          item(
            WorkGroup.needsYou,
            o.how == 'home' ? WorkWords.collection : WorkWords.atTheLab(name),
            day(o.day, o.slot),
            o.how == 'home' ? 'M7' : 'JOURNEY',
          ),
        );
      case LabStatus.recollect:
        out.add(item(WorkGroup.needsYou, WorkWords.newSample, WorkWords.newSampleLine, 'JOURNEY'));
      case LabStatus.collected || LabStatus.received || LabStatus.testing:
        out.add(item(WorkGroup.moving, WorkWords.testing, WorkWords.testingLine, 'JOURNEY'));
      case LabStatus.declined when now.difference(o.sentAt).inDays < 3:
        out.add(item(WorkGroup.needsYou, WorkWords.couldntTest(name), WorkWords.anotherLab, 'JOURNEY'));
      default:
    }
  }

  // scans
  for (final s in r.scans ?? const <ScanMine>[]) {
    final who = whose(s.forName);
    switch (s.status) {
      case ScanStatus.booked:
        out.add(
          WorkItem(
            key: 'scan:${s.id}',
            group: WorkGroup.needsYou,
            kind: WorkKind.scan,
            title: WorkWords.scanAt(s.name, s.centre),
            line: BookCopy.when(s.startsAt, now),
            at: s.startsAt,
            whose: who,
            opens: 'SCAN-mine',
            source: s,
          ),
        );
      case ScanStatus.arrived || ScanStatus.scanned:
        out.add(
          WorkItem(
            key: 'scan:${s.id}',
            group: WorkGroup.moving,
            kind: WorkKind.scan,
            title: s.name,
            line: WorkWords.reportWritten,
            at: s.arrivedAt ?? s.startsAt,
            waitsOn: s.centre,
            whose: who,
            opens: 'SCAN-mine',
            source: s,
          ),
        );
      default:
    }
  }

  // care at home
  for (final v in r.homeCare ?? const <MyCareVisit>[]) {
    final who = whose(v.forName);
    final (group, line) = switch (v.status) {
      CareStatus.requested => (WorkGroup.moving, WorkWords.careAsked),
      CareStatus.confirmed => (WorkGroup.moving, WorkWords.careComing(v.nurse, day(v.day, v.slot))),
      CareStatus.onWay => (WorkGroup.moving, WorkWords.careOnWay(v.nurse)),
      CareStatus.arrived => (WorkGroup.moving, WorkWords.careThere(v.nurse)),
      CareStatus.declined => (WorkGroup.needsYou, WorkWords.careDeclined),
      _ => (null, ''),
    };
    if (group == null) continue;
    out.add(
      WorkItem(
        key: 'care:${v.id}',
        group: group,
        kind: WorkKind.home,
        title: v.name,
        line: line,
        at: v.arrivedAt ?? v.onWayAt ?? v.requestedAt ?? v.day,
        waitsOn: group == WorkGroup.moving ? v.agency : null,
        whose: who,
        opens: 'HCARE-mine',
        source: v,
      ),
    );
  }

  // referrals
  for (final f in r.referrals ?? const <Referral>[]) {
    final who = f.forSelf ? null : whose(f.patientName);
    final at = f.createdAt ?? now;
    WorkItem item(WorkGroup g, String title, String line, String opens) => WorkItem(
      key: 'ref:${f.id}',
      group: g,
      kind: WorkKind.referral,
      title: title,
      line: line,
      at: at,
      waitsOn: g == WorkGroup.moving ? f.to.name : null,
      whose: who,
      opens: opens,
      source: f,
    );
    switch (f.status) {
      case RefStatus.waitingPatient:
        out.add(item(WorkGroup.needsYou, WorkWords.referYes(f.from.name), WorkWords.referYesLine(f.to.name), 'REFYES'));
      case RefStatus.waitingDoctor:
        out.add(item(WorkGroup.moving, WorkWords.referWith(f.to.name), WorkWords.referWithLine, 'REF'));
      case RefStatus.accepted when f.times.isNotEmpty:
        out.add(item(WorkGroup.needsYou, WorkWords.pickTime(f.to.name), WorkWords.pickTimeLine, 'REF'));
      case RefStatus.accepted:
        out.add(item(WorkGroup.moving, WorkWords.referWith(f.to.name), WorkWords.referAccepted, 'REF'));
      case RefStatus.seen:
        out.add(item(WorkGroup.moving, WorkWords.letterBack, WorkWords.letterBackLine, 'REF'));
      default:
    }
  }

  // messages with your doctors
  for (final d in r.messages ?? const <MsgDoctor>[]) {
    final last = d.last;
    if (last == null) continue;
    if (d.unread > 0 && last.fromDoctor) {
      out.add(
        WorkItem(
          key: 'msg:${d.id}',
          group: WorkGroup.needsYou,
          kind: WorkKind.message,
          title: WorkWords.replied(d.name),
          line: BookCopy.when(last.at, now),
          at: last.at,
          opens: 'MSG-one',
          source: d,
        ),
      );
    } else if (!last.fromDoctor) {
      out.add(
        WorkItem(
          key: 'msg:${d.id}',
          group: WorkGroup.moving,
          kind: WorkKind.message,
          title: WorkWords.yourMessage,
          line: WorkWords.sent('${BookCopy.dayInLine(last.at, now)}, ${BookCopy.time(last.at)}', d.replyHours),
          at: last.at,
          waitsOn: d.name,
          opens: 'MSG-one',
          source: d,
        ),
      );
    }
  }

  // done this week, from the agent's own log
  for (final s in r.steps ?? const <AiStep>[]) {
    if (s.undoes != null || s.outcome != 'done' || s.undone) continue;
    if (now.difference(s.at).inDays >= 7) continue;
    out.add(
      WorkItem(
        key: 'step:${s.id}',
        group: WorkGroup.done,
        kind: switch (s.intent) {
          'book' || 'move_visit' || 'cancel_visit' => WorkKind.visit,
          'mark_dose' => WorkKind.medicine,
          _ => WorkKind.agent,
        },
        title: s.summary,
        line: BookCopy.when(s.at, now),
        at: s.at,
        whose: s.personName,
        opens: 'DID',
        step: s,
        source: s,
      ),
    );
  }
  return out;
}

abstract final class WorkWords {
  static const title = 'Your desk';
  static const lede = 'Everything I’m working on for you and the people you manage, and who each part waits on.';
  static const needsYou = 'Needs you';
  static const moving = 'Moving';
  static const done = 'Done this week';
  static String forWhom(String name) => 'For ${name.split(' ').first}';
  static String waiting(String who) => 'Waiting on $who';
  static const empty = 'Nothing’s moving.';
  static const emptyLine = 'Ask me anything.';
  static const ask = 'Ask';
  static const everything = 'Everything I did, kept';
  static const everythingLine = 'Every step, for whom, and why';
  static const reading = 'Reading your desk';

  static const orderSent = 'Your medicines, sent';
  static const orderSentLine = 'The pharmacist checks your prescription';
  static String swap(String pharmacy) => '$pharmacy asks about a swap';
  static const swapLine = 'Only you decide. No keeps what your doctor wrote';
  static const packing = 'Your medicines, being packed';
  static const packingLine = 'Packed with each batch and expiry as printed';
  static String pickUp(String pharmacy) => 'Ready at $pharmacy';
  static const pickUpLine = 'Show your code at the counter';
  static const onTheWay = 'Your medicines, on the way';
  static const showCodeLine = 'Show your code at the door';
  static String couldntFill(String pharmacy) => '$pharmacy couldn’t fill it';
  static const anotherPharmacy = 'Send it to another pharmacy';

  static const testsSent = 'Your tests, sent';
  static const testsSentLine = 'The lab checks them in its own words';
  static const collection = 'Sample collection at home';
  static String atTheLab(String lab) => 'Your tests at $lab';
  static const newSample = 'A new sample is needed';
  static const newSampleLine = 'The lab collects it again, free';
  static const testing = 'Your sample, being tested';
  static const testingLine = 'The report comes when it’s signed';
  static String couldntTest(String lab) => '$lab couldn’t do them';
  static const anotherLab = 'Send them to another lab';

  static String scanAt(String scan, String centre) => '$scan at $centre';
  static const reportWritten = 'The report is being written';

  static const careAsked = 'A person at the agency picks who goes';
  static String careComing(String? nurse, String when) => '${nurse ?? 'Your nurse'} comes $when';
  static String careOnWay(String? nurse) => '${nurse ?? 'Your nurse'} is on the way';
  static String careThere(String? nurse) => '${nurse ?? 'Your nurse'} is there';
  static const careDeclined = 'The agency couldn’t come. Ask another';

  static String referYes(String from) => '$from wants to refer you';
  static String referYesLine(String to) => 'To $to. Nothing goes until you say yes';
  static String referWith(String to) => 'Your referral to $to';
  static const referWithLine = 'They read it and answer';
  static const referAccepted = 'Accepted. Their times come next';
  static String pickTime(String to) => 'Pick a time with $to';
  static const pickTimeLine = 'They offered times for you';
  static const letterBack = 'Their letter back';
  static const letterBackLine = 'They write to your doctor after the visit';

  static String replied(String doctor) => '$doctor replied';
  static const yourMessage = 'Your message';
  static String sent(String when, int hours) =>
      'Sent $when · usually replies within ${hours <= 24 ? 'a day' : '$hours hours'}';
}
