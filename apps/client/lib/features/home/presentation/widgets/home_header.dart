import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/reading/presentation/controllers/reading_controller.dart';
import 'package:meu_acervo/shared/greetings.dart';
import 'package:meu_acervo/shared/widgets/page_meter.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.greeting});

  final Future<String> greeting;

  static Future<String> pickGreeting(SessionController session) async {
    final user = session.session?.user;
    final display = user?.userMetadata?['display_name'];
    final name = display is String && display.trim().isNotEmpty
        ? display.trim()
        : user?.email?.split('@').first.split(RegExp(r'[._+-]')).first;
    final preferences = SharedPreferencesAsync();
    final key = 'last_greeting_${user?.id}';
    final picker = const GreetingPicker();
    String? previous;
    try {
      previous = await preferences.getString(key);
    } catch (_) {
      // The greeting still works when local preferences are unavailable.
    }
    final phrase = picker.pick(
      DateTime.now(),
      previous: previous,
      random: Random(),
    );
    try {
      await preferences.setString(key, phrase);
    } catch (_) {
      // Local storage is optional.
    }
    return phrase.replaceFirst(
      '{name}',
      name == null || name.isEmpty ? 'leitor' : name,
    );
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) =>
        ReadingController(context.read<ReadingRepository>())..reloadPages(),
    child: Consumer<ReadingController>(
      builder: (context, controller, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FutureBuilder<String>(
            future: greeting,
            builder: (context, snapshot) {
              final colors = Theme.of(context).colorScheme;
              final text = Theme.of(context).textTheme;
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SUA JORNADA LITERÁRIA',
                      style: text.labelSmall?.copyWith(
                        color: colors.onPrimaryContainer.withValues(
                          alpha: 0.72,
                        ),
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      snapshot.data ?? 'Olá, leitor.',
                      style: text.headlineSmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Cada página é mais um passo na sua história.',
                      style: text.bodyMedium?.copyWith(
                        color: colors.onPrimaryContainer.withValues(
                          alpha: 0.86,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          if (controller.pages case final pages?)
            PageMeter(
              pages: pages,
              onRegister: () async {
                await context.push('/paginometro');
                if (context.mounted) await controller.reloadPages();
              },
            )
          else
            Card(
              child: ListTile(
                title: const Text('Paginômetro'),
                subtitle: Text(
                  controller.error ?? 'Carregando páginas de hoje…',
                ),
                trailing: controller.error == null
                    ? null
                    : IconButton(
                        tooltip: 'Recarregar Paginômetro',
                        onPressed: controller.reloadPages,
                        icon: const Icon(Icons.refresh),
                      ),
              ),
            ),
          const SizedBox(height: 24),
          Text('Comunidade', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
