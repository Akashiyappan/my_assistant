import 'dart:io';

import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/scanned_document_models.dart';

/// Pure-Dart offline PDF & JPG exporter and sharer for scanned documents.
class DocumentPdfService {
  /// Builds a multi-page PDF from [document] pages and writes it to [outputPath].
  Future<String> exportPdf({
    required ScannedDocument document,
    required String outputPath,
  }) async {
    if (document.pages.isEmpty) {
      throw StateError('Add at least one page before exporting PDF.');
    }

    final pdf = pw.Document(title: document.title, creator: 'Sky Assistant');

    for (final page in document.pages) {
      final file = File(page.processedPath);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      final isLandscape =
          decoded != null && decoded.width > decoded.height * 1.05;
      final format = isLandscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;
      final imageProvider = pw.MemoryImage(bytes);

      pdf.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(14),
          build: (_) => pw.Center(
            child: pw.Image(imageProvider, fit: pw.BoxFit.contain),
          ),
        ),
      );
    }

    final outFile = File(outputPath);
    await outFile.parent.create(recursive: true);
    await outFile.writeAsBytes(await pdf.save(), flush: true);
    return outputPath;
  }

  /// Saves all processed JPG pages to the Android Photo Gallery.
  Future<int> saveJpgPagesToGallery(ScannedDocument document) async {
    final granted = await Gal.hasPermission(toAlbum: true);
    if (!granted) {
      final requested = await Gal.requestPermission(toAlbum: true);
      if (!requested) {
        throw StateError('Gallery permission is required to save JPG images.');
      }
    }

    var savedCount = 0;
    for (final page in document.pages) {
      final file = File(page.processedPath);
      if (!await file.exists()) continue;
      await Gal.putImage(file.path, album: 'Sky Assistant Scans');
      savedCount++;
    }
    return savedCount;
  }

  /// Shares the exported PDF file using the Android share sheet.
  Future<void> sharePdf(String pdfPath, String title) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(pdfPath, mimeType: 'application/pdf')],
        text: title,
      ),
    );
  }

  /// Shares one or more processed JPG pages using the Android share sheet.
  Future<void> shareJpgPages(List<ScannedPage> pages, String title) async {
    final xFiles = <XFile>[];
    for (final page in pages) {
      final file = File(page.processedPath);
      if (await file.exists()) {
        xFiles.add(XFile(file.path, mimeType: 'image/jpeg'));
      }
    }
    if (xFiles.isEmpty) {
      throw StateError('No scanned images found to share.');
    }
    await SharePlus.instance.share(ShareParams(files: xFiles, text: title));
  }
}
