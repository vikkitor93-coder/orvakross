import 'package:flutter/foundation.dart';

/// Number of version-line taps that open the hidden developer screen.
const int kDevUnlockTaps = 7;

/// Developer tools exist only outside release builds.
bool get devToolsAvailable => !kReleaseMode;

/// Counts taps on the version line. Seven taps open the developer screen.
class DevUnlock {
  int _taps = 0;

  int get taps => _taps;

  /// Returns true when this tap completes the unlock sequence.
  bool tap() {
    if (!devToolsAvailable) return false;
    _taps++;
    if (_taps >= kDevUnlockTaps) {
      _taps = 0;
      return true;
    }
    return false;
  }

  void reset() => _taps = 0;
}
