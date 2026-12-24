import 'package:shared_preferences/shared_preferences.dart';

class SyncHistory {
  SyncHistory(
    String account, {
    SharedPreferencesAsync? preferences,
    Future<int?> Function(String key)? readInt,
    Future<void> Function(String key, int value)? writeInt,
  }) : _key = 'collection_last_sync_$account',
       _attemptKey = 'collection_sync_attempt_$account',
       _injected = preferences,
       _readOverride = readInt,
       _writeOverride = writeInt;

  final String _key;
  final String _attemptKey;
  final SharedPreferencesAsync? _injected;
  final Future<int?> Function(String key)? _readOverride;
  final Future<void> Function(String key, int value)? _writeOverride;
  late final _preferences = _injected ?? SharedPreferencesAsync();

  Future<DateTime?> read() async {
    try {
      final value =
          await (_readOverride?.call(_key) ?? _preferences.getInt(_key));
      return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> readAttempt() => _read(_attemptKey);

  Future<DateTime?> _read(String key) async {
    try {
      final value =
          await (_readOverride?.call(key) ?? _preferences.getInt(key));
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
      final milliseconds = value.millisecondsSinceEpoch;
      if (_writeOverride != null) {
        await _writeOverride(key, milliseconds);
      } else {
        await _preferences.setInt(key, milliseconds);
      }
    } catch (_) {
      // The last sync time is informative. Queue durability uses the vault.
    }
  }
}
