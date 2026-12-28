// PDFs made on the phone from the record (lib/core/pdf). PDF-01..PDF-11.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:apnedoctors/core/pdf/paper.dart';
import 'package:apnedoctors/core/pdf/paper_pdf.dart';
import 'package:apnedoctors/core/pdf/share_pdf.dart';
import 'package:apnedoctors/features/abroad/abroad.dart';
import 'package:apnedoctors/features/abroad/abroad_memory.dart';
import 'package:apnedoctors/features/partners/orders.dart' show rupees;
import 'package:apnedoctors/screens/patient/p5_abroad_live.dart';
import 'package:flutter_test/flutter_test.dart';

/// Writes the PDF where a person can look at it, when PAPER_OUT names a folder (never in CI).
void keep(String name, List<int> bytes) {
  final out = Platform.environment['PAPER_OUT'];
  if (out == null || out.isEmpty) return;
  File('$out/$name').writeAsBytesSync(bytes);
}

/// The page objects in an uncompressed-or-not PDF: each page writes `/Type /Page` once.
int pages(List<int> bytes) => RegExp(r'/Type\s*/Page(?![s\w])').allMatches(latin1.decode(bytes)).length;

Future<(AbCase, AbRequest, AbQuote)> sampleQuote() async {
  final s = MemoryAbroadService.sample();
  final k = (await s.mine()).value!.kase!;
  final r = k.requests.firstWhere((r) => r.current != null);
  return (k, r, r.current!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 28, 10, 40);

  group('the quote (AB7-one)', () {
    test('PDF-01 AB-PDF-01 every line of the quote is on the paper as written, both fees, the whole trip', () async {
      final (k, r, q) = await sampleQuote();
      final d = quoteDoc(q, r, kase: k, forName: 'Maya Patel', now: now, phoneOffset: const Duration(hours: -5));
      final w = d.words;
      expect(w, contains(r.hospital));
      expect(w, contains(q.doctorName));
      for (final l in q.lines) {
        expect(w, contains(l.what));
        expect(w, contains(rupees(l.paise)));
      }
      expect(w, contains(rupees(q.packagePaise)));
      expect(w, contains(q.notIncluded));
      expect(w, contains(q.complicationRule));
      if (q.caseFeePaise case final f?) expect(w, contains(AbroadWords.caseFee(f)));
      if (q.hospitalShare case final s?) expect(w, contains(AbroadWords.share(s, q.sharePaise ?? 0)));
      expect(w, contains('Maya Patel'));
      expect(w.join(' '), contains('India time'));
      // the time where they live too
      expect(d.blocks.whereType<PaperText>().where((t) => t.muted).isNotEmpty, isTrue);
      expect(w, contains('Written by the hospital. ApneDoctors never changes a word of it.'));
      expect(w, contains(AbroadWords.order));
    });

    test('PDF-06 the file name says what it is and nothing about the person', () async {
      final (k, r, q) = await sampleQuote();
      final d = quoteDoc(q, r, kase: k, forName: 'Maya Patel', now: now);
      expect(d.fileName, startsWith('ApneDoctors quote ${q.version} '));
      expect(d.fileName, endsWith('2026-12-28.pdf'));
      expect(d.fileName.contains('Maya'), isFalse);
      expect(RegExp(r'^[A-Za-z0-9 \-]+\.pdf$').hasMatch(d.fileName), isTrue);
    });

    test('PDF-15 an older version says so at the top', () async {
      final (k, r, q) = await sampleQuote();
      final old = AbQuote(
        id: 'old',
        requestId: q.requestId,
        version: 1,
        status: AbQuoteStatus.superseded,
        doctorName: q.doctorName,
        doctorReg: q.doctorReg,
        firstDay: q.firstDay,
        firstTime: q.firstTime,
        nightsHospital: q.nightsHospital,
        nightsCity: q.nightsCity,
        notIncluded: q.notIncluded,
        complicationRule: q.complicationRule,
        validUntil: q.validUntil,
        packagePaise: q.packagePaise,
      );
      expect(quoteDoc(old, r, kase: k, now: now).stamp, contains('older version'));
      expect(quoteDoc(q, r, kase: k, now: now).stamp, isNull);
    });

    test('PDF-02 PDF-07 the quote is a real A4 PDF with its own title', () async {
      final (k, r, q) = await sampleQuote();
      final d = quoteDoc(q, r, kase: k, forName: 'Maya Patel', now: now, phoneOffset: const Duration(hours: -5));
      keep('quote.pdf', await paperPdf(d));
      final bytes = await paperPdf(d, compress: false);
      expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
      expect(pages(bytes), greaterThanOrEqualTo(1));
      expect(RegExp(r'/MediaBox\s*\[0 0 595\.27\d* 841\.88\d*\]').hasMatch(latin1.decode(bytes)), isTrue);
    });
  });

  group('the paper itself', () {
    PaperDoc doc(
      List<PaperBlock> blocks, {
      String issuer = 'Sahyog Hospital',
      List<(String, String)> about = const [],
    }) => PaperDoc(
      kind: 'Test',
      tone: PaperTone.report,
      issuer: issuer,
      about: about,
      blocks: blocks,
      madeAt: now,
      fileName: 'x.pdf',
      title: 'x',
    );

    test('PDF-02 a long paper carries on over pages, every page with its footer', () async {
      final long = [
        for (var i = 0; i < 70; i++) ...[
          PaperHeading('Part $i'),
          PaperText(
            'Line $i, as written by the hospital, long enough to wrap across the width of the page more than once.',
          ),
          PaperSum('Line $i', rupees(1000000 + i)),
        ],
      ];
      final bytes = await paperPdf(doc(long), compress: false);
      keep('long.pdf', bytes);
      expect(pages(bytes), greaterThan(3));
    });

    test('PDF-09 one very long word (a link, an email) wraps instead of breaking the page', () async {
      final word = 'https://example.org/${'a' * 400}';
      final bytes = await paperPdf(doc([PaperText(word), PaperSum(word, '₹1,00,000')]), compress: false);
      expect(pages(bytes), greaterThanOrEqualTo(1));
    });

    test('PDF-03 a word the font can\'t draw goes through the phone\'s own engine, never dropped', () async {
      final asked = <String>[];
      Future<PaperInk?> raster(String w, double size, int weight, Color c) async {
        asked.add(w);
        return null; // the phone couldn't: the word still goes in as text
      }

      final bytes = await paperPdf(
        doc([const PaperText('Priya प्रिया शर्मा, ✓ done')], about: const [('For', 'પ્રિયા')]),
        raster: raster,
      );
      expect(asked, containsAll(['प्रिया', 'शर्मा', '✓', 'પ્રિયા']));
      expect(asked.contains('Priya'), isFalse);
      expect(latin1.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('PDF-03 drawn words are placed in the line as pictures', () async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );
      Future<PaperInk?> raster(String w, double size, int weight, Color c) async => PaperInk(png, 20, 12, 9);
      final bytes = await paperPdf(doc([const PaperText('Priya प्रिया')]), raster: raster, compress: false);
      expect(RegExp(r'/Subtype\s*/Image').hasMatch(latin1.decode(bytes)), isTrue);
    });

    test('PDF-04 μ prints as the micro sign the font has, so units never come out boxed', () async {
      final asked = <String>[];
      await paperPdf(
        doc([
          const PaperValues([PaperValue('Vitamin B12', '310 μg/L', range: '200–900', mark: '')]),
        ]),
        raster: (w, s, wt, c) async {
          asked.add(w);
          return null;
        },
      );
      expect(asked, isEmpty);
    });

    test('PDF-10 every block kind lays out on the page', () async {
      final bytes = await paperPdf(
        doc(
          const [
            PaperHeading('Tests'),
            PaperValues([
              PaperValue('Haemoglobin', '11.2 g/dL', range: '12.0–15.5', mark: 'L'),
              PaperValue('WBC', '7,400 /µL', range: '4,000–11,000'),
            ]),
            PaperHeading('Medicines'),
            PaperMeds([
              PaperMed(
                'Paracetamol 500 mg tablet',
                how: '1 tablet · morning and night · after food · 3 days',
                lines: ['For fever'],
              ),
            ]),
            PaperBullets(['Drink water', 'Rest']),
            PaperFields([('Seen', 'Mon 28 Dec'), ('Room', '4')]),
            PaperRule(),
            PaperText('A note', muted: true),
          ],
          about: const [('For', 'Priya Sharma'), ('Age', '22')],
        ),
      );
      keep('blocks.pdf', bytes);
      expect(pages(bytes), 1);
    });
  });

  group('sharing it', () {
    test('PDF-08 a PDF the phone can\'t make says so and points to text; a share sheet that fails says so', () async {
      final (_, r, q) = await sampleQuote();
      final doc = quoteDoc(q, r);
      expect(await sharePaper(doc, make: (_) async => throw StateError('no memory')), PaperWords.failed);
      expect(
        await sharePaper(doc, make: (_) async => Uint8List(4), share: (_, _) async => throw StateError('closed')),
        PaperWords.notOpened,
      );
      Uint8List? offered;
      expect(await sharePaper(doc, make: (_) async => Uint8List(4), share: (b, _) async => offered = b), isNull);
      expect(offered, hasLength(4));
    });
  });
}
