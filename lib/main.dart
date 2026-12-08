import 'package:flutter/material.dart';

import 'src/platform/journey_controller.dart';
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
    return MaterialApp(
      title: 'Destination Alarm',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
      home: HomeScreen(controller: controller),
    );
  }
}
