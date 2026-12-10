import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'src/platform/firebase_state_store.dart';
import 'src/platform/journey_controller.dart';
import 'src/theme/app_theme.dart';
import 'src/theme/theme_provider.dart';
import 'src/ui/screens/sky_splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (error) {
      FirebaseStateStore.instance.lastInitError = error.toString();
      debugPrint('Firebase initialization failed: $error');
    }
  }
  runApp(DestinationAlarmApp(controller: JourneyController.forPlatform()));
}

class DestinationAlarmApp extends StatelessWidget {
  const DestinationAlarmApp({super.key, required this.controller});

  final JourneyController controller;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: _ThemedSkyApp(controller: controller),
    );
  }
}

class _ThemedSkyApp extends ConsumerWidget {
  const _ThemedSkyApp({required this.controller});

  final JourneyController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);

    return MaterialApp(
      title: 'Sky Assistant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: prefs.themeMode,
      home: SkySplashScreen(controller: controller),
    );
  }
}
