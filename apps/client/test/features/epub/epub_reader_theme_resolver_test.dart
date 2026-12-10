import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_theme_resolver.dart';

void main() {
  const resolver = EpubReaderThemeResolver();

  group('EpubReaderThemeResolver', () {
    test('resolve o tema claro padrão', () {
      const preferences = EpubReaderPreferences();

      expect(
        resolver.backgroundColor(
          preferences: preferences,
          systemBrightness: Brightness.light,
        ),
        const Color(0xFFFAF8F1),
      );
      expect(
        resolver.foregroundColor(
          preferences: preferences,
          systemBrightness: Brightness.light,
        ),
        const Color(0xFF292821),
      );
    });

    test('respeita o brilho do sistema quando solicitado', () {
      const preferences = EpubReaderPreferences(useSystemTheme: true);

      expect(
        resolver.backgroundColor(
          preferences: preferences,
          systemBrightness: Brightness.dark,
        ),
        const Color(0xFF171717),
      );
      expect(
        resolver.foregroundColor(
          preferences: preferences,
          systemBrightness: Brightness.dark,
        ),
        const Color(0xFFE8E5DE),
      );
    });

    test('mantém as cores específicas dos temas escuro e AMOLED', () {
      const dark = EpubReaderPreferences(theme: EpubReaderTheme.dark);
      const amoled = EpubReaderPreferences(theme: EpubReaderTheme.amoled);

      expect(
        resolver.backgroundColor(
          preferences: dark,
          systemBrightness: Brightness.light,
        ),
        const Color(0xFF171717),
      );
      expect(
        resolver.backgroundColor(
          preferences: amoled,
          systemBrightness: Brightness.light,
        ),
        const Color(0xFF000000),
      );
    });

    test('gera CSS sem sobrescrever a formatação do editor quando preservada', () {
      const preferences = EpubReaderPreferences(
        respectPublisherStyles: true,
      );

      final theme = resolver.build(
        preferences: preferences,
        systemBrightness: Brightness.light,
        fontFamilies: const {'Georgia': 'Georgia, serif'},
      );

      expect(theme.customCss['html, body']?['background'], '#faf8f1');
      expect(theme.customCss.containsKey('p'), isFalse);
    });
  });
}
