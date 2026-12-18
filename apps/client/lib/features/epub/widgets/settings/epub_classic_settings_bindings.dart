import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../controllers/reader/epub_classic_reader_session.dart';
import '../../controllers/reader/epub_reader_display_controller.dart';
import 'epub_reader_settings_sheet.dart';

EpubReaderSettingsBindings classicSettingsBindings(
  EpubClassicReaderSession session,
  bool Function() failed,
) => EpubReaderSettingsBindings(
  readPreferences: () => session.readerController.preferences,
  readProfiles: session.readerController.readProfiles,
  hasAccountDefaults: () => session.hasAccountDefaults,
  fontFamilies: EpubReaderDisplayController.fontFamilies,
  readFontFamily: () => session.displayController.fontFamily,
  supportsAndroidReaderControls: session.supportsAndroid,
  isWeb: kIsWeb,
  readFailed: () => failed(),
  readIsSpeaking: () => session.audioController.isSpeaking,
  readIsPaused: () => session.audioController.isPaused,
  previewPreferences: session.preferencesCoordinator.preview,
  updatePreferences: session.preferencesCoordinator.update,
  saveReadingProfile: session.profileActionsController.saveReadingProfile,
  renameReadingProfile: session.profileActionsController.renameReadingProfile,
  deleteReadingProfile: session.profileActionsController.deleteReadingProfile,
  saveAccountDefaults: session.profileActionsController.saveAccountDefaults,
  applyAccountDefaults: session.profileActionsController.applyAccountDefaults,
  setOrientationLock: session.preferencesCoordinator.setOrientationLock,
  chooseTtsVoice: session.audioActionsController.chooseVoiceForReader,
  pauseTts: session.audioActionsController.pause,
  resumeTts: session.audioActionsController.resume,
  startOrStopTts: session.audioActionsController.toggle,
  previewApplicationBrightness: (value) {
    session.preferencesCoordinator.preview(
      session.readerController.preferences.copyWith(
        screenBrightness: value,
        screenBrightnessEnabled: true,
      ),
    );
    unawaited(session.platformAdapter.setBrightness(value).then<void>((_) {}));
  },
  setApplicationBrightness: session.displayController.setApplicationBrightness,
  resetSettings: session.preferencesCoordinator.reset,
);
