import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path_provider/path_provider.dart';

import '../models/smart_media_models.dart';

class MediaConversionException implements Exception {
  const MediaConversionException(this.message, {this.isCancelled = false});
  final String message;
  final bool isCancelled;

  @override
  String toString() => message;
}

class FfmpegExecutionOutcome {
  const FfmpegExecutionOutcome({
    required this.sessionId,
    required this.success,
    required this.cancelled,
    this.logs = '',
  });

  final int sessionId;
  final bool success;
  final bool cancelled;
  final String logs;
}

class ProbedMediaInfo {
  const ProbedMediaInfo({
    this.duration,
    this.fileSizeBytes,
    this.containerFormat,
    this.bitrateBps,
    this.width,
    this.height,
    this.videoCodec,
    this.audioCodec,
    this.sampleRateHz,
  });

  final Duration? duration;
  final int? fileSizeBytes;
  final String? containerFormat;
  final int? bitrateBps;
  final int? width;
  final int? height;
  final String? videoCodec;
  final String? audioCodec;
  final int? sampleRateHz;

  bool get hasVideo => videoCodec != null && videoCodec!.isNotEmpty;
  bool get hasAudio => audioCodec != null && audioCodec!.isNotEmpty;
}

abstract class FfmpegBackend {
  Future<ProbedMediaInfo> probe(String filePath);

  Future<FfmpegExecutionOutcome> executeAsync(
    List<String> arguments, {
    void Function(int sessionId)? onSessionStarted,
    void Function(int timeMs)? onTimeProgress,
  });

  Future<void> cancel(int sessionId);
}

class DefaultFfmpegBackend implements FfmpegBackend {
  @override
  Future<ProbedMediaInfo> probe(String filePath) async {
    final session = await FFprobeKit.getMediaInformation(filePath);
    final info = session.getMediaInformation();
    if (info == null) {
      return ProbedMediaInfo(
        fileSizeBytes: await _safeLength(filePath),
      );
    }

    final durationSec = double.tryParse(info.getDuration() ?? '');
    final bitrate = int.tryParse(info.getBitrate() ?? '');
    final size = int.tryParse(info.getSize() ?? '') ??
        await _safeLength(filePath);

    int? width;
    int? height;
    String? videoCodec;
    String? audioCodec;
    int? sampleRate;

    for (final stream in info.getStreams()) {
      final type = stream.getType();
      if (type == 'video' && videoCodec == null) {
        videoCodec = stream.getCodec();
        width = stream.getWidth();
        height = stream.getHeight();
      } else if (type == 'audio' && audioCodec == null) {
        audioCodec = stream.getCodec();
        sampleRate = int.tryParse(stream.getSampleRate() ?? '');
      }
    }

    return ProbedMediaInfo(
      duration: durationSec == null
          ? null
          : Duration(milliseconds: (durationSec * 1000).round()),
      fileSizeBytes: size,
      containerFormat: info.getFormat()?.split(',').first,
      bitrateBps: bitrate,
      width: width,
      height: height,
      videoCodec: videoCodec,
      audioCodec: audioCodec,
      sampleRateHz: sampleRate,
    );
  }

  @override
  Future<FfmpegExecutionOutcome> executeAsync(
    List<String> arguments, {
    void Function(int sessionId)? onSessionStarted,
    void Function(int timeMs)? onTimeProgress,
  }) async {
    final completer = Completer<FfmpegExecutionOutcome>();

    final session = await FFmpegKit.executeWithArgumentsAsync(
      arguments,
      (completedSession) async {
        final returnCode = await completedSession.getReturnCode();
        final logs = await completedSession.getAllLogsAsString() ?? '';
        if (!completer.isCompleted) {
          completer.complete(
            FfmpegExecutionOutcome(
              sessionId: completedSession.getSessionId() ?? 0,
              success: ReturnCode.isSuccess(returnCode),
              cancelled: ReturnCode.isCancel(returnCode),
              logs: logs,
            ),
          );
        }
      },
      null,
      (stats) {
        if (onTimeProgress != null) {
          onTimeProgress(stats.getTime());
        }
      },
    );

    final sid = session.getSessionId();
    if (sid != null && onSessionStarted != null) {
      onSessionStarted(sid);
    }

    return completer.future;
  }

  @override
  Future<void> cancel(int sessionId) => FFmpegKit.cancel(sessionId);

  Future<int?> _safeLength(String path) async {
    final f = File(path);
    return await f.exists() ? await f.length() : null;
  }
}

/// Probes video/audio metadata, extracts audio from local/shared videos,
/// and converts audio to MP3, AAC, M4A, WAV, or OGG via FFmpegKit.
class MediaConversionService {
  MediaConversionService({
    FfmpegBackend? backend,
    Future<Directory> Function()? baseDirectoryProvider,
  })  : _backend = backend ?? DefaultFfmpegBackend(),
        _baseDirectoryProvider =
            baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  final FfmpegBackend _backend;
  final Future<Directory> Function() _baseDirectoryProvider;

  Future<ProbedMediaInfo> probe(String filePath) => _backend.probe(filePath);

  List<String> buildExtractionArguments({
    required String inputPath,
    required String outputPath,
    required AudioTargetFormat format,
    required int bitrateKbps,
  }) {
    final args = <String>['-y', '-i', inputPath, '-vn'];
    final bitrate = '${bitrateKbps}k';

    switch (format) {
      case AudioTargetFormat.mp3:
        args.addAll(['-c:a', 'libmp3lame', '-b:a', bitrate]);
      case AudioTargetFormat.aac:
        args.addAll(['-c:a', 'aac', '-b:a', bitrate, '-f', 'adts']);
      case AudioTargetFormat.m4a:
        args.addAll(['-c:a', 'aac', '-b:a', bitrate]);
      case AudioTargetFormat.wav:
        args.addAll(['-c:a', 'pcm_s16le']);
      case AudioTargetFormat.ogg:
        args.addAll(['-c:a', 'libvorbis', '-b:a', bitrate]);
    }

    args.addAll(['-threads', '2', outputPath]);
    return args;
  }

  Future<StoredMediaItem> extractAndConvert({
    required StoredMediaItem source,
    required AudioTargetFormat format,
    required int bitrateKbps,
    void Function(int sessionId)? onSessionStarted,
    void Function(double progress)? onProgress,
  }) async {
    final input = File(source.filePath);
    if (!await input.exists()) {
      throw const MediaConversionException(
        'Selected video or audio file was not found.',
      );
    }

    final probed = await _backend.probe(source.filePath);
    if (!probed.hasAudio && probed.hasVideo) {
      throw const MediaConversionException(
        'This video does not contain an audio track to extract.',
      );
    }

    final baseDir = await _baseDirectoryProvider();
    final outDir = Directory(
      '${baseDir.path}${Platform.pathSeparator}smart_media_manager${Platform.pathSeparator}converted_audio',
    );
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final safeBase = source.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\- ]'), '_')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final baseName = safeBase.isEmpty ? 'extracted_audio' : '${safeBase}_audio';
    final uniqueOut = await resolveUniqueFile(
      outDir,
      baseName,
      format.extension,
    );

    final args = buildExtractionArguments(
      inputPath: source.filePath,
      outputPath: uniqueOut.path,
      format: format,
      bitrateKbps: bitrateKbps,
    );

    final totalMs = probed.duration?.inMilliseconds ?? source.durationMs;
    final outcome = await _backend.executeAsync(
      args,
      onSessionStarted: onSessionStarted,
      onTimeProgress: (timeMs) {
        if (onProgress != null && totalMs != null && totalMs > 0) {
          onProgress((timeMs / totalMs).clamp(0.0, 0.99));
        }
      },
    );

    if (outcome.cancelled) {
      await _deleteIfExists(uniqueOut.path);
      throw const MediaConversionException(
        'Audio conversion cancelled.',
        isCancelled: true,
      );
    }

    if (!outcome.success) {
      await _deleteIfExists(uniqueOut.path);
      throw MediaConversionException(
        'Audio conversion failed: ${_lastLine(outcome.logs)}',
      );
    }

    final outFile = File(uniqueOut.path);
    if (!await outFile.exists() || await outFile.length() == 0) {
      await _deleteIfExists(uniqueOut.path);
      throw const MediaConversionException(
        'Converted audio file was not generated.',
      );
    }

    final outProbe = await _backend.probe(uniqueOut.path);
    onProgress?.call(1.0);

    final fileName = uniqueOut.uri.pathSegments.last;
    return StoredMediaItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: '${source.title} (${format.label})',
      fileName: fileName,
      filePath: uniqueOut.path,
      category: MediaEntryCategory.convertedAudio,
      mimeType: format.mimeType,
      containerFormat: format.extension,
      fileSizeBytes: outProbe.fileSizeBytes ?? await outFile.length(),
      durationMs: outProbe.duration?.inMilliseconds ?? totalMs,
      bitrateBps: outProbe.bitrateBps ?? (bitrateKbps * 1000),
      sampleRateHz: outProbe.sampleRateHz,
      createdAt: DateTime.now(),
    );
  }

  Future<void> cancel(int sessionId) => _backend.cancel(sessionId);

  Future<File> resolveUniqueFile(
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

  String _lastLine(String logs) {
    final lines = logs
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return lines.isEmpty ? 'Unknown FFmpeg error' : lines.last;
  }

  Future<void> _deleteIfExists(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
