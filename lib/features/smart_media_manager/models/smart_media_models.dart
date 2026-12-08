/// Target formats supported by the Video to Audio Extractor.
enum AudioTargetFormat {
  mp3('mp3', 'MP3', 'audio/mpeg'),
  aac('aac', 'AAC', 'audio/aac'),
  m4a('m4a', 'M4A', 'audio/mp4'),
  wav('wav', 'WAV', 'audio/wav'),
  ogg('ogg', 'OGG', 'audio/ogg');

  const AudioTargetFormat(this.extension, this.label, this.mimeType);
  final String extension;
  final String label;
  final String mimeType;
}

/// Category used to organize items inside the local Media Library.
enum MediaEntryCategory {
  downloadedAudio('Imported Audio'),
  convertedAudio('Converted Audio'),
  importedVideo('Imported Video');

  const MediaEntryCategory(this.label);
  final String label;
}

/// Persisted local media entry shown in the Media Library.
class StoredMediaItem {
  const StoredMediaItem({
    required this.id,
    required this.title,
    required this.fileName,
    required this.filePath,
    required this.category,
    required this.createdAt,
    this.mimeType,
    this.containerFormat,
    this.fileSizeBytes,
    this.durationMs,
    this.bitrateBps,
    this.sampleRateHz,
    this.savedToGallery = false,
  });

  final String id;
  final String title;
  final String fileName;
  final String filePath;
  final MediaEntryCategory category;
  final DateTime createdAt;
  final String? mimeType;
  final String? containerFormat;
  final int? fileSizeBytes;
  final int? durationMs;
  final int? bitrateBps;
  final int? sampleRateHz;
  final bool savedToGallery;

  bool get isVideo => category == MediaEntryCategory.importedVideo;

  bool get isAudio =>
      category == MediaEntryCategory.downloadedAudio ||
      category == MediaEntryCategory.convertedAudio;

  Duration? get duration =>
      durationMs == null ? null : Duration(milliseconds: durationMs!);

  String get formattedDuration {
    final d = duration;
    if (d == null) return '--:--';
    final total = d.inSeconds;
    final mins = total ~/ 60;
    final secs = total % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String get formattedSize =>
      fileSizeBytes == null ? 'Unknown size' : _formatByteCount(fileSizeBytes!);

  StoredMediaItem copyWith({
    String? title,
    String? fileName,
    String? filePath,
    MediaEntryCategory? category,
    int? fileSizeBytes,
    int? durationMs,
    int? bitrateBps,
    int? sampleRateHz,
    bool? savedToGallery,
  }) {
    return StoredMediaItem(
      id: id,
      title: title ?? this.title,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      category: category ?? this.category,
      createdAt: createdAt,
      mimeType: mimeType,
      containerFormat: containerFormat,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      durationMs: durationMs ?? this.durationMs,
      bitrateBps: bitrateBps ?? this.bitrateBps,
      sampleRateHz: sampleRateHz ?? this.sampleRateHz,
      savedToGallery: savedToGallery ?? this.savedToGallery,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'fileName': fileName,
        'filePath': filePath,
        'category': category.name,
        'createdAt': createdAt.toIso8601String(),
        'mimeType': mimeType,
        'containerFormat': containerFormat,
        'fileSizeBytes': fileSizeBytes,
        'durationMs': durationMs,
        'bitrateBps': bitrateBps,
        'sampleRateHz': sampleRateHz,
        'savedToGallery': savedToGallery,
      };

  static StoredMediaItem fromJson(Map<String, dynamic> json) {
    return StoredMediaItem(
      id: json['id'] as String,
      title: json['title'] as String,
      fileName: json['fileName'] as String? ?? 'media',
      filePath: json['filePath'] as String,
      category: MediaEntryCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => MediaEntryCategory.convertedAudio,
      ),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      mimeType: json['mimeType'] as String?,
      containerFormat: json['containerFormat'] as String?,
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt(),
      durationMs: (json['durationMs'] as num?)?.toInt(),
      bitrateBps: (json['bitrateBps'] as num?)?.toInt(),
      sampleRateHz: (json['sampleRateHz'] as num?)?.toInt(),
      savedToGallery: json['savedToGallery'] as bool? ?? false,
    );
  }
}

/// File received from an external Android Share Intent.
class IncomingSharedMedia {
  const IncomingSharedMedia({
    required this.path,
    required this.name,
    required this.mimeType,
  });

  final String path;
  final String name;
  final String mimeType;
}

enum ConversionStage {
  idle,
  running,
  completed,
  cancelled,
  failed,
}

class AudioExtractionState {
  const AudioExtractionState({
    this.sourceItem,
    this.targetFormat = AudioTargetFormat.mp3,
    this.bitrateKbps = 192,
    this.stage = ConversionStage.idle,
    this.progress = 0,
    this.activeSessionId,
    this.outputItem,
    this.errorMessage,
  });

  final StoredMediaItem? sourceItem;
  final AudioTargetFormat targetFormat;
  final int bitrateKbps;
  final ConversionStage stage;
  final double progress;
  final int? activeSessionId;
  final StoredMediaItem? outputItem;
  final String? errorMessage;

  AudioExtractionState copyWith({
    StoredMediaItem? sourceItem,
    bool clearSource = false,
    AudioTargetFormat? targetFormat,
    int? bitrateKbps,
    ConversionStage? stage,
    double? progress,
    int? activeSessionId,
    bool clearSessionId = false,
    StoredMediaItem? outputItem,
    bool clearOutput = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AudioExtractionState(
      sourceItem: clearSource ? null : (sourceItem ?? this.sourceItem),
      targetFormat: targetFormat ?? this.targetFormat,
      bitrateKbps: bitrateKbps ?? this.bitrateKbps,
      stage: stage ?? this.stage,
      progress: progress ?? this.progress,
      activeSessionId:
          clearSessionId ? null : (activeSessionId ?? this.activeSessionId),
      outputItem: clearOutput ? null : (outputItem ?? this.outputItem),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

String _formatByteCount(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var idx = 0;
  while (value >= 1024 && idx < units.length - 1) {
    value /= 1024;
    idx++;
  }
  return '${value.toStringAsFixed(idx == 0 ? 0 : 1)} ${units[idx]}';
}
