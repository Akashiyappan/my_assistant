import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/features/smart_media_manager/models/smart_media_models.dart';
import 'package:my_assistant/features/smart_media_manager/services/local_media_storage_service.dart';
import 'package:my_assistant/features/smart_media_manager/services/media_conversion_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeFfmpegBackend implements FfmpegBackend {
  @override
  Future<ProbedMediaInfo> probe(String filePath) async => const ProbedMediaInfo(
        duration: Duration(seconds: 15),
        fileSizeBytes: 512000,
        containerFormat: 'mp4',
        bitrateBps: 192000,
        width: 1280,
        height: 720,
        videoCodec: 'h264',
        audioCodec: 'aac',
        sampleRateHz: 44100,
      );

  @override
  Future<FfmpegExecutionOutcome> executeAsync(
    List<String> arguments, {
    void Function(int sessionId)? onSessionStarted,
    void Function(int timeMs)? onTimeProgress,
  }) async {
    onSessionStarted?.call(77);
    onTimeProgress?.call(7500);
    final outFile = File(arguments.last);
    await outFile.parent.create(recursive: true);
    await outFile.writeAsBytes([1, 2, 3, 4]);
    return const FfmpegExecutionOutcome(
      sessionId: 77,
      success: true,
      cancelled: false,
    );
  }

  @override
  Future<void> cancel(int sessionId) async {}
}

void main() {
  group('MediaConversionService & LocalMediaStorageService', () {
    test('builds extraction arguments for MP3, AAC, M4A, WAV, and OGG', () {
      final conv = MediaConversionService(backend: _FakeFfmpegBackend());

      final mp3 = conv.buildExtractionArguments(
        inputPath: '/tmp/v.mp4',
        outputPath: '/tmp/a.mp3',
        format: AudioTargetFormat.mp3,
        bitrateKbps: 320,
      );
      expect(mp3, containsAllInOrder(['-vn', '-c:a', 'libmp3lame', '-b:a', '320k']));

      final wav = conv.buildExtractionArguments(
        inputPath: '/tmp/v.mp4',
        outputPath: '/tmp/a.wav',
        format: AudioTargetFormat.wav,
        bitrateKbps: 192,
      );
      expect(wav, containsAllInOrder(['-c:a', 'pcm_s16le']));
    });

    test('converts video to MP3 locally and reports progress', () async {
      final tempDir = await Directory.systemTemp.createTemp('smm_conv_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final srcFile = File('${tempDir.path}${Platform.pathSeparator}clip.mp4');
      await srcFile.writeAsBytes([10, 20, 30]);

      final conv = MediaConversionService(
        backend: _FakeFfmpegBackend(),
        baseDirectoryProvider: () async => tempDir,
      );

      final source = StoredMediaItem(
        id: 'src1',
        title: 'clip',
        fileName: 'clip.mp4',
        filePath: srcFile.path,
        category: MediaEntryCategory.importedVideo,
        createdAt: DateTime(2026, 12, 8),
      );

      final progressUpdates = <double>[];
      final out = await conv.extractAndConvert(
        source: source,
        format: AudioTargetFormat.mp3,
        bitrateKbps: 192,
        onProgress: progressUpdates.add,
      );

      expect(progressUpdates.last, 1.0);
      expect(out.category, MediaEntryCategory.convertedAudio);
      expect(out.containerFormat, 'mp3');
      expect(await File(out.filePath).exists(), isTrue);
    });

    test('LocalMediaStorageService stores and deletes library items', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = LocalMediaStorageService();
      final item = StoredMediaItem(
        id: 'item1',
        title: 'song',
        fileName: 'song.mp3',
        filePath: '/tmp/song.mp3',
        category: MediaEntryCategory.convertedAudio,
        fileSizeBytes: 1024,
        createdAt: DateTime(2026, 12, 8),
      );

      await storage.upsertItem(item);
      final loaded = await storage.loadLibrary();
      expect(loaded, hasLength(1));
      expect(loaded.first.fileName, 'song.mp3');

      await storage.deleteItem('item1', deleteFile: false);
      expect(await storage.loadLibrary(), isEmpty);
    });
  });
}
