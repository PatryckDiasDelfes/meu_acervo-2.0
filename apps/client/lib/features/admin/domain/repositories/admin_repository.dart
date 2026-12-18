import '../entities/admin_account.dart';
import '../entities/catalog_health.dart';

abstract interface class AdminRepository {
  Future<CatalogHealth> loadCatalogHealth();
  Future<bool> loadOwnerPermission();
  Future<List<AdminAccount>> loadAccounts();
  Future<AdminAccount> setRole({required String email, required String role});
}
