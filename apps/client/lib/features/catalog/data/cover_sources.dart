import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'isbn.dart';
import 'cover_validation.dart';

enum CoverSource {
  google('Google Books'),
  open('Open Library'),
  brasil('BrasilAPI');

  const CoverSource(this.label);
  final String label;
}

class CoverSources {
  CoverSources(this.client);
  final http.Client client;

  Future<Uint8List> _get(Uri uri, int limit, [int redirects = 0]) async {
    final stop = Completer<void>();
    final timer = Timer(const Duration(seconds: 4), stop.complete);
    try {
      final response = await client.send(
        http.AbortableRequest('GET', uri, abortTrigger: stop.future)
          ..followRedirects = false,
      );
      if ([301, 302, 303, 307, 308].contains(response.statusCode)) {
        await response.stream.listen(null).cancel();
        final next = _safe(
          uri.resolve(response.headers['location'] ?? '').toString(),
        );
        if (next == null || redirects >= 3) throw const FormatException();
        return await _get(next, limit, redirects + 1);
      }
      final data = BytesBuilder(copy: false);
      await for (final chunk in response.stream) {
        if (response.statusCode != 200 || data.length + chunk.length > limit) {
          throw const FormatException();
        }
        data.add(chunk);
      }
      if (data.isEmpty) throw const FormatException();
      return data.takeBytes();
    } finally {
      timer.cancel();
    }
  }

  Future<Map> _json(Uri uri) async =>
      jsonDecode(utf8.decode(await _get(uri, 512000))) as Map;

  static Uri? _safe(Object? raw) {
    if (raw is! String ||
        RegExp(
          r'placeholder|no[_-]?(image|cover)|sem[_-]?capa|default\.(jpg|png)',
          caseSensitive: false,
        ).hasMatch(raw)) {
      return null;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort) {
      return null;
    }
    if (!uri.host.endsWith('.archive.org') &&
        !const {
          'archive.org',
          'books.google.com',
          'books.google.com.br',
          'books.googleusercontent.com',
          'covers.openlibrary.org',
          'cdn.cbl.org.br',
          'brasilapi.com.br',
          'images-na.ssl-images-amazon.com',
          'm.media-amazon.com',
          'images.isbndb.com',
        }.contains(uri.host)) {
      return null;
    }
    return uri.replace(scheme: 'https');
  }

  Future<List<Uri>> _links(CoverSource source, String code) async {
    switch (source) {
      case CoverSource.google:
        final json = await _json(
          Uri.https('www.googleapis.com', '/books/v1/volumes', {
            'q': 'isbn:$code',
            'fields': 'items(volumeInfo(industryIdentifiers,imageLinks))',
          }),
        );
        for (final item in (json['items'] as List? ?? []).whereType<Map>()) {
          final info = item['volumeInfo'];
          if (info is! Map || info['imageLinks'] is! Map) continue;
          if (!(info['industryIdentifiers'] as List? ?? [])
              .whereType<Map>()
              .any((id) => isbn13(id['identifier'].toString()) == code)) {
            continue;
          }
          final urls = <Uri>{
            for (final size in [
              'extraLarge',
              'large',
              'medium',
              'small',
              'thumbnail',
              'smallThumbnail',
            ])
              ?_safe(info['imageLinks'][size]),
          };
          if (urls.isNotEmpty) return urls.toList();
        }
        return [];
      case CoverSource.open:
        return [
          for (final size in ['L', 'M'])
            Uri.https('covers.openlibrary.org', '/b/isbn/$code-$size.jpg', {
              'default': 'false',
            }),
        ];
      case CoverSource.brasil:
        if (!RegExp(r'^978(85|65)').hasMatch(code)) return [];
        final json = await _json(
          Uri.https('brasilapi.com.br', '/api/isbn/v1/$code'),
        );
        if (isbn13(json['isbn'].toString()) != code) return [];
        return [?_safe(json['cover_url'] ?? json['coverUrl'] ?? json['cover'])];
    }
  }

  String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  bool _matchesTitle(String candidate, String title) {
    final expected = _normalize(title);
    final actual = _normalize(candidate);
    if (expected.length < 3 || actual.length < 3) return false;
    return actual == expected ||
        actual.contains(expected) ||
        expected.contains(actual);
  }

  bool _matchesAuthor(Object? rawAuthors, String expectedAuthor) {
    if (expectedAuthor.trim().isEmpty) return true;
    final authors = rawAuthors is List
        ? rawAuthors.join(' ')
        : rawAuthors?.toString() ?? '';
    final expected = _normalize(expectedAuthor);
    final actual = _normalize(authors);
    if (expected.length < 3 || actual.isEmpty) return false;
    return actual.contains(expected) ||
        expected
            .split(' ')
            .where((part) => part.length > 2)
            .every((part) => actual.contains(part));
  }

  /// Searches by bibliographic metadata when an ISBN is absent or has no cover.
  /// Results are accepted only when the returned title matches the requested title.
  Future<List<({Uint8List bytes, String source})>> byMetadata({
    required String title,
    String author = '',
    String publisher = '',
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.length < 3) return [];
    final results = <({Uint8List bytes, String source})>[];
    final query = [
      'intitle:$cleanTitle',
      if (author.trim().isNotEmpty) 'inauthor:${author.trim()}',
      if (publisher.trim().isNotEmpty) 'inpublisher:${publisher.trim()}',
    ].join(' ');
    try {
      final json = await _json(
        Uri.https('www.googleapis.com', '/books/v1/volumes', {
          'q': query,
          'maxResults': '10',
          'fields': 'items(volumeInfo(title,authors,imageLinks))',
        }),
      );
      for (final item in (json['items'] as List? ?? []).whereType<Map>()) {
        final info = item['volumeInfo'];
        if (info is! Map ||
            !_matchesTitle(info['title']?.toString() ?? '', cleanTitle)) {
          continue;
        }
        final authors = (info['authors'] as List? ?? []).join(' ');
        if (!_matchesAuthor(authors, author)) continue;
        final links = info['imageLinks'];
        if (links is! Map) continue;
        for (final size in [
          'extraLarge',
          'large',
          'medium',
          'small',
          'thumbnail',
          'smallThumbnail',
        ]) {
          final uri = _safe(links[size]);
          if (uri == null) continue;
          try {
            final bytes = await _get(uri, 2000000);
            if (await validCover(bytes)) {
              results.add((bytes: bytes, source: 'Google Books'));
            }
            break;
          } catch (_) {}
        }
        if (results.length >= 4) break;
      }
    } catch (_) {}

    if (results.length < 4) {
      try {
        final json = await _json(
          Uri.https('openlibrary.org', '/search.json', {
            'title': cleanTitle,
            if (author.trim().isNotEmpty) 'author': author.trim(),
            'limit': '10',
            'fields': 'title,author_name,cover_i',
          }),
        );
        for (final item in (json['docs'] as List? ?? []).whereType<Map>()) {
          if (!_matchesTitle(item['title']?.toString() ?? '', cleanTitle)) {
            continue;
          }
          if (!_matchesAuthor(item['author_name'], author)) continue;
          final coverId = item['cover_i'];
          if (coverId is! int || coverId <= 0) continue;
          try {
            final bytes = await _get(
              Uri.https('covers.openlibrary.org', '/b/id/$coverId-L.jpg', {
                'default': 'false',
              }),
              2000000,
            );
            if (await validCover(bytes)) {
              results.add((bytes: bytes, source: 'Open Library'));
            }
          } catch (_) {}
          if (results.length >= 6) break;
        }
      } catch (_) {}
    }
    return results;
  }

  Future<Uint8List?> fetch(CoverSource source, String code) async {
    try {
      for (final uri in await _links(source, code)) {
        try {
          final bytes = await _get(uri, 2000000);
          if (await validCover(bytes)) return bytes;
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
