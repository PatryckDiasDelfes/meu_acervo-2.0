import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/performance/cover_cache.dart';

void main() {
  test('invalidação protege a nova capa contra conclusão atrasada', () async {
    final cache = CoverCache(maxBytes: 4);
    final old = Completer<Uint8List?>();
    final first = cache.load('a', () => old.future);
    expect(cache.load('a', () => fail('duplicado')), same(first));
    cache.remove('a');
    final newer = cache.load('a', () async => Uint8List(2));
    await newer;
    old.complete(Uint8List(5));
    await first;
    expect(cache.load('a', () => fail('perdeu a capa')), same(newer));
  });
  test(
    'descarta menos recente e não retém buffer grande de uma fatia',
    () async {
      final cache = CoverCache(maxBytes: 4);
      Future<Uint8List?> read() async => Uint8List(2);
      final a = await cache.load('a', read);
      final b = await cache.load('b', read);
      await cache.load('a', read);
      await cache.load('c', read);
      await cache.load(
        'd',
        () async => Uint8List.view(Uint8List(8).buffer, 0, 1),
      );
      expect(await cache.load('a', read), same(a));
      expect(await cache.load('b', read), isNot(same(b)));
      expect((await cache.load('d', read))!.length, 2);
    },
  );
}
