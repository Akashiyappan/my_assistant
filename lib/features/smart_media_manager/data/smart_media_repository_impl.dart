import '../domain/smart_media_repository.dart';
import '../models/smart_media_models.dart';
import '../services/local_media_storage_service.dart';
import '../services/media_conversion_service.dart';
import '../services/share_import_service.dart';

class SmartMediaRepositoryImpl implements SmartMediaRepository {
  const SmartMediaRepositoryImpl({
    required this.conversionService,
    required this.storageService,
    required this.shareImportService,
  });

  final MediaConversionService conversionService;
  final LocalMediaStorageService storageService;
  final ShareImportService shareImportService;

  @override
  Future<StoredMediaItem?> pickLocalVideo() async {
    final item = await shareImportService.pickLocalVideo();
    if (item == null) return null;
    return _enrichAndStore(item);
  }

  @override
  Future<StoredMediaItem> registerSharedMedia(IncomingSharedMedia shared) async {
    final item = await shareImportService.importSharedMedia(shared);
    return _enrichAndStore(item);
  }

  Future<StoredMediaItem> _enrichAndStore(StoredMediaItem item) async {
    var enriched = item;
    try {
      final probed = await conversionService.probe(item.filePath);
      enriched = item.copyWith(
        durationMs: probed.duration?.inMilliseconds,
        bitrateBps: probed.bitrateBps,
        sampleRateHz: probed.sampleRateHz,
      );
    } catch (_) {}
    await storageService.upsertItem(enriched);
    return enriched;
  }

  @override
  Future<StoredMediaItem> extractAndConvertAudio({
    required StoredMediaItem source,
    required AudioTargetFormat format,
    required int bitrateKbps,
    void Function(int sessionId)? onSessionStarted,
    void Function(double progress)? onProgress,
  }) async {
    final converted = await conversionService.extractAndConvert(
      source: source,
      format: format,
      bitrateKbps: bitrateKbps,
      onSessionStarted: onSessionStarted,
      onProgress: onProgress,
    );
    await storageService.upsertItem(converted);
    return converted;
  }

  @override
  Future<void> cancelConversion(int sessionId) =>
      conversionService.cancel(sessionId);

  @override
  Future<List<StoredMediaItem>> loadLibrary() => storageService.loadLibrary();

  @override
  Future<void> saveToGallery(StoredMediaItem item) async {
    await shareImportService.saveVideoToGallery(item);
    await storageService.upsertItem(item.copyWith(savedToGallery: true));
  }

  @override
  Future<String> saveAudioLocally(StoredMediaItem item) =>
      shareImportService.saveAudioLocally(item);

  @override
  Future<void> shareMedia(StoredMediaItem item) =>
      shareImportService.shareMedia(item);

  @override
  Future<void> deleteMedia(String id) => storageService.deleteItem(id);
}
