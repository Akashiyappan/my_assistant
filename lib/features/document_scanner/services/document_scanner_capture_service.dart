import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

/// Abstraction for camera document capture and gallery image import.
abstract class DocumentScannerCaptureService {
  Future<List<String>> scanWithCamera({int pageLimit = 30});
  Future<List<String>> pickImagesFromDevice();
}

/// Offline Android capture implementation using Google ML Kit Document Scanner
/// (auto edge detection, auto/manual crop, multi-page capture) and [FilePicker].
class AndroidDocumentScannerCaptureService
    implements DocumentScannerCaptureService {
  @override
  Future<List<String>> scanWithCamera({int pageLimit = 30}) async {
    if (kIsWeb || !Platform.isAndroid) {
      throw UnsupportedError(
        'Camera document scanning requires an Android device. Use Import Images instead.',
      );
    }

    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg},
        mode: ScannerMode.full,
        pageLimit: pageLimit,
        isGalleryImport: true,
      ),
    );

    try {
      final result = await scanner.scanDocument();
      return (result.images ?? const [])
          .map(_normalizeFileUri)
          .where((path) => path.isNotEmpty)
          .toList();
    } finally {
      await scanner.close();
    }
  }

  @override
  Future<List<String>> pickImagesFromDevice() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    return picked.map((f) => f.path).whereType<String>().toList();
  }

  String _normalizeFileUri(String raw) {
    if (raw.startsWith('file://')) {
      return Uri.parse(raw).toFilePath();
    }
    return raw;
  }
}
