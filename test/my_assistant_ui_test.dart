import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/src/platform/journey_controller.dart';
import 'package:my_assistant/src/theme/app_theme.dart';
import 'package:my_assistant/src/ui/components/app_bottom_navigation.dart';
import 'package:my_assistant/src/ui/components/app_buttons.dart';
import 'package:my_assistant/src/ui/components/utility_square_card.dart';
import 'package:my_assistant/src/ui/home_screen.dart';
import 'package:my_assistant/src/ui/screens/expense_groups_screen.dart';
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

  testWidgets(
    'Home dashboard displays featured utility cards, Quick Access, and bottom nav',
    (tester) async {
      final controller = JourneyController.forPlatform();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: HomeScreen(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hello, Sky 👋'), findsOneWidget);
      expect(find.text('Search tools, notes, expenses...'), findsOneWidget);
      expect(find.byTooltip('App Theme'), findsOneWidget);
      expect(find.byType(UtilitySquareCard), findsNWidgets(4));
      expect(find.text('Destination Alarm'), findsOneWidget);
      expect(find.text('Video to Audio'), findsOneWidget);
      expect(find.text('Expense Tracker'), findsOneWidget);
      expect(find.text('Doc Reader'), findsOneWidget);
      expect(find.text('Quick Access'), findsOneWidget);

      final cardSize = tester.getSize(find.byType(UtilitySquareCard).first);
      expect((cardSize.width - cardSize.height).abs(), lessThan(1.0));

      await tester.enterText(find.byType(TextField).first, 'Quick Notes');
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(UtilitySquareCard),
          matching: find.text('Quick Notes'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(AppBottomNavigation),
          matching: find.text('Settings'),
        ),
        findsNothing,
      );

      await tester.tap(find.text('Tools'));
      await tester.pumpAndSettle();
      expect(
        find.text('Smart utilities for travel, media, and daily life'),
        findsOneWidget,
      );

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Your recent activities'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsNothing);
      expect(find.text('Speedometer'), findsOneWidget);
      expect(find.text('Reminders'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Scanner'), findsOneWidget);
    },
  );

  testWidgets(
    'Expense Tracker creates groups, computes split, and adds expenses',
    (tester) async {
      final controller = JourneyController.forPlatform();

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: HomeScreen(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Expense Tracker'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Expense Tracker'));
      await tester.pumpAndSettle();

      // Create a 2-person group
      await tester.tap(find.text('+ New Group'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        'Weekend Trip',
      );
      await tester.tap(find.text('Create Group'));
      await tester.pumpAndSettle();

      expect(find.text('Weekend Trip (2)'), findsOneWidget);

      final expenseScrollable = find
          .descendant(
            of: find.byType(ExpenseGroupsScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.text('Add Expense'),
        200,
        scrollable: expenseScrollable,
      );
      await tester.pumpAndSettle();

      // Add an expense inside the group
      final expenseFields = find.descendant(
        of: find.byType(Card),
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
        isNull,
      );

      // Non-numeric strings are ignored in the Amount field
      await tester.enterText(expenseFields.at(1), 'abc');
      await tester.pump();
      expect(
        tester.widget<TextField>(expenseFields.at(1)).controller?.text,
        isEmpty,
      );

      await tester.enterText(expenseFields.at(0), 'Hotel');
      await tester.pump();
      expect(
        tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
        isNull,
      );

      await tester.enterText(expenseFields.at(1), '100');
      await tester.pump();
      expect(
        tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
        isNotNull,
      );

      await tester.enterText(expenseFields.at(2), 'Sky');
      await tester.ensureVisible(find.text('Add Expense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Expense'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Hotel'),
        -200,
        scrollable: expenseScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Hotel'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.textContaining('Total: 100.00 • Split (2): 50.00 each'),
        -200,
        scrollable: expenseScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Total: 100.00 • Split (2): 50.00 each'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Expense Tracker applies root-level Day, Week, Month, Year filters and shows date tags',
    (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10, 0);
      final sameMonthOtherWeek = DateTime(
        now.year,
        now.month,
        now.day > 14 ? 1 : 28,
        9,
        0,
      );
      final lastYear = DateTime(now.year - 1, 6, 15, 12, 0);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ExpenseGroupsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ExpenseGroupsScreen)),
      );
      final notifier = container.read(utilitiesProvider.notifier);
      await notifier.addExpense(
        groupId: 'default_personal',
        title: 'Today Lunch',
        amount: 200,
        createdAt: today,
      );
      await notifier.addExpense(
        groupId: 'default_personal',
        title: 'Month Coffee',
        amount: 50,
        createdAt: sameMonthOtherWeek,
      );
      await notifier.addExpense(
        groupId: 'default_personal',
        title: 'Old Flight',
        amount: 5000,
        createdAt: lastYear,
      );
      await tester.pumpAndSettle();

      final expenseScrollable = find
          .descendant(
            of: find.byType(ExpenseGroupsScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // Root hero card reflects all 3 expenses (5250)
      expect(find.text('₹ 5250'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Old Flight'),
        200,
        scrollable: expenseScrollable,
      );
      await tester.pumpAndSettle();

      // Date tag appears for each expense
      expect(find.textContaining('${now.year - 1}'), findsOneWidget);
      expect(find.text('Today Lunch'), findsOneWidget);
      expect(find.text('Month Coffee'), findsOneWidget);
      expect(find.text('Old Flight'), findsOneWidget);

      // Filter at root level by Year (current year excludes lastYear)
      await tester.scrollUntilVisible(
        find.text('Year'),
        -200,
        scrollable: expenseScrollable,
      );
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      expect(find.text('₹ 250'), findsOneWidget);
      expect(find.text('Today Lunch'), findsOneWidget);
      expect(find.text('Month Coffee'), findsOneWidget);
      expect(find.text('Old Flight'), findsNothing);

      // Filter by Week (excludes sameMonthOtherWeek and lastYear)
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(find.text('₹ 200'), findsNWidgets(2));
      expect(find.text('Today Lunch'), findsOneWidget);
      expect(find.text('Month Coffee'), findsNothing);

      // Filter by Day
      await tester.tap(find.text('Day'));
      await tester.pumpAndSettle();
      expect(find.text('₹ 200'), findsNWidgets(2));
      expect(find.text('Today Lunch'), findsOneWidget);
      expect(find.text('Month Coffee'), findsNothing);
      expect(find.text('Old Flight'), findsNothing);

      // Reset to All
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('₹ 5250'), findsOneWidget);
    },
  );
}
