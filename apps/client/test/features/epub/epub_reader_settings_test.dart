import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_reader_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> selectSettingsTab(WidgetTester tester, int index) async {
    final tab = find
        .descendant(of: find.byType(TabBar), matching: find.byType(Tab))
        .at(index);
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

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

  testWidgets('usa o padrão da conta em livro sem ajustes próprios', (
    tester,
  ) async {
    await tester.runAsync(
      () => box.put('__reader_account_defaults', '{"theme":"amoled"}'),
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: EpubReaderPage(
          book: {'id': 'novo', 'title': 'EPUB', 'bytes': Uint8List(0)},
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      Colors.black,
    );
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Personalizar leitura'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('aplica perfil nomeado e salva a aparência no livro', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {'id': 'perfil', 'title': 'EPUB', 'bytes': Uint8List(0)},
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await selectSettingsTab(tester, 2);
    await tester.scrollUntilVisible(
      find.text('Texto ampliado'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.drag(find.byType(TabBarView), const Offset(0, -240));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Texto ampliado'));
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    final saved =
        jsonDecode(prefs.getString('epub_reader_settings_perfil')!) as Map;
    expect(saved['fontSize'], 22);
  });

  testWidgets('abre painel e apresenta controles de personalização', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          showControlsInitially: true,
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
    expect(find.text('Fonte'), findsOneWidget);
    expect(find.text('Layout'), findsOneWidget);
    expect(find.text('Temas'), findsOneWidget);
    expect(find.text('Mais'), findsOneWidget);
    await selectSettingsTab(tester, 0);
    await tester.scrollUntilVisible(
      find.text('Tamanho da fonte'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Tamanho da fonte'), findsOneWidget);
    expect(find.text('Espaçamento entre linhas'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Espaçamento entre parágrafos'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Espaçamento entre parágrafos'), findsOneWidget);

    await selectSettingsTab(tester, 1);
    expect(find.text('Cor da página'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Modo de leitura'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Modo de leitura'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Margens'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Margens'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Alinhamento'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Alinhamento'), findsOneWidget);
  });

  testWidgets('permite escolher se os botões de volume viram páginas', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-volume',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await selectSettingsTab(tester, 3);

    await tester.scrollUntilVisible(
      find.text('Botões de volume viram páginas'),
      240,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Botões de volume viram páginas'), findsOneWidget);
    await tester.tap(find.text('Botões de volume viram páginas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final preferences = await SharedPreferences.getInstance();
    final saved = jsonDecode(
      preferences.getString('epub_reader_settings_book-volume')!,
    ) as Map<String, dynamic>;
    expect(saved['volumePageTurning'], isTrue);
  });

  testWidgets('aplica tema escolhido e persiste a preferência por livro', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await selectSettingsTab(tester, 1);
    await tester.ensureVisible(find.text('Preto'));
    await tester.tap(find.text('Preto'));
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

    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          showControlsInitially: true,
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
  testWidgets('aplica preset e salva um tema personalizado', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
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
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await selectSettingsTab(tester, 2);
    await tester.ensureVisible(find.text('Grande'));
    await tester.tap(find.text('Grande'));
    await tester.pump(const Duration(milliseconds: 350));

    var prefs = await SharedPreferences.getInstance();
    var saved = jsonDecode(
      prefs.getString('epub_reader_settings_book-1')!,
    ) as Map<String, dynamic>;
    expect(saved['preset'], 'large');
    expect(saved['fontSize'], 22);

    await tester.ensureVisible(find.text('Salvar configuração como tema'));
    await tester.tap(find.text('Salvar configuração como tema'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField).last, 'Noite de leitura');
    await tester.tap(find.text('Salvar').last);
    await tester.pump(const Duration(milliseconds: 350));

    prefs = await SharedPreferences.getInstance();
    saved = jsonDecode(
      prefs.getString('epub_reader_settings_book-1')!,
    ) as Map<String, dynamic>;
    expect((saved['customThemes'] as List).single['name'], 'Noite de leitura');
  });
  testWidgets('permite editar e persistir uma nota em uma anotação', (
    tester,
  ) async {
    await tester.runAsync(
      () => box.put('book-notes', {
        'annotations': [
          {
            'cfi': 'epubcfi(/6/2)',
            'text': 'Um trecho importante',
            'type': 'highlight',
            'color': 0xFFFFE082,
            'note': '',
          },
        ],
      }),
    );

    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-notes',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byTooltip('Ferramentas do livro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Anotações e destaques'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('Um trecho importante'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Editar nota'));
    await tester.runAsync(() => tester.tap(find.byTooltip('Editar nota')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Nota da anotação'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Minha interpretação');
    await tester.runAsync(() async {
      await tester.tap(find.text('Salvar nota'));
      await box.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final saved = box.get('book-notes') as Map;
    final annotations = saved['annotations'] as List;
    expect(annotations.single['note'], 'Minha interpretação');
  });

  testWidgets('pesquisa e filtra anotações por tipo e conteúdo', (
    tester,
  ) async {
    await tester.runAsync(
      () => box.put('book-filter', {
        'annotations': [
          {
            'cfi': 'epubcfi(/6/2)',
            'text': 'Trecho sobre dragões',
            'type': 'highlight',
            'color': 0xFFFFE082,
            'note': 'Ideia principal',
          },
          {
            'cfi': 'epubcfi(/6/4)',
            'text': 'Trecho sobre castelos',
            'type': 'underline',
            'color': 0xFFFFE082,
            'note': 'Revisar depois',
          },
        ],
      }),
    );

    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-filter',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Ferramentas do livro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Anotações e destaques'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('Trecho sobre dragões'), findsOneWidget);
    expect(find.text('Trecho sobre castelos'), findsOneWidget);

    await tester.tap(find.text('Destaques'));
    await tester.pump();
    expect(find.text('Trecho sobre dragões'), findsOneWidget);
    expect(find.text('Trecho sobre castelos'), findsNothing);

    await tester.tap(find.text('Todas'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Revisar depois');
    await tester.pump();
    expect(find.text('Trecho sobre castelos'), findsOneWidget);
    expect(find.text('Trecho sobre dragões'), findsNothing);
  });
  testWidgets('cria, renomeia e exclui perfil nomeado', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'named-profile-book',
            'title': 'Livro de teste',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
          showControlsInitially: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Personalizar leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await selectSettingsTab(tester, 2);

    await tester.scrollUntilVisible(
      find.text('Salvar ajustes como perfil').hitTestable(),
      200,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    await tester.runAsync(
      () => tester.tap(find.text('Salvar ajustes como perfil')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).last, 'Meu perfil');
    await tester.runAsync(() async {
      await tester.tap(find.text('Salvar').last);
      await box.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    var profiles = Map<String, String>.from(
      jsonDecode(box.get('__reader_named_profiles') as String) as Map,
    );
    expect(profiles, contains('Meu perfil'));
    expect(EpubReaderPreferences.decode(profiles['Meu perfil']!).fontSize, 18);

    await tester.tap(find.text('Meu perfil'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final savedSettings = await SharedPreferences.getInstance();
    final applied = EpubReaderPreferences.decode(
      savedSettings.getString('epub_reader_settings_named-profile-book')!,
    );
    expect(applied.fontSize, 18);

    await tester.runAsync(
      () => tester.tap(find.byTooltip('Opções do perfil Meu perfil')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => tester.tap(find.text('Renomear')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).last, 'Perfil atualizado');
    await tester.runAsync(() async {
      await tester.tap(find.text('Salvar').last);
      await box.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    profiles = Map<String, String>.from(
      jsonDecode(box.get('__reader_named_profiles') as String) as Map,
    );
    expect(profiles, contains('Perfil atualizado'));
    expect(profiles, isNot(contains('Meu perfil')));

    await tester.runAsync(
      () => tester.tap(find.byTooltip('Opções do perfil Perfil atualizado')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => tester.tap(find.text('Excluir')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await tester.tap(find.text('Excluir').last);
      await box.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    profiles = Map<String, String>.from(
      jsonDecode(box.get('__reader_named_profiles') as String) as Map,
    );
    expect(profiles, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
