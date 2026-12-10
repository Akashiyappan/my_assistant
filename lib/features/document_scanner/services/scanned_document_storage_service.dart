import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/scanned_document_models.dart';

/// Offline local file and metadata storage for scanned documents.
class ScannedDocumentStorageService {
  static const String _storageKey = 'sky_assistant.scanned_documents.v1';

  Future<Directory> _rootDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final root = Directory('${appDir.path}/scanned_documents');
    if (!await root.exists()) {
      await root.create(recursive: true);
    }
    return root;
  }

  Future<Directory> documentDirectory(String documentId) async {
    final root = await _rootDirectory();
    final dir = Directory('${root.path}/$documentId');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<ScannedDocument>> loadDocuments() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(ScannedDocument.fromJson)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveDocuments(List<ScannedDocument> documents) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(documents.map((d) => d.toJson()).toList()),
    );
  }

  /// Copies a captured/imported image into [documentId]'s persistent directory.
  Future<String> copyOriginalImage({
    required String documentId,
    required String pageId,
    required String sourcePath,
  }) async {
    final dir = await documentDirectory(documentId);
    final ext = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'jpg';
    final safeExt = const {'jpg', 'jpeg', 'png', 'webp'}.contains(ext)
        ? ext
        : 'jpg';
    final destPath = '${dir.path}/${pageId}_orig.$safeExt';
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  Future<String> processedImagePath({
    required String documentId,
    required String pageId,
    int revision = 0,
  }) async {
    final dir = await documentDirectory(documentId);
    return '${dir.path}/${pageId}_proc_$revision.jpg';
  }

  Future<String> pdfOutputPath({
    required String documentId,
    required String title,
  }) async {
    final dir = await documentDirectory(documentId);
    final safe = _sanitizeFileName(title);
    return '${dir.path}/$safe.pdf';
  }

  Future<void> deleteFileIfExists(String? path) async {
    if (path == null || path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteDocumentDirectory(String documentId) async {
    final root = await _rootDirectory();
    final dir = Directory('${root.path}/$documentId');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  String _sanitizeFileName(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]+'), '');
    final collapsed = cleaned.replaceAll(RegExp(r'\s+'), '_');
    return collapsed.isEmpty ? 'Scanned_Document' : collapsed;
  }
}
