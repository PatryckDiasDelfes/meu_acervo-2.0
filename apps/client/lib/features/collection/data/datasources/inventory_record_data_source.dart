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
  int _metadataVersion = 0;
  Map<String, dynamic>? _previous;

  Future<Map<String, dynamic>> load() async {
    final data = await api.request(path) as Map<String, dynamic>;
    _metadataVersion = data['metadataVersion'] as int? ?? 0;
    return data;
  }

  Future<void> save(Inventory inventory, String condition) async {
    final body = inventory.toJson()
      ..remove('history')
      ..['condition'] = condition
      ..['expectedMetadataVersion'] = _metadataVersion;
    if (_previous == null ||
        body.entries.any((item) => _previous![item.key] != item.value)) {
      _id = const Uuid().v4();
    }
    _previous = Map<String, dynamic>.from(body);
    final response = await api.request('$path/$_id', body: body);
    if (response is Map && response['metadataVersion'] is int) {
      _metadataVersion = response['metadataVersion'] as int;
      _previous!['expectedMetadataVersion'] = _metadataVersion;
    }
  }
}
