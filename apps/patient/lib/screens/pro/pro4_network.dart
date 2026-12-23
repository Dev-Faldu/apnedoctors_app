// Pro: the network (deep 20, section 2; founder 2026-12-23: "All the pro once can form grps or dm … transfer and all").
// NET1 everyone verified, NET2 messages and one conversation, NET3 groups, NET5 refer a patient, NET6 referrals. The
// same screens run in the real app (LiveWorld.net, the live network) and in the atlas (a sample network in memory with
// the server's own rules). Patients are never here, and nothing about a patient moves without their yes.

import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../features/book/book.dart' show BookCopy, DayVisit, MyDay, VisitStatus, istDay;
import '../../features/network/network.dart';
import '../../features/network/network_memory.dart';
import '../atlas.dart';
import '../kit.dart';
import 'pro_kit.dart';

const _part = 'The network';

ScreenEntry _e(String id, String name, WidgetBuilder b) => proEntry(_part, id, name, b);

/// A sample network for one atlas screen (each opens with its own, so nothing carries between tests).
LiveNet _sample({
  bool empty = false,
  bool offline = false,
  bool gone = false,
  bool thread = false,
  bool group = false,
  String? referral,
  bool incoming = false,
}) {
  final s = NetSample.pro(empty: empty, offline: offline, gone: gone);
  final n = LiveNet(service: () => s);
  if (thread) n.thread = NetThread(id: NetSample.pairWithBela, group: false, title: NetSample.bela.name);
  if (group) {
    n.thread = NetThread(
      id: NetSample.groupId,
      group: true,
      title: NetSample.groupTitle,
      maker: true,
      scope: 'city',
      forKinds: const ['doctor'],
      members: 2,
    );
  }
  if (referral != null) {
    n.incoming = incoming;
    unawaited(
      s.proReferrals().then((r) {
        final all = [...?r.value?.incoming, ...?r.value?.out];
        n.referral = all.where((x) => x.id == referral).firstOrNull;
      }),
    );
  }
  return n;
}

final List<ScreenEntry> proNetworkScreens = [
  _e('NET1', 'The network', (c) => NetPeopleScreen(sample: _sample())),
  _e('NET1-none', 'The network: nobody yet', (c) => NetPeopleScreen(sample: _sample(empty: true))),
  _e('NET1-offline', 'The network: can’t reach it', (c) => NetPeopleScreen(sample: _sample(offline: true))),
  _e('NET2', 'Messages', (c) => NetMessagesScreen(sample: _sample())),
  _e('NET2-none', 'Messages: none yet', (c) => NetMessagesScreen(sample: _sample(empty: true))),
  _e('NET2-thread', 'One conversation', (c) => NetThreadScreen(sample: _sample(thread: true))),
  _e('NET2-gone', 'A conversation, read-only', (c) => NetThreadScreen(sample: _sample(thread: true, gone: true))),
  _e('NET3', 'New group', (c) => NetGroupNewScreen(sample: _sample())),
  _e('NET3-group', 'A group’s people', (c) => NetGroupScreen(sample: _sample(group: true))),
  _e('NET3-thread', 'A group’s conversation', (c) => NetThreadScreen(sample: _sample(group: true))),
  _e('NET5', 'Refer a patient', (c) => NetReferScreen(sample: _sample())),
  _e('NET6', 'Referrals', (c) => NetReferralsScreen(sample: _sample())),
  _e('NET6-in', 'A referral to you', (c) => NetReferralScreen(sample: _sample(referral: 'r-in', incoming: true))),
  _e('NET6-out', 'A referral you sent', (c) => NetReferralScreen(sample: _sample(referral: 'r-out'))),
];

LiveNet _netOf(BuildContext context, LiveNet? sample) => LiveWorld.maybeOf(context)?.net ?? sample ?? _sample();

String _clock(DateTime t) {
  final now = clock.now();
  return istDay(t) == istDay(now) ? BookCopy.time(t) : BookCopy.when(t, now);
}

// ---------------------------------------------------------------------------------------------------------- reading

/// One read from the network: the last read at once if there is one (cache-first), a skeleton while the first comes,
/// Try again when nothing could be read, "only verified people" when the account isn't in the network.
class _NetRead<T> extends StatefulWidget {
  const _NetRead({
    super.key,
    required this.read,
    required this.builder,
    required this.label,
    this.kept,
    this.keep,
    this.every,
  });

  final Future<NetAnswer<T>> Function() read;
  final Widget Function(BuildContext context, T value, bool stale, VoidCallback again) builder;
  final String label;
  final T? kept;
  final void Function(T value)? keep;

  /// Read again this often while on screen.
  final Duration? every;

  @override
  State<_NetRead<T>> createState() => _NetReadState<T>();
}

class _NetReadState<T> extends State<_NetRead<T>> {
  late T? _value = widget.kept;
  String? _word;
  bool _done = false;
  bool _stale = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
    if (widget.every case final d?) _timer = Timer.periodic(d, (_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _read() async {
    final a = await widget.read();
    if (!mounted) return;
    setState(() {
      _done = true;
      if (a.ok) {
        _value = a.value;
        _word = null;
        _stale = false;
        widget.keep?.call(a.value as T);
      } else {
        _word = a.word;
        _stale = _value != null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_word == 'not_in_network') {
      return const ProNote(title: NetWords.onlyVerified, body: NetWords.onlyVerifiedLine, glyph: RisoGlyph.lock);
    }
    final v = _value;
    if (v == null) {
      if (!_done) return _skeletons(widget.label);
      return Stacked([
        const OfflinePill(label: NetWords.cantReach),
        const Txt.sub(NetWords.cantReachLine),
        CapsuleButton(label: NetWords.tryAgain, tone: CapsuleTone.white, onPressed: () => unawaited(_read())),
      ], gap: 12);
    }
    return Stacked([
      if (_stale) const OfflinePill(label: NetWords.lastRead),
      widget.builder(context, v, _stale, () => unawaited(_read())),
    ], gap: 12);
  }
}

Widget _skeletons(String label) => Column(
  children: [
    for (var i = 0; i < 3; i++) ...[
      PorcelainCard(
        child: Skeleton(
          label: i == 0 ? label : 'Loading',
          child: Stacked([
            SkeletonLine(style: PorcelainText.row, widthFactor: const [.6, .5, .7][i]),
            SkeletonLine(style: PorcelainText.sub, widthFactor: const [.8, .7, .76][i]),
          ], gap: 6),
        ),
      ),
      const SizedBox(height: 12),
    ],
  ],
);

/// A choice kept in step with the screen's own state.
Widget _chip(String label, {required bool on, required VoidCallback onTap}) =>
    PzChip(label, key: ValueKey((label, on)), on: on, kind: PorcelainKind.visit, onTap: onTap);

/// A line that says what went wrong, in words.
Widget _said(String words) => Semantics(
  liveRegion: true,
  child: ProNote(title: words, glyph: RisoGlyph.chat, warning: true),
);

// ---------------------------------------------------------------------------------------------------------- NET1

/// NET1: everyone verified, one search. Never ranked by who pays: by name.
class NetPeopleScreen extends StatefulWidget {
  const NetPeopleScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetPeopleScreen> createState() => _NetPeopleScreenState();
}

class _NetPeopleScreenState extends State<NetPeopleScreen> {
  final _q = TextEditingController();
  String? _kind;
  Timer? _wait;
  var _asked = '';
  String? _refused;
  String? _opening;

  LiveNet get _net => _netOf(context, widget.sample);
  bool get _plain => _asked.isEmpty && _kind == null;

  @override
  void dispose() {
    _wait?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _typed(String _) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _asked = _q.text.trim());
    });
  }

  Future<void> _message(NetPerson p) async {
    if (_opening != null) return;
    setState(() => _opening = p.id);
    final a = await _net.service.openPair(p.id);
    if (!mounted) return;
    setState(() {
      _opening = null;
      _refused = a.ok ? null : NetWords.refused(a.word!);
    });
    if (a.ok) {
      _net.thread = a.value;
      to(context, 'NET2-thread');
    }
  }

  void _refer(NetPerson p) {
    _net.referTo = p;
    to(context, 'NET5');
  }

  Widget _person(NetPerson p) {
    final pal = Porcelain.of(context).palette;
    final reg = NetWords.registration(p);
    final where = NetWords.where(p);
    return PorcelainCard(
      child: Stacked([
        Row(
          children: [
            Initial(p.name, kind: PorcelainKind.visit, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [Txt.row(p.shown), if (p.title != null) Txt.sub(p.title!, muted: true)],
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            KindPill(label: NetWords.kindWord(p.kind), palette: pal),
            if (p.doctor && p.referrals) KindPill(label: NetWords.takesReferrals, palette: pal),
          ],
        ),
        if (reg.isNotEmpty) Txt.label(reg, muted: true),
        if (where.isNotEmpty) Txt.label(where, muted: true),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CapsuleButton(
              label: NetWords.message,
              icon: RisoGlyph.chat,
              busy: _opening == p.id,
              onPressed: () => unawaited(_message(p)),
            ),
            if (p.doctor && p.referrals)
              CapsuleButton(label: NetWords.refer, tone: CapsuleTone.white, onPressed: () => _refer(p)),
          ],
        ),
      ], gap: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    return DetailScaffold(
      title: NetWords.network,
      hero: Stacked([
        Text(NetWords.networkLine, style: PorcelainText.body.copyWith(color: c.muted)),
        PzInput(controller: _q, hint: NetWords.searchHint, icon: RisoGlyph.search, onChanged: _typed),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, kind) in NetWords.kinds)
              _chip(label, on: _kind == kind, onTap: () => setState(() => _kind = kind)),
          ],
        ),
      ], gap: 14),
      sections: [
        if (_refused case final r?) _said(r),
        _NetRead<List<NetPerson>>(
          key: ValueKey((_asked, _kind)),
          label: NetWords.reading,
          read: () => _net.service.people(q: _asked, kind: _kind),
          kept: _plain ? _net.people : null,
          keep: _plain ? (v) => _net.people = v : null,
          builder: (context, people, stale, again) => people.isEmpty
              ? PorcelainCard(
                  child: Stacked([
                    const ProIconCircle(RisoGlyph.patients),
                    Txt.title(_plain ? NetWords.nobody : NetWords.nobodyFound),
                    Txt.sub(_plain ? NetWords.nobodyLine : NetWords.nobodyFoundLine, muted: true),
                  ], gap: 8),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in people) ...[_person(p), const SizedBox(height: 12)],
                  ],
                ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- NET2

/// NET2: every conversation, groups first, newest first within.
class NetMessagesScreen extends StatelessWidget {
  const NetMessagesScreen({super.key, this.sample});

  final LiveNet? sample;

  static String lastLine(NetThread t) {
    final b = t.lastBody;
    if (b == null) return t.lastAt == null ? NetWords.noneYet : NetWords.hiddenBody;
    // a preview, not the message: two lines at most on a phone
    final short = b.length > 64 ? '${b.substring(0, 62).trimRight()}…' : b;
    return t.lastMine ? '${NetWords.you}: $short' : short;
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final net = _netOf(context, sample);
    void open(NetThread t) {
      net.thread = t;
      to(context, 'NET2-thread');
    }

    Widget? unread(NetThread t) =>
        t.unread == 0 ? null : KindPill(label: NetWords.unread(t.unread), palette: p.palette);
    return DetailScaffold(
      title: NetWords.messages,
      hero: Stacked([
        Text(NetWords.messagesLine, style: PorcelainText.body.copyWith(color: p.colors.muted)),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            CapsuleButton(label: NetWords.find, icon: RisoGlyph.search, onPressed: () => to(context, 'NET1')),
            CapsuleButton(label: NetWords.newGroup, tone: CapsuleTone.white, onPressed: () => to(context, 'NET3')),
            TextLink(label: NetWords.referrals, onPressed: () => to(context, 'NET6')),
          ],
        ),
      ], gap: 14),
      sections: [
        _NetRead<List<NetThread>>(
          label: 'Reading your messages',
          read: net.service.threads,
          kept: net.threads,
          keep: (v) => net.threads = v,
          every: const Duration(seconds: 15),
          builder: (context, threads, stale, again) {
            final groups = [
              for (final t in threads)
                if (t.group) t,
            ];
            final pairs = [
              for (final t in threads)
                if (!t.group) t,
            ];
            if (threads.isEmpty) {
              return PorcelainCard(
                child: Stacked([
                  const ProIconCircle(RisoGlyph.chat),
                  const Txt.title(NetWords.noThreads),
                  const Txt.sub(NetWords.noThreadsLine, muted: true),
                ], gap: 8),
              );
            }
            return Stacked([
              if (groups.isNotEmpty)
                Section(
                  NetWords.groups,
                  child: ListCard(
                    children: [
                      for (final t in groups)
                        kindRow(
                          t.title,
                          sub: '${NetWords.members(t.members)} · ${lastLine(t)}',
                          glyph: RisoGlyph.patients,
                          kind: PorcelainKind.visit,
                          trailing: unread(t),
                          onTap: () => open(t),
                        ),
                    ],
                  ),
                ),
              if (pairs.isNotEmpty)
                Section(
                  NetWords.people,
                  child: ListCard(
                    children: [
                      for (final t in pairs)
                        personRow(
                          t.other?.shown ?? t.title,
                          sub: lastLine(t),
                          kind: PorcelainKind.visit,
                          trailing: unread(t),
                          onTap: () => open(t),
                        ),
                    ],
                  ),
                ),
            ], gap: 16);
          },
        ),
      ],
    );
  }
}

/// NET2: one conversation (a pair or a group). Read every 10 s while open; a patient's details are stopped on the
/// phone before sending and refused at the server (NET-03); someone who left leaves it read-only (NET-04, NET-06).
class NetThreadScreen extends StatefulWidget {
  const NetThreadScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetThreadScreen> createState() => _NetThreadScreenState();
}

class _NetThreadScreenState extends State<NetThreadScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  NetConversation? _c;
  bool _done = false;
  bool _stale = false;
  String? _word;
  String? _warn;
  bool _sending = false;
  Timer? _timer;

  LiveNet get _net => _netOf(context, widget.sample);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_read());
      _timer = Timer.periodic(const Duration(seconds: 10), (_) => unawaited(_read()));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final t = _net.thread;
    if (t == null) {
      setState(() {
        _done = true;
        _word = 'thread_not_open';
      });
      return;
    }
    final a = await _net.service.read(t.id);
    if (!mounted) return;
    final more = a.ok && (a.value!.messages.length != (_c?.messages.length ?? -1));
    setState(() {
      _done = true;
      if (a.ok) {
        _c = a.value;
        _net.thread = a.value!.thread;
        _word = null;
        _stale = false;
      } else {
        _word = a.word;
        _stale = _c != null;
      }
    });
    if (more) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    }
  }

  Future<void> _send() async {
    final t = _net.thread;
    final words = _text.text.trim();
    if (t == null || words.isEmpty || _sending) return;
    if (looksLikePatient(words, now: clock.now()) case final what?) {
      setState(() => _warn = NetWords.patientDetails(what));
      return;
    }
    setState(() => _sending = true);
    final a = await _net.service.send(t.id, words);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _warn = a.ok ? null : NetWords.refused(a.word!, a.detail);
    });
    if (a.ok) {
      _text.clear();
      unawaited(HapticFeedback.selectionClick());
      await _read();
    }
  }

  Future<void> _hide(NetMessage m) => showPorcelainSheet<void>(
    context,
    title: NetWords.hide,
    builder: (sheet) => Stacked([
      const Txt.sub(NetWords.hideLine),
      CapsuleButton(
        label: NetWords.hide,
        expand: true,
        onPressed: () async {
          Navigator.of(sheet).pop();
          final a = await _net.service.hide(m.id);
          if (!mounted) return;
          if (!a.ok) setState(() => _warn = NetWords.refused(a.word!));
          await _read();
        },
      ),
    ], gap: 16),
  );

  Widget _header(NetThread? t) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final sub = t == null
        ? null
        : t.group
        ? '${NetWords.members(t.members)} · ${NetWords.groupFor} ${NetWords.forLine(t.forKinds)}'
        : (t.other == null ? null : NetWords.registration(t.other!));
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // a chat header stays a header: the name in two lines at most, what it is in one
                Text(
                  t == null ? NetWords.messages : (t.other?.shown ?? t.title),
                  maxLines: MediaQuery.textScalerOf(context).scale(1) > 1.4 ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: PorcelainText.row.copyWith(color: c.ink),
                ),
                if (sub != null && sub.isNotEmpty)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PorcelainText.caption.copyWith(color: c.muted),
                  ),
              ],
            ),
          ),
          if (t != null && t.group) ...[
            const SizedBox(width: 8),
            TextLink(label: NetWords.people, onPressed: () => to(context, 'NET3-group')),
          ],
        ],
      ),
    );
  }

  List<Widget> _messages(NetConversation conv) {
    final c = Porcelain.of(context).colors;
    final ms = conv.messages;
    if (ms.isEmpty) {
      return [
        Padding(padding: const EdgeInsets.only(top: 40), child: Txt.sub(NetWords.noneYet, muted: true, center: true)),
      ];
    }
    final lastMine = ms.lastIndexWhere((m) => m.mine);
    final seen = conv.seenAt;
    return [
      for (var i = 0; i < ms.length; i++) ...[
        GestureDetector(
          onLongPress: ms[i].mine && !ms[i].hidden ? () => unawaited(_hide(ms[i])) : null,
          child: ms[i].hidden
              ? Align(
                  alignment: ms[i].mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Txt.caption(NetWords.hiddenBody, color: c.faint),
                  ),
                )
              : Bubble(
                  ms[i].body ?? '',
                  mine: ms[i].mine,
                  who: conv.thread.group && !ms[i].mine ? ms[i].from : null,
                  time: _clock(ms[i].at),
                ),
        ),
        if (i == lastMine && seen != null && !seen.isBefore(ms[i].at))
          Align(alignment: Alignment.centerRight, child: Txt.caption(NetWords.seen)),
      ],
    ];
  }

  Widget _composer(NetThread t) {
    final c = Porcelain.of(context).colors;
    final mq = MediaQuery.of(context);
    final bottom = math.max(mq.viewInsets.bottom, mq.padding.bottom) + 14;
    if (t.readOnly) {
      return Padding(
        padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 8, PorcelainSpace.s5, bottom),
        child: PorcelainCard(child: Txt.sub(t.group ? NetWords.leftLine : NetWords.goneLine(t.title), muted: true)),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 6, PorcelainSpace.s5, bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_warn case final w?) ...[
            Semantics(liveRegion: true, child: Txt.sub(w, color: c.warningDeep)),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: PzInput(
                  controller: _text,
                  hint: NetWords.writeHint,
                  onChanged: (_) {
                    if (_warn != null) setState(() => _warn = null);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Pressable(
                onTap: _sending ? null : () => unawaited(_send()),
                semanticLabel: NetWords.send,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final conv = _c;
    final t = conv?.thread ?? _net.thread;
    return PorcelainPage(
      body: Column(
        children: [
          _header(t),
          if (_stale)
            const Padding(
              padding: EdgeInsets.fromLTRB(PorcelainSpace.s5, 10, PorcelainSpace.s5, 0),
              child: OfflinePill(label: NetWords.lastRead),
            ),
          Expanded(
            child: conv == null
                ? Padding(
                    padding: const EdgeInsets.all(PorcelainSpace.s5),
                    child: !_done
                        ? _skeletons('Reading the conversation')
                        : Stacked([
                            Txt.sub(_word == null || _word == 'failed' ? NetWords.cantReach : NetWords.refused(_word!)),
                            if (_word == null || _word == 'failed')
                              CapsuleButton(
                                label: NetWords.tryAgain,
                                tone: CapsuleTone.white,
                                onPressed: () => unawaited(_read()),
                              ),
                          ], gap: 12),
                  )
                : ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(PorcelainSpace.s5, 16, PorcelainSpace.s5, 16),
                    children: _messages(conv),
                  ),
          ),
          if (conv != null) _composer(conv.thread),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------- NET3

/// NET3: a new group, for some kinds of member. The maker is one of them.
class NetGroupNewScreen extends StatefulWidget {
  const NetGroupNewScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetGroupNewScreen> createState() => _NetGroupNewScreenState();
}

class _NetGroupNewScreenState extends State<NetGroupNewScreen> {
  final _name = TextEditingController();
  var _scope = 'open';
  final _for = <String>{'doctor'};
  bool _busy = false;
  String? _refused;

  LiveNet get _net => _netOf(context, widget.sample);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _name.text.trim().length >= 2 && _for.isNotEmpty;

  Future<void> _make() async {
    if (_busy || !_ready) return;
    setState(() => _busy = true);
    final a = await _net.service.makeGroup(_name.text, _scope, [
      for (final (_, k) in NetWords.forKinds)
        if (_for.contains(k)) k,
    ]);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refused = a.ok ? null : NetWords.refused(a.word!);
    });
    if (a.ok) {
      _net.thread = a.value;
      _net.threads = null;
      to(context, 'NET3-group');
    }
  }

  @override
  Widget build(BuildContext context) => FlowStepScaffold(
    question: NetWords.newGroup,
    line: NetWords.makeLine,
    onBack: () => back(context),
    body: Stacked([
      Section(
        NetWords.groupName,
        child: PzInput(controller: _name, hint: NetWords.groupNameHint, onChanged: (_) => setState(() {})),
      ),
      Section(
        NetWords.scopeWord,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, s) in NetWords.scopes)
              _chip(label, on: _scope == s, onTap: () => setState(() => _scope = s)),
          ],
        ),
      ),
      Section(
        NetWords.forWhom,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, k) in NetWords.forKinds)
              _chip(
                label,
                on: _for.contains(k),
                onTap: () => setState(() => _for.contains(k) ? _for.remove(k) : _for.add(k)),
              ),
          ],
        ),
      ),
      if (_refused case final r?) _said(r),
    ], gap: 20),
    action: CapsuleButton(
      label: NetWords.make,
      large: true,
      expand: true,
      busy: _busy,
      onPressed: _ready ? () => unawaited(_make()) : null,
    ),
  );
}

/// NET3: a group's people. Its makers add (only the kinds it's for, NET-05) and remove (from what comes next, NET-06);
/// anyone can leave.
class NetGroupScreen extends StatefulWidget {
  const NetGroupScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetGroupScreen> createState() => _NetGroupScreenState();
}

class _NetGroupScreenState extends State<NetGroupScreen> {
  var _gen = 0;
  String? _refused;
  bool _left = false;

  LiveNet get _net => _netOf(context, widget.sample);

  Future<void> _remove(NetPerson p) async {
    final t = _net.thread!;
    final a = await _net.service.removeFromGroup(t.id, p.id);
    if (!mounted) return;
    setState(() {
      _refused = a.ok ? null : NetWords.refused(a.word!);
      _gen++;
    });
  }

  Future<void> _leave() async {
    final t = _net.thread!;
    final a = await _net.service.leaveGroup(t.id);
    if (!mounted) return;
    setState(() {
      _refused = a.ok ? null : NetWords.refused(a.word!);
      _left = a.ok;
      _net.threads = null;
    });
  }

  Future<void> _add(List<NetMember> now) async {
    final t = _net.thread!;
    final picked = await showPorcelainSheet<NetPerson>(
      context,
      title: NetWords.add,
      builder: (sheet) => _PickPerson(net: _net, kinds: t.forKinds, leaveOut: {for (final m in now) m.person.id}),
    );
    if (picked == null || !mounted) return;
    final a = await _net.service.addToGroup(t.id, picked.id);
    if (!mounted) return;
    setState(() {
      _refused = a.ok ? null : NetWords.refused(a.word!);
      _gen++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final t = _net.thread;
    if (t == null) {
      return DetailScaffold(title: NetWords.groups, sections: [_said(NetWords.refused('thread_not_open'))]);
    }
    return DetailScaffold(
      title: t.title,
      hero: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [KindPill(label: '${NetWords.groupFor} ${NetWords.forLine(t.forKinds)}', palette: p.palette)],
      ),
      sections: [
        if (_refused case final r?) _said(r),
        if (_left) const ProNote(title: NetWords.leftLine, glyph: RisoGlyph.patients),
        _NetRead<List<NetMember>>(
          key: ValueKey(_gen),
          label: 'Reading who’s in it',
          read: () => _net.service.members(t.id),
          builder: (context, members, stale, again) => Stacked([
            ListCard(
              children: [
                for (final m in members)
                  personRow(
                    m.me ? '${m.person.shown} (${NetWords.you.toLowerCase()})' : m.person.shown,
                    sub: m.maker ? NetWords.maker : (m.person.title ?? NetWords.kindWord(m.person.kind)),
                    kind: PorcelainKind.visit,
                    trailing: t.maker && !m.me && !_left
                        ? TextLink(label: NetWords.remove, onPressed: () => unawaited(_remove(m.person)))
                        : null,
                  ),
              ],
            ),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (t.maker && !_left)
                  CapsuleButton(label: NetWords.add, icon: RisoGlyph.search, onPressed: () => unawaited(_add(members))),
                CapsuleButton(
                  label: NetWords.messages,
                  tone: CapsuleTone.white,
                  onPressed: () => to(context, 'NET3-thread'),
                ),
              ],
            ),
            if (!_left) TextLink(label: NetWords.leave, onPressed: () => unawaited(_leave())),
          ], gap: 16),
        ),
      ],
    );
  }
}

/// A sheet that finds someone in the network: for a group (only the kinds it's for) or a referral (doctors who take
/// them).
class _PickPerson extends StatefulWidget {
  const _PickPerson({required this.net, required this.kinds, this.leaveOut = const {}, this.referrals = false});

  final LiveNet net;
  final List<String> kinds;
  final Set<String> leaveOut;
  final bool referrals;

  @override
  State<_PickPerson> createState() => _PickPersonState();
}

class _PickPersonState extends State<_PickPerson> {
  final _q = TextEditingController();
  Timer? _wait;
  var _asked = '';

  @override
  void dispose() {
    _wait?.cancel();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    PzInput(
      controller: _q,
      hint: NetWords.searchHint,
      icon: RisoGlyph.search,
      onChanged: (_) {
        _wait?.cancel();
        _wait = Timer(const Duration(milliseconds: 350), () {
          if (mounted) setState(() => _asked = _q.text.trim());
        });
      },
    ),
    _NetRead<List<NetPerson>>(
      key: ValueKey(_asked),
      label: NetWords.reading,
      read: () => widget.net.service.people(q: _asked),
      builder: (context, people, stale, again) {
        final fit = [
          for (final p in people)
            if (widget.kinds.contains(p.kind) && !widget.leaveOut.contains(p.id) && (!widget.referrals || p.referrals))
              p,
        ];
        if (fit.isEmpty) return const Txt.sub(NetWords.nobodyFound, muted: true);
        return ListCard(
          children: [
            for (final p in fit)
              personRow(
                p.shown,
                sub: [?p.title, ?p.place].join(' · '),
                kind: PorcelainKind.visit,
                onTap: () => Navigator.of(context).pop(p),
              ),
          ],
        );
      },
    ),
  ], gap: 14);
}

// ---------------------------------------------------------------------------------------------------------- NET5

/// NET5: refer someone you've seen today. Nothing ticked; nothing reaches the other doctor before the patient's yes
/// (NET-08); urgent still waits, with 108 (NET-10).
class NetReferScreen extends StatefulWidget {
  const NetReferScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetReferScreen> createState() => _NetReferScreenState();
}

class _NetReferScreenState extends State<NetReferScreen> {
  final _why = TextEditingController();
  final _share = <RefShare>{};
  String? _visit;
  NetPerson? _to;
  bool _urgent = false;
  bool _busy = false;
  String? _refused;
  Referral? _sent;

  LiveNet get _net => _netOf(context, widget.sample);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visit ??= _net.visitId;
    _to ??= _net.referTo;
  }

  @override
  void dispose() {
    _why.dispose();
    super.dispose();
  }

  /// Today's tokens seen or in the room (the live day), or the sample's two.
  List<(String, String)> get _people {
    final MyDay? day = LiveWorld.maybeOf(context)?.pro?.today;
    if (LiveWorld.maybeOf(context)?.pro != null) {
      final List<DayVisit> visits = day?.visits ?? const <DayVisit>[];
      return [
        for (final v in visits)
          if (v.status == VisitStatus.done || v.status == VisitStatus.inRoom)
            (
              v.id,
              switch (v.visitorAge) {
                final age? when age > 0 => '${v.visitorName}, $age',
                _ => v.visitorName,
              },
            ),
      ];
    }
    return const [('v-meera', 'Meera Shah, 29'), ('v-ravi', 'Ravi Kumar, 41')];
  }

  String get _first {
    for (final (id, label) in _people) {
      if (id == _visit) return label.split(RegExp('[ ,]')).first;
    }
    return 'them';
  }

  bool get _ready => _visit != null && _to != null && _why.text.trim().length >= 2;

  Future<void> _pick() async {
    final p = await showPorcelainSheet<NetPerson>(
      context,
      title: NetWords.referToPick,
      builder: (sheet) => _PickPerson(net: _net, kinds: const ['doctor'], referrals: true),
    );
    if (p != null && mounted) setState(() => _to = p);
  }

  Future<void> _send() async {
    if (!_ready || _busy) return;
    setState(() => _busy = true);
    final a = await _net.service.refer(
      visitId: _visit!,
      // a referral names the doctor, not their account (NET-16)
      toDoctor: _to!.doctorId ?? _to!.id,
      why: _why.text,
      share: {..._share},
      urgent: _urgent,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refused = a.ok ? null : NetWords.referRefused(a.word!);
      _sent = a.value;
      if (a.ok) _net.proReferrals = null;
    });
    if (a.ok) unawaited(HapticFeedback.mediumImpact());
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final people = _people;
    final to = _to;
    return FlowStepScaffold(
      question: NetWords.referTitle,
      onBack: () => back(context),
      body: Stacked([
        Section(
          NetWords.referWho,
          child: people.isEmpty
              ? const Txt.sub(NetWords.referNobody, muted: true)
              : Stacked([
                  const Txt.label(NetWords.referWhoLine, muted: true),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (id, label) in people)
                        _chip(label, on: _visit == id, onTap: () => setState(() => _visit = _visit == id ? null : id)),
                    ],
                  ),
                ], gap: 8),
        ),
        Section(
          NetWords.referTo,
          child: to == null
              ? FieldCapsule(label: NetWords.referToPick, onTap: () => unawaited(_pick()))
              : PorcelainCard(
                  child: Row(
                    children: [
                      Initial(to.name, kind: PorcelainKind.visit, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Txt.row(to.shown),
                            Txt.label([?to.title, ?to.place].join(' · '), muted: true),
                          ],
                        ),
                      ),
                      TextLink(label: 'Change', onPressed: () => unawaited(_pick())),
                    ],
                  ),
                ),
        ),
        Section(
          NetWords.referWhy,
          child: PzInput(controller: _why, hint: NetWords.referWhyHint, lines: 3, onChanged: (_) => setState(() {})),
        ),
        Section(
          NetWords.referShare,
          child: Stacked([
            const Txt.label(NetWords.referShareLine, muted: true),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in RefShare.values)
                  _chip(
                    NetWords.shareWords[s]!,
                    on: _share.contains(s),
                    onTap: () => setState(() => _share.contains(s) ? _share.remove(s) : _share.add(s)),
                  ),
              ],
            ),
          ], gap: 8),
        ),
        ToggleRow(
          NetWords.urgent,
          subtitle: NetWords.urgentLine,
          on: _urgent,
          kind: PorcelainKind.now,
          onChanged: (v) => setState(() => _urgent = v),
        ),
        if (_refused case final r?) _said(r),
        if (to != null && _visit != null && _sent == null)
          Text(NetWords.referSendLine(_first, to.shown), style: PorcelainText.sub.copyWith(color: c.muted)),
      ], gap: 20),
      action: _sent != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(liveRegion: true, child: TakenPill(label: NetWords.referSent(_first))),
                const SizedBox(height: 12),
                CapsuleButton(label: NetWords.referrals, large: true, expand: true, onPressed: () => to2('NET6')),
              ],
            )
          : CapsuleButton(
              label: _visit == null ? NetWords.referForYes : NetWords.referSend(_first),
              large: true,
              expand: true,
              busy: _busy,
              onPressed: _ready ? () => unawaited(_send()) : null,
            ),
    );
  }

  void to2(String id) => to(context, id);
}

// ---------------------------------------------------------------------------------------------------------- NET6

/// NET6: referrals to you (only once the patient said yes) and from you, by where each stands.
class NetReferralsScreen extends StatefulWidget {
  const NetReferralsScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetReferralsScreen> createState() => _NetReferralsScreenState();
}

class _NetReferralsScreenState extends State<NetReferralsScreen> {
  bool _incoming = true;

  LiveNet get _net => _netOf(context, widget.sample);

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final net = _net;
    return DetailScaffold(
      title: NetWords.referrals,
      hero: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _chip(NetWords.toYou, on: _incoming, onTap: () => setState(() => _incoming = true)),
          _chip(NetWords.fromYou, on: !_incoming, onTap: () => setState(() => _incoming = false)),
        ],
      ),
      sections: [
        _NetRead<({List<Referral> out, List<Referral> incoming})>(
          label: 'Reading referrals',
          read: net.service.proReferrals,
          kept: net.proReferrals,
          keep: (v) => net.proReferrals = v,
          every: const Duration(seconds: 30),
          builder: (context, all, stale, again) {
            final list = _incoming ? all.incoming : all.out;
            if (list.isEmpty) {
              return PorcelainCard(
                child: Stacked([
                  const ProIconCircle(RisoGlyph.patients),
                  const Txt.title(NetWords.noReferrals),
                  Txt.sub(_incoming ? NetWords.noReferralsLine : NetWords.referNobody, muted: true),
                  if (!_incoming) CapsuleButton(label: NetWords.refer, onPressed: () => to(context, 'NET5')),
                ], gap: 8),
              );
            }
            return ListCard(
              children: [
                for (final r in list)
                  personRow(
                    r.patientAge == null ? r.patientName : '${r.patientName}, ${r.patientAge}',
                    sub: [
                      _incoming ? 'From ${r.from.shown}' : 'To ${r.to.shown}',
                      NetWords.status(r, incoming: _incoming),
                    ].join(' · '),
                    kind: PorcelainKind.visit,
                    trailing: r.urgent ? KindPill(label: NetWords.urgent, palette: p.palette) : null,
                    onTap: () {
                      net
                        ..referral = r
                        ..incoming = _incoming;
                      to(context, _incoming ? 'NET6-in' : 'NET6-out');
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// NET6: one referral. To you: what was shared (only what the patient said yes to), offer times from your own free
/// tokens or decline with a reason, then the letter back once seen. From you: where it stands, withdraw before it's
/// accepted.
class NetReferralScreen extends StatefulWidget {
  const NetReferralScreen({super.key, this.sample});

  final LiveNet? sample;

  @override
  State<NetReferralScreen> createState() => _NetReferralScreenState();
}

class _NetReferralScreenState extends State<NetReferralScreen> {
  bool _busy = false;
  String? _refused;
  Referral? _r;

  LiveNet get _net => _netOf(context, widget.sample);

  @override
  void initState() {
    super.initState();
    // the atlas's sample fills in its referral in a moment
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Referral? get _now => _r ?? _net.referral;

  Future<void> _do(Future<NetAnswer<Referral>> Function() act) async {
    if (_busy) return;
    setState(() => _busy = true);
    final a = await act();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _refused = a.ok ? null : NetWords.referRefused(a.word!);
      if (a.ok) {
        _r = a.value;
        _net
          ..referral = a.value
          ..proReferrals = null;
      }
    });
    if (a.ok) unawaited(HapticFeedback.selectionClick());
  }

  /// Free tokens of the next 14 days: from the doctor's own day in the real app, a sample morning in the atlas.
  Future<List<DateTime>> _free(Referral r) async {
    final now = clock.now();
    final pro = LiveWorld.maybeOf(context)?.pro;
    if (pro == null) {
      final day = istDay(now).add(const Duration(days: 1));
      return [for (var i = 0; i < 8; i++) DateTime(day.year, day.month, day.day, 10).add(Duration(minutes: 15 * i))];
    }
    final days = [for (var i = 0; i < 14; i++) istDay(now).add(Duration(days: i))];
    final all = await Future.wait([
      for (final d in days) pro.day.tokens(r.to.id, d).catchError((Object _) => <Never>[]),
    ]);
    return [
      for (final list in all)
        for (final t in list)
          if (t.free && t.at.isAfter(now)) t.at,
    ].take(24).toList();
  }

  Future<void> _offer(Referral r) async {
    final times = await showPorcelainSheet<List<DateTime>>(
      context,
      title: NetWords.offer,
      builder: (sheet) => _OfferTimes(free: _free(r)),
    );
    if (times != null && times.isNotEmpty) await _do(() => _net.service.accept(r.id, times));
  }

  Future<void> _write(Referral r, {required bool letter}) async {
    final words = await showPorcelainSheet<String>(
      context,
      title: letter ? NetWords.writeLetter : NetWords.decline,
      builder: (sheet) => _Words(
        hint: letter ? NetWords.letterHint : NetWords.declineHint,
        go: letter ? NetWords.signLetter : NetWords.decline,
        lines: letter ? 6 : 3,
      ),
    );
    if (words == null || words.trim().isEmpty) return;
    await _do(() => letter ? _net.service.letter(r.id, words) : _net.service.decline(r.id, words));
  }

  Future<void> _withdraw(Referral r) async {
    final sure = await showPorcelainSheet<bool>(
      context,
      title: NetWords.withdraw,
      builder: (sheet) => Stacked([
        Txt.sub('${r.patientFirst} and ${r.to.shown} will see it withdrawn.'),
        CapsuleButton(label: NetWords.withdraw, expand: true, onPressed: () => Navigator.of(sheet).pop(true)),
      ], gap: 16),
    );
    if (sure ?? false) await _do(() => _net.service.withdraw(r.id));
  }

  Widget _doctor(RefDoctor d) => PorcelainCard(
    child: Row(
      children: [
        Initial(d.name, kind: PorcelainKind.visit, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Txt.row(d.shown),
              Txt.label([?d.title, ?d.place].join(' · '), muted: true),
              if (d.council != null) Txt.label('${d.council} · ${d.registration ?? ''}', muted: true),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = Porcelain.of(context);
    final r = _now;
    final incoming = _net.incoming;
    if (r == null) {
      return DetailScaffold(title: NetWords.referrals, sections: [_skeletons('Reading the referral')]);
    }
    final shared = r.caseReason != null || r.casePlan.isNotEmpty || r.caseCard != null;
    return DetailScaffold(
      title: r.patientAge == null ? r.patientName : '${r.patientName}, ${r.patientAge}',
      hero: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          KindPill(
            label: NetWords.status(r, incoming: incoming),
            palette: p.palette,
            now: r.status.open,
          ),
          if (r.urgent) KindPill(label: NetWords.urgent, palette: PorcelainKind.now.palette(p.colors)),
        ],
      ),
      sections: [
        if (_refused case final w?) _said(w),
        Section(incoming ? 'From' : 'To', child: _doctor(incoming ? r.from : r.to)),
        Section(
          incoming ? 'Why, in ${r.from.shown}’s words' : 'Why, in your words',
          child: PorcelainCard(child: Txt(r.why)),
        ),
        if (incoming)
          Section(
            NetWords.sharedWith,
            child: PorcelainCard(
              child: !shared
                  ? const Txt.sub(NetWords.nothingShared, muted: true)
                  : Stacked([
                      if (r.caseReason case final w?) ...[
                        const Txt.label(NetWords.theirWords, muted: true),
                        Txt('“$w”'),
                      ],
                      if (r.casePlan.isNotEmpty) ...[
                        const Txt.label(NetWords.signedPlan, muted: true),
                        Txt(r.casePlan.join(', ')),
                      ],
                      if (r.caseCard case final card?) ...[
                        const Txt.label(NetWords.theirCard, muted: true),
                        Txt(
                          [
                            if (card.allergies.isNotEmpty) 'Allergies: ${card.allergies.join(', ')}',
                            if (card.conditions.isNotEmpty) 'In their words: ${card.conditions.join(', ')}',
                          ].join('\n'),
                        ),
                      ],
                    ], gap: 6),
            ),
          ),
        if (r.times.isNotEmpty)
          Section(
            'Times offered',
            child: ListCard(
              children: [
                for (final t in r.times)
                  kindRow(BookCopy.when(t, clock.now()), glyph: RisoGlyph.calendar, kind: PorcelainKind.visit),
              ],
            ),
          ),
        if (r.declineReason case final w?) Section('Why not', child: PorcelainCard(child: Txt(w))),
        if (r.letter case final w?) Section(NetWords.letterBack, child: PorcelainCard(child: Txt(w))),
        if (incoming && r.status == RefStatus.waitingDoctor)
          Stacked([
            CapsuleButton(
              label: NetWords.offer,
              large: true,
              expand: true,
              busy: _busy,
              onPressed: () => unawaited(_offer(r)),
            ),
            CapsuleButton(
              label: NetWords.decline,
              tone: CapsuleTone.white,
              large: true,
              expand: true,
              onPressed: _busy ? null : () => unawaited(_write(r, letter: false)),
            ),
          ], gap: 10),
        if (incoming && r.status == RefStatus.seen)
          CapsuleButton(
            label: NetWords.writeLetter,
            large: true,
            expand: true,
            busy: _busy,
            onPressed: () => unawaited(_write(r, letter: true)),
          ),
        if (!incoming && (r.status == RefStatus.waitingPatient || r.status == RefStatus.waitingDoctor))
          CapsuleButton(
            label: NetWords.withdraw,
            tone: CapsuleTone.white,
            large: true,
            expand: true,
            busy: _busy,
            onPressed: () => unawaited(_withdraw(r)),
          ),
      ],
    );
  }
}

/// Up to three of the doctor's own free tokens.
class _OfferTimes extends StatefulWidget {
  const _OfferTimes({required this.free});

  final Future<List<DateTime>> free;

  @override
  State<_OfferTimes> createState() => _OfferTimesState();
}

class _OfferTimesState extends State<_OfferTimes> {
  final _picked = <DateTime>[];

  @override
  Widget build(BuildContext context) => FutureBuilder<List<DateTime>>(
    future: widget.free,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) return _skeletons('Reading your free tokens');
      final free = s.data ?? const <DateTime>[];
      if (free.isEmpty) return const Txt.sub(NetWords.offerNone);
      final now = clock.now();
      return Stacked([
        const Txt.label(NetWords.offerLine, muted: true),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in free)
              _chip(
                BookCopy.when(t, now),
                on: _picked.contains(t),
                onTap: () => setState(() {
                  if (_picked.contains(t)) {
                    _picked.remove(t);
                  } else if (_picked.length < 3) {
                    _picked.add(t);
                  }
                }),
              ),
          ],
        ),
        CapsuleButton(
          label: NetWords.offer,
          expand: true,
          onPressed: _picked.isEmpty ? null : () => Navigator.of(context).pop([..._picked]),
        ),
      ], gap: 14);
    },
  );
}

/// A few words, typed by the doctor (a reason to decline, the letter back).
class _Words extends StatefulWidget {
  const _Words({required this.hint, required this.go, this.lines = 3});

  final String hint;
  final String go;
  final int lines;

  @override
  State<_Words> createState() => _WordsState();
}

class _WordsState extends State<_Words> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stacked([
    PzInput(controller: _text, hint: widget.hint, lines: widget.lines, onChanged: (_) => setState(() {})),
    CapsuleButton(
      label: widget.go,
      expand: true,
      onPressed: _text.text.trim().length < 2 ? null : () => Navigator.of(context).pop(_text.text.trim()),
    ),
  ], gap: 14);
}
