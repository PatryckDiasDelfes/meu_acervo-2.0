import 'dart:async';

/// Encaminha relocations válidas para as métricas e persistência da sessão.
///
/// A página continua responsável por atualizar o notifier visual; este
/// coordenador cuida somente dos efeitos de atividade de leitura.
class EpubReaderReadingActivityCoordinator<T> {
  const EpubReaderReadingActivityCoordinator({
    required this.isMounted,
    required this.isApplyingDisplay,
    required this.isSpeaking,
    required this.stopAudio,
    required this.readProgress,
    required this.onProgressChanged,
    required this.savePosition,
  });

  final bool Function() isMounted;
  final bool Function() isApplyingDisplay;
  final bool Function() isSpeaking;
  final Future<void> Function() stopAudio;
  final double Function(T location) readProgress;
  final void Function(double progress) onProgressChanged;
  final Future<void> Function(T location) savePosition;

  void handle(T location) {
    if (!isMounted() || isApplyingDisplay()) return;

    if (isSpeaking()) {
      unawaited(stopAudio());
    }
    onProgressChanged(readProgress(location));
    unawaited(savePosition(location));
  }
}
