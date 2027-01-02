import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/data/range_source.dart';

void main() {
  test(
    'arquivo verificado, leituras simultâneas, limites e encerramento',
    () async {
      final dir = await Directory.systemTemp.createTemp('ranges');
      addTearDown(() => dir.delete(recursive: true));
      final bytes = List.generate(400000, (i) => i % 251);
      final file = await File('${dir.path}/book.epub').writeAsBytes(bytes);
      await expectLater(
        openVerified(file.path, 'invalid'),
        throwsFormatException,
      );
      final source = (await openVerified(
        file.path,
        sha256.convert(bytes).toString(),
      ))!;
      expect(source.size, bytes.length);
      final chunks = await Future.wait([
        source.read(300000, 100000),
        source.read(5, 50),
      ]);
      expect(await source.read(0, 300000), bytes.sublist(0, 300000));
      expect(chunks.first, bytes.sublist(300000));
      expect(chunks.last, bytes.sublist(5, 55));
      chunks.last.fillRange(0, 50, 0);
      expect(await source.read(7, 20), bytes.sublist(7, 27));
      expect(await source.read(399990, 10), bytes.sublist(399990));
      expect(await source.read(399999, 1), [bytes.last]);
      expect(() => source.read(-1, 5), throwsRangeError);
      expect(() => source.read(0, 524289), throwsRangeError);
      expect(() => source.read(399999, 2), throwsRangeError);
      await source.close();
      expect(() => source.read(0, 5), throwsRangeError);
    },
  );
}
