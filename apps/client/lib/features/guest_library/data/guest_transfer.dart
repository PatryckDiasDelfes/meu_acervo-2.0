import 'dart:convert';
import 'dart:typed_data';

import 'package:meu_acervo/core/errors/library_failure.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

typedef GuestTransferCount = ({
  int newItems,
  int existingItems,
  int possibleMatches,
  int pendingCovers,
  List<Map<String, dynamic>> possibleMatchItems,
});

class GuestTransfer {
  GuestTransfer(this.api);

  final AcervoApi api;

  static const _maxBatchItems = 100;
  static const _maxBatchBytes = 4 * 1024 * 1024;

  Future<GuestTransferCount> send(
    String destination,
    List<GuestCopy> copies,
    Map<String, String> editions, {
    required bool preview,
    bool publisherAlreadySavedOnEdition = false,
    Future<Uint8List?> Function(GuestCopy)? readPersonalCover,
  }) async {
    final selected = [
      for (final copy in copies)
        if (editions.containsKey(copy.id))
          {
            'id': copy.id,
            'editionId': editions[copy.id],
            'title': copy.title,
            'author': copy.author,
            if (copy.editionLabel.isNotEmpty) 'edition': copy.editionLabel,
            if (copy.publisher.isNotEmpty) 'publisher': copy.publisher,
            'location': copy.location,
            'condition': copy.condition,
            'inventory': copy.inventory.toJson(),
          },
    ];

    final batches = <List<Map<String, dynamic>>>[];
    var current = <Map<String, dynamic>>[];
    var currentBytes = 2;
    for (final item in selected) {
      final itemBytes = utf8.encode(jsonEncode(item)).length + 1;
      if (current.isNotEmpty &&
          (current.length >= _maxBatchItems ||
              currentBytes + itemBytes > _maxBatchBytes)) {
        batches.add(current);
        current = <Map<String, dynamic>>[];
        currentBytes = 2;
      }
      current.add(item);
      currentBytes += itemBytes;
    }
    if (current.isNotEmpty) batches.add(current);

    var newItems = 0;
    var existingItems = 0;
    var possibleMatches = 0;
    var pendingCovers = 0;
    final receivedIds = <String, String>{};
    final possibleMatchItems = <Map<String, dynamic>>[];
    final action = preview ? 'preview' : 'merge';

    final unsupportedPublisher = RegExp(
      r'^items\.\d+\.property publisher should not exist$',
    );
    var legacyApi = false;

    Future<Map<String, dynamic>> sendBatch(
      List<Map<String, dynamic>> batch,
    ) async {
      final items = legacyApi
          ? [for (final item in batch) Map.of(item)..remove('publisher')]
          : batch;
      return await api.request(
        'collection/acervos/$destination/transfer/$action',
        body: {'version': 1, 'items': items},
      ) as Map<String, dynamic>;
    }

    for (final batch in batches) {
      final Map<String, dynamic> result;
      try {
        Map<String, dynamic> response;
        try {
          response = await sendBatch(batch);
        } on LibraryFailure catch (failure) {
          if (legacyApi ||
              !publisherAlreadySavedOnEdition ||
              failure.statusCode != 400 ||
              failure.validationIssues.isEmpty ||
              !failure.validationIssues.every(unsupportedPublisher.hasMatch) ||
              !batch.any((item) => item.containsKey('publisher'))) {
            rethrow;
          }
          legacyApi = true;
          response = await sendBatch(batch);
        }
        result = response;
      } on LibraryFailure catch (failure) {
        if (preview || newItems + existingItems == 0) rethrow;
        throw LibraryFailure(
          'O servidor confirmou ${newItems + existingItems} exemplares antes da interrupção. '
          'Repita a incorporação neste acervo para retomar. '
          '${failure.message}',
          statusCode: failure.statusCode,
          kind: failure.kind,
        );
      }
      if (result['copyIds'] case final Map ids) {
        for (final entry in ids.entries) {
          if (entry.key case final String source) {
            if (entry.value case final String destinationId) {
              receivedIds[source.toLowerCase()] = destinationId;
            }
          }
        }
      }
      newItems += result['newItems'] as int;
      existingItems += result['existingItems'] as int;
      possibleMatches += result['possibleMatches'] as int? ?? 0;
      final candidates = result['possibleMatchItems'] as List? ?? const [];
      possibleMatchItems.addAll(
        candidates.whereType<Map>().map(
          (item) => Map<String, dynamic>.from(item),
        ),
      );
    }

    if (!preview && readPersonalCover != null) {
      var uploadsUnavailable = false;
      for (final copy in copies) {
        if (!editions.containsKey(copy.id)) continue;
        try {
          final image = await readPersonalCover(copy);
          if (image == null) continue;
          final remoteId = receivedIds[copy.id.toLowerCase()];
          if (uploadsUnavailable || remoteId == null) {
            pendingCovers++;
            continue;
          }
          await api.request(
            'collection/copies/$remoteId/cover',
            body: {'data': base64Encode(image), 'ifMissing': true},
          );
        } on LibraryFailure catch (failure) {
          pendingCovers++;
          uploadsUnavailable =
              failure.kind == LibraryFailureKind.network ||
              failure.kind == LibraryFailureKind.auth ||
              failure.statusCode == 503;
        } catch (_) {
          pendingCovers++;
        }
      }
    }

    return (
      newItems: newItems,
      existingItems: existingItems,
      possibleMatches: possibleMatches,
      pendingCovers: pendingCovers,
      possibleMatchItems: possibleMatchItems,
    );
  }
}
