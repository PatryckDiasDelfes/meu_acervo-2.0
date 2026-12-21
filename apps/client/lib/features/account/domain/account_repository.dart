import 'dart:typed_data';

typedef AccountPreferences = ({String name, bool automatic});

abstract interface class AccountRepository {
  Future<AccountPreferences> preferences();
  Future<void> save(AccountPreferences preferences);
  Future<Uint8List> exportArchive();
  Future<void> delete();
}
