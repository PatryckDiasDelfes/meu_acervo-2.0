import 'dart:typed_data';

abstract interface class CoverRepository {
  Future<Uint8List?> load(String editionId);

  Future<void> save(String editionId, Uint8List bytes);
}

abstract interface class CatalogCoverRepository {
  Future<Uint8List?> matchingCover(String isbn, String exclude);
}
