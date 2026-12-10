/// Mantém métricas temporais da sessão sem depender do ciclo de vida da página.
class EpubReaderSessionController {
  EpubReaderSessionController({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  DateTime? _activeSince;
  Duration _elapsedActive = Duration.zero;
  bool _isActive = true;
  double? _startProgress;
  double? _lastProgress;

  void setActive(bool active) {
    if (_isActive == active) return;
    final now = _clock();
    if (!active && _activeSince != null) {
      _elapsedActive += now.difference(_activeSince!);
      _activeSince = null;
    } else if (active && _startProgress != null) {
      _activeSince = now;
    }
    _isActive = active;
  }

  void onProgressChanged(double progress) {
    if (!progress.isFinite) return;
    progress = progress.clamp(0.0, 1.0).toDouble();
    final previous = _lastProgress;
    if (previous != null && progress < previous) {
      _elapsedActive = Duration.zero;
      _activeSince = _isActive ? _clock() : null;
      _startProgress = progress;
    } else {
      _activeSince ??= _isActive ? _clock() : null;
      _startProgress ??= progress;
    }
    _lastProgress = progress;
  }

  String? estimatedRemainingLabel(double? currentProgress) {
    final current = currentProgress;
    final activeSince = _activeSince;
    final startProgress = _startProgress;
    if (current == null || !current.isFinite || startProgress == null) {
      return null;
    }
    final normalizedProgress = current.clamp(0.0, 1.0).toDouble();

    final advanced = normalizedProgress - startProgress;
    final elapsed =
        _elapsedActive +
        (activeSince == null
            ? Duration.zero
            : _clock().difference(activeSince));
    if (advanced < 0.002 || elapsed.inSeconds < 30 || normalizedProgress >= 1) {
      return null;
    }

    final remainingSeconds =
        (elapsed.inSeconds * (1 - normalizedProgress) / advanced)
        .round();
    if (remainingSeconds <= 0 || remainingSeconds > 60 * 60 * 24 * 30) {
      return null;
    }

    final duration = Duration(seconds: remainingSeconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) return '~${hours}h ${minutes}min restantes';
    return '~${duration.inMinutes} min restantes';
  }

  void reset() {
    _activeSince = null;
    _elapsedActive = Duration.zero;
    _startProgress = null;
    _lastProgress = null;
  }
}
