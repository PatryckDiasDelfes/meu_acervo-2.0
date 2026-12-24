import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/performance/frames.dart';

void main() {
  test(
    'resume média, percentis e frames acima do orçamento',
    () {
      final summary = summarizeFrameWindow(
        [8000, 12000, 17000, 18000, 40000],
        budgetUs: 16667,
      );

      expect(summary.frames, 5);
      expect(summary.slowFrames, 3);
      expect(summary.severeFrames, 1);
      expect(summary.averageUs, 19000);
      expect(summary.p50Us, 17000);
      expect(summary.p95Us, 40000);
      expect(summary.worstUs, 40000);
    },
  );

  test(
    'rejeita janela sem amostras',
    () {
      expect(
        () => summarizeFrameWindow([], budgetUs: 16667),
        throwsArgumentError,
      );
    },
  );
}
