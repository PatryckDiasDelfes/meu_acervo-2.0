import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/domain/repositories/library_repository.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

class RestLibraryRepository implements LibraryRepository {
  RestLibraryRepository(this.api);
  final AcervoApi api;

  @override
  Future<LibraryPage<Edition>> search(
    String query,
    Category? category,
    int offset,
  ) async {
    final response = await api.request(
      'catalog/editions',
      query: {
        'q': query,
        'offset': '$offset',
        if (category != null) 'category': category.name,
      },
    );
    return _page(response, decodeEdition);
  }

  @override
  Future<List<Acervo>> acervos() async {
    final response = await api.request('collection/acervos') as List<dynamic>;
    return response.map((item) {
      final data = item as Map<String, dynamic>;
      return Acervo(id: data['id'] as String, name: data['name'] as String);
    }).toList();
  }

  @override
  Future<void> createAcervo(String id, String name) async {
    await api.request('collection/acervos/$id', body: {'name': name});
  }

  @override
  Future<LibraryPage<Copy>> copies(
    String acervoId,
    Category? category,
    int offset, {
    String query = "",
    String? editionId,
  }) async {
    final response = await api.request(
      'collection/acervos/$acervoId/copies',
      query: {
        if (query.isNotEmpty) 'q': query,
        'editionId': ?editionId,
        'offset': '$offset',
        if (category != null) 'category': category.name,
      },
    );
    return _page(
      response,
      (data) => Copy(
        id: data['id'] as String,
        shelf: data['shelf'] as String?,
        ordinal: data['ordinal'] as int,
        quantity: data['quantity'] as int,
        edition: decodeEdition(data['edition'] as Map<String, dynamic>),
      ),
    );
  }

  @override
  Future<void> move(String source, String copy, String destination) async {
    await api.request(
      'collection/acervos/$source/copies/$copy/destination/$destination',
      body: {},
    );
  }

  @override
  Future<void> registerCopies(
    String acervoId,
    String id,
    String editionId,
    int quantity, {
    String? initialShelf,
  }) async {
    await api.request(
      'collection/acervos/$acervoId/registrations/$id',
      body: {
        'editionId': editionId,
        'quantity': quantity,
        'initialShelf': ?initialShelf,
      },
    );
  }

  LibraryPage<T> _page<T>(
    Object? response,
    T Function(Map<String, dynamic>) decode,
  ) {
    final data = response as Map<String, dynamic>;
    return LibraryPage(
      items: (data['items'] as List<dynamic>)
          .map((item) => decode(item as Map<String, dynamic>))
          .toList(),
      nextOffset: data['nextOffset'] as int?,
    );
  }

  static Edition decodeEdition(Map<String, dynamic> data) => Edition(
    id: data['id'] as String,
    title: data['title'] as String,
    workId: data['workId'] as String,
    category: Category.values.byName(data['category'] as String),
    label: data['label'] as String,
    author: data['author'] as String?,
    externalCover: data['externalCover'] == true,
    publisher: data['publisher'] as String?,
    isbn: data['isbn'] as String?,
    isPrivate: data['isPrivate'] == true,
  );
}
