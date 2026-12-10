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
        title: const Text('Home'),
        actions: [
          if (onSignIn != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: onSignIn,
                child: const Text('Entrar'),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Text(
                  'Sua próxima história começa aqui.',
                  style: text.headlineLarge,
                ),
                const SizedBox(height: 10),
                Text(
                  'Um espaço para organizar, acompanhar e valorizar '
                  'sua coleção de livros, mangás e quadrinhos.',
                  style: text.bodyLarge?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                Card(
                  color: colors.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.onPrimaryContainer.withValues(
                              alpha: 0.08,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Icon(
                              LucideIcons.library,
                              size: 28,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Seu acervo, do seu jeito',
                          style: text.headlineSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Cadastre seus exemplares e organize sua biblioteca '
                          'neste dispositivo. Você pode começar sem criar uma conta.',
                          style: text.bodyMedium?.copyWith(
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: onOpenLibrary,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.secondary,
                            foregroundColor: colors.onSecondary,
                          ),
                          icon: const Icon(LucideIcons.bookOpen),
                          label: const Text('Abrir meu acervo'),
                        ),
                        if (onOpenEpub != null) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: onOpenEpub,
                            icon: const Icon(LucideIcons.bookOpenCheck),
                            label: const Text('Testar leitor EPUB'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (notice case final message?) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            LucideIcons.info,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(message)),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Card(
                  child: ListTile(
                    leading: Icon(
                      LucideIcons.shield,
                      color: colors.primary,
                    ),
                    title: const Text('Quer sincronizar sua coleção?'),
                    subtitle: const Text(
                      'Entre na sua conta para acessar os recursos conectados.',
                    ),
                    trailing: onSignIn == null
                        ? null
                        : IconButton(
                            tooltip: 'Entrar',
                            onPressed: onSignIn,
                            icon: const Icon(LucideIcons.arrowRight),
                          ),
                    onTap: onSignIn,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
