import 'dart:typed_data';

import 'package:meu_acervo/core/network/acervo_api.dart';

import '../domain/account_repository.dart';

class RestAccountRepository implements AccountRepository {
  const RestAccountRepository(this.api);
  final AcervoApi api;

  @override
  Future<AccountPreferences> preferences() async {
    final data = await api.request('social/preferences') as Map;
    return (
      name: data['displayName'] as String,
      automatic: data['automatic'] == true,
    );
  }

  @override
  Future<void> save(AccountPreferences preferences) async {
    await api.request(
      'social/preferences',
      body: {
        'displayName': preferences.name,
        'automatic': preferences.automatic,
      },
    );
  }

  @override
  Future<Uint8List> exportArchive() async => await api.request(
    'account/export/archive',
    bytes: true,
    timeout: const Duration(minutes: 5),
  ) as Uint8List;

  @override
  Future<void> delete() async {
    await api.request('account/deletion', body: {'confirmation': 'EXCLUIR'});
  }
}
