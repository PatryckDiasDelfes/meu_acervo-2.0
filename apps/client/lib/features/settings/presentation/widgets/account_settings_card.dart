import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';

class AccountSettingsCard extends StatelessWidget {
  const AccountSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(LucideIcons.library),
            title: const Text('Incorporar acervo local'),
            subtitle: const Text(
              'Revise as edições e possíveis correspondências antes de incorporar. Seus dados locais não são apagados.',
            ),
            trailing: const Icon(LucideIcons.chevronRight),
            onTap: () => context.push('/incorporar-acervo'),
          ),
          const Divider(height: 1),
          for (final link in [
            (
              icon: LucideIcons.shield,
              label: 'Conta e privacidade',
              path: '/conta',
            ),
            (
              icon: LucideIcons.users,
              label: 'Controles da comunidade',
              path: '/social',
            ),
            (
              icon: LucideIcons.arrowLeftRight,
              label: 'Empréstimos',
              path: '/emprestimos',
            ),
            (icon: LucideIcons.pawPrint, label: 'Mascote', path: '/mascote'),
            (
              icon: LucideIcons.library,
              label: 'Solicitações do catálogo',
              path: '/solicitacoes',
            ),
            (
              icon: LucideIcons.star,
              label: 'Meu Acervo Premium',
              path: '/premium',
            ),
            if (session.isAdmin)
              (
                icon: LucideIcons.shieldCheck,
                label: 'Saúde do Catálogo',
                path: '/admin/catalog',
              ),
            if (session.isPremiumAdmin)
              (
                icon: LucideIcons.settings,
                label: 'Administração Premium',
                path: '/admin/premium',
              ),
          ])
            ListTile(
              leading: Icon(link.icon),
              title: Text(link.label),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () => context.push(link.path),
            ),
          ListTile(
            leading: const Icon(LucideIcons.logOut),
            title: const Text('Sair da conta'),
            onTap: () async {
              try {
                await session.signOut();
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Não foi possível sair da conta.'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}
