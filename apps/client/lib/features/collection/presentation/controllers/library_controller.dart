import 'dart:async';

import 'package:uuid/uuid.dart';

import 'library_display_controller.dart';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/domain/entities/series_collection.dart';
import 'package:meu_acervo/features/collection/domain/repositories/library_repository.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';
import 'package:meu_acervo/shared/domain/library_search.dart';
import 'package:meu_acervo/shared/domain/library_grouping.dart';

class LibraryController extends ChangeNotifier {
  LibraryController(this.repository, {required this.accountId, this.display});
  final LibraryDisplayController? display;
  final String accountId;
  String filter = '';
  String? shelfFilter;
  bool descending = false;

  final LibraryRepository repository;

  void setBrowseOptions({
    required String? shelf,
    required bool descending,
  }) {
    shelfFilter = shelf?.trim().isEmpty == true ? null : shelf;
    this.descending = descending;
  }

  List<Acervo> acervos = const [];
  Acervo? selected;
  Category? collectionCategory;
  Category? searchCategory;
  String query = '';
  bool groupBySeries = false;

  LibraryPage<Edition>? catalog;
  LibraryPage<Copy>? collection;
  bool isLoadingAcervos = false;
  bool isLoadingCatalog = false;
  bool isLoadingCollection = false;
  String? acervoError;
  String? catalogError;
  String? collectionError;

  int _catalogVersion = 0;
  int _collectionVersion = 0;
  bool _disposed = false;
  bool get isDisposed => _disposed;

  Future<void> initialize() async {
    await loadAcervos();
  }

  Future<void> loadAcervos() async {
    if (isLoadingAcervos) return;
    isLoadingAcervos = true;
    acervoError = null;
    _notify();
    try {
      final preferred = selected == null ? display?.initialCollection() : null;
      acervos = await repository.acervos();
      if (_disposed) return;
      if (acervos.isEmpty) {
        // Deterministic across devices and safe to retry after a lost response.
        await createAcervo(
          const Uuid().v5(Namespace.url.value, 'meu-acervo/default/$accountId'),
          'Meu Acervo',
        );
      } else if (selected == null ||
          !acervos.any((item) => item.id == selected?.id)) {
        final preferredId = await preferred;
        if (_disposed) return;
        await select(
          acervos.firstWhere(
            (item) => item.id == preferredId,
            orElse: () => acervos.firstWhere(
              (item) => item.name == 'Meu Acervo',
              orElse: () => acervos.first,
            ),
          ),
          remember: false,
        );
      }
    } on LibraryFailure catch (error) {
      acervoError = error.message;
    } finally {
      isLoadingAcervos = false;
      _notify();
    }
  }

  Future<void> select(Acervo acervo, {bool remember = true}) async {
    if (remember) unawaited(display?.rememberCollection(acervo.id));
    collectionCategory = null;
    filter = '';
    shelfFilter = null;
    descending = display?.descending ?? descending;
    selected = acervo;
    collection = null;
    await loadCopies();
  }

  Future<void> search({bool append = false}) async {
    if (_disposed || (append && isLoadingCatalog)) return;
    final offset = append ? catalog?.nextOffset : 0;
    if (offset == null) return;
    final version = ++_catalogVersion;
    final previous = append ? catalog?.items : null;
    isLoadingCatalog = true;
    catalogError = null;
    if (!append) catalog = null;
    _notify();
    try {
      final page = await repository.search(
        LibrarySearch.normalize(query),
        searchCategory,
        offset,
      );
      if (version != _catalogVersion) return;
      catalog = LibraryPage(
        items: [...?previous, ...page.items],
        nextOffset: page.nextOffset,
      );
    } on LibraryFailure catch (error) {
      if (version == _catalogVersion) catalogError = error.message;
    } finally {
      if (version == _catalogVersion) {
        isLoadingCatalog = false;
        _notify();
      }
    }
  }

  Future<void> loadCopies({
    bool append = false,
    bool preserveVisible = false,
  }) async {
    if (_disposed || (append && isLoadingCollection)) return;
    final acervo = selected;
    final offset = append ? collection?.nextOffset : 0;
    if (acervo == null || offset == null) return;
    final version = ++_collectionVersion;
    final previous = append ? collection?.items : null;
    isLoadingCollection = true;
    collectionError = null;
    if (!append && !preserveVisible) collection = null;
    _notify();
    try {
      final page = await repository.copies(
        acervo.id,
        collectionCategory,
        offset,
        query: LibrarySearch.normalize(filter),
        shelf: shelfFilter,
        descending: descending,
      );
      if (version != _collectionVersion) return;
      final canReuseGroups = append && identical(collection, _groupSource);
      collection = LibraryPage(
        items: [...?previous, ...page.items],
        nextOffset: page.nextOffset,
      );
      if (canReuseGroups) _appendGroups(page.items);
    } on LibraryFailure catch (error) {
      if (version == _collectionVersion) collectionError = error.message;
    } finally {
      if (version == _collectionVersion) {
        isLoadingCollection = false;
        _notify();
      }
    }
  }

  LibraryPage<Copy>? _groupSource;
  Map<String, List<Copy>> _groups = {};
  List<List<Copy>> _visible = [];
  List<List<Copy>> get visibleGroups {
    _refreshGroups();
    return _visible;
  }

  /// Logical series projection; edition and physical-copy identities remain intact.
  List<SeriesCollection> get seriesCollections =>
      SeriesCollection.fromCopies(collection?.items ?? const <Copy>[]);

  List<List<Copy>> get displayGroups => groupBySeries
      ? seriesCollections.map((series) => series.copies).toList()
      : visibleGroups;

  void setGroupBySeries(bool value) {
    if (groupBySeries == value) return;
    groupBySeries = value;
    _notify();
  }

  Map<String, List<Copy>> get groups {
    _refreshGroups();
    return _groups;
  }

  void _appendGroups(List<Copy> copies) {
    _groupSource = collection;
    if (copies.isEmpty) return;
    final updated = Map<String, List<Copy>>.of(_groups);
    final touched = <String>{};
    for (final copy in copies) {
      final id = LibraryGrouping.editionKey(
        isbn: copy.edition.isbn,
        title: copy.edition.title,
        author: copy.edition.author,
        editionId: copy.edition.id,
      );
      if (touched.add(id)) updated[id] = [...?updated[id]];
      updated[id]!.add(copy);
    }
    _groups = updated;
    _visible = updated.values.toList(growable: false);
  }

  void _refreshGroups() {
    if (identical(collection, _groupSource)) return;
    _groupSource = collection;
    _groups = LibrarySearch.groupBy(
      collection?.items ?? const <Copy>[],
      (copy) => LibraryGrouping.editionKey(
        isbn: copy.edition.isbn,
        title: copy.edition.title,
        author: copy.edition.author,
        editionId: copy.edition.id,
      ),
    );
    _visible = _groups.values.toList(growable: false);
  }

  Future<List<Copy>> editionCopies(
    Acervo acervo,
    Edition edition, {
    bool firstOnly = false,
  }) async {
    final result = <Copy>[];
    int? offset = 0;
    while (offset != null && !_disposed) {
      final page = await repository.copies(
        acervo.id,
        null,
        offset,
        editionId: edition.id,
      );
      result.addAll(
        page.items.where((copy) => copy.edition.id == edition.id),
      );
      if (firstOnly ||
          page.nextOffset == null ||
          page.nextOffset! <= offset) {
        break;
      }
      offset = page.nextOffset;
    }
    return result;
  }

  Future<void> move(Acervo from, Copy copy, Acervo to) =>
      repository.move(from.id, copy.id, to.id);

  Future<void> createAcervo(String id, String name) async {
    await repository.createAcervo(id, name);
    final newAcervo = Acervo(id: id, name: name);
    if (!acervos.any((item) => item.id == id)) {
      acervos = [...acervos, newAcervo];
    }
    await select(newAcervo);
  }

  Future<void> register(
    Acervo acervo,
    String id,
    Edition edition,
    int quantity, {
    String? initialShelf,
  }) async {
    await repository.registerCopies(
      acervo.id,
      id,
      edition.id,
      quantity,
      initialShelf: initialShelf,
    );
    if (selected?.id == acervo.id) {
      collectionCategory = null;
      filter = '';
      await loadCopies();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
