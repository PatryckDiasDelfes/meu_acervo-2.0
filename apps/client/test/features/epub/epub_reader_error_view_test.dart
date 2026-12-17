import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:meu_acervo/features/epub/widgets/reader/epub_reader_error_view.dart';

void main() {
  testWidgets('apresenta erro e encaminha ações de recuperação', (\n    tester,\n  ) async {
    var retries = 0;
    var backs = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpubReaderErrorView(
            foregroundColor: Colors.black,
            message: 'Arquivo inválido',
            onRetry: () => retries++,
            onBack: () => backs++,
          ),
        ),
      ),
    );

    expect(find.text('Não foi possível abrir este EPUB'), findsOneWidget);
    expect(find.text('Arquivo inválido'), findsOneWidget);

    await tester.tap(find.text('Tentar novamente'));
    await tester.tap(find.text('Voltar à biblioteca'));

    expect(retries, 1);
    expect(backs, 1);
  });
}
