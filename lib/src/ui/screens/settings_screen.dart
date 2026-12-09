import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';

import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';
import '../../platform/firebase_state_store.dart';

/// Application Settings tab using Warm Cream, Soft Ivory cards, and CustomDialog.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _export(BuildContext context, WidgetRef ref) async {
    final bytes = Uint8List.fromList(
      utf8.encode(ref.read(utilitiesProvider.notifier).exportBackup()),
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            name: 'sky-assistant-backup.json',
            mimeType: 'application/json',
          ),
        ],
        text: 'Sky Assistant data backup',
      ),
    );
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked.isEmpty || !context.mounted) {
      return;
    }
    final bytes = await picked.first.readAsBytes();
    if (!context.mounted) return;
    final confirm = await CustomDialog.showConfirmation(
      context,
      title: 'Restore this backup?',
      message: 'This replaces the saved notes, reminders, and expenses on this device.',
      confirmLabel: 'Restore',
    );
    if (confirm != true || !context.mounted) return;
    try {
      final synced = await ref
          .read(utilitiesProvider.notifier)
          .importBackup(utf8.decode(bytes));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            synced
                ? 'Backup restored and synced.'
                : 'Backup restored on this device. Cloud sync is unavailable.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not restore backup: $error')),
      );
    }
  }

  Future<void> _showSetupGuide(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Alarm and reminder setup'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Destination alarm: enable precise location. For background monitoring, allow location all the time and allow the app to run without battery restrictions.',
            ),
            SizedBox(height: 12),
            Text(
              'Reminders: allow notifications. Android may also require exact alarm access for reminders at the selected time.',
            ),
            SizedBox(height: 12),
            Text(
              'If an alarm is late, check the active journey card for its last location check and any reported issue.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            Geolocator.openAppSettings();
          },
          child: const Text('Open app settings'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(utilitiesProvider);
    final notifier = ref.read(utilitiesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.page),
      children: [
        const AppHeader(title: 'Settings', subtitle: 'Preferences & storage'),
        const SectionHeader(title: 'Data & Privacy'),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.tune_rounded,
              color: AppColors.forestGreen,
            ),
            title: const Text('Alarm and reminder setup'),
            subtitle: const Text(
              'Check permissions and background operation settings.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showSetupGuide(context),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Column(
            children: [
              const ListTile(
                leading: Icon(
                  Icons.shield_outlined,
                  color: AppColors.forestGreen,
                ),
                title: Text('Cloud & Device Storage'),
                subtitle: Text(
                  'Expenses, voice notes, recent activity, and your saved destination can back up to an anonymous account tied to this installation when Firebase is enabled. Active alarms and media files stay on this device.',
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.upload_file_outlined,
                  color: AppColors.forestGreen,
                ),
                title: const Text('Export backup'),
                subtitle: const Text(
                  'Share a JSON copy of notes, reminders, and expenses.',
                ),
                onTap: () => _export(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.restore_page_outlined,
                  color: AppColors.forestGreen,
                ),
                title: const Text('Restore backup'),
                subtitle: const Text('Import a Sky Assistant JSON backup.'),
                onTap: () => _import(context, ref),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  FirebaseStateStore.instance.lastWriteError == null
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  color: FirebaseStateStore.instance.lastWriteError == null
                      ? AppColors.forestGreen
                      : AppColors.burntOrange,
                ),
                title: const Text('Cloud backup status'),
                subtitle: Text(
                  FirebaseStateStore.instance.lastWriteError ??
                      (FirebaseStateStore.instance.lastSuccessfulWriteAt == null
                          ? 'No successful cloud backup recorded this session. Data is saved locally.'
                          : 'Last successful backup: ${FirebaseStateStore.instance.lastSuccessfulWriteAt!.toLocal()}'),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.burntOrange,
                ),
                title: const Text('Clear Activity History'),
                subtitle: Text('${state.activities.length} logged event(s)'),
                onTap: state.activities.isEmpty
                    ? null
                    : () async {
                        final ok = await CustomDialog.showConfirmation(
                          context,
                          title: 'Clear Activity History?',
                          message: 'This clears recent activity entries while keeping your alarms, groups, notes, and media files intact.',
                          confirmLabel: 'Clear',
                          isDestructive: true,
                        );
                        if (ok == true) {
                          notifier.clearActivities();
                        }
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const StatusCard(
          title: 'Sky Assistant',
          statusText: 'Personal utility platform · travel, media, productivity, and finance',
          icon: Icons.eco_outlined,
        ),
      ],
    );
  }
}
