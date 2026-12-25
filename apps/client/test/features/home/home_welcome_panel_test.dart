import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/home/presentation/widgets/home_welcome_panel.dart';

void main() {
  testWidgets('exibe a proposta editorial e abre o acervo', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeWelcomePanel(onOpenLibrary: () => opened = true),
        ),
      ),
    );

    expect(find.text('Cada história tem seu lugar.'), findsOneWidget);
    expect(
      find.text(
        'Organize seus livros, acompanhe suas leituras e mantenha sua coleção por perto.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Explorar meu acervo'));
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mantém a ilustração visível em largura mobile', (tester) async {
    await tester.view.physicalSize = const Size(390, 844);
    await tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeWelcomePanel(onOpenLibrary: () {}),
        ),
      ),
    );

    expect(find.bySemanticsLabel(
      'Ilustração de livros abertos, representando sua biblioteca',
    ), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
