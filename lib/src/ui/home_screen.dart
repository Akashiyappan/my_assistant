import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/smart_media_manager/models/smart_media_models.dart';
import '../../features/smart_media_manager/presentation/smart_media_manager_screen.dart';
import '../../features/smart_media_manager/presentation/smart_media_providers.dart';
import '../core/journey.dart';
import '../platform/firebase_state_store.dart';
import '../platform/journey_controller.dart';
import '../theme/app_theme.dart';
import '../theme/theme_provider.dart';
import 'components/components.dart';
import 'screens/activity_screen.dart';
import 'screens/all_utilities_screen.dart';
import 'screens/document_reader_screen.dart';
import 'screens/expense_groups_screen.dart';
import 'screens/quick_notes_screen.dart';
import 'screens/reminders_screen.dart';
import 'screens/utility_navigator.dart';
import 'travel_alarm_screen.dart';
import 'utilities/utilities_provider.dart';
import 'utilities/utility_registry.dart';

/// Main Home Dashboard and Bottom Navigation Shell for Sky Assistant.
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

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHomeDashboard(context),
      AllUtilitiesScreen(journeyController: _controller),
      ActivityScreen(journeyController: _controller),
    ];

    return AppScaffold(
      body: IndexedStack(index: _tabIndex.clamp(0, pages.length - 1), children: pages),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _tabIndex.clamp(0, pages.length - 1),
        onTap: (idx) => setState(() => _tabIndex = idx),
      ),
    );
  }

  Widget _buildHomeDashboard(BuildContext context) {
    final utilState = ref.watch(utilitiesProvider);
    final prefs = ref.watch(appPreferencesProvider);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final journey = _controller.journey;
        final ringing = journey?.status == JourneyStatus.ringing;

        final query = _searchQuery.trim().toLowerCase();
        final visibleUtilities = UtilityCatalog.all
            .where((u) => u.matches(_searchQuery))
            .toList();
        final featuredUtilities = UtilityCatalog.featured;
        final quickAccessUtilities = UtilityCatalog.quickAccess;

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
                  subtitle: 'Expense · ₹${item.amount.toStringAsFixed(0)}',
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

        String? dynamicSubtitle(UtilityDescriptor u) => switch (u.id) {
          UtilityIds.destinationAlarm when journey != null =>
            ringing ? 'Wake up! Ringing now' : 'Active • ${journey.destination.name}',
          UtilityIds.expenseGroups when utilState.expenses.isNotEmpty =>
            '₹${utilState.grandTotalExpenses.toStringAsFixed(0)} spent',
          UtilityIds.quickNotes when utilState.quickNotes.isNotEmpty =>
            '${utilState.quickNotes.length} saved',
          UtilityIds.smartReminders when utilState.reminders.isNotEmpty =>
            '${utilState.reminders.length} scheduled',
          _ => u.shortSubtitle,
        };

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.page,
            AppSpacing.page,
            104,
          ),
          children: [
            AppHeader(
              title: 'Hello, ${prefs.profileName} 👋',
              subtitle: 'Explore more, do more...',
              extraTrailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (FirebaseStateStore.instance.currentUser != null) ...[
                    _AccountMenuButton(
                      email:
                          FirebaseStateStore.instance.currentUserEmail ??
                          'Signed in',
                      onSyncNow: () async {
                        await ref
                            .read(utilitiesProvider.notifier)
                            .reloadForCurrentUser();
                        if (!context.mounted) return;
                        final err =
                            FirebaseStateStore.instance.lastReadError ??
                            FirebaseStateStore.instance.lastWriteError;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              err == null
                                  ? 'Synced with Firebase.'
                                  : 'Firebase sync failed: $err',
                            ),
                          ),
                        );
                      },
                      onSignOut: () async {
                        ref
                            .read(utilitiesProvider.notifier)
                            .clearInMemoryForSignOut();
                        await FirebaseStateStore.instance.signOut();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                  _ThemeMenuButton(
                    currentMode: prefs.themeMode,
                    onSelected: (mode) => ref
                        .read(appPreferencesProvider.notifier)
                        .setThemeMode(mode),
                  ),
                ],
              ),
              trailingIcon: Icons.notifications_rounded,
              trailingTooltip: 'Reminders & Alerts',
              onTrailingTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RemindersScreen(),
                ),
              ),
            ),
            AppSearchBar(
              controller: _searchCtrl,
              prefixIcon: Icons.search_rounded,
              hintText: 'Search tools, notes, expenses...',
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            const SizedBox(height: AppSpacing.md),

            if (journey != null) ...[
              StatusCard(
                title: 'Destination Alarm',
                statusText: ringing
                    ? 'Wake up! Ringing for ${journey.destination.name}'
                    : 'Journey active • ${journey.destination.name}',
                icon: Icons.notifications_active_rounded,
                isAlert: ringing,
                trailing: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: ringing
                        ? AppColors.error
                        : context.accentColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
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
                      (match) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: StatusCard(
                          title: match.title,
                          statusText: match.subtitle,
                          icon: Icons.search_rounded,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => match.screen,
                            ),
                          ),
                        ),
                      ),
                    ),
              const SizedBox(height: AppSpacing.md),
              const SectionHeader(title: 'Matching Tools'),
              if (visibleUtilities.isEmpty)
                const StatusCard(
                  title: 'No tools matched',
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
                          subtitle: dynamicSubtitle(u),
                          icon: u.icon,
                          gradientColors: u.gradientColors,
                          accentColor: u.accentColor,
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
            ] else ...[
              UtilityGrid(
                children: featuredUtilities
                    .map(
                      (u) => UtilitySquareCard(
                        title: u.title,
                        subtitle: dynamicSubtitle(u),
                        icon: u.icon,
                        gradientColors: u.gradientColors,
                        accentColor: u.accentColor,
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
              const SizedBox(height: AppSpacing.md),
              SectionHeader(
                title: 'Quick Access',
                actionLabel: 'See all',
                onAction: () => setState(() => _tabIndex = 1),
              ),
              Row(
                children: [
                  for (var i = 0; i < quickAccessUtilities.length; i++) ...[
                    Expanded(
                      child: _QuickAccessTile(
                        title: quickAccessUtilities[i].title,
                        icon: quickAccessUtilities[i].icon,
                        accent: quickAccessUtilities[i].accentColor,
                        onTap: () => openUtilityScreen(
                          context,
                          utility: quickAccessUtilities[i],
                          journeyController: _controller,
                        ),
                      ),
                    ),
                    if (i < quickAccessUtilities.length - 1)
                      const SizedBox(width: 10),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

enum _AccountMenuAction { sync, signOut }

class _AccountMenuButton extends StatelessWidget {
  const _AccountMenuButton({
    required this.email,
    required this.onSyncNow,
    required this.onSignOut,
  });

  final String email;
  final VoidCallback onSyncNow;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Account',
      child: PopupMenuButton<_AccountMenuAction>(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onSelected: (action) {
          switch (action) {
            case _AccountMenuAction.sync:
              onSyncNow();
            case _AccountMenuAction.signOut:
              onSignOut();
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem<_AccountMenuAction>(
            enabled: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Signed in as',
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: context.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem<_AccountMenuAction>(
            value: _AccountMenuAction.sync,
            child: Row(
              children: [
                Icon(Icons.cloud_sync_rounded, size: 19, color: context.accentColor),
                const SizedBox(width: 10),
                const Text('Sync Cloud Data'),
              ],
            ),
          ),
          const PopupMenuItem<_AccountMenuAction>(
            value: _AccountMenuAction.signOut,
            child: Row(
              children: [
                Icon(Icons.logout_rounded, size: 19, color: AppColors.error),
                SizedBox(width: 10),
                Text(
                  'Sign Out',
                  style: TextStyle(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
        child: _HeaderPillBox(icon: Icons.person_outline_rounded),
      ),
    );
  }
}

class _ThemeMenuButton extends StatelessWidget {
  const _ThemeMenuButton({
    required this.currentMode,
    required this.onSelected,
  });

  final ThemeMode currentMode;
  final ValueChanged<ThemeMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final icon = switch (currentMode) {
      ThemeMode.dark => Icons.dark_mode_rounded,
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.system => Icons.brightness_auto_rounded,
    };

    return Tooltip(
      message: 'App Theme',
      child: PopupMenuButton<ThemeMode>(
        initialValue: currentMode,
        onSelected: onSelected,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        itemBuilder: (_) => [
          for (final mode in [ThemeMode.light, ThemeMode.dark, ThemeMode.system])
            PopupMenuItem<ThemeMode>(
              value: mode,
              child: Row(
                children: [
                  Icon(
                    mode == ThemeMode.light
                        ? Icons.light_mode_rounded
                        : mode == ThemeMode.dark
                        ? Icons.dark_mode_rounded
                        : Icons.brightness_auto_rounded,
                    size: 19,
                    color: mode == currentMode
                        ? context.accentColor
                        : context.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      switch (mode) {
                        ThemeMode.light => 'Light Theme',
                        ThemeMode.dark => 'Dark Theme',
                        ThemeMode.system => 'System Default',
                      },
                      style: TextStyle(
                        fontWeight: mode == currentMode
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (mode == currentMode)
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: context.accentColor,
                    ),
                ],
              ),
            ),
        ],
        child: _HeaderPillBox(icon: icon),
      ),
    );
  }
}

class _HeaderPillBox extends StatelessWidget {
  const _HeaderPillBox({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.nightSurface.withValues(alpha: 0.9)
            : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.nightBorder : AppColors.lavenderBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.25)
                : AppColors.skyVioletDeep.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: context.accentColor, size: 20),
    );
  }
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({
    required this.title,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: title,
      child: PremiumSurface(
        radius: 18,
        borderColor: context.subtleBorder,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: accent, size: 22),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title.split(' ').last,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: context.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
