import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/guest_transfer.dart';

void main() {
  test('usa os mesmos IDs na prévia, no envio e na repetição', () async {
    final calls = <String>[];
    const copy = GuestCopy(
      id: 'exemplar-local',
      title: 'Livro',
      author: 'Autora',
      location: 'Estante',
      editionLabel: '2ª edição',
      publisher: 'Editora local',
      inventory: Inventory(paid: 2499, paidCurrency: BookCurrency.usd),
    );
    final httpClient = MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.headers['authorization'], 'Bearer token-ficticio');
      expect(jsonDecode(request.body), {
        'version': 1,
        'items': [
          {
            'id': 'exemplar-local',
            'editionId': 'edicao-remota',
            'title': 'Livro',
            'author': 'Autora',
            'edition': '2ª edição',
            'publisher': 'Editora local',
            'location': 'Estante',
            'condition': '',
            'inventory': {
              'series': '',
              'volume': 0,
              'total': 0,
              'paid': 2499,
              'value': 0,
              'paidCurrency': 'USD',
              'valueCurrency': 'BRL',
              'date': '',
              'source': '',
              'history': [],
            },
          },
        ],
      });
      calls.add(request.url.pathSegments.last);
      return http.Response(
        calls.length == 3
            ? '{"newItems":0,"existingItems":1,"possibleMatches":0,"possibleMatchItems":[]}'
            : '{"newItems":1,"existingItems":0,"possibleMatches":0,"possibleMatchItems":[]}',
        200,
      );
    });
    addTearDown(httpClient.close);
    final transfer = GuestTransfer(
      AcervoApi('https://api.example.test', httpClient, () => 'token-ficticio'),
    );
    const editions = {'exemplar-local': 'edicao-remota'};
    final preview = await transfer.send(
      'acervo-conta',
      [copy],
      editions,
      preview: true,
    );
    expect(preview.newItems, 1);
    expect(preview.existingItems, 0);
    expect(preview.possibleMatches, 0);
    expect(preview.possibleMatchItems, isEmpty);

    final firstMerge = await transfer.send(
      'acervo-conta',
      [copy],
      editions,
      preview: false,
    );
    expect(firstMerge.newItems, 1);
    expect(firstMerge.existingItems, 0);
    expect(firstMerge.possibleMatches, 0);
    expect(firstMerge.possibleMatchItems, isEmpty);

    final retry = await transfer.send(
      'acervo-conta',
      [copy],
      editions,
      preview: false,
    );
    expect(retry.newItems, 0);
    expect(retry.existingItems, 1);
    expect(retry.possibleMatches, 0);
    expect(retry.possibleMatchItems, isEmpty);
    expect(calls, ['preview', 'merge', 'merge']);
  });
}
