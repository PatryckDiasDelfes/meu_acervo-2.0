import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/collection/data/synchronization/library_pull.dart';

void main() {
  test(
    'descarte de acervo exige confirmação das revisões mesmo sem novos livros',
    () async {
      var reads = 0;
      final api = AcervoApi(
        'https://test.invalid',
        MockClient((request) async {
          reads++;
          return http.Response(
            jsonEncode([
              {'id': 'a', 'revision': 'v1'},
              if (reads > 1) {'id': 'b', 'revision': 'v2'},
            ]),
            200,
          );
        }),
        () => 'test',
      );
      final pull = LibraryPull(api, 'collection/acervos');
      await expectLater(
        pull.fetch(
          collections: {
            'a': {'revision': 'v1'},
            'b': {'revision': 'v1'},
          },
          copies: {},
          previousShelves: {},
          cancelled: () => false,
          downloadPages: (_, _) async =>
              throw StateError('unexpected download'),
        ),
        throwsA(isA<LibraryFailure>()),
      );
      expect(reads, 2);
    },
  );
}
