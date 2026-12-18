import 'package:flutter/foundation.dart';

import '../../domain/entities/admin_account.dart';
import '../../domain/entities/catalog_health.dart';
import '../../domain/repositories/admin_repository.dart';

class AdminController extends ChangeNotifier {
  AdminController(this._repository);

  final AdminRepository _repository;
  CatalogHealth? health;
  List<AdminAccount> accounts = const [];
  bool loading = false;
  bool saving = false;
  bool isOwner = false;
  String? error;
  String? message;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait<Object>([
        _repository.loadCatalogHealth(),
        _repository.loadAccounts(),
        _repository.loadOwnerPermission(),
      ]);
      health = results[0] as CatalogHealth;
      accounts = results[1] as List<AdminAccount>;
      isOwner = results[2] as bool;
    } catch (exception) {
      error = exception.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> setRole({required String email, required bool admin}) async {
    saving = true;
    error = null;
    message = null;
    notifyListeners();
    try {
      final updated = await _repository.setRole(
        email: email,
        role: admin ? 'admin' : 'user',
      );
      accounts = [
        for (final account in accounts)
          if (account.id == updated.id) updated else account,
        if (!accounts.any((account) => account.id == updated.id)) updated,
      ]..sort((a, b) => a.email.compareTo(b.email));
      message = admin
          ? 'Permissão administrativa concedida.'
          : 'Permissão administrativa revogada.';
      return true;
    } catch (exception) {
      error = exception.toString();
      return false;
    } finally {
      saving = false;
      notifyListeners();
    }
  }
}
