import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/router/route_access.dart';

void main() {
  String? afterLogin(String target) => accessRedirect(
    authenticated: true,
    recoveryPending: false,
    matchedPath: '/entrar',
    uri: Uri(path: '/entrar', queryParameters: {'redirect': target}),
  );

  test('preserva rota interna e parâmetros após autenticação', () {
    final destination = Uri.parse('/leitura/capitulos?obra=123&titulo=Livro');
    final signIn = accessRedirect(
      authenticated: false,
      recoveryPending: false,
      matchedPath: destination.path,
      uri: destination,
    );
    expect(
      Uri.parse(signIn!).queryParameters['redirect'],
      destination.toString(),
    );
    expect(afterLogin(destination.toString()), destination.toString());
  });

  test('descarta destinos externos e variações de rotas de autenticação', () {
    for (final path in [
      'https://example.com',
      '//example.com',
      '/%2Fexample.com',
      '/entrar/',
      '/x/../recuperar-senha',
      '/%65ntrar',
    ]) {
      expect(afterLogin(path), '/', reason: path);
    }
  });

  test('mantém Home no modo local e dá prioridade à recuperação', () {
    expect(offlineRedirect('/'), isNull);
    expect(offlineRedirect('/conta'), '/');
    expect(
      accessRedirect(
        authenticated: true,
        recoveryPending: true,
        matchedPath: '/entrar',
        uri: Uri.parse('/entrar?redirect=/perfil'),
      ),
      '/recuperar-senha',
    );
  });
  test(
    'armazenamento permanece acessível para visitante e no roteador local',
    () {
      const path = '/configuracoes/armazenamento';
      expect(offlineRedirect(path), isNull);
      expect(
        accessRedirect(
          authenticated: false,
          recoveryPending: false,
          matchedPath: path,
          uri: Uri.parse(path),
        ),
        isNull,
      );
    },
  );

}
