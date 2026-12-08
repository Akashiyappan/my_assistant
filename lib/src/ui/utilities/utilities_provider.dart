import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../platform/firebase_state_store.dart';
import '../../platform/reminder_notifications.dart';

class ExpenseGroup {
  const ExpenseGroup({
    required this.id,
    required this.name,
    required this.memberCount,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int memberCount;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'memberCount': memberCount,
    'createdAt': createdAt.toIso8601String(),
  };

  static ExpenseGroup fromJson(Map<String, dynamic> json) => ExpenseGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    memberCount: ((json['memberCount'] as num?)?.toInt() ?? 1).clamp(1, 99),
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

class ExpenseEntry {
  const ExpenseEntry({
    required this.id,
    required this.groupId,
    required this.title,
    required this.amount,
    required this.createdAt,
    this.paidBy = '',
  });

  final String id;
  final String groupId;
  final String title;
  final double amount;
  final String paidBy;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'groupId': groupId,
    'title': title,
    'amount': amount,
    'paidBy': paidBy,
    'createdAt': createdAt.toIso8601String(),
  };

  static ExpenseEntry fromJson(Map<String, dynamic> json) => ExpenseEntry(
    id: json['id'] as String,
    groupId: json['groupId'] as String? ?? 'default_personal',
    title: json['title'] as String,
    amount: (json['amount'] as num).toDouble(),
    paidBy: json['paidBy'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

class VoiceNoteEntry {
  const VoiceNoteEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
  };

  static VoiceNoteEntry fromJson(Map<String, dynamic> json) => VoiceNoteEntry(
    id: json['id'] as String,
    title: json['title'] as String? ?? 'Voice Note',
    content: json['content'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

class QuickNoteEntry {
  const QuickNoteEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
  });

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPinned;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isPinned': isPinned,
  };

  static QuickNoteEntry fromJson(Map<String, dynamic> json) {
    final created =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now();
    return QuickNoteEntry(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      createdAt: created,
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? created,
      isPinned: json['isPinned'] as bool? ?? false,
    );
  }
}

class ReminderEntry {
  const ReminderEntry({
    required this.id,
    required this.title,
    required this.scheduledAt,
    required this.createdAt,
  });

  final String id;
  final String title;
  final DateTime scheduledAt;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'scheduledAt': scheduledAt.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
  };

  static ReminderEntry fromJson(Map<String, dynamic> json) => ReminderEntry(
    id: json['id'] as String,
    title: json['title'] as String? ?? 'Reminder',
    scheduledAt:
        DateTime.tryParse(json['scheduledAt'] as String? ?? '') ??
        DateTime.now(),
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

class ActivityEvent {
  const ActivityEvent({
    required this.id,
    required this.utilityTitle,
    required this.summary,
    required this.timestamp,
  });

  final String id;
  final String utilityTitle;
  final String summary;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
    'id': id,
    'utilityTitle': utilityTitle,
    'summary': summary,
    'timestamp': timestamp.toIso8601String(),
  };

  static ActivityEvent fromJson(Map<String, dynamic> json) => ActivityEvent(
    id: json['id'] as String,
    utilityTitle: json['utilityTitle'] as String,
    summary: json['summary'] as String,
    timestamp:
        DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
  );
}

class UtilitiesState {
  const UtilitiesState({
    this.expenseGroups = const [],
    this.expenses = const [],
    this.voiceNotes = const [],
    this.quickNotes = const [],
    this.reminders = const [],
    this.activities = const [],
  });

  final List<ExpenseGroup> expenseGroups;
  final List<ExpenseEntry> expenses;
  final List<VoiceNoteEntry> voiceNotes;
  final List<QuickNoteEntry> quickNotes;
  final List<ReminderEntry> reminders;
  final List<ActivityEvent> activities;

  double totalForGroup(String groupId) => expenses
      .where((e) => e.groupId == groupId)
      .fold<double>(0, (sum, item) => sum + item.amount);

  double get grandTotalExpenses =>
      expenses.fold<double>(0, (sum, item) => sum + item.amount);

  UtilitiesState copyWith({
    List<ExpenseGroup>? expenseGroups,
    List<ExpenseEntry>? expenses,
    List<VoiceNoteEntry>? voiceNotes,
    List<QuickNoteEntry>? quickNotes,
    List<ReminderEntry>? reminders,
    List<ActivityEvent>? activities,
  }) {
    return UtilitiesState(
      expenseGroups: expenseGroups ?? this.expenseGroups,
      expenses: expenses ?? this.expenses,
      voiceNotes: voiceNotes ?? this.voiceNotes,
      quickNotes: quickNotes ?? this.quickNotes,
      reminders: reminders ?? this.reminders,
      activities: activities ?? this.activities,
    );
  }
}

final utilitiesProvider = NotifierProvider<UtilitiesNotifier, UtilitiesState>(
  UtilitiesNotifier.new,
);

class UtilitiesNotifier extends Notifier<UtilitiesState> {
  static const String _storageKey = 'my_assistant.core_utilities.v2';

  static final ExpenseGroup _defaultPersonalGroup = ExpenseGroup(
    id: 'default_personal',
    name: 'Personal',
    memberCount: 1,
    createdAt: DateTime(2026, 1, 1),
  );

  @override
  UtilitiesState build() {
    Future.microtask(_load);
    return UtilitiesState(expenseGroups: [_defaultPersonalGroup]);
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      final local = raw == null || raw.isEmpty
          ? null
          : _stateFromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (local != null) state = local;
      final cloud = await FirebaseStateStore.instance.read();
      if (!cloud.available) {
        await _restoreReminderNotifications(state.reminders);
        return;
      }
      final loaded = cloud.data == null
          ? (local ?? state)
          : _stateFromJson(cloud.data!);
      state = loaded;
      final payload = _stateToJson(loaded);
      await prefs.setString(_storageKey, jsonEncode(payload));
      if (cloud.data == null) await FirebaseStateStore.instance.write(payload);
      await _restoreReminderNotifications(loaded.reminders);
    } catch (error) {
      debugPrint('Could not load saved utility data: $error');
    }
  }

  UtilitiesState _stateFromJson(Map<String, dynamic> map) {
    final groups = ((map['expenseGroups'] as List<dynamic>?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ExpenseGroup.fromJson)
        .toList();
    return UtilitiesState(
      expenseGroups: groups.isEmpty ? [_defaultPersonalGroup] : groups,
      expenses: ((map['expenses'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ExpenseEntry.fromJson)
          .toList(),
      voiceNotes: ((map['voiceNotes'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(VoiceNoteEntry.fromJson)
          .toList(),
      quickNotes: ((map['quickNotes'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(QuickNoteEntry.fromJson)
          .toList(),
      reminders: ((map['reminders'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ReminderEntry.fromJson)
          .toList(),
      activities: ((map['activities'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ActivityEvent.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> _stateToJson(UtilitiesState value) => {
    'expenseGroups': value.expenseGroups.map((g) => g.toJson()).toList(),
    'expenses': value.expenses.map((e) => e.toJson()).toList(),
    'voiceNotes': value.voiceNotes.map((v) => v.toJson()).toList(),
    'quickNotes': value.quickNotes.map((n) => n.toJson()).toList(),
    'reminders': value.reminders.map((r) => r.toJson()).toList(),
    'activities': value.activities.take(30).map((a) => a.toJson()).toList(),
  };

  Future<void> _restoreReminderNotifications(
    Iterable<ReminderEntry> reminders,
  ) => ReminderNotifications.instance.rescheduleAll(
    reminders.map(
      (reminder) => (
        id: reminder.id,
        title: reminder.title,
        scheduledAt: reminder.scheduledAt,
      ),
    ),
  );

  Future<bool> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _stateToJson(state);
      await prefs.setString(_storageKey, jsonEncode(data));
      return await FirebaseStateStore.instance.write(data);
    } catch (error) {
      debugPrint('Could not save utility data: $error');
      return false;
    }
  }

  List<ActivityEvent> _withActivity(String utility, String summary) {
    final event = ActivityEvent(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      utilityTitle: utility,
      summary: summary,
      timestamp: DateTime.now(),
    );
    return [event, ...state.activities].take(30).toList();
  }

  void logActivity(String utility, String summary) {
    state = state.copyWith(activities: _withActivity(utility, summary));
    _save();
  }

  ExpenseGroup addExpenseGroup(String name, {int memberCount = 1}) {
    final group = ExpenseGroup(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      memberCount: memberCount.clamp(1, 99),
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      expenseGroups: [...state.expenseGroups, group],
      activities: _withActivity(
        'Expense Calculator',
        'Created group "${group.name}" (${group.memberCount} member(s))',
      ),
    );
    _save();
    return group;
  }

  void deleteExpenseGroup(String groupId) {
    if (state.expenseGroups.length <= 1) return;
    final removed = state.expenseGroups
        .where((g) => g.id == groupId)
        .firstOrNull;
    state = state.copyWith(
      expenseGroups: state.expenseGroups.where((g) => g.id != groupId).toList(),
      expenses: state.expenses.where((e) => e.groupId != groupId).toList(),
      activities: removed == null
          ? state.activities
          : _withActivity(
              'Expense Calculator',
              'Deleted group "${removed.name}"',
            ),
    );
    _save();
  }

  Future<bool> addExpense({
    required String groupId,
    required String title,
    required double amount,
    String paidBy = '',
  }) {
    final entry = ExpenseEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      groupId: groupId,
      title: title.trim(),
      amount: amount,
      paidBy: paidBy.trim(),
      createdAt: DateTime.now(),
    );
    final groupName =
        state.expenseGroups.where((g) => g.id == groupId).firstOrNull?.name ??
        'Group';
    state = state.copyWith(
      expenses: [entry, ...state.expenses],
      activities: _withActivity(
        'Expense Calculator',
        '[$groupName] ${entry.title}: ${entry.amount.toStringAsFixed(2)}',
      ),
    );
    return _save();
  }

  void deleteExpense(String id) {
    state = state.copyWith(
      expenses: state.expenses.where((e) => e.id != id).toList(),
    );
    _save();
  }

  void addVoiceNote(String title, String content) {
    final cleanedContent = content.trim();
    if (cleanedContent.isEmpty) return;
    final note = VoiceNoteEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title.trim().isEmpty ? 'Voice Memo' : title.trim(),
      content: cleanedContent,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(
      voiceNotes: [note, ...state.voiceNotes],
      activities: _withActivity('Voice Notes', 'Saved "${note.title}"'),
    );
    _save();
  }

  QuickNoteEntry addQuickNote({
    required String title,
    required String content,
  }) {
    final now = DateTime.now();
    final note = QuickNoteEntry(
      id: now.microsecondsSinceEpoch.toString(),
      title: title.trim().isEmpty ? 'Quick note' : title.trim(),
      content: content.trim(),
      createdAt: now,
      updatedAt: now,
    );
    state = state.copyWith(
      quickNotes: [note, ...state.quickNotes],
      activities: _withActivity('Quick Notes', 'Saved "${note.title}"'),
    );
    _save();
    return note;
  }

  void updateQuickNote(
    String id, {
    required String title,
    required String content,
  }) {
    final now = DateTime.now();
    state = state.copyWith(
      quickNotes: state.quickNotes
          .map(
            (note) => note.id == id
                ? QuickNoteEntry(
                    id: note.id,
                    title: title.trim().isEmpty ? 'Quick note' : title.trim(),
                    content: content.trim(),
                    createdAt: note.createdAt,
                    updatedAt: now,
                    isPinned: note.isPinned,
                  )
                : note,
          )
          .toList(),
    );
    _save();
  }

  void toggleQuickNotePin(String id) {
    state = state.copyWith(
      quickNotes: state.quickNotes
          .map(
            (note) => note.id == id
                ? QuickNoteEntry(
                    id: note.id,
                    title: note.title,
                    content: note.content,
                    createdAt: note.createdAt,
                    updatedAt: DateTime.now(),
                    isPinned: !note.isPinned,
                  )
                : note,
          )
          .toList(),
    );
    _save();
  }

  void deleteQuickNote(String id) {
    state = state.copyWith(
      quickNotes: state.quickNotes.where((note) => note.id != id).toList(),
    );
    _save();
  }

  ReminderEntry addReminder(String title, DateTime scheduledAt) {
    final now = DateTime.now();
    final reminder = ReminderEntry(
      id: now.microsecondsSinceEpoch.toString(),
      title: title.trim(),
      scheduledAt: scheduledAt,
      createdAt: now,
    );
    final reminders = [...state.reminders, reminder]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    state = state.copyWith(
      reminders: reminders,
      activities: _withActivity(
        'Smart Reminders',
        'Scheduled "${reminder.title}"',
      ),
    );
    _save();
    return reminder;
  }

  void deleteReminder(String id) {
    unawaited(ReminderNotifications.instance.cancel(id));
    state = state.copyWith(
      reminders: state.reminders
          .where((reminder) => reminder.id != id)
          .toList(),
    );
    _save();
  }

  void deleteVoiceNote(String id) {
    state = state.copyWith(
      voiceNotes: state.voiceNotes.where((v) => v.id != id).toList(),
    );
    _save();
  }

  void clearActivities() {
    state = state.copyWith(activities: const []);
    _save();
  }
}
