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
    final titleController = TextEditingController(text: note?.title ?? '');
    final contentController = TextEditingController(text: note?.content ?? '');
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(note == null ? 'New Quick Note' : 'Edit Note'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: contentController,
                autofocus: note == null,
                minLines: 4,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note',
                  alignLabelWithHint: true,
                  hintText: 'Write something you want to remember…',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (contentController.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, (
                titleController.text,
                contentController.text,
              ));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    titleController.dispose();
    contentController.dispose();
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
        backgroundColor: AppColors.forestGreen,
        foregroundColor: AppColors.softIvory,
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
            subtitle: 'Capture a thought before it slips away',
            showBackButton: true,
          ),
          if (notes.isEmpty)
            const StatusCard(
              title: 'Nothing written yet',
              statusText: 'Tap New note to save a quick thought or checklist.',
              icon: Icons.sticky_note_2_outlined,
            )
          else ...[
            SectionHeader(title: '${notes.length} saved note(s)'),
            ...notes.map(
              (note) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    onTap: () => _editNote(context, ref, note: note),
                    leading: Icon(
                      note.isPinned
                          ? Icons.push_pin_rounded
                          : Icons.sticky_note_2_outlined,
                      color: note.isPinned
                          ? AppColors.burntOrange
                          : AppColors.forestGreen,
                    ),
                    title: Text(
                      note.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        note.content,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) {
                        switch (action) {
                          case 'pin':
                            notifier.toggleQuickNotePin(note.id);
                            break;
                          case 'edit':
                            _editNote(context, ref, note: note);
                            break;
                          case 'delete':
                            notifier.deleteQuickNote(note.id);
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
