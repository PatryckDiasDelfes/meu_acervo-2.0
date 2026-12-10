import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_reader_preferences.dart';
import 'package:meu_acervo/features/epub/presentation/widgets/epub_reader_footer.dart';

void main() {
  Widget buildFooter(EpubReaderProgressDisplay display) {
    return MaterialApp(
      home: Scaffold(
        bottomNavigationBar: EpubReaderFooter(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          progress: 0.42,
          progressDisplay: display,
          locationReady: true,
          ttsSpeaking: false,
          spokenWord: null,
          estimatedRemainingLabel: null,
          chapterPage: 4,
          chapterTotalPages: 10,
          showClock: false,
          clockLabel: '',
          failed: false,
          onPrevious: () {},
          onNext: () {},
        ),
      ),
    );
  }

  testWidgets('modo oculto remove barra, percentual e contador de capítulo', (
    tester,
  ) async {
    await tester.pumpWidget(buildFooter(EpubReaderProgressDisplay.hidden));

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('4/10'), findsNothing);
    expect(find.text('42% lido'), findsNothing);
  });

  testWidgets('modo de localização mostra percentual e páginas do capítulo', (
    tester,
  ) async {
    await tester.pumpWidget(buildFooter(EpubReaderProgressDisplay.location));

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('42% lido'), findsOneWidget);
    expect(find.text('4/10'), findsOneWidget);
  });
}
