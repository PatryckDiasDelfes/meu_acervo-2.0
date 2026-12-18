import 'package:uuid/uuid.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';

/// Persists the inventory history of a single physical copy.
class InventoryRecord {
  InventoryRecord(this.api, String collection, String copy)
    : path = 'collection/acervos/$collection/copies/$copy/inventory';

  final AcervoApi api;
  final String path;
  String? _id;
  Map<String, dynamic>? _previous;

  Future<Map<String, dynamic>> load() async =>
      await api.request(path) as Map<String, dynamic>;

  Future<void> save(Inventory inventory, String condition) async {
    final body = inventory.toJson()
      ..remove('history')
      ..['condition'] = condition;
    if (_previous == null ||
        body.entries.any((item) => _previous![item.key] != item.value)) {
      _id = const Uuid().v4();
    }
    _previous = body;
    await api.request('$path/$_id', body: body);
  }
}
Formatted 1 file (0 changed) in 0.00 seconds.
