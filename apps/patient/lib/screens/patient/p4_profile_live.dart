// Profile on the account (PF1 →, when a LiveWorld carries `you`): the person as the account knows them, the medical ID
// kept on this phone, your rules and the two optional uses, which nudges may come, the look, the assistant and what it
// remembers, download it all, delete, and sign out. Nothing here is a sample: what isn't known is said so.

part of 'p4_profile.dart';

/// Picks the live page in the real app, the drawn one in the atlas.
Widget _you(BuildContext context, Widget live, Widget drawn) => LiveWorld.maybeOf(context)?.you != null ? live : drawn;

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "21 December 2026", India's calendar.
String _day(DateTime t) {
  final d = indiaTime(t);
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "November 2026", India's calendar.
String _month(DateTime t) {
  final d = indiaTime(t);
  return '${_months[d.month - 1]} ${d.year}';
}

/// The gender as the server keeps it, in the words people chose it by.
String genderWords(String g) => switch (g) {
  'woman' => 'Woman',
  'man' => 'Man',
  'another' => 'Transgender',
  'undisclosed' => 'I’d rather not say',
  _ => 'Not set',
};

/// Reads the account for a page and keeps the last good read (cache-first): shown at once, read again behind it.
mixin _YouRead<T extends StatefulWidget> on State<T> {
  YouData? data;
  var unreachable = false;

  LiveYou get live => LiveWorld.read(context)!.you!;

  void startRead() {
    data = live.kept;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(read()));
  }

  Future<void> read() async {
    final d = await live.service.load();
    if (!mounted) return;
    setState(() {
      if (d != null) {
        data = d;
        live.kept = d;
      }
      unreachable = d == null;
    });
  }
}

const _cantReach = 'Can’t reach ApneDoctors. Showing what was read last.';
const _neverRead = 'Can’t reach ApneDoctors right now. Try again in a moment.';

// -------------------------------------------------------------------------------------------------------------- PF1

class LiveProfilePage extends StatefulWidget {
  const LiveProfilePage({super.key});

  @override
  State<LiveProfilePage> createState() => _LiveProfilePageState();
}

class _LiveProfilePageState extends State<LiveProfilePage> with _YouRead {
  var _reviewer = false;
  var _caseManager = false;
  String? _plan;

  @override
  void initState() {
    super.initState();
    startRead();
    // a member wears the plan's badge beside their name (Porcelain: the champagne capsule in Profile)
    _plan = live.aiUseKept?.plan;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final u = await live.companion.aiUse();
        if (!mounted) return;
        live.aiUseKept = u;
        setState(() => _plan = u.plan);
      } catch (_) {}
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final yes = await live.reviewer();
      if (mounted && yes) setState(() => _reviewer = true);
    });
    // a case manager for care from abroad (added by the team in SQL) sees their desk here
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final abroad = LiveWorld.read(context)?.abroad;
      if (abroad == null) return;
      final r = await abroad.service.cmCases();
      if (!mounted || r.value == null) return;
      abroad.board = r.value;
      setState(() => _caseManager = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final world = LiveWorld.maybeOf(context)!;
    final me = world.me;
    final card = world.you!.card();
    final since = data?.since;
    final line = [if (me.phone.isNotEmpty) me.phone, if (since != null) 'here since ${_month(since)}'].join(' · ');
    final name = me.name.trim().isEmpty ? 'You' : me.name.trim();
    return DetailScaffold(
      title: name,
      hero: Row(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [PorcelainKind.fam.palette(c).fill, PorcelainKind.later.palette(c).fill],
              ),
            ),
            alignment: Alignment.center,
            child: Text(name.characters.first.toUpperCase(), style: PorcelainText.display.copyWith(color: c.ink)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Stacked([
              Txt.sub(line.isEmpty ? 'Signed in on this phone' : line, muted: true),
              if (AiPlanCopy.name[_plan] case final plan?)
                Pressable(onTap: () => to(context, 'PL5'), child: MemberBadge(plan)),
            ], gap: 8),
          ),
        ],
      ),
      sections: [
        PorcelainCard(
          onTap: () => to(context, 'PF7'),
          child: Row(
            children: [
              const IconCircle(glyph: RisoGlyph.drop, kind: PorcelainKind.now),
              const SizedBox(width: 12),
              Expanded(
                child: Txt.row(
                  card == null
                      ? 'Your medical ID · not on this phone yet'
                      : 'Your medical ID${card.blood == null ? '' : ' · ${card.blood!.server}'}',
                ),
              ),
            ],
          ),
        ),
        _group('You', [
          (RisoGlyph.idcard, 'Personal and health details', null, 'PF2'),
          (RisoGlyph.pin, 'Where you live', 'India, or care in India from abroad', 'AB0'),
          (RisoGlyph.patients, 'Switch account', 'Sign out, or another account', 'PS2'),
        ], context),
        _group('Privacy', [
          (RisoGlyph.lock, 'Privacy and data', null, 'PF3'),
          (RisoGlyph.lock, 'App lock', 'Switches on soon', 'PS5'),
          (RisoGlyph.records, 'Export and delete', null, 'PF8'),
        ], context),
        _group('The app', [
          (RisoGlyph.bell, 'Notifications', null, 'PF4'),
          (RisoGlyph.bell, YouCopy.remindersLink, 'What this phone will remind you of', 'REMINDERS'),
          (RisoGlyph.sun, 'Appearance and accessibility', null, 'PF5'),
          (RisoGlyph.chat, 'AI settings', null, 'PF6'),
        ], context),
        if (_reviewer || _caseManager)
          _group('For the team', [
            if (_reviewer) (RisoGlyph.patients, 'The trust console', 'Approvals, grievances, holds and safety', 'TS10'),
            if (_caseManager) (RisoGlyph.records, 'Cases from abroad', 'The people whose trips you look after', 'TS16'),
          ], context),
        _group('Plan and money', [
          (RisoGlyph.rupee, 'Money, connected, help', null, 'PF1b'),
          (RisoGlyph.ticket, 'Plans', 'Free', 'PL1'),
        ], context),
        _group('Help', [
          (RisoGlyph.chat, 'Help from a person', 'Switches on soon', 'PS6'),
          (RisoGlyph.records, 'Grievance officer', null, 'PS7'),
          (RisoGlyph.records, 'Terms and privacy', null, 'PS8'),
        ], context),
        if (unreachable) Txt.sub(data == null ? _neverRead : _cantReach, muted: true),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PF2

class LiveProfileDetailsPage extends StatelessWidget {
  const LiveProfileDetailsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = LiveWorld.maybeOf(context)!.me;
    // her space for women, your space for Something else and I'd rather not say; a man has no space of his own
    // (founder, 2026-12-27): the ordinary app is his
    final (space, spaceId) = switch (me.gender) {
      'woman' => ('Her space', 'H1'),
      'man' => (null, null),
      _ => ('Your space', 'HIS'),
    };
    return DetailScaffold(
      title: 'Personal and health details',
      sections: [
        ListRow(title: 'Name', subtitle: me.name.trim().isEmpty ? 'Not set' : me.name.trim(), chevron: false),
        ListRow(title: 'Greeted as', subtitle: me.first.isEmpty ? 'Not set' : me.first, chevron: false),
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.lock),
          title: 'Born',
          subtitle: me.born.isEmpty ? 'Not on this phone' : '${me.born} · it can’t change here; wrong? Write to us',
          onTap: () => to(context, 'PS7'),
        ),
        ListRow(title: 'Gender', subtitle: genderWords(me.gender), chevron: false),
        if (space != null && spaceId != null)
          ListRow(title: 'Your space', subtitle: space, onTap: () => to(context, spaceId)),
        ListRow(
          title: 'Your medical ID',
          subtitle: 'Blood group, allergies, what a doctor told you, who to call',
          onTap: () => to(context, 'PF7'),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PF3

class LiveProfilePrivacyPage extends StatefulWidget {
  const LiveProfilePrivacyPage({super.key});

  @override
  State<LiveProfilePrivacyPage> createState() => _LiveProfilePrivacyPageState();
}

class _LiveProfilePrivacyPageState extends State<LiveProfilePrivacyPage> with _YouRead {
  final _saving = <String>{};
  String? _note;

  @override
  void initState() {
    super.initState();
    startRead();
  }

  Future<void> _set(String purpose, bool on) async {
    final d = data;
    if (d == null || _saving.contains(purpose)) return; // one save at a time (YOU-12)
    if (on && d.teenWaiting) {
      setState(() => _note = YouCopy.parentFirst); // YOU-05
      return;
    }
    setState(() {
      _saving.add(purpose);
      _note = null;
      data = purpose == 'improve' ? d.copyWith(improve: on) : d.copyWith(research: on);
    });
    final r = await live.service.setUse(purpose, on);
    if (!mounted) return;
    setState(() {
      _saving.remove(purpose);
      if (r == YouSave.saved) {
        live.kept = data;
      } else {
        data = d; // back as it was (YOU-04)
        _note = r == YouSave.parentFirst ? YouCopy.parentFirst : YouCopy.notSaved;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final care = d?.careSince;
    return DetailScaffold(
      title: 'Privacy and data',
      hero: const Txt.sub('Your data is never sold or used for ads.', muted: true),
      sections: [
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.records),
          title: YouCopy.rules,
          subtitle: care == null ? YouCopy.careUnknown : 'You agreed on ${_day(care)}',
          onTap: () => to(context, 'PS8'),
        ),
        if (d != null) ...[
          ToggleRow(
            YouCopy.improve,
            subtitle: YouCopy.improveSub,
            on: d.improve,
            onChanged: _saving.contains('improve') ? null : (v) => unawaited(_set('improve', v)),
          ),
          ToggleRow(
            YouCopy.research,
            subtitle: YouCopy.researchSub,
            on: d.research,
            onChanged: _saving.contains('research') ? null : (v) => unawaited(_set('research', v)),
          ),
        ],
        if (_note case final n?) Txt.sub(n),
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.search),
          title: YouCopy.whoLooked,
          subtitle: 'Each look at what you share in fam is in Fam’s who looked',
          onTap: () => to(context, 'FAMHOME'),
        ),
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.idcard),
          title: 'Your data rights',
          subtitle: 'See it, correct it, download it, erase it',
          onTap: () => to(context, 'PF8'),
        ),
        if (unreachable) Txt.sub(d == null ? _neverRead : _cantReach, muted: true),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PF4

class LiveProfileNotifyPage extends StatefulWidget {
  const LiveProfileNotifyPage({super.key});

  @override
  State<LiveProfileNotifyPage> createState() => _LiveProfileNotifyPageState();
}

class _LiveProfileNotifyPageState extends State<LiveProfileNotifyPage> with _YouRead {
  var _saving = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    startRead();
  }

  Future<void> _save(NotifyChoices next) async {
    final d = data;
    if (d == null || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
      data = d.copyWith(notify: next);
    });
    final r = await live.service.saveNotify(next, osAllowed: d.osAllowed);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r == YouSave.saved) {
        live.kept = data;
      } else {
        data = d;
        _note = YouCopy.notSaved;
      }
    });
  }

  NotifyChoices _with(NotifyChoices n, NotifyKind k, bool on) => NotifyChoices(
    visits: k == NotifyKind.visits ? on : n.visits,
    medicines: k == NotifyKind.medicines ? on : n.medicines,
    family: k == NotifyKind.family ? on : n.family,
    handled: k == NotifyKind.handled ? on : n.handled,
    quietNights: n.quietNights,
  );

  @override
  Widget build(BuildContext context) {
    final d = data;
    final n = d?.notify ?? const NotifyChoices();
    return DetailScaffold(
      title: 'Notifications',
      hero: const Txt.sub(
        'The lock screen never says what’s private: no medicine, doctor or place by name.',
        muted: true,
      ),
      sections: [
        const ToggleRow(
          'SOS and safety',
          subtitle: 'Calling 112 and your people never waits on a setting.',
          on: true,
          glyph: RisoGlyph.bell,
        ),
        if (d != null) ...[
          for (final k in NotifyKind.values)
            ToggleRow(k.label, on: n.allows(k), onChanged: _saving ? null : (v) => unawaited(_save(_with(n, k, v)))),
          ToggleRow(
            YouCopy.quiet,
            subtitle: YouCopy.quietWhy,
            on: n.quietNights,
            onChanged: _saving
                ? null
                : (v) => unawaited(
                    _save(
                      NotifyChoices(
                        visits: n.visits,
                        medicines: n.medicines,
                        family: n.family,
                        handled: n.handled,
                        quietNights: v,
                      ),
                    ),
                  ),
          ),
        ],
        if (_note case final note?) Txt.sub(note),
        const Txt.sub(YouCopy.phoneDecides, muted: true),
        if (unreachable) Txt.sub(d == null ? _neverRead : _cantReach, muted: true),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PF5

class LiveProfileLookPage extends StatefulWidget {
  const LiveProfileLookPage({super.key});

  @override
  State<LiveProfileLookPage> createState() => _LiveProfileLookPageState();
}

class _LiveProfileLookPageState extends State<LiveProfileLookPage> {
  LiveYou get _live => LiveWorld.read(context)!.you!;

  @override
  Widget build(BuildContext context) {
    final you = LiveWorld.maybeOf(context)!.you!;
    final mode = you.look();
    return DetailScaffold(
      title: 'Appearance and accessibility',
      sections: [
        Section(
          'Look',
          child: Row(
            children: [
              for (final (m, label) in const [('day', 'Day'), ('night', 'Night'), ('auto', 'Auto')]) ...[
                Expanded(
                  child: CapsuleButton(
                    label: label,
                    tone: mode == m ? CapsuleTone.ink : CapsuleTone.white,
                    expand: true,
                    onPressed: () async {
                      await _live.setLook(m);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                if (m != 'auto') const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const Txt.sub('Auto follows your phone. Kept on this phone.', muted: true),
        const SizedBox(height: 12),
        const ListRow(title: 'Large text', subtitle: 'Follows your phone’s text size', chevron: false),
        // W6: three big cards and nothing else, for someone who wants it simple
        ListRow(
          title: 'Simple home',
          subtitle: 'Your next medicine, your next visit and who to call, in big type',
          onTap: () => to(context, 'W6'),
        ),
        ToggleRow(
          'Reduce motion',
          subtitle: 'Stops every moving part. Your phone’s own setting does too.',
          on: you.reduceMotion(),
          onChanged: (v) async {
            await _live.setReduceMotion(v);
            if (mounted) setState(() {});
          },
        ),
        const ListRow(
          title: 'Screen reader',
          subtitle: 'Every screen is labelled for TalkBack and VoiceOver',
          chevron: false,
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------------------------------------- PF6, REMEMBER

/// Reads the assistant's settings and memory, keeping the last good read.
mixin _CompanionRead<T extends StatefulWidget> on State<T> {
  CompanionView? view;
  var unreachable = false;

  LiveYou get live => LiveWorld.read(context)!.you!;

  void startRead() {
    view = live.companionKept;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(read()));
  }

  Future<void> read() async {
    try {
      final v = await live.companion.view();
      if (!mounted) return;
      setState(() {
        view = v;
        live.companionKept = v;
        unreachable = false;
      });
    } catch (_) {
      if (mounted) setState(() => unreachable = true);
    }
  }
}

class LiveProfileAiPage extends StatefulWidget {
  const LiveProfileAiPage({super.key});

  @override
  State<LiveProfileAiPage> createState() => _LiveProfileAiPageState();
}

class _LiveProfileAiPageState extends State<LiveProfileAiPage> with _CompanionRead {
  var _saving = false;
  String? _note;
  AiUse? _use;

  @override
  void initState() {
    super.initState();
    startRead();
    _use = live.aiUseKept;
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_readUse()));
  }

  /// Your plan and how much of its limits is used, read each time the page opens (the last read kept).
  Future<void> _readUse() async {
    try {
      final u = await live.companion.aiUse();
      if (!mounted) return;
      setState(() => _use = live.aiUseKept = u);
      if (u.plan == 'family' && u.sharedBy == null) await _readFamily();
    } catch (_) {}
  }

  /// The assistant comes with a paid plan: which one and how much of the 5-hour window and the week is used, as
  /// Anthropic shows it; the model you pick and your credit for extra usage; a Family plan's people. With no plan,
  /// where the plans are.
  List<Widget> _plan(DateTime now) {
    final u = _use;
    if (u == null) return const [];
    if (u.plan == null) {
      return [ListRow(title: AiPlanCopy.comesWith, subtitle: AiPlanCopy.payingSoon, onTap: () => to(context, 'PL1'))];
    }
    final shared = u.sharedBy;
    final family = _family;
    return [
      // the plan as its member card (champagne; Pro's indigo for a doctor), opening Your plan
      MemberCard(
        tier: switch (u.plan) {
          'family' => MemberTier.family,
          'pro' => MemberTier.pro,
          _ => MemberTier.plus,
        },
        compact: true,
        eyebrow: AiPlanCopy.yourPlan,
        title: AiPlanCopy.name[u.plan] ?? AiPlanCopy.yourPlan,
        note: shared == null ? AiPlanCopy.plan(u, now) : AiPlanCopy.sharedPlan(shared),
        detail: shared == null ? null : AiPlanCopy.sharedLine,
        onTap: () => to(context, 'PL5'),
      ),
      ListRow(title: AiPlanCopy.window, subtitle: AiPlanCopy.used(u.session, now), chevron: false),
      ListRow(title: AiPlanCopy.week, subtitle: AiPlanCopy.used(u.week, now), chevron: false),
      if (shared == null && u.plan == 'family' && family != null)
        ListRow(title: AiPlanCopy.peopleOn, subtitle: AiPlanCopy.peopleLine(family), onTap: _people),
      if (shared != null) ListRow(title: AiPlanCopy.leave(shared), subtitle: AiPlanCopy.leaveWhy, onTap: _leave),
      if (u.models.isNotEmpty)
        Section(
          AiPlanCopy.model,
          child: Stacked([
            for (final m in u.models)
              ListRow(
                title: m.label,
                subtitle: m.id == u.model ? 'In use. ${AiPlanCopy.modelLine(m)}' : AiPlanCopy.modelLine(m),
                chevron: false,
                onTap: m.id == u.model || _saving ? null : () => unawaited(_pick(m)),
              ),
          ], gap: 0),
        ),
      ListRow(title: AiPlanCopy.extra, subtitle: AiPlanCopy.extraLine(u.creditRupees), chevron: false),
    ];
  }

  FamilyPlan? _family;

  Future<void> _readFamily() async {
    try {
      final f = await live.companion.familyPlan();
      if (mounted) setState(() => _family = f);
    } catch (_) {}
  }

  Future<void> _pick(AiModel m) async {
    setState(() => _saving = true);
    final wrong = await live.companion.setAiModel(m.id);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _note = wrong == null ? null : YouCopy.notSaved;
    });
    await _readUse();
  }

  Future<void> _leave() async {
    final shared = _use?.sharedBy;
    if (shared == null) return;
    final yes =
        await showPorcelainSheet<bool>(
          context,
          title: AiPlanCopy.leave(shared),
          builder: (context) => Stacked([
            const Txt.sub(AiPlanCopy.leaveWhy),
            CapsuleButton(
              label: AiPlanCopy.leave(shared),
              onPressed: () => Navigator.of(context).pop(true),
              expand: true,
            ),
            CapsuleButton(
              label: 'Not now',
              tone: CapsuleTone.white,
              onPressed: () => Navigator.of(context).pop(false),
              expand: true,
            ),
          ], gap: 12),
        ) ??
        false;
    if (!yes || !mounted) return;
    final wrong = await live.companion.familyPlanLeave();
    if (!mounted) return;
    setState(() => _note = wrong == null ? null : YouCopy.notSaved);
    await _readUse();
  }

  Future<void> _people() async {
    await showPorcelainSheet<void>(
      context,
      title: AiPlanCopy.peopleOn,
      builder: (context) => _FamilyPeople(companion: live.companion, start: _family ?? const FamilyPlan()),
    );
    await _readFamily();
    await _readUse();
  }

  Future<void> _save(AiSettings next) async {
    final v = view;
    if (v == null || _saving) return;
    setState(() {
      _saving = true;
      _note = null;
    });
    final wrong = await live.companion.saveSettings(next);
    if (!mounted) return;
    setState(() => _saving = false);
    if (wrong != null) {
      setState(() => _note = YouCopy.notSaved);
      return;
    }
    await read();
  }

  @override
  Widget build(BuildContext context) {
    final you = LiveWorld.maybeOf(context)!.you!;
    final s = view?.settings;
    return DetailScaffold(
      title: 'AI settings',
      sections: [
        ToggleRow(
          YouCopy.useIt,
          subtitle: YouCopy.useItWhy,
          on: !you.assistantOff(),
          onChanged: (v) async {
            await live.setAssistantOff(!v);
            if (mounted) setState(() {});
          },
        ),
        ..._plan(DateTime.now()),
        if (s != null) ...[
          ToggleRow(
            CompanionCopy.readCare,
            subtitle: CompanionCopy.readCareLine,
            on: s.readCare,
            onChanged: _saving ? null : (v) => unawaited(_save(s.copyWith(readCare: v))),
          ),
          ToggleRow(
            CompanionCopy.useMemory,
            subtitle: CompanionCopy.useMemoryLine,
            on: s.useMemory,
            onChanged: _saving ? null : (v) => unawaited(_save(s.copyWith(useMemory: v))),
          ),
        ],
        const ListRow(
          title: 'Her space',
          subtitle: 'The assistant never reads it. Only you can open it.',
          chevron: false,
        ),
        if (_note case final n?) Txt.sub(n),
        ListRow(title: 'What it remembers', onTap: () => to(context, 'REMEMBER')),
        ListRow(title: 'How our AI works', onTap: () => to(context, 'HOWAI')),
        if (unreachable) Txt.sub(view == null ? _neverRead : _cantReach, muted: true),
      ],
    );
  }
}

class LiveRememberPage extends StatefulWidget {
  const LiveRememberPage({super.key});

  @override
  State<LiveRememberPage> createState() => _LiveRememberPageState();
}

class _LiveRememberPageState extends State<LiveRememberPage> with _CompanionRead {
  final _forgetting = <String>{};
  String? _note;

  @override
  void initState() {
    super.initState();
    startRead();
  }

  Future<void> _forget([String? id]) async {
    final key = id ?? '*';
    if (_forgetting.contains(key)) return;
    setState(() {
      _forgetting.add(key);
      _note = null;
    });
    final wrong = await live.companion.forget(id);
    if (!mounted) return;
    setState(() {
      _forgetting.remove(key);
      if (wrong != null) _note = YouCopy.notSaved;
    });
    if (wrong == null) await read();
  }

  @override
  Widget build(BuildContext context) {
    final facts = view?.memory ?? const <MemoryFact>[];
    return DetailScaffold(
      title: 'What ApneDoctors remembers',
      hero: const Txt.sub('Only what you asked it to remember, with when. Forget any of it.', muted: true),
      sections: [
        if (view != null && facts.isEmpty) const Txt.sub(CompanionCopy.memoryNone, muted: true),
        for (final f in facts)
          ListRow(
            title: f.text,
            subtitle: 'You asked on ${_day(f.at)}',
            trailing: CapsuleButton(
              label: CompanionCopy.forget,
              tone: CapsuleTone.white,
              onPressed: _forgetting.contains(f.id) ? null : () => unawaited(_forget(f.id)),
            ),
            chevron: false,
          ),
        if (_note case final n?) Txt.sub(n),
        if (unreachable) Txt.sub(view == null ? _neverRead : _cantReach, muted: true),
      ],
      action: facts.length > 1
          ? CapsuleButton(
              label: CompanionCopy.forgetAll,
              tone: CapsuleTone.white,
              large: true,
              onPressed: _forgetting.contains('*') ? null : () => unawaited(_forget()),
            )
          : null,
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PF7

class LiveMedicalIdPage extends StatelessWidget {
  const LiveMedicalIdPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final card = LiveWorld.maybeOf(context)!.you!.card();
    if (card == null) {
      return DetailScaffold(
        title: 'Medical ID',
        hero: const Txt.sub(YouCopy.noCardWhy, muted: true),
        sections: const [Txt.sub('Nothing on this phone yet.', muted: true)],
        action: dock(YouCopy.makeCard, () => to(context, 'ID')),
      );
    }
    final first = card.contacts.isEmpty ? null : card.contacts.first;
    return DetailScaffold(
      title: 'Medical ID',
      hero: const Txt.sub(YouCopy.cardWhy, muted: true),
      sections: [
        PorcelainCard(
          child: Stacked([
            Text(card.blood?.server ?? 'Not sure', style: PorcelainText.display.copyWith(color: c.ink)),
            const Txt.caption('Blood group'),
            if (card.allergies.isEmpty)
              const Txt.sub('No allergies on the card', muted: true)
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final a in card.allergies) KindPill(label: a, palette: PorcelainKind.now.palette(c))],
              ),
            for (final w in card.conditions) Txt.sub('“$w”'),
            Txt.sub(
              first == null ? 'Nobody to call on the card yet' : 'Call first: ${first.relation.label} (${first.name})',
              muted: true,
            ),
          ], gap: 8),
        ),
      ],
      action: dock(YouCopy.changeCard, () => to(context, 'ID')),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PF8

class LiveExportDeletePage extends StatefulWidget {
  const LiveExportDeletePage({super.key});

  @override
  State<LiveExportDeletePage> createState() => _LiveExportDeletePageState();
}

class _LiveExportDeletePageState extends State<LiveExportDeletePage> {
  final _confirm = TextEditingController();
  var _asked = false;
  var _exporting = false;
  var _deleting = false;
  DateTime? _deletedOn;
  String? _note;

  LiveYou get _live => LiveWorld.read(context)!.you!;

  @override
  void initState() {
    super.initState();
    _confirm.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _download() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _note = null;
    });
    final doc = await _live.service.export();
    var offered = false;
    if (doc != null) offered = await _live.share(exportFileName(clock.now()), exportBytes(doc));
    if (!mounted) return;
    setState(() {
      _exporting = false;
      if (!offered) _note = YouCopy.downloadFailed;
    });
  }

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _note = null;
    });
    final r = await _live.service.requestDeletion();
    if (!mounted) return;
    setState(() {
      _deleting = false;
      switch (r) {
        case DeletionSet(:final on):
          _deletedOn = on;
        case DeletionRefused(:final word):
          _note = switch (word) {
            'not_ready' => YouCopy.deleteNotReady,
            'on_hold' => YouCopy.deleteOnHold,
            _ => YouCopy.notSaved,
          };
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final on = _deletedOn;
    if (on != null) {
      return DetailScaffold(
        title: 'Set to be deleted',
        hero: Txt.sub('Locked now. Erased on ${_day(on)}.'),
        sections: const [Txt.sub(YouCopy.lockedNow), Txt.sub(YouCopy.changeMind, muted: true)],
        action: dock(YouCopy.okay, () => unawaited(_live.signOut(context))),
      );
    }
    return DetailScaffold(
      title: 'Export and delete',
      sections: [
        ListRow(
          leading: const IconCircle(glyph: RisoGlyph.records),
          title: YouCopy.download,
          subtitle: _exporting ? YouCopy.preparing : YouCopy.downloadWhy,
          onTap: _exporting ? null : () => unawaited(_download()),
        ),
        const SizedBox(height: 16),
        Text(YouCopy.deleteAccount, style: PorcelainText.title.copyWith(color: c.errorDeep)),
        const Txt.sub('${YouCopy.lockedNow} ${YouCopy.erasedIn30}', muted: true),
        const Txt.sub(YouCopy.copyFirst, muted: true),
        if (_asked) ...[
          const SizedBox(height: 12),
          const Txt.sub('Type DELETE to confirm.'),
          PzInput(controller: _confirm, hint: 'DELETE'),
        ],
        if (_note case final n?) Txt.sub(n),
      ],
      action: _asked
          ? dock(
              _deleting ? YouCopy.deleting : YouCopy.confirmDelete,
              _confirm.text.trim().toUpperCase() == 'DELETE' && !_deleting ? () => unawaited(_delete()) : null,
            )
          : CapsuleButton(
              label: YouCopy.deleteAccount,
              tone: CapsuleTone.white,
              large: true,
              onPressed: () => setState(() => _asked = true),
            ),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PS2

class LiveSwitchAccountPage extends StatefulWidget {
  const LiveSwitchAccountPage({super.key});

  @override
  State<LiveSwitchAccountPage> createState() => _LiveSwitchAccountPageState();
}

class _LiveSwitchAccountPageState extends State<LiveSwitchAccountPage> {
  var _busy = false;

  Future<void> _out({bool forget = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    await LiveWorld.read(context)!.you!.signOut(context, forget: forget);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final me = LiveWorld.maybeOf(context)!.me;
    return DetailScaffold(
      title: 'Switch account',
      hero: const Txt.sub(YouCopy.signOutWhy, muted: true),
      sections: [
        ListRow(
          title: me.name.trim().isEmpty ? 'This account' : me.name.trim(),
          subtitle: me.phone.isEmpty ? 'This account' : 'This account · ${me.phone}',
          chevron: false,
        ),
        const SoonCard(
          title: 'Two accounts on one phone',
          line: 'Switching between accounts behind their own unlock switches on soon. Sign out to use another.',
        ),
        const SizedBox(height: 12),
        CapsuleButton(
          label: YouCopy.signOutForget,
          tone: CapsuleTone.white,
          onPressed: _busy ? null : () => unawaited(_out(forget: true)),
        ),
      ],
      action: dock(YouCopy.signOut, _busy ? null : () => unawaited(_out())),
    );
  }
}

// -------------------------------------------------------------------------------------------------------------- PS7

/// PS7: the grievance officer (the legal blanks say they wait), and a grievance or a rights request written here, in
/// your words, on its legal clock: acknowledged within 24 hours and resolved within 15 days (IT Rules, 2021); see,
/// correct, erase or nominate within 90 days (DPDP; a lawyer to confirm). What became of each is shown with the
/// team's answer.
class LiveGrievancePage extends StatefulWidget {
  const LiveGrievancePage({super.key});

  @override
  State<LiveGrievancePage> createState() => _LiveGrievancePageState();
}

class _LiveGrievancePageState extends State<LiveGrievancePage> {
  static bool get _blank => Legal.grievanceEmail.startsWith('[');
  final _words = TextEditingController();
  GrievanceKind _kind = GrievanceKind.grievance;
  List<MyGrievance>? _mine;
  bool _busy = false;
  String? _line;

  LiveTrust? get _trust => LiveWorld.read(context)?.trust;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final got = await _trust?.grievances.mine();
    if (mounted && got != null) setState(() => _mine = got);
  }

  Future<void> _send() async {
    final t = _trust;
    if (t == null || _busy) return;
    setState(() => _busy = true);
    final r = await t.grievances.file(_kind, _words.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _line = switch (r.word) {
        null => 'Sent. The team acknowledges it within 24 hours.',
        'words_short' => 'Write a little more, so the team understands.',
        'too_many_open' => 'You have five open already. The team answers those first.',
        _ => 'Can’t reach ApneDoctors. Try again.',
      };
      if (r.ok) _words.clear();
    });
    if (r.ok) await _read();
  }

  @override
  Widget build(BuildContext context) {
    final typed = _words.text.trim();
    final crisis = typed.isEmpty ? null : screenText(typed);
    return DetailScaffold(
      title: 'Grievances and your data',
      hero: const Txt.sub('Acknowledged within 24 hours, resolved within 15 days (IT Rules, 2021).', muted: true),
      sections: [
        if (_blank)
          const SoonCard(
            title: 'The officer’s name and email',
            line:
                'Go here once the company is registered. You can write to the team below now. In an emergency, '
                'call 112.',
          )
        else ...[
          const ListRow(title: Legal.grievanceOfficer, subtitle: Legal.grievanceEmailShown, chevron: false),
          const SizedBox(height: 12),
          CapsuleButton(
            label: 'Copy the email',
            tone: CapsuleTone.white,
            onPressed: () => unawaited(Clipboard.setData(const ClipboardData(text: Legal.grievanceEmailShown))),
          ),
        ],
        if (_trust != null)
          Section(
            'Write to the team',
            child: Stacked([
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in GrievanceKind.values)
                    CapsuleButton(
                      label: k.label,
                      tone: k == _kind ? CapsuleTone.ink : CapsuleTone.white,
                      onPressed: () => setState(() => _kind = k),
                    ),
                ],
              ),
              Txt.sub(
                _kind == GrievanceKind.grievance
                    ? 'What went wrong, in your words. Only the team reads it.'
                    : 'Your data, your right (DPDP): answered within 90 days.',
                muted: true,
              ),
              PzInput(controller: _words, hint: 'In your words', lines: 4, onChanged: (_) => setState(() {})),
              if (crisis != null)
                PorcelainCard(
                  child: Stacked([
                    Txt.sub(crisis.reply),
                    for (final n in crisis.calls)
                      CapsuleButton(
                        label: 'Call $n',
                        tone: CapsuleTone.sos,
                        expand: true,
                        onPressed: () => unawaited(_trust!.open(Uri(scheme: 'tel', path: n))),
                      ),
                  ], gap: 10),
                ),
              if (_line case final l?) Txt.sub(l),
              CapsuleButton(
                label: 'Send it',
                busy: _busy,
                onPressed: typed.length < 2 ? null : () => unawaited(_send()),
              ),
            ]),
          ),
        if (_mine case final mine? when mine.isNotEmpty)
          Section(
            'What you sent',
            child: Stacked([
              for (final g in mine)
                PorcelainCard(
                  child: Stacked([
                    StatePill(
                      g.resolved != null
                          ? 'Answered'
                          : g.acknowledged != null
                          ? 'The team has it'
                          : 'Sent',
                      tone: g.resolved != null ? Tone.done : Tone.waiting,
                    ),
                    Txt.row('${g.kind.label} · ${_day(g.at)}'),
                    Txt.sub('“${g.words}”', muted: true),
                    if (g.reply case final r?)
                      Txt.sub('The team: “$r”')
                    else
                      Txt.sub('Due by ${_day(g.due)}', muted: true),
                  ], gap: 6),
                ),
            ], gap: 10),
          ),
      ],
    );
  }
}

/// A Family plan's people: those on it (Take off) and those in your fam who could be (Add), four besides you.
class _FamilyPeople extends StatefulWidget {
  const _FamilyPeople({required this.companion, required this.start});
  final CompanionService companion;
  final FamilyPlan start;

  @override
  State<_FamilyPeople> createState() => _FamilyPeopleState();
}

class _FamilyPeopleState extends State<_FamilyPeople> {
  late var _f = widget.start;
  var _busy = false;
  String? _note;

  Future<void> _set(String linkId, {required bool on}) async {
    setState(() => _busy = true);
    final wrong = await widget.companion.familyPlanSet(linkId, on: on);
    final f = wrong == null ? await widget.companion.familyPlan() : _f;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _f = f;
      _note = wrong == null ? null : (wrong == 'family_full' ? AiPlanCopy.familyFull : YouCopy.notSaved);
    });
  }

  @override
  Widget build(BuildContext context) => Stacked([
    Txt.sub(AiPlanCopy.peopleLine(_f)),
    for (final p in _f.on)
      ListRow(
        title: p.name,
        chevron: false,
        trailing: CapsuleButton(
          label: AiPlanCopy.remove,
          tone: CapsuleTone.white,
          onPressed: _busy ? null : () => unawaited(_set(p.linkId, on: false)),
        ),
      ),
    if (_f.room > 0)
      for (final p in _f.canAdd)
        ListRow(
          title: p.name,
          chevron: false,
          trailing: CapsuleButton(
            label: AiPlanCopy.add,
            tone: CapsuleTone.white,
            onPressed: _busy ? null : () => unawaited(_set(p.linkId, on: true)),
          ),
        ),
    if (_f.canAdd.isEmpty && _f.room > 0) const Txt.sub(AiPlanCopy.nobodyToAdd, muted: true),
    if (_note != null) Txt.sub(_note!),
  ], gap: 12);
}
