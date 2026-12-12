import 'inventory.dart';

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
    this.isbn = '',
    this.condition = '',
  });

  final Inventory inventory;
  final String id;
  final String title;
  final String author;
  final String location;
  final String isbn;
  final String condition;

  String get editionKey => isbn.isNotEmpty
      ? 'isbn:${isbn.replaceAll(RegExp(r'[\s-]'), '').toUpperCase()}'
      : jsonEncode([title.toLowerCase(), author.toLowerCase()]);

  factory GuestCopy.fromJson(Map<String, dynamic> row) => GuestCopy(
    inventory: Inventory.fromJson(row['inventory'] ?? {}),
    id: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    isbn: row['isbn'] as String? ?? '',
    condition: row['condition'] as String? ?? '',
    location: row['location'] as String,
  );

  Map<String, dynamic> toJson() => {
    'inventory': inventory.toJson(),
    'id': id,
    'title': title,
    'author': author,
    'location': location,
    'isbn': isbn,
    'condition': condition,
  };
}

const defaultGuestCollection = (id: 'snapshot', name: 'Meu Acervo');
typedef GuestCollection = ({String id, String name});

class GuestLibrary {
  GuestLibrary(this._open);
  String _coverId(String key) => 'cover-${sha256.convert(utf8.encode(key))}';
  Future<Uint8List?> cover(String key) async {
    final encoded = (await _open()).get(_coverId(key));
    return encoded == null ? null : base64Decode(encoded);
  }

  factory GuestLibrary.local() =>
      GuestLibrary(() => Hive.openBox<String>('guest_library'));

  final Future<Box<String>> Function() _open;
  Future<void> _writes = Future<void>.value();

  Future<List<GuestCopy>> load({String collectionId = 'snapshot'}) async =>
      _read(await _open(), collectionId);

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
    final data = jsonDecode(stored);
    if (data is! Map<String, dynamic> || data['version'] != 1) {
      throw const FormatException('Formato do acervo local desconhecido.');
    }
    return (data['copies'] as List)
        .cast<Map<String, dynamic>>()
        .map(GuestCopy.fromJson)
        .toList();
  }

  String export(List<GuestCopy> copies) => jsonEncode({
    'format': 'meu-acervo-visitante',
    'version': 1,
    'copies': copies.map((copy) => copy.toJson()).toList(),
  });

  Future<List<GuestCopy>> save({
    String collectionId = 'snapshot',
    String? id,
    String? destination,
    Inventory? inventory,
    int quantity = 1,
    Uint8List? coverBytes,
    String isbn = '',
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
    final source = _read(box, collectionId);
    final copies = target == collectionId ? source : _read(box, target);
    final previous = id == null
        ? null
        : source.where((c) => c.id == id).firstOrNull;
    final meta = inventory ?? previous?.inventory ?? const Inventory();
    final changes = [
      if (previous == null ||
          previous.inventory.paid != meta.paid ||
          previous.inventory.date != meta.date ||
          previous.inventory.source != meta.source)
        'Aquisição: ${meta.date} ${meta.source} · ${reais(meta.paid)}',
      if (previous?.condition != condition.trim() &&
          (previous != null || condition.trim().isNotEmpty))
        'Conservação: ${condition.trim().isEmpty ? "não informada" : condition.trim()}',
      if (previous?.inventory.value != meta.value &&
          (previous != null || meta.value > 0))
        'Avaliação: ${reais(meta.value)}',
      if (previous?.location != location.trim() || target != collectionId)
        'Local: ${_collections(box).firstWhere((c) => c.id == target).name} · ${location.trim().isEmpty ? "Sem estante" : location.trim()}',
    ];
    final updated = changes.isEmpty ? meta : meta.record(changes.join(' • '));
    GuestCopy build() => GuestCopy(
      inventory: updated,
      id: id ?? const Uuid().v4(),
      title: title.trim(),
      author: author.trim(),
      location: location.trim(),
      isbn: isbn.trim(),
      condition: condition.trim(),
    );
    if (id == null) {
      copies.addAll(List.generate(quantity, (_) => build()));
    } else {
      final index = source.indexWhere((item) => item.id == id);
      if (index < 0) throw StateError('Exemplar removido.');
      if (target == collectionId) {
        source[index] = build();
      } else {
        source.removeAt(index);
        copies.add(build());
      }
    }
    await box.putAll({
      if (coverBytes != null)
        _coverId(build().editionKey): base64Encode(coverBytes),
      collectionId: export(source),
      if (target != collectionId) target: export(copies),
    });
    return source;
  });

  Future<List<GuestCopy>> moveMany(
    String source,
    String target,
    Set<String> ids,
    String shelf,
  ) => _write((box) async {
    final collections = _collections(box);
    final destination = collections.firstWhere((c) => c.id == target);
    if (!collections.any((c) => c.id == source) ||
        ids.isEmpty ||
        shelf.length > 120) {
      throw ArgumentError();
    }
    final original = _read(box, source);
    final selected = original.where((c) => ids.contains(c.id)).toList();
    if (selected.length != ids.length) {
      throw StateError('Seleção desatualizada');
    }
    final remaining = original.where((c) => !ids.contains(c.id)).toList();
    final to = source == target ? remaining : _read(box, target);
    if (to.any((c) => ids.contains(c.id))) {
      throw StateError('Exemplar repetido');
    }
    for (final copy in selected) {
      to.add(
        GuestCopy.fromJson({
          ...copy.toJson(),
          'location': shelf,
          'inventory': copy.inventory
              .record(
                'Movido para ${destination.name} · ${shelf.isEmpty ? "Sem estante" : shelf}',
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

  Future<List<String>> shelves(String collection) async {
    final box = await _open();
    final saved = jsonDecode(box.get('shelves:$collection') ?? '[]') as List;
    return {
      ...saved.cast<String>(),
      ..._read(
        box,
        collection,
      ).map((c) => c.location).where((s) => s.isNotEmpty),
    }.toList()..sort();
  }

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
  }) => _change(
    collectionId,
    (copies) => copies.removeWhere((copy) => copy.id == id),
  );

  Future<List<GuestCopy>> _change(
    String collectionId,
    void Function(List<GuestCopy>) update,
  ) => _write((box) async {
    if (!_collections(box).any((item) => item.id == collectionId)) {
      throw StateError('Acervo local indisponível.');
    }
    final copies = _read(box, collectionId);
    update(copies);
    await box.put(collectionId, export(copies));
    return copies;
  });

  Future<T> _write<T>(Future<T> Function(Box<String>) operation) {
    final result = _writes.then((_) async => operation(await _open()));
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}
