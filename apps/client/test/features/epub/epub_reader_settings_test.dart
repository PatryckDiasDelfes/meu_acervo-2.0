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
    directory = await Directory.systemTemp.createTemp('epub-reader-settings-');
    Hive.init(directory.path);
    box = await Hive.openBox<dynamic>('reader-settings');
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('abre painel e apresenta controles de personalização', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-1',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Livro de teste'), findsOneWidget);
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Personalizar leitura'), findsOneWidget);
    expect(find.text('Tema'), findsOneWidget);
    expect(find.text('Fonte'), findsOneWidget);
    expect(find.text('Tamanho da fonte'), findsOneWidget);
    expect(find.text('Espaçamento entre linhas'), findsOneWidget);
    expect(find.text('Espaçamento entre parágrafos'), findsOneWidget);
    expect(find.text('Margens laterais'), findsOneWidget);
    expect(find.text('Alinhamento'), findsOneWidget);
    expect(find.text('Concluir'), findsOneWidget);
  });

  testWidgets('aplica tema escolhido e persiste a preferência por livro', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-1',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Escuro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final preferences = await SharedPreferences.getInstance();
    final saved = jsonDecode(
      preferences.getString('epub_reader_settings_book-1')!,
    ) as Map<String, dynamic>;

    expect(saved['theme'], 'dark');
    expect(saved['fontSize'], 18);
    expect(saved['fontFamily'], 'Georgia');
  });

  testWidgets('restaura os controles para os valores padrão', (tester) async {
    SharedPreferences.setMockInitialValues({
      'epub_reader_settings_book-1': jsonEncode({
        'fontSize': 30,
        'lineHeight': 2.1,
        'paragraphSpacing': 1.8,
        'pageMargin': 20,
        'fontFamily': 'Verdana',
        'theme': 'dark',
        'alignment': 'justify',
      }),
    });

    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-1',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Restaurar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final preferences = await SharedPreferences.getInstance();
    final saved = jsonDecode(
      preferences.getString('epub_reader_settings_book-1')!,
    ) as Map<String, dynamic>;

    expect(saved['fontSize'], 18);
    expect(saved['lineHeight'], 1.6);
    expect(saved['paragraphSpacing'], 0.8);
    expect(saved['pageMargin'], 8);
    expect(saved['fontFamily'], 'Georgia');
    expect(saved['theme'], 'light');
    expect(saved['alignment'], 'left');
  });
}
