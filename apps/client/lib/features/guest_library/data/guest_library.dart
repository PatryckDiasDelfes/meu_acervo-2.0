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
    this.isbn = '',
    this.condition = '',
  });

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
    id: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    isbn: row['isbn'] as String? ?? '',
    condition: row['condition'] as String? ?? '',
    location: row['location'] as String,
  );

  Map<String, String> toJson() => {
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
    GuestCopy build() => GuestCopy(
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
