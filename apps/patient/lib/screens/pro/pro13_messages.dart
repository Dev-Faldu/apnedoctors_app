// MSG, the doctor's side (plan/deep/04-visit-day-and-care.md MSG: "Doctors' replies are in Pro's inbox, and the doctor
// sends every one"; 20261225180000_patient_messages): whether she takes messages from patients she has seen and how
// quickly she usually replies; their conversations in her inbox, waiting longest first, each person by the name on
// their visits with her (never a phone number); her reply typed by her. Nothing is drafted or sent for her.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'Pro · Doctors and partners';

final List<ScreenEntry> proMessagesScreens = [
  ScreenEntry('INBOX-msg', 'A patient’s message, with your reply', (c) => const LiveProMessage(), part: _part),
];

/// The inbox's patients' messages: her switch and reply time, then the conversations.
class ProPatientMessages extends StatefulWidget {
  const ProPatientMessages({super.key, required this.pro});

  final LivePro pro;

  @override
  State<ProPatientMessages> createState() => _ProPatientMessagesState();
}

class _ProPatientMessagesState extends State<ProPatientMessages> {
  DoctorMsgs? _m;
  var _failed = false;
  var _busy = false;
  String? _said;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    try {
      final m = await widget.pro.day.doctorMsgs();
      if (mounted) {
        setState(() {
          _m = m;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _set({required bool on, required int hours}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _said = null;
    });
    final word = await widget.pro.day.doctorSetMessages(on: on, hours: hours);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = word == null ? null : MsgCopy.refused(word);
    });
    await _read();
  }

  void _open(DoctorMsgRow r) {
    widget.pro.msgThread = r.id;
    to(context, 'INBOX-msg');
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    final c = Porcelain.of(context).colors;
    final now = clock.now();
    if (m == null) {
      return Section(MsgCopy.inboxTitle, child: Txt.sub(_failed ? MsgCopy.cantReach : MsgCopy.reading, muted: true));
    }
    return Section(
      MsgCopy.inboxTitle,
      child: Stacked([
        ListCard(
          children: [
            ToggleRow(
              MsgCopy.takeMessages,
              subtitle: m.takes ? '${MsgCopy.replyIn} ${MsgCopy.hours(m.replyHours)}' : null,
              on: m.takes,
              glyph: RisoGlyph.chat,
              onChanged: _busy ? null : (on) => unawaited(_set(on: on, hours: m.replyHours)),
            ),
          ],
        ),
        if (m.takes)
          Wrapped([
            for (final h in const [24, 48, 72])
              PzChip(
                MsgCopy.hours(h),
                key: ValueKey(('hours', h, m.replyHours == h)),
                on: m.replyHours == h,
                onTap: () => unawaited(_set(on: true, hours: h)),
              ),
          ]),
        if (_said case final s?) Semantics(liveRegion: true, child: Txt.sub(s, color: c.errorDeep)),
        if (m.threads.isEmpty)
          Txt.sub(m.takes ? MsgCopy.inboxNone : MsgCopy.inboxOff, muted: true)
        else
          ListCard(
            children: [
              for (final r in m.threads)
                ListRow(
                  title: r.name,
                  subtitle: [
                    if (r.last case final l?) '${l.fromDoctor ? 'You: ' : ''}${l.text.split('\n').first}',
                    if (r.waitingSince case final w?)
                      MsgCopy.waiting('${BookCopy.dayInLine(w, now)}, ${BookCopy.time(w)}'),
                  ].join(' · '),
                  leading: const ProIconCircle(RisoGlyph.chat),
                  trailing: r.unread > 0 ? StatePill(MsgCopy.unread(r.unread), tone: Tone.now) : null,
                  onTap: () => _open(r),
                ),
            ],
          ),
        const Txt.caption(MsgCopy.replyRule),
      ], gap: 10),
    );
  }
}

/// INBOX-msg: one patient's conversation and her reply, read every 15 s while open.
class LiveProMessage extends StatefulWidget {
  const LiveProMessage({super.key});

  @override
  State<LiveProMessage> createState() => _LiveProMessageState();
}

class _LiveProMessageState extends State<LiveProMessage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  LivePro? _pro;
  DoctorMsgThread? _t;
  var _done = false;
  String? _word;
  String? _refused;
  var _sending = false;
  Timer? _tick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pro != null || _done) return;
    _pro = LiveWorld.maybeOf(context)?.pro;
    if (_pro == null) {
      _done = true;
      return;
    }
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final id = _pro?.msgThread;
    if (id == null) {
      setState(() {
        _done = true;
        _word = 'not_found';
      });
      return;
    }
    try {
      final t = await _pro!.day.doctorMsgThread(id);
      if (!mounted) return;
      final more = (t?.messages.length ?? 0) != (_t?.messages.length ?? -1);
      setState(() {
        _done = true;
        _t = t ?? _t;
        _word = t == null ? 'not_found' : null;
      });
      if (more) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _done = true;
        _word = '$e'.contains('not_found') ? 'not_found' : 'failed';
      });
    }
  }

  Future<void> _reply() async {
    final t = _t;
    final words = _text.text.trim();
    if (t == null || words.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _refused = null;
    });
    final word = await _pro!.day.doctorReply(t.id, words);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _refused = word == null ? null : MsgCopy.refused(word);
    });
    if (word == null) {
      _text.clear();
      unawaited(HapticFeedback.selectionClick());
      await _read();
    }
  }

  @override
  Widget build(BuildContext context) {
    // the atlas has no doctor signed in: the drawn conversation
    if (_pro == null) {
      return const ChatScaffold(
        title: 'Meera Joshi',
        subtitle: 'Seen 2 Dec',
        avatar: Initial('Meera', kind: PorcelainKind.visit, size: 36),
        messages: [
          Bubble(
            'What’s happening: the rash is spreading to my arm\nSince when: yesterday evening\nWhat I’ve tried: the cream',
            mine: false,
            who: 'Meera Joshi',
            time: 'Today, 9:10 am',
          ),
          Bubble('Keep it dry and come in tomorrow morning; I have a token at 10:30.', mine: true, time: '9:40 am'),
        ],
        hint: MsgCopy.replyHint,
      );
    }
    final p = Porcelain.of(context);
    final c = p.colors;
    final mq = MediaQuery.of(context);
    final t = _t;
    final now = clock.now();
    return PorcelainPage(
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 12),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(bottom: BorderSide(color: c.hairline)),
            ),
            child: Row(
              children: [
                BackCircle(onPressed: () => back(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t?.name ?? MsgCopy.inboxTitle,
                        maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.4 ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: PorcelainText.row.copyWith(color: c.ink),
                      ),
                      if (t?.seen case final s?)
                        Text(
                          MsgCopy.seenLast(BookCopy.dayInLine(s, now)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PorcelainText.caption.copyWith(color: c.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: t == null
                ? Padding(
                    padding: const EdgeInsets.all(PorcelainSpace.s5),
                    child: !_done
                        ? const Txt.caption(MsgCopy.reading)
                        : Stacked([
                            Txt.sub(_word == 'failed' ? MsgCopy.cantReach : MsgCopy.refused(_word ?? 'failed')),
                            if (_word == 'failed')
                              CapsuleButton(
                                label: MsgCopy.tryAgain,
                                tone: CapsuleTone.white,
                                onPressed: () => unawaited(_read()),
                              ),
                          ], gap: 12),
                  )
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 16, PorcelainSpace.s5, 16),
                    children: [
                      for (final m in t.messages)
                        Bubble(
                          m.text,
                          mine: m.fromDoctor,
                          who: m.fromDoctor ? null : t.name,
                          time: '${BookCopy.dayInLine(m.at, now)}, ${BookCopy.time(m.at)}',
                        ),
                    ],
                  ),
          ),
          if (t != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                PorcelainSpace.s5,
                6,
                PorcelainSpace.s5,
                math.max(mq.viewInsets.bottom, mq.padding.bottom) + 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_refused case final w?) ...[
                    Semantics(liveRegion: true, child: Txt.sub(w, color: c.errorDeep)),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: PzInput(
                          controller: _text,
                          hint: MsgCopy.replyHint,
                          onChanged: (_) {
                            if (_refused != null) setState(() => _refused = null);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Pressable(
                        onTap: _sending ? null : () => unawaited(_reply()),
                        semanticLabel: MsgCopy.reply,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(color: c.ink, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: _sending
                              ? BreathingDots(color: c.inkOn)
                              : RisoIcon(RisoGlyph.forward, size: 20, color: c.inkOn, printed: false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
