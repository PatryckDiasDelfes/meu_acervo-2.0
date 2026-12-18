import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/admin/domain/entities/admin_account.dart';
import 'package:meu_acervo/features/admin/domain/entities/catalog_health.dart';
import 'package:meu_acervo/features/admin/domain/repositories/admin_repository.dart';
import 'package:meu_acervo/features/admin/presentation/controllers/admin_controller.dart';

class _FakeAdminRepository implements AdminRepository {
  final accounts = <AdminAccount>[
    const AdminAccount(id: '1', email: 'reader@example.com', role: 'user'),
  ];
  bool owner = true;

  @override
  Future<CatalogHealth> loadCatalogHealth() async => const CatalogHealth(
    works: 12,
    editions: 18,
    completeMetadata: 9,
    externalMetadata: 8,
    manualMetadata: 4,
    unknownMetadataOrigin: 6,
    sources: [],
    missingIsbn: 2,
    missingAuthor: 3,
    missingPublisher: 1,
    missingFormat: 4,
    pendingCorrections: 2,
    pendingPublications: 1,
  );

  @override
  Future<List<AdminAccount>> loadAccounts() async => accounts;

  @override
  Future<bool> loadOwnerPermission() async => owner;

  @override
  Future<AdminAccount> setRole({
    required String email,
    required String role,
  }) async {
    final index = accounts.indexWhere((account) => account.email == email);
    final updated = AdminAccount(
      id: index < 0 ? '2' : accounts[index].id,
      email: email,
      role: role,
    );
    if (index < 0) {
      accounts.add(updated);
    } else {
      accounts[index] = updated;
    }
    return updated;
  }
}

void main() {
  test('loads catalog indicators and owner permission', () async {
    final controller = AdminController(_FakeAdminRepository());
    await controller.load();

    expect(controller.health?.editions, 18);
    expect(controller.health?.completeMetadata, 9);
    expect(controller.accounts, hasLength(1));
    expect(controller.isOwner, isTrue);
    expect(controller.error, isNull);
    controller.dispose();
  });

  test('updates a user role after a successful grant', () async {
    final controller = AdminController(_FakeAdminRepository());
    await controller.load();

    final success = await controller.setRole(
      email: 'reader@example.com',
      admin: true,
    );

    expect(success, isTrue);
    expect(controller.accounts.single.isAdmin, isTrue);
    expect(controller.message, 'Permissão administrativa concedida.');
    controller.dispose();
  });
}
