import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:my_assistant/features/document_scanner/models/scanned_document_models.dart';
import 'package:my_assistant/features/document_scanner/presentation/document_scanner_providers.dart';
import 'package:my_assistant/features/document_scanner/presentation/document_scanner_screen.dart';
import 'package:my_assistant/features/document_scanner/services/document_image_processor.dart';
import 'package:my_assistant/features/document_scanner/services/document_pdf_service.dart';
import 'package:my_assistant/features/document_scanner/services/document_scanner_capture_service.dart';
import 'package:my_assistant/features/document_scanner/services/scanned_document_storage_service.dart';
import 'package:my_assistant/src/theme/app_theme.dart';
import 'package:my_assistant/src/ui/components/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCaptureService implements DocumentScannerCaptureService {
  _FakeCaptureService(this.cameraPages, this.galleryPages);

  final List<String> cameraPages;
  final List<String> galleryPages;

  @override
  Future<List<String>> scanWithCamera({int pageLimit = 30}) async =>
      cameraPages;

  @override
  Future<List<String>> pickImagesFromDevice() async => galleryPages;
}

class _TempStorageService extends ScannedDocumentStorageService {
  _TempStorageService(this.root);

  final Directory root;

  @override
  Future<Directory> documentDirectory(String documentId) async {
    final dir = Directory('${root.path}${Platform.pathSeparator}$documentId');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  @override
  Future<void> deleteDocumentDirectory(String documentId) async {
    final dir = Directory('${root.path}${Platform.pathSeparator}$documentId');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}

Future<String> _createSyntheticDocumentPhoto(
  Directory dir,
  String name, {
  int fillR = 245,
  int fillG = 245,
  int fillB = 245,
}) async {
  final image = img.Image(width: 200, height: 260);
  img.fill(image, color: img.ColorRgb8(25, 25, 35));
  img.fillRect(
    image,
    x1: 30,
    y1: 35,
    x2: 170,
    y2: 225,
    color: img.ColorRgb8(fillR, fillG, fillB),
  );
  img.fillRect(
    image,
    x1: 45,
    y1: 65,
    x2: 155,
    y2: 75,
    color: img.ColorRgb8(30, 30, 30),
  );
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(img.encodeJpg(image, quality: 90));
  return file.path;
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String cam1Path;
  late String cam2Path;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('doc_scanner_test_');
    cam1Path = await _createSyntheticDocumentPhoto(tempDir, 'cam1.jpg');
    cam2Path = await _createSyntheticDocumentPhoto(
      tempDir,
      'cam2.jpg',
      fillR: 230,
      fillG: 240,
      fillB: 255,
    );
  });

  tearDown(() async {
    PaintingBinding.instance.imageCache.clear();
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  test('DocumentImageProcessor detects edges, crops, rotates, and filters',
      () async {
    const processor = DocumentImageProcessor(useIsolate: false);

    final quad = await processor.detectDocumentEdges(cam1Path);
    expect(quad.topLeft.dx, lessThan(0.35));
    expect(quad.bottomRight.dx, greaterThan(0.65));

    for (final filter in ScanFilter.values) {
      final outPath =
          '${tempDir.path}${Platform.pathSeparator}out_${filter.name}.jpg';
      await processor.processPage(
        sourcePath: cam1Path,
        outputPath: outPath,
        filter: filter,
        rotationDegrees: 90,
        cropQuad: quad,
      );
      final bytes = await File(outPath).readAsBytes();
      expect(bytes, isNotEmpty);
      final decoded = img.decodeJpg(bytes);
      expect(decoded, isNotNull);
      if (filter == ScanFilter.bw) {
        final px = decoded!.getPixel(decoded.width ~/ 2, decoded.height ~/ 2);
        expect(px.r, greaterThan(200));
      }
    }
  });

  test('DocumentPdfService exports multi-page PDF offline', () async {
    final doc = ScannedDocument(
      id: 'doc-1',
      title: 'Receipt Pack',
      createdAt: DateTime(2026, 12, 9),
      updatedAt: DateTime(2026, 12, 9),
      pages: [
        ScannedPage(id: '1', originalPath: cam1Path, processedPath: cam1Path),
        ScannedPage(id: '2', originalPath: cam2Path, processedPath: cam2Path),
      ],
    );

    final pdfOut = '${tempDir.path}${Platform.pathSeparator}receipt_pack.pdf';
    await DocumentPdfService().exportPdf(document: doc, outputPath: pdfOut);
    final bytes = await File(pdfOut).readAsBytes();
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets(
    'DocumentScannerScreen scans multi-page doc, switches filters, reorders, renames, and exports PDF',
    (tester) async {
      final storage = _TempStorageService(tempDir);
      final capture = _FakeCaptureService([cam1Path, cam2Path], [cam1Path]);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tempDir.path,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            documentScannerCaptureServiceProvider.overrideWithValue(capture),
            scannedDocumentStorageProvider.overrideWithValue(storage),
            documentImageProcessorProvider.overrideWithValue(
              const DocumentImageProcessor(useIsolate: false),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const DocumentScannerScreen(),
          ),
        ),
      );
      await _pumpUntilFound(tester, find.text('No scanned documents yet'));

      expect(find.text('Document Scanner'), findsOneWidget);
      expect(find.text('No scanned documents yet'), findsOneWidget);

      await tester.tap(find.text('Scan with Camera'));
      await _pumpUntilFound(tester, find.textContaining('Page 1 of 2'));

      expect(find.textContaining('Page 1 of 2'), findsOneWidget);
      expect(find.text('B&W'), findsOneWidget);
      expect(find.text('Grayscale'), findsOneWidget);
      expect(find.text('Enhanced'), findsOneWidget);
      expect(find.text('Original'), findsOneWidget);

      // Switch filter to B&W
      await tester.tap(find.text('B&W'));
      await _pumpUntilFound(tester, find.textContaining('Page 1 of 2 • B&W'));
      expect(find.textContaining('Page 1 of 2 • B&W'), findsOneWidget);

      // Rename document
      await tester.tap(find.byTooltip('Rename document'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Invoice Bundle',
      );
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await _pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(AppHeader),
          matching: find.text('Invoice Bundle'),
        ),
      );
      expect(find.text('Invoice Bundle'), findsOneWidget);

      // Reorder pages via provider & verify UI updates
      final container = ProviderScope.containerOf(
        tester.element(find.text('Invoice Bundle')),
      );
      final beforeFirstId = container
          .read(scannedDocumentsProvider)
          .value!
          .first
          .pages
          .first
          .id;
      await tester.runAsync(() async {
        await container
            .read(scannedDocumentsProvider.notifier)
            .reorderPages(
              documentId:
                  container.read(scannedDocumentsProvider).value!.first.id,
              oldIndex: 0,
              newIndex: 2,
            );
      });
      await tester.pump();
      final afterFirstId = container
          .read(scannedDocumentsProvider)
          .value!
          .first
          .pages
          .first
          .id;
      expect(afterFirstId, isNot(equals(beforeFirstId)));

      // Export PDF
      await tester.tap(find.text('Export PDF'));
      await _pumpUntilFound(
        tester,
        find.textContaining('PDF saved: Invoice Bundle.pdf'),
      );
      expect(
        find.textContaining('PDF saved: Invoice Bundle.pdf'),
        findsOneWidget,
      );

      // Back to library and verify document & PDF badge
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Invoice Bundle'), findsOneWidget);
      expect(find.text('2 pages'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
    },
  );
}
