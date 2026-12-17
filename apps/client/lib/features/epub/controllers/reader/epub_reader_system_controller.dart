import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Centraliza integrações do leitor com recursos de sistema operacional.
///
/// A Page fornece o estado atual e callbacks da engine. Os efeitos de sistema
/// são injetáveis para permitir testes sem depender de canais nativos.
class EpubReaderSystemController {
  EpubReaderSystemController({
    required this.isWeb,
    required this.supportsImmersiveMode,
    required this.volumePageTurningEnabled,
    required this.isPaginated,
    required this.readerFailed,
    required this.onNextPage,
    required this.onPreviousPage,
    Future<void> Function(SystemUiMode mode)? setSystemUiMode,
    Future<void> Function(List<DeviceOrientation> orientations)?
        setPreferredOrientations,
  }) : _setSystemUiMode =
           setSystemUiMode ?? SystemChrome.setEnabledSystemUIMode,
       _setPreferredOrientations =
           setPreferredOrientations ?? SystemChrome.setPreferredOrientations;

  final bool isWeb;
  final bool supportsImmersiveMode;
  final bool Function() volumePageTurningEnabled;
  final bool Function() isPaginated;
  final bool Function() readerFailed;
  final VoidCallback onNextPage;
  final VoidCallback onPreviousPage;
  final Future<void> Function(SystemUiMode mode) _setSystemUiMode;
  final Future<void> Function(List<DeviceOrientation> orientations)
      _setPreferredOrientations;

  Future<void> handlePlatformCall(MethodCall call) async {
    if (call.method != 'volumeKey' ||
        !volumePageTurningEnabled() ||
        !isPaginated() ||
        readerFailed()) {
      return;
    }

    if (call.arguments == 'next') {
      onNextPage();
    } else if (call.arguments == 'previous') {
      onPreviousPage();
    }
  }

  Future<void> enterImmersiveMode() async {
    if (!isWeb && supportsImmersiveMode) {
      await _setSystemUiMode(SystemUiMode.immersiveSticky);
    }
  }

  Future<void> restoreSystemUi() async {
    if (!isWeb && supportsImmersiveMode) {
      await _setSystemUiMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> applyOrientation({
    required EpubReaderOrientationLock lock,
    required Orientation currentOrientation,
  }) async {
    if (isWeb) return;
    if (lock == EpubReaderOrientationLock.system) {
      await restoreOrientation();
      return;
    }

    await _setPreferredOrientations(
      currentOrientation == Orientation.portrait
          ? [DeviceOrientation.portraitUp]
          : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
  }

  Future<void> restoreOrientation() async {
    if (!isWeb) {
      await _setPreferredOrientations(DeviceOrientation.values);
    }
  }
}
