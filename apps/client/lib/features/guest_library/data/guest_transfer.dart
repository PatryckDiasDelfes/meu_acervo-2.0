import 'package:meu_acervo/core/network/acervo_api.dart';

typedef GuestTransferCount = ({int newItems, int existingItems});

class GuestTransfer {
  GuestTransfer(this.api);

  final AcervoApi api;

  Future<GuestTransferCount> send(
    String destination,
    Map<String, String> editions, {
    required bool preview,
  }) async {
    final action = preview ? 'preview' : 'merge';
    final result = await api.request(
      'collection/acervos/$destination/transfer/$action',
      body: {
        'version': 1,
        'items': [
          for (final item in editions.entries)
            {'id': item.key, 'editionId': item.value},
        ],
      },
    ) as Map<String, dynamic>;
    return (
      newItems: result['newItems'] as int,
      existingItems: result['existingItems'] as int,
    );
  }
}
