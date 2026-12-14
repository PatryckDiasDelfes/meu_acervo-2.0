import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';

void main() {
  testWidgets('organiza o lote e abre resumo em tela compacta', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = await Hive.openBox<String>('compact', bytes: Uint8List(0));
    addTearDown(box.close);
    final lib = GuestLibrary(() async => box);
    await lib.save(
      title: 'Aurora',
      author: 'Teste',
      location: 'Sala',
      quantity: 2,
    );
    await tester.pumpWidget(MaterialApp(home: GuestLibraryPage(library: lib)));
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).first);
      await tester.tap(find.text(text).first);
      await tester.pumpAndSettle();
    }

    await tap('Organizar');
    await tap('+ Criar estante');
    await tester.enterText(find.byType(TextFormField).last, 'Livros favoritos');
    await tap('Salvar');
    await tap('Selecionar resultados');
    await tap('Mover selecionados (2)');
    await tap('Mover');
    expect(
      (await lib.load()).every((e) => e.location == 'Livros favoritos'),
      isTrue,
    );
    await tap('Resumo');
    expect(find.text('Investimento registrado'), findsOneWidget);
  });
}
