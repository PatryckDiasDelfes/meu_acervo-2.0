import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

/// External catalog operations initiated from the collection workspace.
///
/// This datasource is deliberately separate from the local collection store:
/// an unavailable remote catalog must never prevent browsing or editing the
/// device's already persisted collection.
class WorkspaceCatalogDataSource {
  const WorkspaceCatalogDataSource(this._api);

  final AcervoApi _api;

  Future<ExternalEdition?> lookup(String isbn) =>
      ExternalEdition.lookup(_api, isbn);

  Future<void> requestPublication(Edition edition) async {
    await _api.request(
      'catalog/contributions/${edition.workId}/publication',
      body: const {},
    );
  }
}
Formatted 1 file (0 changed) in 0.00 seconds.
