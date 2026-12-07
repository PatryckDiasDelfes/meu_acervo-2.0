import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/guest_library/data/guest_transfer.dart';

void main() {
  test('usa os mesmos IDs na prévia, no envio e na repetição', () async {
    final calls = <String>[];
    final httpClient = MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.headers['authorization'], 'Bearer token-ficticio');
      expect(jsonDecode(request.body), {
        'version': 1,
        'items': [
          {'id': 'exemplar-local', 'editionId': 'edicao-remota'},
        ],
      });
      calls.add(request.url.pathSegments.last);
      return http.Response(
        calls.length == 3
            ? '{"newItems":0,"existingItems":1}'
            : '{"newItems":1,"existingItems":0}',
        200,
      );
    });
    addTearDown(httpClient.close);
    final transfer = GuestTransfer(
      AcervoApi('https://api.example.test', httpClient, () => 'token-ficticio'),
    );
    const editions = {'exemplar-local': 'edicao-remota'};
    expect(await transfer.send('acervo-conta', editions, preview: true), (
      newItems: 1,
      existingItems: 0,
    ));
    expect(await transfer.send('acervo-conta', editions, preview: false), (
      newItems: 1,
      existingItems: 0,
    ));
    expect(await transfer.send('acervo-conta', editions, preview: false), (
      newItems: 0,
      existingItems: 1,
    ));
    expect(calls, ['preview', 'merge', 'merge']);
  });
}
