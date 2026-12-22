import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/admin/domain/repositories/admin_repository.dart';
import 'package:meu_acervo/features/profile/presentation/widgets/profile_roles.dart';
import 'package:provider/provider.dart';

class _OwnerRepository implements AdminRepository {
  @override
  Future<bool> loadOwnerPermission() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('perfil sem permissões especiais mostra Leitor', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProfileRoles(
            isAdmin: false,
            isCatalogModerator: false,
            isSocialModerator: false,
            isPremiumAdmin: false,
          ),
        ),
      ),
    );

    expect(find.text('Cargos da conta'), findsOneWidget);
    expect(find.text('Leitor'), findsOneWidget);
    expect(find.text('Moderação do catálogo'), findsNothing);
  });

  testWidgets('perfil acumula os cargos e confirma o proprietário pela API', (
    tester,
  ) async {
    await tester.pumpWidget(
      Provider<AdminRepository>(
        create: (_) => _OwnerRepository(),
        child: const MaterialApp(
          home: Scaffold(
            body: ProfileRoles(
              isAdmin: true,
              isCatalogModerator: true,
              isSocialModerator: true,
              isPremiumAdmin: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Proprietário'), findsOneWidget);
    expect(find.text('Administração do app'), findsOneWidget);
    expect(find.text('Moderação do catálogo'), findsOneWidget);
    expect(find.text('Moderação da comunidade'), findsOneWidget);
    expect(find.text('Administração Premium'), findsOneWidget);
    expect(find.text('Leitor'), findsNothing);
  });
}
