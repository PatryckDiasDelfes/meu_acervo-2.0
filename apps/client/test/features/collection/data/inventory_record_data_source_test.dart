import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/datasources/inventory_record_data_source.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';

class _RecordingApi implements AcervoApi {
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
    requests.add((path: path, body: body));
    return {'saved': true};
  }
}

void main() {
  test(
    'preserves textual history and reuses the operation id for identical retry',
    () async {
      final api = _RecordingApi();
      final record = InventoryRecord(api, 'collection-1', 'copy-1');
      const inventory = Inventory(
        series: 'Coleção',
        volume: 2,
        total: 10,
        paid: 2590,
        value: 3200,
        date: '2026-12-20',
        source: 'Sebo',
        history: ['Compra registrada', 'Recebido em troca'],
      );

      await record.save(inventory, 'Muito bom');
      await record.save(inventory, 'Muito bom');

      expect(api.requests, hasLength(2));
      expect(api.requests[0].path, api.requests[1].path);
      expect(api.requests[0].body?['history'], [
        'Compra registrada',
        'Recebido em troca',
      ]);
      expect(api.requests[1].body?['history'], [
        'Compra registrada',
        'Recebido em troca',
      ]);
      expect(api.requests[0].body?['condition'], 'Muito bom');
    },
  );
}
