import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meu_acervo/core/router/app_router.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('offline-router-');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('permite abrir o leitor EPUB sem inicializar backend', (
    tester,
  ) async {
    final router = createOfflineRouter(GuestLibrary.local());
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeController>(
        create: (_) =>
            ThemeController(SharedPreferencesAsync(), ThemeMode.system),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GuestHomePage), findsOneWidget);
    expect(find.text('Abrir leitura'), findsOneWidget);

    await tester.tap(find.text('Abrir leitura'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(EpubLibraryPage), findsOneWidget);
  });

  testWidgets('redireciona rotas conectadas não disponíveis para a Home', (
    tester,
  ) async {
    final router = createOfflineRouter(GuestLibrary.local());
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeController>(
        create: (_) =>
            ThemeController(SharedPreferencesAsync(), ThemeMode.system),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/configuracoes');
    await tester.pumpAndSettle();

    expect(find.byType(GuestHomePage), findsOneWidget);
    expect(find.byType(EpubLibraryPage), findsNothing);
  });
}
