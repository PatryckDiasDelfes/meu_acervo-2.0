import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/main.dart';

class _TestPreferences extends Fake implements SharedPreferencesAsync {}

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('guest-app-');
    Hive.init(directory.path);
    await Hive.openBox<String>('guest_library');
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('abre na Home, libera o acervo e protege as rotas privadas', (
    tester,
  ) async {
    final auth = GoTrueClient(autoRefreshToken: false);
    await tester.pumpWidget(
      MeuAcervoApp(
        auth: auth,
        apiUrl: 'https://api.example.test',
        appearance: ThemeController(_TestPreferences(), Appearance.system),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GuestHomePage), findsOneWidget);
    var navigation = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(
      navigation.destinations.cast<NavigationDestination>().map(
        (item) => item.label,
      ),
      ['Acervo', 'Home'],
    );
    expect(navigation.selectedIndex, 1);

    await tester.tap(find.text('Abrir meu acervo'));
    await tester.pumpAndSettle();
    expect(find.text('Seu acervo está vazio.'), findsOneWidget);
    navigation = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navigation.selectedIndex, 0);

    final router = GoRouter.of(tester.element(find.byType(GuestLibraryPage)));
    for (final route in [
      '/conta',
      '/leitura/capitulos',
      '/epubs',
      '/social',
      '/paginometro',
      '/emprestimos',
      '/mascote',
      '/solicitacoes',
      '/premium',
      '/admin/premium',
      '/perfil',
      '/configuracoes',
      '/incorporar-acervo',
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      final signInUri = router.routeInformationProvider.value.uri;
      expect(
        signInUri.path,
        '/entrar',
        reason: 'A rota $route deve exigir autenticação.',
      );
      expect(
        signInUri.queryParameters['redirect'],
        route,
        reason: 'A rota original deve ser preservada: $route.',
      );
      expect(find.text('Continuar sem conta'), findsOneWidget, reason: route);
      expect(find.byType(GuestLibraryPage), findsNothing, reason: route);
    }

    await tester.tap(find.text('Continuar sem conta'));
    await tester.pumpAndSettle();
    expect(find.byType(GuestLibraryPage), findsOneWidget);
    router.go('/leitura');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EpubLibraryPage), findsOneWidget);
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byType(GuestHomePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
  });

  testWidgets('explica a configuração necessária quando o ambiente falta', (
    tester,
  ) async {
    await tester.pumpWidget(const SetupRequiredApp());

    await tester.pumpAndSettle();
    expect(find.byType(GuestHomePage), findsOneWidget);
    await tester.tap(find.text('Abrir meu acervo'));
    await tester.pumpAndSettle();
    expect(find.byType(GuestLibraryPage), findsOneWidget);

    final router = GoRouter.of(tester.element(find.byType(GuestLibraryPage)));
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byType(GuestHomePage), findsOneWidget);

    await tester.tap(find.text('Ler meus EPUBs'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EpubLibraryPage), findsOneWidget);
  });
}
