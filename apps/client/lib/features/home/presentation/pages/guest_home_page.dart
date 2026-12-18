import '../widgets/home_welcome_panel.dart';
import '../widgets/home_action_card.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class GuestHomePage extends StatelessWidget {
  const GuestHomePage({
    super.key,
    required this.onOpenLibrary,
    this.onSignIn,
    this.onOpenEpub,
    this.notice,
  });

  final VoidCallback onOpenLibrary;
  final VoidCallback? onSignIn;
  final VoidCallback? onOpenEpub;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meu Acervo'),
        actions: [
          if (onSignIn != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: onSignIn,
                icon: const Icon(LucideIcons.userRound, size: 18),
                label: const Text('Entrar'),
              ),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
            children: [
              HomeWelcomePanel(onOpenLibrary: onOpenLibrary),
              if (notice != null) ...[
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: Icon(LucideIcons.info, color: colors.primary),
                    title: const Text('Modo local disponível'),
                    subtitle: Text(notice!),
                  ),
                ),
              ],
              const SizedBox(height: 30),
              Text('Seu espaço literário', style: text.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Acesse suas áreas principais e continue de onde quiser.',
                style: text.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 820
                      ? 3
                      : constraints.maxWidth >= 540
                      ? 2
                      : 1;
                  final itemWidth =
                      (constraints.maxWidth - (columns - 1) * 14) / columns;
                  return Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      SizedBox(
                        width: itemWidth,
                        child: HomeActionCard(
                          icon: LucideIcons.library,
                          title: 'Meu Acervo',
                          description: 'Cadastre livros, organize exemplares e estantes.',
                          actionLabel: 'Abrir acervo',
                          onTap: onOpenLibrary,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: HomeActionCard(
                          icon: LucideIcons.bookOpenText,
                          title: 'Leitura',
                          description: 'Acesse sua experiência de leitura e seus arquivos.',
                          actionLabel: onOpenEpub == null
                              ? 'Entrar para acessar'
                              : 'Abrir leitura',
                          onTap: onOpenEpub ?? onSignIn,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: HomeActionCard(
                          icon: LucideIcons.users,
                          title: 'Comunidade',
                          description:
                              'Compartilhe sua jornada e acompanhe leitores.',
                          actionLabel: 'Conhecer recursos',
                          onTap: onSignIn,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.cloud, color: colors.primary, size: 28),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Leve sua biblioteca com você',
                            style: text.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Entre ou crie uma conta para habilitar sincronização e os recursos conectados.',
                            style: text.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onSignIn != null) ...[
                      const SizedBox(width: 12),
                      FilledButton.tonal(
                        onPressed: onSignIn,
                        child: const Text('Entrar'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
