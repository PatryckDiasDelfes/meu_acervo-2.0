import 'dart:convert';

/// Preferências persistidas do leitor EPUB.
///
/// O modelo não depende da engine. A camada de apresentação deve traduzir
/// somente as propriedades que a engine/plataforma realmente suporta.
enum EpubReaderTheme { light, sepia, green, dark, amoled }

enum EpubReaderAlignment { left, justify }

enum EpubReaderFlow { paginated, scrolled }

enum EpubReaderOrientationLock { system, current }

enum EpubReaderPreset { compact, standard, large, lowVision, custom }

enum EpubReaderProgressDisplay { location, timeRemaining, hidden }

class EpubReaderCustomTheme {
  const EpubReaderCustomTheme({
    required this.id,
    required this.name,
    required this.preferences,
  });

  final String id;
  final String name;
  final EpubReaderPreferences preferences;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'preferences': preferences.copyWith(customThemes: const []).toJson(),
  };

  factory EpubReaderCustomTheme.fromJson(Map<String, dynamic> json) {
    final raw = json['preferences'];
    return EpubReaderCustomTheme(
      id: json['id'] is String ? json['id'] as String : '',
      name: json['name'] is String ? json['name'] as String : '',
      preferences: EpubReaderPreferences.fromJson(
        raw is Map ? Map<String, dynamic>.from(raw) : const {},
      ),
    );
  }
}

/// Estado completo e versionado das preferências do leitor.
///
/// [fromJson] aceita também o formato legado da PR #13 (fontSize, theme,
/// alignment etc.), para que a migração não exija apagar preferências antigas.
class EpubReaderPreferences {
  const EpubReaderPreferences({
    this.schemaVersion = currentSchemaVersion,
    this.fontFamily = 'Georgia',
    this.fontSize = 18,
    this.lineHeight = 1.6,
    this.paragraphSpacing = 0.8,
    this.pageMargin = 8,
    this.verticalPageMargin = 12,
    this.theme = EpubReaderTheme.light,
    this.alignment = EpubReaderAlignment.left,
    this.flow = EpubReaderFlow.paginated,
    this.orientationLock = EpubReaderOrientationLock.system,
    this.preset = EpubReaderPreset.standard,
    this.useSystemTheme = false,
    this.respectPublisherStyles = false,
    this.pageAnimation = false,
    this.rulerEnabled = false,
    this.rulerColor = '#F5D76E',
    this.rulerOpacity = 0.28,
    this.rulerHeight = 44,
    this.progressDisplay = EpubReaderProgressDisplay.location,
    this.showClock = false,
    this.volumePageTurning = false,
    this.screenBrightness = 0.5,
    this.screenBrightnessEnabled = false,
    this.speechRate = 0.48,
    this.ttsVoiceName,
    this.ttsVoiceLocale,
    this.annotationSelectionMenu = true,
    this.highlightColor = 0xFFFFD54F,
    this.customThemes = const [],
  });

  static const currentSchemaVersion = 2;

  final int schemaVersion;
  final String fontFamily;
  final int fontSize;
  final double lineHeight;
  final double paragraphSpacing;
  final double pageMargin;
  final double verticalPageMargin;
  final EpubReaderTheme theme;
  final EpubReaderAlignment alignment;
  final EpubReaderFlow flow;
  final EpubReaderOrientationLock orientationLock;
  final EpubReaderPreset preset;
  final bool useSystemTheme;
  final bool respectPublisherStyles;
  final bool pageAnimation;
  final bool rulerEnabled;
  final String rulerColor;
  final double rulerOpacity;
  final double rulerHeight;
  final EpubReaderProgressDisplay progressDisplay;
  final bool showClock;
  final bool volumePageTurning;
  final double screenBrightness;
  final bool screenBrightnessEnabled;
  final double speechRate;
  final String? ttsVoiceName;
  final String? ttsVoiceLocale;
  final bool annotationSelectionMenu;
  final int highlightColor;
  final List<EpubReaderCustomTheme> customThemes;

  EpubReaderPreferences copyWith({
    int? schemaVersion,
    String? fontFamily,
    int? fontSize,
    double? lineHeight,
    double? paragraphSpacing,
    double? pageMargin,
    double? verticalPageMargin,
    EpubReaderTheme? theme,
    EpubReaderAlignment? alignment,
    EpubReaderFlow? flow,
    EpubReaderOrientationLock? orientationLock,
    EpubReaderPreset? preset,
    bool? useSystemTheme,
    bool? respectPublisherStyles,
    bool? pageAnimation,
    bool? rulerEnabled,
    String? rulerColor,
    double? rulerOpacity,
    double? rulerHeight,
    EpubReaderProgressDisplay? progressDisplay,
    bool? showClock,
    bool? volumePageTurning,
    double? screenBrightness,
    bool? screenBrightnessEnabled,
    double? speechRate,
    String? ttsVoiceName,
    String? ttsVoiceLocale,
    bool clearTtsVoice = false,
    bool? annotationSelectionMenu,
    int? highlightColor,
    List<EpubReaderCustomTheme>? customThemes,
  }) => EpubReaderPreferences(
    schemaVersion: schemaVersion ?? this.schemaVersion,
    fontFamily: fontFamily ?? this.fontFamily,
    fontSize: fontSize ?? this.fontSize,
    lineHeight: lineHeight ?? this.lineHeight,
    paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    pageMargin: pageMargin ?? this.pageMargin,
    verticalPageMargin: verticalPageMargin ?? this.verticalPageMargin,
    theme: theme ?? this.theme,
    alignment: alignment ?? this.alignment,
    flow: flow ?? this.flow,
    orientationLock: orientationLock ?? this.orientationLock,
    preset: preset ?? this.preset,
    useSystemTheme: useSystemTheme ?? this.useSystemTheme,
    respectPublisherStyles:
        respectPublisherStyles ?? this.respectPublisherStyles,
    pageAnimation: pageAnimation ?? this.pageAnimation,
    rulerEnabled: rulerEnabled ?? this.rulerEnabled,
    rulerColor: rulerColor ?? this.rulerColor,
    rulerOpacity: rulerOpacity ?? this.rulerOpacity,
    rulerHeight: rulerHeight ?? this.rulerHeight,
    progressDisplay: progressDisplay ?? this.progressDisplay,
    showClock: showClock ?? this.showClock,
    volumePageTurning: volumePageTurning ?? this.volumePageTurning,
    screenBrightness: screenBrightness ?? this.screenBrightness,
    screenBrightnessEnabled:
        screenBrightnessEnabled ?? this.screenBrightnessEnabled,
    speechRate: speechRate ?? this.speechRate,
    ttsVoiceName: clearTtsVoice ? null : (ttsVoiceName ?? this.ttsVoiceName),
    ttsVoiceLocale: clearTtsVoice
        ? null
        : (ttsVoiceLocale ?? this.ttsVoiceLocale),
    annotationSelectionMenu:
        annotationSelectionMenu ?? this.annotationSelectionMenu,
    highlightColor: highlightColor ?? this.highlightColor,
    customThemes: customThemes ?? this.customThemes,
  );

  /// Applies the visual reading profile while preserving independent
  /// reader settings (TTS, accessibility, ruler, clock and saved profiles).
  EpubReaderPreferences withReadingAppearance(
    EpubReaderPreferences appearance,
  ) => copyWith(
    fontSize: appearance.fontSize,
    fontFamily: appearance.fontFamily,
    lineHeight: appearance.lineHeight,
    paragraphSpacing: appearance.paragraphSpacing,
    pageMargin: appearance.pageMargin,
    verticalPageMargin: appearance.verticalPageMargin,
    theme: appearance.theme,
    alignment: appearance.alignment,
    flow: appearance.flow,
    useSystemTheme: appearance.useSystemTheme,
    respectPublisherStyles: appearance.respectPublisherStyles,
    preset: appearance.preset,
  );

  /// Applies only the typography/layout values of a preset, preserving
  /// independent accessibility and navigation preferences.
  EpubReaderPreferences applyPreset(EpubReaderPreset selectedPreset) {
    final values = presetFor(selectedPreset);
    return copyWith(
      fontSize: values.fontSize,
      lineHeight: values.lineHeight,
      paragraphSpacing: values.paragraphSpacing,
      pageMargin: values.pageMargin,
      theme: selectedPreset == EpubReaderPreset.lowVision
          ? EpubReaderTheme.dark
          : theme,
      respectPublisherStyles: false,
      preset: selectedPreset,
    );
  }

  static EpubReaderPreferences presetFor(EpubReaderPreset preset) {
    switch (preset) {
      case EpubReaderPreset.compact:
        return const EpubReaderPreferences(
          preset: EpubReaderPreset.compact,
          fontSize: 16,
          lineHeight: 1.35,
          paragraphSpacing: 0.45,
          pageMargin: 4,
        );
      case EpubReaderPreset.standard:
        return const EpubReaderPreferences();
      case EpubReaderPreset.large:
        return const EpubReaderPreferences(
          preset: EpubReaderPreset.large,
          fontSize: 22,
          lineHeight: 1.75,
          paragraphSpacing: 1.0,
          pageMargin: 12,
        );
      case EpubReaderPreset.lowVision:
        return const EpubReaderPreferences(
          preset: EpubReaderPreset.lowVision,
          fontSize: 28,
          lineHeight: 1.9,
          paragraphSpacing: 1.2,
          pageMargin: 16,
          theme: EpubReaderTheme.dark,
        );
      case EpubReaderPreset.custom:
        return const EpubReaderPreferences(preset: EpubReaderPreset.custom);
    }
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': currentSchemaVersion,
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'lineHeight': lineHeight,
    'paragraphSpacing': paragraphSpacing,
    'pageMargin': pageMargin,
    'verticalPageMargin': verticalPageMargin,
    'theme': theme.name,
    'alignment': alignment.name,
    'flow': flow.name,
    'orientationLock': orientationLock.name,
    'preset': preset.name,
    'useSystemTheme': useSystemTheme,
    'respectPublisherStyles': respectPublisherStyles,
    'pageAnimation': pageAnimation,
    'rulerEnabled': rulerEnabled,
    'rulerColor': rulerColor,
    'rulerOpacity': rulerOpacity,
    'rulerHeight': rulerHeight,
    'progressDisplay': progressDisplay.name,
    'showClock': showClock,
    'volumePageTurning': volumePageTurning,
    'screenBrightness': screenBrightness,
    'screenBrightnessEnabled': screenBrightnessEnabled,
    'speechRate': speechRate,
    'ttsVoiceName': ttsVoiceName,
    'ttsVoiceLocale': ttsVoiceLocale,
    'annotationSelectionMenu': annotationSelectionMenu,
    'highlightColor': highlightColor,
    'customThemes': customThemes.map((theme) => theme.toJson()).toList(),
  };

  String encode() => jsonEncode(toJson());

  factory EpubReaderPreferences.decode(String source) =>
      EpubReaderPreferences.fromJson(
        Map<String, dynamic>.from(jsonDecode(source) as Map),
      );

  factory EpubReaderPreferences.fromJson(Map<String, dynamic> json) {
    T enumValue<T extends Enum>(List<T> values, Object? value, T fallback) {
      for (final item in values) {
        if (item.name == value) return item;
      }
      return fallback;
    }

    num numberValue(String key, num fallback) {
      final value = json[key];
      return value is num ? value : fallback;
    }

    String stringValue(String key, String fallback) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value : fallback;
    }

    bool boolValue(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    final rawThemes = json['customThemes'];
    final customThemes = rawThemes is List
        ? rawThemes
              .whereType<Map>()
              .map(
                (item) => EpubReaderCustomTheme.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : <EpubReaderCustomTheme>[];
    return EpubReaderPreferences(
      schemaVersion: currentSchemaVersion,
      fontFamily: stringValue('fontFamily', 'Georgia'),
      fontSize: numberValue('fontSize', 18).round().clamp(14, 40).toInt(),
      lineHeight: numberValue(
        'lineHeight',
        1.6,
      ).toDouble().clamp(1.0, 2.5).toDouble(),
      paragraphSpacing: numberValue(
        'paragraphSpacing',
        0.8,
      ).toDouble().clamp(0.0, 3.0).toDouble(),
      pageMargin: numberValue(
        'pageMargin',
        8,
      ).toDouble().clamp(0.0, 40.0).toDouble(),
      verticalPageMargin: numberValue(
        'verticalPageMargin',
        12,
      ).toDouble().clamp(0.0, 32.0).toDouble(),
      theme: enumValue(
        EpubReaderTheme.values,
        json['theme'],
        EpubReaderTheme.light,
      ),
      alignment: enumValue(
        EpubReaderAlignment.values,
        json['alignment'],
        EpubReaderAlignment.left,
      ),
      flow: enumValue(
        EpubReaderFlow.values,
        json['flow'],
        EpubReaderFlow.paginated,
      ),
      orientationLock: enumValue(
        EpubReaderOrientationLock.values,
        json['orientationLock'],
        EpubReaderOrientationLock.system,
      ),
      preset: enumValue(
        EpubReaderPreset.values,
        json['preset'],
        EpubReaderPreset.standard,
      ),
      useSystemTheme: boolValue('useSystemTheme', false),
      respectPublisherStyles: boolValue('respectPublisherStyles', false),
      pageAnimation: boolValue('pageAnimation', false),
      rulerEnabled: boolValue('rulerEnabled', false),
      rulerColor: stringValue('rulerColor', '#F5D76E'),
      rulerOpacity: numberValue(
        'rulerOpacity',
        0.28,
      ).toDouble().clamp(0.0, 1.0).toDouble(),
      rulerHeight: numberValue(
        'rulerHeight',
        44,
      ).toDouble().clamp(16.0, 120.0).toDouble(),
      progressDisplay: enumValue(
        EpubReaderProgressDisplay.values,
        json['progressDisplay'],
        EpubReaderProgressDisplay.location,
      ),
      showClock: boolValue('showClock', false),
      volumePageTurning: boolValue('volumePageTurning', false),
      screenBrightness: numberValue(
        'screenBrightness',
        0.5,
      ).toDouble().clamp(0.0, 1.0).toDouble(),
      screenBrightnessEnabled: boolValue('screenBrightnessEnabled', false),
      speechRate: numberValue(
        'speechRate',
        0.48,
      ).toDouble().clamp(0.25, 1.0).toDouble(),
      ttsVoiceName: json['ttsVoiceName'] is String
          ? json['ttsVoiceName'] as String
          : null,
      ttsVoiceLocale: json['ttsVoiceLocale'] is String
          ? json['ttsVoiceLocale'] as String
          : null,
      annotationSelectionMenu: boolValue('annotationSelectionMenu', true),
      highlightColor: numberValue(
        'highlightColor',
        0xFFFFD54F,
      ).round().clamp(0, 0xFFFFFFFF).toInt(),
      customThemes: customThemes,
    );
  }
}
