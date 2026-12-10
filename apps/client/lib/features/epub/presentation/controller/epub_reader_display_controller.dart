import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_controller.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_platform_adapter.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_theme_resolver.dart';

/// Estado e aplicação das preferências visuais e de plataforma do leitor.
class EpubReaderDisplayController {
  EpubReaderDisplayController({
    required this.reader,
    required this.platform,
    required this.isMounted,
    required this.isActive,
    required this.isViewerReady,
    required this.currentLocation,
    required this.initialCfi,
    required this.systemBrightness,
    required this.onChanged,
  });

  final EpubReaderController reader;
  final EpubReaderPlatformAdapter platform;
  final bool Function() isMounted;
  final bool Function() isActive;
  final bool Function() isViewerReady;
  final EpubLocation? Function() currentLocation;
  final String? Function() initialCfi;
  final Brightness Function() systemBrightness;
  final VoidCallback onChanged;

  static const fontFamilies = <String, String>{
    'Georgia': 'Georgia, serif',
    'Literata': 'Literata, Georgia, serif',
    'Palatino': 'Palatino, "Palatino Linotype", serif',
    'Times New Roman': '"Times New Roman", serif',
    'Arial': 'Arial, sans-serif',
    'Verdana': 'Verdana, sans-serif',
    'Roboto': 'Roboto, Arial, sans-serif',
    'Monospace': 'monospace',
  };

  static const _themeResolver = EpubReaderThemeResolver();

  bool _settingsLoaded = false;

  bool get isApplyingDisplay => _applyingDisplay;
  bool _applyingDisplay = false;
  bool _displayPending = false;
  int fontSize = 18;
  double lineHeight = 1.6;
  double paragraphSpacing = 0.8;
  double pageMargin = 8;
  double verticalPageMargin = 12;
  String fontFamily = 'Georgia';
  String readingTheme = 'light';
  String alignment = 'left';

  Future<void> loadSettings() async {
    if (_settingsLoaded) return;
    reader.preferences = await reader.loadPreferences();
    if (!isMounted()) return;

    final preferences = reader.preferences;
    fontSize = preferences.fontSize.clamp(14, 40).toInt();
    lineHeight = preferences.lineHeight.clamp(1.0, 2.5).toDouble();
    paragraphSpacing = preferences.paragraphSpacing.clamp(0, 3).toDouble();
    pageMargin = preferences.pageMargin.clamp(0, 40).toDouble();
    verticalPageMargin = preferences.verticalPageMargin
        .clamp(0, 32)
        .toDouble();
    fontFamily = fontFamilies.containsKey(preferences.fontFamily)
        ? preferences.fontFamily
        : 'Georgia';
    readingTheme = preferences.theme.name;
    alignment = preferences.alignment.name;
    _settingsLoaded = true;
    onChanged();

    unawaited(applyDisplaySettings());
    await syncVolumePageTurning();
    await applySavedBrightness();
  }

  Future<void> updatePreferences(EpubReaderPreferences next) async {
    if (!isMounted()) return;
    reader.preferences = next;
    fontSize = next.fontSize.clamp(14, 40).toInt();
    lineHeight = next.lineHeight;
    paragraphSpacing = next.paragraphSpacing;
    pageMargin = next.pageMargin;
    verticalPageMargin = next.verticalPageMargin;
    fontFamily = fontFamilies.containsKey(next.fontFamily)
        ? next.fontFamily
        : 'Georgia';
    readingTheme = next.theme.name;
    alignment = next.alignment.name;
    onChanged();

    unawaited(applyDisplaySettings());
    await reader.persistPreferences(next);
    await syncVolumePageTurning();
  }

  Future<void> syncVolumePageTurning() =>
      platform.syncVolumePageTurning(
        enabled: isMounted() &&
            isActive() &&
            reader.preferences.volumePageTurning &&
            reader.preferences.flow == EpubReaderFlow.paginated,
      );

  Future<void> applySavedBrightness() => platform.applySavedBrightness(
    active: isActive(),
    enabled: reader.preferences.screenBrightnessEnabled,
    brightness: reader.preferences.screenBrightness,
  );

  Future<void> resetApplicationBrightness() => platform.resetBrightness();

  Future<bool> setApplicationBrightness(double value) async {
    final applied = await platform.setBrightness(value);
    if (applied && isMounted()) {
      await updatePreferences(
        reader.preferences.copyWith(
          screenBrightness: value,
          screenBrightnessEnabled: true,
        ),
      );
    }
    return applied;
  }

  Color backgroundColor(Brightness brightness) =>
      _themeResolver.backgroundColor(
        preferences: reader.preferences,
        systemBrightness: brightness,
      );

  Color foregroundColor(Brightness brightness) =>
      _themeResolver.foregroundColor(
        preferences: reader.preferences,
        systemBrightness: brightness,
      );

  EpubTheme buildTheme(Brightness brightness) => _themeResolver.build(
    preferences: reader.preferences,
    systemBrightness: brightness,
    fontFamilies: fontFamilies,
  );

  Future<void> applyDisplaySettings() async {
    if (!_settingsLoaded || !isViewerReady() || !isMounted()) return;
    _displayPending = true;
    if (_applyingDisplay) return;

    _applyingDisplay = true;
    final anchor = currentLocation()?.startCfi ?? initialCfi();
    try {
      while (_displayPending && isMounted()) {
        _displayPending = false;
        final flow = reader.preferences.flow == EpubReaderFlow.scrolled
            ? EpubFlow.scrolled
            : EpubFlow.paginated;
        final theme = buildTheme(systemBrightness());
        await reader.engine.setFlow(flow: flow);
        if (!isMounted()) return;
        await reader.engine.setFontSize(fontSize: fontSize.toDouble());
        if (!isMounted()) return;
        await reader.engine.updateTheme(theme: theme);
      }
      if (isMounted() && anchor != null && anchor.isNotEmpty) {
        reader.engine.display(cfi: anchor);
      }
    } catch (error, stack) {
      debugPrint('Falha ao aplicar ajustes do EPUB: $error\n$stack');
    } finally {
      _applyingDisplay = false;
    }
  }

  Future<void> resetSettings() async {
    await resetApplicationBrightness();
    await updatePreferences(
      const EpubReaderPreferences().copyWith(
        customThemes: reader.preferences.customThemes,
      ),
    );
  }
}
