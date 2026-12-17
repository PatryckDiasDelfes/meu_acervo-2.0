import 'dart:async';

/// Owns reader activity state and the optional minute clock used by the footer.
class EpubReaderLifecycleController {
  EpubReaderLifecycleController({
    DateTime Function()? clock,
    required void Function() onClockChanged,
  }) : _clock = clock ?? DateTime.now,
       _onClockChanged = onClockChanged;

  final DateTime Function() _clock;
  final void Function() _onClockChanged;

  bool isActive = true;
  bool get isClockRunning => _clockTimer != null;
  DateTime clockNow = DateTime.now();
  Timer? _clockTimer;
  bool _disposed = false;

  void setActive(bool active, {required bool showClock}) {
    if (_disposed || isActive == active) return;
    isActive = active;
    syncClock(showClock: showClock);
  }

  void syncClock({required bool showClock}) {
    if (_disposed) return;
    if (!isActive || !showClock) {
      _clockTimer?.cancel();
      _clockTimer = null;
      return;
    }
    if (_clockTimer != null) return;
    clockNow = _clock();
    _onClockChanged();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_disposed || !isActive) return;
      clockNow = _clock();
      _onClockChanged();
    });
  }

  void dispose() {
    _disposed = true;
    _clockTimer?.cancel();
    _clockTimer = null;
  }
}
