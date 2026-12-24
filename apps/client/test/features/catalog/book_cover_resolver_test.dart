import 'dart:async';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/features/catalog/data/book_cover_resolver.dart';
import 'package:meu_acervo/features/catalog/data/isbn.dart';
import 'package:meu_acervo/features/catalog/data/cover_validation.dart';

Future<Uint8List> picture({bool blank = false}) async {
  final recorder = ui.PictureRecorder();
  final paint = ui.Paint();
  if (!blank) {
    paint.shader = ui.Gradient.linear(
      ui.Offset.zero,
      const ui.Offset(100, 140),
      [const ui.Color(0xff121234), const ui.Color(0xfffafabe)],
    );
  }
  ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 100, 140), paint);
  final drawing = recorder.endRecording();
  final image = await drawing.toImage(100, 140);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  drawing.dispose();
  return data!.buffer.asUint8List();
}

class _PrivateCovers implements CoverRepository {
  @override
  Future<Uint8List?> load(String editionId) async {
    if (editionId == 'denied') {
      throw const LibraryFailure('Acesso negado', statusCode: 403);
    }
    if (editionId == 'own') return Uint8List.fromList([1]);
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const code = '9788595084742';
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('isbn');
    Hive.init(dir.path);
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });
  test('ISBN-10 com X e ISBN-13 equivalentes, 979 sem equivalente', () {
    expect(isbn13('0-8044-2957-X'), '9780804429573');
    expect(isbn10('9780804429573'), '080442957X');
    expect(isbn10('9791090636071'), isNull);
    expect(isbn13('9788595084741'), isNull);
  });
  test(
    'capa monocromática válida é aceita e bytes inválidos são recusados',
    () async {
      expect(await validCover(await picture(blank: true)), true);
      expect(await validCover(Uint8List(32)), false);
    },
  );
  test('reutiliza consulta, confere edição, prefere alta resolução e reabre offline', () async {
    final calls = <Uri>[];
    final bytes = await picture();
    final client = MockClient((r) async {
      calls.add(r.url);
      if (r.url.host == 'www.googleapis.com') {
        return http.Response(
          jsonEncode({
            'items': [
              for (final id in ['9780140328721', '080442957X'])
                {
                  'volumeInfo': {
                    'industryIdentifiers': [
                      {'identifier': id},
                    ],
                    'imageLinks': {
                      'thumbnail': 'https://books.google.com/small',
                      'large': 'http://books.google.com/$id',
                    },
                  },
                },
            ],
          }),
          200,
        );
      }
      return http.Response.bytes(bytes, 200);
    });
    final resolver = BookCoverResolver(client);
    final both = await Future.wait([
      resolver.resolve('080442957X'),
      resolver.resolve('9780804429573'),
    ]);
    expect(both.first, bytes);
    expect(both.last, bytes);
    expect(calls.map((e) => e.host), [
      'www.googleapis.com',
      'books.google.com',
    ]);
    expect(calls.last.toString(), 'https://books.google.com/080442957X');
    await Hive.close();
    Hive.init(dir.path);
    final offline = BookCoverResolver(client);
    expect(
      await offline.resolve('080442957X', catalog: () async => Uint8List(2)),
      bytes,
    );
    expect(
      await offline.resolve(
        '080442957X',
        custom: () async => Uint8List.fromList([5]),
      ),
      [5],
    );
    expect(calls.length, 2);
  });
  test('encontra capa por título e autor quando o ISBN não existe', () async {
    final bytes = await picture();
    final calls = <Uri>[];
    final resolver = BookCoverResolver(
      MockClient((request) async {
        calls.add(request.url);
        if (request.url.host == 'www.googleapis.com') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'volumeInfo': {
                    'title': 'O Hobbit',
                    'authors': ['J. R. R. Tolkien'],
                    'imageLinks': {
                      'thumbnail': 'https://books.google.com/cover',
                    },
                  },
                },
              ],
            }),
            200,
          );
        }
        if (request.url.host == 'books.google.com') {
          return http.Response.bytes(bytes, 200);
        }
        return http.Response('', 404);
      }),
    );
    expect(
      await resolver.resolve('', title: 'O Hobbit', author: 'J. R. R. Tolkien'),
      bytes,
    );
    expect(
      calls.any(
        (uri) =>
            uri.host == 'www.googleapis.com' &&
            uri.queryParameters['q']!.contains('intitle:O Hobbit'),
      ),
      isTrue,
    );
  });

  test('não aceita capa por metadados quando o título diverge', () async {
    final resolver = BookCoverResolver(
      MockClient((request) async {
        if (request.url.host == 'www.googleapis.com') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'volumeInfo': {
                    'title': 'Outro Livro',
                    'authors': ['Autor Correto'],
                    'imageLinks': {
                      'thumbnail': 'https://books.google.com/wrong',
                    },
                  },
                },
              ],
            }),
            200,
          );
        }
        if (request.url.host == 'openlibrary.org') {
          return http.Response(jsonEncode({'docs': []}), 200);
        }
        return http.Response('', 404);
      }),
    );
    expect(
      await resolver.resolve('', title: 'O Hobbit', author: 'J. R. R. Tolkien'),
      isNull,
    );
  });

  test('não aceita capa de título igual com autor divergente', () async {
    final resolver = BookCoverResolver(
      MockClient((request) async {
        if (request.url.host == 'www.googleapis.com') {
          return http.Response(
            jsonEncode({
              'items': [
                {
                  'volumeInfo': {
                    'title': 'O Hobbit',
                    'authors': ['Outro Autor'],
                    'imageLinks': {
                      'thumbnail': 'https://books.google.com/wrong-author',
                    },
                  },
                },
              ],
            }),
            200,
          );
        }
        if (request.url.host == 'openlibrary.org') {
          return http.Response(
            jsonEncode({
              'docs': [
                {
                  'title': 'O Hobbit',
                  'author_name': ['Outro Autor'],
                  'cover_i': 123,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('', 404);
      }),
    );
    expect(
      await resolver.resolve('', title: 'O Hobbit', author: 'J. R. R. Tolkien'),
      isNull,
    );
  });

  test('catálogo precede fontes externas e imagem privada não entra no cache público', () async {
    final bytes = await picture();
    final calls = <String>[];
    final resolver = BookCoverResolver(
      MockClient((r) async {
        calls.add(r.url.host);
        if (r.url.host == 'brasilapi.com.br') {
          return http.Response(
            jsonEncode({
              'isbn': code,
              'cover_url': 'https://cdn.cbl.org.br/cover.png',
            }),
            200,
          );
        }
        if (r.url.host == 'cdn.cbl.org.br') {
          return http.Response.bytes(bytes, 200);
        }
        return http.Response('inválido', 200);
      }),
    );
    expect(
      await resolver.resolve(
        code,
        catalog: () async => Uint8List.fromList([8]),
      ),
      [8],
    );
    expect(calls, isEmpty);
    expect(await resolver.resolve(code), bytes);
    expect(calls, [
      'www.googleapis.com',
      'covers.openlibrary.org',
      'covers.openlibrary.org',
      'brasilapi.com.br',
      'cdn.cbl.org.br',
    ]);
  });
  test('limita chamadas simultâneas e aceita redirecionamento válido da Open Library', () async {
    final bytes = await picture();
    int active = 0, peak = 0;
    final resolver = BookCoverResolver(
      MockClient((r) async {
        active++;
        if (active > peak) peak = active;
        await Future<void>.delayed(const Duration(milliseconds: 2));
        active--;
        if (r.url.host == 'covers.openlibrary.org') {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://archive.org/book.jpg'},
          );
        }
        if (r.url.host == 'archive.org') return http.Response.bytes(bytes, 200);
        return http.Response('', 429);
      }),
    );
    final values = await Future.wait([
      for (final isbn in [
        code,
        '9780804429573',
        '9780140328721',
        '9788535914849',
      ])
        resolver.resolve(isbn),
    ]);
    expect(values.every((v) => v != null), isTrue);
    expect(peak, 3);
  });

  test('sem permissão não envia ISBN nem título e ignora o cache público após revogação', () async {
    final calls = <Uri>[];
    final bytes = await picture();
    final resolver = BookCoverResolver(
      MockClient((req) async {
        calls.add(req.url);
        if (req.url.host == 'covers.openlibrary.org') {
          return http.Response.bytes(bytes, 200);
        }
        return http.Response('', 404);
      }),
    );
    final previews = CoverPreviewsController(
      _PrivateCovers(),
      resolver: resolver,
    );
    addTearDown(previews.dispose);
    expect(await previews.thumbnail('a', null, title: 'Livro privado'), isNull);
    expect(await previews.thumbnail('a', code, title: 'Livro privado'), isNull);
    expect(await previews.thumbnail('own', code, allowExternal: true), [1]);
    await expectLater(
      previews.thumbnail('denied', code, allowExternal: true),
      throwsA(isA<LibraryFailure>()),
    );
    expect(calls, isEmpty);
    expect(
      await previews.thumbnail(
        'a',
        code,
        allowExternal: true,
        title: 'Livro privado',
      ),
      bytes,
    );
    expect(calls, isNotEmpty);
    calls.clear();
    expect(await previews.thumbnail('a', code, title: 'Livro privado'), isNull);
    expect(calls, isEmpty);
    await previews.thumbnail(
      'b',
      null,
      title: 'Livro autorizado',
      allowExternal: true,
    );
    expect(
      calls.any(
        (uri) =>
            uri.queryParameters['q']?.contains('Livro autorizado') ?? false,
      ),
      isTrue,
    );
  });
  test(
    'buscas manuais, automáticas e privadas usam a mesma fila e liberam vagas',
    () async {
      int active = 0, peak = 0;
      Future<void> work() async {
        active++;
        if (active > peak) peak = active;
        await Future<void>.delayed(const Duration(milliseconds: 3));
        active--;
      }

      final resolver = BookCoverResolver(
        MockClient((req) async {
          await work();
          return http.Response('', 429);
        }),
      );
      await Future.wait<Object?>([
        resolver.privateCover(() async {
          await work();
          return null;
        }),
        resolver.resolve(code),
        for (var i = 0; i < 5; i++) resolver.options(code, title: 'Teste $i'),
      ]).timeout(const Duration(seconds: 5));
      expect(peak, 3);
      expect(active, 0);
      expect(await resolver.resolve(code), isNull);
    },
  );
  test(
    'limpeza invalida gravações de consultas iniciadas anteriormente',
    () async {
      final response = Completer<http.Response>();
      final bytes = await picture();
      final resolver = BookCoverResolver(MockClient((_) => response.future));
      final lookup = resolver.resolve(code);
      await Future<void>.delayed(Duration.zero);
      await resolver.clearPublicCache();
      response.complete(http.Response.bytes(bytes, 200));
      expect(await lookup, bytes);
      expect(await resolver.cachedBytes(), 0);
    },
  );

}
