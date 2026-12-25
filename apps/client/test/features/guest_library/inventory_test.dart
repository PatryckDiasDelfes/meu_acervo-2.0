import 'package:meu_acervo/core/money/book_currency.dart';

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
            '{"isbn":"9788595084742","title":"Teste","authors":["A"],"publisher":"Cais Editorial","edition":"2ª edição"}',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),

          _ => throw StateError('Fonte inesperada'),
        },
      ),
    );
    final result = await lookup.lookup('978-85-9508-474-2');
    expect(result?.author, 'A');
    expect(result?.title, 'Teste');
    expect(result?.publisher, 'Cais Editorial');
    expect(result?.editionLabel, '2ª edição');
    lookup.close();
  });
  test('centavos exatos, lacunas de série e cópias duplicadas', () {
    expect(BookCurrency.brl.parse('12,50'), 1250);
    expect(BookCurrency.brl.parse('R\$ 1.234,56'), 123456);
    expect(BookCurrency.usd.parse('US\$ 1,234.56'), 123456);
    expect(BookCurrency.usd.format(123456), 'US\$ 1,234.56');
    expect(BookCurrency.brl.parse('3.2'), 320);
    expect(BookCurrency.brl.parse('-2'), isNull);
    expect(BookCurrency.brl.parse('2,222'), isNull);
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
            paidCurrency: i == 4 ? BookCurrency.usd : BookCurrency.brl,
            value: 3000,
          ),
        ),
    ]);
    expect(report.paid.display, r'R$ 39,98 · US$ 19.99');
    expect(report.value.display, r'R$ 90,00');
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

  test('alterações registradas preservam aquisição, avaliação e histórico anteriores', () {
    const original = Inventory(
      series: 'Série original',
      volume: 1,
      total: 3,
      paid: 2590,
      value: 4000,
      source: 'Livraria',
      date: '2026-12-01',
      history: ['2026-12-01 · Compra original'],
    );

    final recorded = original.record('Metadados conferidos');

    expect(recorded.series, original.series);
    expect(recorded.volume, original.volume);
    expect(recorded.total, original.total);
    expect(recorded.paid, original.paid);
    expect(recorded.value, original.value);
    expect(recorded.source, original.source);
    expect(recorded.date, original.date);
    expect(recorded.history, hasLength(2));
    expect(recorded.history.first, '2026-12-01 · Compra original');
    expect(recorded.history.last, contains('Metadados conferidos'));
  });

}
