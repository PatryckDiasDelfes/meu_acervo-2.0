import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:meu_acervo/features/auth/presentation/controllers/'
    'session_controller.dart';
import 'package:meu_acervo/features/auth/presentation/pages/sign_in_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SupabaseClient client;
  late SessionController session;

  setUp(() {
    client = SupabaseClient('http://localhost', 'test-anon-key');
    session = SessionController(client.auth);
  });

  tearDown(() {
    session.dispose();
    client.dispose();
  });

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider<SessionController>.value(
          value: session,
          child: const SignInPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('apresenta login Google, e-mail e acesso visitante', (
    tester,
  ) async {
    await mount(tester);

    expect(find.text('Continuar com Google'), findsOneWidget);
    expect(find.text('E-mail'), findsOneWidget);
    expect(find.text('Senha'), findsOneWidget);
    expect(find.text('Continuar sem conta'), findsOneWidget);
    expect(find.text('Esqueci minha senha'), findsOneWidget);
  });

  testWidgets('alterna entre login e criação sem remover OAuth', (
    tester,
  ) async {
    await mount(tester);

    final createAccountLink = find.text('Ainda não tenho conta · Criar conta');
    await tester.ensureVisible(createAccountLink);
    await tester.tap(createAccountLink);
    await tester.pumpAndSettle();

    expect(find.text('Crie seu espaço literário'), findsOneWidget);
    expect(find.text('Criar conta'), findsOneWidget);
    expect(find.text('Continuar com Google'), findsOneWidget);
    expect(find.text('Já tenho conta · Entrar'), findsOneWidget);
  });

  testWidgets('permite revelar e ocultar a senha', (tester) async {
    await mount(tester);

    final passwordField = find.descendant(
      of: find.widgetWithText(TextFormField, 'Senha'),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(passwordField).obscureText, isTrue);

    await tester.tap(find.byTooltip('Mostrar senha'));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(passwordField).obscureText, isFalse);
    expect(find.byTooltip('Ocultar senha'), findsOneWidget);
  });
}

