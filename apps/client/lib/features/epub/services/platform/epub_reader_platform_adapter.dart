import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

/// Isola recursos nativos opcionais do leitor.
///
/// Falhas de canal/plugin são tratadas como ausência de suporte: a leitura
/// continua disponível e as preferências persistidas não são descartadas.
class EpubReaderPlatformAdapter {
  EpubReaderPlatformAdapter({MethodChannel? channel, bool? supported})
    : _channel = channel ?? const MethodChannel('app.meuacervo/epub_reader'),
      _supported =
          supported ??
          (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final MethodChannel _channel;
  final bool _supported;
  bool _brightnessChanged = false;

  bool get supportsReaderControls => _supported;

  Future<void> syncVolumePageTurning({required bool enabled}) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('setVolumePageTurningEnabled', {
        'enabled': enabled,
      });
    } on PlatformException {
      // Builds Android antigos mantêm o comportamento padrão das teclas.
    } on MissingPluginException {
      // A ponte nativa não está disponível nesta instalação.
    }
  }

  Future<bool> applySavedBrightness({
    required bool active,
    required bool enabled,
    required double brightness,
  }) async {
    if (!_supported || !active || !enabled) return false;
    try {
      await _channel.invokeMethod<void>('setApplicationBrightness', {
        'brightness': brightness,
      });
      _brightnessChanged = true;
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<double?> currentBrightness() async {
    if (!_supported) return null;
    try {
      return await _channel.invokeMethod<double>('getApplicationBrightness');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> immersive(bool enabled) async {
    if (kIsWeb) return;
    await SystemChrome.setEnabledSystemUIMode(
      enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('setReaderImmersive', {
        'enabled': enabled,
      });
    } on PlatformException {
      // The Flutter system UI mode remains active.
    } on MissingPluginException {
      // Older Android installations use the Flutter system UI mode.
    }
  }

  Future<bool> setBrightness(double value) async {
    if (!_supported) return false;
    try {
      await _channel.invokeMethod<void>('setApplicationBrightness', {
        'brightness': value,
      });
      _brightnessChanged = true;
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> resetBrightness() async {
    if (!_supported || !_brightnessChanged) return;
    try {
      await _channel.invokeMethod<void>('resetApplicationBrightness');
    } on PlatformException {
      // A Activity também restaura o valor original ao ser destruída.
    } on MissingPluginException {
      // Não há ponte nativa disponível.
    } finally {
      _brightnessChanged = false;
    }
  }
}
