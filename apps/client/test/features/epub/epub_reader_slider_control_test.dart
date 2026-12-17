import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_slider_control.dart';

void main() {
  testWidgets('sem callback de commit, propaga alterações durante o arraste', (
    tester,
  ) async {
    final changes = <double>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpubReaderSliderControl(
            label: 'Tamanho da fonte',
            value: '18 px',
            current: 18,
            min: 14,
            max: 40,
            divisions: 26,
            onChanged: changes.add,
          ),
        ),
      ),
    );

    await tester.drag(find.byType(Slider), const Offset(80, 0));
    await tester.pump();

    expect(changes, isNotEmpty);
  });

  testWidgets(
    'mantém a prévia ao vivo e confirma o último valor ao soltar',
    (tester) async {
      final changes = <double>[];
      final commits = <double>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EpubReaderSliderControl(
              label: 'Tamanho da fonte',
              value: '18 px',
              current: 18,
              min: 14,
              max: 40,
              divisions: 26,
              onChanged: changes.add,
              onChangeEnd: commits.add,
            ),
          ),
        ),
      );

      await tester.drag(find.byType(Slider), const Offset(80, 0));
      await tester.pump();

      expect(changes, isNotEmpty);
      expect(commits, hasLength(1));
      expect(commits.single, changes.last);
    },
  );
}
