import 'package:geolocator/geolocator.dart';

enum SessionStatus { inactive, active, paused }

/// Default step length in meters for an active adult (per step, not stride pair).
/// Research average for active adults: ~0.78m per step at normal walking pace.
const double kDefaultStepLengthMeters = 0.78;

/// Minimum GPS accuracy (meters) to trust a GPS reading for calibration.
const double kMinGpsAccuracyMeters = 15.0;

/// Minimum GPS-reported distance delta to avoid noise accumulation.
const double kMinGpsDeltaMeters = 2.0;

/// Maximum plausible GPS delta per update (discard GPS jumps > this).
/// 100m gives headroom for fast walks (~6 km/h) without discarding valid data.
const double kMaxGpsDeltaMeters = 100.0;

class TrackingState {
  SessionStatus status = SessionStatus.inactive;

  // Steps
  int currentSessionSteps = 0;
  int? lastSensorSteps; // Replaces initialSensorSteps and ignoredSteps

  // Distance — step-based (primary source)
  double totalDistanceMeters = 0.0;
  double stepLengthMeters = kDefaultStepLengthMeters;

  // GPS — used only to calibrate stride length over time
  Position? lastPosition;
  // These are package-private (no underscore) so the service can persist/restore them.
  double gpsDistanceAccumulated = 0.0;
  int stepsAtLastGpsCalibration = 0;

  // Time
  DateTime? startTime;
  DateTime? lastActiveResumeTime;
  int totalActiveDurationSeconds = 0;

  void start(DateTime time) {
    print("[TrackingState] Session Started at $time");
    status = SessionStatus.active;
    startTime = time;
    lastActiveResumeTime = time;
    currentSessionSteps = 0;
    lastSensorSteps = null;
    totalDistanceMeters = 0.0;
    stepLengthMeters = kDefaultStepLengthMeters;
    lastPosition = null;
    gpsDistanceAccumulated = 0.0;
    stepsAtLastGpsCalibration = 0;
    totalActiveDurationSeconds = 0;
  }

  void pause(DateTime time, int? currentSensorSteps) {
    if (status != SessionStatus.active) return;
    print("[TrackingState] Session Paused at $time with sensorSteps: $currentSensorSteps");
    status = SessionStatus.paused;

    if (lastActiveResumeTime != null) {
      // Round to nearest second (not truncate) to avoid losing up to 0.99s per pause cycle.
      final elapsedMs = time.difference(lastActiveResumeTime!).inMilliseconds;
      totalActiveDurationSeconds += (elapsedMs / 1000).round();
    }

    if (currentSensorSteps != null) {
      // We don't add to session steps, but we update the anchor so we don't count steps taken during pause.
      lastSensorSteps = currentSensorSteps;
    }
  }

  void resume(DateTime time, int? currentSensorSteps) {
    if (status != SessionStatus.paused) return;

    print("[TrackingState] Session Resumed at $time with sensorSteps: $currentSensorSteps");
    status = SessionStatus.active;
    lastActiveResumeTime = time;

    if (currentSensorSteps != null) {
      // Re-anchor to current steps so we start fresh from here.
      lastSensorSteps = currentSensorSteps;
    }

    lastPosition = null; // Reset GPS baseline to avoid jump-distance on resume
    stepsAtLastGpsCalibration = currentSessionSteps;
    gpsDistanceAccumulated = 0.0;
  }

  void stop(DateTime time, int? currentSensorSteps) {
    if (status == SessionStatus.inactive) return;
    print("[TrackingState] Session Stopped at $time");

    if (status == SessionStatus.active) {
      pause(time, currentSensorSteps);
    }
    status = SessionStatus.inactive;
  }

  /// Called by the pedometer stream on every step event.
  /// Updates currentSessionSteps immediately and recalculates step-based distance.
  void processStepUpdate(int currentSensorSteps) {
    if (status == SessionStatus.inactive) return;

    if (lastSensorSteps == null) {
      lastSensorSteps = currentSensorSteps;
      stepsAtLastGpsCalibration = currentSessionSteps;
      print("[TrackingState] Initial sensor steps anchored at $lastSensorSteps");
      return; // Wait for next step to calculate delta
    }

    int delta = currentSensorSteps - lastSensorSteps!;

    if (delta < 0) {
      // Sensor reset detected (e.g. device reboot).
      // The absolute value of currentSensorSteps is exactly the number of steps taken since the reset.
      print("[TrackingState] Sensor reset detected. Delta was $delta. Re-anchoring safely.");
      delta = currentSensorSteps;
    }

    // Update anchor
    lastSensorSteps = currentSensorSteps;

    // Reject absurdly large noisy bursts (e.g., jump of 500 steps in 1 second). 
    // This helps filter out noise when the sensor glitches.
    if (delta > 200) {
      print("[TrackingState] Discarded noisy step burst of $delta steps.");
      return;
    }

    if (status == SessionStatus.active && delta > 0) {
      currentSessionSteps += delta;
      
      // Calculate more precise distance by updating only on actual new steps
      totalDistanceMeters += delta * stepLengthMeters;
      
      print("[TrackingState] Step +$delta → total=$currentSessionSteps steps, "
          "dist=${totalDistanceMeters.toStringAsFixed(1)}m (stride=${stepLengthMeters.toStringAsFixed(3)}m)");
    }
  }

  /// Called by GPS stream. Used ONLY to periodically calibrate stride length.
  /// Does NOT add to totalDistanceMeters directly.
  double processLocationUpdate(Position newPosition) {
    if (status != SessionStatus.active) {
      return 0.0;
    }

    // Reject low-accuracy fixes
    if (newPosition.accuracy > kMinGpsAccuracyMeters) {
      print("[TrackingState] GPS fix rejected: accuracy=${newPosition.accuracy.toStringAsFixed(1)}m");
      return 0.0;
    }

    double delta = 0.0;
    if (lastPosition != null) {
      delta = Geolocator.distanceBetween(
        lastPosition!.latitude,
        lastPosition!.longitude,
        newPosition.latitude,
        newPosition.longitude,
      );

      if (delta < kMinGpsDeltaMeters || delta > kMaxGpsDeltaMeters) {
        // Too small (noise) or too large (GPS jump) — skip calibration
        lastPosition = newPosition;
        return 0.0;
      }

      gpsDistanceAccumulated += delta;

      // Calibrate stride length when we have enough GPS data (every ~30m)
      final stepsSinceCalib = currentSessionSteps - stepsAtLastGpsCalibration;
      
      // Require at least 20 steps to calibrate to prevent wildly inaccurate stride lengths from small movements
      if (gpsDistanceAccumulated >= 30.0 && stepsSinceCalib >= 20) {
        final calibratedStride = gpsDistanceAccumulated / stepsSinceCalib;
        // Clamp to realistic adult range: 0.50m – 1.10m per step
        if (calibratedStride >= 0.50 && calibratedStride <= 1.10) {
          // Smooth: blend 70% old + 30% new to avoid overcorrection
          stepLengthMeters = stepLengthMeters * 0.7 + calibratedStride * 0.3;
          print("[TrackingState] Stride calibrated: GPS=${gpsDistanceAccumulated.toStringAsFixed(1)}m "
              "over $stepsSinceCalib steps → stride=${stepLengthMeters.toStringAsFixed(3)}m");
        }
        // Reset calibration window
        gpsDistanceAccumulated = 0.0;
        stepsAtLastGpsCalibration = currentSessionSteps;
      }
    } else {
      print("[TrackingState] First GPS fix in segment (accuracy=${newPosition.accuracy.toStringAsFixed(1)}m).");
    }

    lastPosition = newPosition;
    return delta;
  }

  int get currentActiveDurationSeconds {
    if (status == SessionStatus.active && lastActiveResumeTime != null) {
      return totalActiveDurationSeconds +
          DateTime.now().difference(lastActiveResumeTime!).inSeconds;
    }
    return totalActiveDurationSeconds;
  }

  int calculateActiveDurationAt(DateTime currentTime) {
    if (status == SessionStatus.active && lastActiveResumeTime != null) {
      return totalActiveDurationSeconds +
          currentTime.difference(lastActiveResumeTime!).inSeconds;
    }
    return totalActiveDurationSeconds;
  }
}
