import 'dart:typed_data';

abstract interface class CoverRepository {
  Future<Uint8List?> load(String editionId);
}

abstract interface class CatalogCoverRepository {
  Future<Uint8List?> matchingCover(String isbn, String exclude);
}

abstract interface class SharedEditionCoverRepository
    implements CoverRepository {
  Future<Uint8List?> loadPrivate(String editionId);
  Future<Uint8List?> loadShared(String editionId);
}

abstract interface class CopyCoverRepository {
  Future<Uint8List?> loadCopy(String copyId);
}
