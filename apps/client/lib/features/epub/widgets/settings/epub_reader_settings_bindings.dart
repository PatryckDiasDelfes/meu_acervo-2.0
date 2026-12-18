import 'package:flutter/foundation.dart' show ValueChanged;

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Contrato de entrada da folha de configurações.
///
/// Os getters consultam o estado atual da página a cada reconstrução. Assim,
/// a folha não mantém uma cópia desatualizada das preferências do leitor.
class EpubReaderSettingsBindings {
  const EpubReaderSettingsBindings({
    required this.readPreferences,
    required this.readProfiles,
    required this.hasAccountDefaults,
    required this.fontFamilies,
    required this.readFontFamily,
    required this.supportsAndroidReaderControls,
    required this.isWeb,
    required this.readFailed,
    required this.readIsSpeaking,
    required this.readIsPaused,
    required this.previewPreferences,
    required this.updatePreferences,
    required this.saveReadingProfile,
    required this.renameReadingProfile,
    required this.deleteReadingProfile,
    required this.saveAccountDefaults,
    required this.applyAccountDefaults,
    required this.setOrientationLock,
    required this.chooseTtsVoice,
    required this.pauseTts,
    required this.resumeTts,
    required this.startOrStopTts,
    required this.previewApplicationBrightness,
    required this.setApplicationBrightness,
    required this.resetSettings,
  });

  final EpubReaderPreferences Function() readPreferences;
  final Map<String, String> Function() readProfiles;
  final bool Function() hasAccountDefaults;
  final Map<String, String> fontFamilies;
  final String Function() readFontFamily;
  final bool supportsAndroidReaderControls;
  final bool isWeb;
  final bool Function() readFailed;
  final bool Function() readIsSpeaking;
  final bool Function() readIsPaused;
  final ValueChanged<EpubReaderPreferences> previewPreferences;
  final Future<void> Function(EpubReaderPreferences) updatePreferences;
  final Future<void> Function() saveReadingProfile;
  final Future<void> Function(String) renameReadingProfile;
  final Future<void> Function(String) deleteReadingProfile;
  final Future<void> Function() saveAccountDefaults;
  final Future<void> Function() applyAccountDefaults;
  final Future<void> Function(EpubReaderOrientationLock) setOrientationLock;
  final Future<void> Function() chooseTtsVoice;
  final Future<void> Function() pauseTts;
  final Future<void> Function() resumeTts;
  final Future<void> Function() startOrStopTts;
  final ValueChanged<double> previewApplicationBrightness;
  final Future<void> Function(double) setApplicationBrightness;
  final Future<void> Function() resetSettings;

  EpubReaderPreferences get preferences => readPreferences();
  Map<String, String> get profiles => readProfiles();
  String get fontFamily => readFontFamily();
  bool get hasSavedAccountDefaults => hasAccountDefaults();
  bool get failed => readFailed();
  bool get isSpeaking => readIsSpeaking();
  bool get isPaused => readIsPaused();
}
