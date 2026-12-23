import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/theme/app_theme.dart';
import 'package:meu_acervo/features/contributions/presentation/widgets/catalog_cover_request_card.dart';
import 'package:meu_acervo/features/contributions/presentation/widgets/catalog_cover_review_dialog.dart';

void main() {
  for (final width in [320.0, 900.0]) {
    testWidgets('revisão mantém capa, metadados e ação em ${width}px', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final image = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+XN2cAAAAASUVORK5CYII=',
      );
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: width < 500 ? AppTheme.claro() : AppTheme.escuro(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<String>(
                    context: context,
                    builder: (_) => CatalogCoverReviewDialog(
                      title: 'A Biblioteca das Marés',
                      edition: '2ª edição',
                      publisher: 'Cais Editorial',
                      isbn: '9788535914849',
                      own: false,
                      preview: Future.value(image),
                    ),
                  );
                },
                child: const Text('Revisar'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Revisar'));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(
        find.textContaining('Cais Editorial', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Aprovar e publicar'));
      await tester.pumpAndSettle();
      expect(result, 'approved');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('recusa exibe o motivo em uma largura compacta', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.claro(),
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 240,
              child: CatalogCoverRequestCard(
                status: 'rejected',
                reason: 'A imagem corresponde a outro ISBN.',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Recusada'), findsOneWidget);
    expect(find.text('A imagem corresponde a outro ISBN.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
