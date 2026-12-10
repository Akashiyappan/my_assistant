import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../platform/firebase_state_store.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

enum _ExpenseDateFilter { all, day, week, month, year, range }

/// Expense Tracker with root-level date filtering (All, Day, Week, Month, Year,
/// Date Range), group-first expense list, date tags, and per-person split.
class ExpenseGroupsScreen extends ConsumerStatefulWidget {
  const ExpenseGroupsScreen({super.key});

  @override
  ConsumerState<ExpenseGroupsScreen> createState() =>
      _ExpenseGroupsScreenState();
}

class _ExpenseGroupsScreenState extends ConsumerState<ExpenseGroupsScreen> {
  static const List<String> _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _monthFull = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _paidByCtrl = TextEditingController();
  final _participantsCtrl = TextEditingController();
  final _addSectionKey = GlobalKey();

  String? _selectedGroupId;
  _ExpenseDateFilter _dateFilter = _ExpenseDateFilter.all;
  DateTime _selectedDay = DateUtils.dateOnly(DateTime.now());
  DateTime _selectedWeekAnchor = DateUtils.dateOnly(DateTime.now());
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  DateTimeRange? _selectedRange;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _paidByCtrl.dispose();
    _participantsCtrl.dispose();
    super.dispose();
  }

  DateTimeRange _weekRangeFor(DateTime anchor) {
    final day = DateUtils.dateOnly(anchor);
    final start = day.subtract(Duration(days: day.weekday - 1));
    final end = start.add(const Duration(days: 6));
    return DateTimeRange(start: start, end: end);
  }

  Future<void> _showCreateGroupDialog() async {
    final created = await showDialog<ExpenseGroup>(
      context: context,
      builder: (_) => _NewGroupDialog(
        onCreate: (name, members) => ref
            .read(utilitiesProvider.notifier)
            .addExpenseGroup(name, memberCount: members),
      ),
    );

    if (created != null && mounted) {
      setState(() => _selectedGroupId = created.id);
    }
  }

  Future<void> _addExpense(String groupId) async {
    final title = _titleCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (title.isEmpty || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid item title and amount.')),
      );
      return;
    }
    final group = ref
        .read(utilitiesProvider)
        .expenseGroups
        .where((item) => item.id == groupId)
        .firstOrNull;
    if ((group?.memberCount ?? 1) > 1 && _paidByCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter who paid so the group settlement can be calculated.',
          ),
        ),
      );
      return;
    }

    final backedUp = await ref
        .read(utilitiesProvider.notifier)
        .addExpense(
          groupId: groupId,
          title: title,
          amount: amount,
          paidBy: _paidByCtrl.text,
          participants: _participantsCtrl.text.split(','),
        );
    _titleCtrl.clear();
    _amountCtrl.clear();
    _paidByCtrl.clear();
    _participantsCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            backedUp
                ? 'Expense saved and backed up to Firebase.'
                : 'Expense saved on this device. Firebase backup failed: '
                      '${FirebaseStateStore.instance.lastWriteError ?? 'Unknown error'}',
          ),
        ),
      );
    }
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDay = DateUtils.dateOnly(picked);
        _dateFilter = _ExpenseDateFilter.day;
      });
    }
  }

  Future<void> _pickWeek() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedWeekAnchor,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Pick any day in the week',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedWeekAnchor = DateUtils.dateOnly(picked);
        _dateFilter = _ExpenseDateFilter.week;
      });
    }
  }

  Future<void> _pickMonth() async {
    var tempYear = _selectedYear;
    var tempMonth = _selectedMonth;

    final result = await showDialog<(int, int)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Filter by Month'),
          content: SizedBox(
            width: 310,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Previous year',
                      onPressed: () => setDialogState(() => tempYear--),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Text(
                      '$tempYear',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    IconButton(
                      tooltip: 'Next year',
                      onPressed: () => setDialogState(() => tempYear++),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(12, (idx) {
                    final month = idx + 1;
                    final selected = month == tempMonth;
                    return ChoiceChip(
                      label: Text(_monthShort[idx]),
                      selected: selected,
                      onSelected: (_) =>
                          setDialogState(() => tempMonth = month),
                    );
                  }),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, (tempYear, tempMonth)),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _selectedYear = result.$1;
        _selectedMonth = result.$2;
        _dateFilter = _ExpenseDateFilter.month;
      });
    }
  }

  Future<void> _pickYear(List<ExpenseEntry> allExpenses) async {
    final nowYear = DateTime.now().year;
    final years = <int>{
      nowYear - 2,
      nowYear - 1,
      nowYear,
      nowYear + 1,
      ...allExpenses.map((e) => e.createdAt.toLocal().year),
    }.toList()..sort((a, b) => b.compareTo(a));

    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Filter by Year'),
        children: years
            .map(
              (year) => ListTile(
                title: Text(
                  '$year',
                  style: TextStyle(
                    fontWeight: year == _selectedYear
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                trailing: year == _selectedYear
                    ? Icon(
                        Icons.check_circle_rounded,
                        color: dialogContext.accentColor,
                      )
                    : null,
                onTap: () => Navigator.pop(dialogContext, year),
              ),
            )
            .toList(),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedYear = picked;
        _dateFilter = _ExpenseDateFilter.year;
      });
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final initial = _selectedRange ??
        DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: now,
        );
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select start and end date',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedRange = DateTimeRange(
          start: DateUtils.dateOnly(picked.start),
          end: DateUtils.dateOnly(picked.end),
        );
        _dateFilter = _ExpenseDateFilter.range;
      });
    }
  }

  List<ExpenseEntry> _applyDateFilter(List<ExpenseEntry> expenses) {
    final week = _weekRangeFor(_selectedWeekAnchor);
    return expenses.where((entry) {
      final localDate = DateUtils.dateOnly(entry.createdAt.toLocal());
      return switch (_dateFilter) {
        _ExpenseDateFilter.all => true,
        _ExpenseDateFilter.day => localDate == _selectedDay,
        _ExpenseDateFilter.week =>
          !localDate.isBefore(week.start) && !localDate.isAfter(week.end),
        _ExpenseDateFilter.month =>
          localDate.year == _selectedYear && localDate.month == _selectedMonth,
        _ExpenseDateFilter.year => localDate.year == _selectedYear,
        _ExpenseDateFilter.range =>
          _selectedRange == null ||
              (!localDate.isBefore(DateUtils.dateOnly(_selectedRange!.start)) &&
                  !localDate.isAfter(DateUtils.dateOnly(_selectedRange!.end))),
      };
    }).toList();
  }

  String _activeFilterSummary() {
    final week = _weekRangeFor(_selectedWeekAnchor);
    return switch (_dateFilter) {
      _ExpenseDateFilter.all => 'All dates',
      _ExpenseDateFilter.day => _fmtDateTag(_selectedDay),
      _ExpenseDateFilter.week =>
        '${_fmtDateTag(week.start)} – ${_fmtDateTag(week.end)}',
      _ExpenseDateFilter.month =>
        '${_monthFull[_selectedMonth - 1]} $_selectedYear',
      _ExpenseDateFilter.year => 'Year $_selectedYear',
      _ExpenseDateFilter.range =>
        _selectedRange == null
            ? 'Custom range'
            : '${_fmtDateTag(_selectedRange!.start)} – ${_fmtDateTag(_selectedRange!.end)}',
    };
  }

  Future<void> _exportCsv(List<ExpenseEntry> expenses, String groupName) async {
    String quote(String value) => '"${value.replaceAll('"', '""')}"';
    final rows = <List<String>>[
      ['Group', 'Title', 'Amount', 'Paid by', 'Split among', 'Date'],
      ...expenses.map(
        (entry) => [
          groupName,
          entry.title,
          entry.amount.toStringAsFixed(2),
          entry.paidBy,
          entry.participants.join('; '),
          entry.createdAt.toIso8601String(),
        ],
      ),
    ];
    final csv = rows.map((row) => row.map(quote).join(',')).join('\r\n');
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]),
            name: 'expenses.csv',
            mimeType: 'text/csv',
          ),
        ],
        text: 'Expense export · $groupName',
      ),
    );
  }

  void _scrollToAddForm() {
    final ctx = _addSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(utilitiesProvider);
    final notifier = ref.read(utilitiesProvider.notifier);
    final groups = state.expenseGroups;
    final activeGroup =
        groups.where((g) => g.id == _selectedGroupId).firstOrNull ??
        groups.first;

    // Root-level date filter applied across all application expense data
    final rootFilteredExpenses = _applyDateFilter(state.expenses);
    final rootFilteredTotal = rootFilteredExpenses.fold<double>(
      0,
      (sum, item) => sum + item.amount,
    );
    final groupExpenses = rootFilteredExpenses
        .where((e) => e.groupId == activeGroup.id)
        .toList();
    final groupTotal = groupExpenses.fold<double>(
      0,
      (sum, item) => sum + item.amount,
    );
    final perPerson = groupTotal / activeGroup.memberCount;

    final balances = <String, double>{};
    for (final expense in groupExpenses) {
      final members = expense.participants.isEmpty
          ? [
              if (expense.paidBy.isNotEmpty) expense.paidBy,
              ...List<String>.generate(
                activeGroup.memberCount - (expense.paidBy.isNotEmpty ? 1 : 0),
                (i) => 'Member ${i + 1}',
              ),
            ]
          : expense.participants;
      if (members.isEmpty) continue;
      if (expense.paidBy.isNotEmpty) {
        balances[expense.paidBy] =
            (balances[expense.paidBy] ?? 0) + expense.amount;
      }
      for (final member in members) {
        balances[member] =
            (balances[member] ?? 0) - expense.amount / members.length;
      }
    }
    final debtors = balances.entries
        .where((entry) => entry.value < -.005)
        .map((entry) => MapEntry(entry.key, -entry.value))
        .toList();
    final creditors = balances.entries
        .where((entry) => entry.value > .005)
        .map((entry) => MapEntry(entry.key, entry.value))
        .toList();
    final settlements = <({String from, String to, double amount})>[];
    var debtorIndex = 0;
    var creditorIndex = 0;
    while (debtorIndex < debtors.length && creditorIndex < creditors.length) {
      final amount = debtors[debtorIndex].value < creditors[creditorIndex].value
          ? debtors[debtorIndex].value
          : creditors[creditorIndex].value;
      if (amount > .005) {
        settlements.add((
          from: debtors[debtorIndex].key,
          to: creditors[creditorIndex].key,
          amount: amount,
        ));
      }
      debtors[debtorIndex] = MapEntry(
        debtors[debtorIndex].key,
        debtors[debtorIndex].value - amount,
      );
      creditors[creditorIndex] = MapEntry(
        creditors[creditorIndex].key,
        creditors[creditorIndex].value - amount,
      );
      if (debtors[debtorIndex].value < .005) debtorIndex++;
      if (creditors[creditorIndex].value < .005) creditorIndex++;
    }

    return AppScaffold(
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          AppHeader(
            title: 'Expense Tracker',
            subtitle: 'Track your expenses and manage your budget.',
            leadingIcon: Icons.account_balance_wallet_rounded,
            leadingColor: AppColors.mintTeal,
            showBackButton: true,
            trailingIcon: Icons.group_add_outlined,
            trailingTooltip: 'New Group',
            onTrailingTap: _showCreateGroupDialog,
          ),

          // Root-level Date Filter Bar (All / Day / Week / Month / Year / Date Range)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _dateFilter == _ExpenseDateFilter.all,
                  onSelected: (_) =>
                      setState(() => _dateFilter = _ExpenseDateFilter.all),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    _dateFilter == _ExpenseDateFilter.day
                        ? 'Day: ${_fmtDateTag(_selectedDay)}'
                        : 'Day',
                  ),
                  selected: _dateFilter == _ExpenseDateFilter.day,
                  onSelected: (_) {
                    if (_dateFilter == _ExpenseDateFilter.day) {
                      _pickDay();
                    } else {
                      setState(() => _dateFilter = _ExpenseDateFilter.day);
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Week'),
                  selected: _dateFilter == _ExpenseDateFilter.week,
                  onSelected: (_) {
                    if (_dateFilter == _ExpenseDateFilter.week) {
                      _pickWeek();
                    } else {
                      setState(() => _dateFilter = _ExpenseDateFilter.week);
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    _dateFilter == _ExpenseDateFilter.month
                        ? 'Month: ${_monthShort[_selectedMonth - 1]} $_selectedYear'
                        : 'Month',
                  ),
                  selected: _dateFilter == _ExpenseDateFilter.month,
                  onSelected: (_) {
                    if (_dateFilter == _ExpenseDateFilter.month) {
                      _pickMonth();
                    } else {
                      setState(() => _dateFilter = _ExpenseDateFilter.month);
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(
                    _dateFilter == _ExpenseDateFilter.year
                        ? 'Year: $_selectedYear'
                        : 'Year',
                  ),
                  selected: _dateFilter == _ExpenseDateFilter.year,
                  onSelected: (_) {
                    if (_dateFilter == _ExpenseDateFilter.year) {
                      _pickYear(state.expenses);
                    } else {
                      setState(() => _dateFilter = _ExpenseDateFilter.year);
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Date Range'),
                  selected: _dateFilter == _ExpenseDateFilter.range,
                  onSelected: (_) => _pickDateRange(),
                ),
              ],
            ),
          ),

          if (_dateFilter != _ExpenseDateFilter.all) ...[
            const SizedBox(height: 10),
            PremiumSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              borderColor: context.accentColor.withValues(alpha: 0.25),
              child: Row(
                children: [
                  Icon(
                    Icons.date_range_rounded,
                    size: 18,
                    color: context.accentColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _activeFilterSummary(),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${rootFilteredExpenses.length} expense(s) across ${groups.length} group(s)',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: switch (_dateFilter) {
                      _ExpenseDateFilter.day => _pickDay,
                      _ExpenseDateFilter.week => _pickWeek,
                      _ExpenseDateFilter.month => _pickMonth,
                      _ExpenseDateFilter.year =>
                        () => _pickYear(state.expenses),
                      _ExpenseDateFilter.range => _pickDateRange,
                      _ExpenseDateFilter.all => null,
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Change'),
                  ),
                  IconButton(
                    tooltip: 'Clear date filter',
                    onPressed: () =>
                        setState(() => _dateFilter = _ExpenseDateFilter.all),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: context.textSecondary,
                    ),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(4),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),

          // Hero Total Spent Card (reflects root-level date filter)
          PremiumSurface(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '₹ ${rootFilteredTotal.toStringAsFixed(0)}',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _dateFilter == _ExpenseDateFilter.all
                            ? 'Total Spent • ${groups.length} group(s)'
                            : 'Total Spent (${_activeFilterSummary()})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.mintTeal.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      AppAssets.expenseWalletHero,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: AppColors.expenseGradient,
                          ),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Group selector chips
          SectionHeader(
            title: 'Groups',
            actionLabel: '+ New Group',
            onAction: _showCreateGroupDialog,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: groups
                .map(
                  (g) => ChoiceChip(
                    label: Text('${g.name} (${g.memberCount})'),
                    selected: g.id == activeGroup.id,
                    onSelected: (_) => setState(() => _selectedGroupId = g.id),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: AppSpacing.md),

          // Active Group Summary Card
          StatusCard(
            title: activeGroup.name,
            statusText: activeGroup.memberCount > 1
                ? 'Total: ${groupTotal.toStringAsFixed(2)} • Split (${activeGroup.memberCount}): ${perPerson.toStringAsFixed(2)} each'
                : 'Group Total: ${groupTotal.toStringAsFixed(2)}',
            icon: Icons.groups_outlined,
            accentOverride: AppColors.mintTeal,
            trailing: groups.length > 1
                ? IconButton(
                    tooltip: 'Delete group',
                    onPressed: () async {
                      final ok = await CustomDialog.showConfirmation(
                        context,
                        title: 'Delete "${activeGroup.name}"?',
                        message:
                            'This will remove the group and all expenses inside it.',
                        confirmLabel: 'Delete',
                        isDestructive: true,
                      );
                      if (ok == true) {
                        notifier.deleteExpenseGroup(activeGroup.id);
                        setState(() => _selectedGroupId = null);
                      }
                    },
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.error,
                    ),
                  )
                : null,
          ),
          const SizedBox(height: AppSpacing.md),

          // Selected Group's Expenses (shown immediately when clicking any group)
          SectionHeader(
            title: '${activeGroup.name} Expenses (${groupExpenses.length})',
            actionLabel: 'Add new',
            onAction: _scrollToAddForm,
          ),
          if (groupExpenses.isEmpty)
            StatusCard(
              title: _dateFilter == _ExpenseDateFilter.all
                  ? 'No expenses in ${activeGroup.name} yet'
                  : 'No expenses in ${activeGroup.name} for this period',
              statusText: _dateFilter == _ExpenseDateFilter.all
                  ? 'Add an expense below to calculate totals and splits.'
                  : 'Try another Day, Week, Month, Year, Range, or tap All.',
              icon: Icons.receipt_long_outlined,
              accentOverride: AppColors.mintTeal,
            )
          else ...[
            ...groupExpenses.map((item) {
              final visual = _categoryVisual(item.title);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PremiumSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: visual.color.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(visual.icon, color: visual.color, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _ExpenseDateTag(
                                  label: _fmtDateTag(item.createdAt),
                                ),
                                Text(
                                  item.paidBy.isEmpty
                                      ? _fmtTimeOnly(item.createdAt)
                                      : 'Paid by ${item.paidBy} • ${_fmtTimeOnly(item.createdAt)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '₹ ${item.amount.toStringAsFixed(0)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete expense',
                        onPressed: () async {
                          final ok = await CustomDialog.showConfirmation(
                            context,
                            title: 'Delete "${item.title}"?',
                            message:
                                'Remove ₹ ${item.amount.toStringAsFixed(0)} from "${activeGroup.name}"?',
                            confirmLabel: 'Delete',
                            isDestructive: true,
                          );
                          if (ok == true) {
                            notifier.deleteExpense(item.id);
                          }
                        },
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: context.textSecondary,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _exportCsv(groupExpenses, activeGroup.name),
                icon: const Icon(Icons.file_download_outlined),
                label: const Text('Export expenses CSV'),
              ),
            ),
          ],

          if (settlements.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const SectionHeader(title: 'Settle up'),
            PremiumSurface(
              child: Column(
                children: settlements
                    .map(
                      (entry) => ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.call_made_rounded,
                          color: context.accentColor,
                        ),
                        title: Text('${entry.from} pays ${entry.to}'),
                        trailing: Text(
                          '₹ ${entry.amount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),

          // Add Expense Form
          Card(
            key: _addSectionKey,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Add to ${activeGroup.name}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Expense title',
                      hintText: 'e.g. Food, Travel, Cab, Groceries',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d*'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Amount',
                            hintText: '0.00',
                          ),
                        ),
                      ),
                      if (activeGroup.memberCount > 1) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _paidByCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Paid by',
                              hintText: 'Name',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (activeGroup.memberCount > 1) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _participantsCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Split among (comma-separated names)',
                        hintText: 'Alice, Bob (blank uses group members)',
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ListenableBuilder(
                    listenable: Listenable.merge([_titleCtrl, _amountCtrl]),
                    builder: (context, _) {
                      final hasTitle = _titleCtrl.text.trim().isNotEmpty;
                      final amount = double.tryParse(_amountCtrl.text.trim());
                      final canAdd = hasTitle && amount != null && amount > 0;
                      return PrimaryButton(
                        label: 'Add Expense',
                        icon: Icons.add_rounded,
                        onPressed: canAdd
                            ? () => _addExpense(activeGroup.id)
                            : null,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({IconData icon, Color color}) _categoryVisual(String title) {
    final t = title.toLowerCase();
    if (t.contains('food') ||
        t.contains('dinner') ||
        t.contains('lunch') ||
        t.contains('coffee') ||
        t.contains('snack')) {
      return (icon: Icons.restaurant_rounded, color: AppColors.peachAmber);
    }
    if (t.contains('travel') ||
        t.contains('cab') ||
        t.contains('bus') ||
        t.contains('train') ||
        t.contains('flight') ||
        t.contains('fuel')) {
      return (icon: Icons.directions_bus_rounded, color: AppColors.mintTeal);
    }
    if (t.contains('hotel') || t.contains('stay') || t.contains('rent')) {
      return (icon: Icons.hotel_rounded, color: AppColors.skyViolet);
    }
    return (icon: Icons.receipt_long_rounded, color: AppColors.skyBlue);
  }

  String _fmtDateTag(DateTime dt) {
    final local = dt.toLocal();
    return '${_monthShort[local.month - 1]} ${local.day}, ${local.year}';
  }

  String _fmtTimeOnly(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final mm = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '$hh:$mm $period';
  }
}

class _ExpenseDateTag extends StatelessWidget {
  const _ExpenseDateTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: context.accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: context.accentColor.withValues(alpha: 0.22),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calendar_today_rounded,
            size: 11,
            color: context.accentColor,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: context.accentColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NewGroupDialog extends StatefulWidget {
  const _NewGroupDialog({required this.onCreate});

  final ExpenseGroup Function(String name, int members) onCreate;

  @override
  State<_NewGroupDialog> createState() => _NewGroupDialogState();
}

class _NewGroupDialogState extends State<_NewGroupDialog> {
  final _nameCtrl = TextEditingController();
  final _membersCtrl = TextEditingController(text: '2');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _membersCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'New Expense Group',
      confirmLabel: 'Create Group',
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Group name',
                hintText: 'e.g. Goa Trip, Flatmates, Office',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _membersCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Members (for split)',
                hintText: '1',
              ),
            ),
          ],
        ),
      ),
      onConfirm: () {
        final name = _nameCtrl.text.trim();
        if (name.isEmpty) return;
        final members = int.tryParse(_membersCtrl.text.trim()) ?? 1;
        final group = widget.onCreate(name, members);
        Navigator.of(context).pop(group);
      },
    );
  }
}
