import '../isbn.dart';

import 'dart:typed_data';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';

import 'package:meu_acervo/core/errors/library_failure.dart';

class RestCoverRepository
    implements SharedEditionCoverRepository, CatalogCoverRepository {
  RestCoverRepository(this._api, {this.readCover, this.storeCover});
  final Future<Uint8List?> Function(String)? readCover;
  final Future<void> Function(String, Uint8List?)? storeCover;

  final AcervoApi _api;

  @override
  Future<Uint8List?> load(String editionId) async =>
      await loadPrivate(editionId) ?? await loadShared(editionId);

  @override
  Future<Uint8List?> loadPrivate(String editionId) async {
    Uint8List? result;
    try {
      result = await _api.request(
        'catalog/editions/$editionId/cover',
        bytes: true,
        acceptMissing: true,
      ) as Uint8List?;
    } on LibraryFailure catch (error) {
      if (error.kind != LibraryFailureKind.network && error.statusCode != 503) {
        rethrow;
      }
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

  @override
  Future<Uint8List?> loadShared(String editionId) async => await _api.request(
    'catalog/shared-covers/$editionId',
    bytes: true,
    acceptMissing: true,
  ) as Uint8List?;

  @override
  Future<Uint8List?> matchingCover(String isbn, String exclude) async {
    final code = isbn13(isbn);
    if (code == null) return null;
    try {
      final page = await _api.request(
        'catalog/editions',
        query: {'q': code, 'offset': '0'},
        timeout: const Duration(seconds: 3),
      );
      if (page is! Map || page['items'] is! List) return null;
      final ids = (page['items'] as List)
          .whereType<Map>()
          .where((e) => isbn13(e['isbn'].toString()) == code)
          .map((e) => e['id'])
          .whereType<String>()
          .where((id) => id != exclude)
          .toSet();
      for (final id in ids.take(2)) {
        final bytes = await load(id);
        if (bytes != null) return bytes;
      }
    } on LibraryFailure catch (e) {
      if (e.kind == LibraryFailureKind.auth ||
          e.statusCode == 403 ||
          e.statusCode == 401) {
        rethrow;
      }
    }
    return null;
  }
}
