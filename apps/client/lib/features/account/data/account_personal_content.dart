import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AccountPersonalContent {
  const AccountPersonalContent({
    required this.api,
    required this.preferences,
    required this.owner,
    required this.cacheKey,
    this.editionId,
  });

  final AcervoApi api;
  final SharedPreferencesAsync preferences;
  final String owner;
  final String cacheKey;
  final String? editionId;

  String get _path => editionId == null
      ? 'account/profile-photo'
      : 'account/reviews/${Uri.encodeComponent(editionId!)}';

  Future<String?> load(String? cached) async {
    final remote = await _request();
    if (remote == null && cached != null && cached.isNotEmpty) {
      return _write(cached, onlyIfAbsent: true);
    }
    await _cache(remote);
    return remote;
  }

  Future<String> save(String value) => _write(value, onlyIfAbsent: false);

  Future<String> _write(String value, {required bool onlyIfAbsent}) async {
    final saved = await _request(
      body: {'value': value, if (onlyIfAbsent) 'onlyIfAbsent': true},
    );
    if (saved == null) throw const FormatException('Resposta sem conteúdo');
    await _cache(saved);
    return saved;
  }

  Future<String?> _request({Map<String, Object?>? body}) async {
    final response = await api.request(
      _path,
      query: {'owner': owner},
      body: body,
    );
    if (response case {'value': final String? value}) return value;
    throw const FormatException('Resposta de conteúdo inválida');
  }

  Future<void> _cache(String? value) async {
    try {
      if (value == null || value.isEmpty) {
        await preferences.remove(cacheKey);
      } else {
        await preferences.setString(cacheKey, value);
      }
    } catch (_) {
      // The account already has the confirmed value.
    }
  }
}
