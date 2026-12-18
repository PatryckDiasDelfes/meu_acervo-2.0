import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/datasources/workspace_catalog_data_source.dart';

class _UnusedClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnimplementedError('The API request is overridden in this test.');
  }
}

class _RecordingApi extends AcervoApi {
  _RecordingApi()
    : super('https://example.invalid', _UnusedClient(), () => 'test-token');

  String? path;
  Map<String, Object?>? body;

  @override
  Future<Object?> request(
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    bool text = false,
    bool bytes = false,
    bool acceptMissing = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    this.path = path;
    this.body = body;
    return null;
  }
}

void main() {
  test('publication request is sent to the edition work endpoint', () async {
    final api = _RecordingApi();
    final source = WorkspaceCatalogDataSource(api);
    const edition = Edition(
      id: 'edition-1',
      workId: 'work-42',
      title: 'Livro de teste',
      category: Category.book,
      label: '1ª edição',
    );

    await source.requestPublication(edition);

    expect(api.path, 'catalog/contributions/work-42/publication');
    expect(api.body, isEmpty);
  });
}
Formatted 1 file (1 changed) in 0.00 seconds.
