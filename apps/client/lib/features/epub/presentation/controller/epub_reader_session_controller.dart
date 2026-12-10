import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

/// Mantém métricas temporais da sessão sem depender do ciclo de vida da página.
class EpubReaderSessionController {
  EpubReaderSessionController({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  DateTime? _startedAt;
  double? _startProgress;
  double? _lastProgress;

  void onRelocated(EpubLocation location) {
    final progress = location.progress;
    final previous = _lastProgress;
    if (previous != null && progress < previous) {
      _startedAt = _clock();
      _startProgress = progress;
    } else {
      _startedAt ??= _clock();
      _startProgress ??= progress;
    }
    _lastProgress = progress;
  }

  String? estimatedRemainingLabel(double? currentProgress) {
    final current = currentProgress;
    final startedAt = _startedAt;
    final startProgress = _startProgress;
    if (current == null || startedAt == null || startProgress == null) {
      return null;
    }

    final advanced = current - startProgress;
    final elapsed = _clock().difference(startedAt);
    if (advanced < 0.002 || elapsed.inSeconds < 30 || current >= 1) {
      return null;
    }

    final remainingSeconds =
        (elapsed.inSeconds * (1 - current) / advanced).round();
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
    _startedAt = null;
    _startProgress = null;
    _lastProgress = null;
  }
}
