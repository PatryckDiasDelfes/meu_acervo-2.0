import 'package:flutter/foundation.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

class CoverPreviewsController extends ChangeNotifier {
  CoverPreviewsController(this._repository);

  final CoverRepository _repository;
  final _covers = <String, Future<Uint8List?>>{};
  final _revisions = <String, ValueNotifier<int>>{};

  ValueListenable<int> revisionFor(String editionId) =>
      _revisions.putIfAbsent(editionId, () => ValueNotifier(0));

  Future<Uint8List?> load(String editionId) {
    final cached = _covers.remove(editionId);
    late final Future<Uint8List?> request;
    request =
        cached ??
        _repository.load(editionId).catchError((
          Object error,
          StackTrace stack,
        ) {
          if (identical(_covers[editionId], request)) _covers.remove(editionId);
          Error.throwWithStackTrace(error, stack);
        });
    _covers[editionId] = request;
    if (_covers.length > 32) {
      _covers.remove(_covers.keys.first);
    }
    return request;
  }

  void invalidate(String editionId) {
    _covers.remove(editionId);
    final revision = _revisions[editionId];
    if (revision != null) revision.value++;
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
