import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'paper.dart';
import 'paper_pdf.dart';

/// What the person reads when a PDF can't be made or handed on (PDF-08).
abstract final class PaperWords {
  static const shareAsPdf = 'Share as a PDF';
  static const failed = 'The PDF couldn’t be made on this phone. Share it as text instead.';
  static const notOpened = 'That didn’t open on this phone.';
}

/// Hands the PDF's bytes to the phone's share sheet (save to Files, print, send).
Future<void> _shareSheet(Uint8List bytes, PaperDoc doc) => SharePlus.instance.share(
  ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: doc.fileName)],
    fileNameOverrides: [doc.fileName],
    subject: doc.title,
  ),
);

/// Makes the paper as a PDF on the phone and offers it. Null when it was offered, else the words to show: it couldn't
/// be made (PDF-08), or the share sheet didn't open.
Future<String?> sharePaper(
  PaperDoc doc, {
  Future<Uint8List> Function(PaperDoc doc) make = paperPdf,
  Future<void> Function(Uint8List bytes, PaperDoc doc) share = _shareSheet,
}) async {
  final Uint8List bytes;
  try {
    bytes = await make(doc);
  } catch (_) {
    return PaperWords.failed;
  }
  try {
    await share(bytes, doc);
    return null;
  } catch (_) {
    return PaperWords.notOpened;
  }
}

/// What the screens call. Tests swap it.
final pdfSharerProvider = Provider<Future<String?> Function(PaperDoc doc)>((ref) => sharePaper);
