import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/datasources/inventory_record_data_source.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';

class _UnusedClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnimplementedError('The API request is overridden in this test.');
  }
}

class _RecordingApi extends AcervoApi {
  _RecordingApi()
    : super('https://example.invalid', _UnusedClient(), () => 'test-token');

  final calls = <({String path, Map<String, Object?>? body})>[];
  int metadataVersion = 0;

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
    calls.add((path: path, body: body));
    return {'events': <Object>[], 'metadataVersion': metadataVersion};
  }
}

void main() {
  test('loads the selected copy inventory endpoint', () async {
    final api = _RecordingApi();
    final record = InventoryRecord(api, 'collection-1', 'copy-2');

    await record.load();

    expect(
      api.calls.single.path,
      'collection/acervos/collection-1/copies/copy-2/inventory',
    );
  });

  test(
    'envia a versão de metadados carregada para evitar sobrescrita',
    () async {
      final api = _RecordingApi()..metadataVersion = 4;
      final record = InventoryRecord(api, 'collection-1', 'copy-2');

      await record.load();
      await record.save(Inventory(), 'Bom');

      expect(api.calls.last.body?['expectedMetadataVersion'], 4);
    },
  );

  test('writes inventory without legacy history payload', () async {
    final api = _RecordingApi();
    final record = InventoryRecord(api, 'collection-1', 'copy-2');

    await record.save(Inventory(), 'Bom');

    final call = api.calls.single;
    expect(
      call.path,
      startsWith('collection/acervos/collection-1/copies/copy-2/inventory/'),
    );
    expect(call.body?['condition'], 'Bom');
    expect(call.body?.containsKey('history'), isFalse);
  });
}
