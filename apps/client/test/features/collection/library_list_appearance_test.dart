import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_list_appearance_controller.dart';
import 'package:meu_acervo/features/reading/data/book_reading_profile_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/collection/data/local/list_appearance_preferences.dart';
import 'package:meu_acervo/features/collection/domain/library_list_appearance.dart';
import 'package:meu_acervo/features/collection/presentation/widgets/library_list_appearance_dialog.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  _Preferences({this.beforeKeys});

  final _values = <String, List<String>>{};
  final scopeReads = <Set<String>?>[];
  final Future<void>? beforeKeys;

  @override
  Future<Set<String>> getKeys({Set<String>? allowList}) async {
    scopeReads.add(allowList);
    await beforeKeys;
    return _values.keys
        .where((key) => allowList?.contains(key) ?? true)
        .toSet();
  }

  @override
  Future<Map<String, Object?>> getAll({Set<String>? allowList}) async => {
    for (final key in await getKeys(allowList: allowList)) key: _values[key],
  };

  @override
  Future<List<String>?> getStringList(String key) async => _values[key];

  @override
  Future<void> setStringList(String key, List<String> value) async {
    _values[key] = value;
  }
}

void main() {
  test(
    'resume estantes iguais e distingue exemplares em locais diferentes',
    () {
      const appearance = LibraryListAppearance(
        fields: {LibraryListField.shelf},
      );
      expect(
        appearance.caption(shelves: [' Sala ', 'Sala'], copies: 2),
        'Sala',
      );
      expect(
        appearance.caption(shelves: ['Sala', 'Estudo'], copies: 2),
        'Várias localizações',
      );
      expect(
        appearance.caption(shelves: ['Sala', null], copies: 2),
        'Várias localizações',
      );
      expect(appearance.caption(shelves: [null, ''], copies: 2), 'Sem estante');
    },
  );

  test(
    'salva sem esperar os perfis e mostra apenas dados de leitura confirmados',
    () async {
      final blocker = Completer<void>();
      final preferences = _Preferences(beforeKeys: blocker.future);
      final storage = ListAppearancePreferences(
        'guest:',
        'acervo',
        preferences: preferences,
      );
      final reading = BookReadingProfileStore(preferences: preferences);
      final controller = LibraryListAppearanceController(
        'guest:',
        'acervo',
        preferences: storage,
        reading: reading,
      );
      addTearDown(controller.dispose);
      await controller.start();
      await reading.save('guest:book', ['finished', 'false', '4']);
      const selection = LibraryListAppearance(
        fields: {LibraryListField.status, LibraryListField.rating},
      );
      String caption(String id) =>
          controller.caption(readingId: id, copies: 1, shelves: [null]);
      await controller.save(selection);
      expect((await storage.read()).fields, selection.fields);
      expect(caption('book'), isEmpty);

      final loaded = Completer<void>();
      void onLoaded() {
        if (caption('book') == 'Lido · 4 estrelas' && !loaded.isCompleted) {
          loaded.complete();
        }
      }

      controller.addListener(onLoaded);
      blocker.complete();
      await loaded.future;
      controller.removeListener(onLoaded);
      expect(caption('outro'), 'Não lido · Sem avaliação');

      final updated = Completer<void>();
      controller.addListener(() {
        if (caption('book') == 'Em leitura · Sem avaliação' &&
            !updated.isCompleted) {
          updated.complete();
        }
      });
      final readsBeforeUpdate = preferences.scopeReads.length;
      await reading.save('guest:book', ['reading', 'false', '4']);
      await updated.future;
      expect(preferences.scopeReads.length, readsBeforeUpdate);
    },
  );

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
