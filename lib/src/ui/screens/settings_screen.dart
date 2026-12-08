import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

/// Application Settings tab using Warm Cream, Soft Ivory cards, and CustomDialog.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(utilitiesProvider);
    final notifier = ref.read(utilitiesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const AppHeader(
          title: 'Settings',
          subtitle: 'Preferences & storage',
        ),
        const SectionHeader(title: 'Data & Privacy'),
        Card(
          child: Column(
            children: [
              const ListTile(
                leading: Icon(
                  Icons.shield_outlined,
                  color: AppColors.forestGreen,
                ),
                title: Text('On-Device Processing'),
                subtitle: Text(
                  'Destination Alarm, expense groups, voice notes, and video-to-audio extraction run locally. No platform passwords or cookies are stored.',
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
                          message:
                              'This clears recent activity entries while keeping your alarms, groups, notes, and media files intact.',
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
          statusText: 'Personal Utility Platform • 5 Core Tools',
          icon: Icons.eco_outlined,
        ),
      ],
    );
  }
}
