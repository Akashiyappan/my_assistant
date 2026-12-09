import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/smart_media_manager/presentation/smart_media_providers.dart';
import '../../core/journey.dart';
import '../../platform/journey_controller.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../travel_alarm_screen.dart';
import '../utilities/utilities_provider.dart';

/// History tab displaying active Destination Alarm and recent utility activities.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key, required this.journeyController});

  final JourneyController journeyController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final utilState = ref.watch(utilitiesProvider);
    final mediaAsync = ref.watch(smartMediaLibraryProvider);

    return ListenableBuilder(
      listenable: journeyController,
      builder: (context, _) {
        final journey = journeyController.journey;
        final ringing = journey?.status == JourneyStatus.ringing;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.page,
            AppSpacing.page,
            104,
          ),
          children: [
            AppHeader(
              title: 'History',
              subtitle: 'Your recent activities',
              leadingIcon: Icons.history_rounded,
              leadingColor: AppColors.skyViolet,
              trailingIcon: utilState.activities.isEmpty
                  ? null
                  : Icons.delete_sweep_outlined,
              trailingTooltip: 'Clear history',
              onTrailingTap: utilState.activities.isEmpty
                  ? null
                  : () async {
                      final confirmed = await CustomDialog.showConfirmation(
                        context,
                        title: 'Clear Activity Log?',
                        message:
                            'Remove recent utility activity entries from this device?',
                        confirmLabel: 'Clear',
                        isDestructive: true,
                      );
                      if (confirmed == true) {
                        ref.read(utilitiesProvider.notifier).clearActivities();
                      }
                    },
            ),
            if (journey != null) ...[
              const SectionHeader(title: 'Active Now'),
              StatusCard(
                title: 'Destination Alarm',
                statusText: ringing
                    ? 'Wake up! Ringing for ${journey.destination.name}'
                    : 'Journey active • ${journey.destination.name}',
                icon: Icons.location_on_rounded,
                isAlert: ringing,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TravelAlarmScreen(controller: journeyController),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            const SectionHeader(title: 'Recent Activities'),
            if (utilState.activities.isEmpty)
              const StatusCard(
                title: 'No recent events',
                statusText:
                    'Your alarms, expenses, notes, and conversions appear here.',
                icon: Icons.history_toggle_off_rounded,
              )
            else
              ...utilState.activities.map((event) {
                final visual = _activityVisual(event.utilityTitle);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StatusCard(
                    title: event.utilityTitle,
                    statusText:
                        '${event.summary} • ${_relativeTime(event.timestamp)}',
                    icon: visual.icon,
                    accentOverride: visual.color,
                  ),
                );
              }),
            mediaAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
              data: (records) {
                if (records.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.lg),
                    SectionHeader(
                      title: 'Saved Media & Audio (${records.length})',
                    ),
                    ...records
                        .take(5)
                        .map(
                          (rec) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: StatusCard(
                              title: rec.fileName,
                              statusText:
                                  '${rec.category.label} • ${rec.formattedSize}',
                              icon: rec.isAudio
                                  ? Icons.audiotrack_rounded
                                  : Icons.perm_media_outlined,
                              accentOverride: AppColors.skyBlue,
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  ({IconData icon, Color color}) _activityVisual(String title) {
    final lower = title.toLowerCase();
    if (lower.contains('alarm') || lower.contains('destination')) {
      return (icon: Icons.location_on_rounded, color: AppColors.skyViolet);
    }
    if (lower.contains('video') || lower.contains('audio')) {
      return (icon: Icons.smart_display_rounded, color: AppColors.skyBlue);
    }
    if (lower.contains('expense') || lower.contains('group')) {
      return (
        icon: Icons.account_balance_wallet_rounded,
        color: AppColors.peachAmber,
      );
    }
    if (lower.contains('doc') || lower.contains('pdf')) {
      return (icon: Icons.description_rounded, color: AppColors.peachAmber);
    }
    if (lower.contains('note')) {
      return (icon: Icons.sticky_note_2_rounded, color: AppColors.roseCoral);
    }
    if (lower.contains('reminder')) {
      return (icon: Icons.alarm_rounded, color: AppColors.skyVioletLight);
    }
    return (icon: Icons.history_rounded, color: AppColors.skyViolet);
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) {
      return '${diff.inHours} ${diff.inHours == 1 ? 'hour' : 'hours'} ago';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays} ${diff.inDays == 1 ? 'day' : 'days'} ago';
    }
    final local = dt.toLocal();
    return '${local.month}/${local.day}/${local.year}';
  }
}
