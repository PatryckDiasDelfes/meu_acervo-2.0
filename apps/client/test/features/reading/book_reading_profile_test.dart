import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/data/book_reading_profile_store.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, List<String>>{};

  @override
  Future<List<String>?> getStringList(String key) async => values[key];

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = value;
  }
}

void main() {
  testWidgets('salva favorito, leitura e estrelas por livro e conta', (
    tester,
  ) async {
    final preferences = _Preferences();
    final storage = BookReadingProfileStore(preferences: preferences);
    Future<void> open(String id) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BookReadingProfile(
              key: ValueKey(id),
              storageId: id,
              store: storage,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open('account:ana:livro');
    expect(find.byTooltip('5 estrelas'), findsNothing);
    await tester.tap(find.text('Lido'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 estrelas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorito'));
    await tester.pumpAndSettle();

    await open('account:bia:livro');
    expect(find.byTooltip('5 estrelas'), findsNothing);
    expect(
      tester.widget<FilterChip>(find.byType(FilterChip)).selected,
      isFalse,
    );
    await open('account:ana:livro');
    expect(find.byTooltip('5 estrelas'), findsOneWidget);
    expect(tester.widget<FilterChip>(find.byType(FilterChip)).selected, isTrue);
    expect(find.byIcon(Icons.star), findsNWidgets(5));
  });
}
