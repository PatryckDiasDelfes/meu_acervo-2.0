import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/profile/presentation/widgets/featured_works_dialog.dart';
import 'package:meu_acervo/features/profile/presentation/widgets/featured_work_card.dart';
import 'package:meu_acervo/features/social/domain/entities/social.dart';

void main() {
  testWidgets('pesquisa em destaque sem perder a seleção fora do filtro', (
    tester,
  ) async {
    List<String>? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  selected = await showDialog<List<String>>(
                    context: context,
                    builder: (_) => const FeaturedWorksDialog(
                      candidates: [
                        FeaturedWork(id: 'a', title: 'Aurora', author: 'Maria'),
                        FeaturedWork(
                          id: 'b',
                          title: 'Horizonte',
                          author: 'João',
                          isbn: '9780306406157',
                        ),
                      ],
                      initialIds: ['a'],
                    ),
                  );
                },
                child: const Text('Abrir'),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '9780306406157');
    await tester.pumpAndSettle();
    expect(find.text('Aurora'), findsNothing);
    await tester.tap(find.text('Horizonte'));
    await tester.tap(find.text('Salvar seleção'));
    await tester.pumpAndSettle();
    expect(selected, ['a', 'b']);
  });

  testWidgets(
    'capas quadradas e legendas alinhadas a 320 px com fonte ampliada',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const longTitle =
          'Histórias que fazem parte da minha biblioteca favorita';
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: LayoutBuilder(
                builder: (context, constraints) => GridView(
                  gridDelegate: FeaturedWorkCard.gridDelegate(
                    context,
                    constraints.maxWidth,
                  ),
                  children: const [
                    FeaturedWorkCard(
                      FeaturedWork(id: 'a', title: 'Aurora', author: 'Maria'),
                    ),
                    FeaturedWorkCard(
                      FeaturedWork(id: 'b', title: longTitle, author: 'João'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        tester.getTopLeft(find.text('Aurora')).dy,
        tester.getTopLeft(find.text(longTitle)).dy,
      );
      final covers = find.byType(AspectRatio);
      expect(covers, findsNWidgets(2));
      final size = tester.getSize(covers.first);
      expect(size.width, size.height);
      expect(tester.takeException(), isNull);
    },
  );
}
