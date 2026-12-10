import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';

/// Converts app reading preferences into the engine's initial configuration.
///
/// The Android engine uses a custom swipe handler for paginated flow. That
/// handler prevents native vertical touch scrolling, so scrolled flow must
/// disable it and let the WebView handle vertical gestures.
class EpubReaderDisplaySettingsFactory {
  const EpubReaderDisplaySettingsFactory();

  EpubDisplaySettings create({
    required EpubReaderPreferences preferences,
    required EpubTheme theme,
    required bool isAndroid,
  }) {
    final isScrolled = preferences.flow == EpubReaderFlow.scrolled;
    return EpubDisplaySettings(
      flow: isScrolled ? EpubFlow.scrolled : EpubFlow.paginated,
      snap: !isScrolled,
      fontSize: preferences.fontSize.clamp(14, 40).toInt(),
      theme: theme,
      allowScriptedContent: false,
      // In scrolled mode snap is false, so this does not enable the
      // Android snap animation; it only disables the package's custom swipe.
      useSnapAnimationAndroid: isAndroid && isScrolled,
    );
  }
}
