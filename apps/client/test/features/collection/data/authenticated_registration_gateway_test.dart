import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';
import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_gateway.dart';

class _RecordingApi implements AcervoApi {
  _RecordingApi(this.events);

  final List<String> events;
  final requests = <({String path, Map<String, Object?>? body})>[];

  @override
  Future<Object?> request(
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    bool text = false,
    bool bytes = false,
    bool acceptMissing = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    events.add(path);
    requests.add((path: path, body: body));
    if (path.contains('/registrations/')) {
      return {
        'copyIds': ['copy-1', 'copy-2'],
      };
    }
    return {'saved': true};
  }
}

class _RecordingCoverRepository implements CoverUploadRepository {
  _RecordingCoverRepository(this.events);

  final List<String> events;
  String? editionId;
  Uint8List? bytes;

  @override
  Future<void> save(String editionId, Uint8List bytes) async {
    events.add('cover:$editionId');
    this.editionId = editionId;
    this.bytes = bytes;
  }
}

void main() {
  const edition = Edition(
    id: 'edition-1',
    title: 'Livro de teste',
    workId: 'work-1',
    category: Category.book,
    label: 'Edição comum',
    author: 'Autoria',
    isbn: '9780000000000',
  );

  test(
    'gateway persists registration, each inventory and one edition cover',
    () async {
      final events = <String>[];
      final api = _RecordingApi(events);
      final covers = _RecordingCoverRepository(events);
      final gateway = AuthenticatedRegistrationGateway(
        api: api,
        covers: covers,
      );
      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: BookRegistrationDraft(
          title: 'Livro de teste',
          author: 'Autoria',
          isbn: '9780000000000',
          destinationId: 'collection-1',
          shelf: '',
          quantity: 2,
          condition: 'Muito bom',
          inventory: const RegistrationInventory(
            series: 'Coleção',
            volume: 2,
            total: 10,
            paid: 2590,
            value: 3200,
            date: '2026-12-20',
            source: 'Sebo',
            history: ['Compra registrada', 'Recebido em troca'],
          ),
          coverBytes: Uint8List.fromList([1, 2, 3]),
          operationId: 'registration-1',
        ),
        edition: edition,
        shelfOptions: const {},
        registrationId: 'fallback-registration',
      );

      final result = await gateway.execute(plan);

      expect(events, hasLength(4));
      expect(
        events[0],
        'collection/acervos/collection-1/registrations/registration-1',
      );
      expect(
        events[1],
        startsWith('collection/acervos/collection-1/copies/copy-1/inventory/'),
      );
      expect(
        events[2],
        startsWith('collection/acervos/collection-1/copies/copy-2/inventory/'),
      );
      expect(events[3], 'cover:edition-1');
      expect(api.requests, hasLength(3));
      expect(api.requests[1].body?['history'], [
        'Compra registrada',
        'Recebido em troca',
      ]);
      expect(api.requests[2].body?['history'], [
        'Compra registrada',
        'Recebido em troca',
      ]);
      expect(covers.editionId, 'edition-1');
      expect(covers.bytes, [1, 2, 3]);
      expect(result.copyIds, ['copy-1', 'copy-2']);
      expect(result.inventoryCopyIds, ['copy-1', 'copy-2']);
      expect(result.coverSaved, isTrue);
      expect(result.queued, isFalse);
    },
  );
}
