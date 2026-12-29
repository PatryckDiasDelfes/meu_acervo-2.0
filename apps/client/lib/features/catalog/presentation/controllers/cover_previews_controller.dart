import '../../data/isbn.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/data/book_cover_resolver.dart';
import 'package:meu_acervo/core/performance/cover_cache.dart';
import 'package:flutter/foundation.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

class CoverPreviewsController extends ChangeNotifier {
  CoverPreviewsController(this._repository, {BookCoverResolver? resolver})
    : _resolver = resolver ?? BookCoverResolver.shared;
  final BookCoverResolver _resolver;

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

  Future<Uint8List?> load(String editionId) async {
    final repository = _repository;
    if (repository is! SharedEditionCoverRepository) {
      return _covers.load(
        editionId,
        () => _resolver.privateCover(() => repository.load(editionId)),
      );
    }

    final personal = await _covers.load(
      editionId,
      () => _resolver.privateCover(() => repository.loadPrivate(editionId)),
    );
    return personal ??
        await _resolver.privateCover(() => repository.loadShared(editionId));
  }

  final _external = CoverCache(cacheMisses: false);
  Future<Uint8List?> thumbnail(
    String id,
    String? isbn, {
    String? copyId,
    bool allowExternal = false,
    String title = '',
    String author = '',
    String publisher = '',
  }) async {
    final repository = _repository;
    if (copyId != null && repository is CopyCoverRepository) {
      try {
        final personal = await _covers.load(
          'copy:$copyId',
          () => _resolver.privateCover(
            () => (repository as CopyCoverRepository).loadCopy(copyId),
          ),
        );
        if (personal != null) return personal;
      } on LibraryFailure catch (error) {
        if (error.kind != LibraryFailureKind.network &&
            error.statusCode != 503) {
          rethrow;
        }
        // A capa individual pode estar fora do cache deste dispositivo.
      }
    }
    // Never consult a public cache or provider without consent, even by title.
    if (!allowExternal) return load(id);
    final code = isbn13(isbn ?? '');
    return _external.load(
      '$id:${code ?? "meta"}:$title:$author:$publisher',
      () => _resolver.resolve(
        code ?? '',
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
        catalog: code != null && repository is CatalogCoverRepository
            ? () =>
                  (repository as CatalogCoverRepository).matchingCover(code, id)
            : null,
      ),
    );
  }

  void invalidate(String editionId, {String? copyId}) {
    if (copyId != null) _covers.remove('copy:$copyId');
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
