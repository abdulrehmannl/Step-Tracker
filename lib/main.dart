import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:step_tracker/providers/tracking_provider.dart';
import 'package:step_tracker/screens/permission_screen.dart';
import 'package:step_tracker/screens/live_tracking_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // REQUIRED by flutter_foreground_task v9+: initializes the communication
  // port that allows the foreground-service isolate to send data back to the
  // main isolate (steps, distance, duration).  Without this, the UI never
  // receives any updates no matter what the TaskHandler sends.
  FlutterForegroundTask.initCommunicationPort();
  
  bool allGranted = true;
  if (Platform.isAndroid) {
    final hasActivity = await Permission.activityRecognition.isGranted;
    final hasLocation = await Permission.location.isGranted;
    final hasBgLocation = await Permission.locationAlways.isGranted;
    final isIgnoringBattery = await Permission.ignoreBatteryOptimizations.isGranted;
    allGranted = hasActivity && hasLocation && hasBgLocation && isIgnoringBattery;
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => TrackingProvider()),
      ],
      child: StepTrackerApp(initialPermissionsGranted: allGranted),
    ),
  );
}

class StepTrackerApp extends StatelessWidget {
  final bool initialPermissionsGranted;
  const StepTrackerApp({super.key, required this.initialPermissionsGranted});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Step Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.blueAccent,
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          ),
        ),
      ),
      home: initialPermissionsGranted ? const LiveTrackingScreen() : const PermissionScreen(),
    );
  }
}
