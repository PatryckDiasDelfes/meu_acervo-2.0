import 'package:material_ui/material_ui.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Resolve as cores e o CSS da engine a partir das preferências do leitor.
///
/// Esta classe não acessa BuildContext, armazenamento ou estado da página.
/// A camada de apresentação informa explicitamente o brilho do tema do app.
class EpubReaderThemeResolver {
  const EpubReaderThemeResolver();

  Color backgroundColor({
    required EpubReaderPreferences preferences,
    required Brightness systemBrightness,
  }) {
    if (preferences.useSystemTheme) {
      return systemBrightness == Brightness.dark
          ? const Color(0xFF171717)
          : const Color(0xFFFAF8F1);
    }
    return switch (preferences.theme) {
      EpubReaderTheme.dark => const Color(0xFF171717),
      EpubReaderTheme.amoled => const Color(0xFF000000),
      EpubReaderTheme.sepia => const Color(0xFFF1E6CE),
      EpubReaderTheme.green => const Color(0xFFEAF0E2),
      EpubReaderTheme.light => const Color(0xFFFAF8F1),
    };
  }

  Color foregroundColor({
    required EpubReaderPreferences preferences,
    required Brightness systemBrightness,
  }) {
    if (preferences.useSystemTheme) {
      return systemBrightness == Brightness.dark
          ? const Color(0xFFE8E5DE)
          : const Color(0xFF292821);
    }
    return switch (preferences.theme) {
      EpubReaderTheme.dark => const Color(0xFFE8E5DE),
      EpubReaderTheme.amoled => const Color(0xFFF4F4F4),
      EpubReaderTheme.sepia => const Color(0xFF493B2B),
      EpubReaderTheme.green => const Color(0xFF293629),
      EpubReaderTheme.light => const Color(0xFF292821),
    };
  }

  EpubTheme build({
    required EpubReaderPreferences preferences,
    required Brightness systemBrightness,
    required Map<String, String> fontFamilies,
  }) {
    final background = backgroundColor(
      preferences: preferences,
      systemBrightness: systemBrightness,
    );
    final foreground = foregroundColor(
      preferences: preferences,
      systemBrightness: systemBrightness,
    );
    final css = <String, Map<String, String>>{
      'html, body': {
        'background': _cssColor(background),
        'color': _cssColor(foreground),
      },
    };

    if (!preferences.respectPublisherStyles) {
      final fontFamily =
          fontFamilies[preferences.fontFamily] ??
          fontFamilies['Georgia'] ??
          'Georgia, serif';
      css.addAll({
        'body, body *': {
          'font-family': '$fontFamily !important',
        },
        'html, body': {
          'background': _cssColor(background),
          'color': _cssColor(foreground),
          'font-family': '$fontFamily !important',
          'line-height': '${preferences.lineHeight} !important',
          'padding-left': '${preferences.pageMargin}px !important',
          'padding-right': '${preferences.pageMargin}px !important',
          'padding-top': '${preferences.verticalPageMargin}px !important',
          'padding-bottom': '${preferences.verticalPageMargin}px !important',
        },
        'p': {
          'font-family': fontFamily,
          'line-height': preferences.lineHeight.toString(),
          'margin-bottom': '${preferences.paragraphSpacing}em !important',
          'text-align': preferences.alignment == EpubReaderAlignment.justify
              ? 'justify !important'
              : 'left !important',
        },
        'li, blockquote': {
          'font-family': fontFamily,
          'line-height': preferences.lineHeight.toString(),
        },
      });
    }

    return EpubTheme.custom(
      backgroundDecoration: BoxDecoration(color: background),
      foregroundColor: foreground,
      customCss: css,
    );
  }

  String _cssColor(Color color) =>
      '#${(color.r * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.g * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}${(color.b * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0')}';
}
