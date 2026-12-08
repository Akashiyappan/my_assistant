import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey.dart';
import '../../platform/journey_controller.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';
import '../utilities/utility_registry.dart';
import 'utility_navigator.dart';

/// Categorized catalog displaying the available utilities in rounded-square grids.
class AllUtilitiesScreen extends ConsumerStatefulWidget {
  const AllUtilitiesScreen({super.key, required this.journeyController});

  final JourneyController journeyController;

  @override
  ConsumerState<AllUtilitiesScreen> createState() => _AllUtilitiesScreenState();
}

class _AllUtilitiesScreenState extends ConsumerState<AllUtilitiesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final utilState = ref.watch(utilitiesProvider);

    return ListenableBuilder(
      listenable: widget.journeyController,
      builder: (context, _) {
        final journey = widget.journeyController.journey;
        final hasActiveAlarm = journey != null;

        String? statusHint(String id) {
          return switch (id) {
            UtilityIds.destinationAlarm =>
              hasActiveAlarm
                  ? (journey.status == JourneyStatus.ringing
                        ? 'Ringing'
                        : 'Journey active')
                  : null,
            UtilityIds.expenseGroups =>
              '${utilState.expenseGroups.length} group(s)',
            UtilityIds.voiceNotes =>
              utilState.voiceNotes.isNotEmpty
                  ? '${utilState.voiceNotes.length} saved'
                  : null,
            UtilityIds.quickNotes =>
              utilState.quickNotes.isNotEmpty
                  ? '${utilState.quickNotes.length} saved'
                  : null,
            UtilityIds.smartReminders =>
              utilState.reminders.isNotEmpty
                  ? '${utilState.reminders.length} scheduled'
                  : null,
            _ => null,
          };
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            const AppHeader(
              title: 'All Utilities',
              subtitle: 'Tools for everyday tasks',
            ),
            AppSearchBar(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: AppSpacing.lg),
            for (final category in UtilityCategory.values) ...[
              Builder(
                builder: (context) {
                  final items = UtilityCatalog.byCategory(category)
                      .where((u) => u.matches(_query))
                      .toList();
                  if (items.isEmpty) return const SizedBox.shrink();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(title: category.label),
                      UtilityGrid(
                        children: items
                            .map(
                              (u) => UtilitySquareCard(
                                title: u.title,
                                subtitle: statusHint(u.id),
                                icon: u.icon,
                                useTerracottaAccent: u.useTerracotta,
                                isActive:
                                    u.id == UtilityIds.destinationAlarm &&
                                    hasActiveAlarm,
                                onTap: () => openUtilityScreen(
                                  context,
                                  utility: u,
                                  journeyController: widget.journeyController,
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  );
                },
              ),
            ],
            if (UtilityCatalog.all.where((u) => u.matches(_query)).isEmpty)
              const StatusCard(
                title: 'No matching utilities',
                statusText:
                    'Try searching for alarm, downloader, audio, or expense.',
                icon: Icons.search_off_rounded,
              ),
          ],
        );
      },
    );
  }
}
