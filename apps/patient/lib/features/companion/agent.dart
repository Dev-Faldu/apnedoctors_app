import 'package:flutter/foundation.dart';

import '../book/book.dart';
import '../meds/meds.dart';
import '../today/today.dart' show AgentPlan;
import 'companion.dart';

/// Ask that does things (docs/product/specs/companion.md, AG): the server's one step, matched on this phone against
/// her own visits, medicines and people, becomes a proposal she can read before anything happens. Reads run at once;
/// booking, moving, cancelling, remembering and switching wait for her yes; marking a dose runs at once with Undo.

/// Where a proposal or its outcome can take her.
@immutable
class AgentLink {
  const AgentLink(this.label, this.route, [this.extra]);
  final String label;
  final String route;
  final Object? extra;
}

/// DID: what a step touched, kept in the log (a visit, the doses it marked, the doctor it tried).
@immutable
class AgentRef {
  const AgentRef(this.kind, this.ids);
  final String kind; // visit, doses, doctor, medicines
  final List<String> ids;
}

@immutable
class AgentOutcome {
  const AgentOutcome({required this.ok, required this.text, this.link, this.undo, this.next, this.ref, this.reason});
  final bool ok;
  final String text;
  final AgentLink? link;

  /// DID: what it touched, so the log can undo it on the server and say where to try again (DID-03).
  final AgentRef? ref;

  /// DID-03: why it failed, the refusal's own word.
  final String? reason;

  /// AI4-02, APPROVE-02: the facts changed on the way (the token was taken); the new best step, which waits for its own
  /// yes. Never run on its own.
  final Proposal? next;

  /// Undo what was just done; null when undone, otherwise the refusal's word.
  final Future<String?> Function()? undo;
}

@immutable
class Proposal {
  const Proposal({
    required this.intent,
    required this.title,
    this.lines = const [],
    this.yes,
    this.run,
    this.link,
    this.note,
    this.done,
    this.personId,
  });
  final String intent;
  final String title;

  /// DID-02: someone you manage, when the step is for them.
  final String? personId;
  final List<String> lines;

  /// The yes button's words; null when nothing waits for a yes.
  final String? yes;
  final Future<AgentOutcome> Function()? run;
  final AgentLink? link;

  /// Said honestly when it can't do the step.
  final String? note;

  /// Already done without a yes (marking a dose), with Undo.
  final AgentOutcome? done;

  /// The line kept in her log: what the step was.
  String get summary => [title, ...lines.take(2)].join(' · ');
}

abstract final class AgentCopy {
  static String kindNear(String label) => '$label near you';
  static const noneOfKind = 'No doctor of that kind takes tokens on ApneDoctors yet. Call 108 if it can’t wait.';
  static String noToken(String when) => 'No free token $when. Here are the places to look at instead.';
  static const seeAll = 'See them all';
  static const pickTime = 'Pick another time';
  static const bookIt = 'Yes, book it';
  static const moveIt = 'Yes, move it';
  static const cancelIt = 'Yes, cancel it';
  static const rememberIt = 'Yes, remember it';
  static String switchIt(bool on) => on ? 'Yes, turn it on' : 'Yes, turn it off';
  static const notNow = 'Not now';
  static const undo = 'Undo';
  static const undone = 'Undone.';
  static String paidAtDesk(int fee) => fee == 0 ? 'Free visit' : '₹$fee, paid at the desk';
  static String forWhom(String name) => 'For ${name.split(' ').first}';
  static String whoUnknown(String who) =>
      'I couldn’t find “$who” in the people you manage. Add them in Care, then '
      'ask again.';
  static const noVisit = 'You have no tokens coming up.';
  static const whichVisit = 'You have more than one token coming up. Open Care and pick the one to change.';
  static const careOff = 'You switched off using your visits and medicines in You → AI and automation.';
  static const openSettings = 'Open AI and automation';
  static const noMeds = 'Nothing’s due at that moment in your day.';
  static const allMarked = 'They’re all marked already.';
  static String marked(int n, String meal, String status) =>
      '${n == 1 ? '1 medicine' : '$n medicines'} at $meal marked ${status == 'skipped' ? 'skipped' : 'taken'}.';
  static const openMedicines = 'Your medicines';
  static String booked(int token, String time) => 'Booked. Token $token at $time.';
  static const openToken = 'Open your token';
  static String moved(String when) => 'Moved to $when.';
  static const cancelled = 'Cancelled. The token is free for someone else.';
  static const remembered = 'Saved to its memory. You can forget it any time in You.';
  static String switched(bool on) => on ? 'Turned on.' : 'Turned off.';
  static const failed = 'That didn’t go through. Check your connection, then try again.';
  static String refused(String word) => switch (word) {
    'token_taken' || 'time_taken' => 'Someone just took that token. Ask again for the next one.',
    'already_remembered' => 'It already remembers that.',
    'memory_full' => 'Its memory is full. Forget something in You first.',
    'too_soon' || 'too_late' => 'That time can’t be booked any more. Ask again for another.',
    _ => failed,
  };

  /// AI4-02: the token went while the yes was on its way; the next one is offered, never taken on its own.
  static const takenNext = 'Someone just took that token. Here’s the next free one. Book it?';
  static String rememberTitle(String fact) => 'Remember: “$fact”';
  static String autoTitle(AutoKind k, bool on, String? person) =>
      '${on ? 'Turn on' : 'Turn off'}: ${k.label.toLowerCase()}${person == null ? '' : ' for ${person.split(' ').first}'}';
  static const meals = {Slot.morning: 'breakfast', Slot.afternoon: 'lunch', Slot.night: 'dinner'};
}

/// What a person's own word for someone points at, from the people she manages: their first name, or a word for how
/// they're related ("Ba", "nani", "my mother") when only one person is related that way.
Person? personFor(String? who, List<Person> people) {
  if (who == null) return null;
  final w = ' ${who.toLowerCase().replaceAll(RegExp(r"[^a-z\s]"), ' ')} ';
  for (final p in people) {
    final first = p.name.split(' ').first.toLowerCase();
    if (first.length > 1 && w.contains(' $first ')) return p;
  }
  const words = {
    'grandmother': ['ba', 'dadi', 'nani', 'grandma', 'grandmother', 'granny', 'aaji', 'ammamma'],
    'grandfather': ['dada', 'nana', 'grandpa', 'grandfather', 'bapuji', 'ajoba'],
    'mother': ['mother', 'mom', 'mum', 'mummy', 'mumma', 'maa', 'ma', 'amma', 'aai'],
    'father': ['father', 'dad', 'papa', 'pappa', 'pitaji', 'baba', 'appa'],
    'child': ['son', 'daughter', 'kid', 'child', 'beta', 'beti', 'baby'],
    'partner': ['husband', 'wife', 'partner'],
    'sibling': ['brother', 'sister', 'bhai', 'didi', 'behen', 'bro', 'sis'],
  };
  for (final e in words.entries) {
    if (e.value.any((x) => w.contains(' $x '))) {
      final related = people.where((p) => p.relation == e.key).toList();
      if (related.length == 1) return related.first;
    }
  }
  return null;
}

/// Whether a token's time falls in the part of the day she asked for (India time).
bool inPart(DateTime t, String? part) {
  final h = ist(t).hour;
  return switch (part) {
    'morning' => h < 12,
    'afternoon' => h >= 12 && h < 17,
    'evening' => h >= 17,
    _ => true,
  };
}

/// Plans one step. Reads (places, tokens, visits, medicines) happen here; nothing is written until [Proposal.run].
class Agent {
  Agent({required this.book, required this.meds, required this.companion, required this.now, this.readCare = true});
  final BookService book;
  final MedsService meds;
  final CompanionService companion;
  final DateTime Function() now;
  final bool readCare;

  Future<Proposal?> propose(AgentPlan p) async {
    try {
      return switch (p.intent) {
        'find_care' || 'book' => await _care(p),
        'move_visit' || 'cancel_visit' => await _visit(p),
        'mark_dose' => await _dose(p),
        'remember' when p.fact != null => _remember(p.fact!),
        'automation' => await _automation(p),
        'open' => _open(p),
        _ => null,
      };
    } catch (_) {
      return Proposal(intent: p.intent, title: AgentCopy.failed);
    }
  }

  /// Keeps the step in the log with whose it was, what it touched and why it failed (DID-01 … DID-03); the log's id, so
  /// the card's Undo runs on the server. An undo the card did itself is kept the older way.
  Future<String?> log(Proposal p, String outcome, [AgentOutcome? o]) {
    final summary = p.summary.length > 200 ? '${p.summary.substring(0, 197)}…' : p.summary;
    if (outcome == 'undone') return companion.log(p.intent, summary, outcome).then((_) => null);
    final why = o?.reason;
    return companion.logStep(
      intent: p.intent,
      summary: summary,
      outcome: outcome,
      personId: p.personId,
      refKind: o?.ref?.kind,
      refIds: o?.ref?.ids ?? const [],
      reason: outcome != 'failed' ? null : (why != null && RegExp(r'^[a-z_]{2,40}$').hasMatch(why) ? why : 'failed'),
    );
  }

  // ---- find and book --------------------------------------------------------------------------
  Future<Proposal> _care(AgentPlan p) async {
    final kind = Department.of(p.kind);
    final people = p.who == null ? const <Person>[] : await book.people();
    final person = personFor(p.who, people);
    if (p.who != null && person == null) {
      return Proposal(intent: p.intent, title: AgentCopy.whoUnknown(p.who!), link: const AgentLink('Care', '/care'));
    }
    final places = await book.places(department: kind, query: p.doctor);
    final label = (kind ?? Department.general).label;
    if (places.isEmpty) {
      return Proposal(intent: p.intent, title: AgentCopy.kindNear(label), note: AgentCopy.noneOfKind);
    }
    final all = AgentLink(AgentCopy.seeAll, '/find/places', kind);
    if (p.intent == 'find_care') {
      final sorted = [...places]..sort((a, b) => _soonest(a).compareTo(_soonest(b)));
      return Proposal(
        intent: 'find_care',
        title: AgentCopy.kindNear(label),
        lines: [
          for (final pl in sorted.take(3))
            '${pl.info.name} · ${BookCopy.feeRange(pl.feeMin, pl.feeMax)}'
                '${pl.doctors.isEmpty || pl.doctors.first.nextFree == null ? '' : ' · next token ${BookCopy.when(pl.doctors.first.nextFree!.at, now())}'}',
        ],
        link: all,
      );
    }
    // book: the first free token on the day and part she asked for, at least 15 minutes ahead
    final day = p.day ?? istDay(now());
    final earliest = now().add(const Duration(minutes: 15));
    for (final pl in places) {
      for (final d in pl.doctors) {
        if (kind != null && d.department != kind) continue;
        final ts = await book.tokens(d.id, day);
        for (final t in ts) {
          if (!t.free || t.at.isBefore(earliest) || !inPart(t.at, p.part)) continue;
          return Proposal(
            intent: 'book',
            title: 'Token ${t.token} with ${d.fullName}',
            lines: [
              BookCopy.when(t.at, now()),
              '${pl.info.name}, ${pl.info.city}',
              AgentCopy.paidAtDesk(d.feeRupees),
              if (person != null) AgentCopy.forWhom(person.name),
            ],
            yes: AgentCopy.bookIt,
            link: all,
            personId: person?.id,
            run: () async {
              final r = await book.book(doctorId: d.id, startsAt: t.at, personId: person?.id);
              return switch (r) {
                BookDone(:final visit) => AgentOutcome(
                  ok: true,
                  text: AgentCopy.booked(visit.token, BookCopy.time(visit.startsAt)),
                  link: AgentLink(AgentCopy.openToken, '/care/visit', visit),
                  ref: AgentRef('visit', [visit.id]),
                ),
                BookRefused(word: 'time_taken' || 'token_taken') => await () async {
                  final again = await _care(p);
                  return AgentOutcome(
                    ok: false,
                    text: again.run == null ? AgentCopy.refused('time_taken') : AgentCopy.takenNext,
                    next: again.run == null ? null : again,
                    ref: AgentRef('doctor', [d.id]),
                    reason: 'time_taken',
                  );
                }(),
                BookRefused(:final word) => AgentOutcome(
                  ok: false,
                  text: AgentCopy.refused(word),
                  ref: AgentRef('doctor', [d.id]),
                  reason: word,
                ),
              };
            },
          );
        }
      }
    }
    final when = '${BookCopy.dayInLine(day, now())}${p.part == null ? '' : ' ${p.part}'}';
    return Proposal(intent: 'book', title: AgentCopy.kindNear(label), note: AgentCopy.noToken(when), link: all);
  }

  DateTime _soonest(Place p) => p.doctors
      .map((d) => d.nextFree?.at)
      .whereType<DateTime>()
      .fold(DateTime.utc(2100), (a, b) => b.isBefore(a) ? b : a);

  // ---- move and cancel ------------------------------------------------------------------------
  Future<Proposal> _visit(AgentPlan p) async {
    if (!readCare) {
      return Proposal(
        intent: p.intent,
        title: AgentCopy.careOff,
        link: const AgentLink(AgentCopy.openSettings, '/you/ai'),
      );
    }
    final coming = (await book.visits()).where((v) => v.upcoming(now())).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    if (coming.isEmpty) return Proposal(intent: p.intent, title: AgentCopy.noVisit);
    var pick = coming;
    if (p.doctor != null) {
      final w = p.doctor!.toLowerCase().replaceAll(RegExp(r'\bdr\.?\s*'), '').trim();
      pick = coming.where((v) => v.doctor.fullName.toLowerCase().contains(w.split(' ').first)).toList();
    } else if (p.who != null) {
      final person = personFor(p.who, await book.people());
      pick = coming.where((v) => person != null && v.personId == person.id).toList();
    }
    if (pick.length != 1) {
      return Proposal(
        intent: p.intent,
        title: pick.isEmpty ? AgentCopy.noVisit : AgentCopy.whichVisit,
        link: const AgentLink('Care', '/care'),
      );
    }
    final v = pick.single;
    final lines = [
      '${BookCopy.when(v.startsAt, now())} · ${v.place.name}',
      if (!v.forSelf) AgentCopy.forWhom(v.visitorName),
    ];
    if (p.intent == 'cancel_visit') {
      return Proposal(
        intent: 'cancel_visit',
        title: 'Cancel token ${v.token} with ${v.doctor.fullName}',
        lines: lines,
        yes: AgentCopy.cancelIt,
        run: () async {
          final r = await book.cancel(v.id);
          return r is BookDone
              ? const AgentOutcome(ok: true, text: AgentCopy.cancelled)
              : AgentOutcome(ok: false, text: AgentCopy.refused((r as BookRefused).word));
        },
      );
    }
    final day = p.day ?? istDay(v.startsAt);
    final earliest = now().add(const Duration(minutes: 15));
    for (final t in await book.tokens(v.doctor.id, day)) {
      if (!t.free || t.at.isBefore(earliest) || !inPart(t.at, p.part) || t.at == v.startsAt) continue;
      return Proposal(
        intent: 'move_visit',
        title: 'Move token ${v.token} with ${v.doctor.fullName}',
        lines: [
          'From ${BookCopy.when(v.startsAt, now())}',
          'To ${BookCopy.when(t.at, now())}, token ${t.token}',
          if (!v.forSelf) AgentCopy.forWhom(v.visitorName),
        ],
        yes: AgentCopy.moveIt,
        run: () async {
          final r = await book.move(v.id, t.at);
          return switch (r) {
            BookDone(:final visit) => AgentOutcome(
              ok: true,
              text: AgentCopy.moved(BookCopy.when(visit.startsAt, now())),
              link: AgentLink(AgentCopy.openToken, '/care/visit', visit),
            ),
            BookRefused(:final word) => AgentOutcome(ok: false, text: AgentCopy.refused(word)),
          };
        },
      );
    }
    return Proposal(
      intent: 'move_visit',
      title: 'Move token ${v.token} with ${v.doctor.fullName}',
      note: AgentCopy.noToken(BookCopy.dayInLine(day, now())),
      link: AgentLink(AgentCopy.pickTime, '/care/visit', v),
    );
  }

  // ---- marking a dose (done at once, with Undo) ------------------------------------------------
  Future<Proposal> _dose(AgentPlan p) async {
    if (!readCare) {
      return Proposal(
        intent: 'mark_dose',
        title: AgentCopy.careOff,
        link: const AgentLink(AgentCopy.openSettings, '/you/ai'),
      );
    }
    final people = p.who == null ? const <Person>[] : await book.people();
    final person = personFor(p.who, people);
    if (p.who != null && person == null) {
      return Proposal(intent: 'mark_dose', title: AgentCopy.whoUnknown(p.who!));
    }
    final v = await meds.view(personId: person?.id);
    final today = istDay(now());
    final ms = momentsOn(v, today, now());
    final slot = switch (p.moment) {
      'breakfast' => Slot.morning,
      'lunch' => Slot.afternoon,
      'dinner' => Slot.night,
      _ => focusOf(ms)?.slot,
    };
    final m = ms.where((x) => x.slot == slot).firstOrNull;
    final link = AgentLink(AgentCopy.openMedicines, '/care/medicines', person?.id);
    if (m == null) return Proposal(intent: 'mark_dose', title: AgentCopy.noMeds, link: link);
    final word = p.medicine?.toLowerCase().split(' ').first;
    final open = [
      for (final (med, dose) in m.meds)
        if ((word == null || med.item.name.toLowerCase().contains(word)) &&
            (dose == null || dose.status == DoseStatus.later))
          med,
    ];
    final meal = AgentCopy.meals[m.slot]!;
    if (open.isEmpty) return Proposal(intent: 'mark_dose', title: AgentCopy.allMarked, link: link);
    final status = p.status == 'skipped' ? DoseStatus.skipped : DoseStatus.taken;
    final ids = <String>[];
    for (final med in open) {
      final r = await meds.log(med.key, today, m.slot, status);
      if (r.dose != null) ids.add(r.dose!.id);
    }
    final title = AgentCopy.marked(ids.length, meal, status.name);
    return Proposal(
      intent: 'mark_dose',
      title: title,
      lines: [for (final med in open) med.item.name, if (person != null) AgentCopy.forWhom(person.name)],
      personId: person?.id,
      done: AgentOutcome(
        ok: ids.isNotEmpty,
        text: ids.isEmpty ? AgentCopy.failed : title,
        link: link,
        ref: ids.isEmpty ? null : AgentRef('doses', ids),
        reason: ids.isEmpty ? 'failed' : null,
        undo: ids.isEmpty
            ? null
            : () async {
                String? last;
                for (final id in ids) {
                  last = await meds.undo(id) ?? last;
                }
                return last;
              },
      ),
    );
  }

  // ---- memory, automations, opening a place ----------------------------------------------------
  Proposal _remember(String fact) => Proposal(
    intent: 'remember',
    title: AgentCopy.rememberTitle(fact),
    yes: AgentCopy.rememberIt,
    run: () async {
      final r = await companion.remember(fact);
      return r.fact != null
          ? const AgentOutcome(ok: true, text: AgentCopy.remembered, link: AgentLink('See its memory', '/you/ai'))
          : AgentOutcome(ok: false, text: AgentCopy.refused(r.word ?? 'failed'));
    },
  );

  Future<Proposal?> _automation(AgentPlan p) async {
    final kind = AutoKind.of(p.automation);
    if (kind == null || p.enabled == null) return null;
    final people = p.who == null ? const <Person>[] : await book.people();
    final person = personFor(p.who, people);
    if (p.who != null && person == null) {
      return Proposal(intent: 'automation', title: AgentCopy.whoUnknown(p.who!));
    }
    return Proposal(
      intent: 'automation',
      title: AgentCopy.autoTitle(kind, p.enabled!, person?.name),
      lines: [kind.line],
      yes: AgentCopy.switchIt(p.enabled!),
      run: () async {
        final w = await companion.setAutomation(kind, p.enabled!, personId: person?.id);
        return w == null
            ? AgentOutcome(
                ok: true,
                text: AgentCopy.switched(p.enabled!),
                link: const AgentLink(CompanionCopy.settingsLink, '/you/ai'),
              )
            : AgentOutcome(ok: false, text: AgentCopy.refused(w));
      },
    );
  }

  Proposal? _open(AgentPlan p) {
    final link = switch (p.place) {
      'medicines' => const AgentLink(AgentCopy.openMedicines, '/care/medicines'),
      'care' => const AgentLink('Open Care', '/care'),
      'card' => const AgentLink('Open your card', '/my-card'),
      'you' => const AgentLink('Open You', '/you'),
      'her_space' => const AgentLink('Open her space', '/her-space'),
      'automations' => const AgentLink(CompanionCopy.settingsLink, '/you/ai'),
      'sos' => const AgentLink('Open SOS', 'sos'),
      _ => null,
    };
    return link == null ? null : Proposal(intent: 'open', title: link.label, link: link);
  }
}
