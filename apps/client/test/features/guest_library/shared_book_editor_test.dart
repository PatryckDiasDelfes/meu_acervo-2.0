import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart';
import 'package:meu_acervo/features/guest_library/presentation/pages/book_form_page.dart';

void main() {
  for (final connected in [false, true]) {
    testWidgets('editor compartilhado salva o exemplar, conta: $connected', (
      tester,
    ) async {
      final library = GuestLibrary(() async => throw StateError('offline'));
      BookEdit? result;
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.push<BookEdit>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BookFormPage(
                        library: library,
                        selected: defaultGuestCollection,
                        locations: const ['Sala'],
                        collections: const [defaultGuestCollection],
                        copy: const GuestCopy(
                          id: 'copy',
                          title: 'Livro de teste',
                          author: 'Autora',
                          location: 'Sala',
                          condition: 'Bom',
                          workId: 'work-shared-editor',
                        ),
                        currentCover: const SizedBox(width: 88, height: 132),
                        saveConnected: connected
                            ? (edit) async {
                                attempts++;
                                expect(edit.book.condition, 'Ótimo');
                                if (attempts == 1) {
                                  throw const LibraryFailure(
                                    'Tente novamente.',
                                  );
                                }
                              }
                            : null,
                        editMetadata: connected ? () {} : null,
                      ),
                    ),
                  );
                },
                child: const Text('Abrir edição'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir edição'));
      await tester.pumpAndSettle();
      for (final label in [
        'Editar livro',
        'Identificação do livro',
        'Capa do livro',
        'Organização deste exemplar',
        'Inventário',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(
        tester
            .widget<TextFormField>(find.widgetWithText(TextFormField, 'Título'))
            .controller
            ?.text,
        'Livro de teste',
      );
      final condition = find.widgetWithText(
        TextFormField,
        'Estado de conservação',
      );
      await tester.ensureVisible(condition);
      await tester.enterText(condition, 'Ótimo');
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      if (connected) {
        expect(find.text('Tente novamente.'), findsOneWidget);
        expect(find.text('Ótimo'), findsOneWidget);
        await tester.tap(find.text('Salvar alterações'));
        await tester.pumpAndSettle();
        expect(attempts, 2);
      }
      expect(result?.book.condition, 'Ótimo');
      expect(result?.book.location, 'Sala');
      expect(result?.book.workId, 'work-shared-editor');
    });
  }
}
