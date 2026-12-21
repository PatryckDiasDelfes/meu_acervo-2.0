import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final _values = <String, String>{};

  @override
  Future<String?> getString(String key) async => _values[key];

  @override
  Future<void> setString(String key, String value) async {
    _values[key] = value;
  }
}

void main() {
  testWidgets('salva e reabre a resenha somente no livro escolhido', (
    tester,
  ) async {
    final preferences = _Preferences();
    Future<void> open(String book) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookReview(
              key: ValueKey(book),
              storageId: book,
              preferences: preferences,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open('account:a:livro1');
    await tester.tap(find.text('Adicionar resenha'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      'Uma excelente leitura.',
    );
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    await open('account:a:livro2');
    expect(find.text('Uma excelente leitura.'), findsNothing);
    await open('account:a:livro1');
    expect(find.text('Uma excelente leitura.'), findsOneWidget);
    expect(find.text('Editar resenha'), findsOneWidget);
  });
}
