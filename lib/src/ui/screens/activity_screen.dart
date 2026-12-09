import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/smart_media_manager/presentation/smart_media_providers.dart';
import '../../core/journey.dart';
import '../../platform/journey_controller.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../travel_alarm_screen.dart';
import '../utilities/utilities_provider.dart';

/// Activity tab displaying active Destination Alarm and recent utility history.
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
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            AppHeader(
              title: 'Activity',
              subtitle: 'Active utilities & recent logs',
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
                        message: 'Remove recent utility activity entries from this device?',
                        confirmLabel: 'Clear',
                        isDestructive: true,
                      );
                      if (confirmed == true) {
                        ref.read(utilitiesProvider.notifier).clearActivities();
                      }
                    },
            ),
            const SectionHeader(title: 'Active Utilities'),
            if (journey == null)
              const StatusCard(
                title: 'No active alarms',
                statusText:
                    'Start Destination Alarm when heading to a destination.',
                icon: Icons.alarm_off_rounded,
              )
            else
              StatusCard(
                title: 'Destination Alarm',
                statusText: ringing
                    ? 'Wake up! Ringing for ${journey.destination.name}'
                    : 'Journey active • ${journey.destination.name}',
                icon: Icons.alarm_on_rounded,
                isAlert: ringing,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TravelAlarmScreen(controller: journeyController),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Recent Activity'),
            if (utilState.activities.isEmpty)
              const StatusCard(
                title: 'No recent events',
                statusText: 'Your expense entries, voice notes, and downloads appear here.',
                icon: Icons.timeline_rounded,
              )
            else
              ...utilState.activities.map(
                (event) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: StatusCard(
                    title: event.utilityTitle,
                    statusText:
                        '${event.summary} • ${_fmtTime(event.timestamp)}',
                    icon: Icons.history_rounded,
                    useTerracotta: true,
                  ),
                ),
              ),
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
                              icon: Icons.perm_media_outlined,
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

  String _fmtTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
