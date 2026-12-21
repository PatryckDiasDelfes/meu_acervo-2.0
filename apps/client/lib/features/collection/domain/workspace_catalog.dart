import '../../catalog/domain/entities/edition.dart';
import '../../catalog/domain/entities/external_edition.dart';

abstract interface class WorkspaceCatalog {
  Future<ExternalEdition?> lookup(String isbn);
  Future<void> requestPublication(Edition edition);
}
