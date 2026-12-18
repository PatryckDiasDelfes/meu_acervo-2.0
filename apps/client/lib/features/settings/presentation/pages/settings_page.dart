import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/core/theme/theme_controller.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/shared/widgets/page_intro.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.offlineMode = false});

  final bool offlineMode;

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final session = offlineMode ? null : context.watch<SessionController>();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const PageIntro(
                eyebrow: 'Preferências',
                title: 'Personalize seu espaço',
                description: 'Ajuste a experiência de leitura, sua conta e os recursos da comunidade.',
                icon: LucideIcons.settings,
              ),
              Text('Aparência', style: text.titleLarge),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tema do aplicativo', style: text.titleMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final choice in const [
                            (
                              theme: AppearanceTheme.snapchat,
                              label: 'Snapchat',
                            ),
                            (theme: AppearanceTheme.escuro, label: 'Escuro'),
                            (
                              theme: AppearanceTheme.instagram2016,
                              label: 'Instagram 2016',
                            ),
                            (theme: AppearanceTheme.claro, label: 'Claro'),
                          ])
                            ChoiceChip(
                              label: Text(choice.label),
                              selected: theme.selected == choice.theme,
                              onSelected: (_) async {
                                try {
                                  await theme.select(choice.theme);
                                } catch (_) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Não foi possível salvar o tema neste dispositivo.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (!offlineMode) Text('Leitura', style: text.titleLarge),
              if (!offlineMode) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(LucideIcons.target),
                    title: const Text('Meta diária'),
                    subtitle: const Text('Abrir o Paginômetro'),
                    onTap: () => context.push('/paginometro'),
                    trailing: const Icon(LucideIcons.chevronRight),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Conta e comunidade', style: text.titleLarge),
              ] else ...[
                const SizedBox(height: 24),
                Text('Modo local', style: text.titleLarge),
                const SizedBox(height: 8),
                const Card(
                  child: ListTile(
                    leading: Icon(LucideIcons.wifiOff),
                    title: Text('Configurações disponíveis neste dispositivo'),
                    subtitle: Text(
                      'Suas preferências de aparência são salvas localmente. Recursos de conta e sincronização ficam disponíveis após entrar.',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (!offlineMode)
                Card(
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
                        (
                          icon: LucideIcons.pawPrint,
                          label: 'Mascote',
                          path: '/mascote',
                        ),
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
                        if (session?.isAdmin == true)
                          (
                            icon: LucideIcons.shieldCheck,
                            label: 'Saúde do Catálogo',
                            path: '/admin/catalog',
                          ),
                        if (session?.isPremiumAdmin == true)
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
                          final currentSession = session;
                          if (currentSession == null) return;
                          try {
                            await currentSession.signOut();
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Não foi possível sair da conta.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),
              Text('Sobre o Meu Acervo', style: text.titleLarge),
              const SizedBox(height: 8),
              const Card(
                child: ListTile(
                  leading: Icon(LucideIcons.bookOpen),
                  title: Text('Meu Acervo'),
                  subtitle: Text(
                    'Biblioteca pessoal, leitura e comunidade literária.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
