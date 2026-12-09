import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_profile_store.dart';

void main() {
  const store = EpubReaderProfileStore();

  group('EpubReaderProfileStore', () {
    test('salva e recupera um perfil com todas as preferências', () {
      final preferences = const EpubReaderPreferences(
        fontFamily: 'Verdana',
        fontSize: 24,
        lineHeight: 1.9,
        theme: EpubReaderTheme.sepia,
      );
      final saved = store.save({}, 'Minha leitura', preferences);
      final restored = store.decode(store.encode(saved));

      expect(restored, contains('Minha leitura'));
      final decoded = EpubReaderPreferences.decode(restored['Minha leitura']!);
      expect(decoded.fontFamily, 'Verdana');
      expect(decoded.fontSize, 24);
      expect(decoded.lineHeight, 1.9);
      expect(decoded.theme, EpubReaderTheme.sepia);
    });

    test('renomeia sem alterar a configuração armazenada', () {
      final original = store.save(
        {},
        'Noite',
        const EpubReaderPreferences(fontSize: 28),
      );

      final renamed = store.rename(original, 'Noite', 'Leitura noturna');

      expect(renamed, isNot(contains('Noite')));
      expect(
        EpubReaderPreferences.decode(renamed['Leitura noturna']!).fontSize,
        28,
      );
    });

    test('remove somente o perfil solicitado', () {
      final profiles = store.save(
        store.save({}, 'A', const EpubReaderPreferences()),
        'B',
        const EpubReaderPreferences(fontSize: 22),
      );

      final remaining = store.delete(profiles, 'A');

      expect(remaining.keys, ['B']);
      expect(store.delete(remaining, 'inexistente'), same(remaining));
    });

    test('impede nomes duplicados ignorando caixa e espaços', () {
      final profiles = store.save(
        {},
        'Leitura noturna',
        const EpubReaderPreferences(),
      );

      expect(
        () => store.save(
          profiles,
          '  LEITURA NOTURNA ',
          const EpubReaderPreferences(),
        ),
        throwsStateError,
      );
      expect(
        () => store.rename(
          {...profiles, 'Outro perfil': profiles.values.single},
          'Outro perfil',
          ' leitura NOTURNA ',
        ),
        throwsStateError,
      );
      expect(store.rename(profiles, 'Leitura noturna', 'Leitura Noturna'), {
        'Leitura Noturna': profiles.values.single,
      });
    });

    test('aplica aparência sem sobrescrever preferências independentes', () {
      const current = EpubReaderPreferences(
        fontSize: 16,
        theme: EpubReaderTheme.dark,
        speechRate: 0.7,
        showClock: true,
        rulerEnabled: true,
      );
      const profile = EpubReaderPreferences(
        fontSize: 26,
        fontFamily: 'Verdana',
        theme: EpubReaderTheme.sepia,
        flow: EpubReaderFlow.scrolled,
      );

      final applied = current.withReadingAppearance(profile);

      expect(applied.fontSize, 26);
      expect(applied.fontFamily, 'Verdana');
      expect(applied.theme, EpubReaderTheme.sepia);
      expect(applied.flow, EpubReaderFlow.scrolled);
      expect(applied.speechRate, 0.7);
      expect(applied.showClock, isTrue);
      expect(applied.rulerEnabled, isTrue);
    });

    test('rejeita nome vazio e perfil inexistente', () {
      expect(
        () => store.save({}, '   ', const EpubReaderPreferences()),
        throwsArgumentError,
      );
      expect(() => store.rename({}, 'ausente', 'Novo'), throwsStateError);
    });

    test('dados ausentes ou corrompidos não impedem abrir a biblioteca', () {
      expect(store.decode(null), isEmpty);
      expect(store.decode('not-json'), isEmpty);
      expect(store.decode('[]'), isEmpty);
    });
  });
}
