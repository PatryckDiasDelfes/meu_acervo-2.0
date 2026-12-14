import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_statistics_page.dart';

void main() {
  late Directory directory;
  late Box<dynamic> library;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-statistics-');
    Hive.init(directory.path);
    library = await Hive.openBox<dynamic>('statistics-page-test');
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('exibe indicadores calculados a partir da biblioteca', (
    tester,
  ) async {
    await tester.runAsync(
      () => library.put('one', {
        'id': 'one',
        'bytes': [1, 2],
        'progress': 1.0,
        'finished': true,
        'annotations': [
          {'cfi': 'a', 'type': 'highlight'},
        ],
        'bookmarks': [
          {'cfi': 'b'},
        ],
      }),
    );
    await tester.runAsync(
      () => library.put('two', {
        'id': 'two',
        'bytes': [1, 2],
        'progress': 0.5,
        'cfi': 'chapter-1',
      }),
    );

    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: EpubLibraryStatisticsPage(library: library)),
    );

    expect(
      find.widgetWithText(AppBar, 'Estatísticas da leitura'),
      findsOneWidget,
    );
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('Livros na biblioteca'), findsOneWidget);
    expect(find.text('Destaques e sublinhados'), findsOneWidget);
    expect(find.text('Marcadores'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(4));
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('apresenta estado vazio sem livros importados', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: EpubLibraryStatisticsPage(library: library)),
    );

    expect(
      find.text(
        'Importe seu primeiro EPUB para acompanhar o progresso, os destaques e os marcadores da sua leitura.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('atualiza os indicadores quando a biblioteca muda', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: EpubLibraryStatisticsPage(library: library)),
    );

    expect(
      find.text(
        'Importe seu primeiro EPUB para acompanhar o progresso, os destaques e os marcadores da sua leitura.',
      ),
      findsOneWidget,
    );

    await tester.runAsync(
      () => library.put('new-book', {
        'id': 'new-book',
        'bytes': [1, 2, 3],
        'progress': 0.25,
      }),
    );
    await tester.pump();

    expect(find.text('25%'), findsOneWidget);
    expect(find.text('Livros na biblioteca'), findsOneWidget);
  });
}
