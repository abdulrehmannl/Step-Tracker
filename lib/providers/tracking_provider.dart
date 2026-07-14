import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:step_tracker/services/tracking_state.dart';
import 'package:step_tracker/services/tracking_service.dart';
import 'package:step_tracker/database/database_helper.dart';
import 'package:step_tracker/models/session.dart';
import 'package:step_tracker/services/streak_service.dart';

class TrackingProvider with ChangeNotifier {
  SessionStatus status = SessionStatus.inactive;
  int currentSteps = 0;
  double currentDistance = 0.0;
  int currentDuration = 0;
  DateTime? startTime;

  int currentStreak = 0;
  double currentStepLengthMeters = 0.78; // Reflects live GPS-calibrated stride


  TrackingProvider() {
    _initForegroundTask();
    FlutterForegroundTask.addTaskDataCallback(_onReceiveData);
    _loadStreak();
  }

  Future<void> _loadStreak() async {
    currentStreak = await StreakService.getStreak();
    notifyListeners();
  }

  @override
  void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onReceiveData);
    super.dispose();
  }

  void _initForegroundTask() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'step_tracker_foreground',
        channelName: 'Step Tracking',
        channelDescription: 'This notification appears when tracking is active.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(1000),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  Future<void> requestPermissions() async {
    final NotificationPermission notificationPermissionStatus =
        await FlutterForegroundTask.checkNotificationPermission();
    if (notificationPermissionStatus != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    await Permission.activityRecognition.request();
    await Permission.location.request();
  }

  Future<bool> startTracking() async {
    await requestPermissions();

    if (await FlutterForegroundTask.isRunningService) {
      final result = await FlutterForegroundTask.restartService();
      return result is ServiceRequestSuccess;
    } else {
      final result = await FlutterForegroundTask.startService(
        serviceId: 256,
        serviceTypes: [
          ForegroundServiceTypes.location,
          ForegroundServiceTypes.health,
        ],
        notificationTitle: 'Tracking Started',
        notificationText: 'Waiting for data...',
        callback: startCallback,
      );
      if (result is ServiceRequestSuccess) {
        status = SessionStatus.active;
        startTime = DateTime.now();
        // NOTE: Streak is intentionally recorded at session SAVE, not at start,
        // so accidental or empty sessions don't earn streak credit.
        notifyListeners();
        return true;
      } else {
        print("[TrackingProvider] startService failed: \$result");
        return false;
      }
    }
  }

  void _onReceiveData(dynamic data) {
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        status = SessionStatus.values[decoded['status']];
        currentSteps = decoded['steps'];
        currentDistance = decoded['distance'];
        currentDuration = decoded['duration'];
        currentStepLengthMeters = (decoded['stepLengthMeters'] as num?)?.toDouble() ?? 0.78;
        if (decoded['startTime'] != null) {
          startTime = DateTime.parse(decoded['startTime']);
        }
        notifyListeners();
      } catch (e) {
        print("[TrackingProvider] Error decoding data: $e");
      }
    }
  }

  void pauseTracking() {
    FlutterForegroundTask.sendDataToTask('pause');
  }

  void resumeTracking() {
    FlutterForegroundTask.sendDataToTask('resume');
  }

  Future<void> stopTracking() async {
    // IMPORTANT: Snapshot current values BEFORE sending the stop command.
    // The stop command is asynchronous (IPC to background isolate). If we
    // read after sending, we risk a race where the isolate clears its state
    // while we're still reading. This snapshot is the authoritative final value.
    final sessionStartTime = startTime ?? DateTime.now().subtract(Duration(seconds: currentDuration));
    final finalSteps = currentSteps;
    final finalDistance = currentDistance;
    final finalDuration = currentDuration;

    // Send stop command to background isolate
    FlutterForegroundTask.sendDataToTask('stop');
    
    final session = Session(
      startTime: sessionStartTime,
      endTime: DateTime.now(),
      totalActiveDurationSeconds: finalDuration,
      totalSteps: finalSteps,
      totalDistanceMeters: finalDistance,
    );
    final savedSession = await DatabaseHelper.instance.create(session);
    print("[TrackingProvider] Session saved! ID: ${savedSession.id}, "
        "Steps: $finalSteps, Distance: ${finalDistance.toStringAsFixed(1)}m, "
        "Duration: ${finalDuration}s");

    await StreakService.recordActivity();
    currentStreak = await StreakService.getStreak();
    
    await FlutterForegroundTask.stopService();
    
    status = SessionStatus.inactive;
    currentSteps = 0;
    currentDistance = 0.0;
    currentDuration = 0;
    startTime = null;
    notifyListeners();
  }
}
