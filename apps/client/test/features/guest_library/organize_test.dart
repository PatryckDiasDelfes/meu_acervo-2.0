import 'dart:convert';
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
    await lib.save(title: 'Aurora', author: 'Teste', location: 'Sala');
    await lib.save(title: 'Boreal', author: 'Teste', location: '');
    await lib.setPreference(
      'collector:${defaultGuestCollection.id}',
      jsonEncode({
        'wishes': ['Livro desejado'],
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.4)),
          child: child!,
        ),
        home: GuestLibraryPage(library: lib),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      final target = find.text(text).first;
      await tester.scrollUntilVisible(
        target,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(target);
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
    await tap('Desfazer');
    expect(
      (await lib.load()).map((e) => e.location),
      unorderedEquals(['Sala', '']),
    );
    await tap('Organizar');
    await tap('Selecionar resultados');
    await tap('Aplicar etiqueta');
    await tester.enterText(find.byType(TextFormField).last, 'Minha etiqueta');
    await tap('Aplicar');
    final key = 'collector:${defaultGuestCollection.id}';
    final tags = jsonDecode((await lib.preference(key))!) as Map;
    expect(tags['wishes'], ['Livro desejado']);
    expect(
      tags.entries
          .where((entry) => (entry.key as String).startsWith('tag:'))
          .map((entry) => entry.value),
      ['Minha etiqueta', 'Minha etiqueta'],
    );
    await tap('Desfazer');
    final restored = jsonDecode((await lib.preference(key))!) as Map;
    expect(
      restored.entries
          .where((entry) => (entry.key as String).startsWith('tag:'))
          .map((entry) => entry.value),
      ['', ''],
    );
    await tap('Organizar');
    await tap('Selecionar resultados');
    await tap('Editar conservação');
    await tester.enterText(find.byType(TextFormField).last, 'Excelente');
    await tap('Revisar e aplicar');
    expect(
      (await lib.load()).every((copy) => copy.condition == 'Excelente'),
      isTrue,
    );
    await tap('Desfazer');
    expect((await lib.load()).every((copy) => copy.condition.isEmpty), isTrue);

    await tap('Organizar');
    await tap('Selecionar resultados');
    await tap('Editar série e volumes');
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Coleção de teste',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '2');
    await tester.enterText(find.byType(TextFormField).at(2), '5');
    await tap('Revisar e aplicar');
    var seriesCopies = await lib.load();
    expect(
      seriesCopies.every((copy) => copy.inventory.series == 'Coleção de teste'),
      isTrue,
    );
    expect(seriesCopies.every((copy) => copy.inventory.volume == 2), isTrue);
    expect(seriesCopies.every((copy) => copy.inventory.total == 5), isTrue);
    await tap('Desfazer');
    seriesCopies = await lib.load();
    expect(seriesCopies.every((copy) => copy.inventory.series.isEmpty), isTrue);
    await tap('Resumo');
    expect(find.text('Investimento registrado'), findsOneWidget);
  });
}
