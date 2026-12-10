import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

class QuickNotesScreen extends ConsumerWidget {
  const QuickNotesScreen({super.key});

  Future<void> _editNote(
    BuildContext context,
    WidgetRef ref, {
    QuickNoteEntry? note,
  }) async {
    final result = await Navigator.of(context).push<(String, String)>(
      MaterialPageRoute<(String, String)>(
        builder: (_) => _QuickNoteEditor(note: note),
      ),
    );
    if (result == null) return;
    final notifier = ref.read(utilitiesProvider.notifier);
    if (note == null) {
      notifier.addQuickNote(title: result.$1, content: result.$2);
    } else {
      notifier.updateQuickNote(note.id, title: result.$1, content: result.$2);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = [...ref.watch(utilitiesProvider).quickNotes]
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });
    final notifier = ref.read(utilitiesProvider.notifier);
    return AppScaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editNote(context, ref),
        backgroundColor: context.accentColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New note'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.page,
          AppSpacing.page,
          96,
        ),
        children: [
          const AppHeader(
            title: 'Quick Notes',
            subtitle: 'Capture a thought before it slips away.',
            leadingIcon: Icons.sticky_note_2_rounded,
            leadingColor: AppColors.roseCoral,
            showBackButton: true,
          ),
          if (notes.isEmpty)
            const StatusCard(
              title: 'Nothing written yet',
              statusText: 'Tap New note to save a quick thought or checklist.',
              icon: Icons.sticky_note_2_outlined,
              accentOverride: AppColors.roseCoral,
            )
          else ...[
            SectionHeader(title: '${notes.length} saved note(s)'),
            ...notes.map(
              (note) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PremiumSurface(
                  child: ListTile(
                    onTap: () => _editNote(context, ref, note: note),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color:
                            (note.isPinned
                                    ? AppColors.peachAmber
                                    : AppColors.roseCoral)
                                .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        note.isPinned
                            ? Icons.push_pin_rounded
                            : Icons.sticky_note_2_rounded,
                        color: note.isPinned
                            ? AppColors.peachAmber
                            : AppColors.roseCoral,
                      ),
                    ),
                    title: Text(
                      note.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        note.content,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        switch (action) {
                          case 'pin':
                            notifier.toggleQuickNotePin(note.id);
                            break;
                          case 'edit':
                            _editNote(context, ref, note: note);
                            break;
                          case 'delete':
                            final ok = await CustomDialog.showConfirmation(
                              context,
                              title: 'Delete "${note.title}"?',
                              message:
                                  'This note will be permanently removed from your account.',
                              confirmLabel: 'Delete',
                              isDestructive: true,
                            );
                            if (ok == true) {
                              notifier.deleteQuickNote(note.id);
                            }
                            break;
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          value: 'pin',
                          child: Text(note.isPinned ? 'Unpin' : 'Pin'),
                        ),
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickNoteEditor extends StatefulWidget {
  const _QuickNoteEditor({this.note});

  final QuickNoteEntry? note;

  @override
  State<_QuickNoteEditor> createState() => _QuickNoteEditorState();
}

class _QuickNoteEditorState extends State<_QuickNoteEditor> {
  late final _titleController = TextEditingController(
    text: widget.note?.title ?? '',
  );
  late final _contentController = TextEditingController(
    text: widget.note?.content ?? '',
  );

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _save() {
    final content = _contentController.text.trim();
    if (content.isEmpty) return;
    Navigator.of(context).pop((_titleController.text, content));
  }

  @override
  Widget build(BuildContext context) {
    final content = _contentController.text.trim();
    final wordCount = content.isEmpty
        ? 0
        : content.split(RegExp(r'\s+')).length;

    return AppScaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeader(
              title: widget.note == null ? 'New note' : 'Edit note',
              subtitle: 'A quiet place to collect your thoughts',
              leadingIcon: Icons.sticky_note_2_rounded,
              leadingColor: AppColors.roseCoral,
              showBackButton: true,
            ),
            PremiumSurface(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.roseCoral.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.sticky_note_2_rounded,
                      color: AppColors.roseCoral,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      autofocus: widget.note == null,
                      textCapitalization: TextCapitalization.sentences,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: context.textPrimary,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Give your note a title',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PremiumSurface(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                child: TextField(
                  controller: _contentController,
                  onChanged: (_) => setState(() {}),
                  autofocus: widget.note != null,
                  expands: true,
                  minLines: null,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  textAlignVertical: TextAlignVertical.top,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontSize: 16, height: 1.55),
                  decoration: const InputDecoration(
                    hintText: 'Start writing…',
                    alignLabelWithHint: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.notes_rounded,
                    size: 17,
                    color: context.textSecondary,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '$wordCount words · ${content.length} characters',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            PrimaryButton(
              label: 'Save note',
              icon: Icons.check_rounded,
              onPressed: content.isEmpty ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
