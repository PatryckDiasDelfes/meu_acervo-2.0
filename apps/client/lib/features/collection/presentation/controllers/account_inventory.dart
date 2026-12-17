import 'package:uuid/uuid.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

import '../../../guest_library/presentation/controllers/organizer.dart';
import 'library_controller.dart';

class AccountInventory implements Organizer {
  AccountInventory(this.api, this.repo, LibraryController library)
    : selected = (id: library.selected!.id, name: library.selected!.name),
      collections = [for (final a in library.acervos) (id: a.id, name: a.name)];
  final AcervoApi api;
  final OrganizationRepository repo;
  @override
  final GuestCollection selected;
  @override
  final List<GuestCollection> collections;
  @override
  final List<GuestCopy> copies = [];
  @override
  List<String> locations = [];
  @override
  bool get canRename => true;
  @override
  int get limit => 100;
  String get path => 'collection/acervos/${selected.id}';
  final _ids = <String, Map<String, String>>{};
  @override
  Future<List<String>> shelves(String target) async {
    final items = await repo.loadShelves(target);
    final names = <String, String>{};
    for (final shelf in items) {
      var name = shelf.name;
      if (names.containsKey(name)) name += ' · ${shelf.id}';
      names[name] = shelf.id;
    }
    _ids[target] = names;
    return names.keys.toList();
  }

  @override
  Future<void> customize(String target, String? old, String name) async {
    if (name.isEmpty || _ids[target]!.containsKey(name)) throw ArgumentError();
    if (old == null) {
      await repo.createShelf(target, const Uuid().v4(), name);
    } else {
      final id = _ids[target]![old]!;
      await api.request(
        'collection/acervos/$target/shelves/$id/name',
        body: {'name': name},
      );
      if (target == selected.id) {
        await load(true);
      }
    }
  }

  @override
  Future<void> moveSelected(
    String target,
    Set<String> ids,
    String shelf,
  ) async {
    await api.request(
      '$path/batch',
      body: {
        'destination': target,
        'ids': ids.toList(),
        'shelf': shelf.isEmpty ? null : _ids[target]![shelf]!,
      },
    );
  }

  Future<void> load(bool organize) async {
    final results = <GuestCopy>[];
    final slice = Stopwatch()..start();
    while (true) {
      final rows = await api.request(
        '$path/inventory',
        query: {'offset': '${results.length}'},
      ) as List;
      for (final row in rows) {
        results.add(
          GuestCopy(
            id: row['id'],
            title: row['title'],
            author: row['author'] ?? '',
            location: row['location'] ?? '',
            inventory: Inventory.fromJson(row),
          ),
        );
      }
      if (rows.length < 200) break;
      if (slice.elapsedMilliseconds >= 5) {
        await Future<void>.delayed(Duration.zero);
        slice.reset();
      }
    }
    copies
      ..clear()
      ..addAll(results);
    if (organize) locations = await shelves(selected.id);
  }
}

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
