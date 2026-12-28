import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:meu_acervo/core/errors/library_failure.dart';

class AcervoApi {
  AcervoApi(this._baseUrl, this._client, this._accessToken);

  final String _baseUrl;
  final http.Client _client;
  final String? Function() _accessToken;

  Future<Object?> request(
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    bool text = false,
    bool bytes = false,
    bool acceptMissing = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final token = _accessToken();
    if (token == null) {
      throw const LibraryFailure(
        'Entre na sua conta para continuar.',
        kind: LibraryFailureKind.auth,
      );
    }
    final uri = Uri.parse('$_baseUrl/$path').replace(queryParameters: query);
    final headers = {
      'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
    };

    try {
      final request = body == null
          ? _client.get(uri, headers: headers)
          : _client.put(uri, headers: headers, body: jsonEncode(body));
      final response = await request.timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.bodyBytes.isEmpty) return null;
        if (bytes) return response.bodyBytes;
        final payload = utf8.decode(response.bodyBytes);
        return text ? payload : jsonDecode(payload);
      }
      if (acceptMissing && response.statusCode == 404) return null;
      if ([400, 404, 409, 503].contains(response.statusCode) &&
          response.headers['content-type']?.contains('application/json') ==
              true) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (response.statusCode == 503) {
          if (data is Map<String, dynamic> &&
              data['code'] == 'database_unavailable') {
            throw const LibraryFailure(
              'O banco do Meu Acervo está indisponível. Tente novamente em instantes.',
              statusCode: 503,
            );
          }
        } else if (response.statusCode == 400 &&
            data is Map<String, dynamic> &&
            data['message'] is List &&
            (data['message'] as List).every((issue) => issue is String)) {
          throw LibraryFailure(
            'Confira os dados informados e tente novamente.',
            statusCode: 400,
            validationIssues: List<String>.unmodifiable(
              data['message'] as List,
            ),
          );
        } else if (data is Map<String, dynamic> && data['message'] is String) {
          throw LibraryFailure(
            data['message'] as String,
            current:
                response.statusCode == 409 &&
                    data['current'] is Map<String, dynamic>
                ? data['current']
                : null,
            statusCode: response.statusCode,
          );
        }
      }
      throw LibraryFailure(switch (response.statusCode) {
        401 => 'Sua sessão expirou. Entre novamente.',
        403 => 'Sua conta não tem permissão para esta ação.',
        404 => 'O acervo ou a edição não está mais disponível.',
        409 => 'Os dados mudaram ou a ação já foi registrada. Atualize e tente novamente.',
        400 => 'Confira os dados informados e tente novamente.',
        _ => 'Serviço temporariamente indisponível. Tente novamente.',
      }, statusCode: response.statusCode);
    } on TimeoutException {
      throw const LibraryFailure(
        'A solicitação demorou. Tente novamente.',
        kind: LibraryFailureKind.network,
      );
    } on http.ClientException {
      throw const LibraryFailure(
        'Não foi possível conectar. Verifique sua conexão.',
        kind: LibraryFailureKind.network,
      );
    } on FormatException {
      throw const LibraryFailure('O serviço enviou uma resposta inválida.');
    }
  }
}
