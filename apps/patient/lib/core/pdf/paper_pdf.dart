/// Lays a [PaperDoc] out as an A4 PDF, on the phone, with no network: Plus Jakarta Sans embedded (Porcelain's one
/// family, three weights cut from the bundled variable font), Porcelain's ink, muted and hairline colours, the kind's
/// pastel, and the a in the footer. Text stays text: it can be selected, searched and read aloud.
///
/// The font covers Latin, ₹ and every symbol the app writes. Any other script (a name in Devanagari or Gujarati, an
/// emoji in someone's words) is drawn by the phone's own text engine, word by word, and placed in the line as a picture,
/// so nobody's words come out as empty boxes (PDF-03).
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:flutter/widgets.dart' show Color;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../porcelain/porcelain_tokens.g.dart';
import 'paper.dart';

/// Draws one word the font can't, at a size and weight, in a colour. Null when it can't be drawn.
typedef PaperRaster = Future<PaperInk?> Function(String word, double size, int weight, Color color);

/// A word drawn as a picture: its PNG at [scale] times its size in points, and where its baseline sits.
class PaperInk {
  const PaperInk(this.png, this.width, this.height, this.baseline);
  final Uint8List png;

  /// In points.
  final double width;
  final double height;

  /// From the top, in points.
  final double baseline;
}

/// The three cuts of Plus Jakarta Sans, read from the app's assets once.
class PaperFonts {
  PaperFonts._(this.regular, this.semi, this.extra, this._covered);
  final pw.Font regular;
  final pw.Font semi;
  final pw.Font extra;
  final Set<int> _covered;

  bool covers(int rune) => _covered.contains(rune) || rune == 0x20 || rune == 0x0A || rune == 0x09;

  static PaperFonts? _kept;

  static Future<PaperFonts> load() async {
    if (_kept case final k?) return k;
    Future<ByteData> f(String w) => rootBundle.load('assets/fonts/pdf/PlusJakartaSans-$w.ttf');
    final r = await f('Regular'), s = await f('SemiBold'), e = await f('ExtraBold');
    final covered = TtfParser(r).charToGlyphIndexMap.keys.toSet();
    return _kept = PaperFonts._(pw.Font.ttf(r), pw.Font.ttf(s), pw.Font.ttf(e), covered);
  }
}

/// The phone's own text engine, for words the font can't draw. Four times the size, so it prints sharp.
Future<PaperInk?> phoneRaster(String word, double size, int weight, Color color) async {
  const scale = 4.0;
  try {
    final style = ui.ParagraphStyle(fontFamily: 'PlusJakartaSans', fontSize: size * scale, fontWeight: _weight(weight));
    final b = ui.ParagraphBuilder(style)
      ..pushStyle(
        ui.TextStyle(color: color, fontFamily: 'PlusJakartaSans', fontSize: size * scale, fontWeight: _weight(weight)),
      )
      ..addText(word);
    final p = b.build()..layout(const ui.ParagraphConstraints(width: 100000));
    final w = p.maxIntrinsicWidth.ceil(), h = p.height.ceil();
    if (w <= 0 || h <= 0) return null;
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawParagraph(p, ui.Offset.zero);
    final img = await rec.endRecording().toImage(w, h);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (bytes == null) return null;
    return PaperInk(bytes.buffer.asUint8List(), w / scale, h / scale, p.alphabeticBaseline / scale);
  } catch (_) {
    return null;
  }
}

ui.FontWeight _weight(int w) => switch (w) {
  >= 800 => ui.FontWeight.w800,
  >= 600 => ui.FontWeight.w600,
  _ => ui.FontWeight.w400,
};

/// Why a paper couldn't be made, said to the person (PDF-11).
class PaperFailed implements Exception {
  const PaperFailed();
  @override
  String toString() => 'The PDF couldn’t be made on this phone. Share it as text instead.';
}

/// The PDF's bytes. [raster] draws words the font can't (the phone's own engine unless a test gives one).
Future<Uint8List> paperPdf(
  PaperDoc doc, {
  PaperFonts? fonts,
  PaperRaster raster = phoneRaster,
  bool compress = true,
}) async {
  try {
    final f = fonts ?? await PaperFonts.load();
    final ink = _Ink(f);
    // pass 1: find every word the font can't draw, in every style it's used in
    _Layout(doc, f, ink)
      ..top()
      ..body();
    await ink.draw(raster);
    // pass 2: lay it out with those words in place
    final l = _Layout(doc, f, ink)..top();
    final body = l.body();
    final pdf = pw.Document(
      compress: compress,
      title: doc.title,
      author: doc.issuer,
      creator: 'ApneDoctors',
      producer: 'ApneDoctors',
      subject: doc.kind,
    );
    pdf.addPage(
      pw.MultiPage(pageTheme: l.theme(), maxPages: 80, header: l.header, footer: l.footer, build: (_) => body),
    );
    return await pdf.save();
  } on PaperFailed {
    rethrow;
  } catch (_) {
    throw const PaperFailed();
  }
}

// ---------------------------------------------------------------------------------------------------------- drawing

PdfColor _c(Color c) => PdfColor.fromInt(c.toARGB32());

const _day = PorcelainColors.day;

/// The kind's pastel, its print and its deep text, by day (paper is always day).
(Color, Color, Color) _tone(PaperTone t) => switch (t) {
  PaperTone.visit => (_day.sky, _day.skyPrint, _day.skyDeep),
  PaperTone.report => (_day.mint, _day.mintPrint, _day.mintDeep),
  PaperTone.letter => (_day.lilac, _day.lilacPrint, _day.lilacDeep),
  PaperTone.bill => (_day.peach, _day.peachPrint, _day.peachDeep),
  PaperTone.hospital => (_day.hospital, _day.skyPrint, _day.hospitalDeep),
  PaperTone.lab => (_day.lab, _day.peachPrint, _day.labDeep),
  PaperTone.pharmacy => (_day.pharmacy, _day.blushPrint, _day.pharmacyDeep),
  PaperTone.her => (_day.her, _day.blushPrint, _day.herDeep),
  PaperTone.abroad => (_day.plus, _day.plusPrint, _day.plusDeep),
};

/// μ (Greek mu) prints as µ (the micro sign), the same mark the font has, so "μg/dL" never comes out boxed.
String _plain(String s) => s.replaceAll('\u03BC', '\u00B5');

class _Key {
  const _Key(this.word, this.size, this.weight, this.color);
  final String word;
  final double size;
  final int weight;
  final int color;
  @override
  bool operator ==(Object o) => o is _Key && o.word == word && o.size == size && o.weight == weight && o.color == color;
  @override
  int get hashCode => Object.hash(word, size, weight, color);
}

/// Words the font can't draw: asked for in pass 1, drawn between the passes, placed in pass 2.
class _Ink {
  _Ink(this.fonts);
  final PaperFonts fonts;
  final _asked = <_Key>{};
  final _drawn = <_Key, PaperInk?>{};

  void ask(_Key k) => _asked.add(k);
  PaperInk? of(_Key k) => _drawn[k];

  Future<void> draw(PaperRaster raster) async {
    for (final k in _asked) {
      if (_drawn.containsKey(k)) continue;
      _drawn[k] = await raster(k.word, k.size, k.weight, Color(k.color));
    }
  }
}

class _Layout {
  _Layout(this.doc, this.f, this.ink);
  final PaperDoc doc;
  final PaperFonts f;
  final _Ink ink;

  static const _side = 46.0;
  late final (Color, Color, Color) _t = _tone(doc.tone);

  pw.Font _font(int w) => w >= 800 ? f.extra : (w >= 600 ? f.semi : f.regular);

  /// Words, with any the font can't draw put in as pictures, word by word so lines still wrap.
  pw.Widget words(
    String s, {
    double size = 10.5,
    int weight = 400,
    Color? color,
    double height = 1.42,
    pw.TextAlign align = pw.TextAlign.left,
    double spacing = 0,
  }) {
    final col = color ?? _day.ink;
    final style = pw.TextStyle(
      font: _font(weight),
      fontSize: size,
      color: _c(col),
      lineSpacing: size * (height - 1.2),
      letterSpacing: spacing,
    );
    return pw.RichText(
      text: pw.TextSpan(style: style, children: spans(_plain(s), size, weight, col)),
      textAlign: align,
    );
  }

  List<pw.InlineSpan> spans(String s, double size, int weight, Color color) {
    final out = <pw.InlineSpan>[];
    final plain = StringBuffer();
    final odd = StringBuffer();
    void flushPlain() {
      if (plain.isEmpty) return;
      out.add(pw.TextSpan(text: '$plain'));
      plain.clear();
    }

    void flushOdd() {
      if (odd.isEmpty) return;
      final k = _Key('$odd', size, weight, color.toARGB32());
      ink.ask(k);
      final d = ink.of(k);
      if (d == null) {
        // not drawn (pass 1, or the phone couldn't): keep its place with the text, never drop the word
        out.add(pw.TextSpan(text: '$odd'));
      } else {
        out.add(
          pw.WidgetSpan(
            child: pw.Image(pw.MemoryImage(d.png), width: d.width, height: d.height),
            baseline: -(d.height - d.baseline),
          ),
        );
      }
      odd.clear();
    }

    for (final r in s.runes) {
      final ch = String.fromCharCode(r);
      if (r == 0x20 || r == 0x0A) {
        flushOdd();
        plain.write(ch);
      } else if (f.covers(r)) {
        flushOdd();
        plain.write(ch);
      } else {
        flushPlain();
        odd.write(ch);
      }
    }
    flushOdd();
    flushPlain();
    return out;
  }

  pw.PageTheme theme() => pw.PageTheme(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(_side, 40, _side, 30),
    theme: pw.ThemeData.withFont(base: f.regular, bold: f.extra),
    buildBackground: (ctx) => pw.FullPage(
      ignoreMargins: true,
      child: pw.Align(
        alignment: pw.Alignment.topCenter,
        child: pw.Container(height: ctx.pageNumber == 1 ? 7 : 4, color: _c(_t.$2)),
      ),
    ),
  );

  late pw.Widget _first, _rest, _made;

  /// Builds the letterhead, the short line on later pages and the footer's words once, so pass 1 sees their words too.
  void top() {
    _first = letterhead();
    _rest = continuation();
    _made = words(paperMadeLine(doc.madeAt), size: 7.4, color: _day.muted, height: 1.2);
  }

  pw.Widget header(pw.Context ctx) => ctx.pageNumber > 1 ? _rest : _first;

  pw.Widget continuation() => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 14),
    padding: const pw.EdgeInsets.only(bottom: 6),
    decoration: pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _c(_day.hairlineStrong), width: .7)),
    ),
    child: pw.Row(
      children: [
        pw.Expanded(child: words(doc.issuer, size: 8.5, weight: 600, color: _day.muted)),
        words(doc.kind, size: 8.5, weight: 600, color: _day.muted),
      ],
    ),
  );

  /// The first page's letterhead: whose paper, its kind and reference.
  pw.Widget letterhead() => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                words(doc.issuer, size: 19, weight: 800, height: 1.18, spacing: -.3),
                pw.SizedBox(height: 3),
                for (final l in doc.issuerLines) words(l, size: 8.8, color: _day.muted, height: 1.36),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: pw.BoxDecoration(color: _c(_t.$1), borderRadius: pw.BorderRadius.circular(9.5)),
                child: words(doc.kind, size: 8.8, weight: 600, color: _t.$3, height: 1.2),
              ),
              if (doc.reference case final r?) ...[
                pw.SizedBox(height: 5),
                pw.ConstrainedBox(
                  constraints: const pw.BoxConstraints(maxWidth: 170),
                  child: words(r, size: 8, color: _day.muted, align: pw.TextAlign.right, height: 1.3),
                ),
              ],
            ],
          ),
        ],
      ),
      pw.Container(margin: const pw.EdgeInsets.only(top: 14, bottom: 12), height: .8, color: _c(_day.hairlineStrong)),
    ],
  );

  pw.Widget footer(pw.Context ctx) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 12),
    padding: const pw.EdgeInsets.only(top: 7),
    decoration: pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _c(_day.hairline), width: .7)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.SizedBox(width: 12.5, height: 10.6, child: pw.SvgImage(svg: _a)),
        pw.SizedBox(width: 6),
        pw.Expanded(child: _made),
        pw.SizedBox(width: 10),
        words('Page ${ctx.pageNumber} of ${ctx.pagesCount}', size: 7.4, color: _day.muted, height: 1.2),
      ],
    ),
  );

  pw.Widget fields(List<(String, String)> fs) {
    final rows = <pw.Widget>[];
    for (var i = 0; i < fs.length; i += 2) {
      rows.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: field(fs[i])),
              pw.SizedBox(width: 18),
              pw.Expanded(child: i + 1 < fs.length ? field(fs[i + 1]) : pw.SizedBox()),
            ],
          ),
        ),
      );
    }
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: rows);
  }

  pw.Widget field((String, String) f) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      words(f.$1.toUpperCase(), size: 6.9, weight: 600, color: _day.muted, spacing: .7, height: 1.2),
      pw.SizedBox(height: 2),
      words(f.$2, size: 10.2, weight: 600, height: 1.3),
    ],
  );

  /// The body as a flat list, so long words and tables carry on onto the next page; a section's heading always travels
  /// with the first thing under it, so it's never left alone at the foot of a page (PDF-02).
  List<pw.Widget> body() {
    final parts = _parts();
    final out = <pw.Widget>[];
    for (var i = 0; i < parts.length; i++) {
      final p = parts[i];
      final next = i + 1 < parts.length ? parts[i + 1] : null;
      if (p.head && next != null && !next.long) {
        out.add(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [p.w, next.w]));
        i++;
      } else {
        out.add(p.w);
      }
    }
    return out;
  }

  /// Each piece, whether it's a heading, and whether it may be taller than a page (so it must stay free to break).
  List<({pw.Widget w, bool head, bool long})> _parts() {
    final out = <({pw.Widget w, bool head, bool long})>[];
    void add(pw.Widget w, {bool head = false, bool long = false}) => out.add((w: w, head: head, long: long));
    if (doc.about.isNotEmpty) {
      add(fields(doc.about));
      add(pw.SizedBox(height: 6));
    }
    if (doc.stamp case final s?) {
      add(
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 6, bottom: 4),
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: pw.BoxDecoration(color: _c(_day.warning), borderRadius: pw.BorderRadius.circular(10)),
          child: words(s, size: 9.5, weight: 600, color: _day.warningDeep, height: 1.3),
        ),
      );
    }
    for (final b in doc.blocks) {
      switch (b) {
        case PaperHeading(:final text):
          add(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.SizedBox(height: 13),
                words(text.toUpperCase(), size: 7.2, weight: 600, color: _day.muted, spacing: .9, height: 1.2),
                pw.Container(margin: const pw.EdgeInsets.only(top: 4, bottom: 5), height: .6, color: _c(_day.hairline)),
              ],
            ),
            head: true,
          );
        case PaperText(:final text, :final muted, :final strong):
          add(
            words(
              text,
              size: muted ? 9 : (strong ? 11.5 : 10.5),
              weight: strong ? 600 : 400,
              color: muted ? _day.muted : _day.ink,
              height: muted ? 1.38 : 1.45,
            ),
            long: text.length > 900,
          );
          add(pw.SizedBox(height: 3));
        case PaperFields(:final fields):
          add(pw.SizedBox(height: 4));
          add(this.fields(fields));
        case PaperSum():
          add(sum(b));
        case PaperRule():
          add(pw.Container(margin: const pw.EdgeInsets.symmetric(vertical: 4), height: .6, color: _c(_day.hairline)));
        case PaperBullets(:final items):
          for (final i in items) {
            add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 3.4,
                      height: 3.4,
                      margin: const pw.EdgeInsets.only(top: 5.6, right: 8, left: 2),
                      decoration: pw.BoxDecoration(color: _c(_t.$3), shape: pw.BoxShape.circle),
                    ),
                    pw.Expanded(child: words(i)),
                  ],
                ),
              ),
            );
          }
        case PaperValues():
          add(values(b), long: true);
        case PaperMeds(:final meds):
          for (var i = 0; i < meds.length; i++) {
            add(med(i + 1, meds[i]));
          }
        case PaperGrid():
          add(grid(b));
      }
    }
    if (doc.sign case final s?) add(sign(s));
    if (doc.small.isNotEmpty) {
      add(pw.SizedBox(height: 16));
      for (final s in doc.small) {
        add(words(s, size: 8, color: _day.muted, height: 1.36));
        add(pw.SizedBox(height: 2));
      }
    }
    return out;
  }

  pw.Widget sum(PaperSum s) {
    final row = pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              words(s.what, size: s.strong ? 11.5 : 10.2, weight: s.strong ? 800 : 400, height: 1.35),
              if (s.note case final n?) words(n, size: 8.4, color: _day.muted, height: 1.3),
            ],
          ),
        ),
        pw.SizedBox(width: 16),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            words(s.amount, size: s.strong ? 11.5 : 10.2, weight: s.strong ? 800 : 600, height: 1.35),
            if (s.also case final a?) words(a, size: 8.4, color: _day.muted, height: 1.3),
          ],
        ),
      ],
    );
    if (!s.strong) return pw.Padding(padding: const pw.EdgeInsets.only(bottom: 5), child: row);
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 2, bottom: 6),
      padding: const pw.EdgeInsets.only(top: 7),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _c(_day.ink), width: .9)),
      ),
      child: row,
    );
  }

  pw.Widget values(PaperValues v) {
    pw.Widget cell(String s, {bool head = false, bool right = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: words(
        head ? s.toUpperCase() : s,
        size: head ? 6.9 : 9.8,
        weight: head ? 600 : 400,
        color: head ? _day.muted : _day.ink,
        spacing: head ? .6 : 0,
        height: 1.3,
        align: right ? pw.TextAlign.right : pw.TextAlign.left,
      ),
    );
    final (a, b, c, d) = v.headers;
    return pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(3.2),
        1: pw.FlexColumnWidth(2.2),
        2: pw.FlexColumnWidth(2.4),
        3: pw.FlexColumnWidth(1.3),
      },
      border: pw.TableBorder(horizontalInside: pw.BorderSide(color: _c(_day.hairline), width: .6)),
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _c(_day.hairlineStrong), width: .8)),
          ),
          repeat: true,
          children: [cell(a, head: true), cell(b, head: true), cell(c, head: true), cell(d, head: true)],
        ),
        for (final r in v.rows)
          pw.TableRow(
            children: [
              cell(r.name),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                child: words(r.value, size: 9.8, weight: 600, height: 1.3),
              ),
              cell(r.range ?? '—'),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                child: words(r.mark ?? '', size: 9.8, weight: 800, height: 1.3),
              ),
            ],
          ),
      ],
    );
  }

  /// The doses as dots: mint taken, peach taken late, an open ring skipped, a faint dot not marked.
  pw.Widget grid(PaperGrid g) {
    pw.Widget dot(PaperCell c) {
      const d = 9.0;
      return pw.Center(
        child: switch (c) {
          PaperCell.none => pw.SizedBox(width: d, height: d),
          PaperCell.taken => pw.Container(
            width: d,
            height: d,
            decoration: pw.BoxDecoration(color: _c(_day.mintDeep), shape: pw.BoxShape.circle),
          ),
          PaperCell.late => pw.Container(
            width: d,
            height: d,
            decoration: pw.BoxDecoration(color: _c(_day.peachDeep), shape: pw.BoxShape.circle),
          ),
          PaperCell.skipped => pw.Container(
            width: d,
            height: d,
            decoration: pw.BoxDecoration(
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: _c(_day.ink), width: 1.1),
            ),
          ),
          PaperCell.open => pw.Container(
            width: d * .55,
            height: d * .55,
            decoration: pw.BoxDecoration(color: _c(_day.dotIdle), shape: pw.BoxShape.circle),
          ),
        },
      );
    }

    pw.Widget legend(PaperCell c, String w) => pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        dot(c),
        pw.SizedBox(width: 4),
        words(w, size: 8.4, color: _day.muted, height: 1.2),
      ],
    );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Table(
          columnWidths: {
            0: const pw.FixedColumnWidth(70),
            for (var i = 0; i < g.days.length; i++) i + 1: const pw.FlexColumnWidth(),
          },
          children: [
            pw.TableRow(
              children: [
                pw.SizedBox(),
                for (final d in g.days)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 4),
                    child: words(d, size: 7, color: _day.muted, align: pw.TextAlign.center, height: 1.2),
                  ),
              ],
            ),
            for (final (label, cells) in g.rows)
              pw.TableRow(
                verticalAlignment: pw.TableCellVerticalAlignment.middle,
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 5),
                    child: words(label, size: 9.4, height: 1.2),
                  ),
                  for (final c in cells) dot(c),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            legend(PaperCell.taken, 'Taken'),
            legend(PaperCell.late, 'Taken late'),
            legend(PaperCell.skipped, 'Skipped'),
            legend(PaperCell.open, 'Not marked'),
          ],
        ),
      ],
    );
  }

  pw.Widget med(int n, PaperMed m) => pw.Container(
    margin: const pw.EdgeInsets.only(bottom: 9),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(
          width: 18,
          height: 18,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(color: _c(_t.$1), shape: pw.BoxShape.circle),
          child: words('$n', size: 8.4, weight: 800, color: _t.$3, height: 1),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              words(m.name, size: 11, weight: 600, height: 1.35),
              if (m.how case final h?) words(h, size: 10, height: 1.4),
              for (final l in m.lines) words(l, size: 8.8, color: _day.muted, height: 1.36),
            ],
          ),
        ),
      ],
    ),
  );

  pw.Widget sign(PaperSign s) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 18),
    padding: const pw.EdgeInsets.fromLTRB(14, 11, 14, 12),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _c(_day.hairlineStrong), width: .7),
      borderRadius: pw.BorderRadius.circular(12),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              words(s.label.toUpperCase(), size: 6.9, weight: 600, color: _day.muted, spacing: .7, height: 1.2),
              pw.SizedBox(height: 3),
              words(s.name, size: 11.5, weight: 800, height: 1.3),
              for (final l in s.lines) words(l, size: 8.8, color: _day.muted, height: 1.34),
            ],
          ),
        ),
        if (s.at case final at?) ...[
          pw.SizedBox(width: 12),
          pw.ConstrainedBox(
            constraints: const pw.BoxConstraints(maxWidth: 160),
            child: words(at, size: 8.8, color: _day.muted, align: pw.TextAlign.right, height: 1.34),
          ),
        ],
      ],
    ),
  );
}

/// The a, as the logo draws it (`living_a.dart`'s geometry): the bowl and stem in vermilion, the eyes in ink.
const _a =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-53 -52 125 106">'
    '<circle cx="0" cy="0" r="45" fill="none" stroke="#C8302B" stroke-width="16"/>'
    '<path d="M45 -44 V26 Q45 46 64 46" fill="none" stroke="#C8302B" stroke-width="16" stroke-linecap="round"/>'
    '<circle cx="-16" cy="-6" r="8" fill="#1A1410"/>'
    '<circle cx="16" cy="-6" r="8" fill="#1A1410"/>'
    '</svg>';
