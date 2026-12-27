import '../../data/offline_library.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:uuid/uuid.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/loans/domain/repositories/organization_repository.dart';

import '../../../guest_library/domain/library_organization.dart';
import 'library_controller.dart';

export '../../data/datasources/inventory_record_data_source.dart'
    show InventoryRecord;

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
  Future<void> removeShelf(String target, String name) async {
    final id = _ids[target]?[name];
    if (id == null) throw const LibraryFailure('Estante indisponível.');
    await api.request(
      'collection/acervos/$target/shelves/$id/remove',
      body: {},
    );
    if (target == selected.id) await load(true);
  }

  @override
  Future<UndoOrganization> moveSelected(
    String target,
    Set<String> ids,
    String shelf,
  ) async {
    final previous = <String?, List<String>>{};
    for (final copy in copies) {
      if (!ids.contains(copy.id)) continue;
      final shelfId = _copyShelves[copy.id];
      if (copy.location.isNotEmpty && shelfId == null) {
        throw const LibraryFailure('Atualize as estantes antes de mover.');
      }
      (previous[shelfId] ??= []).add(copy.id);
    }
    if (previous.values.fold<int>(0, (sum, group) => sum + group.length) !=
        ids.length) {
      throw const LibraryFailure('A seleção mudou. Atualize os exemplares.');
    }
    final resolved = shelf.isEmpty
        ? ''
        : destinationShelf(shelf, await shelves(target));
    final destination = _ids[target]?[resolved];
    await _move(selected.id, target, ids.toList(), destination, [
      for (final id in ids) _copyShelves[id] ?? '-',
    ]);
    return () async {
      while (previous.isNotEmpty) {
        final group = previous.entries.first;
        await _move(
          target,
          selected.id,
          group.value,
          group.key,
          List.filled(group.value.length, destination ?? '-'),
        );
        previous.remove(group.key);
      }
    };
  }

  Future<void> _move(
    String source,
    String destination,
    List<String> ids,
    String? shelf,
    List<String> expected,
  ) async {
    await api.request(
      'collection/acervos/$source/batch',
      body: {
        'destination': destination,
        'ids': ids,
        'shelf': shelf,
        'expectedShelves': expected,
      },
    );
  }

  @override
  bool get canTag => api is OfflineLibrary;

  @override
  Future<UndoOrganization> tagSelected(Set<String> ids, String tag) async {
    final store = api as OfflineLibrary;
    final previous = await store.setCopyTags(selected.id, {
      for (final id in ids) id: tag,
    });
    return () async {
      await store.setCopyTags(selected.id, previous, expected: tag);
    };
  }

  @override
  Future<UndoOrganization> updateConditionSelected(
    Set<String> ids,
    String condition,
  ) async {
    if (condition.length > 80 || ids.isEmpty || ids.length > 100) {
      throw const LibraryFailure('Confira a seleção e a conservação.');
    }
    final selectedCopies = copies
        .where((copy) => ids.contains(copy.id))
        .toList();
    if (selectedCopies.length != ids.length) {
      throw const LibraryFailure('A seleção mudou. Atualize os exemplares.');
    }
    final previous = {
      for (final copy in selectedCopies) copy.id: copy.condition,
    };
    Future<void> apply(Map<String, String> values, {String? expected}) async {
      await api.request(
        'collection/acervos/${selected.id}/batch-condition',
        body: {
          'operationId': const Uuid().v4(),
          'items': [
            for (final entry in values.entries)
              {
                'id': entry.key,
                'condition': entry.value,
                'expectedCondition': expected ?? previous[entry.key] ?? '',
              },
          ],
        },
      );
    }

    await apply({for (final id in ids) id: condition});
    return () => apply(previous, expected: condition);
  }

  @override
  Future<UndoOrganization> updateSeriesSelected(
    Set<String> ids,
    String series,
    int volume,
    int total,
  ) async {
    if (ids.isEmpty || ids.length > 100 || series.length > 120) {
      throw const LibraryFailure('Confira a seleção e os metadados da série.');
    }
    final selectedCopies = copies
        .where((copy) => ids.contains(copy.id))
        .toList();
    if (selectedCopies.length != ids.length) {
      throw const LibraryFailure('A seleção mudou. Atualize os exemplares.');
    }
    final previous = {
      for (final copy in selectedCopies)
        copy.id: {
          'series': copy.inventory.series,
          'volume': copy.inventory.volume,
          'total': copy.inventory.total,
        },
    };
    Future<Map<String, int>> apply(
      Map<String, Map<String, dynamic>> values, {
      Map<String, int>? expectedVersions,
    }) async {
      final response = await api.request(
        '$path/batch-series-metadata',
        body: {
          'operationId': const Uuid().v4(),
          'items': [
            for (final entry in values.entries)
              {
                'id': entry.key,
                'series': entry.value['series'],
                'volume': entry.value['volume'],
                'total': entry.value['total'],
                'expectedVersion':
                    expectedVersions?[entry.key] ??
                    selectedCopies
                        .firstWhere((copy) => copy.id == entry.key)
                        .metadataVersion,
              },
          ],
        },
      ) as Map<String, dynamic>;
      final versions = <String, int>{
        for (final item in (response['items'] as List? ?? const []))
          item['id'] as String: item['version'] as int,
      };
      if (versions.isNotEmpty) return versions;
      await load(true);
      return {
        for (final copy in copies)
          if (values.containsKey(copy.id)) copy.id: copy.metadataVersion,
      };
    }

    final versions = await apply({
      for (final id in ids)
        id: {'series': series.trim(), 'volume': volume, 'total': total},
    });
    await load(true);
    return () async {
      await apply(previous, expectedVersions: versions);
      await load(true);
    };
  }

  final _copyShelves = <String, String?>{};

  @override
  Future<List<GuestCopy>> copiesFor(String collection) async {
    final results = <GuestCopy>[];
    final slice = Stopwatch()..start();
    while (true) {
      final rows = await api.request(
        'collection/acervos/$collection/inventory',
        query: {'offset': '${results.length}'},
      ) as List;
      for (final row in rows) {
        if (collection == selected.id) {
          _copyShelves[row['id'] as String] =
              row['shelfId'] as String? ?? _ids[collection]?[row['location']];
        }
        results.add(
          GuestCopy(
            id: row['id'],
            title: row['title'],
            author: row['author'] ?? '',
            location: row['location'] ?? '',
            inventory: Inventory.fromJson(row),
            condition: row['condition'] as String? ?? '',
            metadataVersion: row['metadataVersion'] as int? ?? 0,
          ),
        );
      }
      if (rows.length < 200) break;
      if (slice.elapsedMilliseconds >= 5) {
        await Future<void>.delayed(Duration.zero);
        slice.reset();
      }
    }
    return results;
  }

  Future<void> load(bool organize) async {
    if (organize) locations = await shelves(selected.id);
    _copyShelves.clear();
    final results = await copiesFor(selected.id);
    copies
      ..clear()
      ..addAll(results);
  }
}
