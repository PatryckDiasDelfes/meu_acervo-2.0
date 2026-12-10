import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class GuestAccessPage extends StatelessWidget {
  const GuestAccessPage({
    super.key,
    required this.title,
    required this.description,
    required this.onSignIn,
    this.notice,
  });

  final String title;
  final String description;
  final VoidCallback? onSignIn;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: [
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      LucideIcons.lockKeyhole,
                      size: 34,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 20),
                    Text(title, style: text.headlineMedium),
                    const SizedBox(height: 10),
                    Text(description, style: text.bodyLarge),
                    if (notice != null) ...[
                      const SizedBox(height: 16),
                      Text(notice!, style: text.bodySmall),
                    ],
                    if (onSignIn != null) ...[
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: onSignIn,
                        icon: const Icon(LucideIcons.logIn),
                        label: const Text('Entrar ou criar conta'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: () => context.go('/'),
                      icon: const Icon(LucideIcons.house),
                      label: const Text('Voltar para Home'),
                    ),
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
