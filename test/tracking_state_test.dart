import 'package:flutter_test/flutter_test.dart';
import 'package:step_tracker/services/tracking_state.dart';
import 'package:geolocator/geolocator.dart';

Position createMockPosition(double lat, double lon, {double accuracy = 1.0}) {
  return Position(
    latitude: lat,
    longitude: lon,
    timestamp: DateTime.now(),
    accuracy: accuracy,
    altitude: 1.0,
    heading: 0.0,
    speed: 0.0,
    speedAccuracy: 0.0,
    altitudeAccuracy: 0.0,
    headingAccuracy: 0.0,
  );
}

void main() {
  group('TrackingState — Step Counting (Delta Approach)', () {
    test('First step event anchors the sensor; no steps counted yet', () {
      final state = TrackingState();
      state.start(DateTime.now());

      // First event anchors lastSensorSteps — no steps counted
      state.processStepUpdate(1000);
      expect(state.currentSessionSteps, 0);
    });

    test('Counts correct delta between consecutive sensor readings', () {
      final state = TrackingState();
      state.start(DateTime.now());

      state.processStepUpdate(1000); // anchor
      state.processStepUpdate(1050); // +50
      expect(state.currentSessionSteps, 50);

      state.processStepUpdate(1075); // +25
      expect(state.currentSessionSteps, 75);
    });

    test('Steps taken during pause are NOT counted', () {
      final state = TrackingState();
      state.start(DateTime.now());

      state.processStepUpdate(1000); // anchor
      state.processStepUpdate(1050); // +50 → session = 50
      expect(state.currentSessionSteps, 50);

      // Pause at sensor=1050
      state.pause(DateTime.now(), 1050);

      // Sensor increments while paused — should NOT count
      state.processStepUpdate(1080);
      expect(state.currentSessionSteps, 50);

      // Resume re-anchors at sensor=1080, so paused steps are excluded
      state.resume(DateTime.now(), 1080);
      expect(state.currentSessionSteps, 50); // Still 50 right after resume

      // Walk 20 more steps after resume
      state.processStepUpdate(1100); // delta = 1100 - 1080 = +20
      expect(state.currentSessionSteps, 70);
    });

    test('Sensor reset (e.g. device reboot) handled gracefully — no freeze', () {
      final state = TrackingState();
      state.start(DateTime.now());

      state.processStepUpdate(5000); // anchor
      state.processStepUpdate(5050); // +50
      expect(state.currentSessionSteps, 50);

      // Simulate reboot: sensor resets to small value
      // delta = 10 - 5050 = -5040 (negative) → treated as delta = 10
      state.processStepUpdate(10);
      expect(state.currentSessionSteps, 60); // 50 + 10, NOT frozen

      state.processStepUpdate(25); // +15
      expect(state.currentSessionSteps, 75);
    });

    test('Absurd step bursts (> 200) are rejected as sensor noise', () {
      final state = TrackingState();
      state.start(DateTime.now());

      state.processStepUpdate(1000); // anchor
      state.processStepUpdate(1010); // +10
      expect(state.currentSessionSteps, 10);

      // Noisy burst of 500 — should be discarded
      state.processStepUpdate(1510);
      expect(state.currentSessionSteps, 10); // unchanged

      // Normal step after burst — anchored at 1510
      state.processStepUpdate(1512); // +2
      expect(state.currentSessionSteps, 12);
    });

    test('No steps counted when session is inactive', () {
      final state = TrackingState();
      // Never called start()
      state.processStepUpdate(1000);
      state.processStepUpdate(1100);
      expect(state.currentSessionSteps, 0);
    });

    test('No steps counted after session is stopped', () {
      final state = TrackingState();
      state.start(DateTime.now());
      state.processStepUpdate(1000); // anchor
      state.processStepUpdate(1020); // +20
      expect(state.currentSessionSteps, 20);

      state.stop(DateTime.now(), 1020);
      state.processStepUpdate(1030); // should be ignored
      expect(state.currentSessionSteps, 20);
    });
  });

  group('TrackingState — Duration Calculation', () {
    test('Duration rounds milliseconds, not truncates seconds', () {
      final state = TrackingState();
      final start = DateTime(2024, 1, 1, 10, 0, 0);
      state.start(start);

      // Walk for 59,900ms then pause
      final pauseTime = start.add(const Duration(milliseconds: 59900));
      state.pause(pauseTime, null);

      // With rounding: round(59900/1000) = 60s. Old truncation gave 59s.
      expect(state.totalActiveDurationSeconds, 60);
    });
  });

  group('TrackingState — GPS Calibration', () {
    test('No distance added from first GPS fix (baseline only)', () {
      final state = TrackingState();
      state.start(DateTime.now());

      state.processLocationUpdate(createMockPosition(0.0, 0.0));
      // Distance is step-based. GPS only calibrates stride length.
      expect(state.totalDistanceMeters, 0.0);
    });

    test('GPS fixes with poor accuracy are rejected', () {
      final state = TrackingState();
      state.start(DateTime.now());

      // accuracy=50m > kMinGpsAccuracyMeters (15m) — should be rejected
      state.processLocationUpdate(createMockPosition(0.0, 0.0, accuracy: 50.0));
      state.processLocationUpdate(createMockPosition(1.0, 0.0, accuracy: 50.0));

      // Stride stays at default — no calibration occurred
      expect(state.stepLengthMeters, kDefaultStepLengthMeters);
    });

    test('GPS does not add to totalDistanceMeters directly', () {
      final state = TrackingState();
      state.start(DateTime.now());

      // Even with large GPS distance, step count = 0 → totalDistance = 0
      state.processLocationUpdate(createMockPosition(0.0, 0.0));
      state.processLocationUpdate(createMockPosition(1.0, 0.0)); // ~111km GPS
      expect(state.totalDistanceMeters, 0.0);
    });

    test('GPS location updates are ignored while paused', () {
      final state = TrackingState();
      state.start(DateTime.now());
      state.pause(DateTime.now(), null);

      final result = state.processLocationUpdate(createMockPosition(0.0, 0.0));
      expect(result, 0.0);
      expect(state.lastPosition, isNull);
    });
  });
}
