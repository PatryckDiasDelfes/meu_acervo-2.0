import 'dart:convert';

import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';

class GuestCopy {
  const GuestCopy({
    required this.id,
    required this.title,
    required this.author,
    required this.location,
  });

  final String id;
  final String title;
  final String author;
  final String location;

  factory GuestCopy.fromJson(Map<String, dynamic> row) => GuestCopy(
    id: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    location: row['location'] as String,
  );

  Map<String, String> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'location': location,
  };
}

const defaultGuestCollection = (id: 'snapshot', name: 'Meu acervo local');
typedef GuestCollection = ({String id, String name});

class GuestLibrary {
  GuestLibrary(this._open);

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
    required String title,
    required String author,
    required String location,
  }) => _change(collectionId, (copies) {
    if (title.trim().isEmpty) throw ArgumentError.value(title, 'title');
    final copy = GuestCopy(
      id: id ?? const Uuid().v4(),
      title: title.trim(),
      author: author.trim(),
      location: location.trim(),
    );
    if (id == null) {
      copies.add(copy);
    } else {
      final index = copies.indexWhere((item) => item.id == id);
      if (index < 0) throw StateError('Exemplar removido.');
      copies[index] = copy;
    }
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
