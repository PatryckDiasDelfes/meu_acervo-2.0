import 'dart:typed_data';

import 'package:hive_ce/hive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/core/router/app_router.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/auth/presentation/pages/sign_in_page.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/home/presentation/pages/guest_home_page.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  Stream<AuthState> get onAuthStateChange => const Stream.empty();
}

class _Session extends SessionController {
  _Session(super.auth);
  @override
  Session? session;
  void login() {
    session = Session(
      accessToken: 'fake',
      tokenType: 'bearer',
      user: const User(
        id: 'user',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      ),
    );
    notifyListeners();
  }
}

class _Api extends Fake implements AcervoApi {}

void main() {
  for (final origin in ['Home', 'Perfil', 'Acervo']) {
    testWidgets('login via $origin retorna sem precisar de Voltar', (
      tester,
    ) async {
      final session = _Session(_Auth());
      final box = await Hive.openBox<String>('auth', bytes: Uint8List(0));
      addTearDown(box.close);
      addTearDown(session.dispose);
      final router = createAppRouter(
        session: session,
        api: _Api(),
        guestLibrary: GuestLibrary(() async => box),
        transferApi: (_) => _Api(),
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionController>.value(
          value: session,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final path = switch (origin) {
        'Perfil' => '/perfil',
        'Acervo' => '/acervo',
        _ => '/',
      };
      router.go(path);
      await tester.pumpAndSettle();
      final enter = find
          .text(origin == 'Perfil' ? 'Entrar ou criar conta' : 'Entrar')
          .first;
      await tester.ensureVisible(enter);
      await tester.tap(enter);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.routerDelegate.currentConfiguration.uri.path, path);
      await tester.ensureVisible(enter);
      await tester.tap(enter);
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsOneWidget);
      session.login();
      await tester.pumpAndSettle();
      expect(find.byType(SignInPage), findsNothing);
      expect(find.byType(GuestHomePage), findsOneWidget);
      expect(router.canPop(), isFalse);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
    });
  }
}
