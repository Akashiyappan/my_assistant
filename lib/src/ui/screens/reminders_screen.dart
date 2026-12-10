import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/reminder_notifications.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  final _titleController = TextEditingController();
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  bool _saving = false;
  String _repeat = 'never';
  String _priority = 'normal';
  int _vibrationSeconds = 5;
  bool _durationCustomized = false;

  @override
  void initState() {
    super.initState();
    final initial = DateTime.now().add(const Duration(minutes: 15));
    _selectedDate = DateUtils.dateOnly(initial);
    _selectedTime = TimeOfDay.fromDateTime(initial);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  DateTime get _scheduledAt => DateTime(
    _selectedDate.year,
    _selectedDate.month,
    _selectedDate.day,
    _selectedTime.hour,
    _selectedTime.minute,
  );

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) setState(() => _selectedTime = picked);
  }

  Future<void> _addReminder() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a title for this reminder.')),
      );
      return;
    }
    if (!_scheduledAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a future date and time.')),
      );
      return;
    }

    setState(() => _saving = true);
    final reminder = ref
        .read(utilitiesProvider.notifier)
        .addReminder(
          title,
          _scheduledAt,
          repeat: _repeat,
          vibrationSeconds: _vibrationSeconds,
          priority: _priority,
        );
    var scheduled = false;
    try {
      scheduled = await ReminderNotifications.instance.schedule(
        id: reminder.id,
        title: reminder.title,
        scheduledAt: reminder.scheduledAt,
        vibrationSeconds: reminder.vibrationSeconds,
        priority: reminder.priority,
      );
    } catch (_) {
      scheduled = false;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _titleController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          scheduled
              ? 'Reminder set for ${_formatDateTime(reminder.scheduledAt)}.'
              : 'Reminder saved, but notifications are unavailable. Check notification permission.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reminders = ref.watch(utilitiesProvider).reminders;
    final notifier = ref.read(utilitiesProvider.notifier);
    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const AppHeader(
            title: 'Smart Reminders',
            subtitle: 'Schedule timely alerts with custom vibration.',
            leadingIcon: Icons.alarm_rounded,
            leadingColor: AppColors.skyVioletLight,
            showBackButton: true,
          ),
          PremiumSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'What should we remind you about?',
                    prefixIcon: Icon(Icons.notifications_active_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                CalendarDatePicker(
                  initialDate: _selectedDate,
                  firstDate: DateUtils.dateOnly(DateTime.now()),
                  lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                  onDateChanged: (date) => setState(() {
                    _selectedDate = DateUtils.dateOnly(date);
                  }),
                ),
                OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text('Time · ${_selectedTime.format(context)}'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _repeat,
                  decoration: const InputDecoration(labelText: 'Repeat'),
                  items: const [
                    DropdownMenuItem(
                      value: 'never',
                      child: Text('Does not repeat'),
                    ),
                    DropdownMenuItem(value: 'daily', child: Text('Daily')),
                    DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                    DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                  ],
                  onChanged: (value) =>
                      setState(() => _repeat = value ?? 'never'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _priority,
                  decoration: const InputDecoration(
                    labelText: 'Reminder priority',
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'normal', child: Text('Normal')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                  ],
                  onChanged: (value) => setState(() {
                    _priority = value ?? 'normal';
                    if (!_durationCustomized) {
                      _vibrationSeconds = switch (_priority) {
                        'low' => 2,
                        'high' => 10,
                        _ => 5,
                      };
                    }
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.vibration_rounded,
                      color: context.accentColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Vibration duration')),
                    Text(
                      _vibrationSeconds == 0
                          ? 'Off'
                          : '$_vibrationSeconds sec',
                      style: TextStyle(
                        color: context.accentColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _vibrationSeconds.toDouble(),
                  min: 0,
                  max: 15,
                  divisions: 15,
                  label: _vibrationSeconds == 0
                      ? 'Off'
                      : '$_vibrationSeconds seconds',
                  onChanged: (value) => setState(() {
                    _vibrationSeconds = value.round();
                    _durationCustomized = true;
                  }),
                ),
                Text(
                  'Priority presets vibration to 2, 5, or 10 seconds. You can adjust it from 0–15 seconds. iPhone vibration timing follows iOS settings.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: _saving ? 'Setting reminder…' : 'Set Reminder',
                  icon: Icons.alarm_add_rounded,
                  isLoading: _saving,
                  onPressed: _saving ? null : _addReminder,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: 'Your reminders (${reminders.length})'),
          if (reminders.isEmpty)
            const StatusCard(
              title: 'No reminders yet',
              statusText: 'Choose a date and time above to schedule one.',
              icon: Icons.event_available_outlined,
              accentOverride: AppColors.skyVioletLight,
            )
          else
            ...reminders.map(
              (reminder) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PremiumSurface(
                  child: ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: context.accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.notifications_active_outlined,
                        color: context.accentColor,
                      ),
                    ),
                    title: Text(
                      reminder.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        decoration: reminder.completed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text(
                      '${_formatDateTime(reminder.scheduledAt)} · ${reminder.repeat} · ${reminder.priority} priority · ${reminder.vibrationSeconds == 0 ? 'vibration off' : '${reminder.vibrationSeconds}s vibration'}',
                    ),
                    trailing: Wrap(
                      children: [
                        IconButton(
                          tooltip: reminder.completed
                              ? 'Mark incomplete'
                              : 'Complete',
                          onPressed: () =>
                              notifier.toggleReminderCompleted(reminder.id),
                          icon: Icon(
                            reminder.completed
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: reminder.completed
                                ? AppColors.mintTeal
                                : context.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete reminder',
                          onPressed: () async {
                            final ok = await CustomDialog.showConfirmation(
                              context,
                              title: 'Delete "${reminder.title}"?',
                              message:
                                  'This scheduled reminder will be cancelled and removed.',
                              confirmLabel: 'Delete',
                              isDestructive: true,
                            );
                            if (ok == true) {
                              notifier.deleteReminder(reminder.id);
                            }
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: context.textSecondary,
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

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '${local.month}/${local.day}/${local.year} · $hour:$minute $period';
}
