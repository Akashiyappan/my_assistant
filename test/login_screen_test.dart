import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_assistant/src/platform/journey_controller.dart';
import 'package:my_assistant/src/theme/app_theme.dart';
import 'package:my_assistant/src/ui/home_screen.dart';
import 'package:my_assistant/src/ui/screens/auth_gate.dart';
import 'package:my_assistant/src/ui/screens/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeUser implements User {
  _FakeUser({
    required this.uid,
    required this.email,
    this.isAnonymous = false,
  });

  @override
  final String uid;

  @override
  final String? email;

  @override
  final bool isAnonymous;

  @override
  String? get displayName => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    'LoginScreen validates inputs, hides sign-up/guest, and surfaces errors',
    (tester) async {
      String? submittedEmail;
      String? submittedPassword;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: LoginScreen(
            onSignIn: (email, password) async {
              submittedEmail = email;
              submittedPassword = password;
              if (password != 'secret123') {
                return (ok: false, error: 'Incorrect email or password.');
              }
              return (ok: true, error: null);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // No self-signup or anonymous guest buttons exist
      expect(find.textContaining('Sign Up'), findsNothing);
      expect(find.textContaining('Create Account'), findsNothing);
      expect(find.textContaining('Guest'), findsNothing);

      // Submitting empty fields shows validation errors
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(find.text('Enter your email address'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);

      // Invalid email + wrong password check
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'user@sky.app',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'wrong',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(submittedEmail, 'user@sky.app');
      expect(submittedPassword, 'wrong');
      expect(find.text('Incorrect email or password.'), findsOneWidget);
    },
  );

  testWidgets(
    'AuthGate shows LoginScreen for unauthenticated or anonymous users and HomeScreen after sign-in',
    (tester) async {
      final controller = JourneyController.forPlatform();
      final authStream = StreamController<User?>.broadcast();
      addTearDown(authStream.close);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: AuthGate(
              controller: controller,
              requireAuthOverride: true,
              authStreamOverride: authStream.stream,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);

      // Legacy anonymous users must stay blocked at LoginScreen
      authStream.add(_FakeUser(uid: 'anon1', email: null, isAnonymous: true));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // Real email/password user unlocks HomeScreen
      authStream.add(
        _FakeUser(uid: 'user1', email: 'sky@example.com', isAnonymous: false),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    },
  );
}
