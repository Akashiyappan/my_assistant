import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';

import '../../platform/firebase_state_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_provider.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

/// Application Settings tab matching the Sky Assistant design with profile card,
/// live theme switcher, notifications toggle, location/backup tools, and info.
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
    if (picked.isEmpty || !context.mounted) return;
    final bytes = await picked.first.readAsBytes();
    if (!context.mounted) return;
    final confirm = await CustomDialog.showConfirmation(
      context,
      title: 'Restore this backup?',
      message:
          'This replaces the saved notes, reminders, and expenses on this device.',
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

  Future<void> _editProfile(BuildContext context, WidgetRef ref) async {
    final prefs = ref.read(appPreferencesProvider);
    final nameCtrl = TextEditingController(text: prefs.profileName);
    final handleCtrl = TextEditingController(text: prefs.profileHandle);

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CustomDialog(
        title: 'Edit Profile',
        confirmLabel: 'Save',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Display Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: handleCtrl,
              decoration: const InputDecoration(labelText: 'Subtitle / Email'),
            ),
          ],
        ),
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    );
    if (saved == true) {
      await ref
          .read(appPreferencesProvider.notifier)
          .setProfile(name: nameCtrl.text, handle: handleCtrl.text);
    }
    nameCtrl.dispose();
    handleCtrl.dispose();
  }

  Future<void> _showSetupGuide(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Location & Alarm Setup'),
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

  Future<void> _showBackupSheet(BuildContext context, WidgetRef ref) {
    final state = ref.read(utilitiesProvider);
    final notifier = ref.read(utilitiesProvider.notifier);
    final cloudErr = FirebaseStateStore.instance.lastWriteError;
    final lastCloud = FirebaseStateStore.instance.lastSuccessfulWriteAt;

    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Data & Backup',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(
                  cloudErr == null
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  color: cloudErr == null
                      ? AppColors.mintTeal
                      : AppColors.peachAmber,
                ),
                title: const Text('Cloud backup status'),
                subtitle: Text(
                  cloudErr ??
                      (lastCloud == null
                          ? 'Data is saved locally. Cloud backup activates when Firebase is connected.'
                          : 'Last successful backup: ${lastCloud.toLocal()}'),
                ),
              ),
              ListTile(
                leading: Icon(
                  Icons.upload_file_outlined,
                  color: context.accentColor,
                ),
                title: const Text('Export JSON backup'),
                subtitle: const Text(
                  'Share notes, reminders, and expenses.',
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _export(context, ref);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.restore_page_outlined,
                  color: context.accentColor,
                ),
                title: const Text('Restore JSON backup'),
                subtitle: const Text('Import a Sky Assistant backup file.'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _import(context, ref);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.error,
                ),
                title: const Text('Clear Activity History'),
                subtitle: Text('${state.activities.length} logged event(s)'),
                enabled: state.activities.isNotEmpty,
                onTap: state.activities.isEmpty
                    ? null
                    : () async {
                        Navigator.pop(sheetContext);
                        final ok = await CustomDialog.showConfirmation(
                          context,
                          title: 'Clear Activity History?',
                          message:
                              'This clears recent activity entries while keeping your alarms, groups, notes, and media files intact.',
                          confirmLabel: 'Clear',
                          isDestructive: true,
                        );
                        if (ok == true) notifier.clearActivities();
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showInfoDialog(
    BuildContext context, {
    required String title,
    required String body,
  }) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final initialLetter = prefs.profileName.isNotEmpty
        ? prefs.profileName[0].toUpperCase()
        : 'S';

    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const AppHeader(
            title: 'Settings',
            leadingIcon: Icons.settings_rounded,
            leadingColor: AppColors.skyViolet,
            showBackButton: true,
          ),

        // Profile Card
        PremiumSurface(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              onTap: () => _editProfile(context, ref),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: AppColors.alarmGradient,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          initialLetter,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prefs.profileName,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            prefs.profileHandle,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: context.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Grouped Preferences Card
        PremiumSurface(
          child: Column(
            children: [
              _SettingsRow(
                icon: Icons.notifications_rounded,
                iconColor: AppColors.peachAmber,
                title: 'Notifications',
                trailing: Switch(
                  value: prefs.notificationsEnabled,
                  onChanged: (v) => ref
                      .read(appPreferencesProvider.notifier)
                      .setNotificationsEnabled(v),
                ),
                onTap: () => ref
                    .read(appPreferencesProvider.notifier)
                    .setNotificationsEnabled(!prefs.notificationsEnabled),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.location_on_rounded,
                iconColor: AppColors.skyViolet,
                title: 'Location Settings',
                onTap: () => _showSetupGuide(context),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.cloud_sync_rounded,
                iconColor: AppColors.mintTeal,
                title: 'Data & Privacy',
                onTap: () => _showBackupSheet(context, ref),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.info_rounded,
                iconColor: AppColors.peachAmber,
                title: 'About App',
                onTap: () => _showInfoDialog(
                  context,
                  title: 'About Sky Assistant',
                  body:
                      'Sky Assistant is your smart travel and utility buddy — featuring GPS Destination Alarms, Video to Audio extraction, Expense Tracking, Doc Reader, Speedometer, Quick Notes, and Smart Reminders.',
                ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.help_rounded,
                iconColor: AppColors.warning,
                title: 'Help & Support',
                onTap: () => _showInfoDialog(
                  context,
                  title: 'Help & Support',
                  body:
                      'For reliable Destination Alarms, grant "Allow all the time" location access and disable battery optimization for Sky Assistant. Export JSON backups regularly from Data & Privacy.',
                ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.shield_rounded,
                iconColor: AppColors.skyBlue,
                title: 'Privacy Policy',
                onTap: () => _showInfoDialog(
                  context,
                  title: 'Privacy Policy',
                  body:
                      'Your notes, reminders, expenses, and media files stay locally on your device. When Firebase is enabled, non-media utility state can back up to an anonymous installation-linked store. Active alarms and media files never leave your device.',
                ),
              ),
            ],
          ),
        ),
      ],
    ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      trailing:
          trailing ??
          Icon(Icons.chevron_right_rounded, color: context.textSecondary),
      onTap: onTap,
    );
  }
}
