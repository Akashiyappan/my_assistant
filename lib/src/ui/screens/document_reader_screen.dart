import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:office_viewer/office_viewer.dart';

import '../../../features/document_scanner/presentation/document_scanner_screen.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';

/// Document picker and viewer for PDF, Word, and PowerPoint files.
class DocumentReaderScreen extends StatefulWidget {
  const DocumentReaderScreen({super.key, this.initialPath, this.initialName});

  final String? initialPath;
  final String? initialName;

  @override
  State<DocumentReaderScreen> createState() => _DocumentReaderScreenState();
}

class _DocumentReaderScreenState extends State<DocumentReaderScreen> {
  final _controller = OfficeDocumentController();
  String? _path;
  String? _name;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _path = widget.initialPath;
    _name = widget.initialName;
    if (_path != null) _load(_path!);
  }

  Future<void> _pickDocument() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'doc', 'docx', 'ppt', 'pptx'],
      );
      if (!mounted || picked == null || picked.path == null) return;
      setState(() {
        _path = picked.path;
        _name = picked.name;
      });
      _load(picked.path!);
    } catch (error) {
      if (mounted) _showMessage('Could not open this file: $error');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _load(String path) async {
    if (!await File(path).exists()) {
      if (mounted) _showMessage('This document is no longer available.');
      return;
    }
    await _controller.load(DocumentSource.file(path));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_path != null) {
      return Scaffold(
        backgroundColor: context.isDarkMode
            ? AppColors.nightCanvas
            : AppColors.skyCanvas,
        appBar: AppBar(
          title: Text(
            _name ?? 'Doc Reader',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: 'Open a document',
              onPressed: _picking ? null : _pickDocument,
              icon: const Icon(Icons.folder_open_outlined),
            ),
          ],
        ),
        body: OfficeDocumentView(controller: _controller),
      );
    }

    return AppScaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppHeader(
              title: 'Doc Reader',
              subtitle: 'Open and read your documents easily.',
              leadingIcon: Icons.description_rounded,
              leadingColor: AppColors.peachAmber,
              showBackButton: true,
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: _DocIllustration()),
                      const SizedBox(height: 30),
                      PrimaryButton(
                        label: _picking ? 'Opening…' : 'Open File',
                        icon: Icons.folder_rounded,
                        isLoading: _picking,
                        onPressed: _picking ? null : _pickDocument,
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: 'Scan Document',
                        icon: Icons.document_scanner_rounded,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DocumentScannerScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Supports PDF, DOC, DOCX, PPT, PPTX...',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocIllustration extends StatelessWidget {
  const _DocIllustration();

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return Container(
      width: 184,
      height: 184,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.nightSurface : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.subtleBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.skyViolet.withValues(alpha: isDark ? 0.24 : 0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Image.asset(
          AppAssets.docReaderHero,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Center(
            child: Icon(
              Icons.description_rounded,
              size: 72,
              color: context.accentColor,
            ),
          ),
        ),
      ),
    );
  }
}
