import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/smart_media_models.dart';

class ShareImportException implements Exception {
  const ShareImportException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Handles device video picking, Android Share Intent receiving,
/// saving to gallery/local storage, and native sharing.
class ShareImportService {
  ShareImportService({
    Future<Directory> Function()? baseDirectoryProvider,
  }) : _baseDirectoryProvider =
            baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  static const MethodChannel _methodChannel =
      MethodChannel('my_assistant/share_intent');
  static const EventChannel _eventChannel =
      EventChannel('my_assistant/share_intent_events');

  final Future<Directory> Function() _baseDirectoryProvider;

  /// Reads an initial shared video/audio file if the app was cold-started via Share.
  Future<IncomingSharedMedia?> getInitialSharedMedia() async {
    if (!Platform.isAndroid) return null;
    try {
      final result = await _methodChannel
          .invokeMapMethod<String, dynamic>('getInitialSharedMedia');
      return _parseSharedMap(result);
    } catch (_) {
      return null;
    }
  }

  /// Streams shared video/audio files delivered while the app is already running.
  Stream<IncomingSharedMedia> sharedMediaStream() {
    if (!Platform.isAndroid) return const Stream.empty();
    return _eventChannel
        .receiveBroadcastStream()
        .map((event) =>
            event is Map ? _parseSharedMap(Map<String, dynamic>.from(event)) : null)
        .where((item) => item != null)
        .cast<IncomingSharedMedia>();
  }

  Future<StoredMediaItem?> pickLocalVideo() async {
    final picked = await FilePicker.pickFile(
      type: FileType.video,
    );
    if (picked == null || picked.path == null || picked.path!.isEmpty) {
      return null;
    }
    return _copyIntoManagedStorage(
      sourcePath: picked.path!,
      originalName: picked.name,
      category: MediaEntryCategory.importedVideo,
    );
  }

  Future<StoredMediaItem> importSharedMedia(IncomingSharedMedia shared) {
    final isAudio = shared.mimeType.startsWith('audio/');
    return _copyIntoManagedStorage(
      sourcePath: shared.path,
      originalName: shared.name,
      mimeType: shared.mimeType,
      category: isAudio
          ? MediaEntryCategory.downloadedAudio
          : MediaEntryCategory.importedVideo,
    );
  }

  Future<void> saveVideoToGallery(StoredMediaItem item) async {
    final file = File(item.filePath);
    if (!await file.exists()) {
      throw const ShareImportException('Video file no longer exists on disk.');
    }

    final hasPerm = await Gal.hasPermission(toAlbum: false);
    if (!hasPerm) {
      final granted = await Gal.requestPermission(toAlbum: false);
      if (!granted) {
        throw const ShareImportException(
          'Photo library permission is needed to save video to Gallery.',
        );
      }
    }

    try {
      await Gal.putVideo(item.filePath);
    } on GalException catch (error) {
      throw ShareImportException('Could not save to gallery: ${error.type.message}');
    }
  }

  Future<String> saveAudioLocally(StoredMediaItem item) async {
    final source = File(item.filePath);
    if (!await source.exists()) {
      throw const ShareImportException('Audio file no longer exists.');
    }

    Directory? exportDir;
    if (Platform.isAndroid || Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      exportDir = await getDownloadsDirectory();
    }
    exportDir ??= await getApplicationDocumentsDirectory();

    final targetDir = Directory(
      '${exportDir.path}${Platform.pathSeparator}MyAssistantAudio',
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = item.containerFormat ?? 'mp3';
    final baseName = item.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '_')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final dest = await _resolveUniqueFile(
      targetDir,
      baseName.isEmpty ? 'audio' : baseName,
      ext,
    );

    await _streamCopy(source, dest);
    return dest.path;
  }

  Future<void> shareMedia(StoredMediaItem item) async {
    final file = File(item.filePath);
    if (!await file.exists()) {
      throw const ShareImportException('Cannot share: file does not exist.');
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(item.filePath, mimeType: item.mimeType)],
        text: item.title,
      ),
    );
  }

  Future<StoredMediaItem> _copyIntoManagedStorage({
    required String sourcePath,
    required String originalName,
    required MediaEntryCategory category,
    String? mimeType,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const ShareImportException('Selected file does not exist.');
    }

    final baseDir = await _baseDirectoryProvider();
    final targetDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}smart_media_manager${Platform.pathSeparator}imported',
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = _extOf(originalName);
    final base = _baseOf(originalName)
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '_')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final dest = await _resolveUniqueFile(
      targetDir,
      base.isEmpty ? 'media' : base,
      ext.isEmpty ? 'mp4' : ext,
    );

    await _streamCopy(source, dest);
    final size = await dest.length();
    final fileName = dest.uri.pathSegments.last;

    return StoredMediaItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: _baseOf(fileName),
      fileName: fileName,
      filePath: dest.path,
      category: category,
      mimeType: mimeType,
      containerFormat: ext.isEmpty ? 'mp4' : ext,
      fileSizeBytes: size,
      createdAt: DateTime.now(),
    );
  }

  Future<File> _resolveUniqueFile(
    Directory dir,
    String baseName,
    String extension,
  ) async {
    var candidate = File(
      '${dir.path}${Platform.pathSeparator}$baseName.$extension',
    );
    var counter = 1;
    while (await candidate.exists()) {
      candidate = File(
        '${dir.path}${Platform.pathSeparator}$baseName ($counter).$extension',
      );
      counter++;
    }
    return candidate;
  }

  IncomingSharedMedia? _parseSharedMap(Map<String, dynamic>? map) {
    if (map == null) return null;
    final path = map['path']?.toString();
    if (path == null || path.isEmpty) return null;
    return IncomingSharedMedia(
      path: path,
      name: map['name']?.toString() ?? 'shared_media.mp4',
      mimeType: map['mimeType']?.toString() ?? 'video/mp4',
    );
  }

  Future<void> _streamCopy(File source, File destination) async {
    final sink = destination.openWrite();
    try {
      await sink.addStream(source.openRead());
    } finally {
      await sink.close();
    }
  }

  String _extOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot >= 0 && dot < name.length - 1
        ? name.substring(dot + 1).toLowerCase()
        : '';
  }

  String _baseOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }
}
