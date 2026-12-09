import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/smart_media_manager/models/smart_media_models.dart';
import '../../features/smart_media_manager/presentation/smart_media_manager_screen.dart';
import '../../features/smart_media_manager/presentation/smart_media_providers.dart';
import '../core/journey.dart';
import '../platform/journey_controller.dart';
import '../theme/app_theme.dart';
import 'components/components.dart';
import 'screens/activity_screen.dart';
import 'screens/all_utilities_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/document_reader_screen.dart';
import 'screens/expense_groups_screen.dart';
import 'screens/quick_notes_screen.dart';
import 'screens/reminders_screen.dart';
import 'screens/utility_navigator.dart';
import 'travel_alarm_screen.dart';
import 'utilities/utilities_provider.dart';
import 'utilities/utility_registry.dart';

/// Main Home Dashboard and Bottom Navigation Shell for My Assistant.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final JourneyController controller;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final AppLifecycleListener _lifecycle;
  final _searchCtrl = TextEditingController();
  StreamSubscription<IncomingSharedMedia>? _shareSub;

  int _tabIndex = 0;
  String _searchQuery = '';

  JourneyController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resumeSafely);
    unawaited(_resumeSafely());
    unawaited(_initShareListener());
  }

  Future<void> _initShareListener() async {
    final shareService = ref.read(shareImportServiceProvider);
    final initial = await shareService.getInitialSharedMedia();
    if (initial != null && mounted) {
      await _handleIncomingShare(initial);
    }
    _shareSub = shareService.sharedMediaStream().listen(_handleIncomingShare);
  }

  Future<void> _handleIncomingShare(IncomingSharedMedia shared) async {
    final extension = shared.name.split('.').last.toLowerCase();
    final isDocument =
        shared.mimeType == 'application/pdf' ||
        shared.mimeType.contains('wordprocessingml') ||
        shared.mimeType == 'application/msword' ||
        shared.mimeType.contains('presentationml') ||
        shared.mimeType == 'application/vnd.ms-powerpoint' ||
        const {'pdf', 'doc', 'docx', 'ppt', 'pptx'}.contains(extension);
    if (isDocument) {
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DocumentReaderScreen(
            initialPath: shared.path,
            initialName: shared.name,
          ),
        ),
      );
      return;
    }
    final imported = await ref
        .read(audioExtractionProvider.notifier)
        .importSharedMedia(shared);
    if (!mounted || imported == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SmartMediaManagerScreen()),
    );
  }

  Future<void> _resumeSafely() async {
    try {
      await _controller.resume();
    } catch (_) {
      // Any JourneyStartException is surfaced when opening Destination Alarm.
    }
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    _lifecycle.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _greetingForNow() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeDashboard(context),
      AllUtilitiesScreen(journeyController: _controller),
      ActivityScreen(journeyController: _controller),
      const SettingsScreen(),
    ];

    return AppScaffold(
      body: IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _tabIndex,
        onTap: (idx) => setState(() => _tabIndex = idx),
      ),
    );
  }

  Widget _buildHomeDashboard(BuildContext context) {
    final utilState = ref.watch(utilitiesProvider);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final journey = _controller.journey;
        final ringing = journey?.status == JourneyStatus.ringing;

        final visibleUtilities = UtilityCatalog.all
            .where((u) => u.matches(_searchQuery))
            .toList();
        final query = _searchQuery.trim().toLowerCase();
        final matches = <({String title, String subtitle, Widget screen})>[
          ...utilState.quickNotes
              .where(
                (item) => '${item.title} ${item.content}'
                    .toLowerCase()
                    .contains(query),
              )
              .map(
                (item) => (
                  title: item.title,
                  subtitle: item.content,
                  screen: const QuickNotesScreen(),
                ),
              ),
          ...utilState.expenseGroups
              .where((item) => item.name.toLowerCase().contains(query))
              .map(
                (item) => (
                  title: item.name,
                  subtitle: 'Expense group',
                  screen: const ExpenseGroupsScreen(),
                ),
              ),
          ...utilState.expenses
              .where(
                (item) => '${item.title} ${item.paidBy} ${item.amount}'
                    .toLowerCase()
                    .contains(query),
              )
              .map(
                (item) => (
                  title: item.title,
                  subtitle: 'Expense · ${item.amount.toStringAsFixed(2)}',
                  screen: const ExpenseGroupsScreen(),
                ),
              ),
          ...utilState.reminders
              .where((item) => item.title.toLowerCase().contains(query))
              .map(
                (item) => (
                  title: item.title,
                  subtitle: 'Reminder · ${item.scheduledAt}',
                  screen: const RemindersScreen(),
                ),
              ),
        ];

        String? cardSubtitle(String id) => switch (id) {
          UtilityIds.destinationAlarm =>
            journey == null ? null : (ringing ? 'Ringing!' : 'Journey active'),
          UtilityIds.expenseGroups =>
            '${utilState.expenseGroups.length} group(s)',
          UtilityIds.quickNotes =>
            utilState.quickNotes.isEmpty
                ? null
                : '${utilState.quickNotes.length} saved',
          UtilityIds.smartReminders =>
            utilState.reminders.isEmpty
                ? null
                : '${utilState.reminders.length} scheduled',
          _ => null,
        };

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            AppHeader(
              title: 'Sky Assistant',
              subtitle: _greetingForNow(),
              trailingIcon: Icons.settings_outlined,
              trailingTooltip: 'Settings',
              onTrailingTap: () => setState(() => _tabIndex = 3),
            ),
            AppSearchBar(
              controller: _searchCtrl,
              hintText: 'What do you need today?',
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            const SizedBox(height: AppSpacing.lg),

            if (query.isNotEmpty) ...[
              SectionHeader(title: 'Saved items (${matches.length})'),
              if (matches.isEmpty)
                const StatusCard(
                  title: 'No saved items matched',
                  statusText: 'Try another word or phrase.',
                  icon: Icons.search_off_rounded,
                )
              else
                ...matches
                    .take(8)
                    .map(
                      (match) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.search_rounded),
                          title: Text(
                            match.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            match.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => match.screen,
                            ),
                          ),
                        ),
                      ),
                    ),
              const SizedBox(height: AppSpacing.md),
            ],

            if (journey != null) ...[
              SectionHeader(
                title: 'Active Utilities',
                actionLabel: 'Activity',
                onAction: () => setState(() => _tabIndex = 2),
              ),
              StatusCard(
                title: 'Destination Alarm',
                statusText: ringing
                    ? 'Wake up! Ringing for ${journey.destination.name}'
                    : 'Journey active • ${journey.destination.name}',
                icon: Icons.alarm_on_rounded,
                isAlert: ringing,
                trailing: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ringing
                        ? AppColors.error
                        : AppColors.forestGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                  ),
                  onPressed: _controller.stop,
                  child: Text(ringing ? 'Stop' : 'End'),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TravelAlarmScreen(controller: _controller),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            SectionHeader(
              title: _searchQuery.trim().isEmpty
                  ? 'Quick Actions'
                  : 'Matching Utilities',
              actionLabel: 'See all',
              onAction: () => setState(() => _tabIndex = 1),
            ),
            if (visibleUtilities.isEmpty)
              const StatusCard(
                title: 'No utilities matched',
                statusText:
                    'Try searching for alarm, video, audio, or expense.',
                icon: Icons.search_off_rounded,
              )
            else
              UtilityGrid(
                children: visibleUtilities
                    .map(
                      (u) => UtilitySquareCard(
                        title: u.title,
                        subtitle: cardSubtitle(u.id),
                        icon: u.icon,
                        useTerracottaAccent: u.useTerracotta,
                        isActive:
                            u.id == UtilityIds.destinationAlarm &&
                            journey != null,
                        onTap: () => openUtilityScreen(
                          context,
                          utility: u,
                          journeyController: _controller,
                        ),
                      ),
                    )
                    .toList(),
              ),
          ],
        );
      },
    );
  }
}
