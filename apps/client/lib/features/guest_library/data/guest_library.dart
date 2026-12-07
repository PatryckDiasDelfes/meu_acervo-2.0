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

class GuestLibrary {
  GuestLibrary(this._open);

  factory GuestLibrary.local() =>
      GuestLibrary(() => Hive.openBox<String>('guest_library'));

  final Future<Box<String>> Function() _open;
  Future<void> _writes = Future<void>.value();

  Future<List<GuestCopy>> load() async => _read(await _open());

  List<GuestCopy> _read(Box<String> box) {
    final stored = box.get('snapshot');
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
    String? id,
    required String title,
    required String author,
    required String location,
  }) => _change((copies) {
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

  Future<List<GuestCopy>> remove(String id) =>
      _change((copies) => copies.removeWhere((copy) => copy.id == id));

  Future<List<GuestCopy>> _change(void Function(List<GuestCopy>) update) {
    final result = _writes.then((_) async {
      final box = await _open();
      final copies = _read(box);
      update(copies);
      await box.put('snapshot', export(copies));
      return copies;
    });
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }
}
