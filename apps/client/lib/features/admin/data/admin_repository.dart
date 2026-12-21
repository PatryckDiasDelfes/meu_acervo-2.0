import 'package:meu_acervo/core/network/acervo_api.dart';

import '../domain/entities/admin_account.dart';
import '../domain/entities/catalog_health.dart';
import '../domain/repositories/admin_repository.dart';

class RestAdminRepository implements AdminRepository {
  RestAdminRepository(this._api);

  final AcervoApi _api;

  @override
  Future<bool> loadOwnerPermission() async =>
      ((await _api.request('admin/access')
          as Map<String, dynamic>)['isOwner']) ==
      true;

  @override
  Future<CatalogHealth> loadCatalogHealth() async => CatalogHealth.fromJson(
    await _api.request('admin/catalog/health') as Map<String, dynamic>,
  );

  @override
  Future<List<AdminAccount>> loadAccounts() async {
    final response = await _api.request('admin/accounts') as List<dynamic>;
    return response
        .whereType<Map<String, dynamic>>()
        .map(AdminAccount.fromJson)
        .toList(growable: false);
  }

  @override
  Future<AdminAccount> setRole({
    required String email,
    required String role,
  }) async => AdminAccount.fromJson(
    await _api.request(
      'admin/accounts/role',
      body: {'email': email, 'role': role},
    ) as Map<String, dynamic>,
  );
}
