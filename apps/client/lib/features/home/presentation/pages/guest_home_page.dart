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
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.primaryContainer,
                      colors.surfaceContainerLow,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 620;
                    final intro = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BEM-VINDO AO SEU UNIVERSO LITERÁRIO',
                          style: text.labelSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Toda grande história merece um lugar.',
                          style: text.headlineLarge?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Text(
                            'Organize sua coleção, acompanhe suas leituras e construa sua identidade literária em um só lugar.',
                            style: text.bodyLarge?.copyWith(
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        FilledButton.icon(
                          onPressed: onOpenLibrary,
                          icon: const Icon(LucideIcons.library),
                          label: const Text('Explorar meu acervo'),
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                          ),
                        ),
                      ],
                    );
                    final artwork = Container(
                      width: compact ? double.infinity : 210,
                      height: compact ? 120 : 190,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        LucideIcons.bookOpen,
                        size: compact ? 58 : 92,
                        color: colors.primary,
                      ),
                    );
                    return compact
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              artwork,
                              const SizedBox(height: 22),
                              intro,
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(child: intro),
                              const SizedBox(width: 28),
                              artwork,
                            ],
                          );
                  },
                ),
              ),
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
                        child: _HomeActionCard(
                          icon: LucideIcons.library,
                          title: 'Meu Acervo',
                          description:
                              'Cadastre livros, organize exemplares e estantes.',
                          actionLabel: 'Abrir acervo',
                          onTap: onOpenLibrary,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _HomeActionCard(
                          icon: LucideIcons.bookOpenText,
                          title: 'Leitura',
                          description:
                              'Acesse sua experiência de leitura e seus arquivos.',
                          actionLabel: onOpenEpub == null
                              ? 'Entrar para acessar'
                              : 'Abrir leitura',
                          onTap: onOpenEpub ?? onSignIn,
                        ),
                      ),
                      SizedBox(
                        width: itemWidth,
                        child: _HomeActionCard(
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

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.primary, size: 28),
              const SizedBox(height: 18),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                description,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      actionLabel,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    LucideIcons.arrowUpRight,
                    color: colors.primary,
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
