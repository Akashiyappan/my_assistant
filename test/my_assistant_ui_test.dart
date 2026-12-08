import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/src/platform/journey_controller.dart';
import 'package:my_assistant/src/theme/app_theme.dart';
import 'package:my_assistant/src/ui/components/utility_square_card.dart';
import 'package:my_assistant/src/ui/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets('Home dashboard displays 6 square utility cards and bottom nav',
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

    expect(find.text('My Assistant'), findsOneWidget);
    expect(find.text('What do you need today?'), findsOneWidget);
    expect(find.byType(UtilitySquareCard), findsNWidgets(5));
    expect(find.text('Destination Alarm'), findsOneWidget);
    expect(find.text('Video to Audio Extractor'), findsOneWidget);
    expect(find.text('Calculator'), findsOneWidget);
    expect(find.text('Voice Notes'), findsOneWidget);
    expect(find.text('Expense Calculator'), findsOneWidget);
    expect(find.text('Insta & YouTube Downloader'), findsNothing);
    expect(find.text('Smart Media Manager'), findsNothing);

    final cardSize = tester.getSize(find.byType(UtilitySquareCard).first);
    expect((cardSize.width - cardSize.height).abs(), lessThan(1.0));

    await tester.enterText(find.byType(TextField).first, 'Calculator');
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(UtilitySquareCard),
        matching: find.text('Calculator'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();

    await tester.tap(find.text('Utilities'));
    await tester.pumpAndSettle();
    expect(find.text('All Utilities'), findsOneWidget);

    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    expect(find.text('Active Utilities'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Data & Privacy'), findsOneWidget);
  });

  testWidgets(
      'Expense Calculator creates groups, computes split, and adds expenses',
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

    await tester.ensureVisible(find.text('Expense Calculator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expense Calculator'));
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

    // Add an expense inside the group
    final expenseFields = find.descendant(
      of: find.byType(Card),
      matching: find.byType(TextField),
    );
    await tester.enterText(expenseFields.at(0), 'Hotel');
    await tester.enterText(expenseFields.at(1), '100');
    await tester.ensureVisible(find.text('Add Expense'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Expense'));
    await tester.pumpAndSettle();

    expect(find.text('Hotel'), findsOneWidget);
    expect(
      find.textContaining('Total: 100.00 • Split (2): 50.00 each'),
      findsOneWidget,
    );
  });

  testWidgets('Calculator performs basic arithmetic', (tester) async {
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

    await tester.ensureVisible(find.text('Calculator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('7'));
    await tester.tap(find.text('+'));
    await tester.tap(find.text('8'));
    await tester.tap(find.text('='));
    await tester.pump();

    expect(find.text('15'), findsOneWidget);
  });
}
