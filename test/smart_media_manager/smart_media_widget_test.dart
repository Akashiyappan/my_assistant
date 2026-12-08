import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/features/smart_media_manager/data/smart_media_repository_impl.dart';
import 'package:my_assistant/features/smart_media_manager/models/smart_media_models.dart';
import 'package:my_assistant/features/smart_media_manager/presentation/smart_media_manager_screen.dart';
import 'package:my_assistant/features/smart_media_manager/presentation/smart_media_providers.dart';
import 'package:my_assistant/features/smart_media_manager/services/local_media_storage_service.dart';
import 'package:my_assistant/features/smart_media_manager/services/media_conversion_service.dart';
import 'package:my_assistant/features/smart_media_manager/services/share_import_service.dart';
import 'package:my_assistant/src/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestRepo extends SmartMediaRepositoryImpl {
  _TestRepo({
    required super.conversionService,
    required super.storageService,
    required super.shareImportService,
  });

  final List<StoredMediaItem> _items = [];

  @override
  Future<List<StoredMediaItem>> loadLibrary() async => List.of(_items);

  @override
  Future<StoredMediaItem> extractAndConvertAudio({
    required StoredMediaItem source,
    required AudioTargetFormat format,
    required int bitrateKbps,
    void Function(int sessionId)? onSessionStarted,
    void Function(double progress)? onProgress,
  }) async {
    onSessionStarted?.call(1);
    onProgress?.call(0.5);
    onProgress?.call(1.0);
    final out = StoredMediaItem(
      id: 'out-1',
      title: '${source.title} (${format.label})',
      fileName: '${source.title}_audio.${format.extension}',
      filePath: '/tmp/${source.title}_audio.${format.extension}',
      category: MediaEntryCategory.convertedAudio,
      mimeType: format.mimeType,
      containerFormat: format.extension,
      fileSizeBytes: 2048,
      durationMs: 10000,
      createdAt: DateTime(2026, 12, 8),
    );
    _items.insert(0, out);
    return out;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Video to Audio Extractor converts video and lists in Library',
      (tester) async {
    final repo = _TestRepo(
      conversionService: MediaConversionService(),
      storageService: LocalMediaStorageService(),
      shareImportService: ShareImportService(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          smartMediaRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SmartMediaManagerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Video to Audio Extractor'), findsOneWidget);
    expect(find.text('Select Local or Shared Video'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SmartMediaManagerScreen)),
    );
    container.read(audioExtractionProvider.notifier).setSource(
          StoredMediaItem(
            id: 'v1',
            title: 'demo',
            fileName: 'demo.mp4',
            filePath: '${Directory.systemTemp.path}${Platform.pathSeparator}demo.mp4',
            category: MediaEntryCategory.importedVideo,
            fileSizeBytes: 4096,
            durationMs: 10000,
            createdAt: DateTime(2026, 12, 8),
          ),
        );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -250));
    await tester.pumpAndSettle();

    expect(find.text('Extract & Convert Audio'), findsOneWidget);
    await tester.tap(find.text('Extract & Convert Audio'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -250));
    await tester.pumpAndSettle();

    expect(find.text('Save Locally'), findsOneWidget);
    expect(find.text('Share Audio'), findsOneWidget);

    // Switch to Library tab
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('demo_audio.mp3'), findsOneWidget);
  });
}
