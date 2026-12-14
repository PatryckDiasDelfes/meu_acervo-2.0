import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_access_page.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';
import 'package:meu_acervo/features/settings/presentation/pages/settings_page.dart';
import 'package:meu_acervo/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _TestPreferences extends Fake implements SharedPreferencesAsync {}

ThemeController _testAppearance() =>
    ThemeController(_TestPreferences(), ThemeMode.system);

Future<void> _pumpRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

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

  testWidgets(
    'abre na Home e mantém as cinco áreas de navegação para visitante',
    (tester) async {
      final auth = GoTrueClient(autoRefreshToken: false);
      await tester.pumpWidget(
        MeuAcervoApp(
          auth: auth,
          apiUrl: 'https://api.example.test',
          appearance: _testAppearance(),
        ),
      );
      await _pumpRoute(tester);

      expect(find.byType(GuestHomePage), findsOneWidget);
      var navigation = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(
        navigation.destinations.cast<NavigationDestination>().map(
          (item) => item.label,
        ),
        ['Acervo', 'Leitura', 'Home', 'Perfil', 'Configurações'],
      );
      expect(navigation.selectedIndex, 2);

      await tester.tap(find.text('Explorar meu acervo'));
      await _pumpRoute(tester);
      expect(find.text('Seu acervo está vazio.'), findsOneWidget);
      navigation = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navigation.selectedIndex, 0);

      final router = GoRouter.of(tester.element(find.byType(GuestLibraryPage)));
      for (final route in [
        '/conta',
        '/leitura/capitulos',
        '/social',
        '/paginometro',
        '/emprestimos',
        '/mascote',
        '/solicitacoes',
        '/premium',
        '/admin/premium',
        '/incorporar-acervo',
      ]) {
        router.go(route);
        await _pumpRoute(tester);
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
      }

      router.go('/leitura?obra=teste');
      await _pumpRoute(tester);
      expect(router.routeInformationProvider.value.uri.path, '/entrar');

      router.go('/leitura');
      await _pumpRoute(tester);
      expect(find.byType(EpubLibraryPage), findsOneWidget);
      var epubLibrary = tester.widget<EpubLibraryPage>(
        find.byType(EpubLibraryPage),
      );
      expect(epubLibrary.accountId, 'offline-epub-preview');
      expect(epubLibrary.offlineMode, isTrue);
      expect(find.text('Paginômetro'), findsNothing);
      expect(find.text('Capítulos e volumes'), findsNothing);

      router.go('/');
      await _pumpRoute(tester);
      expect(find.byType(GuestHomePage), findsOneWidget);
      await tester.scrollUntilVisible(

        find.text('Abrir leitura'),

        300,

        scrollable: find

            .descendant(

              of: find.byType(GuestHomePage),

              matching: find.byType(Scrollable),

            )

            .first,

      );

      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text('Abrir leitura'));
      await _pumpRoute(tester);
      expect(find.byType(EpubLibraryPage), findsOneWidget);
      epubLibrary = tester.widget<EpubLibraryPage>(
        find.byType(EpubLibraryPage),
      );
      expect(epubLibrary.accountId, 'offline-epub-preview');

      router.go('/perfil');
      await _pumpRoute(tester);
      expect(find.byType(GuestAccessPage), findsOneWidget);

      router.go('/configuracoes');
      await _pumpRoute(tester);
      expect(find.byType(SettingsPage), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      auth.dispose();
    },
  );

  testWidgets('abre o modo local quando falta configuração do ambiente', (
    tester,
  ) async {
    await tester.pumpWidget(SetupRequiredApp(appearance: _testAppearance()));

    await _pumpRoute(tester);
    expect(find.byType(GuestHomePage), findsOneWidget);
    expect(find.text('Modo local disponível'), findsOneWidget);

    await tester.tap(find.text('Explorar meu acervo'));
    await _pumpRoute(tester);
    expect(find.byType(GuestLibraryPage), findsOneWidget);

    final router = GoRouter.of(tester.element(find.byType(GuestLibraryPage)));
    router.go('/');
    await _pumpRoute(tester);
    expect(find.byType(GuestHomePage), findsOneWidget);
    await tester.scrollUntilVisible(

      find.text('Abrir leitura'),

      300,

      scrollable: find

          .descendant(

            of: find.byType(GuestHomePage),

            matching: find.byType(Scrollable),

          )

          .first,

    );

    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Abrir leitura'));
    await _pumpRoute(tester);
    expect(find.byType(EpubLibraryPage), findsOneWidget);
    final epubLibrary = tester.widget<EpubLibraryPage>(
      find.byType(EpubLibraryPage),
    );
    expect(epubLibrary.accountId, 'offline-epub-preview');
    expect(epubLibrary.offlineMode, isTrue);
    expect(find.text('Paginômetro'), findsNothing);
    expect(find.text('Capítulos e volumes'), findsNothing);
  });
}
