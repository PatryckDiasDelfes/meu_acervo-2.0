import 'dart:async';

import '../../../collection/data/local/display_preferences.dart';
import '../../../collection/presentation/controllers/library_display_controller.dart';

import 'dart:developer' as developer;

import 'package:meu_acervo/core/performance/worker.dart';
import 'package:meu_acervo/shared/domain/library_search.dart';
import 'package:meu_acervo/shared/domain/library_grouping.dart';

import '../../domain/library_organization.dart';
import '../../data/guest_library.dart';

import '../../domain/book_edit.dart';
export '../../domain/book_edit.dart';

class BookListController implements Organizer {
  @override
  bool get canRename => true;
  @override
  int? get limit => 100;
  @override
  Future<List<GuestCopy>> copiesFor(String collection) =>
      library.load(collectionId: collection);
  @override
  Future<List<String>> shelves(String target) => library.shelves(target);
  @override
  Future<void> customize(String target, String? old, String name) async {
    await library.customizeShelf(target, old, name);
    await load();
  }

  @override
  Future<void> removeShelf(String target, String name) async {
    await library.removeShelf(target, name);
    if (shelf == name) shelf = null;
    await load();
  }

  @override
  Future<UndoOrganization> moveSelected(
    String target,
    Set<String> ids,
    String destination,
  ) async {
    final source = selected.id;
    final resolved = destinationShelf(destination, await shelves(target));
    final locations = {
      for (final copy in copies!)
        if (ids.contains(copy.id)) copy.id: copy.location,
    };
    await _replace(await library.moveMany(source, target, ids, resolved));
    shelf = null;
    return () async {
      await library.moveMany(
        target,
        source,
        ids,
        '',
        restoreShelves: locations,
        expectedShelf: resolved,
      );
      if (selected.id == source) await load();
    };
  }

  @override
  bool get canTag => true;

  @override
  Future<UndoOrganization> tagSelected(Set<String> ids, String tag) async {
    final collection = selected.id;
    final previous = await library.setCopyTags(collection, {
      for (final id in ids) id: tag,
    });
    return () async {
      await library.setCopyTags(collection, previous, expected: tag);
    };
  }

  @override
  Future<UndoOrganization> updateConditionSelected(
    Set<String> ids,
    String condition,
  ) async {
    final collection = selected.id;
    final previous = await library.setCopyConditions(collection, {
      for (final id in ids) id: condition,
    });
    return () async {
      await library.setCopyConditions(
        collection,
        previous,
        expected: condition,
      );
      if (selected.id == collection) await load();
    };
  }

  @override
  Future<UndoOrganization> updateSeriesSelected(
    Set<String> ids,
    String series,
    int volume,
    int total,
  ) async {
    final collection = selected.id;
    final previous = await library.setCopySeriesMetadata(collection, {
      for (final id in ids)
        id: {'series': series, 'volume': volume, 'total': total},
    });
    await load();
    return () async {
      await library.setCopySeriesMetadata(
        collection,
        previous.map(
          (id, values) => MapEntry(id, {
            'series': values['series'],
            'volume': values['volume'],
            'total': values['total'],
          }),
        ),
        expectedVersions: {
          for (final entry in previous.entries)
            entry.key: entry.value['expectedVersion'] as int,
        },
      );
      if (selected.id == collection) await load();
    };
  }

  BookListController(this.library, {LibraryDisplayController? display})
    : display =
          display ?? LibraryDisplayController(DisplayPreferences('guest'));
  final LibraryDisplayController display;
  bool _initialized = false;

  void toggleSort() {
    descending = !descending;
    unawaited(display.changeDescending(descending));
  }

  void toggleGrid() {
    grid = !grid;
    unawaited(display.changeGrid(grid));
  }

  final GuestLibrary library;
  @override
  List<GuestCopy>? copies;
  @override
  List<GuestCollection> collections = [];
  @override
  GuestCollection selected = defaultGuestCollection;
  String _filter = '';
  String get filter => _filter;
  set filter(String value) {
    final normalized = LibrarySearch.normalize(value);
    if (_filter == normalized) return;
    _filter = normalized;
    _selection = null;
    _matches = null;
    _readingGroupsSource = null;
  }

  String? shelf;
  bool descending = false;
  bool grid = false;
  bool busy = false;
  String? error;
  List<GuestCopy>? _readingSource;
  Map<String, String> _readingIds = {};
  String readingId(GuestCopy copy) {
    if (!identical(_readingSource, copies)) {
      _readingSource = copies;
      _readingIds = {};
      for (final candidate in copies ?? const <GuestCopy>[]) {
        _readingIds.putIfAbsent(candidate.groupingKey, () => candidate.id);
      }
    }
    return _readingIds[copy.groupingKey] ?? copy.id;
  }

  bool get canEdit => !busy && copies != null;

  @override
  List<String> locations = [];
  List<GuestCopy>? _source;
  List<(GuestCopy, String, String)> _sorted = [];
  List<(GuestCopy, String, String)>? _matches;
  (String, String?, bool, bool)? _selection;
  bool groupBySeries = false;

  void setGroupBySeries(bool value) {
    if (groupBySeries == value) return;
    groupBySeries = value;
    _selection = null;
    _refreshGroups();
  }

  Map<String, List<GuestCopy>> _groups = {};
  List<List<GuestCopy>> _visible = [];
  List<List<GuestCopy>> get visible {
    _refreshGroups();
    return _visible;
  }

  List<List<GuestCopy>>? _readingGroupsSource;
  bool Function(String)? _lastReadingFilter;
  List<List<GuestCopy>>? _readingGroups;

  List<List<GuestCopy>> visibleWithReadingFilter(
    bool Function(String)? filter,
  ) {
    final source = visible;
    if (filter == null) {
      _readingGroupsSource = null;
      _lastReadingFilter = null;
      _readingGroups = null;
      return source;
    }
    if (!identical(_readingGroupsSource, source) ||
        !identical(_lastReadingFilter, filter)) {
      _readingGroupsSource = source;
      _lastReadingFilter = filter;
      _readingGroups = [
        for (final group in source)
          if (filter(readingId(group.first))) group,
      ];
    }
    return _readingGroups!;
  }

  Map<String, List<GuestCopy>> get groups {
    _refreshGroups();
    return _groups;
  }

  void _refreshGroups() {
    if (!identical(_source, copies)) {
      _source = copies;
      _selection = null;
      _sorted = _index(copies ?? []);
      _matches = null;
    }
    final term = LibrarySearch.normalize(filter);
    final selection = (term, shelf, descending, groupBySeries);
    final last = _selection;
    if (last == selection) return;
    final refine = last != null && last.$2 == shelf && term.startsWith(last.$1);
    final source = refine ? _matches ?? _sorted : _sorted;
    final matches = term.isEmpty && shelf == null
        ? _sorted
        : [
            for (final entry in source)
              if ((shelf == null || entry.$1.location == shelf) &&
                  LibrarySearch.contains(entry.$3, term))
                entry,
          ];
    _matches = identical(matches, _sorted) ? null : matches;
    _selection = selection;
    final ordered = descending ? matches.reversed : matches;
    final grouped = LibrarySearch.groupBy(ordered, (entry) {
      final (copy, editionKey, _) = entry;
      if (!groupBySeries) return editionKey;
      return LibraryGrouping.key(
        workId: copy.workId,
        series: copy.inventory.series,
        editionId: copy.groupingKey,
      );
    });
    _groups = {
      for (final entry in grouped.entries)
        entry.key: entry.value.map((item) => item.$1).toList(growable: false),
    };
    _visible = _groups.values.toList(growable: false);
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

  static List<(GuestCopy, String, String)> _index(List<GuestCopy> books) {
    final titles =
        [for (final b in books) (b, LibrarySearch.normalize(b.title))]..sort(
          (a, b) => LibrarySearch.compareLibraryEntries(
            titleA: a.$1.title,
            labelA: a.$1.editionLabel,
            isbnA: a.$1.isbn,
            idA: a.$1.id,
            titleB: b.$1.title,
            labelB: b.$1.editionLabel,
            isbnB: b.$1.isbn,
            idB: b.$1.id,
          ),
        );
    return titles
        .map((item) {
          final (book, title) = item;
          final key = book.groupingKey;
          return (
            book,
            key,
            LibrarySearch.document([
              title,
              book.author,
              book.editionLabel,
              book.publisher,
              book.isbn,
              book.location,
            ]),
          );
        })
        .toList(growable: false);
  }

  static (
    List<GuestCopy>,
    List<(GuestCopy, String, String)>,
    Map<String, List<GuestCopy>>,
  )
  _prepare(List<GuestCopy> rows) {
    final sorted = _index(rows);
    final grouped = <String, List<GuestCopy>>{};
    for (final (copy, key, _) in sorted) {
      (grouped[key] ??= []).add(copy);
    }
    return (rows, sorted, grouped);
  }

  static final _worker = BurstWorker(_prepare);
  Future<void> _replace(List<GuestCopy> rows) async {
    if (rows.length >= 1000) {
      final (source, sorted, grouped) = await _worker.run(rows);
      _source = source;
      copies = source;
      _sorted = sorted;
      _matches = null;
      _groups = grouped;
      _visible = grouped.values.toList(growable: false);
      _selection = null;
      return;
    }
    // Explicitly invalidate every derived view when a repository snapshot is
    // replaced. Do not rely only on list identity: adapters may reuse lists.
    _source = null;
    _selection = null;
    _matches = null;
    _readingGroupsSource = null;
    copies = rows;
  }

  Future<void> load() async {
    final trace = developer.TimelineTask()..start('guest-library.load');
    try {
      if (!_initialized) {
        _initialized = true;
        final (available, preferred, _) = await (
          library.collections(),
          display.initialCollection(),
          display.restore(const {}),
        ).wait;
        collections = available;
        selected =
            collections.where((item) => item.id == preferred).firstOrNull ??
            selected;
        grid = display.grid;
        descending = display.descending;
      } else {
        collections = await library.collections();
      }
      final rows = await library.load(collectionId: selected.id);
      final (_, loadedLocations) = await (
        _replace(rows),
        library.shelves(selected.id, loaded: rows),
      ).wait;
      locations = loadedLocations;
    } finally {
      trace.finish();
    }
  }

  Future<void> select(GuestCollection item) async {
    selected = item;
    unawaited(display.rememberCollection(item.id));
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

  Future<void> restoreCopy(String collection, String id) async {
    await library.restore(collection, id);
    if (selected.id == collection) await load();
  }

  Future<void> save(
    BookEdit edit,
    String? id, {
    bool clearDraft = false,
  }) async {
    final origin = selected.id;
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
        publisher: book.publisher,
        editionLabel: book.editionLabel,
        location: book.location,
        condition: book.condition,
        inventory: book.inventory,
        workId: book.workId,
      ),
    );
    if (clearDraft && id == null) {
      try {
        await library.setPreference('draft:$origin', '');
      } catch (_) {
        error = 'Livro salvo. Não foi possível limpar o rascunho.';
      }
    }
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
