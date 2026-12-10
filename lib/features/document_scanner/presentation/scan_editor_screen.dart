import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/theme/app_theme.dart';
import '../../../src/ui/components/components.dart';
import '../../../src/ui/screens/document_reader_screen.dart';
import '../models/scanned_document_models.dart';
import '../presentation/document_scanner_providers.dart';
import '../widgets/manual_crop_sheet.dart';

/// Multi-page studio for cropping, filtering, rotating, reordering, renaming,
/// exporting (PDF/JPG), and sharing scanned documents offline.
class ScanEditorScreen extends ConsumerStatefulWidget {
  const ScanEditorScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<ScanEditorScreen> createState() => _ScanEditorScreenState();
}

class _ScanEditorScreenState extends ConsumerState<ScanEditorScreen> {
  int _pageIndex = 0;
  bool _busy = false;
  String? _busyMessage;

  Future<void> _runBusy(String label, Future<void> Function() task) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyMessage = label;
    });
    try {
      await task();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyMessage = null;
        });
      }
    }
  }

  Future<void> _renameDocument(ScannedDocument doc) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDocumentDialog(initialTitle: doc.title),
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await ref
          .read(scannedDocumentsProvider.notifier)
          .renameDocument(documentId: doc.id, newTitle: newName);
    }
  }

  Future<void> _openCrop(ScannedDocument doc, ScannedPage page) async {
    final quad = await Navigator.of(context).push<ScanQuad>(
      MaterialPageRoute<ScanQuad>(
        builder: (_) => ManualCropScreen(
          imagePath: page.originalPath,
          initialQuad: page.cropQuad,
          processor: ref.read(documentImageProcessorProvider),
        ),
      ),
    );
    if (quad == null || !mounted) return;
    await _runBusy('Cropping page…', () async {
      await ref
          .read(scannedDocumentsProvider.notifier)
          .updatePage(documentId: doc.id, pageId: page.id, cropQuad: quad);
    });
  }

  Future<void> _rotatePage(ScannedDocument doc, ScannedPage page) async {
    await _runBusy('Rotating page…', () async {
      await ref
          .read(scannedDocumentsProvider.notifier)
          .updatePage(
            documentId: doc.id,
            pageId: page.id,
            rotationDegrees: (page.rotationDegrees + 90) % 360,
          );
    });
  }

  Future<void> _setFilter(
    ScannedDocument doc,
    ScannedPage page,
    ScanFilter filter,
  ) async {
    if (page.filter == filter) return;
    await _runBusy('Applying ${filter.label} filter…', () async {
      await ref
          .read(scannedDocumentsProvider.notifier)
          .updatePage(documentId: doc.id, pageId: page.id, filter: filter);
    });
  }

  Future<void> _applyFilterToAll(ScannedDocument doc, ScanFilter filter) async {
    await _runBusy('Applying ${filter.label} to all pages…', () async {
      await ref
          .read(scannedDocumentsProvider.notifier)
          .applyFilterToAllPages(documentId: doc.id, filter: filter);
    });
  }

  Future<void> _addPagesSheet(ScannedDocument doc) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Pages to "${doc.title}"',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  Icons.document_scanner_rounded,
                  color: context.accentColor,
                ),
                title: const Text('Scan with Camera'),
                subtitle: const Text(
                  'Auto edge detection & multi-page capture',
                ),
                onTap: () => Navigator.pop(sheetCtx, 'camera'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.skyBlue,
                ),
                title: const Text('Import Images'),
                subtitle: const Text('Pick JPG, PNG, or WebP from storage'),
                onTap: () => Navigator.pop(sheetCtx, 'gallery'),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _runBusy('Adding scanned pages…', () async {
      final notifier = ref.read(scannedDocumentsProvider.notifier);
      final updated = source == 'camera'
          ? await notifier.addPagesFromCamera(doc.id)
          : await notifier.addPagesFromGallery(doc.id);
      if (updated != null && mounted) {
        setState(() => _pageIndex = updated.pages.length - 1);
      }
    });
  }

  Future<void> _openReorderSheet(ScannedDocument doc) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollCtrl) => Consumer(
          builder: (context, sheetRef, _) {
            final liveDoc = sheetRef
                .watch(scannedDocumentsProvider)
                .value
                ?.where((d) => d.id == doc.id)
                .firstOrNull;
            if (liveDoc == null) return const SizedBox.shrink();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Reorder Pages (${liveDoc.pageCount})',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    scrollController: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: liveDoc.pages.length,
                    onReorderItem: (oldIndex, newIndex) async {
                      await sheetRef
                          .read(scannedDocumentsProvider.notifier)
                          .reorderPages(
                            documentId: liveDoc.id,
                            oldIndex: oldIndex,
                            newIndex: newIndex,
                            alreadyAdjusted: true,
                          );
                      if (mounted) {
                        setState(
                          () => _pageIndex = _pageIndex.clamp(
                            0,
                            liveDoc.pages.length - 1,
                          ),
                        );
                      }
                    },
                    itemBuilder: (context, index) {
                      final p = liveDoc.pages[index];
                      return Card(
                        key: ValueKey(p.id),
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 44,
                              height: 54,
                              child: _PageFileImage(path: p.processedPath),
                            ),
                          ),
                          title: Text(
                            'Page ${index + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${p.filter.label}${p.rotationDegrees == 0 ? '' : ' • ${p.rotationDegrees}°'}',
                          ),
                          trailing: ReorderableDragStartListener(
                            index: index,
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: context.textSecondary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _exportAndShowPdf(ScannedDocument doc) async {
    String? path;
    await _runBusy('Generating PDF…', () async {
      path = await ref
          .read(scannedDocumentsProvider.notifier)
          .exportPdf(doc.id);
    });
    if (path == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('PDF saved: ${doc.title}.pdf'),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () {
            if (!mounted) return;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DocumentReaderScreen(
                  initialPath: path,
                  initialName: '${doc.title}.pdf',
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _saveJpgs(ScannedDocument doc) async {
    int count = 0;
    await _runBusy('Saving JPGs to Gallery…', () async {
      count = await ref
          .read(scannedDocumentsProvider.notifier)
          .saveJpgsToGallery(doc.id);
    });
    if (!mounted || count == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Saved $count JPG page(s) to Gallery.')),
    );
  }

  Future<void> _shareOptions(ScannedDocument doc) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Share "${doc.title}"',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: AppColors.peachAmber,
                ),
                title: const Text('Share as PDF'),
                subtitle: Text('${doc.pageCount} page(s) in one PDF file'),
                onTap: () => Navigator.pop(sheetCtx, 'pdf'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.image_outlined,
                  color: AppColors.skyBlue,
                ),
                title: const Text('Share as JPG Images'),
                subtitle: Text('Share ${doc.pageCount} separate JPG image(s)'),
                onTap: () => Navigator.pop(sheetCtx, 'jpg'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    await _runBusy('Preparing share…', () async {
      final notifier = ref.read(scannedDocumentsProvider.notifier);
      if (choice == 'pdf') {
        await notifier.sharePdf(doc.id);
      } else {
        await notifier.shareJpgs(doc.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(scannedDocumentsProvider);
    final doc = docsAsync.value
        ?.where((d) => d.id == widget.documentId)
        .firstOrNull;

    if (doc == null) {
      return AppScaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Column(
            children: [
              const AppHeader(title: 'Scan Studio', showBackButton: true),
              Expanded(
                child: Center(
                  child: docsAsync.isLoading
                      ? const CircularProgressIndicator()
                      : const StatusCard(
                          title: 'Document not found',
                          statusText: 'This scan may have been deleted.',
                          icon: Icons.document_scanner_outlined,
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final safeIndex = _pageIndex.clamp(0, doc.pages.length - 1);
    final activePage = doc.pages[safeIndex];

    return AppScaffold(
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppHeader(
                  title: doc.title,
                  subtitle:
                      'Page ${safeIndex + 1} of ${doc.pageCount} • ${activePage.filter.label}',
                  showBackButton: true,
                  extraTrailing: IconButton(
                    tooltip: 'Rename document',
                    onPressed: _busy ? null : () => _renameDocument(doc),
                    icon: Icon(
                      Icons.edit_outlined,
                      color: context.accentColor,
                    ),
                  ),
                  trailingIcon: Icons.share_outlined,
                  trailingTooltip: 'Share PDF or JPG',
                  onTrailingTap: _busy ? null : () => _shareOptions(doc),
                ),

                // Main Page Preview
                Expanded(
                  child: PremiumSurface(
                    padding: const EdgeInsets.all(10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: Center(
                          child: _PageFileImage(
                            key: ValueKey(activePage.processedPath),
                            path: activePage.processedPath,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Multi-page thumbnail & reorder bar
                SizedBox(
                  height: 68,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (var i = 0; i < doc.pages.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _pageIndex = i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 54,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: i == safeIndex
                                      ? context.accentColor
                                      : context.subtleBorder,
                                  width: i == safeIndex ? 2.2 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _PageFileImage(
                                      path: doc.pages[i].processedPath,
                                    ),
                                    Positioned(
                                      right: 3,
                                      bottom: 3,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: i == safeIndex
                                              ? context.accentColor
                                              : Colors.black54,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          '${i + 1}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      _SmallActionChip(
                        icon: Icons.add_a_photo_outlined,
                        label: 'Add',
                        onTap: _busy ? null : () => _addPagesSheet(doc),
                      ),
                      if (doc.pages.length > 1) ...[
                        const SizedBox(width: 8),
                        _SmallActionChip(
                          icon: Icons.swap_vert_rounded,
                          label: 'Reorder',
                          onTap: _busy ? null : () => _openReorderSheet(doc),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Page Tools Row (Crop, Rotate, Delete)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.crop_rounded, size: 17),
                        label: const Text('Crop'),
                        onPressed: _busy
                            ? null
                            : () => _openCrop(doc, activePage),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(Icons.rotate_right_rounded, size: 17),
                        label: const Text('Rotate 90°'),
                        onPressed: _busy
                            ? null
                            : () => _rotatePage(doc, activePage),
                      ),
                      if (doc.pages.length > 1) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(
                            Icons.auto_awesome_motion_outlined,
                            size: 17,
                          ),
                          label: const Text('Filter All'),
                          onPressed: _busy
                              ? null
                              : () =>
                                    _applyFilterToAll(doc, activePage.filter),
                        ),
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                            color: AppColors.error,
                          ),
                          label: const Text('Remove Page'),
                          onPressed: _busy
                              ? null
                              : () async {
                                  final ok = await CustomDialog.showConfirmation(
                                    context,
                                    title: 'Remove Page ${_pageIndex + 1}?',
                                    message:
                                        'This scanned page will be deleted from "${doc.title}".',
                                    confirmLabel: 'Remove',
                                    isDestructive: true,
                                  );
                                  if (ok != true) return;
                                  await ref
                                      .read(scannedDocumentsProvider.notifier)
                                      .removePage(
                                        documentId: doc.id,
                                        pageId: activePage.id,
                                      );
                                  if (mounted) {
                                    setState(
                                      () => _pageIndex = (_pageIndex - 1).clamp(
                                        0,
                                        doc.pages.length - 2,
                                      ),
                                    );
                                  }
                                },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Filter Strip (Original, B&W, Grayscale, Enhanced)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ScanFilter.values.map((filter) {
                      final selected = activePage.filter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(filter.label),
                          selected: selected,
                          onSelected: _busy
                              ? null
                              : (_) => _setFilter(doc, activePage, filter),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),

                // Bottom Export Actions (Export PDF & Save JPG)
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: PrimaryButton(
                        label: 'Export PDF',
                        icon: Icons.picture_as_pdf_rounded,
                        onPressed: _busy ? null : () => _exportAndShowPdf(doc),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SecondaryButton(
                        label: 'Save JPG',
                        icon: Icons.image_outlined,
                        onPressed: _busy ? null : () => _saveJpgs(doc),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.35),
                child: Center(
                  child: PremiumSurface(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 18,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        if (_busyMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _busyMessage!,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SmallActionChip extends StatelessWidget {
  const _SmallActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.subtleBorder),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: context.accentColor),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageFileImage extends StatelessWidget {
  const _PageFileImage({super.key, required this.path, this.fit = BoxFit.cover});

  final String path;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    if (!file.existsSync()) {
      return Container(
        color: context.elevatedSurface,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: context.textSecondary,
        ),
      );
    }
    return Image.file(
      file,
      fit: fit,
      errorBuilder: (_, _, _) => Container(
        color: context.elevatedSurface,
        child: Icon(Icons.broken_image_outlined, color: context.textSecondary),
      ),
    );
  }
}

class _RenameDocumentDialog extends StatefulWidget {
  const _RenameDocumentDialog({required this.initialTitle});

  final String initialTitle;

  @override
  State<_RenameDocumentDialog> createState() => _RenameDocumentDialogState();
}

class _RenameDocumentDialogState extends State<_RenameDocumentDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.initialTitle,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Rename Document',
      confirmLabel: 'Rename',
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Document name'),
      ),
      onConfirm: () => Navigator.of(context).pop(_ctrl.text),
    );
  }
}
