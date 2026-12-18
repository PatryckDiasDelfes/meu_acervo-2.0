import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

void main() {
  test('reconhece ISBN com prefixo, hífens e espaços', () {
    expect(isbnCandidate('ISBN-13: 978-85-9508-474-2\t'), '9788595084742');
    expect(isbnCandidate('o hobbit'), isNull);
  });

  test('desserializa formato editorial e abrangência original', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/catalog/editions/isbn-lookup');
      expect(request.url.queryParameters, {'isbn': '9788595084742'});
      expect(request.headers['authorization'], 'Bearer teste');
      return http.Response(
        '{"title":"One Piece","subtitle":"Coleção","isbn":"9788595084742","publisher":"Panini","editorialFormat":"three_in_one","volumeNumber":"01","originalVolumeStart":1,"originalVolumeEnd":3}',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final result = await ExternalEdition.lookup(
      AcervoApi('https://api.example.test', client, () => 'teste'),
      '9788595084742',
    );
    expect(result?.title, 'One Piece');
    expect(result?.subtitle, 'Coleção');
    expect(result?.publisher, 'Panini');
    expect(result?.editorialFormat, EditorialFormat.threeInOne);
    expect(result?.volumeNumber, '01');
    expect(result?.originalVolumeStart, 1);
    expect(result?.originalVolumeEnd, 3);
  });
}
