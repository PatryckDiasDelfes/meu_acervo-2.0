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

  Future<Uint8List?> load(String editionId) =>
      _covers.load(editionId, () => _repository.load(editionId));

  void invalidate(String editionId) {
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
    _covers.clear();
    super.dispose();
  }
}
