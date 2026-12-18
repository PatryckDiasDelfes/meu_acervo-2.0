import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_lifecycle_controller.dart';

/// Orchestrates reader side effects when the application changes lifecycle.
class EpubReaderLifecycleCoordinator {
  EpubReaderLifecycleCoordinator({
    required this.isActive,
    required this.setActive,
    required this.showClock,
    required this.setSessionActive,
    required this.syncVolumePageTurning,
    required this.enterImmersiveMode,
    required this.applySavedBrightness,
    required this.flushPosition,
    required this.stopAudio,
    required this.resetApplicationBrightness,
    required this.restoreSystemUi,
    required this.disposeReader,
    required this.clearPlatformHandler,
    required this.restoreOrientationOnDispose,
    required this.restoreOrientation,
  });

  final bool Function() isActive;
  final void Function(bool active, {required bool showClock}) setActive;
  final bool Function() showClock;
  final void Function(bool active) setSessionActive;
  final Future<void> Function() syncVolumePageTurning;
  final Future<void> Function() enterImmersiveMode;
  final Future<void> Function() applySavedBrightness;
  final Future<void> Function() flushPosition;
  final void Function() stopAudio;
  final Future<void> Function() resetApplicationBrightness;
  final Future<void> Function() restoreSystemUi;
  final Future<void> Function() disposeReader;
  final void Function() clearPlatformHandler;
  final bool Function() restoreOrientationOnDispose;
  final Future<void> Function() restoreOrientation;

  void handle(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (isActive() == active) return;

    setActive(active, showClock: showClock());
    setSessionActive(active);
    unawaited(syncVolumePageTurning());

    if (active) {
      unawaited(enterImmersiveMode());
      unawaited(applySavedBrightness());
      return;
    }

    unawaited(flushPosition());
    stopAudio();
    unawaited(resetApplicationBrightness());
  }

  void dispose() {
    unawaited(restoreSystemUi());
    unawaited(disposeReader());
    stopAudio();
    clearPlatformHandler();
    unawaited(syncVolumePageTurning());
    unawaited(resetApplicationBrightness());
    if (restoreOrientationOnDispose()) {
      unawaited(restoreOrientation());
    }
  }
}
