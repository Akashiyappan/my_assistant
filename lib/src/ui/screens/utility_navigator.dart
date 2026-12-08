import 'package:flutter/material.dart';

import '../../../features/smart_media_manager/presentation/smart_media_manager_screen.dart';
import '../../platform/journey_controller.dart';
import '../travel_alarm_screen.dart';
import '../utilities/utility_registry.dart';
import 'calculator_screen.dart';
import 'expense_groups_screen.dart';
import 'quick_notes_screen.dart';
import 'reminders_screen.dart';
import 'speedometer_screen.dart';
import 'voice_notes_screen.dart';
import 'document_reader_screen.dart';

/// Shared navigation router for opening any of the 5 utilities.
void openUtilityScreen(
  BuildContext context, {
  required UtilityDescriptor utility,
  required JourneyController journeyController,
}) {
  final Widget destination = switch (utility.id) {
    UtilityIds.destinationAlarm => TravelAlarmScreen(
      controller: journeyController,
    ),
    UtilityIds.videoToAudio => const SmartMediaManagerScreen(),
    UtilityIds.calculator => const CalculatorScreen(),
    UtilityIds.voiceNotes => const VoiceNotesScreen(),
    UtilityIds.expenseGroups => const ExpenseGroupsScreen(),
    UtilityIds.documentReader => const DocumentReaderScreen(),
    UtilityIds.smartReminders => const RemindersScreen(),
    UtilityIds.quickNotes => const QuickNotesScreen(),
    UtilityIds.speedometer => const SpeedometerScreen(),
    _ => const CalculatorScreen(),
  };

  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => destination));
}
