import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/platform/journey_controller.dart';
import 'src/theme/app_theme.dart';
import 'src/ui/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(DestinationAlarmApp(controller: JourneyController.forPlatform()));
}

class DestinationAlarmApp extends StatelessWidget {
  const DestinationAlarmApp({super.key, required this.controller});

  final JourneyController controller;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      child: MaterialApp(
        title: 'Sky Assistant',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: HomeScreen(controller: controller),
      ),
    );
  }
}
