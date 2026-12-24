import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/collection/data/local/list_appearance_preferences.dart';
import 'package:meu_acervo/features/collection/domain/library_list_appearance.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/library_list_appearance_dialog.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final _values = <String, List<String>>{};

  @override
  Future<List<String>?> getStringList(String key) async => _values[key];

  @override
  Future<void> setStringList(String key, List<String> value) async {
    _values[key] = value;
  }
}

void main() {
  test('salva densidade e campos por acervo e perfil no dispositivo', () async {
    final preferences = _Preferences();
    ListAppearancePreferences store(String scope, String collection) =>
        ListAppearancePreferences(scope, collection, preferences: preferences);
    const selection = LibraryListAppearance(
      detailed: true,
      fields: {LibraryListField.rating, LibraryListField.status},
    );
    await store('guest:', 'a').write(selection);

    final reloaded = await store('guest:', 'a').read();
    expect(reloaded.detailed, isTrue);
    expect(reloaded.fields, selection.fields);
    expect((await store('guest:', 'b').read()).detailed, isFalse);
    expect((await store('account:ana:', 'a').read()).detailed, isFalse);

    await store('guest:', 'a').write(const LibraryListAppearance(fields: {}));
    expect((await store('guest:', 'a').read()).fields, isEmpty);
    await store('guest:', 'a').write(const LibraryListAppearance());
    expect(
      (await store('guest:', 'a').read()).fields,
      const LibraryListAppearance().fields,
    );
  });

  testWidgets('prévia responde aos campos e ao restaurar antes de salvar', (
    tester,
  ) async {
    final saved = <LibraryListAppearance>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => LibraryListAppearanceDialog(
                  initial: const LibraryListAppearance(),
                  save: (appearance) async => saved.add(appearance),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

    Future<void> tap(String text) async {
      final target = find.text(text);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    LibraryBookCard preview() =>
        tester.widget<LibraryBookCard>(find.byType(LibraryBookCard));

    await tap('Abrir');
    expect(preview().detailed, isFalse);
    await tap('Detalhada');
    await tap('Autor');
    await tap('Status de leitura');
    await tap('Avaliação');
    expect(preview().detailed, isTrue);
    expect(preview().subtitle, 'Ficção · 2 exemplares · Lido · 4 estrelas');
    expect(saved, isEmpty);
    await tap('Restaurar padrão');
    expect(preview().detailed, isFalse);
    expect(preview().subtitle, 'Ana Silva · Ficção · 2 exemplares');
    await tap('Salvar');
    expect(saved.single.fields, const LibraryListAppearance().fields);
    expect(find.byType(LibraryListAppearanceDialog), findsNothing);
  });
}
