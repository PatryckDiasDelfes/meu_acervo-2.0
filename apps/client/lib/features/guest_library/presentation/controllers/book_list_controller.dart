import 'dart:typed_data';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show compute;

import '../../../collection/presentation/controllers/organizer.dart';
import '../../data/guest_library.dart';

class BookListController implements Organizer {
  @override
  bool get canRename => true;
  @override
  int? get limit => null;
  @override
  Future<List<String>> shelves(String target) => library.shelves(target);
  @override
  Future<void> customize(String target, String? old, String name) async {
    await library.customizeShelf(target, old, name);
    await load();
  }

  @override
  Future<void> moveSelected(
    String target,
    Set<String> ids,
    String destination,
  ) async {
    await library.moveMany(selected.id, target, ids, destination);
    shelf = null;
    await load();
  }

  BookListController(this.library);
  final GuestLibrary library;
  @override
  List<GuestCopy>? copies;
  @override
  List<GuestCollection> collections = [];
  @override
  GuestCollection selected = defaultGuestCollection;
  String filter = '';
  String? shelf;
  bool descending = false;
  bool grid = false;
  bool busy = false;
  String? error;
  bool get canEdit => !busy && copies != null;

  @override
  List<String> locations = [];
  List<GuestCopy>? _source;
  List<GuestCopy> _sorted = [];
  Map<String, (String, String)> _searchIndex = {};
  (String, String?, bool)? _selection;
  Map<String, List<GuestCopy>> _groups = {};
  List<List<GuestCopy>> _visible = [];
  List<List<GuestCopy>> get visible {
    _refreshGroups();
    return _visible;
  }

  Map<String, List<GuestCopy>> get groups {
    _refreshGroups();
    return _groups;
  }

  void _refreshGroups() {
    if (!identical(_source, copies)) {
      _source = copies;
      _selection = null;
      _sorted = [
        ...?copies,
      ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      _searchIndex = {
        for (final copy in _sorted) copy.id: _searchableText(copy),
      };
    }
    final selection = (filter, shelf, descending);
    if (_selection == selection) return;
    _selection = selection;
    final result = <String, List<GuestCopy>>{};
    final normalizedFilter = filter.trim().toLowerCase();
    for (final copy in descending ? _sorted.reversed : _sorted) {
      if (shelf != null && copy.location != shelf) continue;
      final (key, text) = _searchIndex[copy.id] ?? _searchableText(copy);
      if (normalizedFilter.isEmpty || text.contains(normalizedFilter)) {
        (result[key] ??= []).add(copy);
      }
    }
    _groups = result;
    _visible = result.values.toList(growable: false);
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

  static (String, String) _searchableText(GuestCopy copy) {
    final key = copy.editionKey;
    return (
      key,
      [
        copy.title,
        copy.author,
        copy.location,
        copy.isbn,
        key,
      ].join(' ').toLowerCase(),
    );
  }

  static (
    List<GuestCopy>,
    List<GuestCopy>,
    Map<String, List<GuestCopy>>,
    Map<String, (String, String)>,
  )
  _prepare(List<GuestCopy> rows) {
    final sorted = [...rows]
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    final grouped = <String, List<GuestCopy>>{};

    final searchIndex = {
      for (final book in sorted) book.id: _searchableText(book),
    };
    for (final book in sorted) {
      (grouped[searchIndex[book.id]!.$1] ??= []).add(book);
    }
    return (rows, sorted, grouped, searchIndex);
  }

  Future<void> _replace(List<GuestCopy> rows) async {
    if (rows.length >= 1000) {
      final (source, sorted, grouped, searchIndex) = await compute(
        _prepare,
        rows,
      );
      _source = source;
      copies = source;
      _sorted = sorted;
      _searchIndex = searchIndex;
      _groups = grouped;
      _visible = grouped.values.toList(growable: false);
      _selection = ('', null, false);
      return;
    }
    copies = rows;
  }

  Future<void> load() async {
    final trace = developer.TimelineTask()..start('guest-library.load');
    try {
      collections = await library.collections();
      await _replace(await library.load(collectionId: selected.id));
      locations = await library.shelves(selected.id, loaded: copies);
    } finally {
      trace.finish();
    }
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
    await _replace(await library.remove(copy.id, collectionId: selected.id));
    locations = await library.shelves(selected.id, loaded: copies);
  }

  Future<bool> hasEdition(BookEdit edit) async {
    final target = edit.destination == selected.id
        ? copies!
        : await library.load(collectionId: edit.destination);
    return target.any((item) => item.editionKey == edit.book.editionKey);
  }

  Future<void> save(BookEdit edit, String? id) async {
    final book = edit.book;
    await _replace(
      await library.save(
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
        inventory: book.inventory,
      ),
    );
    locations = await library.shelves(selected.id, loaded: copies);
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
