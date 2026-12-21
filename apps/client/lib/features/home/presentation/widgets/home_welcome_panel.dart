import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class HomeWelcomePanel extends StatelessWidget {
  const HomeWelcomePanel({super.key, required this.onOpenLibrary});
  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(28),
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
                  children: [artwork, const SizedBox(height: 22), intro],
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
    );
  }
}
