import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Coordinates preference previews, persistence and side effects for a reader
/// session. UI widgets remain responsible for collecting user input.
class EpubReaderPreferencesCoordinator {
  EpubReaderPreferencesCoordinator({
    required this.readPreferences,
    required this.previewDisplay,
    required this.updateDisplay,
    required this.syncClock,
    required this.isSpeaking,
    required this.updateSpeechRate,
    required this.isMounted,
    required this.isWeb,
    required this.currentOrientation,
    required this.applyOrientation,
    required this.resetDisplaySettings,
    required this.restoreOrientation,
  });

  final EpubReaderPreferences Function() readPreferences;
  final void Function(EpubReaderPreferences) previewDisplay;
  final Future<void> Function(EpubReaderPreferences) updateDisplay;
  final void Function({required bool showClock}) syncClock;
  final bool Function() isSpeaking;
  final Future<void> Function(double rate) updateSpeechRate;
  final bool Function() isMounted;
  final bool isWeb;
  final Orientation Function() currentOrientation;
  final Future<void> Function(
    EpubReaderOrientationLock lock,
    Orientation orientation,
  )
  applyOrientation;
  final Future<void> Function() resetDisplaySettings;
  final Future<void> Function() restoreOrientation;

  void preview(EpubReaderPreferences next) {
    if (!isMounted()) return;
    final speechRateChanged = next.speechRate != readPreferences().speechRate;
    previewDisplay(next);
    syncClock(showClock: next.showClock);
    if (speechRateChanged && isSpeaking()) {
      unawaited(updateSpeechRate(next.speechRate));
    }
  }

  Future<void> update(EpubReaderPreferences next) async {
    if (!isMounted()) return;
    final speechRateChanged = next.speechRate != readPreferences().speechRate;
    if (speechRateChanged && isSpeaking()) {
      unawaited(updateSpeechRate(next.speechRate));
    }
    await updateDisplay(next);
    syncClock(showClock: next.showClock);
  }

  Future<void> setOrientationLock(EpubReaderOrientationLock lock) async {
    if (isWeb || !isMounted()) return;
    final orientation = currentOrientation();
    await update(readPreferences().copyWith(orientationLock: lock));
    if (!isMounted()) return;
    await applyOrientation(lock, orientation);
  }

  Future<void> reset() async {
    await resetDisplaySettings();
    await restoreOrientation();
  }
}
