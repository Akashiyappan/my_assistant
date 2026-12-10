import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/theme/app_theme.dart';
import '../../../src/ui/components/components.dart';
import '../../../src/ui/screens/document_reader_screen.dart';
import '../models/scanned_document_models.dart';
import 'document_scanner_providers.dart';
import 'scan_editor_screen.dart';

/// Offline Document Scanner hub with camera capture, photo import, and saved scans library.
class DocumentScannerScreen extends ConsumerStatefulWidget {
  const DocumentScannerScreen({super.key});

  @override
  ConsumerState<DocumentScannerScreen> createState() =>
      _DocumentScannerScreenState();
}

class _DocumentScannerScreenState extends ConsumerState<DocumentScannerScreen> {
  bool _scanning = false;

  Future<void> _scanWithCamera() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final doc = await ref
          .read(scannedDocumentsProvider.notifier)
          .createFromCamera();
      if (!mounted || doc == null) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScanEditorScreen(documentId: doc.id),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _importFromGallery() async {
    if (_scanning) return;
    setState(() => _scanning = true);
    try {
      final doc = await ref
          .read(scannedDocumentsProvider.notifier)
          .createFromGallery();
      if (!mounted || doc == null) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScanEditorScreen(documentId: doc.id),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _renameDoc(ScannedDocument doc) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _RenameScanDialog(initialTitle: doc.title),
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await ref
          .read(scannedDocumentsProvider.notifier)
          .renameDocument(documentId: doc.id, newTitle: newName);
    }
  }

  Future<void> _openPdf(ScannedDocument doc) async {
    try {
      final notifier = ref.read(scannedDocumentsProvider.notifier);
      final pdfPath = doc.pdfPath ?? await notifier.exportPdf(doc.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DocumentReaderScreen(
            initialPath: pdfPath,
            initialName: '${doc.title}.pdf',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(scannedDocumentsProvider);

    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const AppHeader(
            title: 'Document Scanner',
            subtitle: 'Scan, crop, filter, and export PDFs offline.',
            leadingIcon: Icons.document_scanner_rounded,
            leadingColor: AppColors.skyViolet,
            showBackButton: true,
          ),

          // Capture Hero Card
          PremiumSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            borderColor: context.accentColor.withValues(alpha: 0.25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppColors.alarmGradient,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.document_scanner_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Offline Smart Scan',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Auto edge detection, multi-page capture, 4 filters & PDF export.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: _scanning ? 'Preparing Scan…' : 'Scan with Camera',
                  icon: Icons.camera_alt_rounded,
                  isLoading: _scanning,
                  onPressed: _scanning ? null : _scanWithCamera,
                ),
                const SizedBox(height: 10),
                SecondaryButton(
                  label: 'Import Photos',
                  icon: Icons.photo_library_outlined,
                  onPressed: _scanning ? null : _importFromGallery,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          docsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => StatusCard(
              title: 'Could not load scans',
              statusText: '$err',
              icon: Icons.error_outline_rounded,
              isAlert: true,
            ),
            data: (docs) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: 'Saved Scans (${docs.length})'),
                  if (docs.isEmpty)
                    const StatusCard(
                      title: 'No scanned documents yet',
                      statusText:
                          'Tap Scan with Camera or Import Photos above to create a multi-page PDF or JPG scan.',
                      icon: Icons.insert_drive_file_outlined,
                    )
                  else
                    ...docs.map((doc) => _SavedDocumentCard(
                          doc: doc,
                          onOpenEditor: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ScanEditorScreen(documentId: doc.id),
                            ),
                          ),
                          onRename: () => _renameDoc(doc),
                          onViewPdf: () => _openPdf(doc),
                          onSharePdf: () => ref
                              .read(scannedDocumentsProvider.notifier)
                              .sharePdf(doc.id),
                          onShareJpgs: () => ref
                              .read(scannedDocumentsProvider.notifier)
                              .shareJpgs(doc.id),
                          onSaveJpgs: () async {
                            try {
                              final count = await ref
                                  .read(scannedDocumentsProvider.notifier)
                                  .saveJpgsToGallery(doc.id);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Saved $count JPG page(s) to Gallery.',
                                  ),
                                ),
                              );
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(SnackBar(content: Text('$e')));
                            }
                          },
                          onDelete: () async {
                            final ok = await CustomDialog.showConfirmation(
                              context,
                              title: 'Delete "${doc.title}"?',
                              message:
                                  'This removes all scanned pages and exported files from this device.',
                              confirmLabel: 'Delete',
                              isDestructive: true,
                            );
                            if (ok == true) {
                              await ref
                                  .read(scannedDocumentsProvider.notifier)
                                  .deleteDocument(doc.id);
                            }
                          },
                        )),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SavedDocumentCard extends StatelessWidget {
  const _SavedDocumentCard({
    required this.doc,
    required this.onOpenEditor,
    required this.onRename,
    required this.onViewPdf,
    required this.onSharePdf,
    required this.onShareJpgs,
    required this.onSaveJpgs,
    required this.onDelete,
  });

  final ScannedDocument doc;
  final VoidCallback onOpenEditor;
  final VoidCallback onRename;
  final VoidCallback onViewPdf;
  final VoidCallback onSharePdf;
  final VoidCallback onShareJpgs;
  final VoidCallback onSaveJpgs;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final thumbPath = doc.pages.firstOrNull?.processedPath;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PremiumSurface(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: onOpenEditor,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 52,
                    height: 64,
                    child: thumbPath != null && File(thumbPath).existsSync()
                        ? Image.file(File(thumbPath), fit: BoxFit.cover)
                        : Container(
                            color: context.elevatedSurface,
                            child: Icon(
                              Icons.description_outlined,
                              color: context.accentColor,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _TagPill(
                            label:
                                '${doc.pageCount} page${doc.pageCount == 1 ? '' : 's'}',
                            color: context.accentColor,
                          ),
                          _TagPill(
                            label: _fmtDate(doc.updatedAt),
                            color: AppColors.skyBlue,
                          ),
                          if (doc.pdfPath != null)
                            const _TagPill(
                              label: 'PDF',
                              color: AppColors.mintTeal,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        onOpenEditor();
                        break;
                      case 'rename':
                        onRename();
                        break;
                      case 'view_pdf':
                        onViewPdf();
                        break;
                      case 'share_pdf':
                        onSharePdf();
                        break;
                      case 'share_jpg':
                        onShareJpgs();
                        break;
                      case 'save_jpg':
                        onSaveJpgs();
                        break;
                      case 'delete':
                        onDelete();
                        break;
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit & Reorder')),
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'view_pdf', child: Text('View PDF')),
                    PopupMenuItem(value: 'share_pdf', child: Text('Share PDF')),
                    PopupMenuItem(
                      value: 'share_jpg',
                      child: Text('Share JPGs'),
                    ),
                    PopupMenuItem(
                      value: 'save_jpg',
                      child: Text('Save JPGs to Gallery'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _fmtDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = dt.toLocal();
    return '${months[local.month - 1]} ${local.day}, ${local.year}';
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _RenameScanDialog extends StatefulWidget {
  const _RenameScanDialog({required this.initialTitle});

  final String initialTitle;

  @override
  State<_RenameScanDialog> createState() => _RenameScanDialogState();
}

class _RenameScanDialogState extends State<_RenameScanDialog> {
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
