import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/catalog_panel.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

import '../../presentation/controllers/library_controller_test.mocks.dart';

void main() {
  testWidgets(
    'catálogo reflete busca assíncrona sem reconstruir a página de origem',
    (tester) async {
      final repo = MockLibraryRepository();
      final result = Completer<LibraryPage<Edition>>();
      when(repo.search('Aurora', null, 0)).thenAnswer((_) => result.future);
      final library = LibraryController(repo, accountId: 'a');
      final query = TextEditingController(text: 'Aurora');
      final busy = ValueNotifier(false);
      addTearDown(library.dispose);
      addTearDown(query.dispose);
      addTearDown(busy.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CatalogPanel(
              library: library,
              query: query,
              busy: busy,
              manual: () {},
              lookup: (_, _) async {},
              cover: (_) {},
              correct: (_) {},
              register: (_) {},
              publish: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buscar'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      result.complete(
        const LibraryPage(
          items: [
            Edition(
              id: '1',
              workId: '2',
              title: 'Aurora do Norte',
              label: '1',
              category: Category.book,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aurora do Norte'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );
}
