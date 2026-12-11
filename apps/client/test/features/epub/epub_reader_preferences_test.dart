import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

void main() {
  group('EpubReaderPreferences', () {
    test('loads legacy PR #13 settings without losing their values', () {
      final preferences = EpubReaderPreferences.fromJson({
        'fontSize': 30,
        'lineHeight': 2.1,
        'paragraphSpacing': 1.8,
        'pageMargin': 20,
        'fontFamily': 'Verdana',
        'theme': 'dark',
        'alignment': 'justify',
      });

      expect(
        preferences.schemaVersion,
        EpubReaderPreferences.currentSchemaVersion,
      );
      expect(preferences.fontSize, 30);
      expect(preferences.lineHeight, 2.1);
      expect(preferences.paragraphSpacing, 1.8);
      expect(preferences.pageMargin, 20);
      expect(preferences.fontFamily, 'Verdana');
      expect(preferences.theme, EpubReaderTheme.dark);
      expect(preferences.alignment, EpubReaderAlignment.justify);
      expect(preferences.flow, EpubReaderFlow.paginated);
    });

    test('uses safe defaults for malformed or out-of-range values', () {
      final preferences = EpubReaderPreferences.fromJson({
        'fontSize': 1000,
        'lineHeight': -5,
        'pageMargin': 500,
        'rulerOpacity': 4,
        'theme': 'unknown',
        'flow': 'unsupported',
      });

      expect(preferences.fontSize, 40);
      expect(preferences.lineHeight, 1.0);
      expect(preferences.pageMargin, 40);
      expect(preferences.rulerOpacity, 1);
      expect(preferences.theme, EpubReaderTheme.light);
      expect(preferences.flow, EpubReaderFlow.paginated);
    });

    test('round-trips all current settings and custom themes', () {
      final savedTheme = EpubReaderCustomTheme(
        id: 'night-reading',
        name: 'Noite',
        preferences: const EpubReaderPreferences(
          theme: EpubReaderTheme.dark,
          fontSize: 24,
        ),
      );
      final original = const EpubReaderPreferences(
        fontFamily: 'Literata',
        fontSize: 23,
        flow: EpubReaderFlow.scrolled,
        rulerEnabled: true,
        showClock: true,
      ).copyWith(customThemes: [savedTheme]);

      final restored = EpubReaderPreferences.decode(original.encode());

      expect(restored.fontFamily, 'Literata');
      expect(restored.fontSize, 23);
      expect(restored.flow, EpubReaderFlow.scrolled);
      expect(restored.rulerEnabled, isTrue);
      expect(restored.showClock, isTrue);
      expect(restored.highlightColor, 0xFFFFD54F);
      expect(restored.volumePageTurning, isFalse);
      expect(restored.screenBrightness, 0.5);
      expect(restored.customThemes, hasLength(1));
      expect(restored.customThemes.single.id, 'night-reading');
      expect(restored.customThemes.single.name, 'Noite');
      expect(
        restored.customThemes.single.preferences.theme,
        EpubReaderTheme.dark,
      );
      expect(restored.customThemes.single.preferences.fontSize, 24);
    });

    test(
      'persists the explicit volume-key navigation choice and brightness',
      () {
        final restored = EpubReaderPreferences.decode(
          const EpubReaderPreferences(
            volumePageTurning: true,
            screenBrightness: 0.72,
          ).encode(),
        );

        expect(restored.volumePageTurning, isTrue);
        expect(restored.screenBrightness, closeTo(0.72, 0.001));
        expect(restored.speechRate, closeTo(0.48, 0.001));
      },
    );

    test('persists and clamps the text-to-speech rate', () {
      final restored = EpubReaderPreferences.fromJson({'speechRate': 1.8});
      expect(restored.speechRate, 1.0);

      final saved = const EpubReaderPreferences(speechRate: 0.72);
      expect(
        EpubReaderPreferences.decode(saved.encode()).speechRate,
        closeTo(0.72, 0.001),
      );
    });

    test('persists the selected highlight color', () {
      const original = EpubReaderPreferences(highlightColor: 0xFF80CBC4);
      final restored = EpubReaderPreferences.decode(original.encode());

      expect(restored.highlightColor, 0xFF80CBC4);
    });

    test('clamps malformed highlight colors to a valid ARGB value', () {
      final restored = EpubReaderPreferences.fromJson({
        'highlightColor': -10,
      });

      expect(restored.highlightColor, 0);
    });

    test('persists the selected text-to-speech voice', () {
      const original = EpubReaderPreferences(
        ttsVoiceName: 'English (United States)',
        ttsVoiceLocale: 'en-US',
      );
      final restored = EpubReaderPreferences.decode(original.encode());

      expect(restored.ttsVoiceName, 'English (United States)');
      expect(restored.ttsVoiceLocale, 'en-US');
    });

    test('appearance profiles preserve publisher style preference', () {
      const appearance = EpubReaderPreferences(
        respectPublisherStyles: true,
        fontFamily: 'Verdana',
        fontSize: 24,
      );
      final applied = const EpubReaderPreferences().withReadingAppearance(
        appearance,
      );

      expect(applied.respectPublisherStyles, isTrue);
      expect(applied.fontFamily, 'Verdana');
      expect(applied.fontSize, 24);
    });

    test('applying a preset preserves independent reader preferences', () {
      final current = const EpubReaderPreferences(
        theme: EpubReaderTheme.sepia,
        flow: EpubReaderFlow.scrolled,
        rulerEnabled: true,
        showClock: true,
        respectPublisherStyles: true,
      );
      final updated = current.applyPreset(EpubReaderPreset.large);

      expect(updated.fontSize, 22);
      expect(updated.theme, EpubReaderTheme.sepia);
      expect(updated.flow, EpubReaderFlow.scrolled);
      expect(updated.rulerEnabled, isTrue);
      expect(updated.showClock, isTrue);
      expect(updated.respectPublisherStyles, isFalse);
      expect(updated.preset, EpubReaderPreset.large);
    });

    test('falls back safely when persisted values have unexpected types', () {
      final preferences = EpubReaderPreferences.fromJson({
        'fontFamily': 42,
        'fontSize': 'large',
        'lineHeight': 'spacious',
        'paragraphSpacing': false,
        'pageMargin': null,
        'theme': 42,
        'useSystemTheme': 'yes',
        'rulerEnabled': 1,
        'speechRate': 'fast',
        'ttsVoiceName': 99,
      });

      expect(preferences.fontFamily, 'Georgia');
      expect(preferences.fontSize, 18);
      expect(preferences.lineHeight, 1.6);
      expect(preferences.paragraphSpacing, 0.8);
      expect(preferences.pageMargin, 8);
      expect(preferences.theme, EpubReaderTheme.light);
      expect(preferences.useSystemTheme, isFalse);
      expect(preferences.rulerEnabled, isFalse);
      expect(preferences.speechRate, closeTo(0.48, 0.001));
      expect(preferences.ttsVoiceName, isNull);
    });

    test('ignores malformed custom theme fields without crashing', () {
      final preferences = EpubReaderPreferences.fromJson({
        'customThemes': [
          {'id': 7, 'name': false, 'preferences': 'invalid'},
          'not-a-theme',
        ],
      });

      expect(preferences.customThemes, hasLength(1));
      expect(preferences.customThemes.single.id, '');
      expect(preferences.customThemes.single.name, '');
      expect(preferences.customThemes.single.preferences.fontSize, 18);
    });

    test('can clear a previously selected text-to-speech voice', () {
      const selected = EpubReaderPreferences(
        ttsVoiceName: 'Voice A',
        ttsVoiceLocale: 'pt-BR',
      );

      final reset = selected.copyWith(clearTtsVoice: true);

      expect(reset.ttsVoiceName, isNull);
      expect(reset.ttsVoiceLocale, isNull);
      expect(reset.copyWith().ttsVoiceName, isNull);
      expect(selected.copyWith().ttsVoiceName, 'Voice A');
    });

    test('presets provide consistent typography and layout values', () {
      final compact = EpubReaderPreferences.presetFor(EpubReaderPreset.compact);
      final standard = EpubReaderPreferences.presetFor(
        EpubReaderPreset.standard,
      );
      final large = EpubReaderPreferences.presetFor(EpubReaderPreset.large);
      final lowVision = EpubReaderPreferences.presetFor(
        EpubReaderPreset.lowVision,
      );

      expect(compact.fontSize, lessThan(standard.fontSize));
      expect(large.fontSize, greaterThan(standard.fontSize));
      expect(lowVision.fontSize, greaterThan(large.fontSize));
      expect(lowVision.lineHeight, greaterThan(standard.lineHeight));
      expect(lowVision.theme, EpubReaderTheme.dark);
    });
    test('persists whether Android window brightness is enabled', () {
      const defaults = EpubReaderPreferences();
      expect(defaults.screenBrightnessEnabled, isFalse);

      final selected = defaults.copyWith(
        screenBrightness: 0.32,
        screenBrightnessEnabled: true,
      );
      final restored = EpubReaderPreferences.decode(selected.encode());

      expect(restored.screenBrightness, 0.32);
      expect(restored.screenBrightnessEnabled, isTrue);
    });
  });
}
