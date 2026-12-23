import 'package:shared_preferences/shared_preferences.dart';

class SyncHistory {
  SyncHistory(String account, {SharedPreferencesAsync? preferences})
    : _key = 'collection_last_sync_$account',
      _injected = preferences;

  final String _key;
  final SharedPreferencesAsync? _injected;
  late final _preferences = _injected ?? SharedPreferencesAsync();

  Future<DateTime?> read() async {
    try {
      final value = await _preferences.getInt(_key);
      return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(DateTime completedAt) async {
    try {
      await _preferences.setInt(_key, completedAt.millisecondsSinceEpoch);
    } catch (_) {
      // The last sync time is informative. Queue durability uses the vault.
    }
  }
}
