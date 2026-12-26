import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/widgets/book_cover.dart';

void main() {
  test('reusa o filtro de leitura e recalcula quando a busca muda', () {
    final controller =
        BookListController(GuestLibrary(() async => throw UnimplementedError()))
          ..copies = const [
            GuestCopy(
              id: 'a',
              title: 'Aurora',
              author: 'Ana',
              location: 'Sala',
            ),
            GuestCopy(
              id: 'b',
              title: 'Horizonte',
              author: 'Bia',
              location: 'Quarto',
            ),
          ];
    var calls = 0;
    bool favorite(String id) {
      calls++;
      return id == 'b';
    }

    final first = controller.visibleWithReadingFilter(favorite);
    expect(first.single.first.title, 'Horizonte');
    for (var i = 0; i < 10; i++) {
      expect(
        identical(first, controller.visibleWithReadingFilter(favorite)),
        isTrue,
      );
    }
    expect(calls, 2);
    controller.filter = 'Aurora';
    expect(controller.visibleWithReadingFilter(favorite), isEmpty);
    expect(calls, 3);
  });

  test(
    'agrupa exemplares visitantes pela série sem misturar edições sem série',
    () {
      final controller =
          BookListController(
              GuestLibrary(() async => throw UnimplementedError()),
            )
            ..copies = [
              const GuestCopy(
                id: 'copy-1',
                title: 'Saga volume 1',
                author: 'Autora',
                location: '',
                inventory: Inventory(series: 'Saga', volume: 1, total: 4),
              ),
              const GuestCopy(
                id: 'copy-2',
                title: 'Saga volume 2',
                author: 'Autora',
                location: '',
                inventory: Inventory(series: ' saga ', volume: 2, total: 4),
              ),
              const GuestCopy(
                id: 'copy-3',
                title: 'Livro independente',
                author: 'Outra',
                location: '',
              ),
            ];

      expect(controller.visible, hasLength(3));
      controller.setGroupBySeries(true);
      expect(controller.visible, hasLength(2));
      expect(
        controller.visible.where((group) => group.length == 2),
        hasLength(1),
      );
      expect(
        controller.visible
            .firstWhere((group) => group.length == 2)
            .map((copy) => copy.id),
        ['copy-1', 'copy-2'],
      );
    },
  );

  testWidgets(
    'salva a capa manual quando a consulta de capas não encontra a edição',
    (tester) async {
      final box = await Hive.openBox<String>(
        'cover_fallback',
        bytes: Uint8List(0),
      );
      addTearDown(box.close);
      final library = GuestLibrary(() async => box);
      final directory = Directory.systemTemp.createTempSync('cover-fallback');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/capa.png');
      final bytes = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder)
            .drawColor(const ui.Color(0xff236756), ui.BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(96, 144);
        final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        image.dispose();
        picture.dispose();
        await file.writeAsBytes(bytes);
        return bytes;
      });
      const channel = MethodChannel('plugins.flutter.io/file_selector');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => [file.path]);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        MaterialApp(home: GuestLibraryPage(library: library)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adicionar primeiro livro'));
      await tester.pumpAndSettle();
      final title = find.byType(TextFormField).at(1);
      await tester.enterText(title, 'Edição fictícia sem capa');
      await tester.pumpAndSettle();
      final coverSection = find.text('Capa do livro');
      await tester.ensureVisible(coverSection);
      await tester.tap(coverSection);
      await tester.pumpAndSettle();
      final searchCover = find.text('Buscar capas por ISBN, título e autor');
      await tester.ensureVisible(searchCover);
      await tester.tap(searchCover);
      await tester.pumpAndSettle();
      // The widget test HTTP client returns failure for every external request.
      expect(
        find.text('Nenhuma capa correspondente foi encontrada.'),
        findsOneWidget,
      );
      final importButton = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Importar arquivo'),
      );
      await tester.runAsync(() async {
        await tester.tap(importButton);
        for (
          var attempt = 0;
          attempt < 40 && find.byType(AlertDialog).evaluate().isNotEmpty;
          attempt++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      final preview = tester.widget<BookCover>(find.byType(BookCover));
      expect(preview.preview, bytes);

      final save = find.text('Salvar livro');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final reopened = GuestLibrary(() async => box);
      final copy = (await reopened.load()).single;
      expect(copy.title, 'Edição fictícia sem capa');
      expect(await reopened.cover(copy.editionKey), bytes);
    },
  );

  testWidgets('preserva quantidade e conservação ao sair do cadastro', (
    tester,
  ) async {
    final box = await Hive.openBox<String>('draft_test', bytes: Uint8List(0));
    addTearDown(box.close);
    final lib = GuestLibrary(() async => box);
    await tester.pumpWidget(MaterialApp(home: GuestLibraryPage(library: lib)));
    await tester.pumpAndSettle();
    Future<void> open() async {
      await tester.tap(find.text('Adicionar primeiro livro'));
      await tester.pumpAndSettle();
    }

    await open();
    final fields = find.descendant(
      of: find.byType(Form),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(1), 'Aurora');
    await tester.enterText(fields.at(3), '7');
    await tester.enterText(fields.at(4), 'Usado');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open();
    expect(find.text('Aurora'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Usado'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets(
    'começa no acervo padrão e agrupa exemplares sem exigir estante',
    (tester) async {
      final box = await Hive.openBox<String>(
        'guest_library',
        bytes: Uint8List(0),
      );
      final library = GuestLibrary(() async => box);
      addTearDown(box.close);
      await tester.pumpWidget(
        MaterialApp(home: GuestLibraryPage(library: library)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meu Acervo'), findsOneWidget);
      await tester.tap(find.text('Adicionar primeiro livro'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(Form),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(1), 'Aurora');
      await tester.enterText(fields.at(3), '2');
      await tester.ensureVisible(find.text('Salvar livro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar livro'));
      await tester.pumpAndSettle();

      await tester.pumpAndSettle();
      expect(find.text('Aurora'), findsOneWidget);
      await tester.tap(find.text('Aurora'));
      await tester.pumpAndSettle();
      expect(find.text('Editar livro'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Exemplares (2)'), 120);
      expect(find.text('Exemplares (2)'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Exemplar 2'), 160);
      expect(find.text('Sem estante'), findsNWidgets(2));
    },
  );
  test('não presume mesma edição por título e autor sem ISBN', () {
    final controller =
        BookListController(GuestLibrary(() async => throw UnimplementedError()))
          ..copies = const [
            GuestCopy(
              id: 'copy-a',
              title: 'O mesmo título',
              author: 'A mesma autora',
              location: '',
            ),
            GuestCopy(
              id: 'copy-b',
              title: 'O mesmo título',
              author: 'A mesma autora',
              location: '',
            ),
          ];

    expect(controller.visible, hasLength(2));
    controller.setGroupBySeries(true);
    expect(controller.visible, hasLength(2));
  });

  test('prioriza workId canônico ao agrupar visitante, igual à conta', () {
    final controller =
        BookListController(GuestLibrary(() async => throw UnimplementedError()))
          ..copies = const [
            GuestCopy(
              id: 'one',
              title: 'One Piece 3 em 1',
              author: 'Eiichiro Oda',
              location: '',
              workId: 'work-one-piece',
            ),
            GuestCopy(
              id: 'two',
              title: 'One Piece 3 em 1 - outra edição',
              author: 'Eiichiro Oda',
              location: '',
              workId: ' WORK-ONE-PIECE ',
            ),
            GuestCopy(
              id: 'three',
              title: 'Obra sem identidade',
              author: 'Autora',
              location: '',
            ),
          ];

    controller.setGroupBySeries(true);

    expect(controller.visible, hasLength(2));
    expect(
      controller.visible
          .firstWhere((group) => group.length == 2)
          .map((copy) => copy.id)
          .toSet(),
      {'one', 'two'},
    );
  });
}
