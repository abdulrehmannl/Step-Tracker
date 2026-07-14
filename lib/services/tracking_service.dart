import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pedometer/pedometer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:step_tracker/services/tracking_state.dart';
import 'package:permission_handler/permission_handler.dart';

@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(TrackingTaskHandler());
}

class TrackingTaskHandler extends TaskHandler {
  final TrackingState _state = TrackingState();
  StreamSubscription<Position>? _positionStream;
  StreamSubscription<StepCount>? _stepStream;
  int? _latestSensorSteps;
  Timer? _timer;

  // Throttle disk I/O: track when we last saved and whether steps changed.
  int _stepsAtLastSave = 0;
  int _secondsSinceLastSave = 0;
  static const int _saveIntervalSeconds = 10;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    try {
      print("[TrackingTaskHandler] onStart");
      await _loadState();
      
      if (_state.status == SessionStatus.inactive) {
        // Use DateTime.now() (local time) — the 'timestamp' from FlutterForegroundTask
        // is UTC which causes wrong start time display in local timezones.
        _state.start(DateTime.now());
      }

      await _startLocationStream();
      await _startStepStream();
      
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        _sendDataToMain();
        _updateNotification();
        _throttledSaveState();
      });
      
      _updateNotification();
      _sendDataToMain();
    } catch (e) {
      print("[TrackingTaskHandler] Fatal error in onStart: e=$e");
    }
  }

  Future<void> _startLocationStream() async {
    print("[TrackingTaskHandler] Starting Location Stream");
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print("[TrackingTaskHandler] Location service is disabled! Skipping location stream.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        print("[TrackingTaskHandler] Location permission denied! Skipping location stream.");
        return;
      }

      // distanceFilter = 15m: GPS chip can sleep between wakes, cutting battery
      // drain significantly. 15m is more than sufficient for 30m stride calibration.
      final LocationSettings locationSettings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      );

      _positionStream = Geolocator.getPositionStream(locationSettings: locationSettings).listen(
        (Position position) {
          // GPS is used only to calibrate stride length; no disk write here.
          // The periodic timer handles all persistence.
          _state.processLocationUpdate(position);
        },
        onError: (err) {
          print("[TrackingTaskHandler] Location Stream Error: err=$err");
        }
      );
    } catch (e) {
      print("[TrackingTaskHandler] Location stream sync error: e=$e");
    }
  }

  Future<void> _startStepStream() async {
    print("[TrackingTaskHandler] Starting Pedometer Stream");
    try {
      var status = await Permission.activityRecognition.status;
      if (status.isDenied || status.isPermanentlyDenied) {
        print("[TrackingTaskHandler] Activity Recognition denied! Skipping step stream.");
        return;
      }

      _stepStream = Pedometer.stepCountStream.listen(
        (StepCount event) {
          _latestSensorSteps = event.steps;
          _state.processStepUpdate(event.steps);
          // Send data immediately on every step — zero delay to UI.
          // Disk writes are handled by the throttled timer, NOT here.
          _sendDataToMain();
          _updateNotification();
        },
        onError: (err) {
          print("[TrackingTaskHandler] Pedometer error: err=$err");
        }
      );
    } catch (e) {
      print("[TrackingTaskHandler] Pedometer sync error: e=$e");
    }
  }
  // Removed override as the interface may have changed in newer versions
  Future<void> onEvent(DateTime timestamp, SendPort? sendPort) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    print("[TrackingTaskHandler] onDestroy");
    _timer?.cancel();
    await _positionStream?.cancel();
    await _stepStream?.cancel();
    await _saveState();
  }

  @override
  void onReceiveData(Object data) {
    if (data is String) {
      print("[TrackingTaskHandler] Received command: data=$data");
      final now = DateTime.now();
      if (data == 'pause') {
        _state.pause(now, _latestSensorSteps);
      } else if (data == 'resume') {
        _state.resume(now, _latestSensorSteps);
      } else if (data == 'stop') {
        _state.stop(now, _latestSensorSteps);
        _clearState();
      }
      _updateNotification();
      _saveState();
      _sendDataToMain();
    }
  }

  void _updateNotification() {
    if (_state.status == SessionStatus.inactive) return;
    String title = _state.status == SessionStatus.paused ? 'Tracking Paused' : 'Tracking your walk';
    String text = '${_state.currentSessionSteps} steps • ${(_state.totalDistanceMeters / 1000).toStringAsFixed(2)} km';
    FlutterForegroundTask.updateService(
      notificationTitle: title,
      notificationText: text,
    );
  }

  void _sendDataToMain() {
    final data = {
      'status': _state.status.index,
      'steps': _state.currentSessionSteps,
      'distance': _state.totalDistanceMeters,
      'duration': _state.currentActiveDurationSeconds,
      'startTime': _state.startTime?.toIso8601String(),
      'stepLengthMeters': _state.stepLengthMeters,
    };
    FlutterForegroundTask.sendDataToMain(jsonEncode(data));
  }

  /// Throttled save: called by the 1-second timer. Only writes to disk if
  /// steps have changed AND at least [_saveIntervalSeconds] have passed.
  /// This reduces disk writes from ~7,200/hr to at most 6/hr while active.
  void _throttledSaveState() {
    _secondsSinceLastSave++;
    final stepsChanged = _state.currentSessionSteps != _stepsAtLastSave;
    if (stepsChanged && _secondsSinceLastSave >= _saveIntervalSeconds) {
      _stepsAtLastSave = _state.currentSessionSteps;
      _secondsSinceLastSave = 0;
      _saveState();
    }
  }

  Future<void> _saveState() async {
    if (_state.status == SessionStatus.inactive) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'status': _state.status.index,
        'lastSensorSteps': _state.lastSensorSteps,
        'currentSessionSteps': _state.currentSessionSteps,
        'totalDistanceMeters': _state.totalDistanceMeters,
        'stepLengthMeters': _state.stepLengthMeters,
        // Persist GPS calibration window so crash-recovery doesn't reset stride.
        'gpsDistanceAccumulated': _state.gpsDistanceAccumulated,
        'stepsAtLastGpsCalibration': _state.stepsAtLastGpsCalibration,
        'startTime': _state.startTime?.toIso8601String(),
        'lastActiveResumeTime': _state.lastActiveResumeTime?.toIso8601String(),
        'totalActiveDurationSeconds': _state.totalActiveDurationSeconds,
      };
      await prefs.setString('tracking_state', jsonEncode(data));
      print("[TrackingTaskHandler] State saved. steps=${_state.currentSessionSteps}");
    } catch (e) {
      print("[TrackingTaskHandler] Save state error: e=$e");
    }
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stateStr = prefs.getString('tracking_state');
      if (stateStr != null) {
        final data = jsonDecode(stateStr);
        _state.status = SessionStatus.values[data['status']];
        // Restore the delta-based anchor (lastSensorSteps).
        // On reboot the sensor resets to 0, so lastSensorSteps will also become null
        // which causes processStepUpdate to safely re-anchor on the next event.
        _state.lastSensorSteps = data['lastSensorSteps'] as int?;
        _state.currentSessionSteps = data['currentSessionSteps'] ?? 0;
        _state.totalDistanceMeters = (data['totalDistanceMeters'] as num?)?.toDouble() ?? 0.0;
        _state.stepLengthMeters = (data['stepLengthMeters'] as num?)?.toDouble() ?? kDefaultStepLengthMeters;
        // Restore GPS calibration window — avoids losing mid-walk calibration on crash-recovery.
        _state.gpsDistanceAccumulated = (data['gpsDistanceAccumulated'] as num?)?.toDouble() ?? 0.0;
        _state.stepsAtLastGpsCalibration = data['stepsAtLastGpsCalibration'] as int? ?? 0;
        _state.startTime = data['startTime'] != null ? DateTime.parse(data['startTime']) : null;
        _state.lastActiveResumeTime = data['lastActiveResumeTime'] != null ? DateTime.parse(data['lastActiveResumeTime']) : null;
        _state.totalActiveDurationSeconds = data['totalActiveDurationSeconds'] ?? 0;
        // Prime save tracker so first write won't be skipped
        _stepsAtLastSave = _state.currentSessionSteps;
        print("[TrackingTaskHandler] Recovered state. Status: ${_state.status}, "
            "steps=${_state.currentSessionSteps}, stride=${_state.stepLengthMeters.toStringAsFixed(3)}m");
      }
    } catch (e) {
      print("[TrackingTaskHandler] Load state error: e=$e");
    }
  }

  Future<void> _clearState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('tracking_state');
    } catch (e) {}
  }
}
