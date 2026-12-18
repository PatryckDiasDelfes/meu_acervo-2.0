import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/features/catalog/data/book_lookup.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/inventory_controller.dart';

void main() {
  test('capa pessoal também aparece para o ISBN equivalente', () async {
    final box = await Hive.openBox<String>('personal', bytes: Uint8List(0));
    addTearDown(box.close);
    final library = GuestLibrary(() async => box);
    expect(await library.cover('isbn:9780804429573'), isNull);
    await library.save(
      title: 'Livro',
      author: '',
      location: '',
      isbn: '080442957X',
      coverBytes: Uint8List.fromList([1, 2, 3]),
    );
    expect(await library.cover('isbn:9780804429573'), [1, 2, 3]);
  });

  test('ISBN, correspondência exata, autor sem aguardar capa com falha da primeira fonte', () async {
    expect(validIsbn('9788595084741'), isNull);
    expect(validIsbn('0-8044-2957-X'), '080442957X');
    final lookup = BookLookup(
      MockClient(
        (req) async => switch (req.url.host) {
          'openlibrary.org' => http.Response('', 429),
          'brasilapi.com.br' => http.Response(
            '{"isbn":"9788595084742","title":"Teste","authors":["A"]}',
            200,
          ),

          _ => throw StateError('Fonte inesperada'),
        },
      ),
    );
    final result = await lookup.lookup('978-85-9508-474-2');
    expect(result?.author, 'A');
    expect(result?.title, 'Teste');
    lookup.close();
  });
  test('centavos exatos, lacunas de série e cópias duplicadas', () {
    expect(cents('12,50'), 1250);
    expect(cents('3.2'), 320);
    expect(cents('-2'), isNull);
    expect(cents('2.222'), isNull);
    final report = InventoryReport([
      for (final i in [1, 1, 4])
        GuestCopy(
          id: '$i',
          title: 'Livro',
          author: '',
          location: '',
          inventory: Inventory(
            series: 'Obra',
            volume: i,
            total: 5,
            paid: 1999,
            value: 3000,
          ),
        ),
    ]);
    expect(report.paid, 5997);
    expect(report.value, 9000);
    expect(report.missing['obra'], '2–3, 5');
  });
  test(
    'lote preserva dados, falha sem movimento parcial e mantém histórico',
    () async {
      final box = await Hive.openBox<String>('batch', bytes: Uint8List(0));
      addTearDown(box.close);
      final lib = GuestLibrary(() async => box);
      final dest = await lib.createCollection('Outro');
      final books = await lib.save(
        title: 'Teste',
        author: '',
        location: 'A',
        quantity: 3,
        inventory: const Inventory(paid: 1200),
      );
      await lib.customizeShelf('snapshot', 'A', 'Azul');
      expect(await lib.shelves('snapshot'), ['Azul']);
      await expectLater(
        lib.moveMany('snapshot', dest.id, {books.first.id, 'ausente'}, ''),
        throwsStateError,
      );
      expect(await lib.load(), hasLength(3));
      await lib.moveMany(
        'snapshot',
        dest.id,
        books.take(2).map((e) => e.id).toSet(),
        'B',
      );
      expect(await lib.load(), hasLength(1));
      final moved = await lib.load(collectionId: dest.id);
      expect(moved, hasLength(2));
      expect(moved.first.inventory.paid, 1200);
      expect(moved.first.inventory.history.last, contains('Outro'));
    },
  );
}
