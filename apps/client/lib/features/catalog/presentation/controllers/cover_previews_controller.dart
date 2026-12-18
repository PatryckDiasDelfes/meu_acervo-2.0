import '../../data/isbn.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/data/book_cover_resolver.dart';
import 'package:meu_acervo/core/performance/cover_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

class CoverPreviewsController extends ChangeNotifier {
  CoverPreviewsController(this._repository);

  final CoverRepository _repository;
  final _covers = CoverCache();
  final _revisions = <String, ValueNotifier<int>>{};

  ValueListenable<int> revisionFor(String editionId) {
    final existing = _revisions.remove(editionId);
    if (existing != null) {
      _revisions[editionId] = existing;
      return existing;
    }
    final revision = ValueNotifier(0);
    _revisions[editionId] = revision;
    _trimRevisions(protectedId: editionId);
    return revision;
  }

  void _trimRevisions({required String protectedId}) {
    if (_revisions.length <= 256) return;
    for (final id in _revisions.keys.toList()) {
      if (_revisions.length <= 192) break;
      if (id == protectedId) continue;
      final revision = _revisions[id]!;
      if (!revision.hasListeners) {
        _revisions.remove(id);
        revision.dispose();
      }
    }
  }

  Future<Uint8List?> load(String editionId) => _covers.load(
    editionId,
    () => BookCoverResolver.shared.privateCover(
      () => _repository.load(editionId),
    ),
  );

  final _external = CoverCache(cacheMisses: false);
  Future<Uint8List?> thumbnail(
    String id,
    String? isbn, {
    String title = '',
    String author = '',
    String publisher = '',
  }) {
    final code = isbn13(isbn ?? "");
    if (code == null) {
      return _external.load(
        '$id:meta:${title.toLowerCase()}:${author.toLowerCase()}:${publisher.toLowerCase()}',
        () => BookCoverResolver.shared.resolve(
          '',
          custom: () async {
            try {
              return await load(id);
            } on LibraryFailure catch (e) {
              if (e.kind == LibraryFailureKind.network || e.statusCode == 503)
                return null;
              rethrow;
            }
          },
          title: title,
          author: author,
          publisher: publisher,
        ),
      );
    }
    final repository = _repository;
    return _external.load(
      '$id:$code',
      () => BookCoverResolver.shared.resolve(
        code,
        title: title,
        author: author,
        publisher: publisher,
        custom: () async {
          try {
            return await load(id);
          } on LibraryFailure catch (e) {
            if (e.kind == LibraryFailureKind.network || e.statusCode == 503) {
              return null;
            }
            rethrow;
          }
        },
        catalog: repository is CatalogCoverRepository
            ? () =>
                  (repository as CatalogCoverRepository).matchingCover(code, id)
            : null,
      ),
    );
  }

  void invalidate(String editionId) {
    _external.removeWhere((key) => key.startsWith('$editionId:'));
    _covers.remove(editionId);
    final revision = _revisions.remove(editionId);
    if (revision != null) {
      revision.value++;
      _revisions[editionId] = revision;
    }
  }

  @override
  void dispose() {
    for (final revision in _revisions.values) {
      revision.dispose();
    }
    _revisions.clear();
    _external.clear();
    _covers.clear();
    super.dispose();
  }
}
Formatted 1 file (1 changed) in 0.01 seconds.
