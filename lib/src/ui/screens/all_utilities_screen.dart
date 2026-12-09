import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/journey.dart';
import '../../platform/journey_controller.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';
import '../utilities/utility_registry.dart';
import 'utility_navigator.dart';

/// Categorized Tools catalog displaying all utilities in vibrant rounded-square grids.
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

        String statusHint(UtilityDescriptor u) {
          return switch (u.id) {
            UtilityIds.destinationAlarm =>
              hasActiveAlarm
                  ? (journey.status == JourneyStatus.ringing
                        ? 'Ringing now'
                        : 'Journey active')
                  : u.shortSubtitle,
            UtilityIds.expenseGroups =>
              '${utilState.expenseGroups.length} group(s)',
            UtilityIds.quickNotes =>
              utilState.quickNotes.isNotEmpty
                  ? '${utilState.quickNotes.length} saved'
                  : u.shortSubtitle,
            UtilityIds.smartReminders =>
              utilState.reminders.isNotEmpty
                  ? '${utilState.reminders.length} scheduled'
                  : u.shortSubtitle,
            _ => u.shortSubtitle,
          };
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.page,
            AppSpacing.page,
            104,
          ),
          children: [
            const AppHeader(
              title: 'Tools',
              subtitle: 'Smart utilities for travel, media, and daily life',
              leadingIcon: Icons.grid_view_rounded,
            ),
            AppSearchBar(
              controller: _searchCtrl,
              hintText: 'Search all tools...',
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
                                subtitle: statusHint(u),
                                icon: u.icon,
                                gradientColors: u.gradientColors,
                                accentColor: u.accentColor,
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
                      const SizedBox(height: AppSpacing.md),
                    ],
                  );
                },
              ),
            ],
            if (UtilityCatalog.all.where((u) => u.matches(_query)).isEmpty)
              const StatusCard(
                title: 'No matching tools',
                statusText:
                    'Try searching for alarm, video, audio, or expense.',
                icon: Icons.search_off_rounded,
              ),
          ],
        );
      },
    );
  }
}
