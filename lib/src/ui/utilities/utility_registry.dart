import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

enum UtilityCategory {
  travel('Travel'),
  media('Media & Audio'),
  productivity('Productivity & Finance');

  const UtilityCategory(this.label);
  final String label;
}

/// Stable identifiers for the utilities in Sky Assistant.
abstract final class UtilityIds {
  static const String destinationAlarm = 'destination_alarm';
  static const String videoToAudio = 'video_to_audio';
  static const String expenseGroups = 'expense_groups';
  static const String documentReader = 'document_reader';
  static const String documentScanner = 'document_scanner';
  static const String smartReminders = 'smart_reminders';
  static const String quickNotes = 'quick_notes';
  static const String speedometer = 'speedometer';
}

class UtilityDescriptor {
  const UtilityDescriptor({
    required this.id,
    required this.title,
    required this.shortSubtitle,
    required this.description,
    required this.category,
    required this.icon,
    required this.gradientColors,
    required this.accentColor,
    this.isFeaturedHero = false,
    this.useTerracotta = false,
    this.keywords = const [],
  });

  final String id;
  final String title;
  final String shortSubtitle;
  final String description;
  final UtilityCategory category;
  final IconData icon;
  final List<Color> gradientColors;
  final Color accentColor;
  final bool isFeaturedHero;
  final bool useTerracotta;
  final List<String> keywords;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) ||
        shortSubtitle.toLowerCase().contains(q) ||
        description.toLowerCase().contains(q) ||
        category.label.toLowerCase().contains(q) ||
        keywords.any((k) => k.toLowerCase().contains(q));
  }
}

/// Central catalog containing the active utilities.
abstract final class UtilityCatalog {
  static const List<UtilityDescriptor> all = [
    UtilityDescriptor(
      id: UtilityIds.destinationAlarm,
      title: 'Destination Alarm',
      shortSubtitle: 'Get notified near your place',
      description: 'Adaptive GPS wake-up alarm near your destination.',
      category: UtilityCategory.travel,
      icon: Icons.notifications_active_rounded,
      gradientColors: AppColors.alarmGradient,
      accentColor: AppColors.skyViolet,
      isFeaturedHero: true,
      keywords: ['gps', 'travel', 'journey', 'wake', 'alarm', 'map'],
    ),
    UtilityDescriptor(
      id: UtilityIds.videoToAudio,
      title: 'Video to Audio',
      shortSubtitle: 'Convert & listen',
      description: 'Extract MP3, AAC, M4A, WAV or OGG audio from videos.',
      category: UtilityCategory.media,
      icon: Icons.smart_display_rounded,
      gradientColors: AppColors.mediaGradient,
      accentColor: AppColors.skyBlue,
      isFeaturedHero: true,
      keywords: ['video', 'audio', 'extract', 'mp3', 'aac', 'converter'],
    ),
    UtilityDescriptor(
      id: UtilityIds.expenseGroups,
      title: 'Expense Tracker',
      shortSubtitle: 'Track your spending',
      description: 'Track expenses in groups with automatic split totals.',
      category: UtilityCategory.productivity,
      icon: Icons.account_balance_wallet_rounded,
      gradientColors: AppColors.expenseGradient,
      accentColor: AppColors.mintTeal,
      isFeaturedHero: true,
      keywords: [
        'expense',
        'tracker',
        'calculator',
        'groups',
        'budget',
        'split',
        'money',
      ],
    ),
    UtilityDescriptor(
      id: UtilityIds.documentReader,
      title: 'Doc Reader',
      shortSubtitle: 'Read your documents',
      description: 'Open PDF, Word, and PowerPoint files.',
      category: UtilityCategory.productivity,
      icon: Icons.description_rounded,
      gradientColors: AppColors.docsGradient,
      accentColor: AppColors.peachAmber,
      isFeaturedHero: true,
      useTerracotta: true,
      keywords: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'reader', 'documents'],
    ),
    UtilityDescriptor(
      id: UtilityIds.speedometer,
      title: 'GPS Speedometer',
      shortSubtitle: 'Live travel speed',
      description: 'See your live speed from GPS in km/h or mph.',
      category: UtilityCategory.travel,
      icon: Icons.speed_rounded,
      gradientColors: AppColors.speedGradient,
      accentColor: AppColors.cyanSky,
      keywords: ['gps', 'speed', 'speedometer', 'kmh', 'mph', 'driving'],
    ),
    UtilityDescriptor(
      id: UtilityIds.smartReminders,
      title: 'Smart Reminders',
      shortSubtitle: 'Never miss a task',
      description: 'Schedule a notification for a date and time.',
      category: UtilityCategory.productivity,
      icon: Icons.alarm_rounded,
      gradientColors: AppColors.remindersGradient,
      accentColor: AppColors.skyVioletLight,
      keywords: ['calendar', 'reminder', 'alarm', 'schedule', 'date', 'time'],
    ),
    UtilityDescriptor(
      id: UtilityIds.quickNotes,
      title: 'Quick Notes',
      shortSubtitle: 'Capture your thoughts',
      description: 'Write, pin, edit and find your saved thoughts.',
      category: UtilityCategory.productivity,
      icon: Icons.sticky_note_2_rounded,
      gradientColors: AppColors.notesGradient,
      accentColor: AppColors.roseCoral,
      keywords: ['quick', 'notes', 'memo', 'text', 'checklist'],
    ),
    UtilityDescriptor(
      id: UtilityIds.documentScanner,
      title: 'Doc Scanner',
      shortSubtitle: 'Scan & export PDF',
      description:
          'Offline camera scanner with auto edge detection, filters, and PDF export.',
      category: UtilityCategory.productivity,
      icon: Icons.document_scanner_rounded,
      gradientColors: AppColors.alarmGradient,
      accentColor: AppColors.skyViolet,
      keywords: ['scan', 'scanner', 'camera', 'pdf', 'crop', 'document'],
    ),
  ];

  static List<UtilityDescriptor> get featured =>
      all.where((u) => u.isFeaturedHero).toList();

  static List<UtilityDescriptor> get quickAccess =>
      all.where((u) => !u.isFeaturedHero).toList();

  static List<UtilityDescriptor> byCategory(UtilityCategory category) =>
      all.where((u) => u.category == category).toList();
}
