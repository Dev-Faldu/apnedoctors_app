// R14 letters from your doctors and R8 who looked, on the live server (20261227090000_followups_letters, FL-06,
// FL-11): the letters and certificates a doctor signed about you (or someone you manage), exactly as signed, shared on
// from your own phone; and every doctor who opened your page, newest first, with the fam and hospital looks one tap away.
// Cache-first per person: the last read stays when the next can't reach the server.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../core/pdf/share_pdf.dart' show PaperWords;
import '../../features/pro/followups.dart';
import '../kit.dart';
import '../letter_paper.dart';

abstract final class LiveLetterWords {
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String dm(DateTime d) => '${d.day} ${months[d.month - 1]}';
  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
  }

  // R14
  static const title = 'Letters from your doctors';
  static const line = 'Referrals and certificates, exactly as your doctor signed them.';
  static const share = 'Share it';
  static const shareText = 'Share as text';
  static String signed(DoctorLetter l) => 'Signed ${dm(l.signedAt!)}, ${time(l.signedAt!)}';
  static const noneTitle = 'No letters yet';
  static const noneLine = 'A referral or a certificate your doctor signs for you lands here.';
  static const discharge = 'Discharge summaries';
  static const dischargeLine = 'They come with a hospital stay, signed by the hospital’s doctor.';
  static const reading = 'Reading your letters';

  // R8
  static const looked = 'Who looked';
  static const lookedLine = 'Every doctor who opened your page, kept for you.';
  static const doctors = 'Doctors';
  static String look(DoctorLook k) => 'Opened your page · ${dm(k.at)}, ${time(k.at)}';
  static const night = 'At night';
  static const nobody = 'No doctor has opened your page.';
  static const nobodyLine = 'A doctor sees only their own visits with you, and your card only on the day you share it.';
  static const also = 'Also';
  static const fam = 'Your fam';
  static const famLine = 'Who looked at what you share';
  static const stay = 'A hospital stay';
  static const stayLine = 'Who in the hospital looked';
  static const readingLooks = 'Reading who looked';

  static const cantRead = 'Can’t reach ApneDoctors';
  static const stale = 'Can’t reach ApneDoctors. Showing what was read last.';
  static const tryAgain = 'Try again';
}

Widget _waiting(String label, {required bool failed, required bool busy, required VoidCallback again}) {
  if (!failed) {
    return Semantics(
      label: label,
      child: const ExcludeSemantics(
        child: Skeleton(
          label: null,
          child: Column(
            children: [
              SkeletonLine(style: PorcelainText.title),
              SizedBox(height: 12),
              SkeletonLine(style: PorcelainText.body, widthFactor: .7),
            ],
          ),
        ),
      ),
    );
  }
  return PorcelainCard(
    child: Stacked([
      const Txt.title(LiveLetterWords.cantRead),
      Align(
        alignment: Alignment.centerLeft,
        child: CapsuleButton(label: LiveLetterWords.tryAgain, tone: CapsuleTone.white, busy: busy, onPressed: again),
      ),
    ], gap: 8),
  );
}

// -------------------------------------------------------------------------------------------------------------- R14

class LiveLetters extends StatefulWidget {
  const LiveLetters({super.key});

  @override
  State<LiveLetters> createState() => _LiveLettersState();
}

class _LiveLettersState extends State<LiveLetters> {
  LiveFollowups? _f;
  String? _person;
  var _failed = false;
  var _reading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = LiveWorld.maybeOf(context);
    final f = w?.followups;
    if (_f != null || f == null) return;
    _f = f;
    _person = w?.records?.personId;
    unawaited(_read());
  }

  String? _pdfWrong;

  /// The signed letter as a PDF made on the phone, for the receiving doctor or an employer.
  Future<void> _pdf(DoctorLetter l) async {
    final doc = letterDoc(l);
    if (doc == null) return;
    final wrong = await LiveWorld.read(context)?.save(SharePdf(doc));
    if (mounted) setState(() => _pdfWrong = wrong);
  }

  Future<void> _read() async {
    final f = _f;
    if (f == null || _reading) return;
    setState(() => _reading = true);
    final r = await f.service.myLetters(_person);
    if (!mounted) return;
    setState(() {
      _reading = false;
      _failed = !r.ok;
      if (r.value case final v?) f.mine[_person] = v;
    });
    // each letter read here counts as opened, once (the doctor sees it was)
    for (final l in r.value ?? const <DoctorLetter>[]) {
      if (l.openedAt == null) unawaited(f.service.opened(l.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Porcelain.of(context).colors;
    final all = _f?.mine[_person];
    return DetailScaffold(
      title: LiveLetterWords.title,
      onBack: () => back(context),
      hero: const Txt.sub(LiveLetterWords.line, muted: true),
      sections: [
        if (all == null)
          _waiting(LiveLetterWords.reading, failed: _failed, busy: _reading, again: _read)
        else if (all.isEmpty)
          PorcelainCard(
            child: Stacked([
              const IconCircle(glyph: RisoGlyph.records, kind: PorcelainKind.report),
              const Txt.title(LiveLetterWords.noneTitle),
              const Txt.sub(LiveLetterWords.noneLine, muted: true),
            ], gap: 8),
          )
        else ...[
          if (_failed) const Txt.label(LiveLetterWords.stale, muted: true),
          if (_pdfWrong case final w?) Semantics(liveRegion: true, child: Txt.label(w, color: c.errorDeep)),
          for (final l in all)
            LetterPaper(
              letter: l,
              doctor: false,
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Txt.label(LiveLetterWords.signed(l), color: c.ink, bold: true),
                  const SizedBox(height: 10),
                  CapsuleButton(
                    label: PaperWords.shareAsPdf,
                    tone: CapsuleTone.white,
                    expand: true,
                    onPressed: () => _pdf(l),
                  ),
                  const SizedBox(height: 8),
                  CapsuleButton(
                    label: LiveLetterWords.shareText,
                    tone: CapsuleTone.white,
                    expand: true,
                    onPressed: () => LiveWorld.read(context)?.save(ShareText(letterText(l))),
                  ),
                ],
              ),
            ),
        ],
        ListCard(
          children: [
            kindRow(
              LiveLetterWords.discharge,
              sub: LiveLetterWords.dischargeLine,
              glyph: RisoGlyph.records,
              onTap: () => to(context, 'Y7'),
            ),
          ],
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------------------------------------------------- R8

class LiveWhoLooked extends StatefulWidget {
  const LiveWhoLooked({super.key});

  @override
  State<LiveWhoLooked> createState() => _LiveWhoLookedState();
}

class _LiveWhoLookedState extends State<LiveWhoLooked> {
  LiveFollowups? _f;
  String? _person;
  var _failed = false;
  var _reading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = LiveWorld.maybeOf(context);
    final f = w?.followups;
    if (_f != null || f == null) return;
    _f = f;
    _person = w?.records?.personId;
    unawaited(_read());
  }

  Future<void> _read() async {
    final f = _f;
    if (f == null || _reading) return;
    setState(() => _reading = true);
    final r = await f.service.looks(_person);
    if (!mounted) return;
    setState(() {
      _reading = false;
      _failed = !r.ok;
      if (r.value case final v?) f.looks[_person] = v;
    });
  }

  @override
  Widget build(BuildContext context) {
    final all = _f?.looks[_person];
    return DetailScaffold(
      title: LiveLetterWords.looked,
      onBack: () => back(context),
      hero: const Txt.sub(LiveLetterWords.lookedLine, muted: true),
      sections: [
        if (all == null)
          _waiting(LiveLetterWords.readingLooks, failed: _failed, busy: _reading, again: _read)
        else
          Section(
            LiveLetterWords.doctors,
            child: all.isEmpty
                ? const Stacked([
                    Txt.sub(LiveLetterWords.nobody, bold: true),
                    Txt.sub(LiveLetterWords.nobodyLine, muted: true),
                  ], gap: 4)
                : ListCard(
                    children: [
                      for (final k in all)
                        kindRow(
                          k.doctor.startsWith('Dr') ? k.doctor : 'Dr ${k.doctor}',
                          sub: LiveLetterWords.look(k),
                          glyph: RisoGlyph.care,
                          kind: PorcelainKind.visit,
                          // a look between midnight and 5 am is worth knowing about (R8)
                          below: k.at.hour < 5 ? StatePill(LiveLetterWords.night, tone: Tone.warning) : null,
                        ),
                    ],
                  ),
          ),
        if (_failed && all != null) const Txt.label(LiveLetterWords.stale, muted: true),
        Section(
          LiveLetterWords.also,
          child: ListCard(
            children: [
              kindRow(
                LiveLetterWords.fam,
                sub: LiveLetterWords.famLine,
                glyph: RisoGlyph.fam,
                kind: PorcelainKind.fam,
                onTap: () => to(context, 'FAMHOME'),
              ),
              kindRow(
                LiveLetterWords.stay,
                sub: LiveLetterWords.stayLine,
                glyph: RisoGlyph.records,
                onTap: () => to(context, 'Y7'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
