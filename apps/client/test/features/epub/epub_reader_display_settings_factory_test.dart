import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_display_settings_factory.dart';

void main() {
  const factory = EpubReaderDisplaySettingsFactory();

  test('Android scrolled flow keeps native vertical scrolling enabled', () {
    final settings = factory.create(
      preferences: const EpubReaderPreferences(flow: EpubReaderFlow.scrolled),
      theme: EpubTheme.light(),
      isAndroid: true,
    );

    expect(settings.flow, EpubFlow.scrolled);
    expect(settings.snap, isFalse);
    expect(settings.useSnapAnimationAndroid, isTrue);
  });

  test(
    'Android paginated flow keeps custom page swipes without snap animation',
    () {
      final settings = factory.create(
        preferences: const EpubReaderPreferences(
          flow: EpubReaderFlow.paginated,
        ),
        theme: EpubTheme.light(),
        isAndroid: true,
      );

      expect(settings.flow, EpubFlow.paginated);
      expect(settings.snap, isTrue);
      expect(settings.useSnapAnimationAndroid, isFalse);
    },
  );

  test(
    'non-Android scrolled flow does not enable Android-specific behavior',
    () {
      final settings = factory.create(
        preferences: const EpubReaderPreferences(flow: EpubReaderFlow.scrolled),
        theme: EpubTheme.light(),
        isAndroid: false,
      );

      expect(settings.flow, EpubFlow.scrolled);
      expect(settings.snap, isFalse);
      expect(settings.useSnapAnimationAndroid, isFalse);
    },
  );
}
