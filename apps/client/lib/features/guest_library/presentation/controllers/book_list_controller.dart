import 'dart:typed_data';

import '../../data/guest_library.dart';

class BookListController {
  BookListController(this.library);
  final GuestLibrary library;
  List<GuestCopy>? copies;
  List<GuestCollection> collections = [];
  GuestCollection selected = defaultGuestCollection;
  String filter = '';
  String? shelf;
  bool descending = false;
  bool grid = false;
  bool busy = false;
  String? error;
  bool get canEdit => !busy && copies != null;

  List<String> get locations =>
      (copies ?? [])
          .map((c) => c.location)
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  Map<String, List<GuestCopy>> get groups {
    final groups = <String, List<GuestCopy>>{};
    final sorted = [...?copies]
      ..sort(
        (a, b) =>
            a.title.toLowerCase().compareTo(b.title.toLowerCase()) *
            (descending ? -1 : 1),
      );
    for (final copy in sorted) {
      if (shelf != null && copy.location != shelf) continue;
      if ([
        copy.title,
        copy.author,
        copy.location,
        copy.isbn,
        copy.editionKey,
      ].any((s) => s.toLowerCase().contains(filter))) {
        (groups[copy.editionKey] ??= []).add(copy);
      }
    }
    return groups;
  }

  Future<void> run(
    Future<void> Function() operation,
    void Function() refresh,
  ) async {
    if (busy) return;
    busy = true;
    error = null;
    refresh();
    try {
      await operation();
      if (shelf != null && !copies!.any((c) => c.location == shelf)) {
        shelf = null;
      }
    } catch (_) {
      error = 'Não foi possível acessar o acervo local.';
    } finally {
      busy = false;
      refresh();
    }
  }

  Future<void> load() async {
    collections = await library.collections();
    copies = await library.load(collectionId: selected.id);
  }

  Future<void> select(GuestCollection item) async {
    selected = item;
    copies = null;
    filter = '';
    shelf = null;
    await load();
  }

  Future<void> create(String name) async =>
      select(await library.createCollection(name));
  Future<void> remove(GuestCopy copy) async {
    copies = await library.remove(copy.id, collectionId: selected.id);
  }

  Future<bool> hasEdition(BookEdit edit) async {
    final target = edit.destination == selected.id
        ? copies!
        : await library.load(collectionId: edit.destination);
    return target.any((item) => item.editionKey == edit.book.editionKey);
  }

  Future<void> save(BookEdit edit, String? id) async {
    final book = edit.book;
    copies = await library.save(
      collectionId: selected.id,
      destination: edit.destination,
      id: id,
      quantity: edit.quantity,
      coverBytes: edit.cover,
      title: book.title,
      author: book.author,
      isbn: book.isbn,
      location: book.location,
      condition: book.condition,
    );
    if (id == null) {
      if (edit.destination != selected.id) {
        await select(
          collections.firstWhere((item) => item.id == edit.destination),
        );
      }
      filter = '';
      shelf = null;
    }
  }
}

typedef BookEdit = ({
  GuestCopy book,
  Uint8List? cover,
  int quantity,
  String destination,
});
