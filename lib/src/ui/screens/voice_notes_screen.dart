import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

/// Voice Notes screen for saving and sharing quick spoken/dictated memos.
class VoiceNotesScreen extends ConsumerStatefulWidget {
  const VoiceNotesScreen({super.key});

  @override
  ConsumerState<VoiceNotesScreen> createState() => _VoiceNotesScreenState();
}

class _VoiceNotesScreenState extends ConsumerState<VoiceNotesScreen> {
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  void _saveNote() {
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) return;
    ref
        .read(utilitiesProvider.notifier)
        .addVoiceNote(_titleCtrl.text, content);
    _titleCtrl.clear();
    _contentCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(utilitiesProvider);
    final notifier = ref.read(utilitiesProvider.notifier);

    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          const AppHeader(
            title: 'Voice Notes',
            subtitle: 'Quick Memos',
            showBackButton: true,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Memo title (optional)',
                      hintText: 'e.g. Meeting summary',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _contentCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Note / voice dictation',
                      hintText: 'Use keyboard mic or type your memo...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Save Voice Note',
                    icon: Icons.mic_none_rounded,
                    onPressed: _saveNote,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Saved Notes (${state.voiceNotes.length})'),
          if (state.voiceNotes.isEmpty)
            const StatusCard(
              title: 'No voice notes yet',
              statusText: 'Tap the keyboard mic or type a memo above to save.',
              icon: Icons.mic_none_rounded,
            )
          else
            ...state.voiceNotes.map(
              (note) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.forestGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        color: AppColors.forestGreen,
                      ),
                    ),
                    title: Text(
                      note.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(note.content),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Share',
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(text: '${note.title}\n${note.content}'),
                          ),
                          icon: const Icon(
                            Icons.share_outlined,
                            color: AppColors.forestGreen,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: () => notifier.deleteVoiceNote(note.id),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.mutedText,
                          ),
                        ),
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
