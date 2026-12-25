import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class HomeWelcomePanel extends StatelessWidget {
  const HomeWelcomePanel({super.key, required this.onOpenLibrary});

  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SUA BIBLIOTECA, DO SEU JEITO',
          style: text.labelSmall?.copyWith(
            color: colors.onPrimaryContainer.withValues(alpha: 0.76),
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Cada história tem seu lugar.',
          style: text.headlineMedium?.copyWith(
            color: colors.onPrimaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Organize seus livros, acompanhe suas leituras e mantenha sua coleção por perto.',
          style: text.bodyLarge?.copyWith(
            color: colors.onPrimaryContainer.withValues(alpha: 0.88),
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

    final artwork = Semantics(
      label: 'Ilustração de livros abertos, representando sua biblioteca',
      image: true,
      child: Container(
        width: 190,
        height: 154,
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: colors.onPrimaryContainer.withValues(alpha: 0.10),
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: 18,
              right: 22,
              child: Icon(
                LucideIcons.sparkles,
                color: colors.primary.withValues(alpha: 0.55),
                size: 22,
              ),
            ),
            Icon(
              LucideIcons.bookOpen,
              size: 76,
              color: colors.primary,
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primaryContainer, colors.surfaceContainerLow],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                intro,
                const SizedBox(height: 22),
                Center(child: artwork),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: intro),
              const SizedBox(width: 28),
              artwork,
            ],
          );
        },
      ),
    );
  }
}
