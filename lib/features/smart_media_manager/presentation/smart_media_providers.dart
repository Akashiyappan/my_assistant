import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/smart_media_repository_impl.dart';
import '../domain/smart_media_repository.dart';
import '../models/smart_media_models.dart';
import '../services/local_media_storage_service.dart';
import '../services/media_conversion_service.dart';
import '../services/share_import_service.dart';

final ffmpegBackendProvider = Provider<FfmpegBackend>(
  (ref) => DefaultFfmpegBackend(),
);

final mediaConversionServiceProvider = Provider<MediaConversionService>(
  (ref) => MediaConversionService(
    backend: ref.watch(ffmpegBackendProvider),
  ),
);

final localMediaStorageServiceProvider = Provider<LocalMediaStorageService>(
  (ref) => LocalMediaStorageService(),
);

final shareImportServiceProvider = Provider<ShareImportService>(
  (ref) => ShareImportService(),
);

final smartMediaRepositoryProvider = Provider<SmartMediaRepository>(
  (ref) => SmartMediaRepositoryImpl(
    conversionService: ref.watch(mediaConversionServiceProvider),
    storageService: ref.watch(localMediaStorageServiceProvider),
    shareImportService: ref.watch(shareImportServiceProvider),
  ),
);

final smartMediaLibraryProvider =
    AsyncNotifierProvider<SmartMediaLibraryNotifier, List<StoredMediaItem>>(
  SmartMediaLibraryNotifier.new,
);

class SmartMediaLibraryNotifier extends AsyncNotifier<List<StoredMediaItem>> {
  @override
  Future<List<StoredMediaItem>> build() {
    return ref.watch(smartMediaRepositoryProvider).loadLibrary();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(smartMediaRepositoryProvider).loadLibrary(),
    );
  }

  Future<void> deleteItem(String id) async {
    await ref.read(smartMediaRepositoryProvider).deleteMedia(id);
    await refresh();
  }

  Future<void> saveToGallery(StoredMediaItem item) async {
    await ref.read(smartMediaRepositoryProvider).saveToGallery(item);
    await refresh();
  }

  Future<String> saveAudioLocally(StoredMediaItem item) =>
      ref.read(smartMediaRepositoryProvider).saveAudioLocally(item);

  Future<void> shareItem(StoredMediaItem item) =>
      ref.read(smartMediaRepositoryProvider).shareMedia(item);
}

final audioExtractionProvider =
    NotifierProvider<AudioExtractionNotifier, AudioExtractionState>(
  AudioExtractionNotifier.new,
);

class AudioExtractionNotifier extends Notifier<AudioExtractionState> {
  @override
  AudioExtractionState build() => const AudioExtractionState();

  void setSource(StoredMediaItem item) {
    state = AudioExtractionState(
      sourceItem: item,
      targetFormat: state.targetFormat,
      bitrateKbps: state.bitrateKbps,
    );
  }

  void setTargetFormat(AudioTargetFormat format) {
    state = state.copyWith(targetFormat: format);
  }

  void setBitrate(int kbps) {
    state = state.copyWith(bitrateKbps: kbps);
  }

  Future<StoredMediaItem?> pickLocalVideo() async {
    try {
      final item =
          await ref.read(smartMediaRepositoryProvider).pickLocalVideo();
      if (item != null) {
        await ref.read(smartMediaLibraryProvider.notifier).refresh();
        setSource(item);
      }
      return item;
    } catch (error) {
      state = state.copyWith(
        stage: ConversionStage.failed,
        errorMessage: 'Could not pick video: $error',
      );
      return null;
    }
  }

  Future<StoredMediaItem?> importSharedMedia(IncomingSharedMedia shared) async {
    try {
      final item = await ref
          .read(smartMediaRepositoryProvider)
          .registerSharedMedia(shared);
      await ref.read(smartMediaLibraryProvider.notifier).refresh();
      setSource(item);
      return item;
    } catch (error) {
      state = state.copyWith(
        stage: ConversionStage.failed,
        errorMessage: 'Could not import shared media: $error',
      );
      return null;
    }
  }

  Future<StoredMediaItem?> startExtraction() async {
    final source = state.sourceItem;
    if (source == null) {
      state = state.copyWith(
        stage: ConversionStage.failed,
        errorMessage: 'Select a local or shared video first.',
      );
      return null;
    }

    state = state.copyWith(
      stage: ConversionStage.running,
      progress: 0,
      clearError: true,
      clearOutput: true,
    );

    try {
      final output = await ref
          .read(smartMediaRepositoryProvider)
          .extractAndConvertAudio(
            source: source,
            format: state.targetFormat,
            bitrateKbps: state.bitrateKbps,
            onSessionStarted: (sid) {
              state = state.copyWith(activeSessionId: sid);
            },
            onProgress: (p) {
              state = state.copyWith(progress: p);
            },
          );

      await ref.read(smartMediaLibraryProvider.notifier).refresh();
      state = state.copyWith(
        stage: ConversionStage.completed,
        progress: 1.0,
        outputItem: output,
        clearSessionId: true,
      );
      return output;
    } on MediaConversionException catch (error) {
      state = state.copyWith(
        stage:
            error.isCancelled ? ConversionStage.cancelled : ConversionStage.failed,
        clearSessionId: true,
        errorMessage: error.isCancelled ? null : error.message,
      );
      return null;
    } catch (error) {
      state = state.copyWith(
        stage: ConversionStage.failed,
        clearSessionId: true,
        errorMessage: 'Conversion failed: $error',
      );
      return null;
    }
  }

  Future<void> cancel() async {
    final sid = state.activeSessionId;
    if (sid != null) {
      await ref.read(smartMediaRepositoryProvider).cancelConversion(sid);
    }
  }
}
