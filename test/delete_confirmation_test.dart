import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/src/theme/app_theme.dart';
import 'package:my_assistant/src/ui/screens/expense_groups_screen.dart';
import 'package:my_assistant/src/ui/screens/quick_notes_screen.dart';
import 'package:my_assistant/src/ui/screens/reminders_screen.dart';
import 'package:my_assistant/src/ui/utilities/utilities_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('Deleting an expense requires confirmation', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ExpenseGroupsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await container.read(utilitiesProvider.notifier).addExpense(
          groupId: 'default_personal',
          title: 'Metro Ticket',
          amount: 40,
        );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Delete expense'));
    await tester.tap(find.byTooltip('Delete expense'));
    await tester.pumpAndSettle();

    expect(find.text('Delete "Metro Ticket"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Metro Ticket'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Metro Ticket'), findsNothing);
  });

  testWidgets('Deleting a quick note requires confirmation', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const QuickNotesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    container.read(utilitiesProvider.notifier).addQuickNote(
          title: 'Packing List',
          content: 'Charger and passport',
        );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete "Packing List"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Packing List'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Packing List'), findsNothing);
  });

  testWidgets('Deleting a reminder requires confirmation', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const RemindersScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    container.read(utilitiesProvider.notifier).addReminder(
          'Pay Rent',
          DateTime.now().add(const Duration(hours: 2)),
        );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byTooltip('Delete reminder'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete reminder'));
    await tester.pumpAndSettle();

    expect(find.text('Delete "Pay Rent"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Pay Rent'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete reminder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Pay Rent'), findsNothing);
  });
}
