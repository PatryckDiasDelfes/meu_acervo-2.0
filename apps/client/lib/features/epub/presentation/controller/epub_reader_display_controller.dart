import 'dart:async';

import 'package:material_ui/material_ui.dart';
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
    'Serif do sistema': 'serif',
    'Sem serifa do sistema': 'sans-serif',
    'Georgia': 'Georgia, "Times New Roman", serif',
    'Times New Roman': '"Times New Roman", Georgia, serif',
    'Palatino': 'Palatino, "Palatino Linotype", Georgia, serif',
    'Arial': 'Arial, Helvetica, sans-serif',
    'Verdana': 'Verdana, Arial, sans-serif',
    'Roboto': 'Roboto, "Arial", sans-serif',
    'Monospace': 'monospace',
  };

  static const _themeResolver = EpubReaderThemeResolver();

  bool _settingsLoaded = false;

  bool get isApplyingDisplay => _applyingDisplay;
  bool _applyingDisplay = false;
  bool _displayPending = false;
  EpubReaderPreferences? _appliedPreferences;
  int fontSize = 18;
  String fontFamily = 'Georgia';

  Future<void> loadSettings() async {
    if (_settingsLoaded) return;
    reader.preferences = await reader.loadPreferences();
    if (!isMounted()) return;

    final preferences = reader.preferences;
    fontSize = preferences.fontSize.clamp(14, 40).toInt();
    fontFamily = fontFamilies.containsKey(preferences.fontFamily)
        ? preferences.fontFamily
        : 'Georgia';
    _settingsLoaded = true;
    _appliedPreferences = preferences;
    onChanged();

    unawaited(applyDisplaySettings());
    await syncVolumePageTurning();
    await applySavedBrightness();
  }

  Future<void> updatePreferences(EpubReaderPreferences next) async {
    if (!isMounted()) return;
    reader.preferences = next;
    fontSize = next.fontSize.clamp(14, 40).toInt();
    fontFamily = fontFamilies.containsKey(next.fontFamily)
        ? next.fontFamily
        : 'Georgia';
    onChanged();

    unawaited(applyDisplaySettings());
    await reader.persistPreferences(next);
    await syncVolumePageTurning();
  }

  Future<void> syncVolumePageTurning() => platform.syncVolumePageTurning(
    enabled:
        isMounted() &&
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
    try {
      while (_displayPending && isMounted()) {
        _displayPending = false;
        final next = reader.preferences;
        final previous = _appliedPreferences;
        final flowChanged = previous == null || previous.flow != next.flow;
        final fontSizeChanged =
            previous == null || previous.fontSize != next.fontSize;
        final themeChanged =
            previous == null ||
            previous.fontFamily != next.fontFamily ||
            previous.lineHeight != next.lineHeight ||
            previous.paragraphSpacing != next.paragraphSpacing ||
            previous.pageMargin != next.pageMargin ||
            previous.verticalPageMargin != next.verticalPageMargin ||
            previous.theme != next.theme ||
            previous.alignment != next.alignment ||
            previous.useSystemTheme != next.useSystemTheme ||
            previous.respectPublisherStyles != next.respectPublisherStyles;

        final anchor = currentLocation()?.startCfi ?? initialCfi();
        if (flowChanged) {
          await reader.engine.setFlow(
            flow: next.flow == EpubReaderFlow.scrolled
                ? EpubFlow.scrolled
                : EpubFlow.paginated,
          );
          if (!isMounted()) return;
        }
        if (fontSizeChanged) {
          await reader.engine.setFontSize(fontSize: next.fontSize.toDouble());
          if (!isMounted()) return;
        }
        if (themeChanged) {
          await reader.engine.updateTheme(
            theme: buildTheme(systemBrightness()),
          );
          if (!isMounted()) return;
        }
        _appliedPreferences = next;

        // Only a flow transition needs an explicit position restoration.
        if (flowChanged && anchor != null && anchor.isNotEmpty) {
          await reader.engine.display(cfi: anchor);
        }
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
