import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/core/theme/theme_controller.dart';

class AppearanceSettingsCard extends StatelessWidget {
  const AppearanceSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    final text = Theme.of(context).textTheme;
    return Card(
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
                  (theme: AppearanceTheme.snapchat, label: 'Snapchat'),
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
    );
  }
}
