// SOS on the account (when a LiveWorld carries `you`): what to say from your own card and, only when you tap, where you
// are; telling your people you're safe in a text you send; your card's words for the phone's own Medical ID. Nothing is
// sent by ApneDoctors, and 112 never waits on any of it.

part of 'p4_sos.dart';

Widget _sos(BuildContext context, Widget live, Widget drawn) => LiveWorld.maybeOf(context)?.you != null ? live : drawn;

/// Your card's words, as a responder would read them, built on this phone (works without data).
String cardWords(String name, EmergencyCard? card) {
  if (card == null) return name.trim().isEmpty ? '' : '${name.trim()}.';
  final first = card.contacts.isEmpty ? null : card.contacts.first;
  return [
    if (name.trim().isNotEmpty) '${name.trim()}.',
    if (card.blood != null) 'Blood group ${card.blood!.server}.',
    if (card.allergies.isNotEmpty) 'Allergies: ${card.allergies.join(', ')}.',
    if (card.conditions.isNotEmpty) 'In my words: ${card.conditions.join('; ')}.',
    if (first != null) 'Call ${first.relation.label} (${first.name}) +91 ${first.phone}.',
  ].join(' ');
}

// ------------------------------------------------------------------------------------------------------------- SOS2

class LiveSosWhatToSayPage extends ConsumerStatefulWidget {
  const LiveSosWhatToSayPage({super.key});

  @override
  ConsumerState<LiveSosWhatToSayPage> createState() => _LiveSosWhatToSayPageState();
}

class _LiveSosWhatToSayPageState extends ConsumerState<LiveSosWhatToSayPage> {
  String? _where;
  var _locating = false;
  var _noLocation = false;

  // the exact spot is read only when asked (LP-05), and stays on this phone
  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    final h = await ref.read(locationSourceProvider).here();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _noLocation = h == null;
      if (h != null) {
        _where =
            '${h.lat.abs().toStringAsFixed(4)}° ${h.lat >= 0 ? 'N' : 'S'}, '
            '${h.lng.abs().toStringAsFixed(4)}° ${h.lng >= 0 ? 'E' : 'W'}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final world = LiveWorld.maybeOf(context)!;
    final card = world.you!.card();
    final first = card == null || card.contacts.isEmpty ? null : card.contacts.first;
    return DetailScaffold(
      title: 'What to say',
      hero: const Txt.sub('Read this out. It was worked out on this phone, so it works without data.', muted: true),
      sections: [
        Section(
          'Where you are',
          child: PorcelainCard(
            child: Stacked([
              if (_where case final w?) ...[
                Txt.title(w),
                const Txt.sub('Read the numbers out. The street name comes with a map service.', muted: true),
              ] else
                Txt.sub(
                  _noLocation
                      ? 'Your phone didn’t give its location. Say the nearest landmark you can see.'
                      : 'Say the nearest landmark you can see, or show where you are.',
                  muted: true,
                ),
              CapsuleButton(
                label: _locating ? 'Finding where you are' : 'Show where I am',
                tone: CapsuleTone.white,
                onPressed: _locating ? null : () => unawaited(_locate()),
              ),
            ], gap: 8),
          ),
        ),
        Section(
          'Your medical ID',
          child: PorcelainCard(
            child: card == null
                ? const Txt.sub('Your card isn’t on this phone yet. Say your name and any allergy you know.')
                : Stacked([
                    Txt.headline('Blood group ${card.blood?.server ?? 'not sure'}'),
                    Txt.sub(
                      card.allergies.isEmpty ? 'No allergies on the card' : 'Allergies: ${card.allergies.join(', ')}',
                    ),
                    for (final w in card.conditions) Txt.sub('In your words: “$w”'),
                    if (first != null) Txt.sub('Call: ${first.relation.label} (${first.name})', muted: true),
                  ], gap: 6),
          ),
        ),
      ],
      action: dock('Call 112', () => unawaited(ref.read(diallerProvider)('112'))),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- SOS5

class LiveSosSafePage extends ConsumerStatefulWidget {
  const LiveSosSafePage({super.key});

  @override
  ConsumerState<LiveSosSafePage> createState() => _LiveSosSafePageState();
}

class _LiveSosSafePageState extends ConsumerState<LiveSosSafePage> {
  var _told = false;

  Future<void> _tell(EmergencyCard card, String first) async {
    HapticFeedback.mediumImpact();
    final to = card.contacts.map((c) => '+91${c.phone}').join(',');
    final ok = await ref.read(openerProvider)(
      Uri.parse('sms:$to?body=${Uri.encodeComponent(CompanionCopy.safeText(first))}'),
    );
    if (mounted && ok) setState(() => _told = true);
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final world = LiveWorld.maybeOf(context)!;
    final card = world.you!.card();
    final people = card?.contacts ?? const [];
    final names = people.map((p) => p.relation.label).join(' and ');
    return FullMoment(
      hero: Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: PorcelainKind.report.palette(c).fill, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: RisoIcon(RisoGlyph.check, size: 44, color: PorcelainKind.report.palette(c).deep, printed: false),
      ),
      title: _told ? 'Sent from your phone.' : 'Glad you’re safe.',
      line: people.isEmpty
          ? 'Nobody is on your card to tell. Add who to call on your medical ID.'
          : _told
          ? 'Your text to $names went from your own messages. ApneDoctors sends nothing.'
          : 'Tell $names in a text from your own phone.',
      actions: [
        if (people.isNotEmpty && !_told)
          CapsuleButton(
            label: 'Tell them I’m safe',
            large: true,
            expand: true,
            onPressed: () => unawaited(_tell(card!, world.me.first)),
          ),
        if (people.isNotEmpty && !_told) const SizedBox(height: 10),
        CapsuleButton(
          label: 'Back to Today',
          tone: people.isNotEmpty && !_told ? CapsuleTone.white : CapsuleTone.ink,
          expand: true,
          onPressed: () => to(context, 'TODAY'),
        ),
      ],
      onClose: () => back(context),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------- SOS6

class LiveSosLockCardPage extends StatelessWidget {
  const LiveSosLockCardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final world = LiveWorld.maybeOf(context)!;
    final card = world.you!.card();
    final text = cardWords(world.me.name, card);
    return DetailScaffold(
      title: 'Your card on the lock screen',
      hero: const Txt.sub(
        'Apps can’t write into your phone’s own Medical ID, so here are the words to add yourself. Responders can open it '
        'without unlocking.',
        muted: true,
      ),
      sections: [
        PorcelainCard(child: Txt.sub(card == null ? 'Your card isn’t on this phone yet. Make it first.' : text)),
        const Section(
          'On iPhone',
          child: Txt.sub('Health → your photo → Medical ID → Edit → paste → Show When Locked.', muted: true),
        ),
        const Section(
          'On Android',
          child: Txt.sub('Settings → Safety and emergency → Medical information → paste.', muted: true),
        ),
        const SoonCard(title: 'A lock-screen widget', line: 'Your card as a widget switches on with the phone builds.'),
      ],
      action: card == null
          ? dock('Make my card', () => to(context, 'ID'))
          : dock('Copy the words', () => unawaited(Clipboard.setData(ClipboardData(text: text)))),
    );
  }
}
