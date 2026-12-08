import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory directory;
  late Box<dynamic> box;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-reader-tools-');
    Hive.init(directory.path);
    box = await Hive.openBox<dynamic>('reader-tools');
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-tools',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const KeyedSubtree(
            key: ValueKey('reader-surface'),
            child: ColoredBox(color: Colors.white),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pumpAndSettle();
  }

  testWidgets('apresenta tema AMOLED, margens verticais e fontes adicionais',
      (tester) async {
    await openSettings(tester);

    expect(find.text('AMOLED'), findsOneWidget);
    expect(find.text('Margens verticais'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('Roboto'), findsWidgets);
    expect(find.text('Monospace'), findsOneWidget);
  });

  testWidgets('persiste o tema AMOLED por livro', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('AMOLED'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final saved = jsonDecode(
      preferences.getString('epub_reader_settings_book-tools')!,
    ) as Map<String, dynamic>;

    expect(saved['theme'], 'amoled');
    expect(saved['verticalPageMargin'], 12);
  });

  testWidgets('restaura a margem vertical padrão', (tester) async {
    SharedPreferences.setMockInitialValues({
      'epub_reader_settings_book-tools': jsonEncode({
        'fontSize': 30,
        'lineHeight': 2.1,
        'paragraphSpacing': 1.8,
        'pageMargin': 20,
        'verticalPageMargin': 28,
        'fontFamily': 'Verdana',
        'theme': 'amoled',
        'alignment': 'justify',
      }),
    });

    await openSettings(tester);
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final saved = jsonDecode(
      preferences.getString('epub_reader_settings_book-tools')!,
    ) as Map<String, dynamic>;

    expect(saved['verticalPageMargin'], 12);
    expect(saved['theme'], 'light');
  });
  testWidgets('abre o painel de busca sem depender do WebView', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-tools',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Buscar no livro'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Digite um termo para pesquisar no conteúdo do livro.'), findsOneWidget);
    expect(find.byKey(const ValueKey('reader-surface')), findsOneWidget);
  });

  testWidgets('abre o painel do sumário enquanto a engine carrega', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-tools',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sumário'));
    // The indeterminate loader never settles; pump one frame instead.
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('reader-surface')), findsOneWidget);
  });

  test('substitui destaque do mesmo CFI sem duplicar e preserva os demais', () {
    final highlights = mergeEpubHighlights(
      existing: [
        {'cfi': 'epubcfi(/6/2)', 'text': 'antigo', 'color': 0xFFFFE082},
        {'cfi': 'epubcfi(/6/4)', 'text': 'outro trecho', 'color': 0xFFA5D6A7},
      ],
      cfi: 'epubcfi(/6/2)',
      text: 'trecho atualizado',
      color: 0xFF90CAF9,
    );

    expect(highlights, hasLength(2));
    expect(highlights.first['text'], 'trecho atualizado');
    expect(highlights.first['color'], 0xFF90CAF9);
    expect(highlights.last['cfi'], 'epubcfi(/6/4)');
  });

}
