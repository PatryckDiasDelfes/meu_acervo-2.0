import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_reader_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory directory;
  late Box<dynamic> box;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'epub-reader-navigation-',
    );
    Hive.init(directory.path);
    box = await Hive.openBox<dynamic>('reader-navigation-settings');
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-navigation',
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
  }

  Future<void> selectTab(WidgetTester tester, int index) async {
    final tab = find
        .descendant(of: find.byType(TabBar), matching: find.byType(Tab))
        .at(index);
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('abre em modo imersivo com os controles ocultos', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: EpubReaderPage(
          book: {
            'id': 'book-immersive',
            'title': 'Livro imersivo',
            'bytes': Uint8List(0),
          },
          box: box,
          readerViewOverride: const ColoredBox(color: Colors.white),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byTooltip('Personalizar leitura'), findsNothing);
    expect(find.byTooltip('Adicionar marcador'), findsNothing);
  });

  testWidgets('voltar do Android fecha o leitor e retorna à biblioteca', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => context.push('/reader'),
                child: const Text('Abrir leitor'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/reader',
          builder: (context, state) => EpubReaderPage(
            book: {
              'id': 'book-back-navigation',
              'title': 'Livro de teste',
              'bytes': Uint8List(0),
            },
            box: box,
            readerViewOverride: const ColoredBox(color: Colors.white),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.binding.setSurfaceSize(const Size(800, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Abrir leitor'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EpubReaderPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(EpubReaderPage), findsNothing);
    expect(find.text('Abrir leitor'), findsOneWidget);
  });

  testWidgets('oferece tema AMOLED com fundo preto puro', (tester) async {
    await openSettings(tester);
    await selectTab(tester, 1);

    expect(find.text('AMOLED'), findsOneWidget);
    await tester.tap(find.text('AMOLED'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final preferences = await SharedPreferences.getInstance();
    final saved = EpubReaderPreferences.decode(
      preferences.getString('epub_reader_settings_book-navigation')!,
    );
    expect(saved.theme, EpubReaderTheme.amoled);
  });

  testWidgets('oferece margens verticais independentes', (tester) async {
    await openSettings(tester);
    await selectTab(tester, 1);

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
      find.text('Margens verticais'),
      180,
      scrollable: find
          .descendant(
            of: find.byType(TabBarView),
            matching: find.byType(Scrollable),
          )
          .last,
    );
    expect(find.text('Margens verticais'), findsOneWidget);
    final sliders = tester.widgetList<Slider>(find.byType(Slider)).toList();
    expect(sliders, hasLength(2));
    expect(sliders.any((slider) => slider.max == 32), isTrue);
  });

  testWidgets('disponibiliza fontes e aplica a família escolhida', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'epub_reader_settings_book-navigation': const EpubReaderPreferences(
        respectPublisherStyles: true,
      ).encode(),
    });
    await openSettings(tester);
    await selectTab(tester, 0);

    expect(find.text('Aa  Roboto'), findsOneWidget);
    expect(find.text('Aa  Monospace'), findsOneWidget);
    await tester.tap(find.text('Aa  Roboto'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final preferences = await SharedPreferences.getInstance();
    final saved = EpubReaderPreferences.decode(
      preferences.getString('epub_reader_settings_book-navigation')!,
    );
    expect(saved.fontFamily, 'Roboto');
    expect(saved.respectPublisherStyles, isFalse);
  });

  test('persiste e recupera margens verticais com compatibilidade legada', () {
    final legacy = EpubReaderPreferences.fromJson({
      'fontSize': 20,
      'pageMargin': 10,
      'theme': 'amoled',
      'verticalPageMargin': 26,
    });
    expect(legacy.verticalPageMargin, 26);
    expect(legacy.theme, EpubReaderTheme.amoled);

    final restored = EpubReaderPreferences.decode(legacy.encode());
    expect(restored.verticalPageMargin, 26);
    expect(restored.theme, EpubReaderTheme.amoled);
  });

  test('usa margem vertical padrão para configurações antigas', () {
    final preferences = EpubReaderPreferences.fromJson({
      'fontSize': 18,
      'pageMargin': 8,
      'theme': 'dark',
    });
    expect(preferences.verticalPageMargin, 12);
  });
}
