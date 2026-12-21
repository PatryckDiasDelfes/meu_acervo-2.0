import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';

void main() {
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
    await tester.enterText(fields.first, 'Aurora');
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
      await tester.enterText(fields.first, 'Aurora');
      await tester.enterText(fields.at(3), '2');
      await tester.ensureVisible(find.text('Salvar livro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar livro'));
      await tester.pumpAndSettle();

      await tester.pumpAndSettle();
      expect(find.text('Aurora'), findsOneWidget);
      await tester.tap(find.text('Aurora'));
      await tester.pumpAndSettle();
      expect(find.text('Editar informações'), findsOneWidget);
      expect(find.text('Exemplares (2)'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Exemplar 2'), 160);
      expect(find.text('Sem estante'), findsNWidgets(2));
    },
  );
}
