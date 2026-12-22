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
                'Sua biblioteca',
                style: text.headlineMedium?.copyWith(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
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
              ? intro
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
