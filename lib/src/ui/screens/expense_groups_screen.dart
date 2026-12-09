import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../platform/firebase_state_store.dart';
import '../../theme/app_theme.dart';
import '../components/components.dart';
import '../utilities/utilities_provider.dart';

/// Expense Calculator with Groups, per-group totals, and per-person split.
class ExpenseGroupsScreen extends ConsumerStatefulWidget {
  const ExpenseGroupsScreen({super.key});

  @override
  ConsumerState<ExpenseGroupsScreen> createState() =>
      _ExpenseGroupsScreenState();
}

class _ExpenseGroupsScreenState extends ConsumerState<ExpenseGroupsScreen> {
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _paidByCtrl = TextEditingController();
  final _participantsCtrl = TextEditingController();

  String? _selectedGroupId;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _paidByCtrl.dispose();
    _participantsCtrl.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(utilitiesProvider);
    final notifier = ref.read(utilitiesProvider.notifier);
    final groups = state.expenseGroups;
    final activeGroup =
        groups.where((g) => g.id == _selectedGroupId).firstOrNull ??
        groups.first;
    final groupExpenses = state.expenses
        .where((e) => e.groupId == activeGroup.id)
        .toList();
    final groupTotal = state.totalForGroup(activeGroup.id);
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
            title: 'Expense Calculator',
            subtitle: 'Groups & Split Totals',
            showBackButton: true,
            trailingIcon: Icons.group_add_outlined,
            trailingTooltip: 'New Group',
            onTrailingTap: _showCreateGroupDialog,
          ),

          // Grand total overview
          StatusCard(
            title: 'All Groups Total',
            statusText:
                '${state.grandTotalExpenses.toStringAsFixed(2)} across ${groups.length} group(s)',
            icon: Icons.account_balance_wallet_outlined,
            useTerracotta: true,
          ),
          if (settlements.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const SectionHeader(title: 'Settle up'),
            Card(
              child: Column(
                children: settlements
                    .map(
                      (entry) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.call_made),
                        title: Text('${entry.from} pays ${entry.to}'),
                        trailing: Text(entry.amount.toStringAsFixed(2)),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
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
            trailing: groups.length > 1
                ? IconButton(
                    tooltip: 'Delete group',
                    onPressed: () async {
                      final ok = await CustomDialog.showConfirmation(
                        context,
                        title: 'Delete "${activeGroup.name}"?',
                        message: 'This will remove the group and all expenses inside it.',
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
          if (groupExpenses.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _exportCsv(groupExpenses, activeGroup.name),
                icon: const Icon(Icons.file_download_outlined),
                label: const Text('Export expenses CSV'),
              ),
            ),
          const SizedBox(height: AppSpacing.md),

          // Add Expense Form
          Card(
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
                      hintText: 'e.g. Dinner, Cab, Groceries',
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
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Add Expense',
                    icon: Icons.add_rounded,
                    onPressed: () => _addExpense(activeGroup.id),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          SectionHeader(
            title: '${activeGroup.name} Expenses (${groupExpenses.length})',
          ),
          if (groupExpenses.isEmpty)
            const StatusCard(
              title: 'No expenses in this group yet',
              statusText:
                  'Add an expense above to calculate totals and splits.',
              icon: Icons.receipt_long_outlined,
            )
          else
            ...groupExpenses.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.receipt_outlined,
                        color: AppColors.burntOrange,
                      ),
                    ),
                    title: Text(
                      item.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      item.paidBy.isEmpty
                          ? item.amount.toStringAsFixed(2)
                          : '${item.amount.toStringAsFixed(2)} • Paid by ${item.paidBy}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete expense',
                      onPressed: () => notifier.deleteExpense(item.id),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.mutedText,
                      ),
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
