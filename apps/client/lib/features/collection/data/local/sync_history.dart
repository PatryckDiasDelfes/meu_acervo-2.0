import 'package:shared_preferences/shared_preferences.dart';

class SyncHistory {
  SyncHistory(String account, {SharedPreferencesAsync? preferences})
    : _key = 'collection_last_sync_$account',
      _attemptKey = 'collection_sync_attempt_$account',
      _injected = preferences;

  final String _key;
  final String _attemptKey;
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

  Future<DateTime?> readAttempt() => _read(_attemptKey);

  Future<DateTime?> _read(String key) async {
    try {
      final value = await _preferences.getInt(key);
      return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeAttempt(DateTime attemptedAt) =>
      _write(_attemptKey, attemptedAt);

  Future<void> write(DateTime completedAt) => _write(_key, completedAt);

  Future<void> _write(String key, DateTime value) async {
    try {
      await _preferences.setInt(key, value.millisecondsSinceEpoch);
    } catch (_) {
      // The last sync time is informative. Queue durability uses the vault.
    }
  }
}
