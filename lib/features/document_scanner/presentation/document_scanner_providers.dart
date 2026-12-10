import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/ui/utilities/utilities_provider.dart';
import '../models/scanned_document_models.dart';
import '../services/document_image_processor.dart';
import '../services/document_pdf_service.dart';
import '../services/document_scanner_capture_service.dart';
import '../services/scanned_document_storage_service.dart';

final documentScannerCaptureServiceProvider =
    Provider<DocumentScannerCaptureService>(
      (_) => AndroidDocumentScannerCaptureService(),
    );

final documentImageProcessorProvider = Provider<DocumentImageProcessor>(
  (_) => DocumentImageProcessor(),
);

final documentPdfServiceProvider = Provider<DocumentPdfService>(
  (_) => DocumentPdfService(),
);

final scannedDocumentStorageProvider = Provider<ScannedDocumentStorageService>(
  (_) => ScannedDocumentStorageService(),
);

final scannedDocumentsProvider =
    AsyncNotifierProvider<ScannedDocumentsNotifier, List<ScannedDocument>>(
      ScannedDocumentsNotifier.new,
    );

class ScannedDocumentsNotifier extends AsyncNotifier<List<ScannedDocument>> {
  DocumentScannerCaptureService get _capture =>
      ref.read(documentScannerCaptureServiceProvider);
  DocumentImageProcessor get _processor =>
      ref.read(documentImageProcessorProvider);
  DocumentPdfService get _pdf => ref.read(documentPdfServiceProvider);
  ScannedDocumentStorageService get _storage =>
      ref.read(scannedDocumentStorageProvider);

  @override
  Future<List<ScannedDocument>> build() async {
    return _storage.loadDocuments();
  }

  Future<ScannedDocument?> createFromCamera({
    ScanFilter defaultFilter = ScanFilter.enhanced,
  }) async {
    final paths = await _capture.scanWithCamera();
    if (paths.isEmpty) return null;
    return _createDocumentFromPaths(
      paths,
      autoDetectCrop: false,
      defaultFilter: defaultFilter,
    );
  }

  Future<ScannedDocument?> createFromGallery({
    ScanFilter defaultFilter = ScanFilter.enhanced,
  }) async {
    final paths = await _capture.pickImagesFromDevice();
    if (paths.isEmpty) return null;
    return _createDocumentFromPaths(
      paths,
      autoDetectCrop: true,
      defaultFilter: defaultFilter,
    );
  }

  Future<ScannedDocument?> addPagesFromCamera(String documentId) async {
    final paths = await _capture.scanWithCamera();
    if (paths.isEmpty) return null;
    return addPagesFromPaths(documentId, paths, autoDetectCrop: false);
  }

  Future<ScannedDocument?> addPagesFromGallery(String documentId) async {
    final paths = await _capture.pickImagesFromDevice();
    if (paths.isEmpty) return null;
    return addPagesFromPaths(documentId, paths, autoDetectCrop: true);
  }

  Future<ScannedDocument> _createDocumentFromPaths(
    List<String> sourcePaths, {
    required bool autoDetectCrop,
    ScanFilter defaultFilter = ScanFilter.enhanced,
  }) async {
    final now = DateTime.now();
    final docId = 'scan_${now.microsecondsSinceEpoch}';
    final title = _defaultTitle(now);

    final pages = await _ingestPages(
      documentId: docId,
      sourcePaths: sourcePaths,
      autoDetectCrop: autoDetectCrop,
      filter: defaultFilter,
    );

    final doc = ScannedDocument(
      id: docId,
      title: title,
      createdAt: now,
      updatedAt: now,
      pages: pages,
    );

    final current = state.value ?? await _storage.loadDocuments();
    final next = [doc, ...current];
    await _persist(next);
    ref
        .read(utilitiesProvider.notifier)
        .logActivity(
          'Document Scanner',
          'Scanned "${doc.title}" (${doc.pageCount} page${doc.pageCount == 1 ? '' : 's'})',
        );
    return doc;
  }

  Future<ScannedDocument?> addPagesFromPaths(
    String documentId,
    List<String> sourcePaths, {
    bool autoDetectCrop = true,
  }) async {
    if (sourcePaths.isEmpty) return null;
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) return null;

    final defaultFilter =
        doc.pages.lastOrNull?.filter ?? ScanFilter.enhanced;
    final newPages = await _ingestPages(
      documentId: documentId,
      sourcePaths: sourcePaths,
      autoDetectCrop: autoDetectCrop,
      filter: defaultFilter,
    );

    await _storage.deleteFileIfExists(doc.pdfPath);
    final updated = doc.copyWith(
      pages: [...doc.pages, ...newPages],
      updatedAt: DateTime.now(),
      clearPdfPath: true,
    );
    await _replaceDocument(updated);
    return updated;
  }

  Future<List<ScannedPage>> _ingestPages({
    required String documentId,
    required List<String> sourcePaths,
    required bool autoDetectCrop,
    required ScanFilter filter,
  }) async {
    final pages = <ScannedPage>[];
    var seq = 0;
    for (final src in sourcePaths) {
      seq++;
      final pageId = 'p_${DateTime.now().microsecondsSinceEpoch}_$seq';
      final origPath = await _storage.copyOriginalImage(
        documentId: documentId,
        pageId: pageId,
        sourcePath: src,
      );
      final quad = autoDetectCrop
          ? await _processor.detectDocumentEdges(origPath)
          : null;
      final procPath = await _storage.processedImagePath(
        documentId: documentId,
        pageId: pageId,
        revision: 1,
      );
      await _processor.processPage(
        sourcePath: origPath,
        outputPath: procPath,
        filter: filter,
        cropQuad: quad,
      );
      pages.add(
        ScannedPage(
          id: pageId,
          originalPath: origPath,
          processedPath: procPath,
          filter: filter,
          cropQuad: quad,
        ),
      );
    }
    return pages;
  }

  Future<ScannedDocument?> updatePage({
    required String documentId,
    required String pageId,
    ScanFilter? filter,
    int? rotationDegrees,
    ScanQuad? cropQuad,
    bool clearCropQuad = false,
  }) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) return null;

    final updatedPages = <ScannedPage>[];
    for (final page in doc.pages) {
      if (page.id != pageId) {
        updatedPages.add(page);
        continue;
      }
      final nextFilter = filter ?? page.filter;
      final nextRotation = (rotationDegrees ?? page.rotationDegrees) % 360;
      final nextQuad = clearCropQuad ? null : (cropQuad ?? page.cropQuad);
      final nextProc = await _storage.processedImagePath(
        documentId: documentId,
        pageId: page.id,
        revision: DateTime.now().microsecondsSinceEpoch,
      );
      await _processor.processPage(
        sourcePath: page.originalPath,
        outputPath: nextProc,
        filter: nextFilter,
        rotationDegrees: nextRotation,
        cropQuad: nextQuad,
      );
      if (page.processedPath != page.originalPath) {
        await _storage.deleteFileIfExists(page.processedPath);
      }
      updatedPages.add(
        page.copyWith(
          processedPath: nextProc,
          filter: nextFilter,
          rotationDegrees: nextRotation,
          cropQuad: nextQuad,
          clearCropQuad: clearCropQuad,
        ),
      );
    }

    await _storage.deleteFileIfExists(doc.pdfPath);
    final updated = doc.copyWith(
      pages: updatedPages,
      updatedAt: DateTime.now(),
      clearPdfPath: true,
    );
    await _replaceDocument(updated);
    return updated;
  }

  Future<ScannedDocument?> applyFilterToAllPages({
    required String documentId,
    required ScanFilter filter,
  }) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) return null;

    final updatedPages = <ScannedPage>[];
    for (final page in doc.pages) {
      final nextProc = await _storage.processedImagePath(
        documentId: documentId,
        pageId: page.id,
        revision: DateTime.now().microsecondsSinceEpoch,
      );
      await _processor.processPage(
        sourcePath: page.originalPath,
        outputPath: nextProc,
        filter: filter,
        rotationDegrees: page.rotationDegrees,
        cropQuad: page.cropQuad,
      );
      if (page.processedPath != page.originalPath) {
        await _storage.deleteFileIfExists(page.processedPath);
      }
      updatedPages.add(
        page.copyWith(processedPath: nextProc, filter: filter),
      );
    }

    await _storage.deleteFileIfExists(doc.pdfPath);
    final updated = doc.copyWith(
      pages: updatedPages,
      updatedAt: DateTime.now(),
      clearPdfPath: true,
    );
    await _replaceDocument(updated);
    return updated;
  }

  Future<ScannedDocument?> reorderPages({
    required String documentId,
    required int oldIndex,
    required int newIndex,
    bool alreadyAdjusted = false,
  }) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) return null;

    final pages = [...doc.pages];
    if (oldIndex < 0 || oldIndex >= pages.length) return doc;
    var target = newIndex;
    if (!alreadyAdjusted && oldIndex < target) target -= 1;
    target = target.clamp(0, pages.length - 1);
    final moved = pages.removeAt(oldIndex);
    pages.insert(target, moved);

    await _storage.deleteFileIfExists(doc.pdfPath);
    final updated = doc.copyWith(
      pages: pages,
      updatedAt: DateTime.now(),
      clearPdfPath: true,
    );
    await _replaceDocument(updated);
    return updated;
  }

  Future<ScannedDocument?> removePage({
    required String documentId,
    required String pageId,
  }) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null || doc.pages.length <= 1) return doc;

    final removed = doc.pages.where((p) => p.id == pageId).firstOrNull;
    final remaining = doc.pages.where((p) => p.id != pageId).toList();
    if (removed != null) {
      await _storage.deleteFileIfExists(removed.originalPath);
      await _storage.deleteFileIfExists(removed.processedPath);
    }
    await _storage.deleteFileIfExists(doc.pdfPath);
    final updated = doc.copyWith(
      pages: remaining,
      updatedAt: DateTime.now(),
      clearPdfPath: true,
    );
    await _replaceDocument(updated);
    return updated;
  }

  Future<ScannedDocument?> renameDocument({
    required String documentId,
    required String newTitle,
  }) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return null;
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) return null;

    await _storage.deleteFileIfExists(doc.pdfPath);
    final updated = doc.copyWith(
      title: trimmed,
      updatedAt: DateTime.now(),
      clearPdfPath: true,
    );
    await _replaceDocument(updated);
    return updated;
  }

  Future<String> exportPdf(String documentId) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) {
      throw StateError('Document not found.');
    }

    final outputPath = await _storage.pdfOutputPath(
      documentId: doc.id,
      title: doc.title,
    );
    await _pdf.exportPdf(document: doc, outputPath: outputPath);

    final updated = doc.copyWith(
      pdfPath: outputPath,
      updatedAt: DateTime.now(),
    );
    await _replaceDocument(updated);
    ref
        .read(utilitiesProvider.notifier)
        .logActivity(
          'Document Scanner',
          'Exported "${doc.title}.pdf" (${doc.pageCount} page${doc.pageCount == 1 ? '' : 's'})',
        );
    return outputPath;
  }

  Future<int> saveJpgsToGallery(String documentId) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) throw StateError('Document not found.');
    final count = await _pdf.saveJpgPagesToGallery(doc);
    ref
        .read(utilitiesProvider.notifier)
        .logActivity(
          'Document Scanner',
          'Saved $count JPG page(s) from "${doc.title}" to Gallery',
        );
    return count;
  }

  Future<void> sharePdf(String documentId) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) throw StateError('Document not found.');
    final pdfPath = doc.pdfPath ?? await exportPdf(documentId);
    await _pdf.sharePdf(pdfPath, '${doc.title}.pdf');
  }

  Future<void> shareJpgs(String documentId) async {
    final current = state.value ?? await _storage.loadDocuments();
    final doc = current.where((d) => d.id == documentId).firstOrNull;
    if (doc == null) throw StateError('Document not found.');
    await _pdf.shareJpgPages(doc.pages, doc.title);
  }

  Future<void> deleteDocument(String documentId) async {
    final current = state.value ?? await _storage.loadDocuments();
    final next = current.where((d) => d.id != documentId).toList();
    await _storage.deleteDocumentDirectory(documentId);
    await _persist(next);
  }

  Future<void> _replaceDocument(ScannedDocument updated) async {
    final current = state.value ?? await _storage.loadDocuments();
    final next = [
      updated,
      ...current.where((d) => d.id != updated.id),
    ];
    await _persist(next);
  }

  Future<void> _persist(List<ScannedDocument> next) async {
    await _storage.saveDocuments(next);
    state = AsyncValue.data(next);
  }

  String _defaultTitle(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return 'Scan ${dt.year}-$m-$d $h:$min';
  }
}
