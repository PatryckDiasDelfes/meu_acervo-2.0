import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/data/book_reading_profile_store.dart';
import 'package:meu_acervo/features/reading/data/saved_acervo_filters.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final values = <String, List<String>>{};

  @override
  Future<Set<String>> getKeys({Set<String>? allowList}) async => values.keys
      .where((key) => allowList == null || allowList.contains(key))
      .toSet();

  @override
  Future<Map<String, Object?>> getAll({Set<String>? allowList}) async => {
    for (final key in await getKeys(allowList: allowList)) key: values[key],
  };

  @override
  Future<List<String>?> getStringList(String key) async => values[key];

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = value;
  }
}

void main() {
  test('persiste filtros nomeados sem misturar acervos nem perfis', () async {
    final preferences = _Preferences();
    SavedAcervoFilters filters(String scope) =>
        SavedAcervoFilters(scope, preferences: preferences);
    const favorite = (
      query: 'Aurora',
      shelf: '',
      status: BookReadingStatus.unread,
      favorites: true,
      rating: null,
    );
    await filters('guest:snapshot').write({'Favoritos': favorite});
    expect(await filters('guest:snapshot').read(), {'Favoritos': favorite});
    expect(await filters('guest:outro').read(), isEmpty);
    expect(await filters('account:ana:snapshot').read(), isEmpty);
    await filters('guest:snapshot').write({});
    expect(await filters('guest:snapshot').read(), isEmpty);
  });

  test('lê perfis do acervo sem misturar contas ou modo visitante', () async {
    final store = BookReadingProfileStore(preferences: _Preferences());
    await store.save('account:ana:livro', ['finished', 'true', '5']);
    await store.save('account:bia:livro', ['unread', 'false', '0']);
    await store.save('guest:livro', ['reading', 'false', '0']);
    expect(await store.readScope('account:ana:'), {
      'livro': (status: BookReadingStatus.finished, favorite: true, rating: 5),
    });
    expect(await store.readScope('guest:'), {
      'livro': (status: BookReadingStatus.reading, favorite: false, rating: 0),
    });
  });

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
