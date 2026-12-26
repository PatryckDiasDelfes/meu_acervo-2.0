import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/connected_book_edit_controller.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/loans/domain/entities/organization.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

class _Organization extends Fake implements OrganizationRepository {
  @override
  Future<List<Shelf>> loadShelves(String acervoId) async => [
    Shelf(id: '$acervoId-shelf', name: 'Sala'),
  ];

  @override
  Future<CopyLocation> loadCopyLocation(String acervoId, String copyId) async =>
      CopyLocation(shelf: (await loadShelves(acervoId)).single, loaned: false);
}

void main() {
  test('envia bytes da capa ao salvar a edição do exemplar', () async {
    final writes = <({String path, Map<String, dynamic> body})>[];
    final api = AcervoApi(
      'https://test.invalid',
      MockClient((request) async {
        if (request.method == 'PUT') {
          writes.add((path: request.url.path, body: jsonDecode(request.body)));
        }
        return http.Response('{}', 200);
      }),
      () => 'test',
    );
    final editor = ConnectedBookEditController(
      api: api,
      organization: _Organization(),
      collection: 'old',
      copy: const Copy(
        id: 'copy',
        ordinal: 1,
        quantity: 1,
        edition: Edition(
          id: 'edition',
          workId: 'work',
          title: 'Livro',
          category: Category.book,
          label: 'Primeira',
        ),
      ),
    );
    final initial = await editor.load();
    expect(initial.book.workId, 'work');
    final bytes = [1, 2, 3, 4, 5];
    await editor.save((
      book: initial.book,
      cover: Uint8List.fromList(bytes),
      destination: 'old',
      quantity: 1,
    ));
    expect(writes, hasLength(1));
    expect(writes.single.path, endsWith('/catalog/editions/edition/cover'));
    expect(writes.single.body['data'], base64Encode(bytes));
  });

  test(
    'salva conservação e move exemplar com a estante de origem esperada',
    () async {
      final writes = <({String path, Map<String, dynamic> body})>[];
      final api = AcervoApi(
        'https://test.invalid',
        MockClient((request) async {
          if (request.method == 'PUT') {
            writes.add((
              path: request.url.path,
              body: jsonDecode(request.body),
            ));
          }
          return http.Response('{}', 200);
        }),
        () => 'test',
      );
      final editor = ConnectedBookEditController(
        api: api,
        organization: _Organization(),
        collection: 'old',
        copy: const Copy(
          id: 'copy',
          ordinal: 1,
          quantity: 1,
          edition: Edition(
            id: 'edition',
            workId: 'work',
            title: 'Livro',
            category: Category.book,
            label: 'Primeira',
          ),
        ),
      );
      final initial = await editor.load();
      expect(initial.book.location, 'Sala');
      expect(initial.book.workId, 'work');

      await editor.save((
        book: initial.book,
        cover: null,
        destination: 'old',
        quantity: 1,
      ));
      expect(writes, isEmpty);

      await editor.shelves('new');
      await editor.save((
        book: const GuestCopy(
          id: 'copy',
          title: 'Livro',
          author: '',
          location: 'Sala',
          condition: 'Bom',
          inventory: Inventory(),
        ),
        cover: null,
        destination: 'new',
        quantity: 1,
      ));
      expect(writes.first.path, contains('/old/copies/copy/inventory/'));
      expect(writes.first.body['condition'], 'Bom');
      expect(writes.last.path, endsWith('/old/batch'));
      expect(writes.last.body['shelf'], 'new-shelf');
      expect(writes.last.body['expectedShelves'], ['old-shelf']);
    },
  );
}
