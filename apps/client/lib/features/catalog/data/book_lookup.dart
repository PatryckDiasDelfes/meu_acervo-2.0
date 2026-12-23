import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'isbn.dart';
export 'isbn.dart';

typedef BookSuggestion = ({
  String title,
  String author,
  String publisher,
  String editionLabel,
});

class BookLookup {
  BookLookup(this.client);
  final http.Client client;
  void close() => client.close();
  Future<Uint8List> _read(Uri uri, int max) async {
    final response = await client.send(http.Request('GET', uri));
    final result = BytesBuilder(copy: false);
    await for (final bytes in response.stream) {
      if (response.statusCode != 200 || result.length + bytes.length > max) {
        throw const FormatException();
      }
      result.add(bytes);
    }
    if (result.isEmpty) throw const FormatException();
    return result.takeBytes();
  }

  Future<Map<String, dynamic>> _json(Uri uri) async => jsonDecode(
    utf8.decode(await _read(uri, 512000).timeout(const Duration(seconds: 4))),
  ) as Map<String, dynamic>;
  Future<BookSuggestion?> lookup(String raw) async {
    final isbn = isbn13(raw);
    if (isbn == null) throw const FormatException();
    String title = '', author = '', publisher = '', editionLabel = '';
    final key = 'ISBN:$isbn';
    final providers = [
      Uri.https('openlibrary.org', '/api/books', {
        'bibkeys': key,
        'jscmd': 'data',
        'format': 'json',
      }),
      if (RegExp(r'^978(85|65)').hasMatch(isbn))
        Uri.https('brasilapi.com.br', '/api/isbn/v1/$isbn'),
      Uri.https('www.googleapis.com', '/books/v1/volumes', {'q': 'isbn:$isbn'}),
    ];
    for (final url in providers) {
      try {
        final json = await _json(url);
        final Map? book = switch (url.host) {
          'openlibrary.org' => json[key],
          'brasilapi.com.br' =>
            isbn13(json['isbn'] ?? '') == isbn ? json : null,
          _ =>
            (json['items'] as List? ?? [])
                .map((e) => e['volumeInfo'])
                .where(
                  (info) => (info?['industryIdentifiers'] as List? ?? []).any(
                    (id) => isbn13(id['identifier'] ?? '') == isbn,
                  ),
                )
                .firstOrNull,
        };
        if (book == null || book['title'] is! String) continue;
        final found = (book['title'] as String).trim();
        if (found.isEmpty) continue;
        if (title.isEmpty) title = found;
        final sourceAuthor = (book['authors'] as List? ?? [])
            .map((a) => a is Map ? a['name'] : a)
            .whereType<String>()
            .join(', ');
        if (author.isEmpty) author = sourceAuthor;
        if (publisher.isEmpty) {
          final source = book['publisher'];
          final publishers = book['publishers'];
          if (source is String) {
            publisher = source.trim();
          } else if (publishers is List) {
            publisher = publishers
                .map((value) => value is Map ? value['name'] : value)
                .whereType<String>()
                .map((value) => value.trim())
                .where((value) => value.isNotEmpty)
                .join(', ');
          }
        }
        final edition = book['edition_name'] ?? book['edition'];
        if (editionLabel.isEmpty && edition is String) {
          editionLabel = edition.trim();
        }
        if (author.isNotEmpty && publisher.isNotEmpty) break;
      } catch (_) {
        continue;
      }
    }
    if (title.isEmpty) return null;
    return (
      title: title.substring(0, title.length.clamp(0, 200)),
      author: author.substring(0, author.length.clamp(0, 200)),
      publisher: publisher.substring(0, publisher.length.clamp(0, 160)),
      editionLabel: editionLabel.substring(
        0,
        editionLabel.length.clamp(0, 120),
      ),
    );
  }
}
