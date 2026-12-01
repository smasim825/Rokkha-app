import 'dart:async';
import 'dart:math' show sqrt;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Foreground accelerometer shake detector modeled after Sentinel's shake-to-SOS logic.
class ShakeSosService {
  ShakeSosService({
    this.threshold = 15.0,
    this.debounceMs = 300,
    this.windowMs = 3000,
    this.shakesNeeded = 3,
  });

  /// Minimum magnitude delta (m/s²) required to count a shake.
  final double threshold;

  /// Minimum time (ms) between two counted shakes.
  final int debounceMs;

  /// Rolling time window (ms) within which [shakesNeeded] shakes must occur.
  final int windowMs;

  /// Number of qualifying shakes required to trigger SOS countdown.
  final int shakesNeeded;

  StreamSubscription<AccelerometerEvent>? _subscription;
  double _lastMagnitude = 0.0;
  int _lastShakeTimeMs = 0;
  final List<int> _shakeTimestamps = [];

  bool get isListening => _subscription != null;
  int get currentShakeCount => _shakeTimestamps.length;

  /// Processes a single accelerometer sample. Returns `true` when [shakesNeeded]
  /// qualifying shakes occur within [windowMs].
  bool processAcceleration(
    double x,
    double y,
    double z, {
    int? nowMs,
  }) {
    final double mag = sqrt(x * x + y * y + z * z);
    final double delta = (mag - _lastMagnitude).abs();
    _lastMagnitude = mag;

    if (delta < threshold) return false;

    final int now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (now - _lastShakeTimeMs < debounceMs) return false;
    _lastShakeTimeMs = now;

    _shakeTimestamps.removeWhere((t) => now - t >= windowMs);
    _shakeTimestamps.add(now);

    if (_shakeTimestamps.length >= shakesNeeded) {
      _shakeTimestamps.clear();
      return true;
    }
    return false;
  }

  /// Starts listening to device accelerometer events if not already listening.
  void startListening(VoidCallback onShakeDetected) {
    if (_subscription != null) return;
    try {
      _subscription = accelerometerEventStream().listen(
        (event) {
          if (processAcceleration(event.x, event.y, event.z)) {
            onShakeDetected();
          }
        },
        onError: (Object error) {
          debugPrint('ShakeSosService sensor error: $error');
          stopListening();
        },
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('ShakeSosService unavailable on this device: $e');
      _subscription = null;
    }
  }

  /// Stops accelerometer listening and clears shake detection state.
  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
    reset();
  }

  /// Resets rolling shake timestamps and magnitude state.
  void reset() {
    _lastMagnitude = 0.0;
    _lastShakeTimeMs = 0;
    _shakeTimestamps.clear();
  }
}
