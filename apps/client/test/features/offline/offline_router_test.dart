import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/router/app_router.dart';
import 'package:meu_acervo/features/epub/pages/epub_library_page.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_access_page.dart';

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
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = createOfflineRouter(GuestLibrary.local());
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(GuestHomePage), findsOneWidget);
    final openReading = find.text('Abrir leitura');
    await tester.ensureVisible(openReading);
    await tester.pump();
    expect(openReading, findsOneWidget);

    await tester.tap(openReading);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(EpubLibraryPage), findsOneWidget);
  });

  testWidgets('redireciona rotas conectadas não disponíveis para a Home', (
    tester,
  ) async {
    final router = createOfflineRouter(GuestLibrary.local());
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    router.go('/social');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(GuestHomePage), findsOneWidget);
    expect(find.byType(EpubLibraryPage), findsNothing);
  });

  testWidgets('mantém ações de login visíveis no modo local', (tester) async {
    final router = createOfflineRouter(GuestLibrary.local());
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(GuestHomePage), findsOneWidget);
    expect(find.text('Entrar'), findsWidgets);

    await tester.tap(find.text('Entrar').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(GuestAccessPage), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL'), findsOneWidget);

    router.go('/acervo');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Entrar'), findsWidgets);

    router.go('/perfil');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Entrar ou criar conta'), findsOneWidget);
  });

}
