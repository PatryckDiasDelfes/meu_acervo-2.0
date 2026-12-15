import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';

typedef GuestTransferCount = ({
  int newItems,
  int existingItems,
  int possibleMatches,
});

class GuestTransfer {
  GuestTransfer(this.api);

  final AcervoApi api;

  Future<GuestTransferCount> send(
    String destination,
    List<GuestCopy> copies,
    Map<String, String> editions, {
    required bool preview,
  }) async {
    final action = preview ? 'preview' : 'merge';
    final selected = copies.where((copy) => editions.containsKey(copy.id));
    final result = await api.request(
      'collection/acervos/$destination/transfer/$action',
      body: {
        'version': 1,
        'items': [
          for (final copy in selected)
            {
              'id': copy.id,
              'editionId': editions[copy.id],
              'title': copy.title,
              'author': copy.author,
              'location': copy.location,
              'condition': copy.condition,
              'inventory': copy.inventory.toJson(),
            },
        ],
      },
    ) as Map<String, dynamic>;
    return (
      newItems: result['newItems'] as int,
      existingItems: result['existingItems'] as int,
      possibleMatches: result['possibleMatches'] as int? ?? 0,
    );
  }
}
