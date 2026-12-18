import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/performance/thumbnail.dart';
import 'package:meu_acervo/core/performance/worker.dart';

import 'dart:isolate';

(int, int) work(int input) => (Isolate.current.hashCode, input * 2);
void main() {
  test('reutiliza o isolate sem misturar respostas', () async {
    final worker = BurstWorker(work);
    final answers = await Future.wait([worker.run(2), worker.run(8)]);
    expect(answers.first.$1, answers.last.$1);
    expect(answers.first.$1, isNot(Isolate.current.hashCode));
    expect(answers.map((e) => e.$2), [4, 16]);
  });
  test('miniaturas por faixa, com limite de memória', () {
    expect(coverWidth(40, 2), 96);
    expect(coverWidth(41, 2), 96);
    expect(coverWidth(130, 3), 480);
    expect(coverWidth(1200, 3), 720);
    expect(coverWidth(double.infinity, 2), 320);
  });
}
