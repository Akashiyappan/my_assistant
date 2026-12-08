import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:office_viewer/office_viewer.dart';

import '../../theme/app_theme.dart';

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
    return Scaffold(
      backgroundColor: AppColors.warmCream,
      appBar: AppBar(
        title: Text(_name ?? 'Document Reader', maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Open a document',
            onPressed: _picking ? null : _pickDocument,
            icon: const Icon(Icons.folder_open_outlined),
          ),
        ],
      ),
      body: _path == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.menu_book_rounded, size: 56, color: AppColors.forestGreen),
                    const SizedBox(height: AppSpacing.md),
                    Text('Read documents on your phone', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Open PDF, Word (.doc, .docx), or PowerPoint (.ppt, .pptx) files.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      onPressed: _picking ? null : _pickDocument,
                      icon: const Icon(Icons.folder_open_outlined),
                      label: Text(_picking ? 'Opening…' : 'Choose a document'),
                    ),
                  ],
                ),
              ),
            )
          : OfficeDocumentView(controller: _controller),
    );
  }
}
