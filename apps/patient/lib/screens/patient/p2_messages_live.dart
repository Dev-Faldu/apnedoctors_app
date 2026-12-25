// MSG, messages with your doctor, on the account (plan/deep/04-visit-day-and-care.md MSG;
// 20261225180000_patient_messages): only with a doctor who has seen you or someone you manage, only while they take
// messages, with how quickly they usually reply. Three optional prompts help write it clearly; crisis words show the
// numbers first, before anything is sent; a reply that's late past the doctor's own time offers a visit (MSG-01). The
// doctor types every reply. Photos wait (MSG-02).
import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart';
import '../../shared/safety_screen.dart' show screenText;
import '../kit.dart';

/// MSG: the doctors who have seen you (or someone you manage), each with their conversation.
class LiveMessages extends StatefulWidget {
  const LiveMessages({super.key});

  @override
  State<LiveMessages> createState() => _LiveMessagesState();
}

class _LiveMessagesState extends State<LiveMessages> {
  late final LiveWorld _live = LiveWorld.read(context)!;
  LiveBook get _book => _live.book!;
  late String? _person = _book.msgPerson;
  List<Person> _people = const [];
  List<MsgDoctor>? _doctors;
  var _failed = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    unawaited(_readPeople());
    _tick = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _readPeople() async {
    try {
      final p = await _book.service.people();
      if (mounted) setState(() => _people = p);
    } catch (_) {
      // the people you manage come with the next read
    }
  }

  Future<void> _read() async {
    try {
      final d = await _book.service.msgDoctors(person: _person);
      if (mounted) {
        setState(() {
          _doctors = d;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _whose(String? person) {
    if (person == _person) return;
    setState(() {
      _person = person;
      _doctors = null;
    });
    unawaited(_read());
  }

  void _open(MsgDoctor d) {
    _book
      ..msgDoctor = d.id
      ..msgPerson = _person;
    to(context, 'MSG-one');
  }

  @override
  Widget build(BuildContext context) {
    final ds = _doctors;
    final now = clock.now();
    return DetailScaffold(
      title: MsgCopy.title,
      onBack: () => back(context),
      hero: const Txt.sub(MsgCopy.line, muted: true),
      sections: [
        if (_people.isNotEmpty)
          Wrapped([
            PzChip(
              MsgCopy.you,
              key: ValueKey(('you', _person == null)),
              on: _person == null,
              onTap: () => _whose(null),
            ),
            for (final p in _people)
              PzChip(p.name, key: ValueKey((p.id, _person == p.id)), on: _person == p.id, onTap: () => _whose(p.id)),
          ]),
        if (ds == null && _failed) ...[
          const Txt.sub(MsgCopy.cantReach),
          const SizedBox(height: 8),
          CapsuleButton(label: MsgCopy.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
        ] else if (ds == null)
          const Txt.caption(MsgCopy.reading)
        else if (ds.isEmpty) ...[
          const PorcelainCard(child: Txt.sub(MsgCopy.noDoctors)),
          const SizedBox(height: 12),
          CapsuleButton(label: MsgCopy.findDoctor, expand: true, onPressed: () => to(context, 'F3')),
        ] else ...[
          if (_failed) const OfflinePill(label: MsgCopy.lastRead),
          ListCard(
            children: [
              for (final d in ds)
                ListRow(
                  title: d.name,
                  subtitle: d.last != null
                      ? '${d.last!.fromDoctor ? '' : 'You: '}${d.last!.text.split('\n').first} · ${BookCopy.dayInLine(d.last!.at, now)}'
                      : (d.takes ? MsgCopy.takes(d.replyHours) : MsgCopy.notTaking),
                  leading: Initial(d.name, kind: PorcelainKind.visit, size: 40),
                  trailing: d.unread > 0 ? StatePill(MsgCopy.unread(d.unread), tone: Tone.now) : null,
                  onTap: () => _open(d),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// MSG-one: one conversation with a doctor, read every 15 s while open.
class LiveMessageThread extends StatefulWidget {
  const LiveMessageThread({super.key});

  @override
  State<LiveMessageThread> createState() => _LiveMessageThreadState();
}

class _LiveMessageThreadState extends State<LiveMessageThread> {
  late final LiveWorld _live = LiveWorld.read(context)!;
  LiveBook get _book => _live.book!;
  final _text = TextEditingController();
  final _happening = TextEditingController();
  final _since = TextEditingController();
  final _tried = TextEditingController();
  final _scroll = ScrollController();
  MsgThread? _t;
  var _done = false;
  String? _word;
  String? _refused;
  var _sending = false;
  var _help = false;

  /// The words that showed the numbers: sending the same words again goes through.
  String? _crisisShown;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _tick?.cancel();
    for (final c in [_text, _happening, _since, _tried]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final d = _book.msgDoctor;
    if (d == null) {
      setState(() {
        _done = true;
        _word = 'not_found';
      });
      return;
    }
    try {
      final t = await _book.service.msgThread(d, person: _book.msgPerson);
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
      final w = '$e';
      setState(() {
        _done = true;
        _word = w.contains('not_your_doctor')
            ? 'not_your_doctor'
            : (w.contains('consent_needed') ? 'consent_needed' : 'failed');
      });
    }
  }

  String get _words => writeClearly(
    happening: _help ? _happening.text : '',
    since: _help ? _since.text : '',
    tried: _help ? _tried.text : '',
    more: _text.text,
  );

  Future<void> _send() async {
    final t = _t;
    final words = _words;
    if (t == null || words.isEmpty || _sending) return;
    // crisis words: the numbers first; the same words again send
    if (screenText(words) != null && _crisisShown != words) {
      setState(() => _crisisShown = words);
      return;
    }
    setState(() {
      _sending = true;
      _refused = null;
    });
    final word = await _book.service.msgSend(t.doctor.id, words, person: _book.msgPerson);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _refused = word == null ? null : MsgCopy.refused(word);
    });
    if (word == null) {
      for (final c in [_text, _happening, _since, _tried]) {
        c.clear();
      }
      setState(() {
        _help = false;
        _crisisShown = null;
      });
      unawaited(HapticFeedback.selectionClick());
      await _read();
    }
  }

  void _dial(String n) => unawaited(_live.save(OpenLink(Uri(scheme: 'tel', path: n))));

  void _bookVisit(MsgDoctor d) {
    _book
      ..startOver()
      ..doctorId = d.id;
    to(context, 'F5');
  }

  Widget _header(MsgDoctor? d) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, math.max(mq.padding.top, 16) + 4, PorcelainSpace.s5, 12),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: [
          BackCircle(onPressed: () => back(context)),
          const SizedBox(width: 12),
          if (d != null) ...[Initial(d.name, kind: PorcelainKind.visit, size: 36), const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d?.name ?? MsgCopy.title,
                  maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.4 ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: PorcelainText.row.copyWith(color: c.ink),
                ),
                if (d != null)
                  Text(
                    d.takes ? MsgCopy.takes(d.replyHours) : MsgCopy.notTaking,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PorcelainText.caption.copyWith(color: c.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _messages(MsgThread t, DateTime now) {
    final ms = t.messages;
    final lastMine = ms.lastIndexWhere((m) => !m.fromDoctor);
    return [
      if (ms.isEmpty)
        Padding(padding: const EdgeInsets.only(top: 32), child: Txt.sub(MsgCopy.noneYet, muted: true, center: true)),
      for (var i = 0; i < ms.length; i++) ...[
        Bubble(
          ms[i].text,
          mine: !ms[i].fromDoctor,
          who: ms[i].fromDoctor ? t.doctor.name : null,
          time: '${BookCopy.dayInLine(ms[i].at, now)}, ${BookCopy.time(ms[i].at)}',
        ),
        if (i == lastMine && ms[i].seenAt != null)
          const Align(alignment: Alignment.centerRight, child: Txt.caption(MsgCopy.seen)),
      ],
      // MSG-01: past the doctor's own usual time, a visit is quicker
      if (t.doctor.takes && noReplyInTime(t, now)) ...[
        const SizedBox(height: 12),
        PorcelainCard(
          child: Stacked([
            Txt.sub(MsgCopy.noReply(t.doctor.name, t.doctor.replyHours)),
            CapsuleButton(
              label: MsgCopy.bookVisit,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => _bookVisit(t.doctor),
            ),
          ], gap: 10),
        ),
      ],
    ];
  }

  Widget _composer(MsgThread t) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final bottom = math.max(mq.viewInsets.bottom, mq.padding.bottom) + 14;
    if (!t.doctor.takes) {
      return Padding(
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, bottom),
        child: PorcelainCard(
          child: Stacked([
            const Txt.sub(MsgCopy.notTakingLine, muted: true),
            CapsuleButton(
              label: MsgCopy.bookVisit,
              tone: CapsuleTone.white,
              expand: true,
              onPressed: () => _bookVisit(t.doctor),
            ),
          ], gap: 10),
        ),
      );
    }
    final crisis = _crisisShown != null;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: mq.size.height * .55),
      child: SingleChildScrollView(
        reverse: true,
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_help && !crisis) ...[
              PzInput(controller: _happening, hint: MsgCopy.happeningHint, onChanged: _typed),
              const SizedBox(height: 8),
              PzInput(controller: _since, hint: MsgCopy.sinceHint, onChanged: _typed),
              const SizedBox(height: 8),
              PzInput(controller: _tried, hint: MsgCopy.triedHint, onChanged: _typed),
              const SizedBox(height: 8),
            ] else if (!crisis)
              Align(
                alignment: Alignment.centerLeft,
                child: TextLink(label: MsgCopy.helpWrite, onPressed: () => setState(() => _help = true)),
              ),
            if (_refused case final w?) ...[
              Semantics(liveRegion: true, child: Txt.sub(w, color: c.errorDeep)),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: PzInput(controller: _text, hint: MsgCopy.writeTo(t.doctor.name), onChanged: _typed),
                ),
                const SizedBox(width: 8),
                Pressable(
                  onTap: _sending ? null : () => unawaited(_send()),
                  semanticLabel: MsgCopy.send,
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
    );
  }

  /// Crisis words typed: the numbers first, in place of the conversation, before anything can be sent.
  Widget _crisis(MsgThread t, String words) {
    final screened = screenText(words);
    return ListView(
      padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 20, PorcelainSpace.s5, 16),
      children: [
        // the numbers come first, so they're in reach at any text size
        Semantics(liveRegion: true, child: const Txt.row(MsgCopy.crisisFirst)),
        const SizedBox(height: 14),
        for (final n in screened?.calls ?? const ['112']) ...[
          CapsuleButton(label: 'Call $n', tone: CapsuleTone.sos, expand: true, onPressed: () => _dial(n)),
          const SizedBox(height: 10),
        ],
        if (screened != null) ...[Txt.sub(screened.reply, muted: true), const SizedBox(height: 14)],
        CapsuleButton(
          label: MsgCopy.sendAnyway(t.doctor.name),
          tone: CapsuleTone.white,
          expand: true,
          busy: _sending,
          onPressed: _sending ? null : () => unawaited(_send()),
        ),
      ],
    );
  }

  void _typed(String _) {
    if (_refused != null || _crisisShown != null) {
      setState(() {
        _refused = null;
        if (_crisisShown != _words) _crisisShown = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final now = clock.now();
    return PorcelainPage(
      body: Column(
        children: [
          _header(t?.doctor),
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
                : _crisisShown != null
                ? _crisis(t, _crisisShown!)
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 16, PorcelainSpace.s5, 16),
                    children: _messages(t, now),
                  ),
          ),
          if (t != null) _composer(t),
        ],
      ),
    );
  }
}
