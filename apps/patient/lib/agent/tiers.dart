// Autonomy, risk and the yes (deep 19 §14; deep 00 §3). Every action has a tier; the tier, the person's own settings
// (AP: Off / Ask first / Allowed), their age and who it's for decide whether it runs, asks, waits for a parent, or never
// happens. Clinical things are never the agent's.

/// Everything the agent could do.
enum Act {
  // 0: read and prepare
  rank,
  find,
  draft,
  hold,
  putTogether,
  // 1: yours, easy to undo
  markDose,
  remind,
  calendar,
  // 2: involves others, can be undone (by AP)
  readRecords,
  book,
  move,
  cancelFree,
  askPapers,
  callFam,
  // 3: shares or speaks to others (always asks)
  share,
  sendRx,
  messageDoctor,
  callClinic,
  // 4: money (always asks, then UPI's own check)
  pay,
  order,
  cancelWithFee,
  // 5: clinical or forever (never the agent)
  writeMedicine,
  changeDose,
  diagnose,
  deleteRecords,
  sign,
}

/// The rows of AP, what your assistant may do.
enum Job { read, book, pay, message, call }

/// AP's three levels.
enum Level { off, askFirst, allowed }

/// What happens with one action.
enum Verdict {
  /// It does it, logged, with Undo where it can be undone.
  run,

  /// A plan card: Yes / Not now.
  ask,

  /// A teen's step that needs their parent's okay first (G11).
  needsParent,

  /// Never: it's switched off, it's clinical, or the person it's for hasn't agreed.
  never,
}

abstract final class Tiers {
  static int of(Act a) => switch (a) {
    Act.rank || Act.find || Act.draft || Act.hold || Act.putTogether => 0,
    Act.markDose || Act.remind || Act.calendar => 1,
    Act.readRecords || Act.book || Act.move || Act.cancelFree || Act.askPapers || Act.callFam => 2,
    Act.share || Act.sendRx || Act.messageDoctor || Act.callClinic => 3,
    Act.pay || Act.order || Act.cancelWithFee => 4,
    Act.writeMedicine || Act.changeDose || Act.diagnose || Act.deleteRecords || Act.sign => 5,
  };

  /// The AP row an action belongs to, where it has one.
  static Job? job(Act a) => switch (a) {
    Act.readRecords || Act.askPapers || Act.share => Job.read,
    Act.book || Act.move || Act.cancelFree => Job.book,
    Act.pay || Act.order || Act.cancelWithFee => Job.pay,
    Act.messageDoctor => Job.message,
    Act.callFam => Job.call,
    _ => null,
  };

  /// AP's starting point: everything at Ask first (AP).
  static const askFirstEverywhere = {
    Job.read: Level.askFirst,
    Job.book: Level.askFirst,
    Job.pay: Level.askFirst,
    Job.message: Level.askFirst,
    Job.call: Level.askFirst,
  };

  /// Decides [a]. [levels]: the person's AP (for someone they look after, the manager's AP). [teen]: 13–17.
  /// [parentOkay]: the teen's parent said yes (G11). [scheduled]: a job the person set to repeat (it runs tiers 0–2
  /// without asking each time, never 3–4). [agreed]: the person it's for agreed to this (Ba's own choices, FM).
  static Verdict decide(
    Act a, {
    Map<Job, Level> levels = askFirstEverywhere,
    bool teen = false,
    bool parentOkay = false,
    bool scheduled = false,
    bool agreed = true,
  }) {
    if (!agreed) return Verdict.never;
    final tier = of(a);
    final level = switch (job(a)) {
      final j? => levels[j] ?? Level.askFirst,
      null => Level.askFirst,
    };
    switch (tier) {
      case 0:
      case 1:
        return Verdict.run;
      case 2:
        if (level == Level.off) return Verdict.never;
        // A teen books, moves and asks at Ask first at most (AP-01).
        if (teen) return Verdict.ask;
        if (scheduled || level == Level.allowed) return Verdict.run;
        return Verdict.ask;
      case 3:
      case 4:
        // Messaging a doctor is never Allowed (AP), and money and sharing always ask, whatever the settings.
        if (level == Level.off) return Verdict.never;
        if (teen && !parentOkay) return Verdict.needsParent;
        return Verdict.ask;
      default:
        return Verdict.never;
    }
  }
}
