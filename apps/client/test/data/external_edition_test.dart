import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';

void main() {
  test('reconhece ISBN colado com prefixo, hífens e espaços', () {
    expect(isbnCandidate('ISBN-13: 978-85-9508-474-2\t'), '9788595084742');
    expect(isbnCandidate('o hobbit'), isNull);
  });

  test('consulta a API do app e lê somente os dados para cadastro', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/catalog/editions/isbn-lookup');
      expect(request.url.queryParameters, {'isbn': '9788595084742'});
      expect(request.headers['authorization'], 'Bearer teste');
      return http.Response(
        '{"title":"O Hobbit","isbn":"9788595084742","publisher":"HarperCollins"}',
        200,
      );
    });
    addTearDown(client.close);
    final result = await ExternalEdition.lookup(
      AcervoApi('https://api.example.test', client, () => 'teste'),
      '9788595084742',
    );
    expect(result?.title, 'O Hobbit');
    expect(result?.publisher, 'HarperCollins');
  });
}
