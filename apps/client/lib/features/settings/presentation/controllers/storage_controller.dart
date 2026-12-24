import 'package:meu_acervo/features/catalog/data/book_cover_resolver.dart';
import 'package:meu_acervo/features/epub/data/epub_library_repository.dart';

export 'package:meu_acervo/features/epub/data/epub_library_repository.dart'
    show EpubStorageItem;

typedef StorageOverview = ({
  int downloadedCoverBytes,
  EpubStorageSnapshot epubs,
});

class StorageController {
  StorageController(
    this.accountId, {
    BookCoverResolver? coverResolver,
    EpubLibraryRepository? epubRepository,
  }) : _covers = coverResolver ?? BookCoverResolver.shared,
       _epubs = epubRepository ?? EpubLibraryRepository(accountId);

  final String accountId;
  final BookCoverResolver _covers;
  final EpubLibraryRepository _epubs;

  Future<StorageOverview> load() async {
    final results = await Future.wait<Object>([
      _covers.cachedBytes(),
      _epubs.storageSnapshot(),
    ]);
    return (
      downloadedCoverBytes: results[0] as int,
      epubs: results[1] as EpubStorageSnapshot,
    );
  }

  Future<void> clearDownloadedCovers() => _covers.clearPublicCache();

  Future<void> removeEpubFile(String id) => _epubs.removeLocalFile(id);
}
