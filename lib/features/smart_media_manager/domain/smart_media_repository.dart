import '../models/smart_media_models.dart';

/// Repository contract for local Video to Audio Extraction and Media Library.
abstract class SmartMediaRepository {
  Future<StoredMediaItem?> pickLocalVideo();
  Future<StoredMediaItem> registerSharedMedia(IncomingSharedMedia shared);

  Future<StoredMediaItem> extractAndConvertAudio({
    required StoredMediaItem source,
    required AudioTargetFormat format,
    required int bitrateKbps,
    void Function(int sessionId)? onSessionStarted,
    void Function(double progress)? onProgress,
  });

  Future<void> cancelConversion(int sessionId);

  Future<List<StoredMediaItem>> loadLibrary();
  Future<void> saveToGallery(StoredMediaItem item);
  Future<String> saveAudioLocally(StoredMediaItem item);
  Future<void> shareMedia(StoredMediaItem item);
  Future<void> deleteMedia(String id);
}
