import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/guest_transfer.dart';

void main() {
  for (final (allowFallback, otherError) in [
    (true, false),
    (false, false),
    (true, true),
  ]) {
    test(
      'validação legada da editora: fallback=$allowFallback, outro erro=$otherError',
      () async {
        const copy = GuestCopy(
          id: 'origem',
          title: 'Livro',
          author: '',
          publisher: 'Editora',
          location: '',
        );
        final sent = <Map<String, dynamic>>[];
        final client = MockClient((request) async {
          expect(request.url.path, '/collection/acervos/acervo/transfer/merge');
          sent.add(
            Map<String, dynamic>.from(
              jsonDecode(request.body)['items'][0] as Map,
            ),
          );
          if (sent.length == 1) {
            return http.Response(
              jsonEncode({
                'message': [
                  'items.0.property publisher should not exist',
                  if (otherError) 'items.0.editionId must be a UUID',
                ],
              }),
              400,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{"newItems":1,"existingItems":0}', 200);
        });
        addTearDown(client.close);
        final transfer = GuestTransfer(
          AcervoApi('https://api.example.test', client, () => 'token-ficticio'),
        );
        final result = transfer.send(
          'acervo',
          [copy],
          {'origem': 'edicao'},
          preview: false,
          publisherAlreadySavedOnEdition: allowFallback,
          readPersonalCover: (_) async => Uint8List.fromList([1, 2, 3]),
        );
        if (allowFallback && !otherError) {
          expect((await result).pendingCovers, 1);
          expect(sent, hasLength(2));
          expect(sent.first['publisher'], 'Editora');
          expect(sent.last, Map.of(sent.first)..remove('publisher'));
        } else {
          await expectLater(result, throwsA(isA<LibraryFailure>()));
          expect(sent, hasLength(1));
        }
      },
    );
  }

  test(
    'retoma o envio da capa pessoal sem permitir substituir outra capa',
    () async {
      const copy = GuestCopy(
        id: 'origem',
        title: 'Livro',
        author: '',
        location: '',
      );
      var submissions = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/cover')) {
          expect(request.url.path, '/collection/copies/destino/cover');
          expect(jsonDecode(request.body), {'data': 'AQID', 'ifMissing': true});
          if (submissions++ == 0) throw http.ClientException('offline');
          return http.Response('{"saved":false}', 200);
        }
        return http.Response(
          '{"newItems":0,"existingItems":1,"copyIds":{"origem":"destino"}}',
          200,
        );
      });
      addTearDown(client.close);
      final transfer = GuestTransfer(
        AcervoApi('https://api.example.test', client, () => 'token-ficticio'),
      );
      Future<GuestTransferCount> send({required bool preview}) => transfer.send(
        'acervo',
        [copy],
        {'origem': 'edicao'},
        preview: preview,
        readPersonalCover: (_) async => Uint8List.fromList([1, 2, 3]),
      );
      expect((await send(preview: true)).pendingCovers, 0);
      expect(submissions, 0);
      expect((await send(preview: false)).pendingCovers, 1);
      expect((await send(preview: false)).pendingCovers, 0);
      expect(submissions, 2);
    },
  );

  test('retoma lotes com os mesmos IDs após perder uma resposta', () async {
    final acknowledged = <String>{};
    final copies = [
      for (var i = 0; i < 101; i++)
        GuestCopy(id: '$i', title: 'Livro $i', author: '', location: ''),
    ];
    var interrupt = true;
    final client = MockClient((request) async {
      final items = (jsonDecode(request.body)['items'] as List);
      var additions = 0;
      for (final item in items) {
        if (acknowledged.add(item['id'] as String)) additions++;
      }
      if (items.length == 1 && interrupt) {
        interrupt = false;
        throw http.ClientException('resposta perdida');
      }
      return http.Response(
        jsonEncode({
          'newItems': additions,
          'existingItems': items.length - additions,
        }),
        200,
      );
    });
    addTearDown(client.close);
    final transfer = GuestTransfer(
      AcervoApi('https://api.example.test', client, () => 'token-ficticio'),
    );
    final mapping = {for (final copy in copies) copy.id: 'edition'};
    await expectLater(
      transfer.send('target', copies, mapping, preview: false),
      throwsA(
        isA<LibraryFailure>().having(
          (error) => error.message,
          'message',
          contains('confirmou 100 exemplares'),
        ),
      ),
    );
    final result = await transfer.send(
      'target',
      copies,
      mapping,
      preview: false,
    );
    expect(result.newItems, 0);
    expect(result.existingItems, 101);
    expect(acknowledged, hasLength(101));
  });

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
