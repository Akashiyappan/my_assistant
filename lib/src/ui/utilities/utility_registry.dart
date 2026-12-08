import 'package:flutter/material.dart';

enum UtilityCategory {
  travel('Travel'),
  media('Media & Audio'),
  productivity('Productivity & Finance');

  const UtilityCategory(this.label);
  final String label;
}

/// Stable identifiers for the utilities in My Assistant.
abstract final class UtilityIds {
  static const String destinationAlarm = 'destination_alarm';
  static const String videoToAudio = 'video_to_audio';
  static const String calculator = 'calculator';
  static const String voiceNotes = 'voice_notes';
  static const String expenseGroups = 'expense_groups';
  static const String documentReader = 'document_reader';
  static const String smartReminders = 'smart_reminders';
  static const String quickNotes = 'quick_notes';
  static const String speedometer = 'speedometer';
}

class UtilityDescriptor {
  const UtilityDescriptor({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    this.useTerracotta = false,
    this.keywords = const [],
  });

  final String id;
  final String title;
  final String description;
  final UtilityCategory category;
  final IconData icon;
  final bool useTerracotta;
  final List<String> keywords;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) ||
        description.toLowerCase().contains(q) ||
        category.label.toLowerCase().contains(q) ||
        keywords.any((k) => k.toLowerCase().contains(q));
  }
}

/// Central catalog containing the 5 active utilities.
abstract final class UtilityCatalog {
  static const List<UtilityDescriptor> all = [
    UtilityDescriptor(
      id: UtilityIds.destinationAlarm,
      title: 'Destination Alarm',
      description: 'Adaptive GPS wake-up alarm near your destination.',
      category: UtilityCategory.travel,
      icon: Icons.alarm_on_rounded,
      keywords: ['gps', 'travel', 'journey', 'wake', 'alarm'],
    ),
    UtilityDescriptor(
      id: UtilityIds.speedometer,
      title: 'GPS Speedometer',
      description: 'See your live speed from GPS in km/h or mph.',
      category: UtilityCategory.travel,
      icon: Icons.speed_rounded,
      keywords: ['gps', 'speed', 'speedometer', 'kmh', 'mph', 'driving'],
    ),
    UtilityDescriptor(
      id: UtilityIds.videoToAudio,
      title: 'Video to Audio Extractor',
      description: 'Extract MP3, AAC, M4A, WAV or OGG audio from videos.',
      category: UtilityCategory.media,
      icon: Icons.audiotrack_rounded,
      useTerracotta: true,
      keywords: ['video', 'audio', 'extract', 'mp3', 'aac', 'converter'],
    ),
    UtilityDescriptor(
      id: UtilityIds.calculator,
      title: 'Calculator',
      description: 'Clean everyday arithmetic calculator.',
      category: UtilityCategory.productivity,
      icon: Icons.calculate_outlined,
      keywords: ['math', 'calc', 'numbers', 'arithmetic'],
    ),
    UtilityDescriptor(
      id: UtilityIds.voiceNotes,
      title: 'Voice Notes',
      description: 'Capture quick voice memos and spoken notes.',
      category: UtilityCategory.productivity,
      icon: Icons.mic_none_rounded,
      useTerracotta: true,
      keywords: ['voice', 'notes', 'memo', 'audio'],
    ),
    UtilityDescriptor(
      id: UtilityIds.quickNotes,
      title: 'Quick Notes',
      description: 'Write, pin, edit and find your saved thoughts.',
      category: UtilityCategory.productivity,
      icon: Icons.sticky_note_2_outlined,
      keywords: ['quick', 'notes', 'memo', 'text', 'checklist'],
    ),
    UtilityDescriptor(
      id: UtilityIds.smartReminders,
      title: 'Smart Reminders',
      description: 'Schedule a notification for a date and time.',
      category: UtilityCategory.productivity,
      icon: Icons.event_available_outlined,
      keywords: ['calendar', 'reminder', 'alarm', 'schedule', 'date', 'time'],
    ),
    UtilityDescriptor(
      id: UtilityIds.expenseGroups,
      title: 'Expense Calculator',
      description: 'Track expenses in groups with automatic split totals.',
      category: UtilityCategory.productivity,
      icon: Icons.account_balance_wallet_outlined,
      keywords: ['expense', 'groups', 'budget', 'split', 'money'],
    ),
    UtilityDescriptor(
      id: UtilityIds.documentReader,
      title: 'Document Reader',
      description: 'Open PDF, Word, and PowerPoint files.',
      category: UtilityCategory.productivity,
      icon: Icons.description_outlined,
      useTerracotta: true,
      keywords: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'reader', 'documents'],
    ),
  ];

  static List<UtilityDescriptor> byCategory(UtilityCategory category) =>
      all.where((u) => u.category == category).toList();
}
