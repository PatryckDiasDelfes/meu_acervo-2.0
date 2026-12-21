import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_review.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final _values = <String, String>{};

  @override
  Future<String?> getString(String key) async => _values[key];

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
  }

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

  testWidgets('sincroniza a resenha e preserva o rascunho após falha de rede', (
    tester,
  ) async {
    const key = 'book_review:account:a:livro1';
    final preferences = _Preferences();
    await preferences.setString(key, 'Cópia antiga');
    var online = true;
    final requests = <String>[];
    final api = AcervoApi(
      'https://example.test',
      MockClient((request) async {
        expect(request.url.path, '/account/reviews/livro1');
        expect(request.url.queryParameters, {'owner': 'a'});
        requests.add(request.method);
        if (request.method == 'GET') {
          return http.Response('{"value":"Resenha no outro aparelho"}', 200);
        }
        if (!online) throw http.ClientException('Sem rede');
        return http.Response(
          jsonEncode({'value': jsonDecode(request.body)['value']}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
      () => 'fixture-token',
    );
    await tester.pumpWidget(
      Provider<AcervoApi>.value(
        value: api,
        child: MaterialApp(
          home: Scaffold(
            body: BookReview(
              storageId: 'account:a:livro1',
              accountId: 'a',
              editionId: 'livro1',
              preferences: preferences,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, ['GET']);
    expect(find.text('Resenha no outro aparelho'), findsOneWidget);

    await tester.tap(find.text('Editar resenha'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Minha edição');
    online = false;
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(await preferences.getString(key), 'Resenha no outro aparelho');

    await tester.tap(find.text('Editar resenha'));
    await tester.pumpAndSettle();
    expect(find.text('Minha edição'), findsOneWidget);
    online = true;
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(await preferences.getString(key), 'Minha edição');
    expect(find.text('Minha edição'), findsOneWidget);
  });
}
