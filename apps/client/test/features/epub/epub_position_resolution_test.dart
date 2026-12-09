import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_position_resolution.dart';

void main() {
  group('resolveEpubPosition', () {
    test('prefere a posição remota quando ela é mais recente', () {
      final result = resolveEpubPosition(
        local: {
          'cfi': 'local-cfi',
          'progress': 0.25,
          'positionChangedAt': '2026-12-09T10:00:00Z',
        },
        remote: {
          'cfi': 'remote-cfi',
          'progress': 0.75,
          'changed_at': '2026-12-09T11:00:00Z',
        },
      );

      expect(result.position['cfi'], 'remote-cfi');
      expect(result.position['progress'], 0.75);
      expect(result.position['positionChangedAt'], '2026-12-09T11:00:00Z');
      expect(result.shouldUpload, isFalse);
    });

    test('mantém e agenda envio da posição local quando ela é mais recente', () {
      final local = {
        'cfi': 'local-cfi',
        'progress': 0.8,
        'positionChangedAt': '2026-12-09T12:00:00Z',
      };
      final result = resolveEpubPosition(
        local: local,
        remote: {
          'cfi': 'remote-cfi',
          'progress': 0.4,
          'changed_at': '2026-12-09T11:00:00Z',
        },
      );

      expect(result.position, same(local));
      expect(result.shouldUpload, isTrue);
    });

    test('não sobrescreve em empate de timestamp', () {
      final local = {
        'cfi': 'local-cfi',
        'progress': 0.5,
        'positionChangedAt': '2026-12-09T11:00:00Z',
      };
      final result = resolveEpubPosition(
        local: local,
        remote: {
          'cfi': 'remote-cfi',
          'progress': 0.6,
          'changed_at': '2026-12-09T11:00:00Z',
        },
      );

      expect(result.position, same(local));
      expect(result.shouldUpload, isFalse);
    });

    test('migra posição local antiga sem timestamp', () {
      final result = resolveEpubPosition(
        local: {'cfi': 'legacy-cfi', 'progress': 0.3},
      );

      expect(result.position['cfi'], 'legacy-cfi');
      expect(
        result.position['positionChangedAt'],
        '1970-01-01T00:00:00Z',
      );
      expect(result.shouldUpload, isTrue);
    });

    test('ignora timestamp local inválido quando existe posição remota válida', () {
      final result = resolveEpubPosition(
        local: {
          'cfi': 'local-cfi',
          'progress': 0.2,
          'positionChangedAt': 'data-inválida',
        },
        remote: {
          'cfi': 'remote-cfi',
          'progress': 0.7,
          'changed_at': '2026-12-09T11:00:00Z',
        },
      );

      expect(result.position['cfi'], 'remote-cfi');
      expect(result.shouldUpload, isFalse);
    });

    test('não tenta sincronizar livro sem posição CFI', () {
      final result = resolveEpubPosition(
        local: {'progress': 0.2},
      );

      expect(result.position, {'progress': 0.2});
      expect(result.shouldUpload, isFalse);
    });
  });
}
