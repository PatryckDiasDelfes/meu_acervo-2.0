import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_library_statistics.dart';

void main() {
  test('calcula status, progresso, anotações e marcadores', () {
    final stats = EpubLibraryStatistics.fromBooks([
      {
        'id': 'finished',
        'bytes': Uint8List.fromList([1]),
        'progress': 1.0,
        'annotations': [
          {'cfi': 'a'},
        ],
      },
      {
        'id': 'reading',
        'bytes': [1],
        'progress': 0.4,
        'bookmarks': [
          {'cfi': 'b'},
          {'cfi': 'c'},
        ],
      },
      {
        'id': 'unread',
        'bytes': [1],
        'progress': 0,
      },
      {'id': 'not-a-book', 'progress': 1},
    ]);

    expect(stats.totalBooks, 3);
    expect(stats.finishedBooks, 1);
    expect(stats.readingBooks, 1);
    expect(stats.unreadBooks, 1);
    expect(stats.averageProgress, closeTo(0.4666667, 0.00001));
    expect(stats.totalAnnotations, 1);
    expect(stats.totalBookmarks, 2);
    expect(stats.totalSavedReferences, 3);
  });

  test('trata biblioteca vazia e registros malformados com segurança', () {
    final stats = EpubLibraryStatistics.fromBooks([
      {
        'bytes': [1],
        'progress': 'inválido',
        'annotations': 'x',
      },
      {
        'bytes': [1],
        'progress': 4.0,
        'bookmarks': [null, 'x'],
      },
    ]);

    expect(stats.totalBooks, 2);
    expect(stats.averageProgress, 0.5);
    expect(stats.unreadBooks, 1);
    expect(stats.finishedBooks, 1);
    expect(stats.totalAnnotations, 0);
    expect(stats.totalBookmarks, 0);

    final empty = EpubLibraryStatistics.fromBooks([]);
    expect(empty.totalBooks, 0);
    expect(empty.averageProgress, 0);
  });
}
