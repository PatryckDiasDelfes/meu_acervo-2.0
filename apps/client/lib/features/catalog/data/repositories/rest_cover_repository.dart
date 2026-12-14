import 'dart:typed_data';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';

class RestCoverRepository implements CoverRepository {
  RestCoverRepository(this._api, {this.readCover, this.storeCover});
  final Future<Uint8List?> Function(String)? readCover;
  final Future<void> Function(String, Uint8List?)? storeCover;

  final AcervoApi _api;

  @override
  Future<Uint8List?> load(String editionId) async {
    Uint8List? result;
    try {
      result = await _api.request(
        'catalog/editions/$editionId/cover',
        bytes: true,
        acceptMissing: true,
      ) as Uint8List?;
    } on LibraryFailure catch (error) {
      if (error.kind != LibraryFailureKind.network) rethrow;
      Uint8List? saved;
      try {
        saved = await readCover?.call(editionId);
      } catch (_) {
        // Preserve the network error if the optional cache is corrupt.
      }
      if (saved == null) rethrow;
      return saved;
    }
    try {
      await storeCover?.call(editionId, result);
    } catch (_) {
      // A full disk must not prevent displaying a successful response.
    }
    return result;
  }
}
