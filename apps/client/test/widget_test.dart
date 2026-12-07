import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/main.dart';
import 'package:mockito/mockito.dart';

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

  testWidgets('abre acervo sem sessão e protege uma rota de conta', (
    tester,
  ) async {
    final auth = GoTrueClient(autoRefreshToken: false);
    await tester.pumpWidget(
      MeuAcervoApp(
        auth: auth,
        apiUrl: 'https://api.example.test',
        appearance: ThemeController(_TestPreferences(), ThemeMode.system),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Seu acervo está vazio.'), findsOneWidget);

    final router = GoRouter.of(tester.element(find.byType(GuestLibraryPage)));
    router.go('/conta');
    await tester.pumpAndSettle();
    expect(find.text('Continuar sem conta'), findsOneWidget);

    await tester.tap(find.text('Continuar sem conta'));
    await tester.pumpAndSettle();
    expect(find.byType(GuestLibraryPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    auth.dispose();
  });

  testWidgets('explica a configuração necessária quando o ambiente falta', (
    tester,
  ) async {
    await tester.pumpWidget(const SetupRequiredApp());

    expect(
      find.textContaining('Meu Acervo precisa da configuração'),
      findsOneWidget,
    );
  });
}
