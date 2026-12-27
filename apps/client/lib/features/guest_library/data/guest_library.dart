import 'package:meu_acervo/core/storage/app_hive.dart';

import '../../catalog/data/isbn.dart';

import 'package:meu_acervo/core/performance/cover_cache.dart';
import 'package:flutter/foundation.dart' show compute;

import 'inventory.dart';

import 'package:meu_acervo/shared/domain/library_grouping.dart';

import 'package:crypto/crypto.dart';

import 'dart:typed_data';
import 'dart:convert';

import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';

class GuestCopy {
  const GuestCopy({
    required this.id,
    required this.title,
    required this.author,
    required this.location,
    this.inventory = const Inventory(),
    this.workId,
    this.localEditionId,
    this.isbn = '',
    this.publisher = '',
    this.editionLabel = '',
    this.condition = '',
    this.metadataVersion = 0,
  });

  final Inventory inventory;

  /// Canonical catalog work identity, when known. Null for legacy/manual rows.
  final String? workId;

  /// Stable local edition identity shared by copies registered together.
  final String? localEditionId;
  final String id;
  final String title;
  final String author;
  final String location;
  final String isbn, publisher, editionLabel;
  final String condition;
  final int metadataVersion;

  String get editionKey => LibraryGrouping.editionKey(
    isbn: isbn,
    title: title,
    author: author,
    editionId: id,
  );

  String get groupingKey => LibraryGrouping.guestEditionKey(
    isbn: isbn13(isbn) ?? isbn,
    localEditionId: localEditionId,
    copyId: id,
  );

  factory GuestCopy.fromJson(Map<String, dynamic> row) => GuestCopy(
    inventory: Inventory.fromJson(row['inventory'] ?? {}),
    workId: row['workId'] as String?,
    localEditionId: row['localEditionId'] as String?,
    id: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    isbn: row['isbn'] as String? ?? '',
    publisher: row['publisher'] as String? ?? '',
    editionLabel: row['editionLabel'] as String? ?? '',
    condition: row['condition'] as String? ?? '',
    metadataVersion: row['metadataVersion'] as int? ?? 0,
    location: row['location'] as String,
  );

  Map<String, dynamic> toJson() => {
    'inventory': inventory.toJson(),
    if (workId?.trim().isNotEmpty ?? false) 'workId': workId,
    if (localEditionId?.trim().isNotEmpty ?? false)
      'localEditionId': localEditionId,
    'id': id,
    'title': title,
    'author': author,
    'location': location,
    'isbn': isbn,
    if (publisher.isNotEmpty) 'publisher': publisher,
    if (editionLabel.isNotEmpty) 'editionLabel': editionLabel,
    'condition': condition,
    'metadataVersion': metadataVersion,
  };
}

const defaultGuestCollection = (id: 'snapshot', name: 'Meu Acervo');
typedef GuestCollection = ({String id, String name});

class GuestLibrary {
  GuestLibrary(this._open);
  final _cache = CoverCache();
  int coverRevision = 0;
  String _coverId(String key) => 'cover-${sha256.convert(utf8.encode(key))}';
  String _coverReference(String id) => 'personal-cover:$id';

  Future<void> removePersonalCover(String id) => _write((box) async {
    await box.delete(_coverReference(id));
    coverRevision++;
  });

  Future<Uint8List?> personalCoverFor(GuestCopy copy) async {
    final key = (await _open()).get(_coverReference(copy.id));
    return key == null ? null : cover(key);
  }

  Future<Uint8List?> coverFor(GuestCopy copy) async {
    final personal = (await _open()).get(_coverReference(copy.id));
    return cover(personal ?? copy.editionKey);
  }

  Future<Uint8List?> cover(String key) async {
    final exact = await _readCover(key);
    if (exact != null) return exact;
    if (key.startsWith('isbn:')) {
      final isbn = key.substring(5);
      final alternate = isbn.length == 10 ? isbn13(isbn) : isbn10(isbn);
      return alternate == null ? null : _readCover('isbn:$alternate');
    }
    // Older snapshots used the raw JSON tuple as the cover-cache key.
    // The shared edition identity adds a namespace, so keep old covers readable.
    if (key.startsWith('work-edition:')) {
      return _readCover(key.substring('work-edition:'.length));
    }
    return null;
  }

  Future<Uint8List?> _readCover(String key) {
    final id = _coverId(key);
    return _cache.load(id, () async {
      final encoded = (await _open()).get(id);
      if (encoded == null) return null;
      if (encoded.length > 128000) return compute(base64Decode, encoded);
      return base64Decode(encoded);
    });
  }

  factory GuestLibrary.local() =>
      GuestLibrary(() => AppHive.openBox<String>('guest_library'));

  factory GuestLibrary.accountDrafts(String owner) =>
      GuestLibrary(() => AppHive.openBox<String>('account_book_drafts_$owner'));

  final Future<Box<String>> Function() _open;
  Future<void> _writes = Future<void>.value();

  String? _lastSnapshot;
  Future<List<GuestCopy>>? _lastDecodedSnapshot;

  Future<List<GuestCopy>> load({String collectionId = 'snapshot'}) async {
    final stored = (await _open()).get(collectionId);
    if (stored == null) return [];
    if (stored.length <= 250000) return _decode(stored);
    if (identical(stored, _lastSnapshot) && _lastDecodedSnapshot != null) {
      return List.of(await _lastDecodedSnapshot!);
    }
    _lastSnapshot = stored;
    final decoded = compute(_decode, stored);
    _lastDecodedSnapshot = decoded;
    try {
      return List.of(await decoded);
    } catch (_) {
      if (identical(decoded, _lastDecodedSnapshot)) {
        _lastSnapshot = null;
        _lastDecodedSnapshot = null;
      }
      rethrow;
    }
  }

  Future<List<GuestCollection>> collections() async =>
      _collections(await _open());

  List<GuestCollection> _collections(Box<String> box) {
    final stored = box.get('collections');
    if (stored == null) return [defaultGuestCollection];
    return (jsonDecode(stored) as List).map((row) {
      final item = row as Map<String, dynamic>;
      if (item['id'] == 'snapshot') return defaultGuestCollection;
      return (id: item['id'] as String, name: item['name'] as String);
    }).toList();
  }

  Future<GuestCollection> createCollection(String name) => _write((box) async {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    final collection = (id: const Uuid().v4(), name: name.trim());
    final collections = [..._collections(box), collection];
    await box.put(
      'collections',
      jsonEncode([
        for (final item in collections) {'id': item.id, 'name': item.name},
      ]),
    );
    return collection;
  });

  List<GuestCopy> _read(Box<String> box, String collectionId) {
    final stored = box.get(collectionId);
    if (stored == null) return [];
    return _decode(stored);
  }

  static List<GuestCopy> _decode(String stored) {
    final data = jsonDecode(stored);
    if (data is! Map<String, dynamic> || data['version'] != 1) {
      throw const FormatException('Formato do acervo local desconhecido.');
    }
    return (data['copies'] as List)
        .cast<Map<String, dynamic>>()
        .map(GuestCopy.fromJson)
        .toList();
  }

  String export(List<GuestCopy> copies) => _encode(copies);
  static Future<String> _encodeAsync(List<GuestCopy> books) async =>
      books.length >= 1000 ? await compute(_encode, books) : _encode(books);
  static String _encode(List<GuestCopy> copies) => jsonEncode({
    'format': 'meu-acervo-visitante',
    'version': 1,
    'copies': copies.map((copy) => copy.toJson()).toList(),
  });

  Future<List<GuestCopy>> save({
    String collectionId = 'snapshot',
    String? id,
    String? destination,
    Inventory? inventory,
    String? workId,
    int quantity = 1,
    Uint8List? coverBytes,
    String isbn = '',
    String? publisher,
    String? editionLabel,
    String condition = '',
    required String title,
    required String author,
    required String location,
  }) => _write((box) async {
    final target = destination ?? collectionId;
    final ids = _collections(box).map((item) => item.id).toSet();
    if (!ids.contains(collectionId) || !ids.contains(target)) {
      throw StateError('Acervo local indisponível.');
    }
    if (title.trim().isEmpty) throw ArgumentError.value(title, 'title');
    if (quantity < 1 || quantity > 1000 || (id != null && quantity != 1)) {
      throw ArgumentError.value(quantity, 'quantity');
    }
    final source = await load(collectionId: collectionId);
    final copies = target == collectionId
        ? source
        : await load(collectionId: target);
    final previous = id == null
        ? null
        : source.where((c) => c.id == id).firstOrNull;
    if (id != null &&
        target != collectionId &&
        copies.any((copy) => copy.id == id)) {
      throw StateError('Exemplar já existe no acervo de destino.');
    }
    final meta = inventory ?? previous?.inventory ?? const Inventory();
    final changes = [
      if (previous == null ||
          previous.inventory.paid != meta.paid ||
          previous.inventory.paidCurrency != meta.paidCurrency ||
          previous.inventory.date != meta.date ||
          previous.inventory.source != meta.source)
        'Aquisição: ${meta.date} ${meta.source} · ${meta.paidCurrency.format(meta.paid)}',
      if (previous?.condition != condition.trim() &&
          (previous != null || condition.trim().isNotEmpty))
        'Conservação: ${condition.trim().isEmpty ? "não informada" : condition.trim()}',
      if ((previous?.inventory.value != meta.value ||
              previous?.inventory.valueCurrency != meta.valueCurrency) &&
          (previous != null || meta.value > 0))
        'Avaliação: ${meta.valueCurrency.format(meta.value)}',
      if (previous?.location != location.trim() || target != collectionId)
        'Local: ${_collections(box).firstWhere((c) => c.id == target).name} · ${location.trim().isEmpty ? "Sem estante" : location.trim()}',
    ];
    final updated = changes.isEmpty ? meta : meta.record(changes.join(' • '));
    final sameLocalIdentity =
        previous != null &&
        previous.title.trim().toLowerCase() == title.trim().toLowerCase() &&
        previous.author.trim().toLowerCase() == author.trim().toLowerCase();
    final localEditionId = sameLocalIdentity
        ? previous.localEditionId
        : (id == null ? const Uuid().v4() : null);
    GuestCopy build() => GuestCopy(
      inventory: updated,
      workId: workId ?? previous?.workId,
      localEditionId: localEditionId,
      id: id ?? const Uuid().v4(),
      title: title.trim(),
      author: author.trim(),
      location: location.trim(),
      isbn: isbn.trim(),
      publisher: publisher?.trim() ?? previous?.publisher ?? '',
      editionLabel: editionLabel?.trim() ?? previous?.editionLabel ?? '',
      condition: condition.trim(),
      metadataVersion: previous?.metadataVersion ?? 0,
    );
    final saved = id == null
        ? List.generate(quantity, (_) => build())
        : [build()];
    if (id == null) {
      copies.addAll(saved);
    } else {
      final index = source.indexWhere((item) => item.id == id);
      if (index < 0) throw StateError('Exemplar removido.');
      if (target == collectionId) {
        source[index] = saved.single;
      } else {
        source.removeAt(index);
        copies.add(saved.single);
      }
    }
    final coverWrites = <String, String>{};
    if (coverBytes != null) {
      final key = 'personal:${sha256.convert(coverBytes)}';
      final storageKey = _coverId(key);
      if (!box.containsKey(storageKey)) {
        coverWrites[storageKey] = base64Encode(coverBytes);
      }
      for (final copy in saved) {
        coverWrites[_coverReference(copy.id)] = key;
      }
      _cache.remove(storageKey);
    } else if (previous != null &&
        previous.editionKey != saved.single.editionKey &&
        !box.containsKey(_coverReference(previous.id)) &&
        await cover(previous.editionKey) != null) {
      coverWrites[_coverReference(previous.id)] = previous.editionKey;
    }
    await box.putAll({
      ...coverWrites,
      collectionId: await _encodeAsync(source),
      if (target != collectionId) target: await _encodeAsync(copies),
    });
    if (coverWrites.isNotEmpty) coverRevision++;
    return source;
  });

  /// Applies canonical work IDs only when they came from a selected internal
  /// catalog edition. Existing conflicting identities are never overwritten.
  Future<void> assignCanonicalWorkIds(
    String collection,
    Map<String, String> assignments,
  ) => _write((box) async {
    if (assignments.isEmpty) return;
    if (assignments.length > 1000 ||
        assignments.values.any((id) => id.trim().isEmpty)) {
      throw ArgumentError('Identidade de obra inválida.');
    }
    final copies = _read(box, collection);
    final byId = {for (final copy in copies) copy.id: copy};
    for (final entry in assignments.entries) {
      final copy = byId[entry.key];
      if (copy == null) throw StateError('O exemplar local não existe mais.');
      final current = copy.workId?.trim();
      if (current != null &&
          current.isNotEmpty &&
          current.toLowerCase() != entry.value.trim().toLowerCase()) {
        throw StateError('O exemplar já possui outra identidade de obra.');
      }
    }
    var changed = false;
    final updated = [
      for (final copy in copies)
        if (!assignments.containsKey(copy.id) ||
            copy.workId?.trim().toLowerCase() ==
                assignments[copy.id]!.trim().toLowerCase())
          copy
        else
          GuestCopy(
            id: copy.id,
            workId: assignments[copy.id]!.trim(),
            localEditionId: copy.localEditionId,
            title: copy.title,
            author: copy.author,
            location: copy.location,
            inventory: copy.inventory,
            isbn: copy.isbn,
            publisher: copy.publisher,
            editionLabel: copy.editionLabel,
            condition: copy.condition,
            metadataVersion: copy.metadataVersion,
          ),
    ];
    changed = updated.any((copy) => !identical(copy, byId[copy.id]));
    if (changed) await box.put(collection, await _encodeAsync(updated));
  });

  Future<Map<String, Map<String, dynamic>>> setCopySeriesMetadata(
    String collection,
    Map<String, Map<String, dynamic>> metadata, {
    Map<String, int>? expectedVersions,
  }) => _write((box) async {
    if (metadata.isEmpty || metadata.length > 100) {
      throw ArgumentError('Seleção inválida');
    }
    final copies = _read(box, collection);
    final selected = <String, GuestCopy>{};
    for (final entry in metadata.entries) {
      final copy = copies.where((item) => item.id == entry.key).firstOrNull;
      final values = entry.value;
      final series = (values['series'] as String? ?? '').trim();
      final volume = values['volume'] as int? ?? 0;
      final total = values['total'] as int? ?? 0;
      if (copy == null ||
          (expectedVersions != null &&
              copy.metadataVersion != expectedVersions[entry.key]) ||
          (series.isEmpty
              ? volume != 0 || total != 0
              : volume < 1 ||
                    volume > 10000 ||
                    total < 0 ||
                    total > 10000 ||
                    (total > 0 && total < volume))) {
        throw StateError('Os metadados mudaram. Atualize a seleção.');
      }
      selected[entry.key] = copy;
    }
    final previous = <String, Map<String, dynamic>>{};
    for (final entry in metadata.entries) {
      final copy = selected[entry.key]!;
      final version = copy.metadataVersion + 1;
      previous[entry.key] = {
        'series': copy.inventory.series,
        'volume': copy.inventory.volume,
        'total': copy.inventory.total,
        'expectedVersion': version,
      };
      final values = entry.value;
      final inventory = Inventory(
        series: (values['series'] as String? ?? '').trim(),
        volume: values['volume'] as int? ?? 0,
        total: values['total'] as int? ?? 0,
        paid: copy.inventory.paid,
        value: copy.inventory.value,
        paidCurrency: copy.inventory.paidCurrency,
        valueCurrency: copy.inventory.valueCurrency,
        date: copy.inventory.date,
        source: copy.inventory.source,
        history: copy.inventory.history,
      );
      final index = copies.indexWhere((item) => item.id == entry.key);
      copies[index] = GuestCopy(
        workId: copy.workId,
        localEditionId: copy.localEditionId,
        id: copy.id,
        title: copy.title,
        author: copy.author,
        location: copy.location,
        inventory: inventory,
        isbn: copy.isbn,
        publisher: copy.publisher,
        editionLabel: copy.editionLabel,
        condition: copy.condition,
        metadataVersion: version,
      );
    }
    await box.put(collection, await _encodeAsync(copies));
    return previous;
  });

  Future<List<GuestCopy>> moveMany(
    String source,
    String target,
    Set<String> ids,
    String shelf, {
    Map<String, String>? restoreShelves,
    String? expectedShelf,
  }) => _write((box) async {
    final collections = _collections(box);
    final destination = collections.firstWhere((c) => c.id == target);
    if (!collections.any((c) => c.id == source) ||
        ids.isEmpty ||
        shelf.length > 120) {
      throw ArgumentError();
    }
    final original = _read(box, source);
    final selected = original.where((c) => ids.contains(c.id)).toList();
    if (selected.length != ids.length ||
        (expectedShelf != null &&
            selected.any((copy) => copy.location != expectedShelf))) {
      throw StateError('Seleção desatualizada');
    }
    final remaining = original.where((c) => !ids.contains(c.id)).toList();
    final to = source == target ? remaining : _read(box, target);
    if (to.any((c) => ids.contains(c.id))) {
      throw StateError('Exemplar repetido');
    }
    for (final copy in selected) {
      final location = restoreShelves?[copy.id] ?? shelf;
      to.add(
        GuestCopy.fromJson({
          ...copy.toJson(),
          'location': location,
          'inventory': copy.inventory
              .record(
                'Movido para ${destination.name} · ${location.isEmpty ? "Sem estante" : location}',
              )
              .toJson(),
        }),
      );
    }
    await box.putAll({
      source: export(remaining),
      if (source != target) target: export(to),
    });
    return remaining;
  });

  Future<List<String>> shelves(
    String collection, {
    List<GuestCopy>? loaded,
  }) async {
    final box = await _open();
    final saved = jsonDecode(box.get('shelves:$collection') ?? '[]') as List;
    return {
      ...saved.cast<String>(),
      ...(loaded ?? await load(collectionId: collection))
          .map((c) => c.location)
          .where((s) => s.isNotEmpty),
    }.toList()..sort();
  }

  Future<void> removeShelf(String collection, String name) =>
      _write((box) async {
        final names = await shelves(collection);
        if (!names.remove(name)) return;
        Future<String> clearLocation(String key) => _encodeAsync([
          for (final copy in _read(box, key))
            if (copy.location == name)
              GuestCopy.fromJson({...copy.toJson(), 'location': ''})
            else
              copy,
        ]);
        final trash = 'trash:$collection';
        await box.putAll({
          'shelves:$collection': jsonEncode(names),
          collection: await clearLocation(collection),
          if (box.containsKey(trash)) trash: await clearLocation(trash),
        });
      });

  Future<void> customizeShelf(String collection, String? old, String name) =>
      _write((box) async {
        final names = await shelves(collection);
        if (name.isEmpty ||
            name.length > 120 ||
            names.any(
              (n) => n != old && n.toLowerCase() == name.toLowerCase(),
            )) {
          throw ArgumentError('Nome indisponível');
        }
        names.remove(old);
        names.add(name);
        final copies = _read(box, collection);
        if (old != null) {
          for (final (i, c) in copies.indexed) {
            if (c.location == old) {
              copies[i] = GuestCopy.fromJson({...c.toJson(), 'location': name});
            }
          }
        }
        await box.putAll({
          'shelves:$collection': jsonEncode(names),
          collection: export(copies),
        });
      });

  Future<List<GuestCopy>> remove(
    String id, {
    String collectionId = 'snapshot',
  }) => _write((box) async {
    final copies = _read(box, collectionId);
    final removed = copies.firstWhere((c) => c.id == id);
    copies.remove(removed);
    await box.putAll({
      collectionId: export(copies),
      'trash:$collectionId': export([
        removed,
        ..._read(box, 'trash:$collectionId'),
      ]),
    });
    return copies;
  });

  Future<List<GuestCopy>> trash(String id) async =>
      _read(await _open(), 'trash:$id');
  Future<void> restore(String collection, String id) => _write((box) async {
    final trash = _read(box, 'trash:$collection');
    final copy = trash.firstWhere((e) => e.id == id);
    final books = _read(box, collection);
    if (books.any((e) => e.id == id)) throw StateError('Exemplar já existe');
    trash.remove(copy);
    await box.putAll({
      collection: export([...books, copy]),
      'trash:$collection': export(trash),
    });
  });

  Future<int> importBooks(String collection, List<GuestCopy> data) =>
      _write((box) async {
        final books = _read(box, collection);
        final ids = {
          for (final item in _collections(box))
            for (final c in [
              ..._read(box, item.id),
              ..._read(box, 'trash:${item.id}'),
            ])
              c.id,
        };
        final added = data.where((c) => ids.add(c.id)).toList();
        if (added.isNotEmpty) {
          await box.putAll({
            'backup:$collection': export(books),
            collection: export([...books, ...added]),
          });
        }
        return added.length;
      });
  Future<Map<String, String>> setCopyTags(
    String collection,
    Map<String, String> tags, {
    String? expected,
  }) => _write((box) async {
    final key = 'pref:collector:$collection';
    final annotations = Map<String, dynamic>.from(
      jsonDecode(box.get(key) ?? '{}') as Map,
    );
    final available = _read(box, collection).map((copy) => copy.id).toSet();
    final before = {
      for (final id in tags.keys) id: (annotations['tag:$id'] as String?) ?? '',
    };
    if (!available.containsAll(tags.keys) ||
        (expected != null && before.values.any((tag) => tag != expected))) {
      throw StateError('As etiquetas ou os exemplares mudaram.');
    }
    for (final entry in tags.entries) {
      annotations['tag:${entry.key}'] = entry.value;
    }
    await box.put(key, jsonEncode(annotations));
    return before;
  });

  Future<Map<String, String>> setCopyConditions(
    String collection,
    Map<String, String> conditions, {
    String? expected,
  }) => _write((box) async {
    if (conditions.isEmpty ||
        conditions.length > 100 ||
        conditions.values.any((value) => value.length > 80)) {
      throw ArgumentError('Seleção ou conservação inválida.');
    }
    final copies = _read(box, collection);
    final available = copies.map((copy) => copy.id).toSet();
    final selected = copies.where((copy) => conditions.containsKey(copy.id));
    if (selected.length != conditions.length ||
        (expected != null &&
            selected.any((copy) => copy.condition != expected))) {
      throw StateError('A seleção mudou. Atualize os exemplares.');
    }
    final previous = <String, String>{};
    for (final copy in selected) {
      previous[copy.id] = copy.condition;
    }
    final changed = selected.any(
      (copy) => copy.condition != conditions[copy.id],
    );
    final updated = [
      for (final copy in copies)
        if (!conditions.containsKey(copy.id) ||
            copy.condition == conditions[copy.id])
          copy
        else
          GuestCopy(
            workId: copy.workId,
            localEditionId: copy.localEditionId,
            id: copy.id,
            title: copy.title,
            author: copy.author,
            location: copy.location,
            inventory: copy.inventory.record(
              'Conservação: ${conditions[copy.id]!.isEmpty ? "não informada" : conditions[copy.id]}',
            ),
            isbn: copy.isbn,
            publisher: copy.publisher,
            editionLabel: copy.editionLabel,
            condition: conditions[copy.id]!,
            metadataVersion: copy.metadataVersion,
          ),
    ];
    if (!available.containsAll(conditions.keys)) {
      throw StateError('A seleção mudou. Atualize os exemplares.');
    }
    if (changed) {
      await box.put(collection, await _encodeAsync(updated));
    }
    return previous;
  });

  Future<String?> preference(String id) async =>
      (await _open()).get('pref:$id');
  Future<void> setPreference(String id, String data) =>
      _write((box) => box.put('pref:$id', data));
  Future<List<GuestCopy>> backup(String id) async =>
      _read(await _open(), 'backup:$id');

  Future<T> _write<T>(Future<T> Function(Box<String>) operation) {
    final result = _writes.then((_) async => operation(await _open()));
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}
