import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

import '../../domain/workspace_catalog.dart';

/// External catalog operations initiated from the collection workspace.
///
/// This datasource is deliberately separate from the local collection store:
/// an unavailable remote catalog must never prevent browsing or editing the
/// device's already persisted collection.
class WorkspaceCatalogDataSource implements WorkspaceCatalog {
  const WorkspaceCatalogDataSource(this._api);

  final AcervoApi _api;

  @override
  Future<ExternalEdition?> lookup(String isbn) =>
      lookupExternalEdition(_api, isbn);

  @override
  Future<void> requestPublication(Edition edition) async {
    await _api.request(
      'catalog/contributions/${edition.workId}/publication',
      body: const {},
    );
  }
}
