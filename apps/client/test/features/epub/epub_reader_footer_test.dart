import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_footer.dart';

void main() {
  Widget buildFooter({
    required EpubReaderProgressDisplay display,
    String? pageLabel,
  }) {
    return MaterialApp(
      home: Scaffold(
        bottomNavigationBar: EpubReaderFooter(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          progress: 0.42,
          progressDisplay: display,
          locationReady: true,
          pageLabel: pageLabel,
          ttsSpeaking: false,
          spokenWord: null,
          estimatedRemainingLabel: '12 min restantes',
          showClock: false,
          clockLabel: '',
          failed: false,
          onPrevious: () {},
          onNext: () {},
        ),
      ),
    );
  }

  testWidgets('modo oculto remove barra e percentual global', (tester) async {
    await tester.pumpWidget(
      buildFooter(display: EpubReaderProgressDisplay.hidden),
    );

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('42% lido'), findsNothing);
  });

  testWidgets('modo de localização mostra progresso e página do capítulo', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildFooter(
        display: EpubReaderProgressDisplay.location,
        pageLabel: 'Página 3 de 12 do capítulo',
      ),
    );

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('42% lido'), findsOneWidget);
    expect(find.text('Página 3 de 12 do capítulo'), findsOneWidget);
  });

  testWidgets('modo de tempo restante mantém a paginação do capítulo', (
    tester,
  ) async {
    await tester.pumpWidget(
      buildFooter(
        display: EpubReaderProgressDisplay.timeRemaining,
        pageLabel: 'Página 3 de 12 do capítulo',
      ),
    );

    expect(find.text('12 min restantes'), findsOneWidget);
    expect(find.text('Página 3 de 12 do capítulo'), findsOneWidget);
  });
}
